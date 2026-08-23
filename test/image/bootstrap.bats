#!/usr/bin/env bats
# Behavioural coverage for image/bootstrap.sh (blocks 2.1-2.5 and 3.1-3.3)
# that is testable without a Docker daemon: run it against a scratch $HOME on
# the host and assert what it creates, that a second run changes nothing
# (box-state spec, "Repeated starts do not duplicate setup"), that a start
# interrupted mid-restructure is repaired rather than skipped forever, and
# that a template change reaches a box that was already bootstrapped
# ("An existing box receives newly added setup").
# Everything that needs a real image — the installer, sudo, BASH_ENV wired
# through docker exec, ENTRYPOINT actually firing on `docker start` — is out
# of reach here and stays unverified until `make image` runs.

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../.." && pwd)"
  bootstrap="$repo_root/image/bootstrap.sh"
  export HOME="$BATS_TEST_TMPDIR/home"
  export CLAUDE_CONFIG_DIR="$HOME/.claude"
  mkdir -p "$HOME"
}

snapshot() {
  find "$HOME" -type f -exec sh -c 'echo "$1"; cat "$1"' _ {} \; | sort
}

@test "bootstrap.sh exists, is executable, and is syntactically valid bash" {
  [ -f "$bootstrap" ]
  [ -x "$bootstrap" ]
  run bash -n "$bootstrap"
  [ "$status" -eq 0 ]
}

@test "first run seeds an empty .claude.json at both HOME and CLAUDE_CONFIG_DIR" {
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.claude.json" ]
  [ -f "$CLAUDE_CONFIG_DIR/.claude.json" ]
  [ "$(cat "$HOME/.claude.json")" = "{}" ]
  [ "$(cat "$CLAUDE_CONFIG_DIR/.claude.json")" = "{}" ]
}

@test "first run creates ~/.hackinabox/env.sh" {
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.hackinabox/env.sh" ]
}

@test "a second run does not strand a line a session appended to env.sh" {
  run "$bootstrap"
  [ "$status" -eq 0 ]
  printf 'export PATH="/opt/mytool/bin:$PATH"\n' >>"$HOME/.hackinabox/env.sh"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  grep -qF '/opt/mytool/bin' "$HOME/.hackinabox/env.sh"
}

@test "an already-bootstrapped box's env.sh picks up a template change without losing an appended line" {
  mkdir -p "$HOME/.hackinabox"
  {
    printf '# an outdated env.sh header, from before a template change\n'
    printf '# ---- installers append below this line ----\n'
    printf 'export PATH="/opt/mytool/bin:$PATH"\n'
  } >"$HOME/.hackinabox/env.sh"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  ! grep -qF 'an outdated env.sh header' "$HOME/.hackinabox/env.sh"
  grep -qF '/opt/mytool/bin' "$HOME/.hackinabox/env.sh"
}

@test "content written to env.sh before it ever had a marker is preserved as the tail, not discarded" {
  mkdir -p "$HOME/.hackinabox"
  printf 'a pre-existing line from before env.sh had a marker\n' >"$HOME/.hackinabox/env.sh"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  grep -qF 'a pre-existing line from before env.sh had a marker' "$HOME/.hackinabox/env.sh"
}

@test "first run splits an existing .bashrc into .bashrc.debian and a restructured .bashrc" {
  printf 'stock debian line\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.bashrc.debian" ]
  [ "$(cat "$HOME/.bashrc.debian")" = "stock debian line" ]
  grep -qF '.bashrc.debian' "$HOME/.bashrc"
  grep -qF '.hackinabox/env.sh' "$HOME/.bashrc"
  grep -qF 'installers append below' "$HOME/.bashrc"
}

