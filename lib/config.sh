#!/usr/bin/env bash
# hack-in-a-box — generated Claude Code config, from a box's resolved shape
# (box-shape spec, task 4.4, ADR-0004).
#
# ADR-0004 fixes two container paths, both reached through one read-only
# directory mount at /run/hackinabox (corrected 2026-08-15 — see "A
# single-FILE bind mount does not survive `mktemp`+`mv`" below):
#
#   /run/hackinabox/settings.json   -> claude --settings
#   /run/hackinabox/mcp.json        -> claude --mcp-config --strict-mcp-config
#
# The mount point itself lives in exactly one place, hib_config_container_dir,
# below; hib_config_settings_container_path and hib_config_mcp_container_path
# compose the two file paths from it rather than repeating the literal.
# lib/shape.sh's invariant — "the only way a container path is produced is
# hib_shape_container_path" — carries an explicit exception for these three,
# because they are ADR-0004 constants, not a mirror of a host path the way
# every other opening's container path is. Callers (section 5) must call
# these accessors rather than writing the literal.
#
# Both are generated on the HOST from a box's resolved shape (lib/shape.sh)
# and regenerated on every start, so the shape file stays the single source
# of truth and no stale copy survives inside a box. This module only
# produces the two files on disk and reports where they are; wiring them
# into an actual `docker run`/`docker exec` invocation (mounting them at the
# fixed container paths above) is 5.2/5.3's job, not this file's.
#
# Like lib/shape.sh, callers are expected to have already sourced
# lib/log.sh (for `die`) and lib/shape.sh (for `hib_shape_validate_name`,
# `hib_shape_resolve` and the HIB_SHAPE_* result contract) — this file does
# not re-source either itself, matching the convention lib/shape.sh already
# established.
#
# --- Where generated files live on the host --------------------------------
#
# $HOME/.hackinabox/boxes/<name>.sh holds the Product Owner's human-authored
# declaration (ADR-0003); nothing this project writes itself may share that
# directory. Generated output goes to $HOME/.hackinabox/run/<name>/ instead
# — named to mirror the fixed container mount point (/run/hackinabox/), so
# the host/container correspondence is visible at a glance rather than only
# documented. It sits under ~/.hackinabox/, so it is outside every writable
# path a session has (ADR-0004).
#
# The directory itself — not the two files individually — is what gets
# bind-mounted into a box, read-only, at hib_config_container_dir. A prior
# version of this comment said only the two files were ever individually
# mounted; that was wrong (docs/near-misses.md #9, "A single-FILE bind mount
# does not survive `mktemp`+`mv`" in docs/architecture-notes.md) and cost a
# launcher that intermittently failed to start. One consequence of the
# directory mount, worth recording rather than rediscovering as a surprise:
# hib_config_write's stray `.tmp.*` leftovers (deliberately left unswept —
# see that function below) become visible inside the box too, read-only.
# Harmless — it is this project's own content, already fully derivable from
# the two real files — but it is now part of what a box can see.
#
# --- What settings.json contains --------------------------------------------
#
# `{"skipDangerousModePermissionPrompt": true}` — corrected 2026-08-15 after
# `5.0` (DEVLOG, section 5) measured live against a real session that
# `--settings` MERGES with the box's own `~/.claude/settings.json`; the
# flag's file wins on a conflicting key, and a key present only in `$HOME`
# survives. A prior version of this comment argued the generated `{}` was
# "the fully-determined content given what the shape currently declares" —
# under merge semantics that reasoning does not hold: a file naming no keys
# changes no behaviour, so the mount would cost a bind mount and buy
# nothing. `skipDangerousModePermissionPrompt` is not shape-dependent (it
# does not come from project/readonly_mounts/host_mcp/ssh_agent the way
# mcp.json's entries do); it is a property of every box launched with
# `--dangerously-skip-permissions` (5.3), so this generator is entitled to
# invent it outright rather than derive it from HIB_SHAPE_*. `5.0` measured,
# in both directions, that the mounted file's own copy of the key suffices
# to suppress the bypass-permissions confirmation for a box whose `$HOME`
# lacks it — the claim `5.3` actually depends on, not merely that `$HOME`'s
# own copy works. The file is still generated and mounted fresh on every
# start, per ADR-0004, so `--settings` always resolves to a file this
# project controls rather than whatever the project directory or Claude
# Code's own defaults would otherwise supply.
#
# --- mcp.json ----------------------------------------------------------------
#
# One entry per declared host_mcp pair, as a remote HTTP MCP server — the
# only kind box-shape declares (host-mcp-bridge spec: "HTTP MCP servers on
# the host"):
#
#   {"mcpServers": {"<name>": {"type": "http", "url": "<url>"}}}
#
# The URL is whatever the shape file declared verbatim (ADR-0003's worked
# example already writes the full http://host.docker.internal:... form) —
# this module does not construct or validate host.docker.internal
# addressing itself, by design: ADR-0003 fixes host_mcp entries as carrying
# the full URL, so the shape file supplies host.docker.internal addressing
# and there is no translation step anywhere in the launcher. This module's
# job is only to carry the declared entries through into the file Claude
# Code reads.
#
# Built with jq rather than hand-rolled string escaping: host_mcp entries
# are free-form Product Owner text (lib/shape.sh only requires "name=url",
# not a restricted character set), and jq is assumed present on this host —
# already relied on by the gates to validate JSON output.
#
# A missing jq does NOT fail loudly on its own, and every jq call below is
# guarded with an explicit `|| die` rather than left to bare `set -e`
# propagation. This is not decorative: `x=$(cmd)` inside a function that is
# itself invoked via ANOTHER command substitution runs with errexit OFF for
# everything except that inner subshell's own last command, because bash
# does not inherit -e into a `$(...)` subshell unless `shopt -s
# inherit_errexit` (bash 4.4+) is set, which nothing in this codebase does.
# A failing `jq` partway through a multi-line function body can therefore
# be silently swallowed by whatever command happens to run last (here,
# `printf`), and the *caller* observes a clean exit 0 with `json` quietly
# holding empty/garbage. Confirmed directly, independent of jq, with a
# minimal repro (nested command substitutions, no external command at
# all — just one that returns non-zero) before trusting this explanation.
# This is NOT the well-known `local x=$(cmd)` footgun; declaring on its own
# line does not fix it here, because the failure is masked one level
# further out, not by `local` swallowing the immediate status. The same
# reasoning is why every `x=$(...)` in this file that feeds a later
# `hib_config_write`/`printf` call is guarded with `|| die` below, not just
# the two `jq` sites — this file's own accessors (hib_config_settings_path,
# hib_config_mcp_path) are meant to be composed by future callers (5.x),
# almost certainly via `$(...)`, so the guard has to hold regardless of how
# deeply a caller ends up nesting them, not just for how this file happens
# to call itself today.

