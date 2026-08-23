## Why

All six capability specs under `openspec/specs/` still open with the archive tooling's placeholder:

```
## Purpose
TBD - created by archiving change boxed-claude-sessions. Update Purpose after archive.
```

It was written on 2026-08-22 when `boxed-claude-sessions` was archived and its delta specs were
promoted, and it has been read by nobody since — including through a whole four-section change that
edited one of those files. It surfaced only because syncing `session-git-access` happened to put a
human eye on the top of the file.

The prose is the smaller half of the problem. **No gate reads it.** `make validate` checks that
requirements and scenarios are well-formed, not that the surrounding text says anything, so a file
can literally read *"TBD … Update Purpose after archive"* and report `VALIDATE_EXIT:0` — which it did,
on every gate run of the previous change and on the archive commit itself. The placeholder is not a
defect that slipped past the gates; it is a defect the gates cannot express.

That matters more than six missing paragraphs, because the mechanism is still live: the next
capability archived gets the same stub, and nothing will notice then either. This project's own
record (`docs/near-misses.md`) is a catalogue of checks that passed while measuring nothing, and its
standing lesson is that fixing instances while leaving the mechanism is how the next instance
arrives. So this change closes both.

A capability spec is meant to be the durable answer to *"what is this for?"* — the thing a reader
consults when the code and the DEVLOGs have moved on. Six of them currently answer "TBD".

## What Changes

- **Write the six `## Purpose` sections**, each derived from the requirements already in that file
  rather than invented, so every Purpose is checkable against the spec it heads. A wrong Purpose is
  worse than a blank one: it propagates as a citation, and nothing reviews a citation.
- **Add a gate that fails on placeholder prose in `openspec/specs/`** — the scope discovered, not
  enumerated, so a seventh capability archived tomorrow is covered without anyone remembering to widen
  a list. The `SHELL_FILES` scope is the precedent, and `test/gate-scope.bats` is the precedent for
  asserting the scope itself.
- **Force the new gate red before trusting it**, against a spec whose Purpose is still a placeholder,
  and record the observation. A guard never seen failing is not evidence.

No requirement changes. This change adds no capability and modifies none: the six Purpose sections
are prose *about* existing requirements, and the placeholder gate is repo tooling of the same kind as
`test/gate-scope.bats`, which no capability spec covers either. `skip_specs: true` is set for that
reason, deliberately, rather than inventing a requirement to satisfy validation.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

None. No requirement's behaviour changes — only the prose that introduces them, plus a repo gate.

## Impact

- `openspec/specs/box-image/spec.md`, `box-shape/spec.md`, `box-state/spec.md`,
  `host-mcp-bridge/spec.md`, `session-git-access/spec.md`, `session-launcher/spec.md` — the
  `## Purpose` section of each, and nothing below it.
- A new bats suite asserting no placeholder prose survives in `openspec/specs/`.
- The `Makefile`, if the new suite needs a target or scope change — the Architect's to make, not a
  worker's.
- `openspec/changes/spec-purposes/.openspec.yaml` — `skip_specs: true`.

Not touched: any requirement, scenario, or `SHALL` wording; the archive; the launcher and its `lib/`;
the image. The wording under each requirement is load-bearing and was settled across review rounds in
earlier changes.
