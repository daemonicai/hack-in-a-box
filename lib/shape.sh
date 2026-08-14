#!/usr/bin/env bash
# hack-in-a-box — box shape declaration and resolution (box-shape spec).
#
# A box's shape is a *sourced* Bash fragment at $HOME/.hackinabox/boxes/<name>.sh
# (ADR-0003), owned by the Product Owner and never mounted into a box
# (ADR-0004). It declares, as plain Bash assignments:
#
#   project          scalar — the writable directory, a host path
#   readonly_mounts  array  — read-only mounts, host paths
#   host_mcp         array  — declared host MCP servers, "name=url" entries
#   ssh_agent        scalar — "yes" to forward the SSH agent; omit for "no"
#
# hib_shape_resolve populates the HIB_SHAPE_* globals below: resolution
# returns data, not a side effect, so a later step (hackinabox shape,
# preflight, docker argument assembly) can inspect a completed result
# instead of re-deriving it.
#
# Host paths versus container paths (task 4.2a). The shape file declares
# HOST paths; everything handed to Claude Code inside the box (--settings,
# --mcp-config, the project cwd) is a CONTAINER path. Confusing the two is
# not hypothetical — see the DEVLOG under "## 2.": an unquoted `~` in a
# command run by the architect was expanded by the *host* shell before
# reaching `docker exec`, silently turning an intended container-side
# lookup into a host-side one. A path that exists on both sides would have
# returned a confident wrong answer instead of a loud one.
#
# The fix here is structural, not a naming convention a caller has to
# remember: every mount is resolved into *two* explicit fields, "*_HOST"
# and "*_CONTAINER", and the only way a container path is ever produced is
# by passing a fully-resolved host path through hib_shape_container_path.
# Nothing downstream is allowed to build one by string-munging a host path
# itself, and nothing upstream ever hands out a bare "path" of ambiguous
# kind. See hib_shape_container_path for the translation this project
# chose and why.
#
# A sourced file shares this module's namespace — the same lesson 4.2a
# teaches about paths applies to identifiers too. Bash puts a sourced
# file's function and variable definitions in the *global* namespace, not
# scoped to the `source` call, so a shape file that happens to define a
# function or variable named like one of ours would silently replace it.
# hib_shape_resolve locks every function this module relies on after
# sourcing, plus hib_shape_reserved_names above, with `readonly -f`/
# `readonly` immediately before the `source` call, so a collision is a
# hard Bash error instead of a silent substitution. This is NOT defence
# against a hostile shape file — ADR-0003 accepts the file as executable
# code specifically because the Product Owner alone writes it, and "a typo
# in it runs" is an accepted trade. It defends against an accident: the
# Product Owner's own helper happening to share a name with ours, which
# would otherwise disarm every `die` validation in this file (name,
# missing file, missing project, malformed host_mcp, bad ssh_agent) or
# silently defeat 4.2a's "every container path comes from exactly one
# function" guarantee.
#
# A shape file that itself calls `exit` or `return` at its top level is the
# other face of "executable code, not inert data":
#   exit N    kills the entire hackinabox invocation immediately — there is
#             no way for a sourced script to contain it (running it in a
#             subshell would lose the arrays this design depends on, a
#             bigger change than this module makes). hib_shape_resolve logs
#             a named diagnostic to stderr before that happens, via an EXIT
#             trap armed around the `source` call, rather than leaving a
#             silent `exit 0` indistinguishable from success.
#   return N  ends only the `source` statement. Resolution proceeds with
#             whatever was declared before the `return` and defaults for
#             everything after it, and reports success — accepted rather
#             than guarded against, the same trade as a typo.
#
# Result contract — every field below is reset on each hib_shape_resolve
# call, in declaration order for anything array-shaped:
#
#   HIB_SHAPE_BOX                box name
#   HIB_SHAPE_FILE                host path of the shape file that was sourced
#   HIB_SHAPE_PROJECT_HOST        project directory, host path
#   HIB_SHAPE_PROJECT_CONTAINER   project directory, container path
#   HIB_SHAPE_MOUNT_HOST[]        read-only mounts, host paths
#   HIB_SHAPE_MOUNT_CONTAINER[]   read-only mounts, container paths (same index)
#   HIB_SHAPE_MISSING[]           declared host paths (project, then mounts,
#                                  in declaration order) absent on the host
#                                  right now. Resolution only records this;
#                                  turning it into a preflight failure is 5.1's
#                                  job, not this file's.
#   HIB_SHAPE_MCP_NAME[]          declared host MCP server names
#   HIB_SHAPE_MCP_URL[]           declared host MCP server URLs (same index)
#   HIB_SHAPE_SSH_AGENT           "yes" or "no", always one of the two