# hib_config_dir BOX
# Host directory for BOX's generated config. Validates BOX the same way
# hib_shape_file validates before turning a box name into a path — this is
# a second place a box name becomes a filesystem path, so it gets the same
# check rather than trusting an already-validated caller.
hib_config_dir() {
  local box=$1
  hib_shape_validate_name "$box"
  printf '%s\n' "$HOME/.hackinabox/run/$box"
}

# hib_config_settings_path BOX / hib_config_mcp_path BOX
# Host paths to BOX's generated settings.json / mcp.json.
hib_config_settings_path() {
  local box=$1 dir
  dir=$(hib_config_dir "$box") || die "could not resolve the config directory for box '$box'"
  printf '%s/settings.json\n' "$dir"
}

hib_config_mcp_path() {
  local box=$1 dir
  dir=$(hib_config_dir "$box") || die "could not resolve the config directory for box '$box'"
  printf '%s/mcp.json\n' "$dir"
}

# hib_config_known_hosts_path BOX
# Host path to BOX's generated known_hosts (section 6, ssh_agent=yes only).
# Written by hib_config_generate as a copy of the HOST's own
# $HOME/.ssh/known_hosts, so host-key verification passes on a box's first
# git push over the forwarded agent (session-git-access spec) without ever
# mounting ~/.ssh itself — near-miss #9 forbids a single-FILE bind mount of
# known_hosts, since ssh-keygen -R rewrites it via mktemp+mv, so instead
# this file rides inside the config directory's existing directory mount
# (hib_config_container_dir), which does survive that rename.
hib_config_known_hosts_path() {
  local box=$1 dir
  dir=$(hib_config_dir "$box") || die "could not resolve the config directory for box '$box'"
  printf '%s/known_hosts\n' "$dir"
}

