#!/usr/bin/env bats
# lib/preflight.sh — preflight checks (block 5.1). Every check that talks
# to a real tool (docker, ssh-add) does so against a stub on PATH: `make
# test` must not require a live Docker daemon (make image is deliberately
# not a gate for exactly that reason), and the real host's SSH agent state
# is not something a test may depend on either.

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  scratch_home="$BATS_TEST_TMPDIR/home"
  mkdir -p "$scratch_home/.hackinabox/boxes"
  mkdir -p "$scratch_home/proj"

  stub_bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$stub_bin"

  # A fake docker: only `info` is ever exercised by this suite (the other
  # subcommands are lib/box.sh's, tested in test/box.bats). Exit code is
  # driven by DOCKER_STUB_INFO_EXIT so both the reachable and unreachable
  # cases are real command failures, not assumptions about this host.
  cat >"$stub_bin/docker" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [ "${1:-}" = "info" ]; then
  exit "${DOCKER_STUB_INFO_EXIT:-0}"
fi
echo "docker-stub: unexpected invocation: $*" >&2
exit 1
EOF
  chmod +x "$stub_bin/docker"

  # A fake ssh-add: only `-l` is ever exercised (the check this file makes).
  # Exit code drives the three ssh-add states the spec distinguishes.
  cat >"$stub_bin/ssh-add" <<'EOF'
#!/usr/bin/env bash
exit "${SSH_ADD_STUB_EXIT:-0}"
EOF
  chmod +x "$stub_bin/ssh-add"

  load_libs='
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    source "$1/lib/preflight.sh"'
}

write_shape() {
  local name=$1 content=$2
  printf '%s\n' "$content" >"$scratch_home/.hackinabox/boxes/$name.sh"
}

# Each helper's own args are named locals; only the box name(s) cross into
# the inline script as bash -c positionals ($2, $3, ...) -- everything else
# (stub exit codes, PATH) travels as an environment variable instead, so
# there is exactly one place per helper that has to agree on positions.
preflight_docker() {
  local exit_code=$1
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" DOCKER_STUB_INFO_EXIT="$exit_code" \
    bash -c "set -euo pipefail; $load_libs
hib_preflight_docker" _ "$repo_root"
}

preflight_jq() {
  local path=$1
  run env HOME="$scratch_home" PATH="$path" \
    bash -c "set -euo pipefail; $load_libs
hib_preflight_jq" _ "$repo_root"
}

