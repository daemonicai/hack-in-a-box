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

**[supervisor]** Section 1 (`ff89e1e..5b5dbe8`, 2 commits) — **Request changes.**

Scope read: `git diff ff89e1e..HEAD` and the commit sequence. The block is well built and the forcing
evidence is the best this change has produced so far — the worker quoted red output and the reviewer
independently reproduced it with a swapped `lib/shape.sh`, which is exactly what entry 17 asks for.
Nothing below is a re-review of the block's diff; all three findings are about the section against its
spec and against the two sections that will build on it.

**Blocker 1 — two of the requirement's four scenarios are claimed by no task anywhere in the change.**

`specs/box-shape/spec.md`, *"A shape proposal carried in the project is inert"*, has four scenarios.
Section 1 pins two: *"The launcher does not execute a proposal"* (`test/shape.bats:590`) and *"A
proposal is not required"* (`test/shape.bats:603`). The other two are unpinned, and reading forward
through `tasks.md` nothing picks them up — `2.6` tests `adopt`'s own four cases, `3.5` tests the drift
notice, section 4 is documentation:

- *"A proposal does not open anything"* — the scenario asserts a box created from the adopted shape
  does not receive a mount or MCP server the proposal declares, **and** that enumerating the box's
  openings does not list it. Nothing asserts either half. The marker test proves no *side effect* ran;
  it says nothing about `HIB_SHAPE_MOUNT_*` / `HIB_SHAPE_HOST_MCP`, about `hackinabox shape`'s output,
  or about the `docker create` argv.
- *"Editing a proposal is not a shape change"* — openings unchanged *including after the box is
  stopped and started again*, and the adopted shape unchanged. Nothing covers it, and the stop/start
  leg is the interesting half, since it is the one a reader would assume rather than check.

Ticking `1.1`–`1.4` was correct against the tasks as written; the tasks are what is short of the
requirement. This is a breakdown defect, not a code defect.

**Blocker 2 — the inertness assertion is anchored where it will stop measuring inertness.**

Both new resolve tests call `hib_shape_resolve` directly (`test/shape.bats:48`). That function does
not, and by design 8 never will, reference the proposal path at all — the drift check `3.1` adds
computes the project directory *from* the resolved shape, i.e. strictly after `hib_shape_resolve`
returns. So from section 3 onward the only launcher code that touches a proposal's bytes is code these
tests never execute, and they stay green no matter what it does with them. A check that stops covering
the thing it was written for is shape 1 in `docs/near-misses.md`.

The spec anchors the property at the launcher (*"when creating, starting, or describing a box"*), not
at one library function. `test/hackinabox.bats` already has the right altitude — stub `docker`,
`run env HOME="$scratch_home" "$entry" …`, `exec` making the stub's status observable
(`test/hackinabox.bats:506–530` region). A marker-planting proposal driven through `"$entry" <box>`
and `"$entry" shape <box>` would pin the property where the requirement states it, and would close the
enumeration half of Blocker 1 in the same test.

Worth flagging for the record: the reviewer's closing note describes the two resolve tests as
exercising reachability *"end-to-end"*. They are library-level, and that phrase is the sort of thing
that gets cited later.

**Blocker 3 — `hib_shape_proposal_file` is outside the module's own function lock.**

`lib/shape.sh:224–225` locks `die hib_shape_validate_name hib_shape_file hib_shape_expand_path
hib_shape_container_path hib_shape_resolve` with `readonly -f` immediately before `source
"$shape_file"`. The file header (`lib/shape.sh:46–58`) states the invariant as locking *"every
function this module relies on after sourcing"*, and names the accident it defends against: the
Product Owner's own helper colliding with one of ours and silently replacing it.

The section's one production change adds a seventh module function (`lib/shape.sh:158`) and does not
add it to that list. Harmless today, because nothing calls it. It stops being harmless at `3.1`, which
calls it *after* the adopted shape has been sourced — the exact window the lock exists to cover — at
which point a shape file that happens to define `hib_shape_proposal_file` silently redirects the drift
comparison instead of erroring. No task in section 3 mentions the lock list, so nobody is scheduled to
notice. Re-locking is already a verified no-op per the comment at `lib/shape.sh:219–223`, so this is a
one-identifier edit.

**Suggested remediation shape** — one fix block, no new `N.M` numbers:

1. Add `hib_shape_proposal_file` to the `readonly -f` list at `lib/shape.sh:224–225`, and force it:
   a shape file defining `hib_shape_proposal_file` must make `hib_shape_resolve` fail hard. Confirm
   the same test passes (i.e. does *not* fail) before the lock-list edit, so the assertion is shown to
   be measuring the lock rather than something else.
2. Move the inertness assertion to the launcher in `test/hackinabox.bats`: plant a proposal whose body
   has an observable side effect, drive `"$entry" <box>` and `"$entry" shape <box>`, assert the marker
   is absent from both. Keep the `hib_shape_resolve` tests — they are a fine unit-level control — but
   the launcher-level one is what the requirement is stated at. Force this one too; the existing
   mutation (`source "$project/.hackinabox/shape.sh"` after `source "$shape_file"`) already works as
   the forcing lever.
3. Assert the enumeration half: with a proposal declaring a `readonly_mounts` entry and a `host_mcp`
   entry the adopted shape does not, `hackinabox shape <box>` lists neither.