# hib_config_gitconfig_path BOX
# Host path to BOX's generated gitconfig (session-git-access spec).
# Written by hib_config_generate as a wholesale, byte-exact copy of the
# HOST's own $HOME/.gitconfig, unconditionally (not gated on ssh_agent —
# identity is independent of the credential path; see hib_config_generate's
# own comment for why the known_hosts analogy misleads here) — near-miss
# #9 forbids a single-FILE bind mount of a file `git config --global`
# rewrites via lock-file plus rename, so instead this file rides inside
# the config directory's existing directory mount
# (hib_config_container_dir), which does survive that rename.
hib_config_gitconfig_path() {
  local box=$1 dir
  dir=$(hib_config_dir "$box") || die "could not resolve the config directory for box '$box'"
  printf '%s/gitconfig\n' "$dir"
}

# hib_config_container_dir
# The fixed container-side mount point ADR-0004 names for a box's whole
# generated config directory — the single literal every other accessor in
# this section composes from, rather than each repeating "/run/hackinabox"
# on its own. Unlike every other container path in this project
# (lib/shape.sh's hib_shape_container_path), this is NOT the mirror of a
# host path — it is a constant regardless of which box or where its
# generated files live on the host.
hib_config_container_dir() {
  printf '%s\n' "/run/hackinabox"
}

# hib_config_settings_container_path / hib_config_mcp_container_path
# The fixed container-side paths ADR-0004 names for settings.json/mcp.json,
# composed from hib_config_container_dir rather than repeating the mount
# point literal. A caller pairs these with the host paths above rather than
# writing "/run/hackinabox/..." itself.
hib_config_settings_container_path() {
  local dir
  dir=$(hib_config_container_dir) || die "could not resolve the container config directory"
  printf '%s/settings.json\n' "$dir"
}

hib_config_mcp_container_path() {
  local dir
  dir=$(hib_config_container_dir) || die "could not resolve the container config directory"
  printf '%s/mcp.json\n' "$dir"
}

# hib_config_known_hosts_container_path
# The fixed container-side path for BOX's generated known_hosts, composed
# from hib_config_container_dir like its two siblings above.
hib_config_known_hosts_container_path() {
  local dir
  dir=$(hib_config_container_dir) || die "could not resolve the container config directory"
  printf '%s/known_hosts\n' "$dir"
}

# hib_config_gitconfig_container_path
# The fixed container-side path for BOX's generated gitconfig, composed
# from hib_config_container_dir like its siblings above.
hib_config_gitconfig_container_path() {
  local dir
  dir=$(hib_config_container_dir) || die "could not resolve the container config directory"
  printf '%s/gitconfig\n' "$dir"
}

