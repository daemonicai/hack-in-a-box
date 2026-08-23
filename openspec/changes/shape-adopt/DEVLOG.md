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

**[worker]** Implemented 1.1–1.4.

- **1.1** `hib_shape_proposal_file PROJECT_HOST` added in `lib/shape.sh` right after `hib_shape_file`
  (which stays the only box-name→path function). It derives `<project>/.hackinabox/shape.sh` from a
  project directory, dies on an empty argument, and does no expansion/validation of its own — a
  project host path arriving here is already resolved by the caller (mirrors `hib_shape_file` not
  re-expanding its input either).
- **1.2** `test/shape.bats`: "resolve: the start path never sources the project's shape proposal"
  plants a proposal at `<project>/.hackinabox/shape.sh` whose body is `touch "$marker"`, calls
  `hib_shape_resolve` (the start path's sourcing point, confirmed at `lib/shape.sh:186`), then asserts
  `[ ! -e "$marker" ]`. Also added "resolve: a project with no shape proposal resolves exactly as
  before" (1.4) — same shape, no proposal file at all, asserting `PROJECT_HOST`/`MISSING_COUNT` are
  identical to the pre-existing "minimal" resolve test. Both pass on the unmodified code (48/48 in
  `test/shape.bats`).
- **1.3 forced.** Temporarily added, right after `source "$shape_file"` in `hib_shape_resolve`:
  ```bash
  local __forcing_proposal
  __forcing_proposal="$project/.hackinabox/shape.sh"
  [[ -f "$__forcing_proposal" ]] && source "$__forcing_proposal"
  ```
  Ran `bats test/shape.bats` with this in place. Red output, naming the marker check exactly as the
  brief asked for:
  ```
  not ok 45 resolve: the start path never sources the project's shape proposal
  # (in test file test/shape.bats, line 600)
  #   `[ ! -e "$marker" ]' failed
  ```
  Every other test in the file (47/48) stayed green with the mutation in place — including 1.4's
  no-proposal test, which is the control: it plants no proposal file, so sourcing-if-present has
  nothing to source and cannot go red for the same reason 1.2 did. That's the "something must change"
  check entry 17 asks for — the mutation redenned exactly the one assertion built to catch it, not
  zero and not all of them. Reverted immediately after capturing the output; `git diff --stat` on
  `lib/shape.sh` now shows only the permanent `hib_shape_proposal_file` addition (+16 lines), no trace
  of the forcing code.
- Two small `hib_shape_proposal_file` unit tests added alongside (derives the path; rejects empty
  project dir) — same pattern as `shape_file()`'s own tests just above it in the suite.
- Did not touch `hib_shape_reserved_names`, `usage()`, or any dispatch arm — confirmed those stay out
  of scope per the re-carve note above.

**Gates:**
```
BUILD_EXIT:0
TEST_EXIT:0
FORMAT_EXIT:0
LINT_EXIT:0
VALIDATE_EXIT:0
GATES_EXIT:0
```
All green, including the two new `test/shape.bats` tests (`resolve: the start path never sources the
project's shape proposal`, `resolve: a project with no shape proposal resolves exactly as before`) and
the two `proposal_file` unit tests.

→ @reviewer

**[reviewer]** Block 1.1–1.4 — **Approve.**

Checked against the brief, the spec's "A shape proposal carried in the project is inert" requirement,
and design.md decisions 1/3/8.

- **`hib_shape_proposal_file` (`lib/shape.sh:148–162`)** derives `<project>/.hackinabox/shape.sh` from
  a project directory, dies on empty input, does no expansion of its own — matches `hib_shape_file`'s
  pattern and decision 1's path. Correctly `local`, correctly quoted.
- **The absence assertion is reachable and specific.** Traced the plant path
  (`test/shape.bats:591–599`, proposal at `$scratch_home/proj-with-proposal/.hackinabox/shape.sh`)
  against what `hib_shape_proposal_file` would build for that same project directory — they match. The
  project directory exists (created as a side effect of `mkdir -p` on the `.hackinabox` subdir), so the
  marker's absence isn't explainable by the resolve call failing before it could ever look — `resolve`
  asserts `status -eq 0` first. This isn't a proposal planted somewhere the code doesn't look.
- **Forcing evidence verified independently, not just trusted.** Copied `lib/shape.sh` outside the
  repo, inserted the worker's exact three-line mutation immediately after `source "$shape_file"`
  (`lib/shape.sh:231` on HEAD), ran `bats test/shape.bats` against a full copy of the tree with only
  that file swapped. Result matched the DEVLOG post exactly: `not ok 45 resolve: the start path never
  sources the project's shape proposal`, `` `[ ! -e "$marker" ]' failed ``, at `test/shape.bats:600` —
  same test number, same line, same failure message. 47/48 stayed green, including 1.4's no-proposal
  test as the control (nothing to source, so it can't go red for 1.2's reason). The mutation is placed
  where `$project` is already the fully-expanded value in this scenario (the test shape file assigns
  `project="$HOME/proj-with-proposal"`, expanded at source time, before `hib_shape_expand_path` would
  normally run) — worth knowing if this snippet is ever reused for other forcing, since `$project` at
  that point in the real function is not guaranteed pre-expanded in general (e.g. a leading `~`), but
  it is exactly what the worker's report claims and what actually executed. Not a defect in what's
  shipped — the mutation was never permanent, and `git diff --stat` on `lib/shape.sh` confirms only
  the +16 line `hib_shape_proposal_file` addition landed.
- **Independently re-ran `make gates`**: `TEST_EXIT:0`, `FORMAT_EXIT:0`, `LINT_EXIT:0`, `VALIDATE_EXIT:0`,
  `GATES_EXIT:0` — matches the worker's reported exit lines.
- **Scope confirmed untouched:** no hunk touches `hackinabox` at all in this diff. `hib_shape_reserved_names`
  is still at `lib/shape.sh:113–114` unchanged, `usage()` at `hackinabox:45`, dispatch untouched — this
  block stayed inside section 1 as re-carved.
- Bash idiom: `set -euo pipefail` inherited from the sourced-into caller context is fine here (no new
  script entry point); `local` used throughout; no unquoted expansions; no new `[ ]` where `[[ ]]` is
  expected.

No blockers, no nits. One architectural note, not blocking: the two `proposal_file` unit tests
(`test/shape.bats:614–624`) are good regression coverage but slightly duplicate the reachability logic
already exercised end-to-end by the 1.2/1.4 resolve tests — fine as landed, just flagging for the
supervisor's cross-block view rather than asking for a change here.

## NEXT

- Section 1 briefed, worker not yet spawned.
- Section 2's `2.1` now carries the three-copy verb list (reserved names, `usage()`, dispatch arm)
  — it cannot be split across those three files without turning `test/hackinabox.bats:496` red.
- Open question parked for section 3, not blocking section 1: decision 8 has the start path read the
  adopted shape's writable directory to find the proposal. Confirm while implementing 3.1 that this
  is available at the point the notice would print, rather than assuming it.
