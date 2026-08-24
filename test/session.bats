#!/usr/bin/env bats
# lib/session.sh — session launch argument assembly (block 5.3/5.3a), and
# opening an interactive shell in a running box (block 5.4). Runs entirely
# against a stub `docker` on PATH: `make test` must not require a live
# Docker daemon, and — per the block's brief — agents cannot reach the
# Docker socket at all, so this stub is the only way hib_session_argv's and
# hib_shell_argv's live `docker` calls (uid check, PATH capture, container
# existence/start) are exercised here.
#
# Neither hib_session_argv nor hib_shell_argv calls `exec` itself
# (untestable in-process, per ADR-0003) — each only populates its own
# global array. Assertions print that array one element per line and
# compare against an EXACT expected value where the test's whole point is
# the assembled argv; substring checks are used only for die messages and
# for tests whose point is "this flag is present regardless of shape", not
# "this is the whole array".

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  scratch_home="$BATS_TEST_TMPDIR/home"
  mkdir -p "$scratch_home/.hackinabox/boxes"
  mkdir -p "$scratch_home/proj"

  stub_bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$stub_bin"
  docker_state="$BATS_TEST_TMPDIR/docker-state"
  docker_log="$BATS_TEST_TMPDIR/docker.log"
  mkdir -p "$docker_state/containers"
  : >"$docker_log"

  # `docker exec`, plus the three calls hib_shell_argv's shared
  # start-if-stopped path needs (info/container inspect/start) -- `docker
  # run`/`build`/`image` are NOT stubbed here: hib_shell_argv (9.3) never
  # creates a container, only lib/box.sh's create path does, and that is
  # already covered by test/box.bats. `bash -c` and `bash -lc` are handled
  # by DELIBERATELY DIFFERENT branches, with different default output, so a
  # regression from `-c` back to `-lc` (near-miss risk this block's brief
  # calls out by name) reddens the exact-assembly tests below rather than
  # passing unnoticed -- confirmed by temporarily editing lib/session.sh to
  # call `bash -lc` and watching "argv assembles docker exec -it ..." fail
  # before restoring it.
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
  start)
    exit "\${DOCKER_STUB_START_EXIT:-0}"
    ;;
  exec)
    [ "\$1" = "--" ] && shift
    shift # container name, not needed by the stub itself
    subcmd=\$1; shift
    case "\$subcmd" in
      id)
        exit_code="\${DOCKER_STUB_ID_EXIT:-0}"
        if [ "\$exit_code" = "0" ]; then
          printf '%s\n' "\${DOCKER_STUB_UID:-1000}"
        fi
        exit "\$exit_code"
        ;;
      bash)
        flag=\$1; shift
        case "\$flag" in
          -c)
            exit_code="\${DOCKER_STUB_PATH_EXIT:-0}"
            if [ "\$exit_code" = "0" ]; then
              printf '%s' "\${DOCKER_STUB_PATH-/usr/local/bin:/usr/bin:/bin}"
            fi
            exit "\$exit_code"
            ;;
          -lc)
            # A -lc call must never happen from correct code (5.3a). If it
            # ever does, this deliberately WRONG value makes the exact
            # assembly assertion fail loudly rather than passing on either
            # branch's output looking plausible.
            printf '%s' "/wrong/bash-lc-was-used:/usr/local/bin:/usr/bin:/bin"
            exit 0
            ;;
          *)
            echo "docker-stub: unhandled bash flag: \$flag" >&2
            exit 1
            ;;
        esac
        ;;
      *)
        echo "docker-stub: unhandled exec command: \$subcmd" >&2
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

  load_libs='
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    source "$1/lib/config.sh"
    source "$1/lib/preflight.sh"
    source "$1/lib/box.sh"
    source "$1/lib/session.sh"'
}

write_shape() {
  local name=$1 content=$2
  printf '%s\n' "$content" >"$scratch_home/.hackinabox/boxes/$name.sh"
}

mark_container() { touch "$docker_state/containers/$1"; }
log_has() { grep -qF -- "$1" "$docker_log"; }
# The negation must live INSIDE this helper. A bare `! cmd` is on POSIX's
# errexit exemption list (alongside `if`/`while` conditions and non-final
# `&&`/`||` elements), so `! log_has x` cannot fail a test whatever log_has
# returns. 48 assertions across three suites were written that way and
# asserted nothing. Forced: see test/negation.bats.
log_lacks() { ! grep -qF -- "$1" "$docker_log"; }

