#!/usr/bin/env bats
# Smoke test for the repository skeleton (block 1.1-1.5), plus `hackinabox
# shape` (block 4.3). lib/shape.sh and lib/config.sh have their own,
# thorough suites (test/shape.bats, test/config.bats); this file only
# exercises the entry script's own dispatch and presentation, against a
# scratch $HOME.

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  entry="$repo_root/hackinabox"
  scratch_home="$BATS_TEST_TMPDIR/home"
  mkdir -p "$scratch_home/.hackinabox/boxes"
  mkdir -p "$scratch_home/proj"
}

write_shape() {
  local name=$1 content=$2
  printf '%s\n' "$content" >"$scratch_home/.hackinabox/boxes/$name.sh"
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

@test "hackinabox stop/rebuild/reset/list are still not implemented (shape is the first real arm)" {
  for verb in stop rebuild reset list; do
    run "$entry" "$verb" mybox
    [ "$status" -ne 0 ]
    [[ "$output" == *"not implemented"* ]]
  done
}

# --- hackinabox shape (task 4.3) --------------------------------------------

@test "hackinabox shape with no box name fails with a usage message" {
  run env HOME="$scratch_home" "$entry" shape
  [ "$status" -ne 0 ]
  [[ "$output" == *"usage: hackinabox shape"* ]]
}

@test "hackinabox shape on an undeclared box fails naming the box" {
  run env HOME="$scratch_home" "$entry" shape nosuchbox
  [ "$status" -ne 0 ]
  [[ "$output" == *"no such box 'nosuchbox'"* ]]
}

@test "hackinabox shape prints the box name and shape file path" {
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"Box:         mybox"* ]]
  [[ "$output" == *"Shape file:  $scratch_home/.hackinabox/boxes/mybox.sh"* ]]
}

@test "hackinabox shape prints the writable directory's host and container paths" {
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"host:      $scratch_home/proj"* ]]
  [[ "$output" == *"container: $scratch_home/proj"* ]]
}

@test "hackinabox shape prints '(none declared)' for a box with no mounts and no MCP servers" {
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  mounts_line=$(printf '%s\n' "$output" | grep -A1 '^Read-only mounts:' | tail -1)
  [[ "$mounts_line" == *"(none declared)"* ]]
  mcp_line=$(printf '%s\n' "$output" | grep -A1 '^Host MCP servers:' | tail -1)
  [[ "$mcp_line" == *"(none declared)"* ]]
}

@test "hackinabox shape enumerates every read-only mount and every host MCP server" {
  touch "$scratch_home/.gitconfig"
  write_shape "mybox" '
project="$HOME/proj"
readonly_mounts=( "$HOME/.gitconfig" )
host_mcp=( "xcode=http://host.docker.internal:8765/mcp" )
ssh_agent=yes
'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"$scratch_home/.gitconfig -> $scratch_home/.gitconfig"* ]]
  [[ "$output" == *"xcode = http://host.docker.internal:8765/mcp"* ]]
  [[ "$output" == *"SSH agent forwarded: yes"* ]]
}

@test "hackinabox shape shows a declared-but-missing mount rather than hiding it" {
  write_shape "mybox" '
project="$HOME/proj"
readonly_mounts=( "$HOME/does-not-exist" )
'
  run env HOME="$scratch_home" "$entry" shape mybox
  # 4.3's job is to surface the truth about the box; 5.1 owns failing on
  # it. This command must still exit zero and list the miss.
  [ "$status" -eq 0 ]
  [[ "$output" == *"Missing on host"* ]]
  [[ "$output" == *"$scratch_home/does-not-exist"* ]]
}

@test "hackinabox shape omits the 'Missing on host' section entirely when nothing is missing" {
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" != *"Missing on host"* ]]
}

# --- the subcommand verb list: three independent copies, pinned together ---
#
# lib/shape.sh's hib_shape_reserved_names, this script's usage() heredoc,
# and its `case` dispatch arms are three unsynchronised lists of the same
# six verbs, in two files from two different blocks. Nothing asserted they
# agreed. A verb added to the dispatcher without also reaching the reserved
# list means a box could be named after it.

@test "the reserved verb list, hackinabox's usage text, and its dispatch arms all agree" {
  local reserved usage_verbs case_verbs

  reserved=$(env HOME="$scratch_home" bash -c '
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    printf "%s\n" "${hib_shape_reserved_names[@]}"' _ "$repo_root" | sort)

  # Every "       hackinabox <verb> ..." usage line except the bare
  # "Usage: hackinabox <box> ..." invocation line, which names no verb.
  usage_verbs=$("$entry" --help | awk '/^       hackinabox [a-z]/ {print $2}' | sort)

  # Every case-pattern line in the dispatch, excluding -h|--help and the
  # bare-box fallthrough *) -- both are not box-name verbs.
  case_verbs=$(awk '/case "\$1" in/,/^  esac/' "$entry" \
    | grep -E '^[[:space:]]*[A-Za-z0-9_|*, -]+\)[[:space:]]*$' \
    | grep -v -- '--help' \
    | grep -v -- '^[[:space:]]*\*)' \
    | sed -E 's/^[[:space:]]*//; s/\)[[:space:]]*$//' \
    | tr '|' '\n' \
    | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' \
    | sort)

  [ -n "$reserved" ]
  [ "$reserved" = "$usage_verbs" ]
  [ "$reserved" = "$case_verbs" ]
}
