#!/usr/bin/env bash
# Prototype of the idempotent start-time bootstrap (ADR-0005), run against an existing box.
set -euo pipefail
cd "$HOME"

cp .bashrc ".bashrc.backup-$(date +%s)"

if [ ! -f .bashrc.debian ]; then
  # Debian's stock body ends with the bash_completion block's closing `fi`.
  END=$(grep -n '^fi$' .bashrc | tail -1 | cut -d: -f1)
  [ -n "$END" ] || { echo "ABORT: could not locate end of stock .bashrc"; exit 1; }
  head -n "$END" .bashrc >.bashrc.debian
  # Lines the tool installers appended, minus our own env.sh source line.
  tail -n +$((END + 1)) .bashrc | grep -v 'hackinabox/env.sh' >/tmp/tool-lines
  echo "split: stock=1..$END, tool lines=$(grep -cve '^$' /tmp/tool-lines)"
else
  : >/tmp/tool-lines
  echo "already migrated; leaving .bashrc.debian alone"
fi

mkdir -p .hackinabox .claude
[ -f .hackinabox/env.sh ] ||
  printf '# Sourced by every shell in this box. Sessions may append PATH exports here.\n' >.hackinabox/env.sh

cat >.bashrc <<'BASHRC'
# ~/.bashrc — hack-in-a-box
#
# Sourced by interactive shells AND, via BASH_ENV, by non-interactive tool shells,
# so that anything a tool installer appends to this file takes effect in both.
# Debian's stock interactive setup lives in ~/.bashrc.debian and runs only when interactive.
case $- in
*i*) [ -f "$HOME/.bashrc.debian" ] && . "$HOME/.bashrc.debian" ;;
esac

[ -f "$HOME/.hackinabox/env.sh" ] && . "$HOME/.hackinabox/env.sh"

# ---- tool installers append below this line ----
BASHRC

cat /tmp/tool-lines >>.bashrc
rm -f /tmp/tool-lines

cat >.claude/CLAUDE.md <<'CLAUDEMD'
# This box

You are running inside a **hack-in-a-box** container. It exists so you can work without being asked
for permission: the container is the boundary, so nothing you do here needs approval.

## What you can do freely

- **Install anything.** You have passwordless `sudo`, so `apt-get install` works, as do `curl | bash`
  installers. No need to ask.
- **Write to the project.** `/work` is the project directory and is the only writable path outside
  your home directory.
- **Commit and push.** Git authenticates through a forwarded SSH agent. The key material is not in
  this box and cannot be read from it — that is deliberate, not a misconfiguration.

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
- network reach, and which MCP servers are available
- credentials

If you need any of those changed, **ask the human**. Do not work around it.

## Making an installed tool available later

Most installers append their `PATH` setup to `~/.bashrc`, which is sourced by every shell here, so
this usually just works. If a tool does not register itself, add its exports to
`~/.hackinabox/env.sh`. Do not rely on `~/.bashrc.debian` — it only runs for interactive shells.
CLAUDEMD

echo "bootstrap complete:"
echo "  .bashrc        $(wc -l <.bashrc) lines"
echo "  .bashrc.debian $(wc -l <.bashrc.debian) lines"
echo "  CLAUDE.md      $(wc -l <.claude/CLAUDE.md) lines"