@test "the restructured .bashrc guards the Debian body behind an interactive check" {
  printf 'stock debian line\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  run grep -n 'case \$-' "$HOME/.bashrc"
  [ "$status" -eq 0 ]
  # The interactive guard must appear before the .hackinabox/env.sh source
  # line, which must in turn appear before the installer-append marker.
  guard_line=$(grep -n 'case \$-' "$HOME/.bashrc" | cut -d: -f1)
  envsh_line=$(grep -n '.hackinabox/env.sh' "$HOME/.bashrc" | cut -d: -f1)
  marker_line=$(grep -n 'installers append below' "$HOME/.bashrc" | cut -d: -f1)
  [ "$guard_line" -lt "$envsh_line" ]
  [ "$envsh_line" -lt "$marker_line" ]
}

@test "a second run makes no further changes" {
  printf 'stock debian line\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  before="$(snapshot)"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  after="$(snapshot)"
  [ "$before" = "$after" ]
}

@test "a second run does not strand tool-installer lines appended after the first run" {
  printf 'stock debian line\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  printf 'export PATH="$HOME/.nvm/bin:$PATH"\n' >>"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  grep -qF '.nvm/bin' "$HOME/.bashrc"
}

@test "an existing non-empty .claude.json is not overwritten" {
  mkdir -p "$CLAUDE_CONFIG_DIR"
  printf '{"already":"here"}' >"$HOME/.claude.json"
  printf '{"already":"here"}' >"$CLAUDE_CONFIG_DIR/.claude.json"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/.claude.json")" = '{"already":"here"}' ]
  [ "$(cat "$CLAUDE_CONFIG_DIR/.claude.json")" = '{"already":"here"}' ]
}

@test "runs correctly when .bashrc does not exist yet" {
  [ ! -f "$HOME/.bashrc" ]
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.bashrc.debian" ]
  [ ! -s "$HOME/.bashrc.debian" ]
  grep -qF 'installers append below' "$HOME/.bashrc"
}

@test "fails loudly rather than silently when HOME is unset" {
  run env -u HOME "$bootstrap"
  [ "$status" -ne 0 ]
}

@test "a start interrupted after the Debian body was captured but before .bashrc was rewritten is repaired" {
  # Simulates a container killed between bootstrap.sh's two non-atomic steps
  # under the old presence-only guard: .bashrc.debian was already written,
  # but .bashrc still holds its pre-restructure content untouched.
  printf 'stock debian line\n' >"$HOME/.bashrc.debian"
  printf 'stock debian line\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  # The captured backup is not re-derived from the already-restructured pass
  # — it is left exactly as it was found.
  [ "$(cat "$HOME/.bashrc.debian")" = "stock debian line" ]
  # .bashrc itself is repaired into proper hack-in-a-box shape rather than
  # left stock forever because .bashrc.debian already existed.
  grep -qF '.bashrc.debian' "$HOME/.bashrc"
  grep -qF '.hackinabox/env.sh' "$HOME/.bashrc"
  grep -qF 'installers append below' "$HOME/.bashrc"
}

@test "a start interrupted mid-write, leaving .bashrc truncated, is repaired" {
  # The other half of the same interruption window: .bashrc.debian was
  # captured, then the truncating write to .bashrc began and was killed
  # before writing anything.
  printf 'stock debian line\n' >"$HOME/.bashrc.debian"
  : >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/.bashrc.debian")" = "stock debian line" ]
  grep -qF 'installers append below' "$HOME/.bashrc"
}

@test "a genuine first run does not duplicate the captured stock body into the new .bashrc's own tail" {
  # Regression test for a real bug found during review: an earlier version
  # of the marker/tail split treated "no marker found" as "the whole file is
  # the tail" unconditionally, including on a genuine first run — which
  # meant the content just captured into .bashrc.debian was ALSO appended
  # below the marker in the new .bashrc, duplicating it. The marker line
  # must be the last line of a fresh restructure with nothing after it.
  printf 'stock debian line\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  last_line="$(tail -n 1 "$HOME/.bashrc")"
  [ "$last_line" = '# ---- installers append below this line ----' ]
  ! grep -qF 'stock debian line' "$HOME/.bashrc"
}

