#!/usr/bin/env bash
# hack-in-a-box — session launch: attaching Claude Code to a running box
# (session-launcher spec, task 5.3, 5.3a).
#
# lib/box.sh is "the box's container exists and is running"; this file is
# "attach a session to it" — the last step ADR-0003 names explicitly: the
# launcher's final act is `exec docker exec -it <box> claude …`, replacing
# itself in the process table so no supervising process sits in the
# session's path. `exec` cannot be exercised in-process (there is nothing
# left to assert against once it runs), so this file only ASSEMBLES the
# argument list — into the global array HIB_SESSION_ARGV, the same
# result-contract convention lib/shape.sh established for its HIB_SHAPE_*
# fields, for the same reason: a caller (and a test) inspects a completed
# result instead of re-deriving it or capturing it through `$(...)`, which
# is lossy for any argument containing whitespace and walks straight back
# into the hazard below. The caller's whole job is
# `exec docker "${HIB_SESSION_ARGV[@]}"` and nothing else — this file never
# calls `exec` itself.
#
# Callers are expected to have already sourced lib/log.sh, lib/shape.sh,
# lib/config.sh, lib/preflight.sh and lib/box.sh, in that order — matching
# the convention those files already establish. This file does not
# re-source any of them, and does not call hib_config_generate itself:
# hib_box_ensure_running (lib/box.sh) already regenerated settings.json/
# mcp.json, on both the create and the start path, before any `docker`
# argument here is assembled. Calling it again would re-resolve and
# re-mutate the HIB_SHAPE_* globals underneath this file.
#
# --- the $(...)-under-set-e hazard (docs/near-misses.md #8) ----------------
#
# Sharper here than in lib/box.sh: every `$(...)` below is a LIVE `docker
# exec` into the box, not a local computation, and a silently-swallowed
# failure means a launcher that reports success and attaches nothing (that
# entry's own words, about this section specifically). Every substitution
# is guarded with an explicit `|| die` at the point it is captured.
#
# --- 5.3a: resolving the box's real shell PATH ------------------------------
#
# Claude Code's Bash tool takes its PATH from the container's PROCESS
# environment, not from `.bashrc` — so ADR-0005's BASH_ENV alone leaves a
# session unable to run a tool a PREVIOUS session installed (box-image
# spec, "The tool survives leaving and re-entering the box"; task 3.4 was
# blocked on exactly this). The fix is to capture the box's actual PATH at
# launch and pass it in explicitly via `docker exec -e PATH=…`.
#
# Measured live, 2026-08-15 (DEVLOG section 5, `5.0`/`5.3a`; agents run
# sandboxed and cannot reach the Docker socket themselves, so re-deriving
# this is not possible here — it is not re-measured, only encoded):
#
#   docker exec … printenv PATH          the raw process env, no shell —
#                                         missing everything an installer
#                                         appended to .bashrc
#   docker exec … bash -c  'printf %s "$PATH"'   correct: non-interactive,
#                                         non-login bash sources BASH_ENV
#                                         (.bashrc, ADR-0005) exactly once,
#                                         which is precisely where a
#                                         third-party installer appends
#   docker exec … bash -lc 'printf %s "$PATH"'   WRONG, in three ways at
#                                         once, not merely redundant:
#                                         (1) duplicates entries — Debian's
#                                         ~/.profile sources ~/.bashrc, so
#                                         the login path reaches it twice;
#                                         (2) silently DROPS
#                                         /usr/local/sbin, /usr/sbin, /sbin
#                                         — directories the container's own
#                                         Dockerfile `ENV PATH` provides —
#                                         because /etc/profile RESETS PATH
#                                         to Debian's login default for a
#                                         non-root user rather than
#                                         augmenting what it inherited, so a
#                                         session launched that way loses
#                                         capability it should have had and
#                                         nothing announces it; (3) adds
#                                         /usr/local/games:/usr/games, noise
#                                         at best.
#
# `bash -c` is a clean superset of the raw process env, in the right order.
# DO NOT "simplify" this to `bash -lc` — it is the wrong flag, not a
# stricter one. See the DEVLOG for the end-to-end proof (`docker exec -e
# PATH=<captured> <box> claude --version` against the captured value).
#
# --- Root refusal (session-launcher spec, "Root launch is refused") --------
#
# Claude Code refuses `--dangerously-skip-permissions` outright at uid 0
# (ADR-0005/ADR-0006, verified live in the spike). The base image this
# project owns never runs as root, but a PROJECT Dockerfile is free to
# `USER root` (box-image spec allows per-project image extension), so this
# is reachable, not theoretical, and the launcher must refuse it itself
# rather than let the CLI fail confusingly after a container has already
# been created and started.

# hib_session_argv BOX [claude-args...]
# Populates the global array HIB_SESSION_ARGV with a full `docker`
# argument list — `exec -it … -- <container> claude …` — ready for a caller
# to run as `exec docker "${HIB_SESSION_ARGV[@]}"`. Requires a prior
# hib_shape_resolve for BOX (same guard convention as lib/box.sh/
# lib/config.sh) and a container that is already created and running
# (hib_box_ensure_running); this function does not create or start
# anything.
hib_session_argv() {
  local box=$1
  shift
  [[ "${HIB_SHAPE_BOX:-}" == "$box" ]] ||
    die "session launch requested for box '$box' but the last hib_shape_resolve was for '${HIB_SHAPE_BOX:-<none>}'"

  local name
  name=$(hib_box_container_name "$box") || die "could not resolve the container name for box '$box'"

  local uid
  uid=$(docker exec -- "$name" id -u) || die "could not determine box '$box''s effective user (docker exec failed)"
  [[ "$uid" != "0" ]] ||
    die "box '$box' would run Claude Code as uid 0 (root); refusing, because Claude Code rejects --dangerously-skip-permissions as root. Give the project's Dockerfile a non-root USER."

  local path
  path=$(docker exec -- "$name" bash -c 'printf %s "$PATH"') ||
    die "could not resolve box '$box''s shell PATH (docker exec failed)"
  [[ -n "$path" ]] ||
    die "box '$box' resolved an empty \$PATH; refusing to launch a session that could resolve no tools"

  local settings_container mcp_container
  settings_container=$(hib_config_settings_container_path) || die "could not resolve settings.json's container path"
  mcp_container=$(hib_config_mcp_container_path) || die "could not resolve mcp.json's container path"

  # -it is unconditional (ADR-0003 verbatim) — no conditional -t fallback:
  # a session that silently loses its TTY half-works, which is worse than a
  # clean failure and is exactly the invisible-mistake class this block
  # exists to avoid.
  HIB_SESSION_ARGV=(
    exec -it
    -e "PATH=$path"
    -w "$HIB_SHAPE_PROJECT_CONTAINER"
    -- "$name"
    claude --dangerously-skip-permissions
    --settings "$settings_container"
    --mcp-config "$mcp_container" --strict-mcp-config
  )
  HIB_SESSION_ARGV+=("$@")
}
