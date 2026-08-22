# hack-in-a-box

One command starts an unrestricted Claude Code session inside a container:

```
hackinabox <box> [claude-args...]
```

Claude Code on the host asks permission constantly, and every prompt breaks flow mid-thought. This
project runs a session with permission checks disabled entirely — `--dangerously-skip-permissions` —
on the premise that the *container*, not a permission prompt, is what makes that safe. Read the
section below before you rely on that.

## What this protects, and what it does not

**Protects:** the host, and every other project on it. Exactly one **host** directory is writable per
box — the project it was started for — plus whatever read-only mounts and host MCP servers its shape
declares. A session cannot write to any host path outside that one directory, with one named
exception: a box declaring `ssh_agent=yes` mounts the forwarded SSH agent socket read-write, because
connecting to the agent protocol itself needs write access — that is the mechanism, not a leak of host
files, and it is covered fully under the `ssh_agent=yes` bullet below. A session cannot see another
box's files, either: each box's `$HOME` is its own private named volume, shared with no other box. The
launcher always passes `--strict-mcp-config`; a `.mcp.json` planted inside the project cannot add a
server the shape didn't declare — measured directly. `--strict-mcp-config` is designed to exclude the
authenticated account's own claude.ai connectors the same way; that half is a design intent, not yet
an observed outcome — it needs an interactive session and has not been checked.

**Does not protect: anything handed into the box.** The boundary is the container wall, not a sandbox
inside it, and inside that wall a box's own `$HOME` is freely writable — that's what lets a session
install a tool in one run and have it resolve in the next. Concretely:

- **A box's `$HOME` volume holds its Claude Code credentials** — auth tokens and conversation
  history — and anything running inside that box can read them. Removing that state is a deliberate,
  separately-named action (`hackinabox reset`), never a side effect of anything else, precisely
  because it's the one thing in this project capable of destroying it.
- **A box runs with passwordless `sudo`.** Anything running inside it is effectively root *inside
  that box*, not merely whatever privileges the invoking user had — a further amplifier of "anything
  handed into the box."
- **A box that declares `ssh_agent=yes` gets use of every key the host's SSH agent holds**, for as
  long as the box runs — not a key scoped to the one project it was started for. No private key
  material is copied into the box (the agent's *socket* is forwarded, not the keys), but anything
  able to run a command in the box can ask that agent to sign with any identity it holds.
- **A declared host MCP server bounds what Claude Code *loads*, not what the box can *reach* over the
  network.** `--strict-mcp-config` stops an undeclared server from being added to the session's tool
  list. It does not stop the box reaching other host ports: `host.docker.internal` resolves to the
  host for any process inside the box, declared or not, and a service bound to `127.0.0.1` on the
  host answers a box exactly the same as it answers anything else on the host — loopback binding is
  not a boundary here.

Nothing here defends against a deliberate container escape, filters egress, or scopes credentials
per-project. Those are accepted trade-offs, not oversights — see `openspec/changes/` for the
reasoning, and `docs/adrs/` for the decisions this project treats as binding.

## Day to day

A box is a long-lived container tied to one project. First use creates it; every later use attaches
to the already-running container in seconds.

```
hackinabox <box> [claude-args...]   start (or attach to) the box and launch Claude Code in it
hackinabox shell <box>              open a plain interactive shell in the box, alongside a session
hackinabox shape <box>              print the box's resolved shape: mounts, host MCP servers, SSH
                                     agent forwarding, and anything declared but missing on the host
hackinabox stop <box>               stop the box's container (state is kept)
hackinabox rebuild <box>            reset the container from its image, keeping the $HOME volume
hackinabox reset <box>              destroy the box's $HOME volume — credentials and history with it
hackinabox list                     list every known box and its container/image state
```

A box's **shape** — which directory it can write to, which other paths it can read, which host MCP
servers it can reach, and whether the host's SSH agent is forwarded to it — is declared outside the
project, in a plain Bash fragment at `~/.hackinabox/boxes/<box>.sh`:

```sh
project="/path/to/the/project"
readonly_mounts=("/path/to/some/reference/dir")
host_mcp=("xcode=http://host.docker.internal:8765/mcp")
ssh_agent="yes"
```

That file is never mounted into the box and is not writable from inside one, so a session cannot
widen its own shape. A box's **contents** — the toolchains available inside it — come from a
`Dockerfile` in the project itself, built `FROM hackinabox-base`; a session can edit that file freely,
but only a human rebuild (`hackinabox rebuild`) applies a change to it.

`hackinabox rebuild` resets `/` to the image and keeps the `$HOME` volume, so a session's own installed
tools and shell customisations under `$HOME` survive; `hackinabox reset` is the only command that
removes that volume, and asks for an explicit `yes` before it does.
