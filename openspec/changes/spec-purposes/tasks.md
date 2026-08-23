## 1. Every capability spec says what it is for

Each Purpose is **derived from the requirements already in that file** (Product Owner's decision,
2026-08-23) and must be checkable against them. A Purpose that could equally head any of the six
specs has failed — that is the boilerplate failure mode this section is most likely to produce.
Two sentences or so; say what the capability covers and why it exists, not how it is implemented.
**Nothing below `## Purpose` may change** in any of these files.

- [x] 1.1 `openspec/specs/box-image/spec.md` — covers the base image: a non-root user with
      unrestricted in-box privilege, tools discoverable in later shells, a minimal base that
      per-project images extend, and image-installed tools living outside the persisted home
- [x] 1.2 `openspec/specs/box-shape/spec.md` — covers the shape of a box: exactly one writable
      directory, every opening declared, a session unable to change its box's shape but free to
      change what is inside it
- [x] 1.3 `openspec/specs/box-state/spec.md` — covers what survives and what is re-applied: state
      across restart and rebuild, authentication as a first-run cost, Claude Code staying current,
      superseded installs pruned, setup applied idempotently at start
- [x] 1.4 `openspec/specs/host-mcp-bridge/spec.md` — covers reaching declared HTTP MCP servers on
      the host, a session's MCP surface being exactly what was declared, and stating the extent of
      that boundary honestly
- [x] 1.5 `openspec/specs/session-git-access/spec.md` — covers committing and pushing, the git
      credential arriving through a declared opening without being readable, an unusable credential
      reported before a session starts, and committing under the Product Owner's identity. **Its
      fourth requirement landed on 2026-08-23**; a Purpose written from the first three would be
      stale on arrival
- [x] 1.6 `openspec/specs/session-launcher/spec.md` — covers one command starting work, permission
      checks disabled, the session behaving as it does on the host, failing fast and readably,
      opening an interactive shell in a running box, and explicit box lifecycle

## 2. A gate catches placeholder prose, now and later

This section lands **after** section 1, so it commits green rather than red. The alternative —
building the gate first and letting it fail against the six real placeholders — would produce a more
authentic red, and CLAUDE.md permits a block to land red when a later block in the *same* section
turns it green. It is not worth it here: the forcing in 2.4 restores the placeholder line
byte-for-byte, so the red is identical in kind, and this ordering never leaves `main` with a failing
gate between sections. **Recorded because a reader will otherwise wonder why the gate came second.**

- [ ] 2.1 Add a bats suite under `test/` asserting that no capability spec's `## Purpose` is missing,
      empty, or contains `TBD`. Confine the check to the `## Purpose` section — a requirement or
      scenario may legitimately say `TBD`, and a whole-file scan would punish honest text
      (design decision 3). **No `Makefile` change**: `BATS_FILES` is a recursive `find` and the
      target runs `bats -r test/`, so the suite is gated the moment it exists. If you believe a
      target change is needed, stop and report it — it is the Architect's to make, not yours
- [ ] 2.2 Discover the spec files **recursively** under `openspec/specs/` (the OpenSpec template
      permits nested capability paths, and a non-recursive glob would skip them silently). Exclude
      `openspec/changes/**` — delta specs carry `## ADDED Requirements` and have no `## Purpose`
- [ ] 2.3 **A run that finds zero spec files must fail, not pass** — assert the discovery found at
      least the six capabilities that exist today. This is near-miss shapes 1 and 7 in one line: a
      check that covers nothing reports success. `test/gate-scope.bats` is the precedent
- [ ] 2.4 **Force each assertion red individually and record the output**, per near-miss 11 —
      one guard going red says nothing about the guard beside it:
      (a) restore a placeholder `## Purpose` into one spec, observe *that* assertion redden, restore
      the file, and **show the restored file** rather than asserting the restoration; (b) point the
      discovery at a directory containing no specs and observe the zero-file assertion redden.
      A populated run passing is not evidence the empty case fails
- [ ] 2.5 Confirm the tree is clean after 2.4's forcing — `git status` plus a look at the spec that
      was edited, checking that restoring **one** thing actually left it clean (near-miss shape 6:
      the measurement can change the state it measures)
