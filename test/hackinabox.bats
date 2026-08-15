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

  # A full docker stub (run/start/container/image/exec), used only by the
  # "bare invocation" tests at the bottom -- box lifecycle and session
  # argument assembly each have their own thorough suites (test/box.bats,
  # test/session.bats) against the same kind of stub; what is worth proving
  # HERE, at the entry-script level, is only that hackinabox's dispatch
  # wires hib_box_ensure_running -> hib_session_argv -> `exec docker ...`
  # correctly end to end -- the wiring a per-function unit test cannot see.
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
  exec)
    # Two call shapes reach here: hib_session_argv's own probes
    # ("exec -- <name> id -u" / "exec -- <name> bash -c '...'"), and the
    # final assembled launch line ("exec -it -e PATH=... -w <path> --
    # <name> claude ..."). Skip past any docker-exec-side flags (-it takes
    # no value, -e/-w each take one) up to the "--" or the container name,
    # so both shapes land on the same command dispatch below.
    args=("\$@")
    i=0
    while [ "\$i" -lt "\${#args[@]}" ]; do
      case "\${args[\$i]}" in
        -it) i=\$((i + 1)) ;;
        -e | -w) i=\$((i + 2)) ;;
        --)
          i=\$((i + 1))
          break
          ;;
        *) break ;;
      esac
    done
    i=\$((i + 1)) # container name, not needed by the stub itself
    subcmd="\${args[\$i]}"
    i=\$((i + 1))
    case "\$subcmd" in
      id)
        printf '%s\n' "\${DOCKER_STUB_UID:-1000}"
        ;;
      bash)
        flag="\${args[\$i]}"
        [ "\$flag" = "-c" ] || {
          echo "docker-stub: expected 'bash -c', got 'bash \$flag'" >&2
          exit 1
        }
        printf '%s' "\${DOCKER_STUB_PATH-/usr/local/bin:/usr/bin:/bin}"
        ;;
      claude)
        exit "\${DOCKER_STUB_CLAUDE_EXIT:-0}"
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
}

write_shape() {
  local name=$1 content=$2
  printf '%s\n' "$content" >"$scratch_home/.hackinabox/boxes/$name.sh"
}

mark_image() { touch "$docker_state/images/$1"; }
log_has() { grep -qF -- "$1" "$docker_log"; }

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

# --- bare invocation: hib_box_ensure_running -> hib_session_argv -> exec ----
#
# `exec` replaces the running bash process with the stub `docker`, so its
# exit status and output ARE what bats observes for the whole `run "$entry"
# ...` -- there is nothing left running to swallow it. That is what makes
# this end-to-end wiring, not just a proxy for lib/box.sh's and
# lib/session.sh's own suites.

@test "hackinabox <box> on a fresh box creates the container, then execs docker exec -it ... claude with the full launch line" {
  mark_image "hackinabox-base:latest"
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" mybox
  [ "$status" -eq 0 ]
  log_has "run -d --name hackinabox-mybox"
  log_has "exec -it -e PATH=/usr/local/bin:/usr/bin:/bin -w $scratch_home/proj -- hackinabox-mybox claude --dangerously-skip-permissions --settings /run/hackinabox/settings.json --mcp-config /run/hackinabox/mcp.json --strict-mcp-config"
}

@test "hackinabox <box> on an existing box starts (not recreates) it, then execs the same launch line" {
  mark_image "hackinabox-base:latest"
  mkdir -p "$docker_state/containers"
  touch "$docker_state/containers/hackinabox-mybox"
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" mybox
  [ "$status" -eq 0 ]
  log_has "start -- hackinabox-mybox"
  ! log_has "run -d"
  log_has "exec -it -e PATH=/usr/local/bin:/usr/bin:/bin -w $scratch_home/proj -- hackinabox-mybox claude"
}

@test "hackinabox <box> [claude-args...] passes the extra arguments through to the execd claude" {
  mark_image "hackinabox-base:latest"
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" mybox --resume
  [ "$status" -eq 0 ]
  log_has "--strict-mcp-config --resume"
}

@test "hackinabox <box> refuses to launch as root end to end, and never reaches docker exec claude" {
  mark_image "hackinabox-base:latest"
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" DOCKER_STUB_UID=0 "$entry" mybox
  [ "$status" -ne 0 ]
  [[ "$output" == *"uid 0"* ]]
  [[ "$output" == *"root"* ]]
  ! log_has "claude --dangerously-skip-permissions"
}
