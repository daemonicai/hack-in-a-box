## Why

Claude Code on the host asks permission constantly, and every prompt breaks the Product Owner's flow
mid-thought. The prior project concluded that Claude Code's own OS-level sandbox was the right
confinement mechanism; using it proved that wrong — **the sandbox is the prompts**. A session should
run entirely unrestricted, with no permission checks at all, inside a container boundary that makes
running unrestricted safe.

A verification spike has already run this configuration end to end (see `docs/architecture-notes.md`)
and confirmed the bar is reachable: a real session installed two toolchains and worked in a project
without asking for anything. Authentication remains the single accepted first-run cost.

## What Changes

- **A new `hackinabox` command.** One command starts work on a project (`hackinabox <box>`), and
  every subsequent run takes seconds. It creates a long-lived container per project on first use and
  `exec`s into it thereafter, launching Claude Code with permission checks disabled as a non-root
  user.
- **A box's *shape* is declared outside the project it works on.** Mounts, network reach, exposed
  host MCP servers and credentials live in a human-only file in `~/.hackinabox/`, unreachable from
  the one writable directory. `hackinabox shape` prints the resolved openings.
- **A box's *contents* stay in the project.** The image definition is a `Dockerfile` in the
  repository, which a session may edit freely — that is how it *proposes* a tool change. Only a
  human rebuild applies one.
- **A base image, `hackinabox-base`.** Carries the non-root user, passwordless `sudo`, the Claude
  Code install, and the shell environment that makes session-installed toolchains discoverable.
  Per-project images build `FROM` it.
- **One named volume per box, mounted at `$HOME`.** Session state, Claude Code's auth and history,
  and package caches survive both restart and rebuild. An idempotent bootstrap keeps existing boxes
  current.
- **Git without exposing key material.** The host SSH agent socket is forwarded, so a session can
  push while no private key is readable inside the box.
- **Declared host MCP servers only.** Servers are supplied from outside the repository and the
  session is launched with `--strict-mcp-config`, so neither a planted `.mcp.json` nor the account's
  claude.ai connectors can widen the box's MCP surface.
- **A `hackinabox shell` command** opening an interactive shell in a running box, so a second
  terminal tab can share one box with a session.

## Capabilities

### New Capabilities

- `session-launcher`: the `hackinabox` command surface and box lifecycle — one command to start
  work, seconds on every later run, host-identical interactive behaviour, fail-fast preflight, and
  launching Claude Code unrestricted and non-root. Owns the zero-prompt acceptance bar.
- `box-shape`: what a box may reach — the single writable directory, declared read-only mounts,
  exposed host MCP servers — declared outside the project, enumerable, and unchangeable from inside.
- `box-image`: the base image and the per-project `Dockerfile` contract — non-root user,
  passwordless `sudo`, and the shell environment that makes a session's own installs discoverable.
- `box-state`: the per-box `$HOME` volume, the idempotent start-time bootstrap, and the persistence
  contract across restart versus rebuild.
- `session-git-access`: committing and pushing from a session using a forwarded SSH agent, with no
  key material readable inside the box.
- `host-mcp-bridge`: reaching declared HTTP MCP servers on the host, and bounding the session's MCP
  surface to exactly what was declared.

### Modified Capabilities

None. `openspec/specs/` is empty; this is the repository's first change.

## Impact

- **New repository contents**: a root `Makefile` (the gate surface), the `hackinabox` Bash launcher
  and its `lib/`, the `hackinabox-base` image definition, a `bats` test suite under `test/`, and a
  README that describes the boundary honestly.
- **Binding decisions**: `docs/adrs/ADR-0001`–`ADR-0006` and `docs/architecture-notes.md`. These are
  constraints on implementation, not suggestions.
- **Host dependencies**: OrbStack (Docker API), a loaded SSH agent, and `shellcheck` / `shfmt` /
  `bats` for the gates.
- **Downstream**: `dmons:scaffold` generates per-project image definitions and must honour the
  `box-image` contract — notably that toolchains install outside `$HOME`.
- **Not covered**, per requirements §9: egress filtering, defence against deliberate container
  escape, any host other than the Product Owner's Apple Silicon Mac, and the host MCP servers
  themselves.