@test "a session clobbering .bashrc with a bare redirect (marker and head both gone) is repaired without losing what it wrote" {
  # The reviewer's exact reproduction of the silent-data-loss blocker: after
  # a normal first run, something replaces .bashrc wholesale with a single
  # line and no marker at all (an agent's `echo ... > ~/.bashrc` instead of
  # `>>`, or a tool that regenerates the file from scratch). The next run
  # must restore BASH_ENV coverage AND keep the line, not choose one.
  printf 'stock debian line\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  printf 'export PATH="$HOME/.nvm/bin:$PATH"\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  grep -qF '.nvm/bin' "$HOME/.bashrc"
  grep -qF 'case $-' "$HOME/.bashrc"
  grep -qF '.hackinabox/env.sh' "$HOME/.bashrc"
  # The line must end up as the tail (after the regenerated marker), not
  # merged into or mistaken for part of the head.
  marker_line=$(grep -nxF '# ---- installers append below this line ----' "$HOME/.bashrc" | cut -d: -f1)
  nvm_line=$(grep -n '.nvm/bin' "$HOME/.bashrc" | cut -d: -f1)
  [ "$marker_line" -lt "$nvm_line" ]
  # .bashrc.debian, captured on the earlier first run, is untouched.
  [ "$(cat "$HOME/.bashrc.debian")" = "stock debian line" ]
  ls "$HOME"/.bashrc.pre-repair.* >/dev/null 2>&1
}

@test "repeated repairs each keep their own backup rather than clobbering one another" {
  # Reproduced during review: a plain date-stamped backup filename (one-
  # second resolution) meant several repairs landing in the same UTC second
  # overwrote each other, leaving only the last. The live .bashrc was still
  # correct in every case — this is about the diagnostic trail, not data
  # loss — but three repairs here must leave three distinct backups.
  printf 'stock debian line\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  for i in 1 2 3; do
    printf 'export FOO=%s\n' "$i" >"$HOME/.bashrc"
    run "$bootstrap"
    [ "$status" -eq 0 ]
  done
  count=$(find "$HOME" -maxdepth 1 -name '.bashrc.pre-repair.*' | wc -l | tr -d ' ')
  [ "$count" -eq 3 ]
}

@test "old .bashrc.pre-repair.* backups are pruned once they exceed the keep limit" {
  printf 'stock debian line\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  for i in 1 2 3 4 5 6 7; do
    printf 'export FOO=%s\n' "$i" >"$HOME/.bashrc"
    run "$bootstrap"
    [ "$status" -eq 0 ]
  done
  count=$(find "$HOME" -maxdepth 1 -name '.bashrc.pre-repair.*' | wc -l | tr -d ' ')
  [ "$count" -eq 5 ]
}

@test "the marker match is anchored to the whole line, not a substring" {
  # A session's own text that merely contains the marker string (inside a
  # quoted echo, say) must not be mistaken for the real marker.
  printf 'stock debian line\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  printf 'echo "# ---- installers append below this line ----"\n' >>"$HOME/.bashrc"
  before="$(cat "$HOME/.bashrc")"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  after="$(cat "$HOME/.bashrc")"
  # Nothing changes: the real marker (an earlier, whole-line match) is still
  # what's found, and the quoted line stays exactly where it already was, in
  # the tail.
  [ "$before" = "$after" ]
}

@test "atomic_write preserves an existing file's permission mode across a run" {
  printf 'stock debian line\n' >"$HOME/.bashrc"
  chmod 644 "$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  mode=$(stat -c '%a' "$HOME/.bashrc" 2>/dev/null || stat -f '%Lp' "$HOME/.bashrc")
  [ "$mode" = "644" ]
  run "$bootstrap"
  [ "$status" -eq 0 ]
  mode=$(stat -c '%a' "$HOME/.bashrc" 2>/dev/null || stat -f '%Lp' "$HOME/.bashrc")
  [ "$mode" = "644" ]
}

