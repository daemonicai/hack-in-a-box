# ADR-0006 — A box is a long-lived container, and root is available inside it

**Status:** Accepted — verified 2026-08-13
**Deciders:** Product Owner (decision), Architect (recommendation)
**Requirements:** `requirements.md` — S-1, S-2, S-3, C-1, F-1, F-2, F-3, F-6, §6, §9

---

## Context

The first spike session confirmed S-1 in the happy case: Claude installed `nvm` and Node with no
prompt and no human involvement. It also exposed the limit of that success. The box had no `sudo`,
so a non-root user could only install what ships a user-space installer:

```
E: Unable to acquire the dpkg frontend lock ... are you root?
```

S-1 says a session installs "packages, SDKs, CLI tools" with no prompt and no human involvement.
Under that constraint, anything `apt`-only instead requires a Dockerfile edit and a human rebuild —
S-3 friction spent exactly where S-1 says there should be none.

Granting `sudo` immediately raises a second question the earlier ADRs had not reached: **where does a
runtime install go, and is it still there tomorrow?** `/usr` is not in the `$HOME` volume
(ADR-0005), so with a throwaway container an agent could install a tool, use it successfully, and
find it gone the next morning. That failure is silent and would read as the box being unreliable —
F-6's "nothing missing" and F-2's "seconds, not minutes" both suffer.

## Decision

**A box is a long-lived container, created once per project and started thereafter**, and **the box
user has passwordless `sudo` inside it.**

- `hackinabox <box>` creates the container on first use and starts it on subsequent use; the
  launcher then `exec`s `docker exec -it <box> claude …` (ADR-0003's `exec` discipline is unchanged;
  the verb moves from `run` to `exec`).
- **Restart preserves everything.** Both the image half (`/usr`) and the state half (`$HOME` volume)
  survive a stop/start.
- **Rebuild is the reset, and it is deliberate.** Rebuilding resets `/` to the Dockerfile while the
  `$HOME` volume survives. So a runtime `apt-get install` lasts until the next rebuild, and anything
  wanted permanently is proposed as a Dockerfile change — which is precisely the S-3 loop ADR-0004
  describes.

## Rationale

- **It makes S-1 true as written** rather than true-for-some-package-managers.
- **Confinement is unaffected.** Root *inside* a container is still inside the container. §9 already
  places deliberate escape out of scope, and §6's boundary — protecting the host and other projects
  — does not depend on the in-box uid.
- **C-1 is unaffected.** Claude Code only rejects `--dangerously-skip-permissions` for the uid it is
  *launched* as. The session still launches as `hib`; `sudo` is available to it, unused by the
  launch itself. Verified: uid 1000 with `sudo` present still accepts the flag.
- **S-2 is unaffected, structurally.** A box's shape — mounts, network, MCP config, credentials — is
  set by the launcher at *creation* time, from outside. Root inside cannot add a mount or alter the
  network namespace after the fact, and `:ro` mounts cannot be remounted writable without
  `CAP_SYS_ADMIN`, which Docker does not grant by default.
- **The rebuild contract is a feature, not a leak.** An agent installing something at runtime gets
  it immediately; if it should be permanent, the Dockerfile edit is how it says so. The reset is
  what stops a box drifting silently away from its definition forever.

## Consequences

- **Boxes are pets, and drift is real.** A long-lived container diverges from its Dockerfile between
  rebuilds. Accepted deliberately: the alternative spends S-1's budget on reproducibility that §2
  ("built for one machine") does not ask for. `hackinabox rebuild` is the reconciliation.
- **Container lifecycle is now the launcher's job**: create-if-absent, start-if-stopped,
  exec-into. It also means a box can be *running* while not in use, so `hackinabox stop` and a way
  to list boxes are required, not optional.
- **A stale box is a possible failure mode.** A box created months ago runs an old base image until
  rebuilt. The launcher should be able to report a box's image age.
- **`sudo` inside the box means in-box root can read every mount the box has**, including the
  forwarded SSH agent socket. This changes nothing — the non-root user could already reach all of
  them — but it should not be described in the README as though the non-root user were a
  containment boundary. It is a Claude Code launch requirement (C-1), nothing more.

## Alternatives rejected

**Ephemeral container per run (`docker run --rm`), only `$HOME` persisting.** Maximally
reproducible, no drift, and the simplest lifecycle to implement. Rejected because combined with
`sudo` it is actively misleading: installs outside `$HOME` succeed and then vanish at session end,
which is the worst possible feedback. Without `sudo` it is coherent, but only by giving up on S-1.

**No `sudo`, user-space installers only.** Coherent and tighter — every runtime install lands in the
persistent volume by construction, so the lifetime question never arises. Rejected because it
narrows S-1 to whatever happens to offer a `curl | bash` installer, and pushes everything else into
a human rebuild.

## Verification (2026-08-13)

| Check | Result |
|---|---|
| `sudo apt-get install jq` from a session shell | succeeded, no prompt |
| stop → start | `/usr` package **and** `$HOME` tool both survived |
| `docker rm` + recreate, same volume | `/usr` package **gone**, `$HOME` tool survived — the intended rebuild contract |
| Exit code through `docker exec` | `42` propagated intact |
| `--dangerously-skip-permissions` as uid 1000 with sudo available | accepted, proceeds to login |
