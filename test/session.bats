#!/usr/bin/env bats
# lib/session.sh — session launch argument assembly (block 5.3/5.3a). Runs
# entirely against a stub `docker` on PATH: `make test` must not require a
# live Docker daemon, and — per the block's brief — agents cannot reach the
# Docker socket at all, so this stub is the only way `hib_session_argv`'s
# live `docker exec` calls (uid check, PATH capture) are exercised here.
#
# hib_session_argv never calls `exec` itself (untestable in-process, per
# ADR-0003) — it only populates HIB_SESSION_ARGV. Assertions print that
# array one element per line and compare against an EXACT expected value
# where the test's whole point is the assembled argv; substring checks are
# used only for die messages and for tests whose point is "this flag is
# present regardless of shape", not "this is the whole array".

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  scratch_home="$BATS_TEST_TMPDIR/home"
  mkdir -p "$scratch_home/.hackinabox/boxes"
  mkdir -p "$scratch_home/proj"

  stub_bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$stub_bin"
  docker_log="$BATS_TEST_TMPDIR/docker.log"
  : >"$docker_log"

  # Only `docker exec` is stubbed: hib_session_argv never calls `docker
  # run`/`start`/`build`/`container`/`image` -- those belong to lib/box.sh
  # and are already covered by test/box.bats. `bash -c` and `bash -lc` are
  # handled by DELIBERATELY DIFFERENT branches, with different default
  # output, so a regression from `-c` back to `-lc` (near-miss risk this
  # block's brief calls out by name) reddens the exact-assembly test below
  # rather than passing unnoticed -- confirmed by temporarily editing
  # lib/session.sh to call `bash -lc` and watching "argv assembles docker
  # exec -it ..." fail before restoring it.
  cat >"$stub_bin/docker" <<EOF
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "\$*" >>"$docker_log"

cmd=\$1; shift
case "\$cmd" in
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