# hib_config_write DEST CONTENT
# Writes CONTENT to DEST atomically: a temp file in DEST's own directory,
# then a rename, so nothing reading DEST (or a `docker run` racing this
# regeneration) ever observes a partially-written file. The temp file is
# created inside DEST's directory rather than under a system tmp dir so the
# rename is same-filesystem and therefore atomic. Not meant to be called
# via `$(...)` itself (it has no meaningful stdout) — keep it that way, or
# its own `dirname`/`mktemp` substitutions below become subject to the same
# nesting hazard documented above.
hib_config_write() {
  local dest=$1 content=$2
  local dir tmp
  dir=$(dirname -- "$dest") || die "dirname failed for '$dest'"
  mkdir -p -- "$dir"
  # No '--' here: BSD chmod (this file runs on the macOS host, per the
  # Makefile's host/container split) rejects it outright ("illegal option
  # -- -"), unlike mkdir/mv/mktemp above and below, which all accept it.
  # Not a traversal risk regardless — $dir is always $HOME/.hackinabox/run/
  # plus an already-validated box name, so it can never start with '-'.
  chmod 700 "$dir"
  # Deliberately no stale-.tmp.* sweep here: two overlapping calls (e.g.
  # two terminals attached to the same long-lived box, both triggering a
  # start-time regeneration) would let one call's sweep delete the other's
  # still-in-flight temp file, turning its `mv` below into an unnamed raw
  # failure instead of this project's own diagnostics. mktemp's names are
  # unique, so leftovers never collide or get read back — they only
  # accumulate, a cosmetic cost accepted on purpose. Do not re-add this.
  tmp=$(mktemp -- "$dir/.tmp.XXXXXX") || die "mktemp failed in '$dir'"
  printf '%s\n' "$content" >"$tmp"
  mv -f -- "$tmp" "$dest"
}

# hib_config_copy SRC DEST
# Copies SRC to DEST atomically and byte-exact — a sibling to
# hib_config_write for content this project must not normalise. SRC is
# arbitrary host content (a Product Owner's ~/.gitconfig) that a caller
# needs to reach the box unchanged; hib_config_write's `printf '%s\n'
# "$content"` round-trip (every caller feeding it `$(cat ...)`, which
# strips trailing newlines) would silently rewrite it. Same directory,
# same atomicity rationale as hib_config_write: a temp file in DEST's own
# directory, then a same-filesystem rename, so nothing reading DEST (or a
# `docker run` racing this regeneration) ever observes a partial copy.
hib_config_copy() {
  local src=$1 dest=$2
  local dir tmp
  dir=$(dirname -- "$dest") || die "dirname failed for '$dest'"
  mkdir -p -- "$dir"
  # No '--' here: BSD chmod (this file runs on the macOS host, per the
  # Makefile's host/container split) rejects it outright ("illegal option
  # -- -"), unlike mkdir/mv/mktemp above and below, which all accept it.
  # Not a traversal risk regardless — $dir is always $HOME/.hackinabox/run/
  # plus an already-validated box name, so it can never start with '-'.
  chmod 700 "$dir"
  # Same directory, same hazard, same rule: deliberately no stale-.tmp.*
  # sweep here either. See hib_config_write's "Do not re-add this" note
  # above — it applies verbatim to this mktemp too.
  tmp=$(mktemp -- "$dir/.tmp.XXXXXX") || die "mktemp failed in '$dir'"
  cat -- "$src" >"$tmp" || die "could not read '$src'"
  mv -f -- "$tmp" "$dest"
}

