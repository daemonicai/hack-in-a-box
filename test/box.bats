#!/usr/bin/env bats
# lib/box.sh — box container lifecycle: create-if-absent, start-if-stopped
# (block 5.2). Runs entirely against a stub `docker` on PATH: `make test`
# must not require a live Docker daemon (make image is deliberately not a
# gate for exactly that reason). The stub tracks state under
# $DOCKER_STUB_STATE (which containers/images exist) and logs every
# invocation verbatim to $DOCKER_STUB_LOG, which the assertions below read
# to check WHAT was run and WHAT was not -- the ordering guarantee
# ("no container is created or started" on a failing preflight) can only be
# tested by proving a call never happened, not just by a non-zero exit.

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  scratch_home="$BATS_TEST_TMPDIR/home"
  mkdir -p "$scratch_home/.hackinabox/boxes"
  mkdir -p "$scratch_home/proj"

  stub_bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$stub_bin"
  docker_state="$BATS_TEST_TMPDIR/docker-state"
  docker_log="$BATS_TEST_TMPDIR/docker.log"
  mkdir -p "$docker_state/containers" "$docker_state/images"
  : >"$docker_log"

  cat >"$stub_bin/docker" <<EOF
#!/usr/bin/env bash
set -euo pipefail
state="$docker_state"
printf '%s\n' "\$*" >>"$docker_log"

