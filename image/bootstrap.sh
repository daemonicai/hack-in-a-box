#!/usr/bin/env bash
# Idempotent $HOME bootstrap for hack-in-a-box (ADR-0005). Safe to run any
# number of times: create-if-missing, append-if-absent, no destructive
# rewrite of anything that already exists.
#
# Run once here, at image build time (RUN'd from the Dockerfile, block
# 2.1-2.5), so a freshly created box's $HOME starts out correct even though a
# named volume seeds from the image only on first creation. Section 3 wires
# this same script to run again at every container start, which is what
# makes it matter for an *existing* box: ADR-0005 is explicit that nothing
# under $HOME may depend on image seeding.
#
# Two things this script deliberately does NOT do, left for section 3:
#   - migrate a box whose .bashrc predates this restructure and already has
#     tool-installer lines appended directly to Debian's stock body (3.2) —
#     see the comment at the .bashrc.debian check below for the seam;
#   - write the in-box ~/.claude/CLAUDE.md contract (3.3).
set -euo pipefail

home_dir=${HOME:?HOME must be set}
config_dir=${CLAUDE_CONFIG_DIR:-$home_dir/.claude}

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

# The file we seed and tell an agent to use for env exports that don't get
# picked up automatically. Correctness must not depend on anyone using it —
# see the BASH_ENV mechanism below — but it stays as the documented route.
mkdir -p "$home_dir/.hackinabox"
if [ ! -f "$home_dir/.hackinabox/env.sh" ]; then
  printf '# Sourced by every shell in this box. Sessions may append PATH exports here.\n' \
    >"$home_dir/.hackinabox/env.sh"
fi

# 2.5 — BASH_ENV points at .bashrc (set via the Dockerfile ENV, not here), so
# every shell kind sources it. Debian's stock body moves behind an
# interactive guard; anything appended below the marker — by us, by a
# session's tool installers, or by both — runs in both shell kinds.
#
# Presence of .bashrc.debian is the idempotency marker: once this box has
# been restructured, .bashrc may have grown tool-installer lines below the
# marker, and re-splitting it would strand or duplicate them. So a second run
# leaves .bashrc alone entirely.
#
# This is also the seam for 3.2: a box that predates this script entirely has
# no .bashrc.debian yet, but may *already* have tool lines appended directly
# to Debian's stock .bashrc (e.g. from a session run before this restructure
# existed). The naive split below treats the whole current .bashrc as stock
# and moves it as one, which would strand those pre-existing lines behind the
# interactive guard — a real bug for that one case, and exactly the migration
# 3.2 must add. It does not occur for a box freshly created by this image,
# since nothing has appended to .bashrc yet when this script first runs.
if [ ! -f "$home_dir/.bashrc.debian" ]; then
  if [ -f "$home_dir/.bashrc" ]; then
    cp -- "$home_dir/.bashrc" "$home_dir/.bashrc.debian"
  else
    : >"$home_dir/.bashrc.debian"
  fi

  cat >"$home_dir/.bashrc" <<'BASHRC'
# ~/.bashrc — hack-in-a-box
#
# Sourced by interactive shells AND, via BASH_ENV, by the non-interactive
# shells a session's tool calls run in, so that anything appended below
# takes effect in both. Debian's stock interactive setup lives in
# ~/.bashrc.debian and runs only when interactive — bash never sources
# .bashrc at all for a non-interactive shell, guard or no guard, which is why
# everything that must reach a tool shell lives below this point instead.
case $- in
*i*) [ -f "$HOME/.bashrc.debian" ] && . "$HOME/.bashrc.debian" ;;
esac

[ -f "$HOME/.hackinabox/env.sh" ] && . "$HOME/.hackinabox/env.sh"

# ---- installers append below this line ----
BASHRC
fi
