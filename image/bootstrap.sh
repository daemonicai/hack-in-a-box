#!/usr/bin/env bash
# Idempotent $HOME bootstrap for hack-in-a-box (ADR-0005). Safe to run any
# number of times, and — since block 3.1 — safe to run against a live,
# persisted volume: every write to a file that may already carry a
# session's own content goes through atomic_write (temp file + `mv -f`), and
# .bashrc, ~/.hackinabox/env.sh and ~/.claude/CLAUDE.md are all regenerated
# above a marker line on every run while everything from the marker down is
# preserved verbatim — never guessed at, never silently discarded.
#
# Run at image build time (block 2.1-2.5) so a freshly created box's $HOME
# starts out correct, and again on every container start (block 3.1, via
# image/entrypoint.sh) so an existing box catches up — a named volume seeds
# from the image only on first creation, so nothing here can assume a fresh
# $HOME.
#
# .bashrc's restructure has three states, not two — collapsing the last two
# is what an earlier version of this script got wrong, silently discarding a
# session's tool lines the moment the marker went missing from an
# already-bootstrapped box:
#   1. No .bashrc.debian yet: first run. The whole current .bashrc IS
#      Debian's stock body (nothing has appended to it under this scheme
#      before), so it becomes .bashrc.debian verbatim and the new .bashrc's
#      tail starts empty.
#   2. .bashrc.debian exists, the marker is present: normal repeat run.
#      Regenerate the head, preserve everything from the marker down.
#   3. .bashrc.debian exists, the marker is absent: .bashrc was damaged or
#      rewritten wholesale by something else, NOT a first run — the stock
#      body was already captured long ago and must never be re-derived from
#      this. A timestamped backup of what was found is kept, and the entire
#      current file is treated as the tail to preserve, not discarded.
# ~/.claude/CLAUDE.md shares the same head/marker/tail mechanism (state 1
# and state 3 collapse into one case for it, since there is no equivalent to
# .bashrc.debian to protect) — it is Claude Code's own user-memory path, so
# a session's or the Product Owner's own notes below the marker are exactly
# as durable as a session's own .bashrc tool lines.
set -euo pipefail

home_dir=${HOME:?HOME must be set}
config_dir=${CLAUDE_CONFIG_DIR:-$home_dir/.claude}
run_dir=${HIB_RUN_DIR:-/run/hackinabox}
bashrc="$home_dir/.bashrc"
bashrc_debian="$home_dir/.bashrc.debian"
bashrc_marker='# ---- installers append below this line ----'
claude_md_marker='<!-- ---- your own notes go below this line; bootstrap will not touch them ---- -->'
gitconfig_marker='# ---- your own git config goes below this line; bootstrap will not touch it ----'
claude_versions_dir="$home_dir/.local/share/claude/versions"
claude_bin_symlink="$home_dir/.local/bin/claude"

# atomic_write DEST — writes stdin to DEST via a temp file in DEST's own
# directory, then `mv -f`, so a process killed between the write and the
# rename leaves DEST exactly as it was, never half-written. Preserves DEST's
# existing permission mode if it has one — mktemp's own default, 0600, would
# otherwise silently narrow an existing file (e.g. .bashrc, typically 644)
# on every single run. A brand-new file is set to 644, matching what every
# other file this script creates would get under a normal umask.
#
# Every call site uses this as the last stage of a pipe (`... | atomic_write
# DEST`), which bash runs in a subshell — so cleanup-on-failure is a *local*
# EXIT trap set inside this function, not a variable shared with the caller:
# a trap set on a global here would be scoped to that subshell alone and
# never reach the parent script's own exit.
#
# The trap command is built with the path baked in at the point the trap is
# *set* (double-quoted, so `$tmp` expands immediately), not deferred to when
# it *fires*. A single-quoted `'rm -f -- "$tmp"'` looks equivalent but is
# not: under `set -e`, a failing command here unwinds this function's local
# scope before the deferred trap runs, and under `nounset` the trap's own
# `$tmp` reference then dies with "unbound variable" — so the `rm -f` it was
# there to run never executes, on exactly the failure path it exists for.
atomic_write() {
  local dest=$1
  local tmp mode

  tmp=$(mktemp "${dest}.XXXXXX")
  # Immediate expansion is the fix, not the bug SC2064 warns against here —
  # see the comment above this function.
  # shellcheck disable=SC2064
  trap "rm -f -- '$tmp'" EXIT

  if [ -e "$dest" ]; then
    mode=$(stat -c '%a' "$dest" 2>/dev/null || stat -f '%Lp' "$dest" 2>/dev/null || true)
  else
    mode=644
  fi
  if [ -n "$mode" ]; then
    chmod "$mode" "$tmp"
  fi

  cat >"$tmp"
  mv -f -- "$tmp" "$dest"
  trap - EXIT
}

