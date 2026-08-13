# ADR-0003 — The launcher is Bash, and its last act is `exec docker run`

**Status:** Accepted
**Date:** 2026-08-13
**Deciders:** Product Owner (decision), Architect (recommendation)
**Requirements:** `requirements.md` — F-1, F-2, F-6, C-5, §10.4.2

---

## Context

§10.4.2 left the launcher's implementation language open; the prior project's ADR-0003 asked the
same question and is reopened here.

F-6 is the requirement that decides it. "Feels the same as running `claude` on the host" is not a
vague aspiration — concretely it means an interactive TTY, working `Ctrl-C`, correct terminal
resize, working `less`/editor invocation, and clean exit codes. Every one of those is free if the
launcher's final act is `exec docker run -it`, because the Docker CLI already solved them. Every one
becomes work to re-earn in a process that sits between the terminal and the container for the
lifetime of the session.

F-2 adds a second pressure: after the first run, starting work must take *seconds*, so any runtime
the launcher must boot is a tax paid on every single invocation.

## Decision

**The launcher is a Bash script that resolves a box's shape, assembles the argument list, and
`exec`s the Docker CLI**, replacing itself in the process table so no supervising process sits in
the session's path.

Per ADR-0006 a box is a long-lived container, so the final call is `exec docker exec -it <box>
claude …` rather than `docker run`. The `exec` discipline — and the F-6 properties that follow from
it — is unchanged; verified, exit codes propagate intact through `docker exec`.

A box's shape is declared in a **sourced Bash fragment** outside the project (see ADR-0004),
e.g. `~/.hackinabox/boxes/<name>.sh`:

```bash
project="$HOME/github/me/myproject"
readonly_mounts=( "$HOME/.gitconfig" )
host_mcp=( "xcode=http://host.docker.internal:8765/mcp" )
ssh_agent=yes
```

## Rationale

- **`exec` is the F-6 mechanism.** Nothing is proxied, nothing is wrapped, and no signal has to be
  relayed. The session's terminal is the container's terminal.
- **Zero runtime startup cost** against F-2, and zero build step between an edit and a run.
- **The task is argument assembly.** The launcher's whole job is turning a declaration into a
  `docker run` invocation. A compiled language buys type safety over a problem that is mostly string
  concatenation, and pays for it in build toolchain and F-6 fidelity.
- **The shape file needs no parser.** Sourcing it gives arrays, comments, and `$HOME` expansion for
  free — parsing TOML or YAML in Bash is the worst part of the alternative, and `yq` is not even
  installed on this host.

## Consequences

- **The shape file is executable code, not inert data.** It is owned and written by the Product
  Owner alone and lives outside every writable path (C-2), so this is a property of a
  human-maintained file, not an opening. It is still a real consequence: a typo in it runs.
- **C-5 needs an explicit affordance.** "Enumerable and declared" is not automatically satisfied by
  a file that is code, so `hackinabox shape <box>` prints the *resolved* openings — writable
  directory, every read-only mount, every exposed MCP server — as the answer to C-5.
- Correctness discipline comes from tooling rather than a compiler: `shellcheck -x` as the lint gate
  and `bats` as the test gate, both non-interactive and both already installed.
- If the launcher ever grows past argument assembly — a daemon, concurrent box management, a real
  state machine — this decision should be revisited rather than defended.

## Alternatives rejected

**.NET 10.** This is the Product Owner's standing default for back-end code, and it is the wrong
choice *here* — recorded explicitly so the deviation is not mistaken for an oversight. It would
place a runtime between the terminal and the container for the whole session, re-earning F-6's TTY
and signal fidelity as work, and pay runtime startup on every invocation against F-2.

**Go.** A single static binary with real argument parsing and easy distribution — the strongest
alternative. Rejected on the same F-6 grounds: it must either re-implement the interactive attach or
shell out to the Docker CLI anyway, in which case it has added a build toolchain to produce the same
`docker run`.

**Swift.** Native to the target machine and consistent with the Product Owner's Xcode/Swift MCP
work. Rejected for Go's reasons plus the slowest edit-run loop of the four, on a tool whose whole
value is being instant.

**TypeScript/Node.** Node startup is the worst of the options against F-2, and it would put an npm
dependency tree inside a tool whose purpose is confining untrusted dependency trees.
