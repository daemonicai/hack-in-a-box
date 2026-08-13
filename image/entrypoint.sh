#!/usr/bin/env bash
# hack-in-a-box container entrypoint.
#
# Runs the idempotent $HOME bootstrap on every container start — `docker
# run` and `docker start` both invoke ENTRYPOINT, which is exactly the event
# box-state's "an existing box is started" scenario means, and nothing else
# does (a `docker exec` for a session does not re-run ENTRYPOINT, so this
# never runs mid-session). Then execs the container's real command (CMD,
# normally `sleep infinity`), so this script never lingers as a supervising
# process: its own last act is `exec "$@"`, the same discipline ADR-0003
# requires of the host-side launcher, applied to the container's PID 1.
set -euo pipefail

/usr/local/lib/hackinabox/bootstrap.sh

exec "$@"