@test "atomic_write cleans up its temp file when the rename fails" {
  # Reviewer's repro (round 3): shadow `mv` via PATH so atomic_write's write
  # gets all the way to the rename and then fails there. A single-quoted,
  # deferred-expansion EXIT trap looks like it handles this but doesn't —
  # under set -e + nounset its own "$tmp" reference dies with "unbound
  # variable" once atomic_write's local scope has unwound, so the rm -f
  # never runs. This is the regression test for that; it must fail loudly
  # (non-zero exit) AND leave no temp file behind.
  #
  # Checks the exact temp-file shapes atomic_write's mktemp call can ever
  # produce, not a before/after diff of all of $HOME: bootstrap.sh creates
  # legitimate files (.claude.json, .hackinabox/env.sh) before restructure_
  # bashrc ever runs, so a whole-directory diff flags those as "new" too. On
  # a fresh $HOME (state 1) the *first* atomic_write call targets
  # .bashrc.debian, so the leftover — if cleanup is broken — is named
  # '.bashrc.debian.XXXXXX', not '.bashrc.XXXXXX'; checking only the latter
  # would pass regardless of whether cleanup actually worked.
  fakebin="$BATS_TEST_TMPDIR/fakebin"
  mkdir -p "$fakebin"
  printf '#!/usr/bin/env bash\nexit 1\n' >"$fakebin/mv"
  chmod +x "$fakebin/mv"
  printf 'stock\n' >"$HOME/.bashrc"
  PATH="$fakebin:$PATH" run "$bootstrap"
  [ "$status" -ne 0 ]
  run find "$HOME" \( -name '.bashrc.??????' -o -name '.bashrc.debian.??????' -o -name 'CLAUDE.md.??????' \)
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "an already-bootstrapped box with an outdated head picks up a template change on the next run, without losing its tail" {
  # Simulates the fix for the class of bug this block exists to close: the
  # old guard (".bashrc.debian exists => skip") meant a rebuilt image's
  # updated .bashrc head could never reach a box that had already been
  # restructured once. Hand-build a .bashrc as if an older bootstrap.sh
  # produced it — a different head, the current marker, and a tool line a
  # session appended below it — and confirm the current script overwrites
  # the outdated head while leaving the appended line untouched.
  printf 'stock debian line\n' >"$HOME/.bashrc.debian"
  {
    printf '# an outdated hack-in-a-box head, from before a template change\n'
    printf '# ---- installers append below this line ----\n'
    printf 'export PATH="$HOME/.nvm/bin:$PATH"\n'
  } >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  ! grep -qF 'an outdated hack-in-a-box head' "$HOME/.bashrc"
  grep -qF 'case $-' "$HOME/.bashrc"
  grep -qF '.hackinabox/env.sh' "$HOME/.bashrc"
  grep -qF '.nvm/bin' "$HOME/.bashrc"
  # The Debian backup captured by the (simulated) earlier run is untouched —
  # regenerating the head must never re-derive it from anything.
  [ "$(cat "$HOME/.bashrc.debian")" = "stock debian line" ]
}

@test "no stray temp files are left in HOME after a run" {
  printf 'stock debian line\n' >"$HOME/.bashrc"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  run find "$HOME" -maxdepth 1 -name '.bashrc.*' -not -name '.bashrc.debian'
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  run find "$HOME/.claude" -maxdepth 1 -name 'CLAUDE.md.*'
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "writes the in-box box contract at ~/.claude/CLAUDE.md" {
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.claude/CLAUDE.md" ]
  grep -qF 'sudo' "$HOME/.claude/CLAUDE.md"
  grep -qF 'writable directory' "$HOME/.claude/CLAUDE.md"
  grep -qF 'ask the human' "$HOME/.claude/CLAUDE.md"
  grep -qF '.hackinabox/env.sh' "$HOME/.claude/CLAUDE.md"
  grep -qF 'apt-get update' "$HOME/.claude/CLAUDE.md"
}

@test "the generated CLAUDE.md does not describe SSH agent forwarding, which section 6 has not built" {
  run "$bootstrap"
  [ "$status" -eq 0 ]
  ! grep -qiF 'ssh agent' "$HOME/.claude/CLAUDE.md"
}

@test "the generated CLAUDE.md does not claim installer PATH exports just reach every shell" {
  # Regression test for the section-3 supervisor's blocker A: 3.4 measured
  # the tool shell's PATH as character-for-character the image's ENV PATH,
  # with .bashrc having zero influence on it — so this text must not tell an
  # agent that appending to .bashrc or env.sh "usually just works".
  run "$bootstrap"
  [ "$status" -eq 0 ]
  ! grep -qiF 'just works' "$HOME/.claude/CLAUDE.md"
  # Normalise newlines first: the old heredoc wrapped this exact phrase
  # across two physical lines, which a single-line `grep -F` can never
  # match regardless of whether the underlying claim is still there.
  ! tr '\n' ' ' <"$HOME/.claude/CLAUDE.md" | grep -qF 'sourced by every shell in this box'
  ! grep -qF 'sourced by every shell here' "$HOME/.claude/CLAUDE.md"
}

@test "the generated CLAUDE.md correctly describes the tool shell's PATH as fixed until the next session" {
  run "$bootstrap"
  [ "$status" -eq 0 ]
  grep -qF 'persistent tool shell' "$HOME/.claude/CLAUDE.md"
  grep -qF 'bash -lc' "$HOME/.claude/CLAUDE.md"
  grep -qiF 'normal Linux behaviour' "$HOME/.claude/CLAUDE.md"
}

@test "the generated CLAUDE.md lists network reach and MCP servers as separate items, not one" {
  # tasks.md 8.2 exists to stop network reach and MCP-server exposure being
  # conflated; the generated contract must not fold them into one bullet.
  run "$bootstrap"
  [ "$status" -eq 0 ]
  ! grep -qF 'network reach, and which MCP servers' "$HOME/.claude/CLAUDE.md"
  grep -qxF -- '- network reach' "$HOME/.claude/CLAUDE.md"
  grep -qxF -- '- which MCP servers are declared' "$HOME/.claude/CLAUDE.md"
}

@test "the generated .bashrc head does not claim BASH_ENV reaches a session's own tool shell" {
  run "$bootstrap"
  [ "$status" -eq 0 ]
  ! grep -qF "a session's tool calls run in" "$HOME/.bashrc"
  grep -qF 'freshly started' "$HOME/.bashrc"
  grep -qF "It does NOT reach a session's" "$HOME/.bashrc"
  grep -qF 'already-running tool shell' "$HOME/.bashrc"
}

@test "the generated env.sh header does not claim it is sourced by every shell in this box" {
  run "$bootstrap"
  [ "$status" -eq 0 ]
  ! grep -qF 'Sourced by every shell in this box' "$HOME/.hackinabox/env.sh"
  grep -qF 'freshly started non-interactive' "$HOME/.hackinabox/env.sh"
}

@test "the box contract lands at CLAUDE_CONFIG_DIR, not a hardcoded ~/.claude, when the two differ" {
  export CLAUDE_CONFIG_DIR="$BATS_TEST_TMPDIR/customconfig"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ -f "$CLAUDE_CONFIG_DIR/CLAUDE.md" ]
  [ ! -f "$HOME/.claude/CLAUDE.md" ]
}

@test "an updated contract head in a rebuilt image reaches an already-bootstrapped box, without losing a note written below its marker" {
  # Same shape as .bashrc's own template-change test: hand-build a CLAUDE.md
  # as if an older bootstrap.sh produced it (an outdated head, the current
  # marker, and a note the Product Owner or a session added below it), and
  # confirm the current script regenerates the head while the note survives.
  mkdir -p "$HOME/.claude"
  {
    printf '# an outdated box contract, from before a template change\n'
    printf '<!-- ---- your own notes go below this line; bootstrap will not touch them ---- -->\n'
    printf 'My own note about this box.\n'
  } >"$HOME/.claude/CLAUDE.md"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  ! grep -qF 'an outdated box contract' "$HOME/.claude/CLAUDE.md"
  grep -qF 'sudo' "$HOME/.claude/CLAUDE.md"
  grep -qF 'My own note about this box.' "$HOME/.claude/CLAUDE.md"
}

@test "content written to CLAUDE.md before it ever had a marker is preserved as the tail, not discarded" {
  # No .bashrc.debian-equivalent protects CLAUDE.md, so unlike .bashrc's
  # state 1, there is no case where the whole file is deliberately
  # discarded: a human note (or a full stale dump with no marker at all)
  # must survive by becoming the tail under a freshly written head.
  mkdir -p "$HOME/.claude"
  printf 'A note the Product Owner wrote before this box ever had a contract file.\n' \
    >"$HOME/.claude/CLAUDE.md"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  grep -qF 'sudo' "$HOME/.claude/CLAUDE.md"
  grep -qF 'A note the Product Owner wrote before this box ever had a contract file.' "$HOME/.claude/CLAUDE.md"
}

# 9.4 — prune superseded Claude Code versions at box start. Versions dir
# entries are plain files (not directories, per the real-box measurement);
# the symlink at ~/.local/bin/claude is the only reliable statement of
# which one is live.
setup_versions() {
  versions_dir="$HOME/.local/share/claude/versions"
  mkdir -p "$versions_dir" "$HOME/.local/bin"
  local v
  for v in "$@"; do
    printf 'fake claude binary %s\n' "$v" >"$versions_dir/$v"
  done
}

symlink_live() {
  ln -sf "$HOME/.local/share/claude/versions/$1" "$HOME/.local/bin/claude"
}

@test "no versions directory at all is a no-op" {
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ ! -e "$HOME/.local/share/claude/versions" ]
}

