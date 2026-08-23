## Context

See `proposal.md` — Why. Two constraints shape the approach:

- **`make test` already discovers recursively.** `BATS_FILES := $(shell find test -name '*.bats')`
  and the target runs `bats -r test/`, so a new suite dropped into `test/` is gated the moment it
  appears. The proposal hedged that the `Makefile` might need a target; it does not, and no worker
  should be told to change it.
- **`test/gate-scope.bats` is the precedent for asserting a discovered scope.** It exists because an
  earlier version of this repo enumerated the gated files explicitly, which scoped the gates to
  exactly the two files that existed when the list was written. The same failure is available here:
  a placeholder check whose file list is empty passes.

## Goals / Non-Goals

**Goals:**

- Every capability spec under `openspec/specs/` states what its capability is for, in prose derived
  from the requirements already in that file.
- A gate that fails when a spec's `## Purpose` says nothing — for capabilities that exist today and
  for any added later, without anyone widening a list.
- The gate observed failing, on its own subject, before it is trusted.

**Non-Goals:**

- **Judging the quality of a Purpose.** A gate can catch "this says nothing"; it cannot catch "this
  says the wrong thing". The reviewer and supervisor cover that, and a gate that claimed to would be
  the more dangerous artefact.
- **Touching anything below `## Purpose`.** Requirement and scenario wording is load-bearing and was
  settled across review rounds in earlier changes.
- **Covering change delta specs** (`openspec/changes/*/specs/**`). They carry `## ADDED Requirements`
  and have no `## Purpose`; including them would make the gate assert something false of them.

## Decisions

### 1. A bats suite in `test/`, not a new `Makefile` gate target

`test/spec-prose.bats` (name to be confirmed by the implementing block). `bats -r test/` picks it up,
`make test` runs it, and `make gates` therefore covers it. No `Makefile` change.

*Alternative considered:* a dedicated `make spec-prose` target with its own `SPEC_PROSE_EXIT:` line.
Rejected — it adds a gate name to the command surface for one assertion, and the project's rule is
that gates print exit lines because agents read them; `TEST_EXIT:` already carries this one.

### 2. Match the *shape* of the failure, not the tooling's exact sentence

The check fails a spec whose `## Purpose` section is **missing, empty, or contains `TBD`**.

Matching the literal string `"TBD - created by archiving change boxed-claude-sessions"` would be
easier to write and would pass the moment the archive tooling reworded its stub by a single word —
a check that measures the tooling's phrasing rather than the property we care about. The property is
*"the Purpose does not say anything"*.

*Trade-off, accepted deliberately:* `TBD` is banned inside `## Purpose` specifically. A future spec
with a legitimate reason to write "TBD" there does not exist — that is precisely the state this
change is removing.

### 3. The check is confined to the `## Purpose` section, not the whole file

A spec may legitimately contain "TBD" inside a requirement or scenario while documenting a deferred
behaviour. Scanning whole files would produce a gate that punishes honest requirement text, and the
first person to hit it would delete the word rather than the ambiguity.

### 4. Scope is discovered, and the discovery is itself asserted

Files come from a recursive search for `spec.md` under `openspec/specs/` — recursive because the
OpenSpec template permits nested capability paths (`identity/user-auth`), and a non-recursive glob
would silently skip them.

**A run that finds zero spec files must fail, not pass.** That is near-miss shapes 1 and 7 in one
line: a check that covers nothing reports success, and a check whose harness hands it an empty list
can never fail. The suite asserts it found at least the six capabilities that exist today.

### 5. The gate is forced red on its own subject before it is trusted

Two forcings, both recorded with their output:

- **The property:** restore a placeholder `## Purpose` into one spec, observe *that* spec's assertion
  redden, restore the file, and show the restoration rather than asserting it.
- **The scope:** point the discovery at a directory with no specs and observe the zero-file assertion
  redden. Showing that a populated run passes is not evidence the empty case fails.

Per near-miss 11, forcing is **per-assertion, not per-suite**: one guard going red says nothing about
the guard beside it. Both assertions get forced individually.

## Risks / Trade-offs

- **A gate that only ever passes tells us nothing** → forced red on its own subject before it is
  trusted (decision 5), both assertions separately.
- **Writing six Purposes at once invites boilerplate** — six paragraphs of the same shape, each
  slightly wrong → each is derived from the requirements in its own file and must be checkable against
  them; a Purpose that could head any of the six specs has failed.
- **A wrong Purpose is worse than a blank one**, because it propagates as a citation and no gate reads
  English → the gate deliberately does not claim to catch this; the review loop does.
- **The measurement changes the state it measures** (near-miss shape 6) → the forcing edits a real
  spec file. Restore it and *show* the restored file, and check that restoring one thing left the tree
  clean rather than assuming it.
- **`TBD` banned in `## Purpose` could bite a future author** → accepted; see decision 2. The gate
  names what it wants in its failure message so the fix is obvious.

## Open Questions

None. The two questions that would have changed the approach — whether to add the gate at all, and
whether Purposes may draw on the archived DEVLOGs and ADRs rather than each spec's own requirements —
were settled by the Product Owner on 2026-08-23 before this document was written: gate included,
and derived from each file's own requirements.
