# hack-in-a-box — Requirements

**Status:** Requirements captured (Discovery complete)
**Captured:** 2026-08-13, Analyst ↔ Product Owner
**Next:** `/dmons:architecture` — the Architect decides the *how* against these requirements

---

## How to read this document

Sections 1–9 are the **requirements**: the problem, who has it, the outcomes needed, and the
constraints that are genuinely fixed. They are deliberately in the problem space. Section 10 records
what is **open for the Architect** — do not read a decision into it.

No technology is chosen here. Container runtime, launcher language, box-definition format,
persistence mechanism and host-bridge addressing are all undecided.

Section 11 is **prior art**, preserved because it is useful thinking. Nothing in it is decided, and
one of its conclusions is explicitly reversed.

---

## 1. Problem

Claude Code on the host asks permission constantly, and it breaks the Product Owner's flow
completely. Every prompt is an interruption mid-thought.

The prior project (`../claude-in-a-box/`) concluded that Claude Code's own OS-level sandbox was the
right confinement mechanism. Using it proved that wrong: **the sandbox is the prompts.** That
conclusion is reversed.

A session should run entirely unrestricted — no permission checks at all — inside a boundary that
makes running unrestricted safe.

## 2. Who

The Product Owner, on their Apple Silicon Mac. The project is open source on GitHub, but it is built
for one machine and published as-is. A stranger cloning it and adapting it is welcome;
**portability is not a requirement** and is not designed for.

## 3. Core outcome

Type `hackinabox` instead of `claude`. Get an interactive session that feels identical to the one
the Product Owner has today — same tools, same speed, nothing missing — except that it **never asks
permission**, because it runs unrestricted inside a container and the container is the boundary.

## 4. The inversion from the prior project

Both projects hold the same two properties. They rank them oppositely, and the ranking is the whole
design.

| | `claude-in-a-box` | `hack-in-a-box` |
|---|---|---|
| Goal | Confinement | **Removing friction** |
| Acceptance bar | Usability | **Zero permission prompts** |
| Role of the other property | Usability was the bar confinement had to clear | Confinement is what makes removing friction safe |

The feared failure is unchanged — abandonment, not a security hole — but the *cause* of abandonment
is now named precisely: prompts.

---

## 5. Requirements

### Confinement

| ID | Requirement |
|----|-------------|
| C-1 | A session SHALL run with permission checks disabled. It SHALL NOT prompt for permission to act. |
| C-2 | A session SHALL have exactly **one writable directory**: the project it is working on. |
| C-3 | Anything else a session can read SHALL be an explicitly declared read-only mount. There SHALL be no ambient access to the host filesystem. |
| C-4 | Anything a session can execute on the host SHALL be an explicitly declared MCP server. There SHALL be no other host execution. |
| C-5 | All three opening types — the writable directory, read-only mounts, exposed MCP servers — SHALL be enumerable and declared. Nothing SHALL be reached by discovery. |

C-3 is a principle, not a list. `~/.ssh` is a sanctioned example of a declared read-only mount;
mounting `~` is the anti-example and is never acceptable.

### Shape vs. contents — the one permitted interruption

| ID | Requirement |
|----|-------------|
| S-1 | A session SHALL be able to change **what is inside** the box — install packages, SDKs, CLI tools — with no prompt and no human involvement. |
| S-2 | A session SHALL NOT be able to change the **shape** of the box: its mounts, its network reach, its credentials, or which MCP servers are exposed. |
| S-3 | Changing the shape SHALL require the Product Owner, acting outside the session. An agent that wants a shape change asks the human. |

The friction budget is not zero — it is spent **entirely** on shape changes, and nowhere else.

### Host bridge

| ID | Requirement |
|----|-------------|
| H-1 | A session SHALL be able to reach HTTP MCP servers running on the host. |
| H-2 | Which servers a box can reach SHALL be declared per box, and SHALL be part of the box's shape (S-2). |

The servers themselves are **out of this project**. The Xcode/Swift toolchain server and the MLX
server are separate repositories. This project owns the mechanism for declaring and exposing a host
MCP server; it does not own any particular one.

### Source control

| ID | Requirement |
|----|-------------|
| G-1 | A session SHALL be able to commit and push the project it is working on. |
| G-2 | The credential a session uses SHALL arrive through a declared opening (C-3/C-5), not ambiently. |

A per-repository scoped credential is **not** required. This was requirement S-2 of the prior
project and has been deliberately dropped; a read-only `~/.ssh` mount is accepted. See §10.1, which
records an unresolved question about *reading* versus *using* that credential.

### Continuity and friction

This group is the acceptance bar — see §7.

| ID | Requirement |
|----|-------------|
| F-1 | One command SHALL start work on a project. |
| F-2 | First run for a project MAY take minutes. Every subsequent run SHALL take seconds. |
| F-3 | Session state, Claude Code's memory and history, and package caches SHALL survive both restart **and** rebuild. |
| F-4 | Authenticating Claude Code once per box is accepted as a first-run cost. The host's Claude Code credentials and session store SHALL NOT be mounted into a box. |
| F-5 | Claude Code SHALL stay current without manual intervention. |
| F-6 | The session SHALL feel the same as running `claude` on the host — interactive, same tools, same speed, the confinement unnoticeable. |