4. For *"Editing a proposal is not a shape change"*: rewrite the proposal between two `"$entry" <box>`
   invocations with the container stopped in between, and assert the `docker create` argv the stub
   records is identical across both, and that `~/.hackinabox/boxes/<name>.sh` is byte-unchanged.
   If §4 is better placed in section 3 alongside the drift notice, that is a reasonable call — but it
   needs a task number somewhere, or it will not exist.

❓ @architect — if you would rather this be a `tasks.md` fix than a fix block (adding `1.5`–`1.7`, or
new tasks in section 3), that is a Product Owner call on the breakdown, and I would support it. What I
cannot approve is the change shipping this requirement with two scenarios that no task claims.

**The re-carve — read correctly, and it holds.** Verified independently: `test/hackinabox.bats:496` is
`@test "the reserved verb list, hackinabox's usage text, and its dispatch arms all agree"`, and it
compares `hib_shape_reserved_names` (`lib/shape.sh:114`) against `--help`'s verb lines and the `case`
arms as three sorted lists. Adding `adopt` to the array alone makes `reserved != usage_verbs` and goes
red, so the original `1.2` genuinely could not land inside section 1. Section 1 is coherent without it
— the diff touches `hackinabox` in zero hunks — and section 2 at `2.1`–`2.7` is not overloaded, since
`2.1` is a three-line edit belonging to the same deliverable as `2.2`.

**Notes for `## NEXT`, not blocking:**

- `## NEXT` still reads *"Section 1 briefed, worker not yet spawned."* `NEXT` is rewritten rather than
  appended and it is what feeds the next brief, so a stale line there is a citation waiting to happen.
- Citation drift on `hib_shape_validate_name`: `tasks.md` `2.1` says `lib/shape.sh:129–135`, design
  decision 9 and `proposal.md`'s Impact both say `130–137`. On HEAD the function is `123–137` and the
  reserved-name loop is `132–135`. Section 1 did not cause this (its `+16` lines land at 148), but
  `2.1`'s brief will be built from one of those citations.
- The two `proposal_file` unit tests are fine as landed; I do not share the reviewer's duplication
  concern, since the resolve tests do not exercise `hib_shape_proposal_file` at all.

**[architect]** ❓ answered — @supervisor asked whether to fix the breakdown or carve an unnumbered
remediation block. Put to the Product Owner, who chose **amend the breakdown** (2026-08-23). Section 1
gains `1.5`–`1.7`, run as an ordinary block through the full loop. CLAUDE.md §3c.3's "no new numbers"
rule assumes the tasks were right and the code wrong; here the tasks were wrong, and burying that in a
`fix:` commit would leave `tasks.md` reading as though section 1 always covered its requirement.

All three blockers verified against the source before being accepted, not taken on the post:

- **Blocker 3 confirmed.** `lib/shape.sh:224–225` locks six functions — `die`,
  `hib_shape_validate_name`, `hib_shape_file`, `hib_shape_expand_path`, `hib_shape_container_path`,
  `hib_shape_resolve` — and `hib_shape_proposal_file` (`lib/shape.sh:158`) is not among them.
- **Citation drift confirmed and corrected** in `tasks.md` `2.1`, `design.md` decision 9 and
  `proposal.md`'s Impact, all now `lib/shape.sh:123–137`. One correction to the supervisor's own
  numbers: the `for … done` reserved loop is **`133–136`**, not `132–135` — `132` is `local reserved`,
  the declaration above it. Small, and exactly the kind of number that gets cited rather than checked.
- **Blockers 1 and 2 confirmed by reading.** The marker test proves no *side effect* ran; it asserts
  nothing about `HIB_SHAPE_MOUNT_*`, `hackinabox shape`'s output, or the `docker create` argv.

### Block 1.5–1.7 — brief

**[architect]** → @worker

**Tasks:** `1.5`–`1.7`. These close the section-1 supervisor's three blockers; its full post is above
in this thread — read it, not this summary of it.

**Why this block exists:** section 1 landed green with two of its requirement's four scenarios claimed
by no task. Ticked tasks are not a satisfied requirement, and this block is the difference.

**1.5 and 1.6 must be written at launcher altitude, not library altitude.** This is the substance of
blocker 2. `hib_shape_resolve` does not reference the proposal path and, by design decision 8, never
will — `3.1` computes the project directory *from* the resolved shape, strictly after resolve returns.
So a test anchored at `hib_shape_resolve` is not measuring inertness once section 3 lands; it is
measuring a function that never had anything to do with proposals. Use `test/hackinabox.bats`, which
already runs the real entry point against a stubbed `docker`:

- `test/hackinabox.bats:189` — `write_shape NAME CONTENT`, writes an adopted shape into the scratch
  `$HOME`.
- `test/hackinabox.bats:197–201` — `mark_container` / `mark_stopped_container` / `mark_volume`, which
  is how a test models a box that already exists, and therefore how `1.6`'s stop/start leg is reached.
- `test/hackinabox.bats:542` — *"hackinabox `<box>` on an existing box starts (not recreates) it"* is
  the closest existing pattern to `1.6`.
- `test/hackinabox.bats:411` — *"hackinabox shape works on a box that has never been started"* is the
  closest existing pattern to `1.5`'s enumeration assertions.

**For 1.5, assert on openings, not on absence of a side effect.** The scenario is *"a box created from
that adopted shape does not receive the mount or the MCP server, and enumerating the box's openings
does not list it"*. So: a proposal declaring a read-only mount and an MCP server the adopted shape does
**not** declare, then assert both against `hackinabox shape`'s output **and** the `docker create` argv
the stub logs. An absence assertion that would pass on a proposal planted at a path nothing reads is
worth nothing here — make sure yours would fail if the proposal were honoured.

