#!/usr/bin/env bash
# hack-in-a-box — box container lifecycle: create-if-absent, start-if-stopped,
# stop, rebuild, reset, and the state queries `list` reports
# (session-launcher spec, box-state spec, tasks 5.2, 5.5, 5.6).
#
# A box is ONE long-lived container plus ONE named volume at its $HOME
# (ADR-0005, ADR-0006). This file owns turning a resolved shape into the
# `docker` invocation that creates or starts that container; it does not
# attach a session to it — that is lib/session.sh's job (5.3/5.3a).
#
# Naming is owned in exactly one place, following lib/config.sh's precedent
# for the ADR-0004 container paths: hib_box_container_name / _volume_name /
# _image_tag are the ONLY place these three strings are built. Box names
# are already validated by hib_shape_validate_name (§4); every accessor
# below consumes it rather than re-implementing the check.
#
# --- ordering, and it is load-bearing ---------------------------------------
#
# hib_config_generate (lib/config.sh) re-resolves the shape internally and
# MUTATES the HIB_SHAPE_* globals. hib_box_create has TWO callers, and both
# must hold this ordering. That used to be true by construction, back when
# hib_box_ensure_running was the only caller — it no longer is, so each
# caller states its own ordering explicitly rather than leaning on the
# other's:
#
#   hib_box_ensure_running:
#     1. resolves the shape and runs preflight (hib_preflight — a single
#        call that does both, see lib/preflight.sh)
#     2. calls hib_config_generate, which re-resolves and (re)writes
#        settings.json/mcp.json
#     3. assembles `docker` arguments from HIB_SHAPE_* as THEY STAND after
#        step 2, never interleaved with it
#   hib_box_rebuild:
#     1. checks docker/jq are reachable (hib_preflight_docker/_jq — not the
#        full hib_preflight; see that function's own comment for why the
#        mount and ssh-agent checks split there)
#     2. calls hib_config_generate, which re-resolves the shape and
#        (re)writes settings.json/mcp.json
#     3. calls hib_preflight_mounts explicitly — hib_config_generate does
#        NOT run it, so a caller that skips this step recreates a container
#        from a shape whose declared mounts were never checked (section 5
#        supervisor review, blocker 2)
#     4. assembles `docker` arguments from HIB_SHAPE_* as THEY STAND after
#        step 2, never interleaved with it
#
# In both callers, "no container is created or started" (session-launcher
# spec, "A declared mount is missing") is true because the mount check runs
# and dies before the `docker run` in step 3/4 — for hib_box_ensure_running
# that check is inside hib_preflight, in step 1; for hib_box_rebuild it is
# the explicit hib_preflight_mounts call in step 3. hib_box_create itself
# performs NO mount check of its own: whichever caller you are adding next
# must run hib_preflight_mounts (directly or via hib_preflight) before
# calling it, or this invariant silently stops holding again, the way it
# did for hib_box_rebuild.
#
# --- the $(...)-under-set-e hazard (docs/near-misses.md #8) ----------------
#
# This file is almost entirely `docker` output captured into variables, and
# a silently-swallowed failure here means a launcher that reports success
# and attaches nothing. Every `$(...)` whose contents can fail is guarded
# with an explicit `|| die`, at the level it is used — a function's own
# exit status is only trustworthy if ITS internal substitutions are guarded
# too, not just the call site a caller happens to write. Predicate
# functions (hib_box_container_exists) are the other half of the same
# discipline: they print nothing and return a boolean via their own last
# command's exit status, so a caller never needs to wrap them in `$(...)`
# at all.
#
# Callers are expected to have already sourced lib/log.sh, lib/shape.sh,
# lib/config.sh and lib/preflight.sh, in that order — matching the
# convention those files already establish. This file does not re-source
# any of them.

# --- naming: the one place these strings are built -------------------------

# hib_box_container_name BOX / hib_box_volume_name BOX / hib_box_image_tag BOX
hib_box_container_name() {
  local box=$1
  hib_shape_validate_name "$box"
  printf 'hackinabox-%s\n' "$box"
}