@test "two or fewer version entries: nothing is removed" {
  setup_versions 2.1.1 2.1.2
  symlink_live 2.1.2
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ -f "$versions_dir/2.1.1" ]
  [ -f "$versions_dir/2.1.2" ]
}

@test "with more than two entries, only the two newest and the live symlink target survive" {
  setup_versions 2.1.1 2.1.2 2.1.3 2.1.4
  symlink_live 2.1.4
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ ! -e "$versions_dir/2.1.1" ]
  [ ! -e "$versions_dir/2.1.2" ]
  [ -f "$versions_dir/2.1.3" ]
  [ -f "$versions_dir/2.1.4" ]
}

@test "the live symlink's target is retained even when it is the oldest entry present (downgrade case)" {
  setup_versions 2.1.1 2.1.2 2.1.3 2.1.4
  symlink_live 2.1.1
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ -f "$versions_dir/2.1.1" ]
  [ -f "$versions_dir/2.1.3" ]
  [ -f "$versions_dir/2.1.4" ]
  [ ! -e "$versions_dir/2.1.2" ]
}

@test "a missing symlink does not fail the prune and the two highest still survive" {
  setup_versions 2.1.1 2.1.2 2.1.3
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ ! -e "$versions_dir/2.1.1" ]
  [ -f "$versions_dir/2.1.2" ]
  [ -f "$versions_dir/2.1.3" ]
}

