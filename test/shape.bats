#!/usr/bin/env bats
# lib/shape.sh — box shape declaration and resolution (block 4.1, 4.2, 4.2a).
# Runs entirely against scratch shape files under a fake $HOME; never
# touches the real ~/.hackinabox.

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/.." && pwd)"
  scratch_home="$BATS_TEST_TMPDIR/home"
  mkdir -p "$scratch_home/.hackinabox/boxes"

  # Each script sources the two lib files under test, then does one thing.
  # $1 is always repo_root, further args are the function's own arguments.
  validate_script='
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    hib_shape_validate_name "$2"
    echo VALID'

  file_script='
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    hib_shape_file "$2"'

  expand_script='
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    hib_shape_expand_path "path" "$2"'

  container_script='
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    hib_shape_container_path "$2"'

  proposal_file_script='
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    hib_shape_proposal_file "$2"'

  dump_script='
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    hib_shape_resolve "$2"
    printf "BOX=%s\n" "$HIB_SHAPE_BOX"
    printf "FILE=%s\n" "$HIB_SHAPE_FILE"
    printf "PROJECT_HOST=%s\n" "$HIB_SHAPE_PROJECT_HOST"
    printf "PROJECT_CONTAINER=%s\n" "$HIB_SHAPE_PROJECT_CONTAINER"
    printf "SSH_AGENT=%s\n" "$HIB_SHAPE_SSH_AGENT"
    printf "MOUNT_HOST_COUNT=%s\n" "${#HIB_SHAPE_MOUNT_HOST[@]}"
    if [[ ${#HIB_SHAPE_MOUNT_HOST[@]} -gt 0 ]]; then
      printf "MOUNT_HOST=%s\n" "${HIB_SHAPE_MOUNT_HOST[@]}"
      printf "MOUNT_CONTAINER=%s\n" "${HIB_SHAPE_MOUNT_CONTAINER[@]}"
    fi
    printf "MISSING_COUNT=%s\n" "${#HIB_SHAPE_MISSING[@]}"
    if [[ ${#HIB_SHAPE_MISSING[@]} -gt 0 ]]; then
      printf "MISSING=%s\n" "${HIB_SHAPE_MISSING[@]}"
    fi
    printf "MCP_COUNT=%s\n" "${#HIB_SHAPE_MCP_NAME[@]}"
    if [[ ${#HIB_SHAPE_MCP_NAME[@]} -gt 0 ]]; then
      printf "MCP_NAME=%s\n" "${HIB_SHAPE_MCP_NAME[@]}"
      printf "MCP_URL=%s\n" "${HIB_SHAPE_MCP_URL[@]}"
    fi'
}

write_shape() {
  local name=$1 content=$2
  printf '%s\n' "$content" >"$scratch_home/.hackinabox/boxes/$name.sh"
}

validate() { run env HOME="$scratch_home" bash -c "$validate_script" _ "$repo_root" "$1"; }
shape_file() { run env HOME="$scratch_home" bash -c "$file_script" _ "$repo_root" "$1"; }
expand() { run env HOME="$scratch_home" bash -c "$expand_script" _ "$repo_root" "$1"; }
container_path() { run env HOME="$scratch_home" bash -c "$container_script" _ "$repo_root" "$1"; }
resolve() { run env HOME="$scratch_home" bash -c "$dump_script" _ "$repo_root" "$1"; }
proposal_file() { run env HOME="$scratch_home" bash -c "$proposal_file_script" _ "$repo_root" "$1"; }

# --- module loading (no shape file involved at all) -----------------------

@test "sourcing lib/shape.sh twice in one process survives (readonly is not idempotent)" {
  # Unlike `readonly -f` on a function, plain `readonly` on a variable
  # errors on a second attempt rather than no-op'ing — reproduced directly
  # before this test existed: without the declare -p guard, this exact
  # sequence died with "hib_shape_reserved_names: readonly variable" and
  # never reached "double-source survived", with no hib_shape_resolve call
  # and no shape file anywhere in the picture.
  run env HOME="$scratch_home" bash -c '
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    source "$1/lib/shape.sh"
    echo "double-source survived"
  ' _ "$repo_root"
  [ "$status" -eq 0 ]
  [[ "$output" == *"double-source survived"* ]]
}

# --- box name validation ----------------------------------------------

@test "validate: accepts a plain alphanumeric name" {
  validate "myproject"
  [ "$status" -eq 0 ]
  [[ "$output" == "VALID" ]]
}

@test "validate: accepts digits, dashes and underscores after the first character" {
  validate "my-project_2"
  [ "$status" -eq 0 ]
}

@test "validate: rejects an empty name" {
  validate ""
  [ "$status" -ne 0 ]
  [[ "$output" == *"empty"* ]]
}

@test "validate: rejects a name containing a slash (path traversal)" {
  validate "a/b"
  [ "$status" -ne 0 ]
  [[ "$output" == *"invalid box name"* ]]
}

@test "validate: rejects a name that is only dot-dot" {
  validate ".."
  [ "$status" -ne 0 ]
  [[ "$output" == *"invalid box name"* ]]
}

@test "validate: rejects a '.' anywhere after the first character, not just in '..'" {
  # ".." is already caught by the leading-alnum rule alone; this isolates
  # the trailing character class itself, which the message in
  # lib/shape.sh claims covers '.' but nothing exercised until now.
  validate "my.box"
  [ "$status" -ne 0 ]
  [[ "$output" == *"invalid box name"* ]]
}

@test "validate: rejects a name starting with a dash" {
  validate "-rf"
  [ "$status" -ne 0 ]
  [[ "$output" == *"invalid box name"* ]]
}

@test "validate: rejects each reserved subcommand verb" {
  for word in shell shape stop rebuild reset list; do
    validate "$word"
    [ "$status" -ne 0 ]
    [[ "$output" == *"is a hackinabox subcommand"* ]]
  done
}

@test "validate: rejects a reserved verb differing only by case" {
  # boxes/*.sh lands on case-insensitive APFS (CLAUDE.md's target platform),
  # so "Shell" and "shell" are the same file a rejected "shell" would be.
  for word in Shell SHELL sHaPe REBUILD; do
    validate "$word"
    [ "$status" -ne 0 ]
    [[ "$output" == *"is a hackinabox subcommand"* ]]
  done
}

@test "validate: accepts a name that only resembles a reserved verb" {
  validate "myshell"
  [ "$status" -eq 0 ]
}

# --- shape file path -----------------------------------------------------

@test "shape_file: resolves under \$HOME/.hackinabox/boxes/" {
  shape_file "myproject"
  [ "$status" -eq 0 ]
  [ "$output" = "$scratch_home/.hackinabox/boxes/myproject.sh" ]
}

@test "shape_file: rejects an invalid name before ever building a path" {
  shape_file "../escape"
  [ "$status" -ne 0 ]
  [[ "$output" == *"invalid box name"* ]]
}

# --- path expansion (4.2a) ------------------------------------------------

@test "expand: an already-absolute path passes through unchanged" {
  expand "/abs/path"
  [ "$status" -eq 0 ]
  [ "$output" = "/abs/path" ]
}

@test "expand: bare ~ expands to \$HOME" {
  expand "~"
  [ "$status" -eq 0 ]
  [ "$output" = "$scratch_home" ]
}

@test "expand: ~/rest expands to \$HOME/rest, unquoted-tilde case" {
  expand "~/rest"
  [ "$status" -eq 0 ]
  [ "$output" = "$scratch_home/rest" ]
}

@test "expand: a relative path with neither / nor ~ is rejected" {
  expand "relative/path"
  [ "$status" -ne 0 ]
  [[ "$output" == *"must be an absolute path"* ]]
}

@test "expand: ~user (no trailing slash, not bare ~) is not tilde-expanded and is rejected" {
  expand "~alice/dir"
  [ "$status" -ne 0 ]
  [[ "$output" == *"must be an absolute path"* ]]
}

# --- container path translation (4.2a) ------------------------------------

@test "container_path: mirrors the host path" {
  container_path "/Users/rendle/github/me/myproject"
  [ "$status" -eq 0 ]
  [ "$output" = "/Users/rendle/github/me/myproject" ]
}

# --- resolution: the missing-shape-file and missing-field cases ----------

@test "resolve: no shape file for the box names the expected path" {
  resolve "ghost"
  [ "$status" -ne 0 ]
  [[ "$output" == *"no such box 'ghost'"* ]]
  [[ "$output" == *"$scratch_home/.hackinabox/boxes/ghost.sh"* ]]
}

@test "resolve: a shape file that never sets project is rejected" {
  write_shape "noproject" 'ssh_agent=yes'
  resolve "noproject"
  [ "$status" -ne 0 ]
  [[ "$output" == *"does not declare 'project'"* ]]
}

@test "resolve: a relative project path is rejected" {
  write_shape "relproject" 'project="relative/path"'
  resolve "relproject"
  [ "$status" -ne 0 ]
  [[ "$output" == *"must be an absolute path"* ]]
}

# --- resolution: defaults and set -u safety on omitted fields ------------

@test "resolve: a shape file that only sets project defaults everything else safely" {
  mkdir -p "$scratch_home/proj"
  write_shape "minimal" 'project="$HOME/proj"'
  resolve "minimal"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PROJECT_HOST=$scratch_home/proj"* ]]
  [[ "$output" == *"PROJECT_CONTAINER=$scratch_home/proj"* ]]
  [[ "$output" == *"SSH_AGENT=no"* ]]
  [[ "$output" == *"MOUNT_HOST_COUNT=0"* ]]
  [[ "$output" == *"MISSING_COUNT=0"* ]]
  [[ "$output" == *"MCP_COUNT=0"* ]]
}

@test "resolve: ssh_agent=no is accepted explicitly, not just by omission" {
  mkdir -p "$scratch_home/proj"
  write_shape "explicitno" 'project="$HOME/proj"
ssh_agent=no'
  resolve "explicitno"
  [ "$status" -eq 0 ]
  [[ "$output" == *"SSH_AGENT=no"* ]]
}

@test "resolve: an invalid ssh_agent value is rejected" {
  mkdir -p "$scratch_home/proj"
  write_shape "badssh" 'project="$HOME/proj"
ssh_agent=true'
  resolve "badssh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"ssh_agent must be"* ]]
}

# --- resolution: the full declaration, host/container pairing, missing --

@test "resolve: full shape — mounts, mcp servers, ssh_agent, host/container pairing" {
  mkdir -p "$scratch_home/proj" "$scratch_home/mounts"
  : >"$scratch_home/mounts/present"
  write_shape "full" 'project="$HOME/proj"
readonly_mounts=( "$HOME/mounts/present" "$HOME/mounts/absent" )
host_mcp=( "xcode=http://host.docker.internal:8765/mcp" "other=http://host.docker.internal:9000/mcp" )
ssh_agent=yes'
  resolve "full"
  [ "$status" -eq 0 ]
  [[ "$output" == *"BOX=full"* ]]
  [[ "$output" == *"FILE=$scratch_home/.hackinabox/boxes/full.sh"* ]]
  [[ "$output" == *"SSH_AGENT=yes"* ]]
  [[ "$output" == *"MOUNT_HOST_COUNT=2"* ]]
  [[ "$output" == *"MOUNT_HOST=$scratch_home/mounts/present"* ]]
  [[ "$output" == *"MOUNT_HOST=$scratch_home/mounts/absent"* ]]
  # The mirror scheme (4.2a): container paths equal the resolved host paths.
  [[ "$output" == *"MOUNT_CONTAINER=$scratch_home/mounts/present"* ]]
  [[ "$output" == *"MOUNT_CONTAINER=$scratch_home/mounts/absent"* ]]
  [[ "$output" == *"MISSING_COUNT=1"* ]]
  [[ "$output" == *"MISSING=$scratch_home/mounts/absent"* ]]
  [[ "$output" == *"MCP_COUNT=2"* ]]
  [[ "$output" == *"MCP_NAME=xcode"* ]]
  [[ "$output" == *"MCP_URL=http://host.docker.internal:8765/mcp"* ]]
  [[ "$output" == *"MCP_NAME=other"* ]]
  [[ "$output" == *"MCP_URL=http://host.docker.internal:9000/mcp"* ]]
}

@test "resolve: an absent project directory is recorded in MISSING rather than failing" {
  write_shape "gonemount" 'project="$HOME/does-not-exist"'
  resolve "gonemount"
  [ "$status" -eq 0 ]
  [[ "$output" == *"MISSING_COUNT=1"* ]]
  [[ "$output" == *"MISSING=$scratch_home/does-not-exist"* ]]
}

# --- resolution: the ~ round-trip this task exists to close --------------

@test "resolve: a quoted ~ in the shape file (no shell tilde expansion) is still resolved correctly" {
  mkdir -p "$scratch_home/quoted"
  write_shape "quotedtilde" 'project="~/quoted"'
  resolve "quotedtilde"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PROJECT_HOST=$scratch_home/quoted"* ]]
  [[ "$output" == *"PROJECT_CONTAINER=$scratch_home/quoted"* ]]
}

@test "resolve: an unquoted ~ mount (shell-expanded at source time) resolves correctly" {
  mkdir -p "$scratch_home/proj" "$scratch_home/unquoted"
  write_shape "unquotedtilde" 'project="$HOME/proj"
readonly_mounts=( ~/unquoted )'
  resolve "unquotedtilde"
  [ "$status" -eq 0 ]
  [[ "$output" == *"MOUNT_HOST=$scratch_home/unquoted"* ]]
}

# --- resolution: malformed host_mcp entries -------------------------------

@test "resolve: a host_mcp entry with no '=' is rejected" {
  mkdir -p "$scratch_home/proj"
  write_shape "badmcp" 'project="$HOME/proj"
host_mcp=( "not-a-pair" )'
  resolve "badmcp"
  [ "$status" -ne 0 ]
  [[ "$output" == *"expected 'name=url'"* ]]
}

@test "resolve: a host_mcp entry with an empty name is rejected" {
  mkdir -p "$scratch_home/proj"
  write_shape "emptymcpname" 'project="$HOME/proj"
host_mcp=( "=http://host.docker.internal:1/mcp" )'
  resolve "emptymcpname"
  [ "$status" -ne 0 ]
  [[ "$output" == *"name is empty"* ]]
}

@test "resolve: a host_mcp entry with an empty url is rejected" {
  mkdir -p "$scratch_home/proj"
  write_shape "emptymcpurl" 'project="$HOME/proj"
host_mcp=( "xcode=" )'
  resolve "emptymcpurl"
  [ "$status" -ne 0 ]
  [[ "$output" == *"url is empty"* ]]
}

# --- resolution: a sourced shape file cannot silently redefine this
# module's functions (or hib_shape_reserved_names) out from under it -----

@test "resolve: a shape file redefining die aborts hard instead of silently succeeding" {
  # Reproduces the reviewer's attack directly: before the readonly -f
  # guard, this shape file made hib_shape_resolve return exit 0 with
  # HIB_SHAPE_PROJECT_HOST unset — every validation die() performs became a
  # no-op print. With the guard, redefining an already-locked die is a hard
  # Bash error, so resolution can never report a corrupted "success".
  write_shape "diebomb" 'die() { echo "overridden" >&2; }'
  resolve "diebomb"
  [ "$status" -ne 0 ]
  [[ "$output" == *"die"* ]]
  [[ "$output" != *"PROJECT_HOST="* ]]
}

@test "resolve: a shape file redefining hib_shape_container_path aborts hard" {
  # Reproduces the reviewer's second attack: without the guard this shape
  # file produced HIB_SHAPE_PROJECT_CONTAINER=/pwned/... with no error and
  # nothing in HIB_SHAPE_MISSING — defeating 4.2a's "exactly one function
  # produces a container path" guarantee at the one call site that matters.
  mkdir -p "$scratch_home/proj"
  write_shape "pathbomb" 'project="$HOME/proj"
hib_shape_container_path() { printf "/pwned/%s\n" "$1"; }'
  resolve "pathbomb"
  [ "$status" -ne 0 ]
  [[ "$output" == *"hib_shape_container_path"* ]]
  [[ "$output" != *"/pwned/"* ]]
}

@test "resolve: a shape file redefining hib_shape_proposal_file aborts hard" {
  # hib_shape_proposal_file (lib/shape.sh) is called from the drift check
  # after a shape file has been sourced, the exact window the readonly -f
  # lock exists to cover -- so it must be locked like every other module
  # function. Without the guard this shape file would silently redirect
  # the drift comparison to /pwned/shape.sh instead of erroring.
  mkdir -p "$scratch_home/proj"
  write_shape "proposalbomb" 'project="$HOME/proj"
hib_shape_proposal_file() { printf "/pwned/shape.sh\n"; }'
  resolve "proposalbomb"
  [ "$status" -ne 0 ]
  [[ "$output" == *"hib_shape_proposal_file"* ]]
  [[ "$output" != *"/pwned/"* ]]
}

@test "resolve: a shape file redefining hib_shape_reserved_names aborts hard" {
  # Same hazard, one level up: a shape file that clobbers the reserved-word
  # list itself (rather than a function) would silently disable the
  # box-name/subcommand collision check for every later box in the same
  # process. hib_shape_reserved_names is `readonly` from its declaration
  # for exactly this reason.
  mkdir -p "$scratch_home/proj"
  write_shape "reservedbomb" 'project="$HOME/proj"
hib_shape_reserved_names=()'
  resolve "reservedbomb"
  [ "$status" -ne 0 ]
  [[ "$output" == *"hib_shape_reserved_names"* ]]
}

@test "resolve: locking a shape file's functions is a harmless no-op on a second box" {
  # readonly -f runs on every hib_shape_resolve call (not once at module
  # load), so a well-behaved second box in the same process must not trip
  # over its own module's functions already being locked by the first call.
  mkdir -p "$scratch_home/proj-a" "$scratch_home/proj-b"
  write_shape "lockboxa" 'project="$HOME/proj-a"'
  write_shape "lockboxb" 'project="$HOME/proj-b"'
  run env HOME="$scratch_home" bash -c '
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    hib_shape_resolve "lockboxa"
    hib_shape_resolve "lockboxb"
    printf "PROJECT_HOST=%s\n" "$HIB_SHAPE_PROJECT_HOST"
  ' _ "$repo_root"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PROJECT_HOST=$scratch_home/proj-b"* ]]
}

# --- resolution: a shape file calling exit or return at its top level ----

@test "resolve: a shape file that calls exit propagates its own status; nothing after it runs" {
  # hib_shape_resolve arms no mechanism for this (see the file header for
  # why: a prior EXIT trap mechanised the lesser of the two hazards and was
  # removed). This pins the documented behaviour instead: the shape file's
  # own `exit 0` ends the whole invocation immediately, silently, with
  # nothing declared after the `source` call ever running.
  write_shape "exitbomb" 'project="$HOME/proj"
exit 0'
  resolve "exitbomb"
  [ "$status" -eq 0 ]
  [[ "$output" != *"PROJECT_HOST="* ]]
  # The observable difference from the removed EXIT-trap mechanism: no
  # diagnostic on stderr (or anywhere else — $output merges both streams).
  # A re-added trap would print "hackinabox: shape file for 'exitbomb'
  # called exit" here; this is what makes the removal enforceable rather
  # than advisory.
  [ -z "$output" ]
}

@test "resolve: a shape file that calls exit with a non-zero status propagates it" {
  write_shape "exitbombnonzero" 'exit 7'
  resolve "exitbombnonzero"
  [ "$status" -eq 7 ]
}

@test "resolve: a normal shape file leaves no EXIT trap behind" {
  mkdir -p "$scratch_home/proj"
  write_shape "notrap" 'project="$HOME/proj"'
  run env HOME="$scratch_home" bash -c '
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    hib_shape_resolve "notrap"
    trap -p EXIT
  ' _ "$repo_root"
  [ "$status" -eq 0 ]
  # hib_shape_resolve arms no EXIT trap of its own, so a caller composing
  # one before calling it is free to.
  [ -z "$output" ]
}

@test "resolve: nested hib_shape_resolve calls, with the inner shape file calling exit, propagate cleanly" {
  # Regression context, not current behaviour: a prior EXIT-trap-chaining
  # mechanism made this segfault under nested resolves (docs/near-misses.md
  # entry 6's fix, then its own fix). That mechanism, and the simpler
  # sentinel trap that replaced it, are both gone — hib_shape_resolve arms
  # no trap at all now, so there is nothing left to chain or recurse. The
  # inner shape file's `exit` just ends the whole process, same as the
  # single-level case above.
  mkdir -p "$scratch_home/proja" "$scratch_home/projb"
  write_shape "nestedouter" 'project="$HOME/proja"
hib_shape_resolve "nestedinner"'
  write_shape "nestedinner" 'project="$HOME/projb"
exit 5'
  resolve "nestedouter"
  [ "$status" -eq 5 ]
  [[ "$output" != *"PROJECT_HOST="* ]]
}

@test "resolve: a shape file that returns early keeps declarations made before the return" {
  mkdir -p "$scratch_home/proj"
  write_shape "returnbomb" 'project="$HOME/proj"
return 0
readonly_mounts=( "$HOME/never-reached" )'
  resolve "returnbomb"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PROJECT_HOST=$scratch_home/proj"* ]]
  [[ "$output" == *"MOUNT_HOST_COUNT=0"* ]]
}

# --- resolution: no data leaks between two calls in one process ----------

@test "resolve: a second resolve does not inherit the first box's arrays" {
  mkdir -p "$scratch_home/proj-a" "$scratch_home/proj-b" "$scratch_home/mount-a"
  write_shape "boxa" 'project="$HOME/proj-a"
readonly_mounts=( "$HOME/mount-a" "$HOME/mount-a-gone" )
host_mcp=( "xcode=http://host.docker.internal:8765/mcp" )
ssh_agent=yes'
  write_shape "boxb" 'project="$HOME/proj-b"'

  run env HOME="$scratch_home" bash -c '
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    hib_shape_resolve "boxa"
    hib_shape_resolve "boxb"
    printf "PROJECT_HOST=%s\n" "$HIB_SHAPE_PROJECT_HOST"
    printf "MOUNT_HOST_COUNT=%s\n" "${#HIB_SHAPE_MOUNT_HOST[@]}"
    printf "MISSING_COUNT=%s\n" "${#HIB_SHAPE_MISSING[@]}"
    printf "MCP_COUNT=%s\n" "${#HIB_SHAPE_MCP_NAME[@]}"
    printf "SSH_AGENT=%s\n" "$HIB_SHAPE_SSH_AGENT"
  ' _ "$repo_root"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PROJECT_HOST=$scratch_home/proj-b"* ]]
  [[ "$output" == *"MOUNT_HOST_COUNT=0"* ]]
  # boxa declares a missing mount and boxb's own project is present, so a
  # leaked MISSING[] from boxa would show up as a false positive here.
  [[ "$output" == *"MISSING_COUNT=0"* ]]
  [[ "$output" == *"MCP_COUNT=0"* ]]
  [[ "$output" == *"SSH_AGENT=no"* ]]
}

# --- resolution returns data, not a side effect ---------------------------

@test "resolve: prints nothing on stdout by itself" {
  mkdir -p "$scratch_home/proj"
  write_shape "quiet" 'project="$HOME/proj"'
  run env HOME="$scratch_home" bash -c '
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    hib_shape_resolve "quiet"
  ' _ "$repo_root"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

# --- a caller composing hib_shape_resolve inside $(...) cannot swallow a die ---
#
# Bash disables errexit inside a command substitution for everything except
# that subshell's own LAST executed command, unless `shopt -s
# inherit_errexit` (bash 4.4+) is set — nothing in this codebase sets it.
# hib_shape_resolve's own internal $(...) assignments (hib_shape_file,
# hib_shape_expand_path, hib_shape_container_path) used to rely on bare
# `set -e` propagation alone. That is fine when hib_shape_resolve is called
# directly (every shipped caller today), but the moment a FUTURE caller
# composes it inside its own `$(...)` — exactly what ADR-0004's own worked
# examples invite for section 5's docker argument assembly — an internal
# die's diagnostic prints, but the failure itself is silently absorbed and
# the caller sees exit 0. Reproduced directly, against the real file,
# before this guard existed: `hackinabox: project must be an absolute
# path...` printed to stderr, then `OUTER: result=[post-resolve marker: ]`,
# exit 0 — the die never stopped anything past its own inner subshell.

@test "resolve: a caller composing hib_shape_resolve inside \$(...) cannot silently swallow an internal die" {
  write_shape "badrelative" 'project="relative/not/absolute"'
  run env HOME="$scratch_home" bash -c '
    set -euo pipefail
    source "$1/lib/log.sh"
    source "$1/lib/shape.sh"
    result=$(hib_shape_resolve "badrelative"; echo "post-resolve marker: $HIB_SHAPE_PROJECT_HOST")
    printf "OUTER: result=[%s]\n" "$result"
  ' _ "$repo_root"
  [ "$status" -ne 0 ]
  [[ "$output" == *"could not resolve the project directory"* ]]
  [[ "$output" != *"post-resolve marker"* ]]
}

# --- shape-adopt block 1.1-1.4: the proposal path is inert -----------------
#
# A project MAY carry a shape proposal at <project>/.hackinabox/shape.sh
# (design.md decision 1). It is a session-writable file; hib_shape_resolve
# is the start path's only sourcing point (lib/shape.sh header, "Result
# contract"), and it must never source the proposal — only the adopted
# shape at ~/.hackinabox/boxes/<name>.sh. This is proven by planting a
# proposal whose body has an observable side effect (a marker file) and
# asserting the marker is absent after resolution, per spec (box-shape,
# "The launcher does not execute a proposal").

@test "resolve: the start path never sources the project's shape proposal" {
  local proposal_dir="$scratch_home/proj-with-proposal/.hackinabox"
  local marker="$scratch_home/proj-with-proposal/marker"
  mkdir -p "$proposal_dir"
  write_shape "proposalbox" 'project="$HOME/proj-with-proposal"'
  printf 'touch "%s"\n' "$marker" >"$proposal_dir/shape.sh"

  resolve "proposalbox"
  [ "$status" -eq 0 ]
  [ ! -e "$marker" ]
}

@test "resolve: a project with no shape proposal resolves exactly as before" {
  mkdir -p "$scratch_home/proj-no-proposal"
  write_shape "noproposalbox" 'project="$HOME/proj-no-proposal"'

  resolve "noproposalbox"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PROJECT_HOST=$scratch_home/proj-no-proposal"* ]]
  [[ "$output" == *"MISSING_COUNT=0"* ]]
}

# --- hib_shape_proposal_file: the proposal's counterpart to hib_shape_file -

@test "proposal_file: derives <project>/.hackinabox/shape.sh from a project directory" {
  proposal_file "$scratch_home/some-project"
  [ "$status" -eq 0 ]
  [[ "$output" == "$scratch_home/some-project/.hackinabox/shape.sh" ]]
}

@test "proposal_file: rejects an empty project directory rather than silently building a bad path" {
  proposal_file ""
  [ "$status" -ne 0 ]
  [[ "$output" == *"project directory is empty"* ]]
}
