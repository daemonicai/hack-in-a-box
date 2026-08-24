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
  mkdir -p "$docker_state/containers" "$docker_state/images" "$docker_state/running" "$docker_state/volumes"
  : >"$docker_log"

  # State model: $docker_state/containers/<name> = created,
  # $docker_state/running/<name> = currently running (present alongside a
  # containers/ marker; a `stop` removes only the running/ marker, `rm`
  # removes both). $docker_state/images/<tag>, when present, HOLDS the
  # image's "Created" timestamp as its file content, so `image inspect -f
  # '{{.Created}}'` (hib_box_image_created) has something real to print.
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
    [ "\$sub" = "inspect" ] || exit 1
    fmt=""
    args=()
    while [ \$# -gt 0 ]; do
      case "\$1" in
        -f) fmt="\$2"; shift 2 ;;
        --) shift ;;
        *) args+=("\$1"); shift ;;
      esac
    done
    name="\${args[-1]}"
    [ -e "\$state/containers/\$name" ] || exit 1
    if [ -n "\$fmt" ]; then
      if [ -e "\$state/running/\$name" ]; then printf 'true'; else printf 'false'; fi
    fi
    exit 0
    ;;
  image)
    sub=\$1; shift
    [ "\$sub" = "inspect" ] || exit 1
    fmt=""
    args=()
    while [ \$# -gt 0 ]; do
      case "\$1" in
        -f) fmt="\$2"; shift 2 ;;
        --) shift ;;
        *) args+=("\$1"); shift ;;
      esac
    done
    name="\${args[-1]}"
    [ -e "\$state/images/\$name" ] || exit 1
    if [ -n "\$fmt" ]; then
      cat "\$state/images/\$name"
    fi
    exit 0
    ;;
  build)
    exit_code="\${DOCKER_STUB_BUILD_EXIT:-0}"
    tag=""
    args=("\$@")
    for ((i = 0; i < \${#args[@]}; i++)); do
      if [ "\${args[\$i]}" = "-t" ]; then tag="\${args[\$((i + 1))]:-}"; fi
    done
    if [ "\$exit_code" = "0" ] && [ -n "\$tag" ]; then
      printf '%s' "\${DOCKER_STUB_IMAGE_CREATED:-2026-01-01T00:00:00Z}" >"\$state/images/\$tag"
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
      touch "\$state/running/\$name"
    fi
    exit "\$exit_code"
    ;;
  start)
    exit_code="\${DOCKER_STUB_START_EXIT:-0}"
    name="\${*: -1}"
    if [ "\$exit_code" = "0" ]; then touch "\$state/running/\$name"; fi
    exit "\$exit_code"
    ;;
  stop)
    exit_code="\${DOCKER_STUB_STOP_EXIT:-0}"
    name="\${*: -1}"
    if [ "\$exit_code" = "0" ]; then rm -f "\$state/running/\$name"; fi
    exit "\$exit_code"
    ;;
  rm)
    exit_code="\${DOCKER_STUB_RM_EXIT:-0}"
    name="\${*: -1}"
    if [ "\$exit_code" = "0" ]; then
      rm -f "\$state/containers/\$name" "\$state/running/\$name"
    fi
    exit "\$exit_code"
    ;;
  volume)
    sub=\$1; shift
    case "\$sub" in
      rm)
        exit_code="\${DOCKER_STUB_VOLUME_RM_EXIT:-0}"
        name="\${*: -1}"
        if [ "\$exit_code" = "0" ]; then rm -f "\$state/volumes/\$name"; fi
        exit "\$exit_code"
        ;;
      *)
        echo "docker-stub: unhandled volume subcommand: \$sub" >&2
        exit 1
        ;;
    esac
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