@test "a dangling symlink does not fail the prune and the two highest still survive" {
  setup_versions 2.1.1 2.1.2 2.1.3
  ln -sf "$HOME/.local/share/claude/versions/2.1.99-not-installed" "$HOME/.local/bin/claude"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.local/bin/claude" ] || [ -L "$HOME/.local/bin/claude" ]
  [ ! -e "$versions_dir/2.1.1" ]
  [ -f "$versions_dir/2.1.2" ]
  [ -f "$versions_dir/2.1.3" ]
}

@test "a non-version entry and a version-shaped directory are left alone, while an actual prunable version IS removed" {
  # Two separate guards, both exercised against something they can actually
  # exclude: README.txt fails the name regex; 2.1.0 is version-shaped but a
  # directory, so only the plain-file check excludes it, and it's the
  # OLDEST name present so it would otherwise be a deletion candidate, not
  # a top-two survivor kept for an unrelated reason. 2.1.1 is a genuine
  # prunable file, so its removal is what proves the prune ran at all.
  setup_versions 2.1.1 2.1.2 2.1.3
  printf 'stray file, not a version\n' >"$versions_dir/README.txt"
  mkdir -p "$versions_dir/2.1.0"
  symlink_live 2.1.3
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ -f "$versions_dir/README.txt" ]
  [ -d "$versions_dir/2.1.0" ]
  [ ! -e "$versions_dir/2.1.1" ]
  [ -f "$versions_dir/2.1.2" ]
  [ -f "$versions_dir/2.1.3" ]
}

