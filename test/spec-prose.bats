#!/usr/bin/env bats
# Every capability spec under openspec/specs/ must say what it is for: its
# `## Purpose` section may not be missing, empty, or contain "TBD" (design.md
# decisions 2-3). The check is confined to `## Purpose` alone -- a
# requirement or scenario may legitimately say "TBD" while documenting
# deferred behaviour, and a whole-file scan would punish that honest text.
#
# Discovery is recursive under a given root (design decision 4): the OpenSpec
# template permits nested capability paths, and a non-recursive glob would
# skip them silently -- the same class of defect test/gate-scope.bats exists
# to prevent for SHELL_FILES. `openspec/changes/**` is excluded everywhere:
# delta specs there carry `## ADDED Requirements` and have no `## Purpose` at
# all, so asserting this property of them would be false on its face.
#
# A run that discovers zero spec files must fail, not pass -- near-miss
# shapes 1 and 7 in one line. That is asserted directly against a synthetic
# empty directory below, not inferred from any gate's pass/fail.

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  cd "$repo_root" || return 1
}

# Prints the path of every capability spec.md found recursively under $1,
# excluding anything under an openspec/changes/ path.
discover_specs() {
  find "$1" -type f -name 'spec.md' -not -path '*/openspec/changes/*' 2>/dev/null
}

# Prints the body of $1's `## Purpose` section: the lines strictly between
# the `## Purpose` heading and the next `## ` heading (or end of file).
# Prints nothing if the section is absent.
purpose_body() {
  awk '
    /^## Purpose[[:space:]]*$/ { in_purpose = 1; next }
    in_purpose && /^## / { exit }
    in_purpose { print }
  ' "$1"
}

# Fails (prints a reason, exits 1) if $1's ## Purpose is missing, empty, or
# contains TBD (case-insensitive). Exits 0 otherwise.
assert_purpose_says_something() {
  local spec="$1" body trimmed
  body="$(purpose_body "$spec")"
  trimmed="$(printf '%s' "$body" | tr -d '[:space:]')"
  if [ -z "$trimmed" ]; then
    echo "missing or empty ## Purpose: $spec" >&2
    return 1
  fi
  if printf '%s' "$body" | grep -qi 'TBD'; then
    echo "## Purpose still contains TBD: $spec" >&2
    return 1
  fi
  return 0
}

# Fails unless at least 6 spec.md files are discovered under $1. This is the
# floor from design decision 4/task 2.3 -- a discovery run that covers
# nothing must not report success.
assert_at_least_six_specs() {
  local root="$1" count
  count=$(discover_specs "$root" | grep -c . || true)
  if [ "$count" -lt 6 ]; then
    echo "found only $count spec file(s) under $root, expected at least 6" >&2
    return 1
  fi
  return 0
}

@test "spec discovery under openspec/specs meets the six-capability floor" {
  run assert_at_least_six_specs "openspec/specs"
  [ "$status" -eq 0 ]
}

@test "spec discovery over a directory with no specs fails the floor" {
  empty_dir="$BATS_TEST_TMPDIR/no-specs"
  mkdir -p "$empty_dir"
  run assert_at_least_six_specs "$empty_dir"
  [ "$status" -ne 0 ]
  [[ "$output" == *"found only 0 spec file(s)"* ]]
}

@test "discovery reaches a nested capability and still excludes openspec/changes" {
  root="$BATS_TEST_TMPDIR/openspec"
  nested="$root/specs/identity/user-auth/spec.md"
  # Deliberately SHALLOWER than $nested (3 levels under $root vs 4), not at the
  # realistic changes/<name>/specs/<cap>/spec.md depth of 5. The exclusion
  # assertion below is negative, so it also passes when discovery simply never
  # reaches the file: at depth 5 a discovery narrowed to `-maxdepth 4` would
  # keep the positive assertion green and silence the negative one for the
  # wrong reason. Placed above the nested spec, any depth limit that still
  # finds $nested also finds $changes, so only the path exclusion can keep it
  # out of the output.
  changes="$root/changes/some-change/spec.md"
  mkdir -p "$(dirname "$nested")" "$(dirname "$changes")"
  cat >"$nested" <<'EOF'
## Purpose
Nested capability fixture, deeper than the flat layout, used only to pin that discovery is
recursive rather than confined to the top level.

## Requirements
### Requirement: Something
The system SHALL do something.
EOF
  cat >"$changes" <<'EOF'
## ADDED Requirements
### Requirement: Something
The system SHALL do something.
EOF
  run discover_specs "$root"
  [ "$status" -eq 0 ]
  [[ "$output" == *"$nested"* ]]
  [[ "$output" != *"$changes"* ]]
}

