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

  # A full docker stub (run/start/stop/rm/volume/container/image/exec),
  # used only by the "bare invocation" and lifecycle-verb tests at the
  # bottom -- box lifecycle and session argument assembly each have their
  # own thorough suites (test/box.bats, test/session.bats) against the
  # same kind of stub; what is worth proving HERE, at the entry-script
  # level, is only that hackinabox's dispatch wires each verb to the right
  # lib/*.sh function and, where relevant, the right `exec docker ...`
  # end to end -- the wiring a per-function unit test cannot see.
  stub_bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$stub_bin"
  docker_state="$BATS_TEST_TMPDIR/docker-state"
  docker_log="$BATS_TEST_TMPDIR/docker.log"
  mkdir -p "$docker_state/containers" "$docker_state/running" "$docker_state/images" "$docker_state/volumes"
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
        flag="\${args[\$i]:-}"
        case "\$flag" in
          -c)
            printf '%s' "\${DOCKER_STUB_PATH-/usr/local/bin:/usr/bin:/bin}"
            ;;
          "")
            # hackinabox shell's final launch line: plain interactive
            # bash, no trailing flag at all (task 5.4).
            :
            ;;
          *)
            echo "docker-stub: unexpected bash flag: \$flag" >&2
            exit 1
            ;;
        esac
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

mark_image() { printf '%s' "${2:-2026-01-01T00:00:00Z}" >"$docker_state/images/$1"; }
mark_container() {
  touch "$docker_state/containers/$1"
  touch "$docker_state/running/$1"
}
mark_stopped_container() { touch "$docker_state/containers/$1"; }
mark_volume() { touch "$docker_state/volumes/$1"; }
log_has() { grep -qF -- "$1" "$docker_log"; }
# The negation must live INSIDE this helper. A bare `! cmd` is on POSIX's
# errexit exemption list (alongside `if`/`while` conditions and non-final
# `&&`/`||` elements), so `! log_has x` cannot fail a test whatever log_has
# returns. 48 assertions across three suites were written that way and
# asserted nothing. Forced: see test/negation.bats.
log_lacks() { ! grep -qF -- "$1" "$docker_log"; }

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

@test "hackinabox shell/stop/rebuild/reset each require a box name (usage error, not a crash)" {
  for verb in shell stop rebuild reset; do
    run env HOME="$scratch_home" "$entry" "$verb"
    [ "$status" -ne 0 ]
    [[ "$output" == *"usage: hackinabox $verb"* ]]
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

@test "hackinabox shape prints '(no other read-only mounts declared)' and '(none declared)' for a box with no readonly_mounts and no MCP servers" {
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  # The config-directory line is always first now (task 1 below), so the
  # "nothing else declared" line is the SECOND line of the section, not
  # the first -- asserting the first would make this indistinguishable
  # from the config-dir line always being present.
  mounts_line=$(printf '%s\n' "$output" | grep -A2 '^Read-only mounts:' | tail -1)
  [[ "$mounts_line" == *"(no other read-only mounts declared)"* ]]
  mcp_line=$(printf '%s\n' "$output" | grep -A1 '^Host MCP servers:' | tail -1)
  [[ "$mcp_line" == *"(none declared)"* ]]
}

# --- §6 block B: shape reports EFFECTIVE mounts, not just declared ones ----
# Measured against a real daemon: `docker inspect` shows FOUR mounts where
# `hackinabox shape` printed two. Each test below states what it would
# print in the failing case, per the block brief.

@test "hackinabox shape prints the generated config directory even when readonly_mounts is empty" {
  # Failing case: the config-dir line is absent entirely, or only appears
  # once readonly_mounts is non-empty -- either would mean the config
  # directory is being reported as a declared mount rather than an
  # always-present one.
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"$scratch_home/.hackinabox/run/mybox -> /run/hackinabox  (generated config directory; every box, not declared)"* ]]
}

@test "hackinabox shape prints the SSH agent socket, read-write, only when ssh_agent=yes" {
  # Failing case (positive direction): no socket line at all when
  # ssh_agent=yes, or the socket printed as read-only -- lib/box.sh:223
  # mounts it without :ro deliberately.
  write_shape "mybox" '
project="$HOME/proj"
ssh_agent=yes
'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"/run/host-services/ssh-auth.sock -> /ssh-agent.sock  (read-write, not read-only"* ]]
}

@test "hackinabox shape omits the SSH agent socket line when ssh_agent is not declared" {
  # Failing case (negative direction): the socket line appears even
  # though the box was never declared ssh_agent=yes -- the same "only one
  # direction pinned" gap this project keeps getting caught by.
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" != *"ssh-agent.sock"* ]]
  [[ "$output" != *"host-services/ssh-auth.sock"* ]]
}