hib_box_volume_name() {
  local box=$1
  hib_shape_validate_name "$box"
  printf 'hackinabox-%s-home\n' "$box"
}

hib_box_image_tag() {
  local box=$1
  hib_shape_validate_name "$box"
  printf 'hackinabox-%s:latest\n' "$box"
}

# hib_box_base_image
# The image this project owns (Makefile's `make image`, image/Dockerfile),
# used directly when a project declares no Dockerfile of its own. Kept as
# a function rather than a second bare literal alongside the Makefile's,
# for the same reason the per-box names above are.
hib_box_base_image() {
  printf '%s\n' "hackinabox-base:latest"
}

# hib_box_home_container
# The container-side mount point for a box's $HOME volume: image/Dockerfile
# creates `hib`, uid 1000, with `useradd -m`, so this is a fixed constant
# of the image this project owns, not a mirror of any host path — the same
# kind of exception lib/config.sh's two ADR-0004 container paths already
# document, for the same reason (lib/shape.sh's hib_shape_container_path
# invariant is about translating a DECLARED host path, and this is neither).
hib_box_home_container() {
  printf '%s\n' "/home/hib"
}

# hib_box_ssh_socket_host / hib_box_ssh_socket_container
# ADR-0002's forwarded-agent constants. The host path is OrbStack's fixed
# service socket, not `$SSH_AUTH_SOCK` — mounting the latter is verified to
# fail (ADR-0002 Consequences). The container path is where SSH_AUTH_SOCK
# is then pointed inside the box.
hib_box_ssh_socket_host() {
  printf '%s\n' "/run/host-services/ssh-auth.sock"
}

hib_box_ssh_socket_container() {
  printf '%s\n' "/ssh-agent.sock"
}

# --- querying and creating ---------------------------------------------------

# hib_box_container_exists BOX
# A predicate: prints nothing, its own exit status is the answer. Callers
# use it directly in a conditional (`if hib_box_container_exists "$box"`)
# rather than capturing it, which is what keeps this function outside the
# $(...) hazard entirely rather than merely guarded against it.
hib_box_container_exists() {
  local box=$1 name
  name=$(hib_box_container_name "$box") || die "could not resolve the container name for box '$box'"
  docker container inspect -- "$name" >/dev/null 2>&1
}

# hib_box_ensure_image BOX
# "The launcher builds the per-project image": builds and tags
# <project>/Dockerfile as hib_box_image_tag when the project declares one;
# otherwise uses hib_box_base_image directly. Prints the image tag to use.
# Requires a prior hib_shape_resolve for BOX (same guard convention as
# lib/config.sh's hib_config_mcp_json), since it reads HIB_SHAPE_PROJECT_HOST.
#
# The base-image existence check on the no-Dockerfile path is not
# speculative: it is what "A declared mount is missing ... no container is
# created" scenario's spirit demands of the fourth precondition a create
# depends on — an image to create FROM. Without it, `docker run` against a
# tag docker has never seen locally attempts a registry pull under a name
# ("hackinabox-base") this project does not own, which fails with a
# confusing pull-access error instead of naming the actual, local fix.
hib_box_ensure_image() {
  local box=$1
  [[ "${HIB_SHAPE_BOX:-}" == "$box" ]] ||
    die "image resolution requested for box '$box' but the last hib_shape_resolve was for '${HIB_SHAPE_BOX:-<none>}'"

  if [[ -f "$HIB_SHAPE_PROJECT_HOST/Dockerfile" ]]; then
    local tag
    tag=$(hib_box_image_tag "$box") || die "could not resolve the image tag for box '$box'"
    docker build -t "$tag" -- "$HIB_SHAPE_PROJECT_HOST" ||
      die "docker build failed for box '$box' (Dockerfile at $HIB_SHAPE_PROJECT_HOST/Dockerfile)"
    printf '%s\n' "$tag"
  else
    local base
    base=$(hib_box_base_image) || die "could not resolve the base image tag"
    docker image inspect -- "$base" >/dev/null 2>&1 ||
      die "base image '$base' not found; run 'make image' first"
    printf '%s\n' "$base"
  fi
}

