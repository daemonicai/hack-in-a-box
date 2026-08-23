# DEVLOG — shape-adopt

## 1. The proposal path, and proving inertness

**[architect]** Base: `ff89e1e` — section 1 delivers the proposal path helper and the tests that
demonstrate a proposal is never sourced by the start path.

**[architect]** Re-carved the section before briefing anyone (1.1–1.4). The original 1.2 said "add
`adopt` to the reserved subcommand names and extend the existing reserved-name test". Reading the
source rather than trusting that description: `test/hackinabox.bats:496` — *"the reserved verb list,
hackinabox's usage text, and its dispatch arms all agree"* — asserts `hib_shape_reserved_names`
(`lib/shape.sh:114`), the `usage()` heredoc, and the `case` dispatch arms are three equal lists.
Adding `adopt` to the reserved array alone turns that test red, and the other two copies are section 2
work (the subcommand itself). A block that spans sections means the breakdown is wrong, so the verb
list moved wholesale into section 2 as the new `2.1`, and section 1's remaining tasks renumbered
1.2–1.4. Section 2 is now 2.1–2.7.

### Block 1.1–1.4 — brief

**[architect]** → @worker

**Tasks:** `1.1`–`1.4` (all of section 1).

**What this block delivers:** a helper that derives a project's proposal path, and the tests proving
the launcher's start path never sources what it finds there.

**Spec — the requirement you are satisfying** (`openspec/changes/shape-adopt/specs/box-shape/spec.md`,
requirement *"A shape proposal carried in the project is inert"*). Read it there rather than from this
summary; the scenario that governs 1.2–1.3 is:

> #### Scenario: The launcher does not execute a proposal
> - **WHEN** a session writes a proposal containing a command with an observable side effect, and the
>   Product Owner then starts or describes the box
> - **THEN** that command does not run on the host
> - **AND** the side effect is absent

**Binding design decisions** (`design.md`, Decisions table): **1** — the proposal is at
`<project>/.hackinabox/shape.sh`; **3** — the launcher never sources, evaluates or interprets a
proposal; **8** — the project directory comes from the adopted shape's writable-directory declaration,
never `$PWD`, on the start path.

**Where to put things — citations, not descriptions:**

- `lib/shape.sh:140–146` is `hib_shape_file`, whose comment states it is *"the one place a box name
  becomes a filesystem path"*. Your helper must not weaken that: a proposal path derives from a
  **project directory**, not from a box name. Put it adjacent and say so in its comment.
- `lib/shape.sh:186–194` is `hib_shape_resolve`, the entry point that sources the adopted shape. This
  is the function whose behaviour 1.2 pins.
- `lib/shape.sh:114` is `hib_shape_reserved_names`. **Do not touch it in this block** — see the
  re-carve note above; it belongs to `2.1` together with two other copies.
- `test/shape.bats:6–40` shows this suite's pattern: a scratch `$HOME`, and small `*_script` strings
  that source `lib/log.sh` + `lib/shape.sh` and call one function. Follow it. There are three separate
  `write_shape()` helpers in the suite (`test/shape.bats:64`, `test/preflight.bats:46`,
  `test/hackinabox.bats:189`) — use the one belonging to the file you are adding to; don't centralise
  them as a drive-by.

**1.3 is the point of the block, not paperwork.** Force it: make the code actually source the
proposal, run the suite, and confirm 1.2 goes red *naming the marker file*. A test that has never been
observed failing is not evidence here — `docs/near-misses.md` has seventeen instances and entry 17 is
specifically about forcing runs that agree for the wrong reason. Two things it asks of you:

- Quote the **red output** in the DEVLOG, not a claim that it went red.
- Give the forcing run something that must change if the apparatus really executed. If your marker
  assertion passes both before and after the mutation, the test is measuring nothing — say so rather
  than moving on.

**Load-bearing claims in this brief that I have verified, so you can challenge them if you find
otherwise:** that `test/hackinabox.bats:496` couples the three verb lists (read it); that
`hib_shape_resolve` at `lib/shape.sh:186` is the start path's sourcing point (read it). Everything
else here is a pointer — follow it to the file.

**Not yours in this block:** `adopt` itself, the drift notice, `usage()`, the dispatcher. Those are
sections 2 and 3.

**Gates:** run `make gates` and report **every** exit line verbatim (`BUILD_EXIT:`, `TEST_EXIT:`,
`FORMAT_EXIT:`, `LINT_EXIT:`, `VALIDATE_EXIT:`, `GATES_EXIT:`). Quote the code; do not summarise the
log — `shfmt -d` prints a clean-looking diff and exits 1.

**Boundary:** do not commit, do not tick boxes in `tasks.md`, do not edit the `Makefile`, `CLAUDE.md`
or `.claude/`. If you need a Makefile target changed, stop and post here. Post your progress and your
forcing evidence to this DEVLOG as you go, then hand off with `→ @reviewer`.

## NEXT

- Section 1 briefed, worker not yet spawned.
- Section 2's `2.1` now carries the three-copy verb list (reserved names, `usage()`, dispatch arm)
  — it cannot be split across those three files without turning `test/hackinabox.bats:496` red.
- Open question parked for section 3, not blocking section 1: decision 8 has the start path read the
  adopted shape's writable directory to find the proposal. Confirm while implementing 3.1 that this
  is available at the point the notice would print, rather than assuming it.