@test "every discovered capability spec has a non-empty ## Purpose without TBD" {
  while IFS= read -r spec; do
    run assert_purpose_says_something "$spec"
    [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  done < <(discover_specs "openspec/specs")
}

@test "a spec with no ## Purpose section fails the check" {
  fixture="$BATS_TEST_TMPDIR/no-purpose-cap/spec.md"
  mkdir -p "$(dirname "$fixture")"
  cat >"$fixture" <<'EOF'
# no-purpose-cap Specification

## Requirements
### Requirement: Something
The system SHALL do something.
EOF
  run assert_purpose_says_something "$fixture"
  [ "$status" -ne 0 ]
  [[ "$output" == *"missing or empty ## Purpose"* ]]
}

@test "a spec with an empty ## Purpose section fails the check" {
  fixture="$BATS_TEST_TMPDIR/empty-purpose-cap/spec.md"
  mkdir -p "$(dirname "$fixture")"
  cat >"$fixture" <<'EOF'
# empty-purpose-cap Specification

## Purpose

## Requirements
### Requirement: Something
The system SHALL do something.
EOF
  run assert_purpose_says_something "$fixture"
  [ "$status" -ne 0 ]
  [[ "$output" == *"missing or empty ## Purpose"* ]]
}

@test "a spec whose ## Purpose contains TBD fails the check" {
  fixture="$BATS_TEST_TMPDIR/tbd-purpose-cap/spec.md"
  mkdir -p "$(dirname "$fixture")"
  cat >"$fixture" <<'EOF'
# tbd-purpose-cap Specification

## Purpose
TBD - created by archiving change boxed-claude-sessions. Update Purpose after archive.

## Requirements
### Requirement: Something
The system SHALL do something.
EOF
  run assert_purpose_says_something "$fixture"
  [ "$status" -ne 0 ]
  [[ "$output" == *"contains TBD"* ]]
}

@test "a spec whose ## Purpose contains TBD reworded by one word still fails" {
  fixture="$BATS_TEST_TMPDIR/tbd-reworded-cap/spec.md"
  mkdir -p "$(dirname "$fixture")"
  cat >"$fixture" <<'EOF'
# tbd-reworded-cap Specification

## Purpose
TBD - generated when this capability's change was archived. Fill in the real purpose later.

## Requirements
### Requirement: Something
The system SHALL do something.
EOF
  run assert_purpose_says_something "$fixture"
  [ "$status" -ne 0 ]
  [[ "$output" == *"contains TBD"* ]]
}

@test "a spec whose ## Purpose says something real passes the check" {
  fixture="$BATS_TEST_TMPDIR/real-purpose-cap/spec.md"
  mkdir -p "$(dirname "$fixture")"
  cat >"$fixture" <<'EOF'
# real-purpose-cap Specification

## Purpose
This capability exists so that a session can do the one thing its requirements describe, checkable
against them.

## Requirements
### Requirement: Something
The system SHALL do something.
EOF
  run assert_purpose_says_something "$fixture"
  [ "$status" -eq 0 ]
}

@test "the ## Purpose check ignores a legitimate TBD below the Purpose section" {
  fixture="$BATS_TEST_TMPDIR/deferred-requirement-cap/spec.md"
  mkdir -p "$(dirname "$fixture")"
  cat >"$fixture" <<'EOF'
# deferred-requirement-cap Specification

## Purpose
This capability exists so that a session can do the one thing its requirements describe, checkable
against them.

## Requirements
### Requirement: Something deferred
The system SHALL eventually do something. Scope TBD, deferred to a future change.
EOF
  run assert_purpose_says_something "$fixture"
  [ "$status" -eq 0 ]
}