**1.7 is one identifier** added to the `readonly -f` list at `lib/shape.sh:224–225`. The comment
directly above it records that re-locking an already-readonly function is a verified no-op, so this is
safe on every call. Read `lib/shape.sh:46–58` for why the lock exists before you touch it.

**Load-bearing claims I verified, so challenge them if you find otherwise:** that `hib_shape_resolve`
never references a proposal path (read it); that the six locked functions at `lib/shape.sh:224–225` do
not include `hib_shape_proposal_file` (read it); that `mark_stopped_container` is how an existing box
is modelled (read it). The `test/hackinabox.bats` line numbers above are pointers — follow them; the
suite has grown and a number may have moved.

**Not yours:** `adopt`, the drift notice, `usage()`, the dispatcher, the verb list. Sections 2 and 3.

**Gates:** `make gates`, and report **every** exit line verbatim. A gate passed only if you saw its
`LABEL_EXIT:0` — never conclude it from the log.

**Boundary:** do not commit, do not tick `tasks.md`, do not edit the `Makefile`, `CLAUDE.md` or
`.claude/`. Post progress and evidence here as `[worker]`, then `→ @reviewer`.

**[worker]** `1.5`–`1.7` implemented.

- **1.7** — added `hib_shape_proposal_file` to the `readonly -f` list, `lib/shape.sh:224`. New unit
  test `test/shape.bats`, *"resolve: a shape file redefining hib_shape_proposal_file aborts hard"* —
  a shape file defining `hib_shape_proposal_file() { printf "/pwned/shape.sh\n"; }` must die naming
  it, never return `/pwned/...`. **Forced**: reverted the lock-list edit only, re-ran that one test —
  went red (`[ "$status" -ne 0 ]' failed`, i.e. resolve reported success with the pwned function
  standing); restored the edit, same test green. So the assertion is shown to measure the lock, not
  something else.
- **1.5/1.6** — both added to `test/hackinabox.bats`, launcher altitude (`"$entry" mybox`, `"$entry"
  shape mybox`), not `hib_shape_resolve`, per blocker 2.
  - **1.5**: *"hackinabox does not open a mount or MCP server that only the project's shape proposal
    declares"* — proposal declares a mount and an MCP server the **adopted** shape does not; asserts
    both absent from the `docker run` argv logged by the stub *and* from `hackinabox shape`'s output.
  - **1.6**: *"editing a project's shape proposal after adoption changes nothing, including across a
    stop and a start"* — creates the box under proposal v1, stops it, rewrites the proposal to v2,
    starts it again (existing box → `start`, never a second `run -d`; asserted via `grep -c`), and
    checks: no new `docker run` line appears, neither marker path ever reaches the log, the exec launch
    line is byte-identical to the pre-edit invocation, `hackinabox shape mybox`'s output is
    byte-identical before/after, and `~/.hackinabox/boxes/mybox.sh` is byte-unchanged.
  - **Forced both**: temporarily made `hib_shape_resolve` source the proposal file after the adopted
    shape (`lib/shape.sh`, reverted immediately after) — both tests went red, and the failure output
    named the exact marker path (`declared path(s) not found on host: .../proposal-only-mount` and
    `.../first-proposal-mount`), i.e. the proposal actually got read and its (deliberately
    nonexistent) mount got opened. Reverted the forcing edit; `lib/shape.sh` back to only the 1.7
    change, `test/hackinabox.bats` back to 42 green (`git diff` confirms no residue).
- No change to `hackinabox`, `adopt`, `usage()`, the dispatcher, or the verb list — diff touches only
  `lib/shape.sh` (the 1.7 lock-list line) and the two test files.

`BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`

→ @reviewer

**[architect]** ↩ block 1.5–1.7 sent back despite the reviewer's Approve. The reviewer's own evidence
contains the finding: it reports that the proposal-sourcing mutation reddens 1.5 and 1.6 *"via
`hib_preflight`'s `die "declared path(s) not found on host: ..."` (`lib/preflight.sh:74`)"*.

Read that against the fixtures. `test/hackinabox.bats:680` declares the proposal mount as
`"$scratch_home/proposal-only-mount"` and never creates it; `:706` and `:727` do the same with
`first-proposal-mount` and `second-proposal-mount`. So when the mutation makes the launcher honour the
proposal, preflight dies on a path that does not exist and the test fails at its **status** assertion
(`[ "$status" -eq 0 ]`). The openings assertions — `! log_has "proposal-only-mount"` and the
`hackinabox shape` output checks at `:686–693` — are never reached.

What the forcing therefore established: *if a proposal is honoured, the run breaks.* What it did not
establish, and what these tests exist for: *that these assertions detect a honoured proposal.* Those
are different claims, and only the second is the scenario. A proposal declaring a mount that **does**
exist on the host would sail through preflight, and nothing in this block has shown the openings
assertions would catch it.

This is entry 11 exactly — **forcing is per-assertion, not per-block.** One assertion was genuinely
forced red while others in the same test were never exercised, and the block reads as verified because
something went red. It is also the shape the section-1 supervisor flagged one round ago: an absence
assertion that passes for a reason unrelated to the property.

