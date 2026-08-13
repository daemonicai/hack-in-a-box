# ADR-0001 — Target the Docker Engine API; run OrbStack

**Status:** Accepted
**Date:** 2026-08-13
**Deciders:** Product Owner (decision), Architect (recommendation)
**Requirements:** `requirements.md` — §8 (container is fixed), C-2, C-3, F-2, F-3, F-6, H-1, N-1

---

## Context

§8 fixes the confinement mechanism as a container and states this is not a candidate for
re-litigation. What was left open (§10.4.1) is *which runtime*.

Three are viable on an Apple Silicon Mac running macOS 26.6.1: OrbStack (installed, 2.2.3), Apple's
own `container` (installed, 0.12.3), and Docker Desktop. The requirements that discriminate between
them are F-2 (every run after the first takes seconds), F-6 (the session feels the same as running
`claude` on the host), F-3 (state survives restart *and* rebuild), and H-1 (a session reaches HTTP
MCP servers on the host).

## Decision

**The launcher is written against the Docker Engine CLI/API. The runtime run on this machine is
OrbStack.** Host MCP servers are reached over `host.docker.internal`; `--network host` is never
used.

## Rationale

- **Bind-mount performance is an F-2/F-6 requirement, not a nicety.** The single writable directory
  (C-2) is a bind mount, and every file operation a session performs crosses it. OrbStack's VirtioFS
  path is the fastest of the three on this host.
- **Named volumes satisfy F-3 directly.** Docker volumes have a lifetime independent of images, so
  they survive `docker build` — which is exactly what "survive both restart **and** rebuild"
  requires. See ADR-0005.
- **`host.docker.internal` satisfies H-1 with no bridge to build.** §10.4.4 asked how host MCP
  servers are addressed from inside a box; this answers it with an existing name.
- **OrbStack documents the SSH agent socket** (`/run/host-services/ssh-auth.sock`) that ADR-0002
  depends on.
- **Targeting the Docker API rather than OrbStack's own commands costs nothing and keeps the runtime
  replaceable.** This is *not* portability — §2 rules portability out — it is declining to couple
  the launcher to one vendor's app when the alternative is simply choosing which CLI to shell out
  to.

## Consequences

- A third-party application is a hard dependency, and it must be running before a box can start. The
  launcher detects a dead Docker socket and exits with a clear message rather than hanging — a hang
  here reads as the tool being broken and directly attacks F-6.
- `--network host` is never available to us, so every host service must be addressed by name and
  port. This is consistent with H-2's requirement that reach is declared.
- Swapping to Docker Desktop or Colima later is a configuration change, not a rewrite.

## Alternatives rejected

**Apple `container` 0.12.3.** Native, no third-party dependency, and each container is a genuinely
isolated lightweight VM — attractive on confinement grounds. Rejected on three requirement-bearing
counts: `--network host` is unsupported and host reachability is the weakest of the three (H-1);
bind mounts to host directories are its documented worst case, because each container's filesystem
is a real ext4 block device (F-2, F-6); and a VM per container costs startup time that F-2 spends
elsewhere. Worth revisiting if its networking and file-sharing story matures.

**Docker Desktop.** Same Docker API, most conventional, best documented. Rejected because it offers
nothing OrbStack does not, at a heavier resource cost and slower macOS filesystem path — and
OrbStack is already installed on the target machine.

**Colima.** Same API, free, scriptable. Rejected as strictly more setup than an already-installed
OrbStack for no gain on any requirement.

## Sources

- [Docker containers · OrbStack Docs](https://docs.orbstack.dev/docker/)
- [Apple Container: Best Guide for 2026](https://kalinga.ai/apple-container-guide-2026/)
- [Exploring Apple's container: A Developer-Friendly Alternative to Docker · KubeAce](https://kubeace.com/blog/apple-container-macos-guide/)
- [Install Apple Container CLI · 4sysops](https://4sysops.com/archives/install-apple-container-cli-running-containers-natively-on-macos-15-sequoia-and-macos-26-tahoe/)