seed_claude_json() {
  local path=$1
  if [ ! -f "$path" ]; then
    mkdir -p "$(dirname -- "$path")"
    printf '{}\n' >"$path"
  fi
}

# 2.4 — an installer-created ~/.claude/backups/ entry with no .claude.json
# beside it prints a three-line "configuration file not found ... a backup
# file exists" warning on every start. Seeding {} at both paths removes it.
seed_claude_json "$home_dir/.claude.json"
seed_claude_json "$config_dir/.claude.json"

# find_marker_line FILE MARKER
# Prints the 1-based line number of MARKER's first exact-line match in FILE,
# and returns success — or prints nothing and returns failure if FILE
# doesn't exist or MARKER isn't a whole line in it. Anchored to the whole
# line (grep -x), not a substring match, so a session's own text that merely
# contains the marker string (inside a quoted echo, say) can't be mistaken
# for the real one.
find_marker_line() {
  local file=$1
  local file_marker=$2
  [ -f "$file" ] || return 1
  grep -qxF -- "$file_marker" "$file" || return 1
  grep -nxF -- "$file_marker" "$file" | head -n 1 | cut -d: -f1
}

# regenerate_with_tail DEST HEAD_FUNC MARKER [NO_MARKER_TAIL]
# Writes DEST as HEAD_FUNC's output (which must end with MARKER as its own
# last line) followed by whatever must be preserved from DEST's current
# content: everything from MARKER onward, verbatim, if MARKER is found as a
# whole line. If it is not found, NO_MARKER_TAIL decides what the tail is:
#   whole (default) — the entire current file, verbatim — nothing already in
#     it is discarded, only relocated below a freshly regenerated head. Used
#     for a damaged/rewritten file, and for a file with no separate backup
#     to protect the way .bashrc.debian protects .bashrc's stock body.
#   empty — the tail is forced empty. Used only for .bashrc's genuine first
#     run: the caller has already consumed the whole current file into
#     .bashrc.debian itself, so it must not *also* survive here — that would
#     duplicate it rather than lose it, but it's still not the tail.
# A DEST that doesn't exist yet is always treated as having an empty tail
# regardless of NO_MARKER_TAIL. Written via atomic_write.
regenerate_with_tail() {
  local dest=$1
  local head_func=$2
  local file_marker=$3
  local no_marker_tail=${4:-whole}
  local marker_line=""

  if marker_line=$(find_marker_line "$dest" "$file_marker"); then
    :
  else
    marker_line=""
  fi

  {
    "$head_func"
    if [ -n "$marker_line" ]; then
      tail -n +"$((marker_line + 1))" "$dest"
    elif [ "$no_marker_tail" = whole ] && [ -f "$dest" ]; then
      cat -- "$dest"
    fi
  } | atomic_write "$dest"
}

bashrc_head() {
  cat <<'BASHRC'
# ~/.bashrc — hack-in-a-box
#
# Sourced by interactive shells AND, via BASH_ENV, by freshly started
# non-interactive shells (bash -c, bash -lc). It does NOT reach a session's
# own already-running tool shell — that shell's PATH comes from the
# container process environment at launch and stays fixed for the whole
# session; see the note in ~/.claude/CLAUDE.md. Debian's stock interactive
# setup lives in ~/.bashrc.debian and runs only when interactive — bash
# never sources .bashrc at all for a non-interactive shell, guard or no
# guard, which is why everything that must reach a fresh non-interactive
# shell lives below this point instead.
#
# Everything above this comment is regenerated on every container start.
# Everything from the marker line onward is preserved verbatim — it is a
# session's own property (installer-appended PATH exports and the like).
case $- in
*i*) [ -f "$HOME/.bashrc.debian" ] && . "$HOME/.bashrc.debian" ;;
esac