run_session_script() {
  local script=$1
  shift
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$@" \
    bash -c "set -euo pipefail; $load_libs
$script" _ "$repo_root"
}

# --- hib_session_argv: the full, exact assembly -----------------------------

@test "argv assembles docker exec -it, the resolved PATH, -w, and the full claude launch line" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_config_generate "myproj"
hib_session_argv "myproj"
printf "%s\n" "${HIB_SESSION_ARGV[@]}"'
  [ "$status" -eq 0 ]
  expected="exec
-it
-e
PATH=/usr/local/bin:/usr/bin:/bin
-w
$scratch_home/proj
--
hackinabox-myproj
claude
--dangerously-skip-permissions
--settings
/run/hackinabox/settings.json
--mcp-config
/run/hackinabox/mcp.json
--strict-mcp-config"
  [ "$output" = "$expected" ]
}

@test "extra claude-args are appended verbatim, including flags like --resume" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_config_generate "myproj"
hib_session_argv "myproj" "--resume" "some session id"
printf "%s\n" "${HIB_SESSION_ARGV[@]}"'
  [ "$status" -eq 0 ]
  last_two=$(printf '%s\n' "$output" | tail -2)
  [ "$last_two" = "--resume
some session id" ]
}

@test "--strict-mcp-config is present even when host_mcp servers ARE declared (never conditional)" {
  write_shape "myproj" '
project="$HOME/proj"
host_mcp=( "xcode=http://host.docker.internal:8765/mcp" )
'
  run_session_script 'hib_config_generate "myproj"
hib_session_argv "myproj"
printf "%s\n" "${HIB_SESSION_ARGV[@]}"'
  [ "$status" -eq 0 ]
  [[ "$output" == *"--strict-mcp-config"* ]]
  [[ "$output" == *"--dangerously-skip-permissions"* ]]
}

@test "argv assembly with no prior resolve dies naming the box, not with an unbound-variable error" {
  run_session_script 'hib_session_argv "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"myproj"* ]]
  [[ "$output" != *"unbound variable"* ]]
}

# --- root refusal ("Root launch is refused" scenario) -----------------------

@test "argv assembly refuses to launch as uid 0 (root), naming the cause" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_config_generate "myproj"
hib_session_argv "myproj"' DOCKER_STUB_UID=0
  [ "$status" -ne 0 ]
  [[ "$output" == *"uid 0"* ]]
  [[ "$output" == *"root"* ]]
  [[ "$output" == *"myproj"* ]]
}

@test "argv assembly proceeds when the box's effective user is non-root (the root guard is not vacuous)" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_config_generate "myproj"
hib_session_argv "myproj"
echo ASSEMBLED-OK' DOCKER_STUB_UID=1000
  [ "$status" -eq 0 ]
  [[ "$output" == *"ASSEMBLED-OK"* ]]
}

@test "argv assembly dies naming the box when the uid check itself fails (docker exec unreachable)" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_config_generate "myproj"
hib_session_argv "myproj"' DOCKER_STUB_ID_EXIT=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"myproj"* ]]
  [[ "$output" == *"effective user"* ]]
}

# --- 5.3a: the PATH capture must be guarded twice ---------------------------

@test "argv assembly refuses an empty resolved PATH rather than launching with none" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_config_generate "myproj"
hib_session_argv "myproj"' DOCKER_STUB_PATH=""
  [ "$status" -ne 0 ]
  [[ "$output" == *"myproj"* ]]
  [[ "$output" == *"empty"* ]]
  [[ "$output" == *"PATH"* ]]
}

@test "argv assembly dies naming the box when the PATH capture itself fails (docker exec unreachable)" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_config_generate "myproj"
hib_session_argv "myproj"' DOCKER_STUB_PATH_EXIT=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"myproj"* ]]
  [[ "$output" == *"PATH"* ]]
}

# --- 5.3a: bash -c, never bash -lc -------------------------------------------
#
# The exact-assembly test above already pins this behaviourally (the -lc
# stub branch returns a deliberately wrong value that would redden it).
# This is a second, independent guard against the source itself regressing.