cmd=\$1; shift
case "\$cmd" in
  info)
    exit "\${DOCKER_STUB_INFO_EXIT:-0}"
    ;;
  container)
    sub=\$1; shift
    name="\${*: -1}"
    [ "\$sub" = "inspect" ] || exit 1
    [ -e "\$state/containers/\$name" ]
    ;;
  image)
    sub=\$1; shift
    name="\${*: -1}"
    [ "\$sub" = "inspect" ] || exit 1
    [ -e "\$state/images/\$name" ]
    ;;
  build)
    exit_code="\${DOCKER_STUB_BUILD_EXIT:-0}"
    tag=""
    args=("\$@")
    for ((i = 0; i < \${#args[@]}; i++)); do
      if [ "\${args[\$i]}" = "-t" ]; then tag="\${args[\$((i + 1))]:-}"; fi
    done
    if [ "\$exit_code" = "0" ] && [ -n "\$tag" ]; then
      touch "\$state/images/\$tag"
    fi
    exit "\$exit_code"
    ;;
  run)
    exit_code="\${DOCKER_STUB_RUN_EXIT:-0}"
    name=""
    args=("\$@")
    for ((i = 0; i < \${#args[@]}; i++)); do
      if [ "\${args[\$i]}" = "--name" ]; then name="\${args[\$((i + 1))]:-}"; fi
    done
    if [ "\$exit_code" = "0" ] && [ -n "\$name" ]; then
      touch "\$state/containers/\$name"
    fi
    exit "\$exit_code"
    ;;
  start)
    exit "\${DOCKER_STUB_START_EXIT:-0}"
    ;;
  *)
    echo "docker-stub: unhandled invocation: \$cmd \$*" >&2
    exit 1
    ;;
esac
EOF
  chmod +x "$stub_bin/docker"

  cat >"$stub_bin/ssh-add" <<'EOF'
#!/usr/bin/env bash
exit "${SSH_ADD_STUB_EXIT:-0}"
EOF
  chmod +x "$stub_bin/ssh-add"

  load_libs='
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    source "$1/lib/config.sh"
    source "$1/lib/preflight.sh"
    source "$1/lib/box.sh"'
}

write_shape() {
  local name=$1 content=$2
  printf '%s\n' "$content" >"$scratch_home/.hackinabox/boxes/$name.sh"
}

mark_container() { touch "$docker_state/containers/$1"; }
mark_image() { touch "$docker_state/images/$1"; }
log_has() { grep -qF -- "$1" "$docker_log"; }

# path_without_jq
# $PATH with every directory that resolves an executable `jq` removed, so a
# test can prove hib_preflight_jq's own check fires rather than relying on
# jq happening to be absent from the real host. Filters, rather than
# hardcoding a path like /usr/bin, so it holds on any host running this
# suite. Everything else on PATH (the stub docker/ssh-add) survives by the
# same filtering; bash survives not unconditionally but because macOS, this
# project's sole target platform, always has a `bash` resolvable on PATH —
# the same platform guarantee near-miss #7's bash-version guard (Makefile's
# BASH_MAJOR check) already leans on, which likewise trusts that some real
# bash is there to find rather than verifying a specific path.
path_without_jq() {
  local dir kept=()
  local IFS=:
  for dir in $PATH; do
    [ -x "$dir/jq" ] || kept+=("$dir")
  done
  IFS=:
  printf '%s\n' "${kept[*]}"
}

# Every helper injects PATH="$stub_bin:$PATH" so `docker`/`ssh-add` resolve
# to the stub while `jq`, `mkdir`, `mv`, `mktemp` etc still resolve to the
# real host tools hib_config_generate needs.
run_box_script() {
  local script=$1
  shift
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$@" \
    bash -c "set -euo pipefail; $load_libs
$script" _ "$repo_root"
}

# --- naming: hib_box_container_name / _volume_name / _image_tag ------------

@test "container/volume/image names follow the one-place naming scheme" {
  run_box_script 'hib_box_container_name "myproj"
hib_box_volume_name "myproj"
hib_box_image_tag "myproj"'
  [ "$status" -eq 0 ]
  [[ "$output" == *"hackinabox-myproj"* ]]
  [[ "$output" == *"hackinabox-myproj-home"* ]]
  [[ "$output" == *"hackinabox-myproj:latest"* ]]
}

@test "container name rejects an invalid box name via hib_shape_validate_name, not its own check" {
  run_box_script 'hib_box_container_name "../etc"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"invalid box name"* ]]
}

@test "base image, container \$HOME, and the SSH agent socket paths are the documented constants" {
  run_box_script 'hib_box_base_image
hib_box_home_container
hib_box_ssh_socket_host
hib_box_ssh_socket_container'
  [ "$status" -eq 0 ]
  [[ "$output" == *"hackinabox-base:latest"* ]]
  [[ "$output" == *"/home/hib"* ]]
  [[ "$output" == *"/run/host-services/ssh-auth.sock"* ]]
  [[ "$output" == *"/ssh-agent.sock"* ]]
}

# --- hib_box_container_exists: a predicate, not a die -----------------------

@test "container_exists is false for a container the stub has never seen" {
  run_box_script 'if hib_box_container_exists "myproj"; then echo YES; else echo NO; fi'
  [ "$status" -eq 0 ]
  [ "$output" = "NO" ]
}

@test "container_exists is true once the stub has recorded that container" {
  mark_container "hackinabox-myproj"
  run_box_script 'if hib_box_container_exists "myproj"; then echo YES; else echo NO; fi'
  [ "$status" -eq 0 ]
  [ "$output" = "YES" ]
}

# --- hib_box_ensure_image ----------------------------------------------------

@test "ensure_image builds and tags the project's own Dockerfile when one is declared" {
  mkdir -p "$scratch_home/proj"
  printf 'FROM hackinabox-base:latest\n' >"$scratch_home/proj/Dockerfile"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_shape_resolve "myproj"
hib_box_ensure_image "myproj"'
  [ "$status" -eq 0 ]
  [ "$output" = "hackinabox-myproj:latest" ]
  log_has "build -t hackinabox-myproj:latest -- $scratch_home/proj"
}

@test "ensure_image uses the base image directly, no docker build, when no Dockerfile is declared" {
  mark_image "hackinabox-base:latest"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_shape_resolve "myproj"
hib_box_ensure_image "myproj"'
  [ "$status" -eq 0 ]
  [ "$output" = "hackinabox-base:latest" ]
  ! log_has "build"
}

@test "ensure_image dies naming the fix when the base image is missing and there is no Dockerfile" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_shape_resolve "myproj"
hib_box_ensure_image "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"hackinabox-base:latest"* ]]
  [[ "$output" == *"make image"* ]]
  ! log_has "build"
}

@test "ensure_image dies naming the box when docker build itself fails" {
  mkdir -p "$scratch_home/proj"
  printf 'FROM hackinabox-base:latest\n' >"$scratch_home/proj/Dockerfile"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_shape_resolve "myproj"
hib_box_ensure_image "myproj"' DOCKER_STUB_BUILD_EXIT=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"docker build failed"* ]]
  [[ "$output" == *"myproj"* ]]
}

@test "ensure_image with no prior resolve dies naming the box, not with an unbound-variable error" {
  run_box_script 'hib_box_ensure_image "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"myproj"* ]]
  [[ "$output" != *"unbound variable"* ]]
}

# --- hib_box_create: docker run argument assembly ----------------------------

# The generated config is mounted as ONE read-only DIRECTORY at
# /run/hackinabox, not as two individual file mounts. This pins that
# decision, not the underlying behaviour it exists for: docker is stubbed
# here (as everywhere in this suite), and a stub has no inodes, so this
# test cannot reproduce -- and does not claim to reproduce -- the actual
# race a single-file bind mount loses to hib_config_write's mktemp+mv
# rename (docs/near-misses.md #9, "A single-FILE bind mount does not
# survive `mktemp`+`mv`" in docs/architecture-notes.md). That race was
# only ever observed against a real box. What this test guards is that
# nobody "simplifies" hib_box_create back to per-file mounts, which is
# exactly the regression that shipped once already.
@test "create mounts the \$HOME volume, the project (read-write), and the generated config directory (read-only)" {
  mark_image "hackinabox-base:latest"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_config_generate "myproj"
hib_shape_resolve "myproj"
hib_box_create "myproj"'
  [ "$status" -eq 0 ]
  log_has "run -d --name hackinabox-myproj -v hackinabox-myproj-home:/home/hib -v $scratch_home/proj:$scratch_home/proj -v $scratch_home/.hackinabox/run/myproj:/run/hackinabox:ro hackinabox-base:latest"
  ! log_has "settings.json:/run/hackinabox/settings.json"
  ! log_has "mcp.json:/run/hackinabox/mcp.json"
}

@test "create mounts every declared readonly_mounts entry, read-only, at its own host path" {
  mark_image "hackinabox-base:latest"
  touch "$scratch_home/.gitconfig"
  write_shape "myproj" '
project="$HOME/proj"
readonly_mounts=( "$HOME/.gitconfig" )
'
  run_box_script 'hib_config_generate "myproj"
hib_shape_resolve "myproj"
hib_box_create "myproj"'
  [ "$status" -eq 0 ]
  log_has "-v $scratch_home/.gitconfig:$scratch_home/.gitconfig:ro"
}

@test "create forwards the SSH agent socket only when ssh_agent=yes" {
  mark_image "hackinabox-base:latest"
  write_shape "myproj" '
project="$HOME/proj"
ssh_agent=yes
'
  run_box_script 'hib_config_generate "myproj"
hib_shape_resolve "myproj"
hib_box_create "myproj"'
  [ "$status" -eq 0 ]
  log_has "-v /run/host-services/ssh-auth.sock:/ssh-agent.sock -e SSH_AUTH_SOCK=/ssh-agent.sock"
}

@test "create adds no SSH agent mount at all when ssh_agent is not declared" {
  mark_image "hackinabox-base:latest"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_config_generate "myproj"
hib_shape_resolve "myproj"
hib_box_create "myproj"'
  [ "$status" -eq 0 ]
  ! log_has "ssh-agent.sock"
  ! log_has "SSH_AUTH_SOCK"
}

@test "create with no prior resolve dies naming the box, not with an unbound-variable error" {
  run_box_script 'hib_box_create "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"myproj"* ]]
  [[ "$output" != *"unbound variable"* ]]
}

# --- hib_box_start ------------------------------------------------------------

@test "start invokes docker start on the box's container name" {
  mark_container "hackinabox-myproj"
  run_box_script 'hib_box_start "myproj"'
  [ "$status" -eq 0 ]
  log_has "start -- hackinabox-myproj"
}

@test "start dies naming the box when docker start fails" {
  run_box_script 'hib_box_start "myproj"' DOCKER_STUB_START_EXIT=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"docker start failed"* ]]
  [[ "$output" == *"myproj"* ]]
}