[ -f "$HOME/.hackinabox/env.sh" ] && . "$HOME/.hackinabox/env.sh"

# ---- installers append below this line ----
BASHRC
}

env_sh_head() {
  cat <<'ENVSH'
# ~/.hackinabox/env.sh — hack-in-a-box
#
# Sourced by .bashrc (see .bashrc's own head): reaches interactive shells
# and freshly started non-interactive ones (bash -c, bash -lc), not a
# session's own already-running tool shell. Use this for setup that an
# installer only PRINTS instead of appending to a file itself (some SDK
# installers do this).
#
# Everything above this line is regenerated on every container start.
# ---- installers append below this line ----
ENVSH
}

# Env exports for installers that only print instructions instead of
# appending anywhere — see env_sh_head above and the note it points to in
# ~/.claude/CLAUDE.md. Same regenerated-head / preserved-tail treatment as
# .bashrc and CLAUDE.md: a session's own appended exports survive, and a
# template change in a rebuilt image still reaches an existing box.
mkdir -p "$home_dir/.hackinabox"
# Shares .bashrc's marker text deliberately — same literal string in both
# generated files, and there's no reason for the two to differ.
regenerate_with_tail "$home_dir/.hackinabox/env.sh" env_sh_head "$bashrc_marker"

# prune_bashrc_backups — keeps only the most recent BASHRC_BACKUPS_KEEP
# .bashrc.pre-repair.* files. State-3 repairs should be rare, but a box's
# lifetime is unbounded, and these are a diagnostic trail, not load-bearing
# state — nothing should own an ever-growing pile of them.
bashrc_backups_keep=5
prune_bashrc_backups() {
  local -a backups
  local count i

  mapfile -t backups < <(find "$home_dir" -maxdepth 1 -name '.bashrc.pre-repair.*' | sort)
  count=${#backups[@]}
  if [ "$count" -gt "$bashrc_backups_keep" ]; then
    for ((i = 0; i < count - bashrc_backups_keep; i++)); do
      rm -f -- "${backups[$i]}"
    done
  fi
}

# 2.5 / 3.1-3.2 — restructures .bashrc so BASH_ENV can source it safely from
# every shell kind. See the three-state discussion at the top of this file.
restructure_bashrc() {
  local marker_line=""
  local had_debian=false
  local backup

  if [ -f "$bashrc_debian" ]; then
    had_debian=true
  fi

  if marker_line=$(find_marker_line "$bashrc" "$bashrc_marker"); then
    :
  else
    marker_line=""
  fi

  if [ "$had_debian" = false ]; then
    # State 1 — nothing has captured Debian's stock body yet. Whatever is
    # in .bashrc right now IS that stock body — never a tool-installer
    # tail, since bootstrap has never run against this $HOME before. (The
    # marker-present sub-case below is a defensive fallback, not an
    # expected path: it would mean .bashrc.debian was removed from a box
    # that HAD already been restructured. Only the portion that predates
    # the marker is eligible to seed the backup in that case — the tail
    # from the marker down is still preserved normally, below.)
    if [ -n "$marker_line" ]; then
      head -n "$((marker_line - 1))" "$bashrc" | atomic_write "$bashrc_debian"
    elif [ -f "$bashrc" ]; then
      cat -- "$bashrc" | atomic_write "$bashrc_debian"
    else
      : | atomic_write "$bashrc_debian"
    fi
    # The whole pre-marker content was just consumed into .bashrc.debian
    # above — it must not also become .bashrc's own tail, or it would be
    # duplicated rather than relocated. "empty" only takes effect when no
    # marker was found; the marker-present sub-case still preserves its
    # tail via the marker path in regenerate_with_tail regardless.
    regenerate_with_tail "$bashrc" bashrc_head "$bashrc_marker" empty
  else
    if [ -z "$marker_line" ] && [ -f "$bashrc" ]; then
      # State 3 — .bashrc.debian already exists, so this box has been
      # bootstrapped before, yet the marker is gone: .bashrc was damaged or
      # rewritten wholesale (a session's `>` instead of `>>`, a tool that
      # regenerates it from scratch), not a fresh box. .bashrc.debian must
      # never be re-derived from this — it might not be Debian's stock
      # body at all any more — so keep a timestamped copy of what was
      # found, purely so a human can inspect it, and let
      # regenerate_with_tail below fold the *entire* current file into the
      # new tail rather than discarding it. mktemp, not a bare date-stamped
      # name: two repairs landing in the same UTC second would otherwise
      # silently clobber each other (reproduced) — the live .bashrc is
      # correct either way, but the diagnostic trail would lose one.
      backup=$(mktemp "$home_dir/.bashrc.pre-repair.$(date -u +%Y%m%dT%H%M%SZ).XXXXXX")
      cp -- "$bashrc" "$backup"
      prune_bashrc_backups
    fi
    # State 2 (marker present) or the state-3 repair just backed up above —
    # both preserve whatever isn't captured by the marker split.
    regenerate_with_tail "$bashrc" bashrc_head "$bashrc_marker"
  fi
}

restructure_bashrc

# 3.3 — the box contract, at the path Claude Code itself treats as
# user-level memory. Regenerated above the marker on every run, exactly like
# .bashrc's head, so an updated contract in a rebuilt image reaches an
# existing box; everything a session or the Product Owner writes below the
# marker is preserved verbatim, exactly like .bashrc's tail — this file is
# not the bootstrap's alone to own once a human or a session has written to
# it.
claude_md_head() {
  cat <<'CLAUDEMD'
# This box

You are running inside a **hack-in-a-box** container. It exists so you can work without being asked
for permission: the container is the boundary, so nothing you do here needs approval.

## What you can do freely

- **Install anything.** You have passwordless `sudo`, so `apt-get install` works, as do `curl | bash`
  installers. No need to ask. Run `sudo apt-get update` before the *first* `apt-get install` of a
  session — this image ships with no cached package lists, so an install without it first fails with
  "Unable to locate package".
- **Write to the project.** You have exactly one writable directory: the project you are working on.
  Everything else is either absent or mounted read-only.

## What persists

- **`$HOME` survives everything** — restart and rebuild alike. Session state, caches, and anything
  installed under `$HOME` stay put.
- **Everything outside `$HOME` survives a restart but is reset by a rebuild.** So a `sudo apt-get
  install` lasts until the box is next rebuilt.
- If a tool should be permanent, **edit the project's `Dockerfile` and tell the human** — that is how
  you request it. Editing the file changes nothing on its own; a human rebuild applies it.

## What you cannot change

The box's **shape** is fixed from outside and cannot be altered from in here:

- which directories are mounted, and which are read-only
- network reach
- which MCP servers are declared
- credentials

If you need any of those changed, **ask the human** — do not work around it.

## Making an installed tool available later

Most installers append their `PATH` setup to `~/.bashrc`. That reaches new shells right away — a
fresh interactive shell, or `bash -lc`/`bash -c` — but not this session's own persistent tool shell,
which keeps the `PATH` it started with for the whole session. That's normal Linux behaviour, and true
on the host too: a running shell doesn't pick up a `PATH` change made after it started.

So right after installing something, in the same session, run it via `bash -lc '<command>'` or an
absolute path rather than expecting it on this shell's bare `PATH`. If it needs to be on this shell's
own `PATH` for later commands: **a box does not yet make that available automatically, not even in a
fresh session** — that needs a capability this box doesn't have yet. Tell the human.

If an installer only *prints* setup instructions instead of appending to a file — some SDK installers
do this — add the exports it tells you to `~/.hackinabox/env.sh` yourself; it is sourced the same way
`~/.bashrc` is, with the same caveat above. Do not rely on `~/.bashrc.debian` — it only runs for
interactive shells.

## Your own notes

Anything you or the human write below this line stays exactly as written across every future
container start — it is not regenerated the way the section above it is.

<!-- ---- your own notes go below this line; bootstrap will not touch them ---- -->
CLAUDEMD
}

mkdir -p "$config_dir"
regenerate_with_tail "$config_dir/CLAUDE.md" claude_md_head "$claude_md_marker"

# 2.1-2.4 — seeds $HOME/.gitconfig as a small, writable file whose head is
# an [include] of the launcher's mounted copy of the host's git config
# (run_dir/gitconfig), never an embedded copy of its content (design.md
# decision 1, amended). Embedding would put host sections above the
# marker, where `git config --global`'s in-place edit silently discards a
# session's override of any host-set key (e.g. user.name); with only the
# [include] above the marker there is nothing there for git to rewrite in
# place, so every session write lands below the marker, survives
# regeneration, and — via git's own last-value-wins precedence — overrides
# the included host value.
#
# Wired here, after CLAUDE.md's regeneration and before prune_claude_versions:
# it needs only home_dir (defined above), it shares no ordering with
# .bashrc/env.sh/CLAUDE.md (reads none of them, is read by none of them),
# and it must precede prune_claude_versions, which is deliberately last
# because $HOME must already be known-good before anything in it is
# deleted — seeding this file is part of making $HOME known-good.
gitconfig_source="$run_dir/gitconfig"

gitconfig_head() {
  cat <<GITCONFIG
[include]
	path = $gitconfig_source
$gitconfig_marker
GITCONFIG
}

# 2.3 — no source file (host had no ~/.gitconfig) means seed nothing, touch
# nothing: an already-bootstrapped box's own $HOME/.gitconfig, session
# content and all, is left exactly as it is, and a box that never had one
# does not gain one. Deliberately the opposite of the launcher's own
# asymmetry (a stale generated copy IS removed there) — this file may hold
# a session's own content below the marker that only the session owns.
if [ -f "$gitconfig_source" ]; then
  regenerate_with_tail "$home_dir/.gitconfig" gitconfig_head "$gitconfig_marker"
fi

# prune_claude_versions — 9.4. Claude Code's self-update leaves every prior
# version behind as its own ~320 MB executable under
# ~/.local/share/claude/versions/ (measured on a real box: 3 versions,
# 933 MB, after 8 days of ordinary use — self-update never removes them).
# Keeps the union of the live version — whatever
# ~/.local/bin/claude currently resolves to, the only reliable statement of
# which version is in use — and the two highest version-sorted entries, then
# removes everything else. That's normally exactly two files; it's three
# only when the live version isn't the newest (a deliberate downgrade), and
# that entry must survive even though it sorts oldest.
#
# Entries are plain executable files, never directories — rm -f, never
# rm -rf. mtime is not a version order (reinstalling an older version
# rewrites its mtime), so ordering is by `sort -V` on the entry NAME.
# Anything that isn't a plain file, or whose name doesn't look like a
# version (digits and dots only), is left alone rather than guessed at.
prune_claude_versions() {
  local -a entries=()
  local -A keep=()
  local entry name live top

  [ -d "$claude_versions_dir" ] || return 0

  for entry in "$claude_versions_dir"/*; do
    [ -f "$entry" ] || continue
    name=$(basename -- "$entry")
    [[ $name =~ ^[0-9]+(\.[0-9]+)+$ ]] || continue
    entries+=("$name")
  done
  [ "${#entries[@]}" -le 2 ] && return 0

  mapfile -t entries < <(printf '%s\n' "${entries[@]}" | sort -V)

  if [ -L "$claude_bin_symlink" ]; then
    live=$(readlink -- "$claude_bin_symlink" 2>/dev/null || true)
    if [ -n "$live" ]; then
      name=$(basename -- "$live")
      for entry in "${entries[@]}"; do
        [ "$entry" = "$name" ] && keep["$name"]=1
      done
    fi
  fi

  top=${#entries[@]}
  keep["${entries[$((top - 1))]}"]=1
  keep["${entries[$((top - 2))]}"]=1

  for name in "${entries[@]}"; do
    [ -n "${keep[$name]:-}" ] || rm -f -- "$claude_versions_dir/$name"
  done
}

# Placed last: $HOME must already be known-good (env.sh, .bashrc and
# CLAUDE.md regenerated above) before anything in it gets deleted. Safe at
# image-build time (Dockerfile's `RUN bootstrap.sh`, right after the
# installer): exactly one version exists then, so the `-le 2` guard makes
# this a no-op.
prune_claude_versions
