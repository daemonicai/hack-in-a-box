#!/usr/bin/env bash
# hack-in-a-box — preflight checks (session-launcher spec, task 5.1).
#
# "The launcher fails fast and readably": every check here runs BEFORE a
# container is created, started, or attached to, and each dies naming the
# specific problem rather than letting a `docker` call fail confusingly
# later or a session start against a shape it cannot actually honour.
#
# Four checks, in the order hib_preflight runs them:
#
#   1. the container runtime is reachable at all (`docker info`)
#   2. `jq` is on PATH — lib/config.sh depends on it at runtime, and a
#      missing jq must fail here, not mid-generation
#   3. every host path the shape declares (project, readonly_mounts) exists
#   4. if the shape declares ssh_agent=yes, the HOST's own SSH agent holds
#      at least one identity (session-git-access spec)
#
# Callers are expected to have already sourced lib/log.sh (for `die`) and
# lib/shape.sh (for hib_shape_resolve and the HIB_SHAPE_* result contract),
# matching the convention lib/shape.sh and lib/config.sh already establish.
# This file does not re-source either itself.
#
# --- the $(...)-under-set-e hazard (docs/near-misses.md #8) ----------------
#
# Bash does not propagate a failing command's status out of a command
# substitution subshell under `set -e` unless that subshell's own LAST
# command also fails, and `die`'s `exit` only terminates the substitution
# subshell, not the caller. The checks below avoid the hazard structurally
# rather than by vigilance: every exit-status check here is a DIRECT command
# (`cmd || ...`, or a bare `case` on `$?` captured immediately after), never
# a command whose exit status is buried inside a `$(...)` a caller could
# swallow. This file uses zero `$(...)` command substitutions — it has no
# need to resolve a box's container name or capture any command's output,
# so the hazard does not arise here at all, by construction rather than by
# discipline.

# hib_preflight_docker
# "Container runtime unavailable" scenario: `docker info` talks to the
# daemon, not just the client, so a dead socket is caught here rather than
# surfacing later as a confusing failure from `docker run`/`docker exec`.
# No `$(...)`: we only need the exit status, not any output.
hib_preflight_docker() {
  docker info >/dev/null 2>&1 ||
    die "the container runtime is not running (the docker socket could not be reached); start it and try again"
}

# hib_preflight_jq
# lib/config.sh's hib_config_generate depends on jq at runtime (every
# mcp.json entry is built with it) but has never itself checked for it —
# that job belongs here, so a missing jq is reported before generation
# ever starts rather than mid-way through with two bare "command not
# found" lines and a silently-empty mcp.json (docs/near-misses.md #8).
hib_preflight_jq() {
  command -v jq >/dev/null 2>&1 ||
    die "'jq' is required but was not found on PATH; install it and try again"
}

# hib_preflight_mounts BOX
# "A declared mount is missing" scenario. Reads HIB_SHAPE_MISSING, which
# already covers the project directory as well as every readonly_mounts
# entry (lib/shape.sh) — hib_shape_resolve only RECORDS a missing path;
# turning that into a failure is this function's job, not shape.sh's.
#
# The BOX == HIB_SHAPE_BOX guard is the same convention lib/config.sh's
# hib_config_mcp_json establishes: without it, the only thing standing
# between "no prior resolve" and "the wrong box's missing-mounts list" is
# `set -u` on a never-declared array, which is an accident, not a contract.
hib_preflight_mounts() {
  local box=$1
  [[ "${HIB_SHAPE_BOX:-}" == "$box" ]] ||
    die "mount check requested for box '$box' but the last hib_shape_resolve was for '${HIB_SHAPE_BOX:-<none>}'"

  [[ ${#HIB_SHAPE_MISSING[@]} -eq 0 ]] ||
    die "declared path(s) not found on host: ${HIB_SHAPE_MISSING[*]}"
}

# hib_preflight_ssh_agent BOX
# "An unusable git credential is reported before a session starts"
# (session-git-access spec). Only checked when the resolved shape declares
# ssh_agent=yes — a box that does not forward the agent has nothing to
# check here. This runs against the HOST's own agent (ADR-0002: the
# launcher runs on the host; the box only ever sees the forwarded socket),
# so no container needs to exist yet for this check to be meaningful.
#
# `ssh-add -l` distinguishes three states by exit status, and the spec
# requires two of them to read as different messages because they have
# different fixes: 0 = has an identity, 1 = agent reachable but empty
# (`ssh-add` a key), 2 = agent unreachable (none running / $SSH_AUTH_SOCK
# unset). Captured as `cmd || var=$?`, never `$(...)` — under `set -e` a
# bare failing command not part of a conditional would abort the script
# before the exit status could even be read.
hib_preflight_ssh_agent() {
  local box=$1
  [[ "${HIB_SHAPE_BOX:-}" == "$box" ]] ||
    die "ssh agent check requested for box '$box' but the last hib_shape_resolve was for '${HIB_SHAPE_BOX:-<none>}'"

  [[ "$HIB_SHAPE_SSH_AGENT" == "yes" ]] || return 0

  local status=0
  ssh-add -l >/dev/null 2>&1 || status=$?
  case "$status" in
    0) ;;
    1) die "box declares ssh_agent=yes but the host SSH agent holds no identity; run 'ssh-add' to add one" ;;
    2) die "box declares ssh_agent=yes but no host SSH agent could be reached (is one running?)" ;;
    *) die "box declares ssh_agent=yes but 'ssh-add -l' failed unexpectedly (exit $status)" ;;
  esac
}

# hib_preflight BOX
# Runs every check above, in order, and is the single entry point a caller
# uses. Resolves BOX's shape itself (the "resolve and run preflight first"
# step lib/config.sh's ordering note requires) so a caller never has to
# choose which of hib_shape_resolve/hib_preflight to call first — there is
# only one call. Docker and jq are checked before the shape file is even
# read: neither depends on it, and failing on them first means a box with
# no docker running never pays the cost of resolving a shape it cannot use
# yet anyway.
hib_preflight() {
  local box=$1
  hib_preflight_docker
  hib_preflight_jq
  hib_shape_resolve "$box"
  hib_preflight_mounts "$box"
  hib_preflight_ssh_agent "$box"
}
