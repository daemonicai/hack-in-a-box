# ADR-0002 — Sessions push via a forwarded SSH agent socket, not mounted key material

**Status:** Accepted — mechanism verified on this host, 2026-08-13 (see Consequences)
**Date:** 2026-08-13
**Deciders:** Product Owner (decision), Architect (recommendation)
**Requirements:** `requirements.md` — G-1, G-2, C-3, C-5, §6, §10.1

---

## Context

G-1 requires a session to commit and push. G-2 requires the credential to arrive through a declared
opening rather than ambiently. §10.1 records the Product Owner's open question precisely: a
read-only `~/.ssh` mount satisfies both at zero friction cost, *and* hands every key they own to
everything running in the box (§6). They named the property they actually want —

> a session can authenticate to git without the key material ever being reachable inside the box

— and asked the Architect to establish what it costs.

This supersedes the prior project's ADR-0002 (per-repository fine-grained PAT), whose scoping
requirement `requirements.md` explicitly drops.

## Decision

**Forward the host's SSH agent socket into the box.** The key material stays in the host agent; the
box receives a socket that can *sign* but cannot be *read*:

```
-v /run/host-services/ssh-auth.sock:/ssh-agent.sock -e SSH_AUTH_SOCK=/ssh-agent.sock
```

`~/.ssh` is **not** mounted. Agent forwarding is declared per box as part of its shape
(`ssh_agent=yes`), so it is enumerable under C-5 and unchangeable from inside under S-2.
`~/.gitconfig` and a `known_hosts` file are separate declared read-only mounts.

## Rationale

- **It is exactly the property §10.1 asked for, and it costs no prompts.** The agent is a signing
  oracle. A session can push; nothing in the box can read a private key.
- **Anthropic's own guidance points the same way.** The Claude Code dev container documentation
  states: *"Avoid mounting host secrets such as `~/.ssh` or cloud credential files into the
  container."* That is the anti-pattern this decision avoids, written by the vendor of the tool
  being confined.
- **It strengthens §6 without weakening anything.** The trust model already concedes that whatever
  is handed into a box is handed over. This decision hands over less: the *use* of a key for the
  container's lifetime instead of the key itself, which would remain valid forever after
  exfiltration.

## Consequences

- **Verified working on OrbStack 2.2.3 / Docker 29.4.0** (spike, 2026-08-13). Mounting
  `/run/host-services/ssh-auth.sock` into a box produced a live socket and `ssh-add -l` reached the
  host agent. The open issues (orbstack#1062, orbstack#1327) do not reproduce here, so the recorded
  `~/.ssh` fallback stays unused.
- **The magic path is the only one that works.** Mounting the host's real `$SSH_AUTH_SOCK`
  (`/var/run/com.apple.launchd.*/Listeners`) directly fails with `Error connecting to agent:
  Permission denied`. The launcher must always bind `/run/host-services/ssh-auth.sock`, never
  `$SSH_AUTH_SOCK`. This also confirms the documented incompatibility with 1Password's agent, which
  replaces that variable.
- **The host agent is currently empty**, and `~/.ssh/config` sets neither `AddKeysToAgent` nor
  `UseKeychain` — so forwarding today would forward nothing. Before first use the Product Owner adds
  the key to the agent (`ssh-add --apple-use-keychain ~/.ssh/id_ed25519`) and adds those directives
  to `~/.ssh/config` so it survives a reboot. This is a one-off host setup step and belongs in the
  README's prerequisites.
- An empty agent means a push failure at the moment of pushing, which is worse feedback than a
  missing mount at launch — the launcher checks the socket is live *and holds at least one
  identity* at start.
- **The forwarded agent grants use of every key it holds**, for the container's lifetime. This is
  not per-repository scoping, and the Product Owner accepted that trade when they dropped the prior
  project's S-2.
- Remotes must use SSH, not HTTPS — the inverse of the prior project's ADR-0002.
- `known_hosts` must be supplied through a declared read-only mount, or the first push blocks on a
  host-key prompt. That would be an interruption, and interruptions are the thing this project
  exists to remove.

## Alternatives rejected

**Read-only `~/.ssh` mount.** Satisfies G-1 and G-2 at zero prompts and zero mechanism. Rejected as
the primary because it is the one thing §10.1 identifies as strictly improvable and the vendor
documentation explicitly warns against. **Retained as the accepted fallback** if the spike fails.

**Per-repository fine-grained PAT** (prior project's ADR-0002). Bounded blast radius, centrally
revocable, carries an expiry. Rejected because `requirements.md` deliberately dropped the
per-repository scoping requirement, and because minting and rotating a token per project is exactly
the recurring friction this project exists to eliminate.

## Sources

- [Docker containers · OrbStack Docs](https://docs.orbstack.dev/docker/)
- [Development containers — Claude Code Docs](https://docs.claude.com/en/docs/claude-code/devcontainer)
- [Forwarding SSH-agent into Docker containers · orbstack#741](https://github.com/orbstack/orbstack/issues/741)
- [ssh-agent can't be forwarded to docker · orbstack#1062](https://github.com/orbstack/orbstack/issues/1062)