# hib_box_create BOX
# Assembles the `docker run` that creates BOX's container and mounts every
# opening its resolved shape declares. Requires a prior hib_shape_resolve
# for BOX (same guard as above) and is meant to be called ONLY after
# hib_config_generate, so HIB_SHAPE_* and the generated settings/mcp files
# on disk agree — see the ordering note at the top of this file.
#
# The generated config is mounted as ONE read-only directory
# (hib_config_dir -> hib_config_container_dir), not as two individual
# file mounts — a single-file bind mount does not reliably survive
# hib_config_write's atomic mktemp+mv rename (docs/near-misses.md #9). Do
# not "simplify" this back to per-file mounts.
#
# An array, not a string, per this project's Bash conventions: every
# element is exactly one `docker run` argument, so a path or URL containing
# a space is never re-split.
hib_box_create() {
  local box=$1
  [[ "${HIB_SHAPE_BOX:-}" == "$box" ]] ||
    die "container creation requested for box '$box' but the last hib_shape_resolve was for '${HIB_SHAPE_BOX:-<none>}'"

  local name volume home_container image
  name=$(hib_box_container_name "$box") || die "could not resolve the container name for box '$box'"
  volume=$(hib_box_volume_name "$box") || die "could not resolve the volume name for box '$box'"
  home_container=$(hib_box_home_container) || die "could not resolve the container's \$HOME mount point"
  image=$(hib_box_ensure_image "$box") || die "could not resolve the image for box '$box'"

  local config_host config_container
  config_host=$(hib_config_dir "$box") || die "could not resolve the generated config directory for box '$box'"
  config_container=$(hib_config_container_dir) || die "could not resolve the container config directory"

  local -a args=(
    run -d
    --name "$name"
    -v "$volume:$home_container"
    -v "$HIB_SHAPE_PROJECT_HOST:$HIB_SHAPE_PROJECT_CONTAINER"
    -v "$config_host:$config_container:ro"
  )

  local i
  for ((i = 0; i < ${#HIB_SHAPE_MOUNT_HOST[@]}; i++)); do
    args+=(-v "${HIB_SHAPE_MOUNT_HOST[$i]}:${HIB_SHAPE_MOUNT_CONTAINER[$i]}:ro")
  done

  if [[ "$HIB_SHAPE_SSH_AGENT" == "yes" ]]; then
    local ssh_host ssh_container
    ssh_host=$(hib_box_ssh_socket_host) || die "could not resolve the SSH agent socket's host path"
    ssh_container=$(hib_box_ssh_socket_container) || die "could not resolve the SSH agent socket's container path"
    args+=(-v "$ssh_host:$ssh_container" -e "SSH_AUTH_SOCK=$ssh_container")

    local known_hosts_container
    known_hosts_container=$(hib_config_known_hosts_container_path) || die "could not resolve the container known_hosts path"
    args+=(-e "GIT_SSH_COMMAND=ssh -o UserKnownHostsFile=$known_hosts_container -o GlobalKnownHostsFile=$known_hosts_container")
  fi

  args+=("$image")

  docker "${args[@]}" >/dev/null || die "docker run failed to create box '$box'"
}

# hib_box_start BOX
# `docker start` on an already-running container succeeds and does
# nothing, so this alone is "start-if-stopped" — no separate running-check
# is needed, and none is added (no speculative defence against a state
# `docker start` itself already tolerates).
hib_box_start() {
  local box=$1 name
  name=$(hib_box_container_name "$box") || die "could not resolve the container name for box '$box'"
  docker start -- "$name" >/dev/null || die "docker start failed for box '$box'"
}

# hib_box_ensure_running BOX
# The single entry point: preflight, generate, then create-if-absent or
# start-if-stopped. This is what hackinabox's bare-box case arm calls.
hib_box_ensure_running() {
  local box=$1
  hib_preflight "$box"
  hib_config_generate "$box"

  if hib_box_container_exists "$box"; then
    hib_box_start "$box"
  else
    hib_box_create "$box"
  fi
}

# hib_box_stop BOX
# Stops BOX's container. `docker stop` on an already-stopped container
# succeeds and does nothing (the same tolerance hib_box_start leans on for
# "already running"), and a container that was never created is left to
# docker's own "no such container" diagnostic rather than a duplicate
# existence check here. hib_preflight_docker runs first, matching every
# sibling verb (rebuild, reset, list, shell) — "only the Docker-reachable
# check is universal" means every verb, not just the ones that also need
# something else from preflight (block C review, blocker 1).
hib_box_stop() {
  local box=$1 name
  hib_preflight_docker
  name=$(hib_box_container_name "$box") || die "could not resolve the container name for box '$box'"
  docker stop -- "$name" >/dev/null || die "docker stop failed for box '$box'"
}

# hib_box_rebuild BOX
# `docker rm -f` (never `docker restart`) of BOX's container, if one
# exists, followed by block A's create path (hib_box_create) — image
# layers, ENTRYPOINT and ENV all freeze into a container at `docker
# create`, so a plain restart would run the OLD bootstrap and regenerate
# the OLD head, silently reverting box-state's "an existing box receives
# newly added setup" to unmet. The volume is never named here, so it is
# never removed — "the box's persisted state survives" (session-launcher
# spec, "Rebuilding a box").
#
# Preflight is selective, but not the same way stop/reset/list's is.
# hib_preflight_ssh_agent is skipped: whether the host agent holds an
# identity is a launchability question, genuinely irrelevant to recreating
# a container. hib_preflight_mounts is NOT skipped — this function ends by
# calling hib_box_create, which assembles a `-v <host>:<container>:ro` for
# every declared readonly_mounts entry, and `docker run -v` with a MISSING
# host source silently CREATES that directory on the host and exits 0
# (measured live against a real box, section 5 supervisor review, blocker
# 2). Skipping the check here would mean a rebuild against a mount that has
# since moved or been mistyped writes a new empty directory onto the
# Product Owner's filesystem and hands the box an empty mount, with no
# message at all — a prior version of this function grouped rebuild with
# stop/reset/list "for preflight purposes" on a rationale that is true of
# those three verbs, which create nothing, and false of this one, which
# runs `docker run` with every declared mount.
#
# hib_config_generate itself resolves the shape (lib/config.sh's ordering
# note; see also the ordering block at the top of this file) and runs
# before hib_preflight_mounts and hib_box_create, so both consult the SAME
# resolved HIB_SHAPE_MISSING this rebuild's shape file produced, not a
# stale one left over from an earlier resolve in the same process.
hib_box_rebuild() {
  local box=$1
  hib_preflight_docker
  hib_preflight_jq
  hib_config_generate "$box"
  hib_preflight_mounts "$box"

  local name
  name=$(hib_box_container_name "$box") || die "could not resolve the container name for box '$box'"

  if hib_box_container_exists "$box"; then
    docker rm -f -- "$name" >/dev/null || die "docker rm failed while rebuilding box '$box'"
  fi

  hib_box_create "$box"
}

# hib_box_reset BOX
# Destroys BOX's $HOME volume — and ONLY that — after an explicit
# confirmation naming what will be destroyed (box name, volume name). The
# container is removed first, because a volume still in use cannot be
# removed; the PROJECT directory is never named or touched anywhere in
# this function — it is the Product Owner's own repository, mounted, not
# owned by this project, and this is the one command in this codebase
# capable of destroying persisted state at all (session-launcher spec,
# "Removing a box is deliberate": "only through an explicit, separately
# named command"). No `--yes` bypass: no caller needs one today, and one
# would be speculative.
#
# The confirmation is a plain `read`, not `read -p` — `-p`'s prompt-display
# behaviour depends on whether stdin is a terminal, which would make this
# function's own output non-deterministic under a test's piped stdin. The
# prompt is therefore its own `printf`, always shown, and requires typing
# the literal word "yes"; anything else, including a closed/empty stdin,
# is treated as a refusal rather than treated as a default. Written to
# stderr like every other launcher message (this is the only prompt in the
# codebase; it had drifted to stdout, where it disappears under a pipe —
# section 5 supervisor review, finding 4).
hib_box_reset() {
  local box=$1
  hib_preflight_docker

  local name volume
  name=$(hib_box_container_name "$box") || die "could not resolve the container name for box '$box'"
  volume=$(hib_box_volume_name "$box") || die "could not resolve the volume name for box '$box'"

  printf "This will permanently destroy the \$HOME volume for box '%s' (%s),\n" "$box" "$volume" >&2
  printf 'including its Claude Code credentials and conversation history.\n' >&2
  printf 'The project directory is never touched by this command.\n' >&2
  local reply=""
  read -r reply || true
  [[ "$reply" == "yes" ]] || die "reset of box '$box' cancelled (type 'yes' to confirm)"

  if hib_box_container_exists "$box"; then
    docker rm -f -- "$name" >/dev/null || die "docker rm failed while resetting box '$box'"
  fi
  docker volume rm -- "$volume" >/dev/null || die "docker volume rm failed while resetting box '$box'"
}

# --- querying for `list` ------------------------------------------------------

# hib_box_known_names
# Prints, one per line and sorted, the box names ~/.hackinabox/boxes/*.sh
# currently declares — 5.6's own framing of "known boxes are the shape
# files". Prints nothing (not an error) when the directory holds none: a
# host with zero boxes declared yet is a normal state for `list` to report
# as empty, not fail on.
hib_box_known_names() {
  local dir="$HOME/.hackinabox/boxes"
  [[ -d "$dir" ]] || return 0
  local f name
  for f in "$dir"/*.sh; do
    [[ -e "$f" ]] || continue
    name=$(basename -- "$f")
    printf '%s\n' "${name%.sh}"
  done | sort
}

# hib_box_container_state BOX
# Prints exactly one of "not created", "running", "stopped" — the
# distinction that makes "must not fail on a box that has a shape file but
# no container yet" (5.6) true: that state is reported as a value, not
# treated as a `docker container inspect` failure to die on.
hib_box_container_state() {
  local box=$1 name running
  name=$(hib_box_container_name "$box") || die "could not resolve the container name for box '$box'"
  if running=$(docker container inspect -f '{{.State.Running}}' -- "$name" 2>/dev/null); then
    if [[ "$running" == "true" ]]; then
      printf 'running\n'
    else
      printf 'stopped\n'
    fi
  else
    printf 'not created\n'
  fi
}

# hib_box_image_created BOX
# Prints the image BOX would actually launch from's creation timestamp,
# docker's own RFC3339 string verbatim, or "no image" if neither has been
# built/pulled yet. Checks the per-project tag first (hib_box_ensure_image's
# own precedence when a Dockerfile is declared), falling back to the
# shared base image — without resolving BOX's shape (list deliberately
# skips that; see hib_box_rebuild's comment on selective preflight), this
# is the closest available proxy for "which image is this box's".
#
# Left as the raw timestamp rather than a computed relative age: the host
# is always macOS (lib/config.sh's chmod comment), where `date` is BSD and
# lacks the GNU `-d` a relative-age computation would need — introducing
# that portability hazard would buy `list` nothing `docker image ls`
# doesn't already offer more reliably.
hib_box_image_created() {
  local box=$1 tag created

  tag=$(hib_box_image_tag "$box") || die "could not resolve the image tag for box '$box'"
  if created=$(docker image inspect -f '{{.Created}}' -- "$tag" 2>/dev/null); then
    printf '%s\n' "$created"
    return 0
  fi

  tag=$(hib_box_base_image) || die "could not resolve the base image tag"
  if created=$(docker image inspect -f '{{.Created}}' -- "$tag" 2>/dev/null); then
    printf '%s\n' "$created"
    return 0
  fi

  printf 'no image\n'
}
