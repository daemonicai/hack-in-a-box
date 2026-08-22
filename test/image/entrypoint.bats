#!/usr/bin/env bats
# Structural coverage for image/entrypoint.sh (block 3.1). It is the ENTRYPOINT
# of hackinabox-base and hard-codes /usr/local/lib/hackinabox/bootstrap.sh, a
# path that only exists inside a built image, so it cannot be *executed*
# here. What can be checked on the host: the file is valid Bash, it invokes
# the canonical bootstrap path (never a $HOME-relative one, which a stale
# volume-resident copy could shadow), and its last act is `exec "$@"` rather
# than wrapping the container's real command. Whether `docker run`/`docker
# start` actually invoke it, and whether the CMD it execs into keeps
# receiving signals correctly, needs a real container — see the DEVLOG.

setup() {
  repo_root="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../.." && pwd)"
  entrypoint="$repo_root/image/entrypoint.sh"
}

@test "entrypoint.sh exists, is executable, and is syntactically valid bash" {
  [ -f "$entrypoint" ]
  [ -x "$entrypoint" ]
  run bash -n "$entrypoint"
  [ "$status" -eq 0 ]
}

@test "entrypoint.sh runs the canonical outside-\$HOME bootstrap path, never a \$HOME-relative one" {
  grep -qF '/usr/local/lib/hackinabox/bootstrap.sh' "$entrypoint"
  ! grep -qE '\$HOME/.*bootstrap\.sh|~/.*bootstrap\.sh' "$entrypoint"
}

@test "entrypoint.sh's last command execs into its arguments rather than wrapping them" {
  last_command="$(grep -v '^[[:space:]]*#' "$entrypoint" | grep -v '^[[:space:]]*$' | tail -n 1)"
  [ "$last_command" = 'exec "$@"' ]
}
