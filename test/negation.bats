#!/usr/bin/env bats
# Why `log_lacks` exists, pinned as a test rather than a comment.
#
# A command negated with a leading `!` is on POSIX's errexit exemption list,
# alongside `if`/`while` conditions and non-final `&&`/`||` elements. So in a
# bats test `! log_has "x"` CANNOT fail, whatever log_has returns: the failure
# is invisible to `set -e` and to bats' ERR trap, and the test sails past it.
#
# 48 assertions across test/box.bats, test/hackinabox.bats and test/session.bats
# were written that way and asserted nothing from the day they were added. One of
# them (box.bats, "rebuild never names the $HOME volume at all") demanded the
# OPPOSITE of box-state's "state survives rebuild" requirement, and nothing ever
# said so, because the assertion could not run.
#
# The fix is to put the negation INSIDE a helper, so the test calls a plain
# command whose exit status errexit does see. This file forces both halves: that
# the broken idiom really is silent, and that the helper really does fail. Both
# are asserted by running bats on a fixture and reading its result, because
# "does this abort a test" cannot be observed from inside the test it aborts.

setup() {
  fixture="$BATS_TEST_TMPDIR/fixture.bats"
  log="$BATS_TEST_TMPDIR/log"
  printf 'PRESENT\n' >"$log"
}

# Writes a fixture whose single test body is $1, against a log containing
# "PRESENT". Runs bats on it and leaves the result in $status / $output.
run_fixture() {
  cat >"$fixture" <<EOF
lacks() { ! grep -qF -- "\$1" "$log"; }
@test "subject" { $1; }
EOF
  run bats "$fixture"
}

@test "the helper form FAILS a test when the string is present (this is the fix)" {
  run_fixture 'lacks "PRESENT"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"not ok 1 subject"* ]]
}

@test "the helper form passes when the string is genuinely absent (no false alarm)" {
  run_fixture 'lacks "ABSENT"'
  [ "$status" -eq 0 ]
  [[ "$output" == *"ok 1 subject"* ]]
}

# The defect itself, pinned -- and its exact boundary, which is narrower than
# "a bare negation never asserts". errexit does not ABORT on `! cmd`, but a
# test's result is the exit status of its LAST command. So a bare negation
# that ends its test still fails it; one with anything after it is silent.
# That distinction decides which occurrences were hollow: of 48 in this repo,
# 21 were non-final and asserted nothing, while 27 happened to sit last.
@test "a bare negation with a command AFTER it does NOT fail (the hollow case)" {
  run_fixture '! grep -qF -- "PRESENT" '"$log"'; :'
  [ "$status" -eq 0 ]
  [[ "$output" == *"ok 1 subject"* ]]
}

@test "a bare negation that ENDS its test does fail (why only 21 of 48 were hollow)" {
  run_fixture '! grep -qF -- "PRESENT" '"$log"
  [ "$status" -ne 0 ]
  [[ "$output" == *"not ok 1 subject"* ]]
}

# Control: the harness does catch an ordinary failed assertion. Without this,
# "the bare-negation test passed" could equally mean bats never fails anything.
@test "control: an ordinary failing assertion DOES fail a test" {
  run_fixture '[ 1 -eq 2 ]'
  [ "$status" -ne 0 ]
  [[ "$output" == *"not ok 1 subject"* ]]
}

# Every suite that defines log_lacks must define it with the negation inside.
# A future edit that "simplifies" it back to a bare `!` at the call site would
# silence its whole suite, so pin the shape here rather than trusting review.
@test "every log_lacks definition keeps the negation inside the helper" {
  local repo_root count
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  count=0
  while IFS= read -r def; do
    [[ "$def" == *'log_lacks() { ! grep -qF -- "$1" "$docker_log"; }'* ]]
    count=$((count + 1))
  done < <(grep -h '^log_lacks()' "$repo_root"/test/*.bats)
  # Floor, not an exact count: it stops this test passing vacuously if the
  # discovery ever finds nothing.
  [ "$count" -ge 3 ]
}

@test "no bats suite still uses the bare-negation idiom for a log assertion" {
  local repo_root hits
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  hits=$(grep -hcE '^[[:space:]]*![[:space:]]+log_has' "$repo_root"/test/*.bats | paste -sd+ - | bc)
  [ "$hits" -eq 0 ]
}