# --- hib_box_ensure_running: the orchestrator, and its ordering ------------

@test "ensure_running creates the container on a box seen for the first time" {
  mark_image "hackinabox-base:latest"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_box_ensure_running "myproj"'
  [ "$status" -eq 0 ]
  log_has "run -d --name hackinabox-myproj"
  ! log_has "start --"
}

@test "ensure_running starts, and does not recreate, a box whose container already exists" {
  mark_container "hackinabox-myproj"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_box_ensure_running "myproj"'
  [ "$status" -eq 0 ]
  log_has "start -- hackinabox-myproj"
  ! log_has "run -d"
}

@test "ensure_running on a missing declared mount creates and starts nothing" {
  write_shape "myproj" '
project="$HOME/proj"
readonly_mounts=( "$HOME/does-not-exist" )
'
  run_box_script 'hib_box_ensure_running "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"$scratch_home/does-not-exist"* ]]
  # docker info (the reachability check) does run; create/start must not.
  log_has "info"
  ! log_has "run -d"
  ! log_has "start --"
}

@test "ensure_running with the docker socket unreachable creates and starts nothing" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_box_ensure_running "myproj"' DOCKER_STUB_INFO_EXIT=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"container runtime is not running"* ]]
  # info itself is logged; nothing beyond it ever ran.
  [ "$(wc -l <"$docker_log" | tr -d ' ')" = "1" ]
}