mark_container() {
  touch "$docker_state/containers/$1"
  touch "$docker_state/running/$1"
}
mark_stopped_container() { touch "$docker_state/containers/$1"; }
mark_image() { printf '%s' "${2:-2026-01-01T00:00:00Z}" >"$docker_state/images/$1"; }
mark_volume() { touch "$docker_state/volumes/$1"; }
log_has() { grep -qF -- "$1" "$docker_log"; }
# The negation must live INSIDE this helper. A bare `! cmd` is on POSIX's
# errexit exemption list (alongside `if`/`while` conditions and non-final
# `&&`/`||` elements), so `! log_has x` cannot fail a test whatever log_has
# returns. 48 assertions across three suites were written that way and
# asserted nothing. Forced: see test/negation.bats.
log_lacks() { ! grep -qF -- "$1" "$docker_log"; }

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

# run_box_script_stdin STDIN SCRIPT [ENV_VARS...]
# Like run_box_script, but with STDIN fed to the invoked bash -c process —
# needed only by hib_box_reset's confirmation prompt, which reads from
# stdin rather than taking a flag. A here-string (`<<<`) is NOT closed
# stdin -- it hands `read` one line (the string plus the here-string's own
# trailing newline), which `read` consumes successfully. Use this helper
# only for an actual answer (including a deliberately blank one); use
# run_box_script_closed_stdin below for genuine EOF (near-miss #10).
run_box_script_stdin() {
  local stdin_data=$1 script=$2
  shift 2
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$@" \
    bash -c "set -euo pipefail; $load_libs
$script" _ "$repo_root" <<<"$stdin_data"
}

# run_box_script_closed_stdin SCRIPT [ENV_VARS...]
# Like run_box_script, but with stdin genuinely CLOSED (`</dev/null`), not
# fed a blank line — the only thing that makes `read` itself return
# non-zero, distinct from run_box_script_stdin "" above (near-miss #10:
# a here-string is not EOF, and a test asserting EOF behaviour through one
# is pinned to the wrong condition).
run_box_script_closed_stdin() {
  local script=$1
  shift
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$@" \
    bash -c "set -euo pipefail; $load_libs
$script" _ "$repo_root" </dev/null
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
  log_lacks "build"
}

@test "ensure_image dies naming the fix when the base image is missing and there is no Dockerfile" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_shape_resolve "myproj"
hib_box_ensure_image "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"hackinabox-base:latest"* ]]
  [[ "$output" == *"make image"* ]]
  log_lacks "build"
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
  log_lacks "settings.json:/run/hackinabox/settings.json"
  log_lacks "mcp.json:/run/hackinabox/mcp.json"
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
  log_lacks "ssh-agent.sock"
  log_lacks "SSH_AUTH_SOCK"
}

@test "create sets GIT_SSH_COMMAND at the known_hosts container path only when ssh_agent=yes" {
  mark_image "hackinabox-base:latest"
  write_shape "myproj" '
project="$HOME/proj"
ssh_agent=yes
'
  run_box_script 'hib_config_generate "myproj"
hib_shape_resolve "myproj"
hib_box_create "myproj"'
  [ "$status" -eq 0 ]
  log_has "-e GIT_SSH_COMMAND=ssh -o UserKnownHostsFile=/run/hackinabox/known_hosts -o GlobalKnownHostsFile=/run/hackinabox/known_hosts"
}

@test "create adds no GIT_SSH_COMMAND at all when ssh_agent is not declared" {
  mark_image "hackinabox-base:latest"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_config_generate "myproj"
hib_shape_resolve "myproj"
hib_box_create "myproj"'
  [ "$status" -eq 0 ]
  log_lacks "GIT_SSH_COMMAND"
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
  log_lacks "start --"
}

@test "ensure_running starts, and does not recreate, a box whose container already exists" {
  mark_container "hackinabox-myproj"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_box_ensure_running "myproj"'
  [ "$status" -eq 0 ]
  log_has "start -- hackinabox-myproj"
  log_lacks "run -d"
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
  log_lacks "run -d"
  log_lacks "start --"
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
  log_lacks "run -d"
  log_lacks "start --"
}