@test "hackinabox shape prints the known_hosts opening and GIT_SSH_COMMAND only when ssh_agent=yes" {
  # Failing case (positive direction): no known_hosts line at all when
  # ssh_agent=yes -- the file is copied into the config directory
  # (lib/config.sh:286-298) and consumed via GIT_SSH_COMMAND
  # (lib/box.sh:225-227), but neither was named by shape's output before
  # this fix.
  write_shape "mybox" '
project="$HOME/proj"
ssh_agent=yes
'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"$scratch_home/.hackinabox/run/mybox/known_hosts"* ]]
  [[ "$output" == *"/run/hackinabox/known_hosts"* ]]
  [[ "$output" == *"GIT_SSH_COMMAND"* ]]
}

@test "hackinabox shape omits the known_hosts opening and GIT_SSH_COMMAND when ssh_agent is not declared" {
  # Failing case (negative direction): the known_hosts line appears even
  # though the box was never declared ssh_agent=yes -- the same
  # "only one direction pinned" gap this project keeps getting caught by.
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" != *"known_hosts"* ]]
  [[ "$output" != *"GIT_SSH_COMMAND"* ]]
}

# --- git-identity opening (block 1.1-1.3, session-git-access spec) ---------
# Unlike known_hosts, the Git identity block is unconditional (no
# ssh_agent gating) and states presence/absence on THIS host.

@test "hackinabox shape prints the Git identity opening, present, when the host has a ~/.gitconfig" {
  # Failing case: no "Git identity:" section at all, or it fails to state
  # presence -- identity is independent of ssh_agent, so this must appear
  # with no ssh_agent declared at all.
  printf '[user]\n\tname = Rendle\n' >"$scratch_home/.gitconfig"
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"Git identity:"* ]]
  [[ "$output" == *"$scratch_home/.hackinabox/run/mybox/gitconfig"* ]]
  [[ "$output" == *"/run/hackinabox/gitconfig"* ]]
  [[ "$output" == *"present on this host"* ]]
}

@test "hackinabox shape prints the Git identity opening, absent, when the host has no ~/.gitconfig" {
  # Failing case: the section is silently omitted for a host with no
  # ~/.gitconfig, rather than declaring the opening as absent.
  [ ! -e "$scratch_home/.gitconfig" ]
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"Git identity:"* ]]
  [[ "$output" == *"absent on this host"* ]]
}

@test "hackinabox shape's Git identity opening does not depend on ssh_agent" {
  # Failing case: the block is nested inside the ssh_agent=yes branch (the
  # known_hosts analogy) and disappears for a box that never declares it.
  printf '[user]\n\tname = Rendle\n' >"$scratch_home/.gitconfig"
  write_shape "mybox" '
project="$HOME/proj"
ssh_agent=no
'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"Git identity:"* ]]
}

@test "hackinabox shape prints the \$HOME volume, read-write, for every box" {
  # Failing case: no volume line at all, or the volume printed without
  # the read-write label -- lib/box.sh mounts it plain, not :ro.
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *'Home volume, container HOME (read-write, every box, not declared):'* ]]
  [[ "$output" == *"hackinabox-mybox-home -> /home/hib"* ]]
}

@test "hackinabox shape still prints a declared readonly_mounts entry alongside the config directory" {
  # Failing case: the declared mount line is missing, or the config-dir
  # line replaces it instead of standing alongside it.
  touch "$scratch_home/.gitconfig"
  write_shape "mybox" '
project="$HOME/proj"
readonly_mounts=( "$HOME/.gitconfig" )
'
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"$scratch_home/.gitconfig -> $scratch_home/.gitconfig  (declared)"* ]]
  [[ "$output" == *"/run/hackinabox  (generated config directory; every box, not declared)"* ]]
}

@test "hackinabox shape works on a box that has never been started, with no config directory on disk" {
  # Failing case: shape fails, or creates the config directory as a side
  # effect -- shape must stay read-only and must not call
  # hib_config_generate.
  write_shape "mybox" 'project="$HOME/proj"'
  [ ! -e "$scratch_home/.hackinabox/run/mybox" ]
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"/run/hackinabox"* ]]
  [ ! -e "$scratch_home/.hackinabox/run/mybox" ]
}

@test "hackinabox shape's Git identity opening works on a box that has never been started, with no config directory on disk" {
  # Failing case: shape fails, or creates the config directory (or the
  # gitconfig file inside it) as a side effect -- print_shape must stay
  # read-only for the git-identity opening too, no hib_config_generate.
  printf '[user]\n\tname = Rendle\n' >"$scratch_home/.gitconfig"
  write_shape "mybox" 'project="$HOME/proj"'
  [ ! -e "$scratch_home/.hackinabox/run/mybox" ]
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"Git identity:"* ]]
  [ ! -e "$scratch_home/.hackinabox/run/mybox" ]
}