### Network

| ID | Requirement |
|----|-------------|
| N-1 | A session SHALL have open internet access. |

Egress filtering is accepted as **not solved** (§9). The consequence is recorded rather than
discovered later: anything readable inside a box is exfiltratable from it. This is a knowing trade.

---

## 6. Trust model

**Claude is trusted. Dependencies are not.**

The boundary protects the host filesystem and every other project on the machine from a session and
from everything a session installs. It does **not** protect anything deliberately mounted into a
box from the code running there — a hostile `postinstall` script sits inside the boundary, beside
whatever the box was given, with open network out.

This matters for a public repository: hack-in-a-box should not be described as protecting what it
does not protect. What it protects is the host and the other projects. What is handed into a box is
handed over.

---

## 7. Success criteria

- **Zero permission prompts.** The headline. Measurable, and it fails loudly.
- A normal day's work inside a box: same tools, same speed, nothing missing, the confinement
  unnoticeable.
- Resuming loses no state and re-downloads nothing.
- Boxed sessions become the default; the host Claude Code install becomes the exception.

## 8. Constraints (genuinely fixed)

- Apple Silicon macOS host.
- Confinement is a container. This is the Product Owner's decision, not a candidate.
- The host Claude Code install remains available for work needing full macOS access.
- The per-project image *contents* are generated by `dmons:scaffold`, separately. This project owns
  the box-definition **format**; scaffold owns what gets written into it.

## 9. Out of scope

- Defending against deliberate escape from the container.
- Replacing the host Claude Code install.
- Any host other than the Product Owner's Apple Silicon Mac.
- Egress filtering.
- Developing hack-in-a-box inside hack-in-a-box. Accepted constraint: it is built on the host.
- The host MCP servers themselves (Xcode/Swift, MLX) — separate projects.

---

## 10. Open for the Architect

Recorded as open. **Do not read a decision into this section.**

### 10.1 Using a credential versus reading it

G-2 accepts a read-only `~/.ssh` mount, which satisfies G-1 at zero friction cost — and hands every
key the Product Owner owns to everything running in the box, per §6.

There is a distinct property available: **a session can authenticate to git without the key material
ever being reachable inside the box.** It is a property, not a mechanism, and it appears to cost no
prompts.

| Property | Session can push | Session can read key material | Prompts |
|---|---|---|---|
| Key mounted read-only | yes | **yes** | none |
| Key usable but not readable | yes | **no** | none |

If that property is available cheaply, the Product Owner wants it. If it is not, the read-only
mount stands as accepted. **Undecided** — the Architect establishes what it costs, the Product Owner
decides.

### 10.2 Where the box definition lives, and what counts as "shape"

S-2 says a session cannot change the shape of its box. But `dmons:scaffold` generates the project's
image definition **into the project repository**, which is the one writable directory (C-2). The
session can therefore edit it.

The candidate resolution — not decided — splits the definition in two:

```
  image definition     →  what is INSIDE the box   →  lives in the project, session may edit
  startup configuration →  the SHAPE of the box     →  lives outside, only the human may edit
                           (mounts, network, MCP servers, credentials)
```

Under that split, the session editing the image definition is not a breach of S-2 — it is **how S-3
is served**. The agent proposes a tool change by editing the file and telling the human, and needs
no permission to propose. The human applies it by rebuilding.

Open: whether that split is the right line, whether the image definition should also be out of
reach, and where the startup configuration lives such that C-2 cannot reach it.

### 10.3 "Zero prompts" is an unverified empirical claim

The headline acceptance criterion (§7) asserts something about a product's behaviour in a
configuration nobody has yet run. Disabling permission checks removes *tool* prompts; it is not
established that it removes *every* interruption — directory-trust dialogs, MCP server approval,
authentication flows, update notices.

The bar should be verified before the architecture is built against it, so that what is being
measured is the real thing.

### 10.4 Others

1. Whether the container runtime is Docker, OrbStack, or something else.
2. The box-definition format, and the launcher's implementation language.
3. How F-3's persistence is achieved across both restart and rebuild.
4. How host MCP servers are addressed from inside a box.
5. How F-6 is verified — "feels the same" covers terminal behaviour, signal handling, editor
   integration and resume semantics, none of which are free across a container boundary.
6. Whether any prior art is worth adopting rather than building.

---

## 11. Prior art — `../claude-in-a-box/` (nothing decided)

Documentation only; no implementation beyond a single test file. Contains:

- `claude-container-requirements.md` — the earlier requirements capture. Its problem statement,
  threat model and continuity requirements remain useful. Its scope was Daemons-specific (Xcode and
  MLX bridges as first-class requirements); that weight is gone from this project, which owns the
  mechanism and not the bridges.
- **ADR-0001 — confine with Claude Code's native sandbox, not containers. REVERSED.** This document
  exists because that decision was wrong in practice.
- ADR-0002 (session git credential) and ADR-0003 (launcher implementation language) — both open
  again here; see §10.1 and §10.4.
- An open change `confine-claude-sessions` with five spec deltas, built on ADR-0001. Superseded.
- Its Appendix A sketched a container architecture — base image, per-project images, named volumes
  for caches and session state, host services over HTTP. Useful thinking, still undecided.