@test "ensure_running with an unreachable host SSH agent creates and starts nothing" {
  write_shape "myproj" '
project="$HOME/proj"
ssh_agent=yes
'
  run_box_script 'hib_box_ensure_running "myproj"' SSH_ADD_STUB_EXIT=2
  [ "$status" -ne 0 ]
  [[ "$output" == *"no host SSH agent could be reached"* ]]
  log_lacks "run -d"
  log_lacks "start --"
}

@test "ensure_running with the base image missing creates and starts nothing" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_box_ensure_running "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"hackinabox-base:latest"* ]]
  [[ "$output" == *"make image"* ]]
  log_lacks "build"
  log_lacks "run -d"
  log_lacks "start --"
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
  log_lacks "run -d"
  log_lacks "start --"
}

# --- hib_box_stop (5.5) -------------------------------------------------------

@test "stop invokes docker stop on the box's container name" {
  mark_container "hackinabox-myproj"
  run_box_script 'hib_box_stop "myproj"'
  [ "$status" -eq 0 ]
  log_has "stop -- hackinabox-myproj"
}

@test "stop dies naming the box when docker stop fails" {
  run_box_script 'hib_box_stop "myproj"' DOCKER_STUB_STOP_EXIT=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"docker stop failed"* ]]
  [[ "$output" == *"myproj"* ]]
}

# Block C review, blocker 1: hib_box_stop was the one lifecycle verb that
# never ran the universal Docker-reachable check, and nothing pinned that
# gap -- DOCKER_STUB_INFO_EXIT appeared exactly once in the whole block
# (list's own test), covering none of stop/rebuild/reset/shell.
@test "stop dies with the standard 'runtime is not running' message when the docker socket is unreachable" {
  mark_container "hackinabox-myproj"
  run_box_script 'hib_box_stop "myproj"' DOCKER_STUB_INFO_EXIT=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"container runtime is not running"* ]]
  log_lacks "stop --"
}

# --- hib_box_container_state / hib_box_image_created (5.6) -------------------

@test "container_state reports 'not created' for a box whose container has never existed" {
  run_box_script 'hib_box_container_state "myproj"'
  [ "$status" -eq 0 ]
  [ "$output" = "not created" ]
}

@test "container_state reports 'running' for a running container" {
  mark_container "hackinabox-myproj"
  run_box_script 'hib_box_container_state "myproj"'
  [ "$status" -eq 0 ]
  [ "$output" = "running" ]
}

@test "container_state reports 'stopped' for a created-but-not-running container" {
  mark_stopped_container "hackinabox-myproj"
  run_box_script 'hib_box_container_state "myproj"'
  [ "$status" -eq 0 ]
  [ "$output" = "stopped" ]
}

@test "image_created prints the per-project image's timestamp when a per-project tag exists" {
  mark_image "hackinabox-myproj:latest" "2026-02-02T00:00:00Z"
  mark_image "hackinabox-base:latest" "2020-01-01T00:00:00Z"
  run_box_script 'hib_box_image_created "myproj"'
  [ "$status" -eq 0 ]
  [ "$output" = "2026-02-02T00:00:00Z" ]
}

@test "image_created falls back to the base image's timestamp when there is no per-project tag" {
  mark_image "hackinabox-base:latest" "2020-01-01T00:00:00Z"
  run_box_script 'hib_box_image_created "myproj"'
  [ "$status" -eq 0 ]
  [ "$output" = "2020-01-01T00:00:00Z" ]
}

@test "image_created reports 'no image' when neither the per-project tag nor the base image exists" {
  run_box_script 'hib_box_image_created "myproj"'
  [ "$status" -eq 0 ]
  [ "$output" = "no image" ]
}

# --- hib_box_known_names (5.6) ------------------------------------------------