@test "ensure_running with jq missing creates and starts nothing" {
  write_shape "myproj" 'project="$HOME/proj"'
  # $stub_bin is prepended to PATH with jq's own directory filtered OUT
  # (not run_box_script, which keeps the full, unfiltered $PATH) -- that is
  # what makes `command -v jq` actually fail here, on any host, rather than
  # relying on the host happening to lack jq. Everything else callable
  # along the way (bash itself, the stub docker) stays resolvable.
  run env HOME="$scratch_home" PATH="$stub_bin:$(path_without_jq)" bash -c \
    "set -euo pipefail; $load_libs
hib_box_ensure_running \"myproj\"" _ "$repo_root"
  [ "$status" -ne 0 ]
  [[ "$output" == *"'jq' is required"* ]]
  log_has "info"
  ! log_has "run -d"
  ! log_has "start --"
}

@test "ensure_running with an unreachable host SSH agent creates and starts nothing" {
  write_shape "myproj" '
project="$HOME/proj"
ssh_agent=yes
'
  run_box_script 'hib_box_ensure_running "myproj"' SSH_ADD_STUB_EXIT=2
  [ "$status" -ne 0 ]
  [[ "$output" == *"no host SSH agent could be reached"* ]]
  ! log_has "run -d"
  ! log_has "start --"
}

@test "ensure_running with the base image missing creates and starts nothing" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_box_ensure_running "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"hackinabox-base:latest"* ]]
  [[ "$output" == *"make image"* ]]
  ! log_has "build"
  ! log_has "run -d"
  ! log_has "start --"
}

# --- docs/near-misses.md #8: the innermost guard is what propagates --------
#
# A die inside hib_box_ensure_image is already proven to fire when THAT
# function is called directly (the ensure_image tests above). This test
# forces the same docker-build failure through hib_box_create and
# hib_box_ensure_running, TWO more layers of $(...) composition
# (hib_box_create's `image=$(hib_box_ensure_image ...)`, then
# hib_box_ensure_running's plain call to hib_box_create), to prove the die
# still propagates all the way out.
#
# Forced, not assumed: removing hib_box_create's own
# `image=$(hib_box_ensure_image "$box") || die ...` (lib/box.sh:170) does
# NOT redden this test -- that call site is not itself nested inside
# another $(...), so plain `set -e` already propagates its failure, making
# that `|| die` defense-in-depth rather than load-bearing. Removing the
# INNERMOST guard instead -- hib_box_ensure_image's own
# `docker build ... || die ...` (lib/box.sh:139-140) -- does redden it.
# That inner guard is what this test actually pins. The outer one is kept
# for uniformity with every other $(...) site's `|| die` convention, not
# because every layer is independently required for propagation here.

@test "a docker build failure (the innermost near-miss #8 guard) propagates through hib_box_create and hib_box_ensure_running" {
  mkdir -p "$scratch_home/proj"
  printf 'FROM hackinabox-base:latest\n' >"$scratch_home/proj/Dockerfile"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_box_ensure_running "myproj"' DOCKER_STUB_BUILD_EXIT=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"docker build failed"* ]]
  [[ "$output" == *"myproj"* ]]
  log_has "build -t hackinabox-myproj:latest"
  ! log_has "run -d"
  ! log_has "start --"
}