# Subcommand verbs a box name must never collide with, since a box name and
# a subcommand share the same argument position on the command line.
# readonly for the same reason hib_shape_resolve locks its functions before
# sourcing a shape file (see the file header): a plain global array is
# exactly as reachable to a sourced file as a function name is.
#
# Guarded rather than unconditional: unlike `readonly -f` on a function,
# `readonly` on a variable is NOT idempotent — a second `readonly x=...`
# on an already-readonly variable is a hard error, not a no-op. This file
# is sourced exactly once per process in normal use, but the guard makes a
# second `source lib/shape.sh` (accidental double-sourcing, no shape file
# involved) survive rather than kill the whole script under `set -e`.
if ! declare -p hib_shape_reserved_names >/dev/null 2>&1; then
  readonly hib_shape_reserved_names=(shell shape stop rebuild reset list)
fi

# hib_shape_validate_name NAME
# A box name is about to become a file path (~/.hackinabox/boxes/NAME.sh),
# so this is a security property, not politeness: '/' or '..' would be path
# traversal, and a name starting with '-' could be read as a flag. Dies
# naming the specific problem rather than returning a status — a bad name
# is a usage error, not a resolvable runtime condition like a missing mount.
hib_shape_validate_name() {
  local name=$1
  [[ -n "$name" ]] || die "box name is empty"
  [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]] ||
    die "invalid box name '$name': must start with a letter or digit, and contain only letters, digits, '-' and '_'"
  # Case-insensitive: the target platform (CLAUDE.md — a single Apple
  # Silicon Mac) defaults to case-insensitive APFS, so "Shell" and "shell"
  # resolve to the same boxes/*.sh path a rejected "shell" would.
  local lc_name=${name,,}
  local reserved
  for reserved in "${hib_shape_reserved_names[@]}"; do
    [[ "$lc_name" != "${reserved,,}" ]] ||
      die "invalid box name '$name': '$reserved' is a hackinabox subcommand, not a box name (case-insensitive match)"
  done
}

# hib_shape_file NAME
# Prints the host path to NAME's shape file. This is the one place a box
# name becomes a filesystem path, so it validates NAME first.
hib_shape_file() {
  local name=$1
  hib_shape_validate_name "$name"
  printf '%s\n' "$HOME/.hackinabox/boxes/$name.sh"
}

