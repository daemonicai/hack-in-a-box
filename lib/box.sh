#!/usr/bin/env bash
# hack-in-a-box — box container lifecycle: create-if-absent, start-if-stopped
# (session-launcher spec, box-state spec, task 5.2).
#
# A box is ONE long-lived container plus ONE named volume at its $HOME
# (ADR-0005, ADR-0006). This file owns turning a resolved shape into the
# `docker` invocation that creates or starts that container; it does not
# attach a session to it — that is 5.3's `exec docker exec -it <box>
# claude ...` line, still not_implemented after this block.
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
# MUTATES the HIB_SHAPE_* globals. So hib_box_ensure_running below:
#   1. resolves the shape and runs preflight (hib_preflight — a single call
#      that does both, see lib/preflight.sh)
#   2. calls hib_config_generate, which re-resolves and (re)writes
#      settings.json/mcp.json
#   3. assembles `docker` arguments from HIB_SHAPE_* as THEY STAND after
#      step 2, never interleaved with it
# A failing preflight check happens in step 1, before anything in step 3 —
# which is what makes "no container is created or started" (session-launcher
# spec, "A declared mount is missing") true by construction rather than by
# a check duplicated here.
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

  local settings_host mcp_host settings_container mcp_container
  settings_host=$(hib_config_settings_path "$box") || die "could not resolve settings.json's host path for box '$box'"
  mcp_host=$(hib_config_mcp_path "$box") || die "could not resolve mcp.json's host path for box '$box'"
  settings_container=$(hib_config_settings_container_path) || die "could not resolve settings.json's container path"
  mcp_container=$(hib_config_mcp_container_path) || die "could not resolve mcp.json's container path"

  local -a args=(
    run -d
    --name "$name"
    -v "$volume:$home_container"
    -v "$HIB_SHAPE_PROJECT_HOST:$HIB_SHAPE_PROJECT_CONTAINER"
    -v "$settings_host:$settings_container:ro"
    -v "$mcp_host:$mcp_container:ro"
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