@test "a second run against an already-pruned versions directory removes nothing further" {
  setup_versions 2.1.1 2.1.2 2.1.3 2.1.4
  symlink_live 2.1.4
  run "$bootstrap"
  [ "$status" -eq 0 ]
  before="$(snapshot)"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  after="$(snapshot)"
  [ "$before" = "$after" ]
}

# ---------------------------------------------------------------------------
# Git identity (block 2.1-2.4) — $HOME/.gitconfig seeded as a small, writable
# [include] of the launcher's mounted copy, never an embedded copy of its
# content. See design.md decision 1 (amended) and DEVLOG.md ## 2. for why:
# embedding puts host sections above the marker, where `git config --global`
# edits in place and silently discards a session's override of a host-set
# key. HIB_RUN_DIR is the test seam standing in for the real mount point
# (/run/hackinabox), which cannot be created on the host running these tests.
# ---------------------------------------------------------------------------

seed_host_gitconfig() {
  mkdir -p "$run_dir"
  cat >"$run_dir/gitconfig"
}

setup_gitconfig_env() {
  run_dir="$BATS_TEST_TMPDIR/run"
  export HIB_RUN_DIR="$run_dir"
}

@test "the git-identity source path defaults to /run/hackinabox/gitconfig when HIB_RUN_DIR is unset" {
  unset HIB_RUN_DIR
  run bash -x "$bootstrap"
  [ "$status" -eq 0 ]
  printf '%s\n' "$output" | grep -qE '^\+ gitconfig_source=/run/hackinabox/gitconfig$'
}

@test "no host gitconfig source is a clean no-op: nothing is created" {
  setup_gitconfig_env
  mkdir -p "$run_dir"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ ! -e "$HOME/.gitconfig" ]
}

@test "an absent source leaves an existing session .gitconfig exactly as it is" {
  setup_gitconfig_env
  mkdir -p "$run_dir"
  printf '[user]\n\tname = AlreadyThere\n' >"$HOME/.gitconfig"
  before="$(cat "$HOME/.gitconfig")"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/.gitconfig")" = "$before" ]
}

@test "first run seeds .gitconfig as an include of the mounted copy, never the host content embedded" {
  setup_gitconfig_env
  seed_host_gitconfig <<'HOSTCFG'
[user]
	name = HostUser
	email = host@example.com
HOSTCFG
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.gitconfig" ]
  grep -qF '[include]' "$HOME/.gitconfig"
  grep -qF "path = $run_dir/gitconfig" "$HOME/.gitconfig"
  grep -qF '# ---- your own git config goes below this line; bootstrap will not touch it ----' "$HOME/.gitconfig"
  ! grep -qF 'HostUser' "$HOME/.gitconfig"
  ! grep -qF 'host@example.com' "$HOME/.gitconfig"
}

@test "a second run against an already-seeded .gitconfig changes nothing" {
  setup_gitconfig_env
  seed_host_gitconfig <<'HOSTCFG'
[user]
	name = HostUser
	email = host@example.com
HOSTCFG
  run "$bootstrap"
  [ "$status" -eq 0 ]
  before="$(cat "$HOME/.gitconfig")"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/.gitconfig")" = "$before" ]
}