# hib_shape_expand_path LABEL PATH
# Expands a leading '~' the way a login shell would, then requires an
# absolute result. Sourcing the shape file already gives unquoted `$HOME`
# and unquoted `~` for free (ADR-0003), but a quoted "~/foo" in the shape
# file does NOT get shell tilde expansion — that is precisely the
# unexpanded-~ hazard 4.2a exists to close, so it is closed here rather
# than left for whatever reads the resolved value next.
hib_shape_expand_path() {
  local label=$1 path=$2
  if [[ "$path" =~ ^~($|/) ]]; then
    path="$HOME${path:1}"
  fi
  [[ "$path" == /* ]] ||
    die "$label must be an absolute path (or start with ~): got '$path'"
  printf '%s\n' "$path"
}

# hib_shape_container_path HOST_PATH
# The single point of translation from a host path to the path Claude Code
# sees inside the box. This project mounts every opening at the identical
# absolute path inside the container: no naming scheme to invent, no
# collision risk (host paths are already unique), and no image-internal
# detail (the container's username or $HOME) leaks into this library. A
# session's own `pwd` then reads exactly as it does on the host, which is
# also what F-6's host-parity goal wants. Kept as a function rather than an
# alias for the host value so every call site says explicitly which
# representation it needs — if this project ever needs a different scheme,
# it changes in exactly one place.
hib_shape_container_path() {
  local host_path=$1
  printf '%s\n' "$host_path"
}

# hib_shape_prev_exit_cmd TRAP_P_OUTPUT
# Given the output of `trap -p EXIT` (empty if no trap is currently
# registered), prints the bare command it would run, or nothing. Used by
# hib_shape_resolve to chain a caller's own EXIT trap through its own — see
# there for why this is needed at all. Shadows the `trap` builtin with a
# function that captures its argument instead of registering it, then
# evaluates the `trap -p` output through that shadow: this lets bash's own
# parser undo `trap -p`'s quoting instead of this file re-parsing the text
# itself, so it is correct for any previous command, including one
# containing embedded quotes (verified directly).
hib_shape_prev_exit_cmd() {
  local trap_p_output=$1
  [[ -n "$trap_p_output" ]] || return 0
  local captured=""
  # Invoked indirectly: `eval "$trap_p_output"` runs the literal text
  # `trap -- 'CMD' EXIT`; this function shadows the `trap` builtin for the
  # duration of that one eval, so it IS what runs. shellcheck's static
  # analysis has no way to see a call embedded in a string that is only
  # assembled and eval'd at runtime.
  # shellcheck disable=SC2329
  trap() { captured=$2; }
  eval "$trap_p_output"
  unset -f trap
  printf '%s\n' "$captured"
}

# hib_shape_resolve NAME
# Sources NAME's shape file and populates the HIB_SHAPE_* globals described
# above. Dies if NAME is invalid or its shape file does not exist — neither
# is a resolvable runtime condition, unlike a declared-but-absent mount,
# which is recorded in HIB_SHAPE_MISSING instead of failing here.
hib_shape_resolve() {
  local name=$1
  hib_shape_validate_name "$name"

  local shape_file
  shape_file=$(hib_shape_file "$name")
  [[ -f "$shape_file" ]] ||
    die "no such box '$name': expected a shape file at $shape_file"

  # Pre-declared so a shape file that omits any of these leaves it at its
  # default instead of tripping `set -u` on an unset variable or array.
  local project=""
  local -a readonly_mounts=()
  local -a host_mcp=()
  local ssh_agent=""

  # Lock every function this module relies on after this point (see the
  # file header), so a shape file that defines one by accident hits a hard
  # Bash error instead of silently substituting it. Re-locking an
  # already-readonly function is a verified no-op, so this is safe to run
  # on every call, including a second box resolved in the same process.
  readonly -f die hib_shape_validate_name hib_shape_file hib_shape_expand_path \
    hib_shape_container_path hib_shape_prev_exit_cmd hib_shape_resolve

  # A shape file calling `exit` at its top level kills this whole process
  # silently (see the file header) — name it instead. Arm an EXIT trap
  # around the `source` call that fires only if the sentinel is still set,
  # i.e. only if `source` never returned control to the line below it.
  #
  # The previous-trap restore cannot simply live in the lines after
  # `source`: when the shape file calls `exit`, control never reaches
  # there, so a caller's own EXIT trap would be silently discarded on
  # exactly the path this whole mechanism exists for. The trap handler is
  # the only code guaranteed to run on that path, so the handler itself
  # chains to whatever was previously registered — the lines after
  # `source` below only need to cover the *normal* case, where they
  # reinstall the previous trap as the active handler for the rest of the
  # process rather than run it now.
  local prev_exit_trap
  prev_exit_trap=$(trap -p EXIT)
  local prev_exit_cmd
  prev_exit_cmd=$(hib_shape_prev_exit_cmd "$prev_exit_trap")

  local shape_exited=1
  local exit_diagnostic="hackinabox: shape file for '$name' called exit"
  trap '
    if [[ -n "${shape_exited:-}" ]]; then
      echo "'"$exit_diagnostic"'" >&2
      [[ -n "${prev_exit_cmd:-}" ]] && eval "$prev_exit_cmd"
    fi
  ' EXIT

  # shellcheck source=/dev/null
  source "$shape_file"

  shape_exited=""
  if [[ -n "$prev_exit_trap" ]]; then
    eval "$prev_exit_trap"
  else
    trap - EXIT
  fi

  [[ -n "$project" ]] || die "shape file $shape_file does not declare 'project'"

  local project_host project_container
  project_host=$(hib_shape_expand_path "project" "$project")
  project_container=$(hib_shape_container_path "$project_host")

  local -a mount_host=() mount_container=() missing=()
  [[ -e "$project_host" ]] || missing+=("$project_host")

  local raw mhost mcontainer
  for raw in "${readonly_mounts[@]}"; do
    [[ -n "$raw" ]] || continue
    mhost=$(hib_shape_expand_path "a readonly_mounts entry" "$raw")
    mcontainer=$(hib_shape_container_path "$mhost")
    mount_host+=("$mhost")
    mount_container+=("$mcontainer")
    [[ -e "$mhost" ]] || missing+=("$mhost")
  done

  local entry mcp_name mcp_url
  local -a mcp_names=() mcp_urls=()
  for entry in "${host_mcp[@]}"; do
    [[ -n "$entry" ]] || continue
    [[ "$entry" == *=* ]] ||
      die "invalid host_mcp entry '$entry': expected 'name=url'"
    mcp_name=${entry%%=*}
    mcp_url=${entry#*=}
    [[ -n "$mcp_name" ]] || die "invalid host_mcp entry '$entry': name is empty"
    [[ -n "$mcp_url" ]] || die "invalid host_mcp entry '$entry': url is empty"
    mcp_names+=("$mcp_name")
    mcp_urls+=("$mcp_url")
  done

  case "$ssh_agent" in
    "" | no) ssh_agent=no ;;
    yes) ;;
    *) die "ssh_agent must be 'yes' or 'no' (or omitted for 'no'), got '$ssh_agent'" ;;
  esac

  # This is the function's return value — the result contract documented at
  # the top of the file, read by callers this file never sees (hackinabox,
  # bats, block B). shellcheck's SC2034 cannot see across that boundary, so
  # it reads every one of these as dead. Justified once, here, rather than
  # per-line: no other bash mechanism returns an array from a function.
  # shellcheck disable=SC2034
  {
    HIB_SHAPE_BOX=$name
    HIB_SHAPE_FILE=$shape_file
    HIB_SHAPE_PROJECT_HOST=$project_host
    HIB_SHAPE_PROJECT_CONTAINER=$project_container
    HIB_SHAPE_MOUNT_HOST=("${mount_host[@]}")
    HIB_SHAPE_MOUNT_CONTAINER=("${mount_container[@]}")
    HIB_SHAPE_MISSING=("${missing[@]}")
    HIB_SHAPE_MCP_NAME=("${mcp_names[@]}")
    HIB_SHAPE_MCP_URL=("${mcp_urls[@]}")
    HIB_SHAPE_SSH_AGENT=$ssh_agent
  }
}