@test "known_names lists every box's shape file, sorted, one name per line" {
  write_shape "zebra" 'project="$HOME/proj"'
  write_shape "alpha" 'project="$HOME/proj"'
  run_box_script 'hib_box_known_names'
  [ "$status" -eq 0 ]
  [ "$output" = "alpha
zebra" ]
}

@test "known_names prints nothing, not an error, when no box has ever been declared" {
  rm -rf "$scratch_home/.hackinabox/boxes"
  run_box_script 'hib_box_known_names; echo "STATUS-$?"'
  [ "$status" -eq 0 ]
  [ "$output" = "STATUS-0" ]
}

# --- hib_box_rebuild (5.5) -----------------------------------------------------
#
# "docker rm + docker run, never docker restart" (5.5's own wording, and the
# supervisor-carried §2/§3 finding it cites) — pinned both behaviourally
# (the log has "rm -f" and a fresh "run -d", the volume is never named) and
# by absence (no "restart" anywhere in the log).

@test "rebuild removes the existing container with docker rm -f, then recreates it via the create path" {
  mark_image "hackinabox-base:latest"
  mark_container "hackinabox-myproj"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_box_rebuild "myproj"'
  [ "$status" -eq 0 ]
  log_has "rm -f -- hackinabox-myproj"
  log_has "run -d --name hackinabox-myproj"
  log_lacks "restart"
}

# The original of this test asserted rebuild "never names the $HOME volume at
# all, so it cannot be removed". That is the opposite of what box-state
# requires: session state, history and caches SHALL survive a rebuild, which
# means the volume must be RE-ATTACHED, which means rebuild must name it --
# see lib/box.sh:209, `-v "$volume:$home_container"`. The assertion could
# never fail (a bare `! log_has` is exempt from errexit), so nothing ever
# reported that the test demanded a violation of the requirement it sat next
# to. Rewritten to pin the guarantee that was actually intended: rebuild must
# not DESTROY the volume, and must keep mounting it.
@test "rebuild re-attaches the \$HOME volume and never removes it" {
  mark_image "hackinabox-base:latest"
  mark_container "hackinabox-myproj"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_box_rebuild "myproj"'
  [ "$status" -eq 0 ]
  # Kept, not destroyed: no volume-removal verb reaches docker at all.
  log_lacks "volume rm"
  log_lacks "volume prune"
  # And positively re-attached -- the half the original omitted, and the half
  # box-state's "state survives rebuild" actually rests on.
  log_has "hackinabox-myproj-home:"
}

@test "rebuild on a box with no existing container just creates it (no docker rm attempted)" {
  mark_image "hackinabox-base:latest"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_box_rebuild "myproj"'
  [ "$status" -eq 0 ]
  log_lacks "rm -f"
  log_has "run -d --name hackinabox-myproj"
}

# Section 5 supervisor review, blocker 2: `hib_box_create` assembles a
# `-v <host>:<container>:ro` for every declared readonly_mounts entry, and
# `docker run -v` with a MISSING host source silently CREATES that
# directory on the host and exits 0 (measured live against a real box).
# rebuild ends by calling hib_box_create, so it must fail here rather than
# hand the box an empty mount with no message -- this is the guard for
# that; a prior version of this test asserted the opposite (`[ "$status"
# -eq 0 ]` on this exact shape) as correct.
@test "rebuild against a missing declared mount fails, naming the mount, and never reaches create" {
  mark_image "hackinabox-base:latest"
  write_shape "myproj" '
project="$HOME/proj"
readonly_mounts=( "$HOME/does-not-exist" )
'
  run_box_script 'hib_box_rebuild "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"$scratch_home/does-not-exist"* ]]
  log_lacks "run -d"
}

# The SSH-agent check, unlike the mount check above, stays skipped: whether
# the host agent holds an identity is a launchability question, irrelevant
# to recreating a container from what was already declared.
@test "rebuild does not run the SSH-agent preflight check" {
  mark_image "hackinabox-base:latest"
  write_shape "myproj" '
project="$HOME/proj"
ssh_agent=yes
'
  run_box_script 'hib_box_rebuild "myproj"' SSH_ADD_STUB_EXIT=2
  [ "$status" -eq 0 ]
  log_has "run -d --name hackinabox-myproj"
}

@test "rebuild dies naming the box when docker rm fails, and never reaches create" {
  mark_container "hackinabox-myproj"
  write_shape "myproj" 'project="$HOME/proj"'
  run_box_script 'hib_box_rebuild "myproj"' DOCKER_STUB_RM_EXIT=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"docker rm failed"* ]]
  [[ "$output" == *"myproj"* ]]
  log_lacks "run -d"
}