@test "content below the marker survives regeneration" {
  setup_gitconfig_env
  seed_host_gitconfig <<'HOSTCFG'
[user]
	name = HostUser
	email = host@example.com
HOSTCFG
  run "$bootstrap"
  [ "$status" -eq 0 ]
  printf '[alias]\n\tnewone = log --oneline\n' >>"$HOME/.gitconfig"
  run "$bootstrap"
  [ "$status" -eq 0 ]
  grep -qF 'newone = log --oneline' "$HOME/.gitconfig"
}

@test "a changed host config reaches an already-bootstrapped box through the include" {
  setup_gitconfig_env
  seed_host_gitconfig <<'HOSTCFG'
[user]
	name = HostUser
	email = host@example.com
HOSTCFG
  run "$bootstrap"
  [ "$status" -eq 0 ]
  # No second bootstrap run here, deliberately: git resolves an [include]
  # through the mounted copy at read time, so a change to that copy must
  # reach an already-seeded $HOME/.gitconfig with no bootstrap re-run at
  # all. A second run would make this pass under the rejected embedding
  # design too (it would just regenerate the head from the changed
  # source), so it is exactly what must NOT happen for this test to
  # discriminate between the two designs.
  seed_host_gitconfig <<'HOSTCFG2'
[user]
	name = ChangedHostUser
	email = host@example.com
HOSTCFG2
  [ "$(GIT_CONFIG_GLOBAL="$HOME/.gitconfig" git config user.name)" = "ChangedHostUser" ]
}

@test "a session's override of a host-set key lands below the marker and survives regeneration" {
  setup_gitconfig_env
  seed_host_gitconfig <<'HOSTCFG'
[user]
	name = HostUser
	email = host@example.com
HOSTCFG
  run "$bootstrap"
  [ "$status" -eq 0 ]
  GIT_CONFIG_GLOBAL="$HOME/.gitconfig" git config --global user.name SessionChanged
  run "$bootstrap"
  [ "$status" -eq 0 ]
  [ "$(GIT_CONFIG_GLOBAL="$HOME/.gitconfig" git config user.name)" = "SessionChanged" ]
  marker_line=$(grep -nF '# ---- your own git config goes below this line; bootstrap will not touch it ----' "$HOME/.gitconfig" | head -n1 | cut -d: -f1)
  override_line=$(grep -nF 'SessionChanged' "$HOME/.gitconfig" | head -n1 | cut -d: -f1)
  [ "$override_line" -gt "$marker_line" ]
}

@test "a pre-existing .gitconfig with no marker (state 3) has its entire content preserved as the tail" {
  setup_gitconfig_env
  seed_host_gitconfig <<'HOSTCFG'
[user]
	name = HostUser
	email = host@example.com
HOSTCFG
  cat >"$HOME/.gitconfig" <<'SESSIONCFG'
[user]
	name = SessionWroteThisBeforeAnySeeding
[alias]
	co = checkout
	unmarked = "this predates the marker entirely"
SESSIONCFG
  run "$bootstrap"
  [ "$status" -eq 0 ]
  grep -qF 'SessionWroteThisBeforeAnySeeding' "$HOME/.gitconfig"
  grep -qF 'co = checkout' "$HOME/.gitconfig"
  grep -qF 'unmarked = "this predates the marker entirely"' "$HOME/.gitconfig"
  grep -qF '[include]' "$HOME/.gitconfig"
  marker_line=$(grep -nF '# ---- your own git config goes below this line; bootstrap will not touch it ----' "$HOME/.gitconfig" | head -n1 | cut -d: -f1)
  preserved_line=$(grep -nF 'SessionWroteThisBeforeAnySeeding' "$HOME/.gitconfig" | head -n1 | cut -d: -f1)
  [ "$preserved_line" -gt "$marker_line" ]
}