preflight_mounts() {
  local resolve_box=$1 check_box=$2
  run env HOME="$scratch_home" \
    bash -c "set -euo pipefail; $load_libs
if [ -n \"\$2\" ]; then hib_shape_resolve \"\$2\"; fi
hib_preflight_mounts \"\$3\"" _ "$repo_root" "$resolve_box" "$check_box"
}

preflight_ssh_agent() {
  local resolve_box=$1 check_box=$2 exit_code=$3
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" SSH_ADD_STUB_EXIT="$exit_code" \
    bash -c "set -euo pipefail; $load_libs
if [ -n \"\$2\" ]; then hib_shape_resolve \"\$2\"; fi
hib_preflight_ssh_agent \"\$3\"" _ "$repo_root" "$resolve_box" "$check_box"
}

preflight_all() {
  local box=$1 docker_exit=$2 ssh_exit=$3
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" \
    DOCKER_STUB_INFO_EXIT="$docker_exit" SSH_ADD_STUB_EXIT="$ssh_exit" \
    bash -c "set -euo pipefail; $load_libs
hib_preflight \"\$2\"" _ "$repo_root" "$box"
}

# --- hib_preflight_docker ----------------------------------------------------

@test "docker check passes when the socket is reachable" {
  preflight_docker 0
  [ "$status" -eq 0 ]
}

@test "docker check dies naming the runtime as not running, without hanging" {
  preflight_docker 1
  [ "$status" -ne 0 ]
  [[ "$output" == *"container runtime is not running"* ]]
}

# --- hib_preflight_jq --------------------------------------------------------

@test "jq check passes when jq is on PATH" {
  preflight_jq "$PATH"
  [ "$status" -eq 0 ]
}

@test "jq check dies naming jq when it is absent from PATH" {
  no_jq_bin="$BATS_TEST_TMPDIR/no-jq-bin"
  mkdir -p "$no_jq_bin"
  for tool in bash cat env; do
    real=$(command -v "$tool" || true)
    [ -n "$real" ] && ln -sf "$real" "$no_jq_bin/$tool"
  done
  preflight_jq "$no_jq_bin"
  [ "$status" -ne 0 ]
  [[ "$output" == *"'jq'"* ]]
}

# --- hib_preflight_mounts -----------------------------------------------------

@test "mounts check dies naming the specific missing path" {
  write_shape "mybox" '
project="$HOME/proj"
readonly_mounts=( "$HOME/does-not-exist" )
'
  preflight_mounts "mybox" "mybox"
  [ "$status" -ne 0 ]
  [[ "$output" == *"$scratch_home/does-not-exist"* ]]
}

@test "mounts check passes when every declared path is present" {
  touch "$scratch_home/.gitconfig"
  write_shape "mybox" '
project="$HOME/proj"
readonly_mounts=( "$HOME/.gitconfig" )
'
  preflight_mounts "mybox" "mybox"
  [ "$status" -eq 0 ]
}

@test "mounts check with no prior resolve dies naming the box, not with an unbound-variable error" {
  preflight_mounts "" "mybox"
  [ "$status" -ne 0 ]
  [[ "$output" == *"mybox"* ]]
  [[ "$output" != *"unbound variable"* ]]
}

@test "mounts check for a box other than the one last resolved dies naming both" {
  write_shape "boxa" 'project="$HOME/proj"'
  write_shape "boxb" 'project="$HOME/proj"'
  preflight_mounts "boxa" "boxb"
  [ "$status" -ne 0 ]
  [[ "$output" == *"boxa"* ]]
  [[ "$output" == *"boxb"* ]]
}

# --- hib_preflight_ssh_agent ---------------------------------------------------

@test "ssh agent check is skipped entirely when ssh_agent=no, even if the agent is unreachable" {
  write_shape "mybox" 'project="$HOME/proj"'
  preflight_ssh_agent "mybox" "mybox" 2
  [ "$status" -eq 0 ]
}

@test "ssh agent check passes when ssh_agent=yes and the agent holds an identity" {
  write_shape "mybox" 'project="$HOME/proj"
ssh_agent=yes'
  preflight_ssh_agent "mybox" "mybox" 0
  [ "$status" -eq 0 ]
}

@test "ssh agent check dies with an 'empty agent' message when the agent is reachable but holds nothing" {
  write_shape "mybox" 'project="$HOME/proj"
ssh_agent=yes'
  preflight_ssh_agent "mybox" "mybox" 1
  [ "$status" -ne 0 ]
  [[ "$output" == *"holds no identity"* ]]
}

@test "ssh agent check dies with a different, 'cannot connect' message when no agent is reachable" {
  write_shape "mybox" 'project="$HOME/proj"
ssh_agent=yes'
  preflight_ssh_agent "mybox" "mybox" 2
  [ "$status" -ne 0 ]
  [[ "$output" == *"no host SSH agent could be reached"* ]]
  [[ "$output" != *"holds no identity"* ]]
}

# --- hib_preflight: the aggregator, and its ordering ---------------------------

@test "hib_preflight passes end to end when every check is satisfied" {
  write_shape "mybox" 'project="$HOME/proj"
ssh_agent=yes'
  preflight_all "mybox" 0 0
  [ "$status" -eq 0 ]
}

@test "hib_preflight fails fast on the docker check, before ever reading the shape file" {
  # No shape file for 'nosuchbox' at all -- if the docker check did not run
  # first, this would instead die on a missing shape file, not on docker.
  preflight_all "nosuchbox" 1 0
  [ "$status" -ne 0 ]
  [[ "$output" == *"container runtime is not running"* ]]
}

@test "hib_preflight fails on a missing declared mount even when docker and ssh-add are fine" {
  write_shape "mybox" '
project="$HOME/proj"
readonly_mounts=( "$HOME/does-not-exist" )
'
  preflight_all "mybox" 0 0
  [ "$status" -ne 0 ]
  [[ "$output" == *"$scratch_home/does-not-exist"* ]]
}