@test "PATH resolution invokes 'bash -c', never 'bash -lc', in actual code (comments may still name -lc to explain why not)" {
  run grep -F -- 'bash -c ' "$repo_root/lib/session.sh"
  [ "$status" -eq 0 ]
  # Comment-only lines are stripped first: the header deliberately documents
  # `bash -lc`'s failure modes, by name, so a future edit does not
  # reintroduce it -- that documentation must not itself trip this pin.
  run bash -c "grep -v '^[[:space:]]*#' '$repo_root/lib/session.sh' | grep -F -- '-lc'"
  [ "$status" -ne 0 ]
}

# --- hib_shell_argv: 5.4, and the 9.3 start-not-create decision -------------

@test "shell refuses on a box with no container yet, naming the box and pointing at the plain launch command" {
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_shell_argv "myproj"'
  [ "$status" -ne 0 ]
  [[ "$output" == *"myproj"* ]]
  [[ "$output" == *"hackinabox myproj"* ]]
  log_lacks "start --"
}

@test "shell starts (never creates) an existing box's container" {
  mark_container "hackinabox-myproj"
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_shell_argv "myproj"'
  [ "$status" -eq 0 ]
  log_has "start -- hackinabox-myproj"
  log_lacks "run -d"
  log_lacks "run --"
}

@test "shell assembles docker exec -it, the resolved PATH, -w, and plain interactive bash (no flag) at the container" {
  mark_container "hackinabox-myproj"
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_shell_argv "myproj"
printf "%s\n" "${HIB_SHELL_ARGV[@]}"'
  [ "$status" -eq 0 ]
  expected="exec
-it
-e
PATH=/usr/local/bin:/usr/bin:/bin
-w
$scratch_home/proj
--
hackinabox-myproj
bash"
  [ "$output" = "$expected" ]
}

@test "shell dies naming the box when the start itself fails" {
  mark_container "hackinabox-myproj"
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_shell_argv "myproj"' DOCKER_STUB_START_EXIT=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"myproj"* ]]
  [[ "$output" == *"docker start failed"* ]]
}

# The source-pin for "never -l/-lc" already exists above for the whole
# file; this pins the shell launch line itself has no flag at all --
# neither -c NOR -l -- which that file-wide pin alone would not catch (a
# bare `bash -l` contains no "-c " substring and the file-wide check only
# forbids "-lc").
@test "shell's bash invocation in actual code carries no flag at all (source pin, distinct from the -lc pin above)" {
  run grep -F -- '"$name" bash)' "$repo_root/lib/session.sh"
  [ "$status" -eq 0 ]
}

# --- the equivalence 5.3a's PATH env var makes doubly load-bearing ---------
#
# session-launcher spec: shell "resolves the same tools AND ENVIRONMENT the
# session sees" — two things, not one. A prior version of this test
# compared only the assembled `-e PATH=...` element, which is why it was
# green and silent on blocker 1 (section 5 supervisor review): hib_shell_argv
# had no `-w` at all, so the shell landed at the image's WORKDIR while the
# session beside it landed at the project, and nothing here could have
# caught it because nothing here looked at `-w`.
#
# Widened to the FULL shared prefix both argvs assemble before they diverge
# on their final command (`claude ...` vs plain `bash`) -- everything from
# `exec` through the container name, byte for byte, off the identical
# stubbed docker-exec response. This would catch the next element that
# diverges between the two assemblers, not just this one.
@test "shell resolves the exact same environment (PATH and working directory) the session sees, off the same probe" {
  mark_container "hackinabox-myproj"
  write_shape "myproj" 'project="$HOME/proj"'
  run_session_script 'hib_config_generate "myproj"
hib_session_argv "myproj"
hib_shell_argv "myproj"
printf "%s\n" "${HIB_SESSION_ARGV[@]:0:8}"
printf -- "-- END --\n"
printf "%s\n" "${HIB_SHELL_ARGV[@]:0:8}"' DOCKER_STUB_PATH="/custom/from/nvm:/usr/local/bin:/usr/bin:/bin"
  [ "$status" -eq 0 ]
  expected="exec
-it
-e
PATH=/custom/from/nvm:/usr/local/bin:/usr/bin:/bin
-w
$scratch_home/proj
--
hackinabox-myproj
-- END --
exec
-it
-e
PATH=/custom/from/nvm:/usr/local/bin:/usr/bin:/bin
-w
$scratch_home/proj
--
hackinabox-myproj"
  [ "$output" = "$expected" ]
}