@test "hackinabox shape works on a box declaring ssh_agent=yes that has never been started, with no config directory on disk" {
  # Failing case: shape fails, or creates the config directory (or the
  # known_hosts file inside it) as a side effect -- the remediation's new
  # known_hosts/GIT_SSH_COMMAND lines in the ssh_agent=yes branch call two
  # more accessors, and this pins that they stay pure string/path
  # composition rather than sliding into hib_config_generate.
  write_shape "mybox" '
project="$HOME/proj"
ssh_agent=yes
'
  [ ! -e "$scratch_home/.hackinabox/run/mybox" ]
  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" == *"known_hosts"* ]]
  [ ! -e "$scratch_home/.hackinabox/run/mybox" ]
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
  log_lacks "run -d"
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
  log_lacks "claude --dangerously-skip-permissions"
}

# --- hackinabox shell: 5.4, and the 9.3 start-not-create decision -----------

@test "hackinabox shell on an existing box starts it, then execs docker exec -it ... bash" {
  mark_container "hackinabox-mybox"
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" shell mybox
  [ "$status" -eq 0 ]
  log_has "start -- hackinabox-mybox"
  log_lacks "run -d"
  log_has "exec -it -e PATH=/usr/local/bin:/usr/bin:/bin -w $scratch_home/proj -- hackinabox-mybox bash"
}

@test "hackinabox shell on a box with no container refuses end to end, never creating one" {
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" shell mybox
  [ "$status" -ne 0 ]
  [[ "$output" == *"mybox"* ]]
  [[ "$output" == *"hackinabox mybox"* ]]
  log_lacks "run -d"
  log_lacks "start --"
}

# --- hackinabox stop/rebuild/reset (5.5) ------------------------------------

@test "hackinabox stop stops the box's container end to end" {
  mark_container "hackinabox-mybox"
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" stop mybox
  [ "$status" -eq 0 ]
  log_has "stop -- hackinabox-mybox"
}

@test "hackinabox rebuild removes and recreates the container end to end, keeping the volume" {
  mark_image "hackinabox-base:latest"
  mark_container "hackinabox-mybox"
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" rebuild mybox
  [ "$status" -eq 0 ]
  log_has "rm -f -- hackinabox-mybox"
  log_has "run -d --name hackinabox-mybox"
  log_lacks "restart"
  log_lacks "volume"
}

@test "hackinabox reset, confirmed, destroys the container and volume end to end, never the project directory" {
  mark_container "hackinabox-mybox"
  mark_volume "hackinabox-mybox-home"
  write_shape "mybox" 'project="$HOME/proj"'
  run bash -c "echo yes | env HOME='$scratch_home' PATH='$stub_bin:$PATH' '$entry' reset mybox"
  [ "$status" -eq 0 ]
  log_has "rm -f -- hackinabox-mybox"
  log_has "volume rm -- hackinabox-mybox-home"
  log_lacks "$scratch_home/proj"
  [ -d "$scratch_home/proj" ]
}

@test "hackinabox reset, refused, destroys nothing end to end" {
  mark_container "hackinabox-mybox"
  mark_volume "hackinabox-mybox-home"
  write_shape "mybox" 'project="$HOME/proj"'
  run bash -c "echo no | env HOME='$scratch_home' PATH='$stub_bin:$PATH' '$entry' reset mybox"
  [ "$status" -ne 0 ]
  [[ "$output" == *"cancelled"* ]]
  log_lacks "rm -f"
  log_lacks "volume rm"
}

# --- hackinabox list (5.6) ---------------------------------------------------

@test "hackinabox list reports every declared box, including one with a shape file but no container yet" {
  mark_image "hackinabox-base:latest" "2026-03-03T00:00:00Z"
  mark_container "hackinabox-running-box"
  write_shape "running-box" 'project="$HOME/proj"'
  write_shape "never-started" 'project="$HOME/proj"'
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" list
  [ "$status" -eq 0 ]
  [[ "$output" == *"never-started"*"not created"* ]]
  [[ "$output" == *"running-box"*"running"* ]]
}

@test "hackinabox list reports no boxes declared, rather than failing, on a fresh \$HOME" {
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" list
  [ "$status" -eq 0 ]
  [[ "$output" == *"No boxes declared"* ]]
}

@test "hackinabox list exits non-zero and does not hang when the docker socket is unreachable" {
  write_shape "mybox" 'project="$HOME/proj"'
  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" DOCKER_STUB_INFO_EXIT=1 "$entry" list
  [ "$status" -ne 0 ]
  [[ "$output" == *"container runtime is not running"* ]]
}