# hib_config_mcp_json BOX
# Builds mcp.json's content from the HIB_SHAPE_MCP_NAME[]/HIB_SHAPE_MCP_URL[]
# globals a prior hib_shape_resolve call left behind (lib/shape.sh) — the
# same result-contract convention that file already establishes for its own
# callers. BOX is not used to look anything up; it exists so this function
# can verify it is rendering the box the caller thinks it is, rather than
# trusting that HIB_SHAPE_* is still whoever resolved last.
#
# Without that check, the only thing standing between "no prior resolve"
# and "the wrong box's servers" was `set -u` on a never-declared array — an
# accident, not a contract. Forced both directions: no prior resolve dies
# on an unbound variable with no diagnostic naming the problem; arrays
# declared but empty (what any prior resolve of an MCP-less box leaves
# behind) returns exit 0 with a plausible, valid, wrong document. Neither
# is a live defect today (hib_config_generate always resolves BOX
# immediately before calling this), but nothing enforced the ordering.
hib_config_mcp_json() {
  local box=$1
  [[ "${HIB_SHAPE_BOX:-}" == "$box" ]] ||
    die "mcp.json requested for box '$box' but the last hib_shape_resolve was for '${HIB_SHAPE_BOX:-<none>}'"

  local json
  json=$(jq -n '{"mcpServers": {}}') || die "jq failed to build the base mcp.json document"

  local i
  for ((i = 0; i < ${#HIB_SHAPE_MCP_NAME[@]}; i++)); do
    json=$(jq --arg name "${HIB_SHAPE_MCP_NAME[$i]}" \
      --arg url "${HIB_SHAPE_MCP_URL[$i]}" \
      '.mcpServers[$name] = {type: "http", url: $url}' <<<"$json") ||
      die "jq failed to add MCP server '${HIB_SHAPE_MCP_NAME[$i]}' to mcp.json"
  done

  printf '%s' "$json"
}

# hib_config_generate BOX
# Resolves BOX's shape and (re)writes its settings.json and mcp.json on the
# host, ready to be bind-mounted read-only at the fixed container paths
# ADR-0004 names. Does not touch Docker — 5.2/5.3 call this before a
# `docker run`/`docker exec` and mount what it wrote; this function's job
# ends at "the files are on disk and correct".
hib_config_generate() {
  local box=$1
  hib_shape_resolve "$box"

  local settings_path mcp_path mcp_content
  settings_path=$(hib_config_settings_path "$box") || die "could not resolve settings.json's path for box '$box'"
  mcp_path=$(hib_config_mcp_path "$box") || die "could not resolve mcp.json's path for box '$box'"
  mcp_content=$(hib_config_mcp_json "$box") || die "could not build mcp.json's content for box '$box'"

  hib_config_write "$settings_path" '{"skipDangerousModePermissionPrompt": true}'
  hib_config_write "$mcp_path" "$mcp_content"

  local known_hosts_path
  known_hosts_path=$(hib_config_known_hosts_path "$box") || die "could not resolve known_hosts's path for box '$box'"
  if [[ "$HIB_SHAPE_SSH_AGENT" == "yes" ]]; then
    local known_hosts_content
    # An absent host known_hosts is not a broken launch (§4's rule: a
    # mechanism earns a constraint only against a caller that exists
    # today) -- write an empty file and let ssh warn, rather than trust,
    # on a first unknown host, same as it would with no file at all.
    known_hosts_content=""
    if [[ -f "$HOME/.ssh/known_hosts" ]]; then
      known_hosts_content=$(cat -- "$HOME/.ssh/known_hosts") || die "could not read $HOME/.ssh/known_hosts"
    fi
    hib_config_write "$known_hosts_path" "$known_hosts_content"
  else
    # Same principle as gitconfig below: a regenerated directory never
    # carries a file the host no longer has. A box that stops declaring
    # ssh_agent="yes" must not keep serving a stale copy of the host's
    # ~/.ssh/known_hosts out of a directory still mounted read-only into
    # every later start.
    rm -f -- "$known_hosts_path"
  fi

  # gitconfig: unconditional, NOT gated on ssh_agent — identity is
  # independent of the credential path (known_hosts serves pushing;
  # this serves committing, which every box does). Unlike known_hosts,
  # an absent host file writes no file at all rather than an empty one,
  # so an empty $HOME/.gitconfig is never seeded (session-git-access
  # spec: "a host with no git configuration SHALL NOT cause a box to
  # fail", and an absent host file is not the same case as an empty
  # one). A stale gitconfig from an earlier start, when the host file
  # has since gone, is removed so a regenerated directory never carries
  # a file the host no longer has.
  local gitconfig_path
  gitconfig_path=$(hib_config_gitconfig_path "$box") || die "could not resolve gitconfig's path for box '$box'"
  if [[ -f "$HOME/.gitconfig" ]]; then
    hib_config_copy "$HOME/.gitconfig" "$gitconfig_path"
  else
    rm -f -- "$gitconfig_path"
  fi
}
