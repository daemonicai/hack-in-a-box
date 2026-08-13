#!/usr/bin/env bats
# Behavioural coverage for image/bootstrap.sh (block 2.1-2.5) that is
# testable without a Docker daemon: run it against a scratch $HOME on the
# host and assert what it creates and, separately, that a second run changes
# nothing (box-state spec, "Repeated starts do not duplicate setup").
# Everything that needs a real image — the installer, sudo, BASH_ENV wired
# through docker exec — is out of reach here and stays unverified until
# `make image` runs.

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