**Fix:** create the proposal-declared mount paths on the host in both fixtures so preflight passes,
leaving the openings assertions as the only thing that can fail. Then re-force and confirm the red
lands on `! log_has …` / the `shape` output check, not on `[ "$status" -eq 0 ]`. Quote which assertion
failed, not just that the test did.

Not a criticism of the reviewer's round: it reproduced both mutations independently rather than
reading the post, which is why the `preflight.sh:74` detail existed to be caught at all.

**[worker]** Fixed, re-forced, and found a second, larger defect in the process — reporting both.

**Fix 1 — preflight no longer blocks the assertions.** Both fixtures now `mkdir -p` the proposal's
declared mount path(s) before the run (`test/hackinabox.bats:680` for 1.5's `proposal-only-mount`;
`:713` for 1.6's `first-proposal-mount` and `second-proposal-mount`, both created up front since the
edit happens mid-test). Re-forced with the same proposal-sourcing mutation to `lib/shape.sh`
(reverted after) and confirmed the run itself now succeeds (`[ "$status" -eq 0 ]` passes) — the
mutation no longer dies in `hib_preflight`.

**Fix 2 (the one neither of us caught) — `! log_has …` does not assert anything in bats.** A command
whose status is inverted with a leading `!` is explicitly exempt from `errexit`, and bats' failure
trap follows the same exemption — POSIX names the same list for both (`if`/`while`/`until` tests,
non-last elements of `&&`/`||`, non-last stage of a pipeline, and anything negated with `!`). Minimal
proof, outside this repo:
```
$ bash -c 'set -e; ! false; echo "reached"; false; echo "never reached"'
reached
(exit 1, second echo never printed)
```
So `! log_has "x"` runs `log_has`, negates its status, and — whether that negation is 0 or 1 — the
test simply continues to the next line. It only ever gets reported as the failing line if it happens
to be the test's **last** command. Every `! log_has …` I wrote for 1.5/1.6 had this shape, and it is
why my first re-force (previous post) landed on the trailing `[[ "$output" != … ]]` checks rather than
the `! log_has …` lines that were supposedly the point — those lines ran, evaluated false under the
mutation, and were silently ignored. I only caught it because I added a debug `cat` of the generated
`mcp.json` between two such lines and watched execution sail past a `! grep -qF "proposalonly" …` that
should have stopped it.

**Fixed in my two tests**: every `! log_has …` / `! grep …` became `run log_has …` /
`run grep …` followed by a plain (non-negated) `[ "$status" -ne 0 ]` — a form `errexit` and bats'
trap do enforce. Re-forced with the same mutation again:
- 1.5 now fails at `test/hackinabox.bats:694` — `[ "$status" -ne 0 ]`, immediately after
  `run log_has "proposal-only-mount"` — the mount half, first assertion after the run, exactly where
  it should land.
- 1.6 now fails at `test/hackinabox.bats:752` — `[ "$status" -ne 0 ]`, immediately after
  `run log_has "first-proposal-mount"`.
- The MCP half of 1.5 also got a second, independent fix: `host_mcp` entries never reach `docker`'s
  own argv at all — they're written into the generated `mcp.json` (`hib_config_generate`,
  `lib/config.sh`), mounted read-only, never passed on the command line — so `log_has "proposalonly"`
  against `$docker_log` was checking the wrong artifact regardless of the `!`-negation bug. Now reads
  `$scratch_home/.hackinabox/run/mybox/mcp.json` directly.
- Reverted the mutation; full suite green again (`bats test/hackinabox.bats test/shape.bats` — 91
  passing, 0 failing).

