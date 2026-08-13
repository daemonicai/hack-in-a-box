#!/usr/bin/env bats
# Smoke test for the repository skeleton (block 1.1-1.5). Later sections add
# suites that exercise shape resolution and box lifecycle; this one only
# proves the entry script is real.

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  entry="$repo_root/hackinabox"
}

@test "hackinabox exists and is executable" {
  [ -f "$entry" ]
  [ -x "$entry" ]
}

@test "hackinabox is syntactically valid bash" {
  run bash -n "$entry"
  [ "$status" -eq 0 ]
}

@test "hackinabox with no arguments exits non-zero and prints usage" {
  run "$entry"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Usage: hackinabox"* ]]
}

@test "hackinabox --help exits zero and prints usage" {
  run "$entry" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: hackinabox"* ]]
}

@test "hackinabox rejects an unimplemented subcommand rather than pretending" {
  run "$entry" shell mybox
  [ "$status" -ne 0 ]
  [[ "$output" == *"not implemented"* ]]
}