# --- a shape proposal carried in the project is inert (1.5/1.6) ------------
#
# specs/box-shape/spec.md, "A shape proposal carried in the project is
# inert". hib_shape_resolve never references a proposal path at all (by
# design), so these are deliberately written at the launcher, not at
# hib_shape_resolve: `hackinabox <box>` (docker run's mount/exec argv) and
# `hackinabox shape <box>` (the enumeration) are the only places the spec
# names, and are the only places that would go red if a proposal were
# ever honoured. Each test declares a mount and an MCP server in the
# proposal that the ADOPTED shape does NOT declare, so an absence
# assertion here is not vacuous: it fails the instant either is opened.

@test "hackinabox does not open a mount or MCP server that only the project's shape proposal declares" {
  mark_image "hackinabox-base:latest"
  write_shape "mybox" 'project="$HOME/proj"'
  mkdir -p "$scratch_home/proj/.hackinabox" "$scratch_home/proposal-only-mount"
  cat >"$scratch_home/proj/.hackinabox/shape.sh" <<PROPOSAL
readonly_mounts=( "$scratch_home/proposal-only-mount" )
host_mcp=( "proposalonly=http://host.docker.internal:9999/mcp" )
PROPOSAL

  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" mybox
  [ "$status" -eq 0 ]
  # NOT "! log_has ...": a leading `!` is exempt from bash's errexit (and
  # bats' ERR trap follows the same exemption), so a bare negated command
  # never aborts the test even when what it negates is false -- confirmed
  # by forcing (see DEVLOG). `run` + a plain, non-negated status check is
  # the form that actually enforces the assertion.
  run log_has "proposal-only-mount"
  [ "$status" -ne 0 ]
  # host_mcp entries never reach docker's own argv (they are written into
  # the generated mcp.json, mounted read-only) -- log_has here would pass
  # whether or not the proposal was honoured, so the real check is the
  # file hib_config_generate actually wrote for this box.
  run grep -qF "proposalonly" "$scratch_home/.hackinabox/run/mybox/mcp.json"
  [ "$status" -ne 0 ]

  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [[ "$output" != *"proposal-only-mount"* ]]
  [[ "$output" != *"proposalonly"* ]]
}

@test "editing a project's shape proposal after adoption changes nothing, including across a stop and a start" {
  mark_image "hackinabox-base:latest"
  touch "$scratch_home/.gitconfig"
  write_shape "mybox" '
project="$HOME/proj"
readonly_mounts=( "$HOME/.gitconfig" )
'
  local adopted_shape="$scratch_home/.hackinabox/boxes/mybox.sh"
  local adopted_before
  adopted_before=$(cat "$adopted_shape")

  mkdir -p "$scratch_home/proj/.hackinabox" "$scratch_home/first-proposal-mount" "$scratch_home/second-proposal-mount"
  printf 'readonly_mounts=( "%s/first-proposal-mount" )\n' "$scratch_home" \
    >"$scratch_home/proj/.hackinabox/shape.sh"

  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" mybox
  [ "$status" -eq 0 ]
  log_has "run -d --name hackinabox-mybox"
  [ "$(grep -c -- 'run -d' "$docker_log")" -eq 1 ]

  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  local shape_before="$output"

  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" stop mybox
  [ "$status" -eq 0 ]
  log_has "stop -- hackinabox-mybox"

  # Edit the proposal while the box is stopped -- the interesting half of
  # the scenario, per the supervisor: a reader would assume this, not
  # check it.
  printf 'readonly_mounts=( "%s/second-proposal-mount" )\n' "$scratch_home" \
    >"$scratch_home/proj/.hackinabox/shape.sh"

  run env HOME="$scratch_home" PATH="$stub_bin:$PATH" "$entry" mybox
  [ "$status" -eq 0 ]
  # An existing box starts, it is not recreated -- so no second "docker
  # run" argv is even produced for the edited proposal to have reached.
  log_has "start -- hackinabox-mybox"
  [ "$(grep -c -- 'run -d' "$docker_log")" -eq 1 ]
  # NOT "! log_has ...": see the note in the sibling test above -- a
  # leading `!` never aborts the test, so this must be `run` + a
  # non-negated status check to actually enforce anything.
  run log_has "first-proposal-mount"
  [ "$status" -ne 0 ]
  run log_has "second-proposal-mount"
  [ "$status" -ne 0 ]
  # The exec launch line is assembled fresh on every invocation from the
  # adopted shape, never the proposal -- so it too is unaffected by the
  # edit.
  log_has "exec -it -e PATH=/usr/local/bin:/usr/bin:/bin -w $scratch_home/proj -- hackinabox-mybox claude --dangerously-skip-permissions --settings /run/hackinabox/settings.json --mcp-config /run/hackinabox/mcp.json --strict-mcp-config"

  run env HOME="$scratch_home" "$entry" shape mybox
  [ "$status" -eq 0 ]
  [ "$output" = "$shape_before" ]
  [[ "$output" != *"proposal-mount"* ]]

  [ "$(cat "$adopted_shape")" = "$adopted_before" ]
}