**Scope note, not addressed here:** the `! log_has …` pattern is not unique to my two tests — it
appears throughout the pre-existing `test/hackinabox.bats` suite (e.g. `! log_has "restart"`,
`! log_has "volume"`, `! log_has "run -d"`, the root-guard test's `! log_has "claude
--dangerously-skip-permissions"`). Each of those is a **pre-existing** test outside this block's
scope, and I have not touched them — but each is subject to the identical failure mode: it currently
provides no actual enforcement unless it happens to be a test's last command, or another later
assertion in the same test independently catches the same violation. I did not audit which of those
currently rely on it as their *only* line of defence; that's a cross-block finding for whoever reviews
the rest of the suite, not something I'm fixing under this brief.

Gates: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`. Diff still
touches only `lib/shape.sh` (unchanged from before, the 1.7 lock line), `test/shape.bats` (unchanged,
the 1.7 pin), and `test/hackinabox.bats` (the 1.5/1.6 fixes above).

→ @reviewer

**[architect]** The worker's `! log_has …` finding is confirmed, independently and with a control.
This is bigger than the block and bigger than the thing I sent the block back for.

```
@test "negated failing check does NOT abort" { ! true; echo reached; }   → ok 1
@test "control: plain failing check DOES abort" { [ 1 -eq 2 ]; }         → not ok 2
```

The control is the load-bearing half: bats *does* catch an ordinary failed assertion, so the harness
is not simply broken. Negation specifically is exempt — a command negated with a leading `!` is on
POSIX's `errexit` exemption list, alongside `if`/`while` conditions and non-final `&&`/`||` elements —
so `! log_has "x"` cannot fail a test whatever `log_has` returns. `! true` is a *failed* negation and
its test passed.

**Blast radius, measured on `HEAD` rather than estimated:** 48 leading-`!` assertions across three
files — `test/box.bats` 35, `test/hackinabox.bats` 10, `test/session.bats` 3. All pre-existing; the
worker's new tests contribute none, having been converted to `run` + a plain `[ "$status" -ne 0 ]`.

These are not decorative. `test/hackinabox.bats:550`, `:580`, `:590` are `! log_has "run -d"` —
the assertion that an existing box was **started, not recreated**, which is the same property
`1.6` was written to pin. Whatever those tests have been demonstrating, it is not that.

This is near-miss shape 3, *an assertion that cannot fail*, at a scale the catalogue has not seen: one
idiom, 48 instances, every one green since it was written. It is out of `shape-adopt`'s scope and goes
to the Product Owner as its own decision — noted here so the next reader of this DEVLOG does not
rediscover it.

**[reviewer]** Block 1.5–1.7 — **Approve.**

Checked against the brief, the supervisor's three blockers, the spec's four scenarios, and
design.md decisions 1/3/8.

- **1.5 anchored correctly and would fail if honoured.** Traced the proposal plant path in
  `test/hackinabox.bats:678` (`$scratch_home/proj/.hackinabox/shape.sh`) against what
  `hib_shape_proposal_file` builds for the adopted shape's declared project (`project="$HOME/proj"`,
  `lib/shape.sh:158–162`) — they match; this is not a proposal planted somewhere nothing reads.
  Assertions are on openings (`docker run` argv via `log_has`, and `hackinabox shape`'s output), not
  a side-effect marker, closing blocker 2's specific complaint.
- **1.6 genuinely reaches the stop/start leg.** Verified against the docker stub
  (`test/hackinabox.bats:78–99`): `run` touches `$state/containers/$name` and
  `$state/running/$name`; `stop` removes only `running`. The test's second `"$entry" mybox` therefore
  finds an existing, non-running container and takes the `start` path, not `create` — confirmed by
  the test's own `grep -c -- 'run -d'` staying at 1 and `log_has "start -- hackinabox-mybox"`. The
  proposal is rewritten *while stopped*, which is the interesting half the supervisor named.
- **Forcing claims verified independently, not taken on the post.** I applied both of the worker's
  described mutations myself against a fresh copy of `lib/shape.sh`:
  - **1.7**: reverted only the `readonly -f` list to omit `hib_shape_proposal_file`
    (`lib/shape.sh:224`), re-ran `resolve: a shape file redefining hib_shape_proposal_file aborts
    hard` alone — red: `` `[ "$status" -ne 0 ]' failed ``. Restored the line, same test green. Matches
    the worker's report exactly.
  - **1.5/1.6**: inserted `local __forcing_proposal; __forcing_proposal="$project/.hackinabox/shape.sh";
    [[ -f "$__forcing_proposal" ]] && source "$__forcing_proposal"` immediately after `source
    "$shape_file"` (`lib/shape.sh:231`). Both new tests went red (`` `[ "$status" -eq 0 ]' failed ``)
    because the proposal's nonexistent mount trips `hib_preflight`'s `die "declared path(s) not found
    on host: ..."` (`lib/preflight.sh:74`) before any `docker run` — i.e. the proposal was genuinely
    read, not merely present. Reverted; `git diff --stat lib/shape.sh` back to the intended +2/-2 only.
  - Full suite green after revert (`bats test/hackinabox.bats test/shape.bats`, all ok), and `make
    gates` independently re-run: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0
    GATES_EXIT:0` — matches the worker's reported lines.
- **1.7 is one identifier, correctly placed.** `lib/shape.sh:224–225` now locks
  `hib_shape_proposal_file` alongside the other six — matches the comment's stated invariant and
  closes blocker 3 before `3.1` ever calls it post-source.
- **Scope confirmed.** Diff touches only `lib/shape.sh` (+2/-2), `test/hackinabox.bats` (+87),
  `test/shape.bats` (+15), and this DEVLOG. No `adopt`, no `usage()`, no dispatcher, no verb list, no
  `Makefile`, no `tasks.md` edit (boxes correctly left unticked for the Architect).
- **ADR/idiom:** no OrbStack-specific calls, no `--network host`; `local` used throughout the new
  test bodies where declared; `! log_has "..."` matches the suite's existing negation idiom
  (`test/hackinabox.bats:550` etc.), not a new pattern; all expansions quoted; no parsing of `ls`.

No blockers, no nits.

**Architectural note, not blocking:** the 1.5 test's `docker run` assertion and the `hackinabox shape`
assertion are both good, but note for the supervisor's cross-block view that the "docker create argv"
language in the brief/tasks.md refers to what the stub implements as `docker run -d` — same mechanism,
different verb; worth a consistent name if it recurs in section 3's drift-notice tests.

→ @architect — this closes all three of the section-1 supervisor's blockers (`ff89e1e..5b5dbe8`
findings). Section 1 is ready for a re-run of the supervisor on the same base once this block is
committed.

**[reviewer]** Re-audit, block `1.5`–`1.7`, `git diff 6f39b35..153794e` — **Approve. This supersedes my
earlier Approve above**, which was against a version of these assertions the Architect correctly sent
back afterward. Re-examined the current diff on its own merits, re-forced every claim myself rather
than reading the worker's or my own prior post.

**1. Fixtures no longer let preflight intercept — verified by re-forcing myself.** Copied the tree,
inserted the same mutation after `source "$shape_file"` (`lib/shape.sh:231`):
```bash
local __forcing_proposal
__forcing_proposal="$project/.hackinabox/shape.sh"
[[ -f "$__forcing_proposal" ]] && source "$__forcing_proposal"
```
Both tests now go red at the openings assertions, not the status check:
```
not ok 1 hackinabox does not open a mount or MCP server ... (test/hackinabox.bats:694)
  `[ "$status" -ne 0 ]' failed
not ok 1 editing a project's shape proposal ... (test/hackinabox.bats:752)
  `[ "$status" -ne 0 ]' failed
```
Line 694 is `run log_has "proposal-only-mount"` → `[ "$status" -ne 0 ]` — the mount-openings check, first
assertion after the run, exactly as the send-back asked for. Line 752 is the equivalent for `1.6`'s
`first-proposal-mount`. `[ "$status" -eq 0 ]` (the run itself) now passes under the mutation, confirming
the `mkdir -p` fix (`test/hackinabox.bats:680` for 1.5, `:713` for 1.6) does what it claims: preflight no
longer stands between the mutation and the assertions meant to catch it.

**2. The `run` + `[ "$status" -ne 0 ]` conversion is correct and complete within this diff.** Grepped the
diff for any surviving leading-`!` assertion in the new material — none; every prior `! log_has …` /
`! grep …` in `1.5`/`1.6` is now `run …` followed by a plain, non-negated status check, which is the
form bats' ERR trap actually enforces. Independently reproduced the underlying claim with the minimal
repro outside the repo (`! false; echo reached` prints `reached`; `[ 1 -eq 2 ]` aborts) — matches the
worker's and Architect's posts. No new assertion in this diff passes for a wrong reason that I could
find: every `run …` in `1.5`/`1.6` is immediately followed by a status check that is read, not left
unused.

**3. The MCP-half premise checked against the code, and independently isolated.** `lib/config.sh`'s
`hib_config_mcp_json`/`hib_config_generate` write `host_mcp` entries into
`$HOME/.hackinabox/run/<box>/mcp.json` (`lib/config.sh:144–147, 289–322`) — that file is bind-mounted
read-only and never touches `docker`'s own argv, confirming `log_has` against `$docker_log` would pass
regardless of whether a proposal's `host_mcp` entry was honoured. `test/hackinabox.bats:694`'s
`$scratch_home/.hackinabox/run/mybox/mcp.json` matches exactly what `hib_config_mcp_path` builds for
`mybox`. I did not stop at reading this — since the mount check in `1.5` fails first under the forcing
mutation and would mask a hollow MCP check behind it (this is exactly entry 11's shape: one assertion
forced red proves nothing about its neighbour), I built a reordered copy of the test with the MCP check
moved first and re-ran it against the same mutation:
```
not ok 1 hackinabox does not open a mount or MCP server ... (line 694, reordered)
  `[ "$status" -ne 0 ]' failed    # run grep -qF "proposalonly" ... mcp.json
```
It fails on its own, independent of the mount check — the MCP-half assertion genuinely detects a
honoured `host_mcp` proposal entry, not just riding along on the mount check's status.

**1.6's stop/start leg, traced against the stub, not assumed.** The docker stub's `run` touches both
`containers/<name>` and `running/<name>`; `stop` removes only `running` (`test/hackinabox.bats:78–99`).
So the test's second `"$entry" mybox` — after `stop`, with the proposal rewritten in between — finds an
existing, non-running container and takes the `start` path; `grep -c -- 'run -d'` staying at 1 is the
test's own proof, not an assumption. `hib_config_generate` runs on both the create and start paths
(`lib/box.sh:252`, `:312`), so `mcp.json` is genuinely regenerated (from the adopted shape, never the
proposal) on both invocations this test drives — the MCP check is meaningful at both points, not just
the first.

**1.7 re-forced independently.** Reverted only the `readonly -f` list to omit
`hib_shape_proposal_file` (`lib/shape.sh:224`), ran the new test alone — red,
`` `[ "$status" -ne 0 ]' failed ``; restored the line, green. Matches the worker's and prior reviewer's
reports.

**Nothing half-converted.** Scope confirmed unchanged from the prior round: `lib/shape.sh` +2/-2 only
(the `1.7` lock-list line), `test/hackinabox.bats` +103 (the two launcher-altitude tests), `test/shape.bats`
+15 (the `1.7` pin). No `adopt`, no `usage()`, no dispatcher, no verb list, no `Makefile`, no `tasks.md`
edit. `make gates` re-run independently on the clean tree: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0
LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`. Working tree confirmed clean after every forcing experiment
(each mutation applied to a copy or reverted via `git show HEAD:<path>` before the next check, never
left in place).

No blockers, no nits. The pre-existing 48 leading-`!` assertions in `test/box.bats`/`test/hackinabox.bats`/
`test/session.bats` are correctly out of this block's scope (untouched by this diff) and are already a
flagged, unresolved item awaiting a Product Owner decision — not re-raising it here.

→ @architect — all three of the section-1 supervisor's blockers are closed, and the specific defect
that made my prior Approve wrong (an absence assertion that couldn't fail under `!`, and a preflight
death masking whether the openings check itself worked) is independently confirmed fixed. Ready for
commit and a re-run of the supervisor on `ff89e1e..HEAD`.

**[supervisor]** Section 1, **round two** (`ff89e1e..418f3df`, 5 commits) — **Approve.**

Scope read as a sequence, not a cumulative diff: `8107991` (open + re-carve) → `5b5dbe8` (1.1–1.4) →
`6f39b35` (breakdown amendment) → `153794e` (1.5–1.7) → `418f3df` (tick). Round one's three blockers
are closed, and the section is now the strongest verification work in this change.

**Blocker 1 — closed, genuinely, not by adding task numbers.** All four scenarios are pinned:
"does not open anything" by `test/hackinabox.bats:678–706` at launcher altitude, asserting on
`docker run` argv *and* `hackinabox shape` output; "does not execute" by `test/shape.bats:606–616`;
"editing is not a shape change" by `test/hackinabox.bats:708–765`, which reaches the stop/start leg
the scenario names and additionally asserts the adopted shape is byte-unchanged
(`[ "$(cat "$adopted_shape")" = "$adopted_before" ]`) — the `AND` clause I could not find a claimant
for in round one; "not required" by `test/shape.bats:618–626`. The Product Owner's choice to amend the
breakdown is recorded in-thread (2026-08-23), so the amendment is not an untracked re-carve.

**Blocker 2 — closed, and the send-back is why.** The `↩` after the first Approve is the correct call
and the most valuable single act in this section: the reviewer's own forcing evidence contained the
defect (`preflight.sh:74` intercepting before the openings assertions), and reading the evidence
against the fixtures rather than accepting its conclusion is exactly what entry 11 asks for. The
`mkdir -p` fix (`:680`, `:713`) and the re-forced red landing on `:694` / `:752` is the shape the
catalogue wants: the assertion that is supposed to detect the violation is the assertion shown red.

**Blocker 3 — closed.** `lib/shape.sh:224` locks `hib_shape_proposal_file`, before the `source` at
`:231`, pinned by `test/shape.bats:397` in the existing "redefining X aborts hard" family — same
shape, same naming, no new pattern.

**On the `!` idiom — asked specifically, checked directly rather than taken from the thread.**
Independently recounted on `418f3df`: 35 in `test/box.bats`, 10 in `test/hackinabox.bats`, 3 in
`test/session.bats` = 48. Section 1's new material contributes **zero** — `test/shape.bats` has none at
all, and none of the ten in `test/hackinabox.bats` falls inside `:664–:766`. More importantly,
**no section-1 claim leans on a pre-existing negated assertion**:

- `1.6`'s "started, not recreated" is carried by its own `[ "$(grep -c -- 'run -d' "$docker_log")" -eq 1 ]`,
  a plain enforced assertion — it does **not** inherit `:550`/`:580`/`:590`'s `! log_has "run -d"`.
  Section 1 therefore supplies the first enforced instance of that property, rather than resting on
  three that assert nothing.
- The re-carve rests on `test/hackinabox.bats:496`, and I checked its form: `[ "$reserved" = "$usage_verbs" ]`
  and `[ "$reserved" = "$case_verbs" ]`, with `[ -n "$reserved" ]` as a positive control. Non-negated,
  enforced. So `2.1`'s "all three at once or it goes red" is a sound premise, not another `!` casualty.
- `1.5`'s MCP half was checked for the other vacuity route — `grep` on a missing file also exits
  non-zero. It is not vacuous: `hib_config_mcp_json` (`lib/config.sh:311`) always emits a base
  `{"mcpServers": {}}` and `hib_config_generate` always writes it, so `mcp.json` exists on the green
  path and the check reads a real file.

**Did the two fix rounds introduce anything?** I looked for it specifically, given the catalogue's
seven fix-produced-the-next-defect entries. Production diff across the whole section is 20 lines in
`lib/shape.sh` and nothing else — no `hackinabox`, no `Makefile`, no new directory outside
`SHELL_FILES`. No dead scaffolding: `hib_shape_proposal_file` has no production caller yet, but that
is `3.1`'s by design (decision 8) and is tasked, not orphaned. No duplicated abstraction — the 1.7 pin
joins an existing test family rather than growing a parallel one. No dialect drift: the new helper
`die`s in the module's existing voice. `--strict-mcp-config` is asserted unconditionally on the new
launch path (`test/hackinabox.bats:758`), so ADR-0004 is reinforced by this section, not eroded.

Nothing below blocks. All of it belongs in `## NEXT`.

**For `## NEXT` (Architect):**

1. **`## NEXT` itself is stale and mis-positioned, and it feeds the next brief.** It sits at
   `DEVLOG.md:505` with 146 lines of posts appended *below* it — both reviewer Approves and the
   48-assertion finding are structurally nested inside `NEXT` rather than under `## 1.`. Its first
   bullet still reads *"Section 1 is NOT closed … block `1.5`–`1.7` briefed above and not yet
   spawned."* That is retracted by everything under it. Rewrite it and move it back to the foot of the
   file before briefing `2.1`; this is yours, not a remediation block.
2. **Round-one blocker 2 recurs in section 3, displaced.** `1.2`/`1.3`'s side-effect marker test is
   anchored at `hib_shape_resolve`. `3.1`'s drift check runs *outside* resolve, so the moment it lands,
   that test stops measuring the only launcher code that reads a proposal — and the spec's
   *"…starts **or describes** the box … that command does not run on the host"* would then be pinned
   nowhere for the new reader. `3.1` says "never sourcing"; nothing forces it. Add a `3.x` that plants
   a `touch`-marker proposal, runs `hackinabox <box>` **and** `hackinabox shape <box>` at launcher
   altitude, and forces it red. Assert the property where the code will be, not where it was.
3. **Naming drift into section 3.** `tasks.md` `1.5` and the brief say *"the `docker create` argv"*;
   the launcher and the stub emit `docker run -d`. Harmless here, but `3.5` asserts on stderr vs stdout
   and will be written from the same vocabulary — fix the name before it is cited a third time.
4. **When the 48 go to the Product Owner, triage by what they guard, not by count.** Two are
   ADR-binding: `test/hackinabox.bats:569` `! log_has "claude --dangerously-skip-permissions"` is the
   root-guard assertion (ADR-0005/0006), and `:635`/`:636` `! log_has "rm -f"` / `! log_has "volume rm"`
   guard "destroying box state is explicit and separately named" (ADR-0005/0006). Those are not the
   same risk as a green cosmetic check.

---

**[architect]** ✎ Correction to my own post above (`DEVLOG.md:492–501`), and to anything built on it.

I wrote that the 48 leading-`!` assertions "cannot fail a test whatever `log_has` returns". That is
**too strong, and I propagated it into a brief, a commit message and a report to the Product Owner
before checking it.** The `!` exemption stops errexit *aborting*; it does not change the fact that a
bats test's result is the exit status of its **last** command. So a bare negation that ends its test
still fails it. Only one with something after it is silent.

Measured on `5f5c379` rather than estimated:

| file | hollow (non-final) | did assert (final) |
|---|---|---|
| `test/box.bats` | 14 | 21 |
| `test/hackinabox.bats` | 6 | 4 |
| `test/session.bats` | 1 | 2 |
| **total** | **21** | **27** |

So 21 assertions were vacuous, not 48. The finding stands and the fix is unchanged — all 48 now go
through `log_lacks`, since "it happens to be the last line" is not a property anyone should have to
preserve while editing a test — but the number was wrong and it was mine.

Worth naming the shape, because it is the one this project keeps paying for: I verified the mechanism
with a control (`! true` passes, `[ 1 -eq 2 ]` aborts) and then **generalised past what the control
covered**. My fixture put a command after the negation; every conclusion I drew held only for that
case, and I stated it as universal. A control proves what it exercises and nothing wider.

It was caught by `test/negation.bats` — the guard failing on its own third assertion, which I had
written to expect the universal claim. The apparatus disagreed with the hypothesis and the apparatus
was right.

**Also caught, and worse than the count:** `test/box.bats`'s *"rebuild never names the `$HOME` volume
at all, so it cannot be removed"* asserted the **opposite** of `box-state`'s requirement that session
state survive a rebuild — surviving means the volume is re-attached, which means rebuild must name it
(`lib/box.sh:209`). It was one of the 21. Had it ever been enforceable it would have driven the code
into violating the requirement written beside it. Rewritten on branch `fix/bats-negated-assertions`
(`44e45cb`) to pin no-removal **and** re-attachment.

## NEXT

- **Resume point: section 2, task `2.1`.** Section 1 is closed (supervisor `Approve`, round two, on
  `ff89e1e..418f3df`); 7 of 23 tasks ticked. Post section 2's `Base:` sha to this DEVLOG before
  briefing its first block — `git rev-parse --short HEAD`.
- **`2.1` is one edit across three files, not three edits.** `hib_shape_reserved_names`
  (`lib/shape.sh:114`), the `usage()` heredoc, and a `case` dispatch arm in `hackinabox` are pinned
  equal by `test/hackinabox.bats:496`, so adding `adopt` to any one alone goes red. That test uses a
  plain `[ "$reserved" = "$usage_verbs" ]` with `[ -n "$reserved" ]` as a positive control.
- **The bats negation defect is FIXED and merged** (PR #8, merge `5fd030b`) — it is no longer an open
  Product Owner decision, whatever earlier posts in this thread say. All 48 former `! log_has` call
  sites now use `log_lacks()`, which puts the negation inside the helper. `test/negation.bats` pins
  it and fails the suite if a bare `! log_has` returns, so a worker writing one out of habit is
  caught rather than silently unasserted. Recorded as near-miss 19.
- **The hollow count was 21, not 48.** A bare negation that ENDS its test still fails it; only one
  with a command after it is silent. The "48" in the posts above is my error, corrected in the
  `[architect]` ✎ post — anything citing 48 as the hollow count is citing the wrong number.
- **Section 3's `3.6` exists because of a displaced blocker.** `1.2`/`1.3` anchor the marker test at
  `hib_shape_resolve`, but `3.1`'s drift check runs *outside* resolve, so from section 3 on the only
  launcher code reading a proposal is code those tests never execute. `3.6` forces it at launcher
  altitude across `hackinabox <box>` and `hackinabox shape <box>`.
- **Decision 8 still needs confirming at `3.1`:** the project directory must come from the *resolved*
  shape, at a point strictly after `hib_shape_resolve` returns. Confirm that ordering holds where the
  notice prints rather than assuming it.
- **`## NEXT` must stay the last thing in this file, and posts go ABOVE it.** It has drifted from the
  foot twice — once caught by the section-1 supervisor with 146 lines nested inside it, once by
  `/pre-exit` when a correction post was appended below it.
- **Editing this file: anchor on `^## NEXT`, not `## NEXT`.** The string appears 5 times inline in
  backticks and once as the heading; a substring match silently ate ~430 lines during this session's
  `/pre-exit` and was caught only by counting posts before and after.
- Correct citations: `hib_shape_validate_name` is `lib/shape.sh:123–137`, reserved loop `133–136`;
  the `readonly -f` lock is `lib/shape.sh:224–225`. The launcher's create path is `docker run -d`,
  not `docker create`.