# --- hib_box_reset (5.5) -------------------------------------------------------
#
# "destroys the $HOME volume, and only that" — every test here also asserts
# the project directory is never named in any docker invocation, which is
# the positive-control half of "reset never touches the project directory":
# without it, a reset that also nuked the project mount would leave the
# same docker.log substrings this suite already checks for, and pass.

@test "reset with 'yes' confirmed removes the container, then the volume, naming both first" {
  mark_container "hackinabox-myproj"
  mark_volume "hackinabox-myproj-home"
  run_box_script_stdin "yes" 'hib_box_reset "myproj"'
  [ "$status" -eq 0 ]
  [[ "$output" == *"hackinabox-myproj"* ]]
  [[ "$output" == *"hackinabox-myproj-home"* ]]
  log_has "rm -f -- hackinabox-myproj"
  log_has "volume rm -- hackinabox-myproj-home"
  log_lacks "$scratch_home/proj"
}

@test "reset removes the volume even when the box's container was never created" {
  mark_volume "hackinabox-myproj-home"
  run_box_script_stdin "yes" 'hib_box_reset "myproj"'
  [ "$status" -eq 0 ]
  log_lacks "rm -f"
  log_has "volume rm -- hackinabox-myproj-home"
}

@test "reset without typing 'yes' destroys nothing" {
  mark_container "hackinabox-myproj"
  mark_volume "hackinabox-myproj-home"
  run_box_script_stdin "no" 'hib_box_reset "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"cancelled"* ]]
  log_lacks "rm -f"
  log_lacks "volume rm"
}

@test "reset with a blank answer (empty line, not 'yes') destroys nothing" {
  mark_container "hackinabox-myproj"
  mark_volume "hackinabox-myproj-home"
  run_box_script_stdin "" 'hib_box_reset "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"cancelled"* ]]
  log_lacks "rm -f"
  log_lacks "volume rm"
}

# Block C review, blocker 2 / near-miss #10: a here-string (`<<<""`, used
# by the test above) is NOT closed stdin -- it hands `read` a blank line,
# which `read -r reply || true` consumes successfully regardless of
# whether `|| true` is even present. Only genuine EOF (`</dev/null`) makes
# `read` itself fail, which is the actual condition `|| true` exists to
# survive: without it, `set -e` aborts the function silently at the failed
# `read`, before the "cancelled" message that explains why nothing
# happened ever runs. This test is what actually pins that guard; the one
# above pins a different, also-real input (a blank answer typed at the
# prompt).
@test "reset with genuine closed stdin (true EOF) destroys nothing and still reports cancellation" {
  mark_container "hackinabox-myproj"
  mark_volume "hackinabox-myproj-home"
  run_box_script_closed_stdin 'hib_box_reset "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"cancelled"* ]]
  log_lacks "rm -f"
  log_lacks "volume rm"
}

@test "reset dies naming the box when docker volume rm fails" {
  mark_volume "hackinabox-myproj-home"
  run_box_script_stdin "yes" 'hib_box_reset "myproj"' DOCKER_STUB_VOLUME_RM_EXIT=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"docker volume rm failed"* ]]
  [[ "$output" == *"myproj"* ]]
}
