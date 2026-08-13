#!/usr/bin/env bats
# Regression test for the gate surface's SCOPE, not its tools. The section-1
# remediation exists because a green gate run and a green run over almost
# nothing looked identical from outside — `build` was silently checking only
# `hackinabox` for the whole section, and nothing could see the difference.
# `make shell-files` prints the current SHELL_FILES list so that scope is
# assertable again; these tests read it directly rather than inferring scope
# from a gate's pass/fail.

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  cd "$repo_root" || return 1
  probe="$repo_root/image/gate-scope-probe.sh"
}

teardown() {
  rm -f "$probe"
}

@test "a script planted under image/ appears in gate scope" {
  printf '#!/usr/bin/env bash\ntrue\n' >"$probe"
  run make --no-print-directory shell-files
  [ "$status" -eq 0 ]
  [[ "$output" == *"image/gate-scope-probe.sh"* ]]
}

@test "nothing under docs/ ever appears in gate scope" {
  run make --no-print-directory shell-files
  [ "$status" -eq 0 ]
  [[ "$output" != *"docs/spike/bootstrap-prototype.sh"* ]]
}

@test "hackinabox appears in gate scope" {
  run make --no-print-directory shell-files
  [ "$status" -eq 0 ]
  [[ "$output" == *"hackinabox"* ]]
}

@test "lib/log.sh appears in gate scope" {
  run make --no-print-directory shell-files
  [ "$status" -eq 0 ]
  [[ "$output" == *"lib/log.sh"* ]]
}

@test "no .bats file is ever in gate scope" {
  run make --no-print-directory shell-files
  [ "$status" -eq 0 ]
  while IFS= read -r f; do
    [[ "$f" != *.bats ]]
  done <<<"$output"
}
