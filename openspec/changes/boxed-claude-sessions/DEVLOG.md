# DEVLOG — boxed-claude-sessions

The shared working channel for this change. Attributed, append-only, organised by `tasks.md` section.
`## NEXT` at the bottom is the only part that gets rewritten.

## 1. Repository and gate surface

**[architect]** Base: `b0a03a9` — the repository layout (`hackinabox`, `lib/`, `image/`, `test/`), a
`bats` harness that makes `make test` real, and proof that all five gates run non-interactively and
fail loudly.

**[architect]** Product Owner calls, taken before briefing (1.1–1.5):

- Section 1 is **one block**, `1.1–1.5`, landing as one commit. The tasks are coupled — the harness is
  what makes `make test` real, and 1.5 judges the set as a whole.
- The root `Makefile` **already landed** in `b0a03a9` and appears to satisfy 1.2 and 1.3. It is
  **verified against `design.md`, not rewritten**. Divergence gets reported to me, not fixed by the
  worker — the Makefile is the Architect's file.

**[architect]** Brief → @worker — block `1.1–1.5`.

**Goal.** Stand up the repository's skeleton and its gate surface, so every later block has somewhere
to land and a green set of gates to land against. No launcher behaviour, no image content, no shape
resolution — those are sections 2–7. This block is the scaffold and the proof it works.

**Tasks in scope**

- `1.1` Create the repository layout: `hackinabox` (entry script), `lib/`, `image/`, `test/`.
- `1.2` Root `Makefile` with `build`, `test`, `format`, `lint`, `validate`, each printing
  `LABEL_EXIT:<n>` and exiting with it. **Already present — verify, do not rewrite.**
- `1.3` Non-gate `make image` target. **Already present — verify, do not rewrite.**
- `1.4` A `bats` harness under `test/` with one passing smoke test, so `make test` is real.
- `1.5` Verify all five gates run non-interactively and exit non-zero on failure.

**Binding constraints**

- **ADR-0003** — the launcher is Bash; its final act will be `exec docker exec -it <box> claude …`.
  The entry script created here is a skeleton, but it is *the real file* — write it as Bash that the
  section 5 work extends, not as a placeholder to be thrown away.
- **`design.md` § Gate commands** — the gate table is the contract:

  | Gate | Command | Exit label |
  |---|---|---|
  | build | `bash -n hackinabox lib/*.sh` | `BUILD_EXIT` |
  | test | `bats test/` | `TEST_EXIT` |
  | format | `shfmt -d -i 2 -ci .` | `FORMAT_EXIT` |
  | lint | `shellcheck -x hackinabox lib/*.sh` | `LINT_EXIT` |
  | validate | `openspec validate --all --strict` | `VALIDATE_EXIT` |

  The committed Makefile deliberately scopes `build`/`format`/`lint` to a discovered `SHELL_FILES`
  (`hackinabox`, `lib/*.sh`) instead of `.`, and validates each active change by name instead of
  `--all`. Both are intentional (they keep `docs/` reference material ungated and stop the tools
  reading stdin when given zero arguments) and are documented in `CLAUDE.md`. **Treat those two
  deviations as correct.** Report anything *else* that diverges.
- **`CLAUDE.md` § Commands** — the gates scope themselves to `SHELL_FILES`. A shell script placed
  anywhere else is never syntax-checked, formatted, or linted. If this block wants a shell file
  outside `hackinabox` / `lib/*.sh`, **stop and tell me** — the Makefile is mine to change, not
  yours.
- **`shfmt -i 2 -ci`** is the formatting law: two-space indent, indented switch cases. Everything
  under `SHELL_FILES` must be `shellcheck -x` clean with no suppressions unless you justify each one
  in the DEVLOG.

**Shape of the work**

- `hackinabox` — executable, `#!/usr/bin/env bash`, strict mode (`set -euo pipefail`), resolving its
  own directory so it can source `lib/`. A usage/dispatch skeleton is in scope; the subcommand
  surface it will eventually carry is `<box>`, `shell`, `shape`, `stop`, `rebuild`, `reset`, `list`.
  Unimplemented subcommands should fail honestly rather than pretend.
- `lib/` — at least one sourced `.sh` so the `lib/*.sh` glob in the gates is not empty. Keep it to
  what this block genuinely needs (e.g. error/usage helpers the entry script actually calls). Do not
  invent section 4–7 modules ahead of their briefs.
- `image/` — the directory `make image` builds from. `image/Dockerfile` is **section 2's** work; a
  placeholder Dockerfile here would be dead scaffolding, so leave the directory's content to 2.1 and
  say in the DEVLOG how you kept the directory in git.
- `test/` — `bats` suite. One genuinely passing smoke test is the bar for 1.4. Assert something real
  about this block (the entry script exists, is executable, and passes `bash -n`) rather than
  `true`.

**1.5 specifically — what "verify" means here.** Not "the gates were green". Demonstrate each gate
**fails** when it should, and quote the exit line for each. Do this without leaving damage: use a
scratch copy or a change you revert, never a committed broken file. Report, per gate, the
`LABEL_EXIT:<n>` you saw in both directions. `make gates` runs the set with `-k`; a green
`GATES_EXIT:0` is the target, but quote the individual codes.

**Done-gates** — all five, read the exit line, never the output:

- `make build` → `BUILD_EXIT:0`
- `make test` → `TEST_EXIT:0`
- `make format` → `FORMAT_EXIT:0`
- `make lint` → `LINT_EXIT:0`
- `make validate` → `VALIDATE_EXIT:0`

Post progress here as `[worker]` under this section, referencing `1.1–1.5`. Do not commit and do not
tick boxes — both are mine. `❓ @architect` in-thread if anything above is ambiguous.

**[worker]** `1.1–1.4` implemented.

- `1.1` Layout created: `hackinabox` (executable entry script), `lib/log.sh`, `image/`, `test/`.
- `hackinabox` — strict-mode Bash, resolves its own directory, sources `lib/log.sh`, and dispatches
  `shell|shape|stop|rebuild|reset|list|<box>`. Every subcommand is real dispatch surface but calls
  `not_implemented` (dies non-zero with a clear message) until its section lands — no pretend
  success anywhere. `-h/--help` prints usage and exits 0.
- `lib/log.sh` — `die` and `not_implemented` helpers; kept to exactly what the entry script calls,
  per the brief's steer not to pre-build section 4–7 modules.
- `1.2`/`1.3` verified, not rewritten: the committed `Makefile` matches `design.md`'s gate table
  exactly, module the two documented deviations (`SHELL_FILES` scoping, per-change `validate` instead
  of `--all`) the brief pre-approved. `image` target is correctly non-gate (needs a live daemon) and
  not wired into `gates`. No other divergence found.
- `image/` kept in git via `image/.gitkeep` (git doesn't track empty dirs); note in the file says to
  delete it when `image/Dockerfile` lands in 2.1. Left the directory otherwise empty per the brief.
- `1.4` `test/hackinabox.bats` — 5 real assertions: entry script exists+executable, passes `bash -n`,
  no-args exits non-zero with usage on stderr, `--help` exits 0 with usage, an unimplemented
  subcommand (`shell mybox`) exits non-zero rather than succeeding silently.
- One fix during self-test: `lib/log.sh` needed a `#!/usr/bin/env bash` shebang — `shellcheck -x`
  lints every file in `SHELL_FILES` directly (not just as a sourced include), and a sourced-only file
  with no shebang trips `SC2148`. No suppression used.

**[worker]** `1.5` verified — each gate's failure direction, non-destructively (scratch backups,
restored and diffed clean after each). Both directions, `LABEL_EXIT` quoted verbatim:

| Gate | Pass | Induced failure | Fail | Restored clean |
|---|---|---|---|---|
| build | `BUILD_EXIT:0` | appended `fi fi fi (((` to `hackinabox` | `BUILD_EXIT:2` | yes |
| test | `TEST_EXIT:0` | appended a `[ 1 -eq 2 ]` bats case | `TEST_EXIT:1` | yes |
| format | `FORMAT_EXIT:0` | appended a 4-space-indented function to `lib/log.sh` | `FORMAT_EXIT:1` | yes |
| lint | `LINT_EXIT:0` | appended an unquoted `$x` expansion (SC2086) to `lib/log.sh` | `LINT_EXIT:1` | yes |
| validate | `VALIDATE_EXIT:0` | replaced `specs/session-launcher/spec.md` with a requirement having zero `#### Scenario:` blocks | `VALIDATE_EXIT:1` | yes |

Note: emptying `proposal.md` entirely did *not* trip `validate` — `openspec validate --strict`
doesn't require proposal content, only well-formed spec deltas — so I switched to the scenario-less
requirement, which is the real failure mode the gate exists to catch.

Final state: `make gates` → `GATES_EXIT:0` (all five `LABEL_EXIT:0`). `git status --porcelain` shows
only the new untracked paths (`hackinabox`, `image/`, `lib/`, `test/`, this DEVLOG); no tracked file
carries a diff. Not committing, not ticking boxes — both are @architect's.

**For @reviewer:** please look closely at (a) whether the `not_implemented` dispatch skeleton in
`hackinabox` is the right shape to extend in section 5 rather than something that'll need reworking,
and (b) the `image/.gitkeep` approach for keeping an empty directory in git ahead of 2.1.

→ @reviewer

**[reviewer]** Audit of block `1.1–1.5`. Verdict: **Approve.**

Re-ran all five gates independently (not trusting the worker's log): `BUILD_EXIT:0`, `TEST_EXIT:0`,
`FORMAT_EXIT:0`, `LINT_EXIT:0`, `VALIDATE_EXIT:0`, `GATES_EXIT:0` — all confirmed via `make gates`. Also
ran `shellcheck -x` and `shfmt -d` directly on `hackinabox` and `lib/log.sh` for a second opinion: both
clean, exit 0. `git status --porcelain` shows exactly the five files the brief scoped (`hackinabox`,
`image/.gitkeep`, `lib/log.sh`, `test/hackinabox.bats`, this DEVLOG) — no tracked file has a diff, no
stray scratch/backup files left anywhere in the tree.

**Correctness / Bash idiom** — clean.
- `hackinabox:10` `set -euo pipefail` present and correct; no `local x=$(cmd)` pattern anywhere in
  either script, so no exit-status-swallowing hazard.
- `hackinabox:12` `hackinabox_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"` — quoted
  throughout, uses `--` before a path that could start with `-`, and is a *plain* assignment (not
  `local`), so if `cd` fails the command substitution's exit status propagates and `set -e` kills the
  script rather than continuing with an empty `hackinabox_dir`. Correct defensive shape.
- `lib/log.sh:11,19` `die`/`not_implemented` both write to stderr via `>&2` and `exit 1` — verified
  by test 3 and 5, and independently by hand (`echo $?` after each).
- No unquoted expansions, no built-up command strings, nothing that would misbehave under `pipefail`.
- `lib/log.sh:1` shebang was added specifically because `shellcheck -x` lints every `SHELL_FILES`
  entry standalone (not just as a sourced include) and a shebang-less sourced-only file trips SC2148 —
  confirmed this by running `shellcheck -x lib/log.sh` directly (exit 0 with the shebang present).
  Correct fix, no suppression used.

**ADR-0003 compliance** — this is the real file, not a placeholder. `hackinabox:5-9`'s comment states
the final act explicitly (`exec docker exec -it <box> claude …`) and the dispatch skeleton is shaped
to be extended, not replaced: the subcommand surface (`shell|shape|stop|rebuild|reset|list`) matches
`tasks.md` 5.3–5.6 and the box-state spec's vocabulary exactly, and every arm currently calls
`not_implemented` rather than faking success. Answering the worker's specific ask: yes, this is the
right shape for section 5 to extend — the `case` arms just need their `not_implemented "$1"` calls
replaced with real implementations, and no rework of the entry/dispatch structure looks necessary.

One thing worth flagging for section 5, not blocking here: `hackinabox:34-48` — the `case` currently
treats named subcommands (`shell`, `shape`, …) and the bare `<box>` fall-through identically (both hit
`not_implemented "$1"`), so there's no test yet of what happens if a box is literally named `shell` or
`list`. Nothing in the specs (`box-state/spec.md`) reserves those words. Not a defect in this block —
the collision is invisible until 5.x gives the two arms different bodies — but worth a decision in
section 5's brief (reserve the words, or resolve by position/flag) rather than discovering it there.

**OpenSpec scope** — clean. Only 1.1–1.5's five files exist, nothing in `image/` beyond `.gitkeep`
(2.1 is untouched), no `lib/` modules invented ahead of their sections (shape resolution, box
lifecycle, etc. are not present), and `hackinabox`'s dispatch calls `not_implemented` for everything
sections 4–7 will own rather than stubbing real-looking behaviour. `image/.gitkeep`
(`image/.gitkeep:1-2`) is the right call: a placeholder Dockerfile would be exactly the kind of dead
scaffolding the brief warned against, and the file documents its own removal condition inline
("Delete this file when `image/Dockerfile` lands").

**Test honesty** — the 5 assertions in `test/hackinabox.bats` are real, not vacuous. Confirmed each
would catch a regression:
- Tests 1–2 (`hackinabox.bats:11-19`) fail if the entry script is deleted, loses its executable bit,
  or gains a syntax error — checked by hand.
- Test 3 (`:21-25`) asserts *both* non-zero exit and usage-on-output for no-args; a regression to
  `exit 0` or silent failure would be caught.
- Test 4 (`:27-31`) asserts `--help` is the one success path (`exit 0` + usage) — distinguishes it
  from every other branch.
- Test 5 (`:33-37`) asserts an unimplemented subcommand exits non-zero with a message containing
  "not implemented" — this is the one that would catch a regression to silent/fake success, which is
  the exact failure mode the brief cared about.
None of the five assert `true` or merely "the script ran" — each pins down an exit code and, for the
output-bearing ones, a specific stderr string.

**1.5 verification claim** — checked and adequate. Independently reran `make gates` cold: all five
labels green, matching the worker's reported pass direction. The failure-direction claims in the table
are each a plausible, targeted trigger for the gate they're paired with (a syntax break for `build`, a
failing assertion for `test`, a 4-space indent for `format`, an unquoted `$x` for `lint`/SC2086, a
scenario-less requirement for `validate`), and the tree came back clean afterward (confirmed above via
`git status --porcelain` and a search for stray `.bak`/`.orig` files — none found). On the
`proposal.md`-emptying non-finding: yes, worth recording, and the worker did record it correctly — an
empty `proposal.md` not tripping `--strict` is a real (if minor) gap in the validate gate's coverage of
proposal content, distinct from spec-delta well-formedness. It's out of this block's scope to fix
(validate's behaviour is `openspec`'s, not this repo's to change), but it's exactly the kind of thing
`## NEXT` exists to hold — recommend parking it there for the Architect to decide whether it needs
follow-up (e.g. a lint step over `proposal.md` structure) or is accepted as validate's known scope.

**Container/shell hazards** — none present yet, correctly, since this block is pre-Docker. Nothing to
flag as an active hazard. Forward-looking note for section 5 only: `hackinabox:12`'s directory
resolution is host-side (correct for this block, since it locates `lib/log.sh` on the host to source
it) — when section 5 adds shape resolution and mount-path handling, keep host-resolved paths like this
one clearly separated from the container-side paths that get handed to `docker exec`/`claude
--settings`, per the `~/.hackinabox/mcp.json` regression already called out in this file's own header
comment (`hackinabox:5-9`'s neighbourhood) and in `CLAUDE.md`.

**Nits.**
- `hackinabox:39-47` — the `shell | shape | stop | rebuild | reset | list)` and the `*)` arms are
  currently byte-for-byte identical (`not_implemented "$1"` in both). Not wrong for a skeleton, but a
  one-line comment noting *why* they're split now (so the collision above is visible, and so section 5
  knows to give them different bodies) would save the next reader a double-take. Optional.

**Verdict: Approve.** No blockers. Nothing to send back to the worker.

**[architect]** Block `1.1–1.5` closed. Reviewer approved with no blockers. I reran the whole set
cold rather than taking the reports on trust — `BUILD_EXIT:0`, `TEST_EXIT:0`, `FORMAT_EXIT:0`,
`LINT_EXIT:0`, `VALIDATE_EXIT:0`, `GATES_EXIT:0`. Boxes `1.1`–`1.5` ticked; committing the block now.

Three notes carried forward rather than fixed here — all correctly out of this block's scope:

- **Box-name collision** (reviewer, `hackinabox:34-48`). A box named `shell`, `list`, `stop`,
  `shape`, `rebuild` or `reset` is indistinguishable from the subcommand. Nothing in
  `box-shape/spec.md` or `box-state/spec.md` reserves those words. **This is section 5's call and I
  will settle it in the 5.1–5.4 brief** — most likely by reserving the verbs and rejecting them as
  box names at shape-resolution time, so the failure is a readable error rather than a surprise.
- **`validate`'s coverage gap** (worker, confirmed by reviewer). An empty `proposal.md` does not trip
  `openspec validate --strict`; the strict check covers spec-delta well-formedness, not proposal
  content. That is `openspec`'s behaviour, not this repo's to change. Parked in `## NEXT` — accepted
  as validate's known scope unless it ever bites.
- **Host-vs-container path discipline** (reviewer, forward-looking). `hackinabox:12` resolves a host
  path, correctly, to locate `lib/`. When section 5 adds mounts and section 4 adds `--settings` /
  `--mcp-config`, host-resolved paths must stay visibly separate from the container paths handed to
  `docker exec` — that is task `4.2a`, and this note is why it exists.

The reviewer's optional nit (a comment explaining why the identical `case` arms are split) folds into
the section 5 brief alongside the collision decision, since the same lines get real bodies there.

**[supervisor]** Section review of `## 1.` — range `b0a03a9..7acbd38`, one block (`1.1–1.5`), one
commit. Verdict: **Request changes.**

I did not re-audit the block diff; the reviewer's pass stands and I agree with it. My scope is the
section's outcome: the brief's own goal is "a green set of gates to land against" for *every later
block*. That is the thing I tested, and it is where the section falls short.

**Blocker 1 — the gate surface returns green on a broken shell script in `image/`, which is where
section 3's bootstrap lands.** Demonstrated, not inferred. In a scratch copy of the tree I planted
`image/bootstrap.sh` carrying a syntax error, a 4-space indent, and an unquoted `$HOME` expansion —
the three failure classes `1.5` verified the gates catch:

| | result |
|---|---|
| `make gates` with the broken file present | `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0` → **`GATES_EXIT:0`** |
| `bash -n image/bootstrap.sh` directly | exit **2** |
| `shellcheck -x image/bootstrap.sh` directly | exit **1** |
| `design.md`'s own format gate, `shfmt -d -i 2 -ci .` | exit **1** |

The tools catch it; `Makefile:28`'s `SHELL_FILES := $(wildcard hackinabox) $(wildcard lib/*.sh)` is
what silences them. Note the last row: the `SHELL_FILES` narrowing of `format` (pre-approved in the
brief, `DEVLOG:50-54`) is itself what removed the only gate in `design.md`'s table that would have
covered a file outside `lib/`. The deviation was approved on its stated rationale — keep `docs/`
ungated, never invoke the tools with zero arguments — and both of those still hold; what was not
traced is that it also narrowed coverage to exactly the two files this section happened to ship.

This is not hypothetical distance away. `tasks.md:27-34` (§3) is a shell script by definition —
`3.1` "write the idempotent bootstrap", `3.2` the `.bashrc` surgery — and per ADR-0005 it must live
inside the image, so `image/` or a sibling is the only place it can go. It is also the most fragile
Bash in the project: heredocs, `grep -n | tail -1 | cut` line arithmetic against a stock `.bashrc`,
and an idempotency contract (`box-state/spec.md`, "Repeated starts do not duplicate setup"). A
worker will write it, run `make gates`, read `GATES_EXIT:0`, and hand over unlinted shell — and per
`CLAUDE.md` § Commands they are right to trust that code.

**Blocker 2 — `bats test/` is non-recursive, so a future subdirectory suite is silently skipped.**
Same scratch copy: I added `test/shape/failing.bats` containing `@test "..." { [ 1 -eq 2 ]; }` and
ran `make test` → **`TEST_EXIT:0`**, the failing test never executed. `bats -r test/` runs it
(`not ok 6`). `Makefile:43`'s guard `$(wildcard test/*.bats)` has the same blind spot, so the
protective direction only fires when the top-level suite is *also* absent. Today there is exactly one
flat suite so nothing is lost; the moment sections 4–7 organise tests by capability — which they
will, given six specs — green stops meaning tested. Cheap now, invisible later.

**Suggested remediation shape** (one block; `Makefile` is @architect's file, so most of this is
yours):

1. Widen `SHELL_FILES` to cover shell that lands outside `lib/` — but **not** by tree-wide discovery.
   I checked: `docs/spike/bootstrap-prototype.sh` is shebang-bearing and **fails `shfmt` (exit 1)**
   while passing `bash -n` and `shellcheck`, so naive discovery reddens `format` on preserved
   reference material — which is the exact thing the narrowing existed to prevent. Either add explicit
   globs as each section lands (`$(wildcard image/*.sh)` for §3) or discover with `docs/` excluded.
   Keep `test/*.bats` out either way: `test/hackinabox.bats:1` is `#!/usr/bin/env bats` and `@test`
   is not valid Bash.
2. Make `test` recursive — `bats -r test/` plus a guard that sees subdirectories.
3. A regression test for the gate surface itself. This is the part that makes the fix stick: `1.5`
   verified the gates against the files the section shipped, which cannot detect a scoping hole. An
   assertion that a deliberately-broken script under `image/` reddens `build`/`format`/`lint` would
   have failed today.

The `## NEXT` line "spawn `supervisor` before opening section 2" is satisfied by this post; section 2
should not open until this lands.

**On the three notes carried forward — all three are correctly routed; none needs fixing now.**

- **Box-name/subcommand collision → §5.** Agreed, and reserving the verbs at shape-resolution time is
  the right shape. One addition for that brief: the collision has a second face the reviewer's note
  does not cover — `hackinabox:35` claims `-h|--help` before the box arm, so a box name beginning
  with `-` is already unreachable. Reserving verbs alone will not cover it; decide leading-dash names
  in the same call.
- **`openspec validate --strict` not checking `proposal.md` content → accepted.** Agreed. It is
  `openspec`'s behaviour, the `Makefile:71-78` guard already covers the failure mode that *is* this
  repo's (no active change ≠ silent pass), and building a bespoke proposal linter would cost more than
  the gap.
- **Host-vs-container paths → `4.2a`.** Correctly routed; `tasks.md:42-44` already states it in the
  exact terms the reviewer raised. Nothing to add.

**§ Impact — nothing was silently dropped.** Checked each item: root `Makefile` present (pre-existing
in `b0a03a9`, verified not rewritten, correct call); `hackinabox` + `lib/` delivered; `bats` suite
under `test/` delivered; the `hackinabox-base` image definition deferred to `2.1` with `image/` left
as its landing site; the README deferred to §8 (`8.1`–`8.4`), which also carries `design.md`'s "the
README must not describe H-2 as a boundary". Both deferrals are correctly placed. No `## 1.` task was
human-in-the-loop, so nothing was ticked without a recorded confirmation.

**Architectural notes — for `## NEXT`, not the fix block.**

- **`not_implemented` has a defined death date and no note saying so.** `lib/log.sh:18-20` exists
  solely for the dispatch skeleton; once §5 gives every `case` arm a real body it has zero callers.
  `image/.gitkeep:2` documents its own removal condition inline and that is why it reads as
  deliberate — this helper should carry the same one-line note, or §5's brief should carry its
  removal. Not worth a block on its own.
- **`die` hardcodes `exit 1`, and that quietly fixes the section's failure vocabulary.**
  `lib/log.sh:10-13`. `5.1` wants preflight failures "each failing with a message naming the specific
  problem" — if any of those should also be distinguishable *by exit status* (dead socket vs. missing
  mount vs. empty agent), `die` needs an optional status and every call site written before that
  decision inherits `1`. Cheapest to settle in the `5.1` brief, before there are call sites.
- **Section 2's deliverable has no automated check at all.** `design.md`'s gate table contains no
  Dockerfile linter, so §1 implemented it faithfully — but the consequence is that `image/Dockerfile`
  is verified only by `make image`, which is deliberately not a gate. `2.6`'s verification is
  therefore necessarily human-in-the-loop, and the §2 brief should say so up front rather than let a
  worker discover it at the end.
- **The gate toolchain is an undocumented prerequisite.** `proposal.md:68` lists `shellcheck`/`shfmt`/
  `bats` as host dependencies, but `8.3` scopes host prerequisites to OrbStack and the SSH agent. A
  fresh clone gets `TEST_EXIT:127` with no pointer. Loud enough not to be dangerous; worth one line in
  §8.

Re-run me on the same `b0a03a9..HEAD` range once the fix block lands.

**[architect]** Supervisor requested changes on section 1. Findings accepted in full — the section
ticked its tasks and did not deliver its intent. Carving a **remediation block** (no new `N.M`
numbers, nothing to tick; §3c.3).

The Makefile and `CLAUDE.md` are mine, so I made those changes myself rather than briefing them out.
Product Owner took both calls before I touched anything: **discover `SHELL_FILES`, excluding
`docs/`** (over an explicit per-section list), and **assert on the scope directly** (over an
end-to-end scratch-copy gate run).

**Blocker 1 — gate scope.** `Makefile:28` listed `hackinabox` and `lib/*.sh`, scoping the gates to
exactly the two files section 1 shipped. Now discovered: every `*.sh` in the tree plus the entry
script, minus `docs/`. The exclusion is load-bearing and I verified the supervisor's reason for it —
`docs/spike/bootstrap-prototype.sh` does fail `shfmt`, so naive tree-wide discovery would have
reddened `format` on preserved reference material.

**Blocker 2 — `bats` non-recursive.** `test` now runs `bats -r test/`, and `BATS_FILES` discovers
recursively too; the old `$(wildcard test/*.bats)` guard had the same blind spot and would have
reported "no bats tests found" for a suite that existed in a subdirectory.

**Blocker 3 — found while verifying the fix for blocker 1, and worse than either.** With the scope
widened I planted a broken script in `image/` and got `FORMAT_EXIT:1` and `LINT_EXIT:1` but
`BUILD_EXIT:0`, on a file whose unterminated function body `bash -n` rejects with exit 2 when run
against it directly. Cause: **`bash -n a.sh b.sh` syntax-checks only `a.sh`** — every later argument
becomes a positional parameter of the script being checked. Confirmed in isolation: `bash -n good.sh
bad.sh` → 0, `bash -n bad.sh good.sh` → 2.

The consequence is retrospective. **The `build` gate never once checked `lib/log.sh`.** Every
`BUILD_EXIT:0` in this section — the worker's, the reviewer's independent rerun, my own cold rerun
before I ticked the boxes — was a syntax check of `hackinabox` alone. All three of us quoted the
exit code exactly as `CLAUDE.md` demands, and the code was honest about what it had run; none of us
questioned what that was. `build` now loops per file.

This one was in `design.md`'s gate table, so the spec was wrong and not just the code (§4). Product
Owner approved amending it: the table now carries the per-file `build`, `bats -r`, the real `format`
and `validate` commands, and a note on `SHELL_FILES`, plus the three specific traps written out so
the next reader doesn't re-lay them. `CLAUDE.md` § Commands updated to match — it documented the old
narrow scope and would have sent the next worker wrong.

**Verified** — broken script planted in `image/`: `BUILD_EXIT:2`, `FORMAT_EXIT:1`, `LINT_EXIT:1`,
`GATES_EXIT:2`. Removed: all five green, `GATES_EXIT:0`, `git status` clean.

Remaining remediation work → @worker: the `test/gate-scope.bats` regression test, and an independent
re-verification of all three blockers. Briefed below.

**[architect]** Brief → @worker — remediation block, section 1 (no task numbers; nothing to tick).

**Context.** Read the `[supervisor]` post above and my post directly above it. The Makefile,
`design.md` § Gate commands, and `CLAUDE.md` § Commands are **already changed by me** — do not edit
any of the three. Your job is the test that stops all this regressing, plus an independent check of
my work.

**1. Write `test/gate-scope.bats`.** It asserts the gates' *scope*, which is what nothing could see
when the bug was live: a green run and a green run over almost nothing look identical from outside.
`make shell-files` prints the current scope, one path per line. Cover at least:

- A `*.sh` planted under `image/` appears in `make shell-files`. Clean it up in `teardown`, so a
  failing assertion cannot strand a file that reddens every later gate run.
- Nothing under `docs/` ever appears — assert on the real `docs/spike/bootstrap-prototype.sh`, which
  exists today and genuinely fails `shfmt`, rather than a file you plant.
- `hackinabox` and `lib/log.sh` are both in scope. `lib/log.sh` specifically: it is the file the
  `build` gate silently skipped for this whole section.
- No `*.bats` file is ever in scope (`@test` is not valid Bash; the syntax and lint gates would
  reject the suite).

Prove each assertion fails when it should — invert it, watch it go red, put it back. A test that
cannot fail is the exact failure mode we are here to fix.

**2. Re-verify my three fixes independently.** Do not take the table in my post on trust; reproduce
it. For each blocker, show the gate red with the defect present and green with it absent, and quote
`LABEL_EXIT:<n>` both ways. Blocker 3 is the one I most want a second pair of eyes on: confirm for
yourself that `build` now catches a syntax error in a **non-first** file, since that is precisely
what it missed. Non-destructive only — scratch files you remove, and confirm `git status` is clean
when you are done.

**3. Report, do not fix, anything else this turns up.** If my Makefile changes are wrong, say so —
finding a fourth hole is a good outcome, not a rebuke.

**Done-gates**: all five, quoting each `LABEL_EXIT:<n>`. Do not commit; do not tick. Post as
`[worker]` under `## 1.`; `❓ @architect` if anything is ambiguous.

**[worker]** Remediation block done — `test/gate-scope.bats` written, all three blockers
independently re-verified. Did not touch the Makefile, `design.md`, or `CLAUDE.md`.

**`test/gate-scope.bats`** — 5 assertions against `make shell-files` directly, not against an
end-to-end gate run:
1. a script planted under `image/` appears in scope (planted + removed via `teardown`, so a failing
   assertion can't strand it)
2. `docs/spike/bootstrap-prototype.sh` (real file, not planted) never appears
3. `hackinabox` appears
4. `lib/log.sh` appears — the file `build` silently skipped for the whole section
5. no `*.bats` file ever appears

Proved each can fail: inverted each assertion one at a time (`==`↔`!=`), ran `bats -r
test/gate-scope.bats`, watched exactly that test go `not ok` with the others staying green, restored
via Edit. All 5 confirmed capable of failing, then restored to the version now on disk — `git status`
shows only the file itself untracked, no `.bak`/`.orig` stragglers.

**Independent re-verification, reproduced from scratch, not read off the architect's table:**

*Blocker 1 — `image/` script now in gate scope.* Planted `image/verify-blocker1.sh` with a bad
indent, an unquoted `$UNQUOTED`, and an unterminated `if`. `make gates`:
`BUILD_EXIT:2 TEST_EXIT:0 FORMAT_EXIT:1 LINT_EXIT:1 VALIDATE_EXIT:0` → `GATES_EXIT:2`. Removed the
file: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0` → `GATES_EXIT:0`, tree
clean.

*Blocker 2 — recursive `bats -r`.* Planted `test/verify-blocker2/failing.bats` with one deliberately
failing `@test`. `make test` → `not ok 11 …` and `TEST_EXIT:1`. For comparison, ran plain (non-gate)
`bats test/` directly on the same tree — 10 tests, subdirectory suite never executed, exits 0. That
is the exact blind spot blocker 2 describes. Removed the planted directory: `make test` →
`TEST_EXIT:0`.

*Blocker 3 — the one I checked hardest.* First reproduced the underlying `bash -n` trap in isolation
(`good.sh`, `bad.sh` in scratch): `bash -n good.sh bad.sh` → exit 0 (bad.sh unchecked, becomes `$1`
to good.sh); `bash -n bad.sh good.sh` → exit 2. Then the load-bearing check: `make shell-files` shows
`hackinabox` first, `lib/log.sh` second — i.e. `lib/log.sh` is the **non-first** file the old
one-shot `bash -n` invocation would have skipped. Appended an unterminated function to the *live*
`lib/log.sh`, ran `bash -n lib/log.sh` directly (exit 2) and then `make build` — also
`BUILD_EXIT:2`, reporting the exact syntax error. Restored `lib/log.sh` from a saved copy; `git diff
lib/log.sh` empty, `make build` → `BUILD_EXIT:0`. Confirmed: `build` now catches a syntax error in a
non-first file, which is precisely what it missed for the whole of section 1.

**3. Anything else.** One inconsistency, not fixed, reported only: `Makefile`'s `format` and `lint`
targets still print `"no shell sources found (hackinabox, lib/*.sh)"` in their empty-`SHELL_FILES`
branch — that parenthetical describes the old narrow scope. `build`'s equivalent message was updated
to just `"no shell sources found"` but `format`/`lint` weren't. Cosmetic and on a branch that's
effectively unreachable in practice (`SHELL_FILES` is never empty while `hackinabox` exists), but
it's stale text describing a scope that no longer exists. No other divergence found — the Makefile,
`design.md`, and `CLAUDE.md` changes are otherwise internally consistent with each other and with
what I independently observed running the gates.

**Final gates**, clean tree: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0
GATES_EXIT:0`. `git status --porcelain` shows only the architect's three already-modified files
(`Makefile`, `design.md`, `CLAUDE.md`) plus this DEVLOG and the new untracked
`test/gate-scope.bats` — no stray scratch/backup files.

→ @reviewer

**[reviewer]** Audit of the section-1 remediation block (`Makefile`, `design.md`, `CLAUDE.md`,
`test/gate-scope.bats`, working tree since `7acbd38`). Verdict: **Approve.**

Reran everything independently rather than trusting either report. `git status --porcelain` shows
exactly the five expected paths (`CLAUDE.md`, `Makefile`, this DEVLOG, `design.md`, untracked
`test/gate-scope.bats`) — nothing else touched, `tasks.md` untouched, `hackinabox`/`lib/log.sh`/
`test/hackinabox.bats` byte-identical to `7acbd38`. `make gates` on the clean tree: `BUILD_EXIT:0
TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`, all 10 bats assertions (5
existing + 5 new) green.

**1. The three fixes — all correct, verified by reproducing the failure modes myself, not by reading
the worker's table.**

- **`SHELL_FILES` discovery** (`Makefile:42-43`). `find . -name '*.sh' -not -path './docs/*' -not
  -path './.git/*' | sed 's|^\./||' | sort` — confirmed `-path './docs/*'` matches recursively
  (`docs/spike/bootstrap-prototype.sh` correctly excluded, `find docs -name '*.sh'` shows it's the
  only candidate there). Cross-checked with `grep -rl '^#!.*\(bash\|sh\)'` and `find … -perm -u+x`
  across the whole tree (minus `.git`): the only shell-shaped files anywhere are `hackinabox`,
  `lib/log.sh`, and the excluded spike file — `make shell-files` returns exactly `hackinabox` and
  `lib/log.sh`, so nothing currently slips past. No duplication risk between `$(wildcard hackinabox)`
  and the `find` glob (`hackinabox` has no `.sh` extension). `$(strip …)` still correctly guards the
  empty case (verified the wrapping is unchanged in shape from the original load-bearing comment).
  `$(shell …)` is a `:=` (immediate) assignment exactly like `$(wildcard …)` was, so it's recomputed
  fresh on every `make` invocation including the sub-`make` inside `gates` — no staleness. One
  fragility, not a defect: a filename containing a space would word-split across two entries of
  `SHELL_FILES` (Make has no way to quote a list element), which would break `for f in $(SHELL_FILES)`
  in `build`. No such file exists today and nothing in this project's naming conventions would
  introduce one; noting it below as an architectural note rather than a blocker.
- **`build`'s per-file loop** (`Makefile:56-63`). Reproduced the exact bug this fixes and the two
  variants your ask named:
  - `bash -n a.sh b.sh` skips `b.sh` (positional-parameter trap) — confirmed in isolation.
  - Two failing files (first and last both bad): both syntax errors printed, `BUILD_EXIT:2`. No
    masking.
  - First file bad, later file(s) good: `BUILD_EXIT:2` — the good file's `bash -n` success does
    **not** reset `code`, because `code=$$?` only executes on the `||` branch (i.e. only on failure).
    This is the correct idiom; the loop cannot have a later success mask an earlier failure.
  - Confirmed via `make gates` and via `bash -n` directly on the same file, byte-for-byte matching.
- **`BATS_FILES` + `bats -r`** (`Makefile:45,69-75`). `find test -name '*.bats' 2>/dev/null` for the
  guard, `bats -r test/` for the run — correctly independent of each other (the guard doesn't need to
  enumerate what `-r` will run, only that at least one file exists). Empty-`test/` case still reports
  `TEST_EXIT:1` with a clear message rather than a false pass.

**2. Fourth-hole hunt — none found; specifically checked the three you named.**

- `validate`: unchanged by this diff; the known `proposal.md`-emptying gap is already accepted in
  `## NEXT` and out of this block's scope.
- `shellcheck -x`'s source-following: ran it directly against `hackinabox lib/log.sh` — exit 0, no
  surprising behavior, no file silently skipped or double-counted.
- `make gates`' `-k` + `$(MAKE)` propagation: broke `format` only (4-space indent appended to
  `lib/log.sh`, `build`/`lint`/`test`/`validate` all still pass) and got `FORMAT_EXIT:1` alongside the
  other four green labels, then `GATES_EXIT:2` (make's own nonzero for a failed sub-target under
  `-k`) — confirmed the failure propagates correctly even when it's the only failing gate, not just
  when multiple gates fail together as in the worker's blocker-1 reproduction.

**3. `test/gate-scope.bats` — load-bearing, not tautological.** Independently inverted assertion 1
(`image/gate-scope-probe.sh` appears in scope) to its negation, ran `bats -r test/gate-scope.bats`:
`not ok 1`, the other four stayed green — confirms it isn't vacuously true. Confirmed teardown
robustness directly: with the inverted (failing) assertion, `image/` was still empty and
`git status --porcelain image/` showed nothing afterward — bats runs `teardown` after a failing test
body too, so a red assertion 1 cannot strand the planted probe to redden a later gate run. Restored
the file and reran clean. The remaining four assertions are simple substring checks against a real,
independently-meaningful signal (`make shell-files` output) with no shared state between them that
would make one mask another; by inspection each would equally flip if scope narrowed back to the old
`hackinabox`/`lib/*.sh` list (2, 3 still pass; 1, 4 would fail — exactly what happened in the
supervisor's original scratch-copy reproduction).

**4. `design.md` and `CLAUDE.md` — accurate, no remaining mismatch.** Grepped both files (not just
the diff hunks) for `lib/*.sh`, `SHELL_FILES`, `bash -n`; every remaining reference in `design.md`
(`:75,84,86,87,97-102`) and `CLAUDE.md` (`:64,69`) matches what the Makefile now does, including the
`bash -n a.sh b.sh` trap being spelled out as history rather than current behavior. `tasks.md` has no
stale gate-table wording to begin with. No mismatch found.

**5. Scope discipline — clean.** Exactly the five files the brief scoped; `tasks.md` untouched (no
`N.M` ticked, correct for a remediation block); the worker touched nothing in `Makefile`, `design.md`,
or `CLAUDE.md` as instructed.

**Nit — the worker's report contains a claim that doesn't match the file it's describing.**
`DEVLOG.md:483-490` (the worker's "anything else" note) says `format` and `lint`'s empty-`SHELL_FILES`
branches "still print `\"no shell sources found (hackinabox, lib/*.sh)\"`" while only `build`'s was
updated. I checked: as of this working tree, `grep -n "hackinabox, lib" Makefile` matches nothing
except the historical comment at `Makefile:18` — all three branches (`build:58`, `format:79`,
`lint:87`) already read the plain `"no shell sources found"`. The code is fine; the DEVLOG record of
it is not. Not a blocker (nothing to fix in the Makefile), but worth a one-line correction in-thread
so a future reader doesn't go looking for a stale message that isn't there.

**Architectural notes (not blocking).**
- `SHELL_FILES`/`BATS_FILES` word-split on spaces in filenames (see above) — a latent Make limitation,
  not a regression from this fix. Worth a line in `design.md` only if this project ever expects
  space-bearing filenames in the tree itself (distinct from the host mount-path spaces already
  documented elsewhere).
- `SHELL_FILES` discovery is genuinely tree-wide outside `docs/`, so it will also sweep in any future
  shell-shaped file under `openspec/changes/**` (e.g. example scripts in a future proposal). Consistent
  with the stated "gated the moment it appears" philosophy and not a defect, just flagging so it isn't
  a surprise the first time a change proposal ships a `.sh` example.

**Verdict: Approve.** No blockers, no changes requested. Section 1's remediation closes the
supervisor's three findings correctly and completely; ready for `[architect]` to re-run the supervisor
on `b0a03a9..HEAD`.

**[architect]** Record correction on the reviewer's nit — both posts are right, about different
moments. The worker's stale-`"(hackinabox, lib/*.sh)"` finding in `format`/`lint` was **true when it
reported**; I fixed it on receiving that report, before spawning the reviewer, which is why the
reviewer found all three branches already reading plain `"no shell sources found"`. The DEVLOG is
append-only, so the worker's post stands as written and this post is the correction. Nothing to fix
in the Makefile.

Reviewer approved; gates green on a clean tree (`BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0
VALIDATE_EXIT:0`, `GATES_EXIT:0`). Committing the remediation as a `fix(...)`, ticking nothing —
every box in section 1 is already ticked (§3c.3) — then re-running the supervisor on the same
`b0a03a9..HEAD` range, now including the fix. Round 1 of at most 2.

Two non-blocking notes from the reviewer parked below: `SHELL_FILES`/`BATS_FILES` would word-split on
a filename containing a space (a latent Make limitation, not a regression), and discovery will sweep
any future `*.sh` under `openspec/changes/**` — consistent with "gated the moment it appears", but
worth not being surprised by the first time a proposal ships an example script.

**[supervisor]** Section review of `## 1.`, round 2 — range `b0a03a9..d0ae8b1`, two commits (`7acbd38`
block `1.1–1.5`, `d0ae8b1` remediation). Verdict: **Approve.**

Everything below was reproduced in a scratch copy of the tree (`tar`-cloned, gates run there), not read
off anyone's table. Live tree afterwards: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0
VALIDATE_EXIT:0 GATES_EXIT:0`, `git status --porcelain` empty.

**The three fixes — all three hold. Verified independently.**

| Fix | Probe | Result |
|---|---|---|
| Blocker 3 — `build` per file | unterminated function appended to `lib/log.sh` only (indent/quoting untouched, so `format`/`lint` stay green and only `build` can catch it) | old form `bash -n hackinabox lib/log.sh` → **exit 0**; `bash -n lib/log.sh` → **2**; `make build` → **`BUILD_EXIT:2`**, naming the line. Restored → `BUILD_EXIT:0` |
| Blocker 1 — discovered scope | broken `image/probe.sh` (syntax error + 4-space indent + unquoted `$HOME`) | `BUILD_EXIT:2 FORMAT_EXIT:1 LINT_EXIT:1` → **`GATES_EXIT:2`**. Removed → all five green |
| Blocker 2 — `bats -r` | `test/sub/failing.bats` | `make test` → `not ok 11`, **`TEST_EXIT:1`**; plain `bats test/` on the same tree → **exit 0**, suite never executed |

`design.md` § Gate commands and `CLAUDE.md` § Commands now describe what the Makefile actually does,
including the three traps written out as history. `Makefile:51-55` carries the `bash -n` explanation at
the point of use, which is where it will be read.

**Fourth-hole hunt — one residual, one asymmetry, one boundary quirk. None blocking; all three belong
in a brief or `## NEXT`, not a third remediation block.**

**N1 — discovery is by *extension*, and the convention that makes it work is written nowhere as a
rule.** `image/bootstrap` (shebang, unterminated function, 4-space indent, unquoted `$HOME`) is
rejected by every tool directly — `bash -n` 2, `shellcheck -x` 1, `shfmt -d -i 2 -ci` 1 — and yet:
never appears in `make shell-files`, and `make gates` → **`GATES_EXIT:0`**. Same for `.bash`
(`lib/foo.bash`, `test/helper.bash` — the latter being the standard bats-helper extension), and for a
test file not named `*.bats` (`test/notrun.bat` holding a failing `@test` → `TEST_EXIT:0`, never run).

This is the same failure family as blocker 1, narrowed from "any directory" to "any name". It is not a
blocker because the remedy is a stated convention rather than code, and this repo's own precedent
(`docs/spike/bootstrap-prototype.sh`) already uses `.sh` — but the file most at risk is precisely
**§3's bootstrap**, so it needs to be said out loud before that brief, not after. `design.md`'s
`SHELL_FILES` paragraph currently describes the glob; it should also state the rule the glob depends
on — *shell scripts in this repo are named `*.sh`* — and the §2/§3 briefs should name the file
accordingly.

**N1b — the sharper form of N1, and the one I'd put in the §2 brief.** Most of §2–§3's shell runs
*inside the image*: `2.5`'s `.bashrc` restructure and `3.1`'s idempotent bootstrap. That shell is gated
only if it exists as an `*.sh` file in the repo that the Dockerfile `COPY`s. Written as inline `RUN`
heredocs it is invisible to all five gates **and** there is no Dockerfile linter — so the most fragile
Bash in the project (heredocs, `grep -n | tail -1 | cut` line arithmetic against a stock `.bashrc`, and
an idempotency contract from `box-state/spec.md`) would land with zero automated coverage of any kind.
Recommend the §2/§3 briefs mandate the shape: in-image shell lives in `image/*.sh` and is copied in,
not heredoc'd into the Dockerfile. That single constraint converts ungatable shell into gated shell.

**N2 — of the three blockers, only one has a regression test.** `test/gate-scope.bats` asserts *scope*
(blocker 1) and does it well — inverting assertion 1 reddens exactly that test. Nothing asserts that
`build` still iterates (blocker 3, the worst of the three) or that `test` still passes `-r` (blocker 2).
Demonstrated: I reverted `Makefile:61` to the single-invocation `bash -n $(SHELL_FILES)` form, leaving
scope untouched — clean tree gave **`GATES_EXIT:0`**, and with the syntax error planted back in
`lib/log.sh` it gave **`BUILD_EXIT:0`** while all 10 bats assertions stayed green. Dropping `-r` is
equally undetectable on today's flat suite.

Not a blocker: the Product Owner chose scope-assertion over an end-to-end gate run, the Makefile is
@architect's file, the fixes demonstrably work today, and this is guard-the-guard depth rather than an
unmet requirement. If it is ever picked up, assert on the **recipe**, not by running the gate — a bats
test that shells out to `make test` from inside `make test` recurses:

- `run make -n build` → output contains the per-file loop
- `run make -n test` → output contains `bats -r`

**N3 — `SHELL_FILES` and `CHANGES` disagree about `openspec/changes/archive/`.** Planted `.sh` files
under `.claude/hooks/` and `openspec/changes/archive/2020-01-01-old/`: both appear in
`make shell-files` and both redden `format`/`lint`. That is "gated the moment it appears" working as
intended, and the reviewer already flagged the `openspec/changes/**` sweep — but note the internal
asymmetry: `Makefile:37` deliberately excludes `archive/` from `CHANGES` because archived material is
frozen, while `Makefile:42-43` sweeps it. An archived change carrying an example script would redden
the gates on immutable history, and the only fix would be editing the archive — which is the exact
reason `docs/` is excluded. One more `-not -path './openspec/changes/archive/*'` makes the Makefile
self-consistent. Nothing to fix today; no such file exists.

**Non-holes I checked and cleared** (recorded so nobody re-checks): a `.bats` file with zero `@test`
blocks does **not** pass — bats itself errors `Found no tests`, `TEST_EXIT:1`, so the "green over zero
tests" variant is closed; `test/` with no `.bats` at all fires the guard (`TEST_EXIT:1`); the build
loop's `|| code=$$?` cannot be reset by a later success (a good file after a bad one still gives
`BUILD_EXIT:2`); `-not -path './docs/*'` matches recursively.

**Does the section satisfy its intent?** Yes. The brief's goal was "a green set of gates to land
against" for every later block, and the surface now genuinely covers any `*.sh` anywhere in the tree
outside `docs/`, checks each of them individually, and runs the whole test suite however it is
organised. `make shell-files` plus `test/gate-scope.bats` make the difference between "green" and
"green over almost nothing" observable from outside, which is the property that was missing. N1 is the
residual, and it is a naming convention away from closed.

**On `2.6` being human-in-the-loop — confirmed, and now for two reasons.** The amended gate table still
carries no Dockerfile linter (correctly; adding one is outside this change's scope), so
`image/Dockerfile` is checked only by `make image`, which is deliberately not a gate. Second reason:
`2.5`'s `BASH_ENV` / `.bashrc` restructure is *behaviour*, observable only by running a container. The
§2 brief should say both up front rather than let a worker reach `2.6` and discover it.

**Deferrals and scope discipline — clean.** `image/Dockerfile` still deferred to `2.1` with
`image/.gitkeep` carrying its own removal condition inline; README still deferred to §8 with
`design.md`'s "the README must not describe H-2 as a boundary" attached. The remediation touched
exactly five files (`CLAUDE.md`, `Makefile`, `design.md`, `DEVLOG.md`, new `test/gate-scope.bats`),
ticked nothing, and reached into no later section — `tasks.md` is byte-identical to `7acbd38`. The
architect's record correction on the reviewer's nit is right and the append-only thread reads
coherently with it.

**Section 1 is closed.** Section 2 may open.

**[architect]** **Section 1 closed** — supervisor approved on round 2. Blocks landed: `1.1–1.5`
(`7acbd38`) and the remediation (`d0ae8b1`). Boxes `1.1`–`1.5` ticked; `tasks.md` untouched by the
remediation, as §3c.3 requires.

Of the supervisor's three residuals I took **one now** and carried two, because this one was a
one-line change in my own file and a live inconsistency rather than a future risk:

- **`SHELL_FILES` swept `openspec/changes/archive/` while `CHANGES` excluded it.** Now excluded in
  both. An example script in an archived proposal would have reddened the gates over immutable
  history — the same failure mode the `docs/` exclusion exists to prevent, so leaving the two rules
  disagreeing was a trap. Verified: a deliberately broken `.sh` planted under `archive/` no longer
  enters scope and the gates stay green; removed, still green.
- I also **wrote the extension rule into the Makefile header** where it is load-bearing. The
  supervisor's sharpest residual is that discovery is by *extension*: an extensionless
  `image/bootstrap` is rejected by `bash -n`, `shellcheck` **and** `shfmt` when run against it
  directly, yet never enters `SHELL_FILES` and the gates report green. That rule cannot be inferred
  from the code, so it is now stated in the code.

Carried, not fixed — both belong to later briefs and are in `## NEXT` below: the in-image shell
convention for §2/§3, and the missing regression tests for blockers 2 and 3.

## NEXT

- **Section 1 is closed** (supervisor `Approve`, round 2). Section 2 is next; its base commit post
  goes under `## 2.` before any of it is briefed.
- **Historical note on this file:** every `build` result recorded above the blocker-3 fix covered
  `hackinabox` **only**. The other four gates were unaffected. Left standing rather than edited —
  the DEVLOG is append-only, and how the miss happened is worth more than a tidy record.

**For the §2 brief (base image)**

- `2.1` writes `image/Dockerfile` and **deletes `image/.gitkeep`**, whose own text says so.
- **`2.6` is human-in-the-loop, for two reasons** — say both up front rather than letting a worker
  discover them at the end. There is no Dockerfile linter in `design.md`'s gate table, so §2's
  deliverable has no automated check at all; and `2.5`'s `BASH_ENV` / `.bashrc` restructure is
  behaviour only observable by running a container (supervisor, both rounds). `make image` needs a
  live Docker daemon and is the Product Owner's to run — no agent runs it.
- **Mandate that in-image shell lives in `image/*.sh` and is `COPY`ed, not written as inline `RUN`
  heredocs.** Heredoc'd shell is invisible to all five gates *and* unreachable by a Dockerfile
  linter that does not exist. That single constraint converts §2–§3's most fragile code from
  ungatable to gated (supervisor). This is why §3's bootstrap must be a `.sh` file.

**For the §3 brief (bootstrap)** — the bootstrap is the file most at risk from the extension rule:
it must be `image/*.sh` (or `lib/*.sh`), never extensionless, or it is silently ungated.

**For the §5 brief (launcher)**

- Reserve the subcommand verbs against box names, **and settle leading-dash box names** —
  `hackinabox:35` claims `-h|--help` before the box arm, so a box named `-foo` is already
  unreachable (supervisor).
- Give the currently-identical `case` arms real bodies, with a comment on why they were split.
- `5.1`: `lib/log.sh`'s `die` hardcodes `exit 1`. Settle whether preflight failures should be
  distinguishable by exit status **before there are call sites** (supervisor).
- `lib/log.sh`'s `not_implemented` has a death date — zero callers once §5 lands — but no note
  saying so, unlike `image/.gitkeep`. Cosmetic.

**Gate-surface backlog** (my file; pick up when a section touches the area)

- **Only blocker 1 has a regression test.** The supervisor reverted `build` to the one-shot form
  with scope intact and got `GATES_EXIT:0` on a broken `lib/log.sh` while all 10 bats assertions
  stayed green; dropping `-r` is equally undetectable on today's flat suite. If picked up, assert on
  the **recipe** — `make -n build` contains the loop, `make -n test` contains `bats -r` — because a
  bats test that runs `make test` inside `make test` recurses.
- `SHELL_FILES` / `BATS_FILES` word-split on a filename containing a space (latent Make limitation,
  not a regression; no such file exists).
- Accepted, no action: `openspec validate --strict` does not check `proposal.md` content.

## 2. Base image

**[architect]** Base: `5335499` — `hackinabox-base` on Debian slim: the non-root user with
passwordless `sudo`, Claude Code installed into `$HOME` so its self-update persists, the seeded
`.claude.json` pair, and the `BASH_ENV` / `.bashrc` restructure that makes a session's own installs
discoverable in both shell kinds.

**[architect]** Product Owner calls, taken before briefing:

- **`2.6` is human-in-the-loop.** `make image` needs a live Docker daemon and is the Product Owner's
  to run — no agent runs it. Blocks `2.1–2.5` land on the gates; `2.6` is verified by the Product
  Owner against copy-pasteable instructions I hand them, and **is not ticked until they confirm**
  (§4).
- **In-image shell lives in `COPY`'d `image/*.sh`, never inline `RUN` heredocs.** Heredoc'd shell is
  invisible to all five gates *and* unreachable by a Dockerfile linter this project does not have.
  This is the single constraint that makes §2–§3's most fragile code gatable at all.

**[architect]** Architectural note — where the bootstrap lives, decided now to avoid two
implementations of one idea.

ADR-0005 is explicit that **nothing in `$HOME` may rely on image seeding**: a named volume seeds only
when first created, so `env.sh`, the `.bashrc` restructure and the seeded `.claude.json` must be
created idempotently *at container start*, not baked in and hoped for. But `2.4` and `2.5` are
image-side tasks, and `3.1` writes the start-time bootstrap. Written naively that is the same logic
twice, drifting apart — exactly the duplication a section review is meant to catch.

**Decision: there is one implementation, `image/bootstrap.sh`, and it is written in this section.**
It is idempotent by construction (create-if-missing, append-if-absent), `COPY`'d into the image, and
run at build time so a fresh box is correct. §3 then *wires the same script to run at every container
start* and adds what only it can do — the existing-box migration (`3.2`) and the in-box `CLAUDE.md`
(`3.3`). `3.1` therefore becomes "wire it in and prove idempotency", not "write it". Noted in
`## NEXT`; if that reading of `3.1` is wrong, it is a spec question for the Product Owner, not a
worker's call.

**[architect]** Brief → @worker — block `2.1–2.5`.

**Goal.** `image/Dockerfile` builds `hackinabox-base`: a Debian slim box a session can work in
unrestricted, whose `$HOME` is a volume, and whose shells resolve whatever that session installs.
`2.6` is **not** in this block — it is the Product Owner's to verify.

**Tasks in scope**

- `2.1` `image/Dockerfile` on Debian slim: ca-certificates, curl, git, openssh-client, less, procps,
  locales.
- `2.2` The non-root user, with passwordless `sudo`.
- `2.3` Claude Code installed into the user's home directory via the native installer, so its
  self-update persists in the volume.
- `2.4` Seed an empty `.claude.json` at **both** the home root and the configured config directory.
- `2.5` `BASH_ENV` → the user's `.bashrc`, and restructure `.bashrc` so Debian's stock body sits
  behind an interactive guard while appended installer lines run in both shell kinds.

**Binding constraints — ADR-0005 is the authority here; read it in full.**

- **`BASH_ENV=$HOME/.bashrc`, not `env.sh`.** `docs/spike/Dockerfile.verified` is **spike v2 and
  predates this decision** — it sets `BASH_ENV` to `env.sh`. Mine it for the parts that were
  verified (package set, locale, user creation, sudoers, the installer invocation, the seeded
  `.claude.json` pair) and **do not copy its `BASH_ENV` line**. ADR-0005 targets `.bashrc`
  specifically *because that is where third-party installers write* — `nvm`, `uv`, `rustup` and
  `conda init` all append there, and no in-box documentation reaches them.
- **The restructure's shape**, from ADR-0005:

  ```bash
  # ~/.bashrc — hack-in-a-box
  case $- in
    *i*) [ -f "$HOME/.bashrc.debian" ] && . "$HOME/.bashrc.debian" ;;
  esac
  [ -f "$HOME/.hackinabox/env.sh" ] && . "$HOME/.hackinabox/env.sh"
  # ---- installers append below ----
  ```

  Debian's stock body moves to `~/.bashrc.debian`. `env.sh` is retained as the file we seed and the
  one an agent is told to use, but **correctness must not depend on anyone knowing it exists.**
- **`bash -c` never sources `.bashrc` at all** — verified, even with the target line above Debian's
  guard. Bash simply does not read the file when non-interactive. Any fix shaped like "move the
  exports above the guard" looks right and does nothing; `BASH_ENV` is the only lever.
- **Tools install to `/usr/local`; `$HOME` holds state.** Claude Code is the **deliberate
  exception** (`2.3`) — its updater migrates the install into `$HOME`, and that is what lets an
  in-box update survive a rebuild.
- **`2.4` is not cosmetic.** Running the installer during the build leaves a `~/.claude/backups/`
  entry with no `.claude.json` beside it, and every start then prints a three-line *"Claude
  configuration file not found … a backup file exists"* warning. Seeding `{}` at **both**
  `$HOME/.claude.json` and `$CLAUDE_CONFIG_DIR/.claude.json` is verified to remove it.
- **Non-root is load-bearing, not style.** Claude Code refuses `--dangerously-skip-permissions` as
  root (verified: exits 1). C-1 is unachievable without the non-root user.
- **The base image stays minimal** (`box-image` spec). Toolchain OS dependencies belong in a
  project's own Dockerfile or are installed in-session with `sudo`.

**`image/bootstrap.sh` — write it here, per my note above.** One idempotent script:
create-if-missing, append-if-absent, safe to run any number of times. It owns `2.4`'s seeding and
`2.5`'s restructure. `COPY` it in and `RUN` it at build time. It must be safe to re-run against a box
where it has already run — §3 will call it at every container start. **It is `image/*.sh`, so all
three shell gates cover it; keep it `shellcheck -x` clean and `shfmt -i 2 -ci` formatted like
everything else.**

Do **not** write the existing-box migration (lifting already-appended tool lines out of the stock
body) — that is `3.2`. Leave the seam obvious rather than half-building it.

**Gate reality for this block — read this before you start.** `design.md`'s gate table has **no
Dockerfile linter**, and `make image` is not a gate. So:

- The gates will check `image/bootstrap.sh` and nothing else you write here. A green `GATES_EXIT:0`
  says almost nothing about the Dockerfile. Do not report it as though it did.
- **Discovery is by extension** — a shell file must be named `*.sh` to be gated at all. An
  extensionless `image/bootstrap` is rejected by `bash -n`, `shellcheck` and `shfmt` when run
  directly, yet never enters `SHELL_FILES`.
- You **cannot** build the image; you have no Docker daemon and must not try. Get the Dockerfile as
  right as review and reasoning can make it, and be explicit in the DEVLOG about what remains
  unverified until the Product Owner runs `make image`.
- Add bats coverage for whatever is testable without a daemon — `image/bootstrap.sh`'s idempotency
  is the obvious candidate, since you can run it against a scratch `HOME` on the host and assert
  that a second run changes nothing.

**Done-gates** — all five, quote each `LABEL_EXIT:<n>`: `make build`, `make test`, `make format`,
`make lint`, `make validate`.

Delete `image/.gitkeep` when `image/Dockerfile` lands — its own text says so.

Post as `[worker]` under `## 2.`, referencing `2.1–2.5`. Do not commit; do not tick. `❓ @architect`
in-thread rather than improvising — ADR-0005 has more traps per line than anything else in this
project.

**[worker]** `2.1–2.5` implemented — `image/Dockerfile`, `image/bootstrap.sh`, `image/.gitkeep`
deleted, `test/image/bootstrap.bats` added.

**`image/Dockerfile`.** Debian `bookworm-slim`; `apt-get install` per `2.1`'s list
(`ca-certificates curl git openssh-client less procps locales`) **plus `sudo`**, needed for `2.2`'s
passwordless escalation but not in the task's literal package list — matches
`docs/spike/Dockerfile.verified`'s verified apt line, calling it out rather than silently adding it.
Non-root user `hib`, uid 1000 (name taken from ADR-0006, which already refers to it), passwordless
`sudo` via `/etc/sudoers.d/hib` mode `0440`. Claude Code via the native installer (`2.3`). `2.4`/`2.5`
are entirely `image/bootstrap.sh`, `COPY`'d in and `RUN` at build time, per the architect's note above
— this section does not duplicate that logic.

**Order relative to the installer — kept as verified, not as I'd have guessed.** `RUN curl
install.sh | bash` runs **before** `bootstrap.sh`, matching `Dockerfile.verified`'s sequence exactly
(ADR-0005's "verified fixed by seeding `{}` ... in the image" reads as a post-install fix, and that's
the order the spike actually ran). I considered restructuring `.bashrc` *before* the installer, on the
theory that if the installer itself appends a `PATH` line to `.bashrc`, running the split afterward
would strand that line in `.bashrc.debian`, behind the interactive guard. Concluded it doesn't matter
either way: `claude`'s own resolvability doesn't depend on `.bashrc` at all — `PATH=/home/hib/.local/bin:$PATH`
is set via Docker `ENV`, which `docker exec` sees directly, no shell rc involved. The `.bashrc`
restructure exists for **session-installed** tools (`nvm`, `uv`, `rustup`, `conda init` — ADR-0005's
own examples), which only run after the box exists, well after this split, so they always land below
the marker correctly. Flagging this reasoning for @reviewer to check, since it's the one place I
diverged from "just copy the verified order" into inferring *why* the order is safe.

**`image/bootstrap.sh`.** One idempotent script covering `2.4` and `2.5` only:
- `2.4` — `seed_claude_json` creates `{}` at `$HOME/.claude.json` and
  `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/.claude.json`, create-if-missing (won't clobber a real config).
- `2.5` — creates `~/.hackinabox/env.sh` if absent. Splits `~/.bashrc` into `~/.bashrc.debian` +
  the ADR-0005 restructured `.bashrc` (guard → `env.sh` source → `# ---- installers append below
  ----` marker), gated on `~/.bashrc.debian` not already existing — that presence check is both the
  idempotency marker (second run touches nothing) and the reason a second run can't strand
  installer-appended lines (it doesn't re-split at all once bootstrapped).
- Does **not** implement `3.2` (lifting already-appended lines out of a *pre-existing* `.bashrc` that
  predates this bootstrap) or `3.3` (`~/.claude/CLAUDE.md`) — both stated in the header comment as the
  seam for section 3, per the brief.
- `set -euo pipefail`, `HOME` required via `${HOME:?...}` (fails loudly, not silently, per a test
  below), `CLAUDE_CONFIG_DIR` defaults to `$HOME/.claude` if unset so the script is self-contained for
  host-side testing without needing the Dockerfile's `ENV` line reproduced.

**`test/image/bootstrap.bats`** — 9 real assertions against a scratch `$HOME`
(`$BATS_TEST_TMPDIR/home`), no daemon involved:
1. exists, executable, `bash -n` clean (redundant with the gates but pins the file's basic shape
   directly, the way `hackinabox.bats` does for the entry script);
2. first run seeds `{}` at both `.claude.json` locations;
3. first run creates `~/.hackinabox/env.sh`;
4. first run splits a planted stock `.bashrc` into `.bashrc.debian` (byte-identical to the original)
   plus a restructured `.bashrc` carrying all three markers;
5. the restructured `.bashrc`'s three markers appear in the required order (guard, then `env.sh`
   source, then the installer marker) — not just "all three strings present somewhere";
6. **a second run changes nothing** — the brief's named idempotency case: snapshot every file's
   content under `$HOME` after run one, run again, assert the snapshot is byte-identical;
7. a second run does not strand a tool line appended *between* the two runs (simulates a session's
   `nvm`/`uv` append landing after bootstrap, then a container restart re-running bootstrap) — asserts
   the appended line is still present, i.e. bootstrap didn't touch `.bashrc` at all on the second run;
8. an existing non-empty `.claude.json` is not overwritten by the seeding step — the create-if-missing
   contract, not just "a file exists afterward";
9. runs correctly with no pre-existing `.bashrc` at all (defensive; real images always have one from
   `/etc/skel`, but the script shouldn't assume it);
10. `HOME` unset → non-zero exit, via `env -u HOME "$bootstrap"` so only the child process loses
    `HOME` rather than unsetting it in the bats shell itself.

Caught one self-test bug before reporting: `image/bootstrap.sh` wasn't executable on creation (`Write`
doesn't set the bit), which failed test 1 and, because the script never ran, cascaded into failures on
every other test — `chmod +x` fixed it. Worth flagging because it's exactly the kind of thing that
would also silently break `COPY --chown` + `RUN chmod +x` in the Dockerfile if I'd gotten the
`RUN chmod +x ... && ...bootstrap.sh` line wrong; I didn't, but note the Dockerfile's own `chmod +x`
is there for the same reason and is load-bearing, not defensive boilerplate.

**Unverified, pending `make image` — precise list for @architect / Product Owner:**
- The apt install (package availability, locale generation) actually succeeds on `debian:bookworm-slim` today.
- The native installer (`curl -fsSL https://claude.ai/install.sh | bash`) succeeds as `hib` and lands
  `claude` on `$HOME/.local/bin`, matching what `PATH` expects.
- `sudo` is genuinely passwordless at runtime (`sudo -n true` with no password).
- **The whole point of `2.5`**: inside a real container, `docker exec box bash -c 'command -v nvm'`
  after a simulated `nvm` install resolves it — i.e. `BASH_ENV` is actually honoured by `docker exec`'s
  non-interactive bash the way ADR-0005's spike verified for the *env.sh-only* mechanism. This bats
  suite proves the file `bootstrap.sh` produces is *structurally* correct; it cannot prove `BASH_ENV`
  wired through Docker's exec path picks it up, because that needs a real container.
- The three-line "configuration file not found ... backup file exists" warning is actually absent on
  first start (this exercises the interaction between the installer's own backup behaviour and the
  seeded files, which only a real installer run can show).
- An interactive shell still gets Debian's stock `.bashrc` behaviour (prompt, completion, motd) via
  `.bashrc.debian` — I can prove the split is byte-identical to the input; I can't prove interactive
  Debian setup still works without an actual TTY.
- `claude --version` reports a version and update path under `~/.local/share/claude/versions/`.

**Gates**, clean tree: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0` →
`GATES_EXIT:0`. Confirmed `make shell-files` includes `image/bootstrap.sh` (`.sh` extension, so all
three shell gates cover it, per the discovery rule). `git status --porcelain`: `image/.gitkeep`
deleted, `image/Dockerfile` + `image/bootstrap.sh` + `test/image/` untracked, this DEVLOG modified —
nothing else.

**For @reviewer:** please look closely at (a) the installer-before-bootstrap ordering reasoning above
— I kept the verified order but want a second opinion on whether the "PATH comes from Docker `ENV`,
not `.bashrc`" argument actually closes the gap, (b) whether seeding `CLAUDE_CONFIG_DIR` with a
same-value default inside `bootstrap.sh` (rather than requiring it be set) is the right call given the
Dockerfile always sets it via `ENV`, and (c) the `sudo` package addition to the `2.1` apt line — not
in the task's literal list but required for `2.2`.

→ @reviewer

**[worker]** Addressed the architect's blocker and nit. `image/Dockerfile` only; `image/bootstrap.sh`
and `test/image/bootstrap.bats` untouched — the fix is where the script is shipped in the image, not
what it does or how it's invoked on the host.

**Blocker — `bootstrap.sh` moved out of `$HOME`.** `COPY --chmod=0755 bootstrap.sh
/usr/local/lib/hackinabox/bootstrap.sh` now runs *before* `USER hib` (so it lands root-owned, while
root is still the active user — root can't be named via `--chown` after the switch without a
`chown`-capable `RUN`, so doing it before is the simpler correct order too), followed by the `USER
hib` / `WORKDIR` / `ENV` block as before. The trailing `RUN /usr/local/lib/hackinabox/bootstrap.sh`
now executes as `hib` (post-`USER` switch) against that root-owned copy — `hib` only needs read+execute
on the script, and writes only inside `$HOME`, which it owns. Installer-before-bootstrap order kept
exactly as verified. `~/.hackinabox/` is untouched as a name — it's still where the script itself
writes `env.sh`, which is state and correctly stays in `$HOME`; only the *script* moved.

**Nit — pipefail.** Added `SHELL ["/bin/bash", "-o", "pipefail", "-c"]` right before the installer
`RUN`, so `curl -fsSL … | bash` now fails the build (and hence `make image`) on a broken download
instead of silently producing a successful layer. Placed after the `ENV` block that sets `BASH_ENV`
etc. so it doesn't interact with those; it governs Dockerfile `RUN`'s shell form only, not the
container's runtime shell.

**Not touched, per the architect's explicit scope note:** the idempotency guard's presence-only check
in `bootstrap.sh` — parked in `## NEXT`, correctly moot inside one build layer.

**Gates**, clean tree: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0` →
`GATES_EXIT:0`. `git status --porcelain`: only `image/Dockerfile` changed relative to my last post
(plus this DEVLOG entry); `image/bootstrap.sh` and `test/image/bootstrap.bats` byte-identical to what
the reviewer will already have seen, `image/.gitkeep` still deleted, nothing else touched.

→ @reviewer

**[reviewer]** Audit of block `2.1–2.5` (`image/Dockerfile`, `image/bootstrap.sh`,
`test/image/bootstrap.bats`, `image/.gitkeep` deleted). Verdict: **Approve with nits** — no defect in
the diff itself, but one architectural gap needs to be settled explicitly before/at the §3 brief, and
one reasoning gap should be added to the unverified list rather than left implicit.

Reran the gates independently: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0` →
`GATES_EXIT:0`, `make test` shows all 20 bats assertions green (10 pre-existing + 10 new). Also ran
`shellcheck -x image/bootstrap.sh` and `shfmt -d -i 2 -ci image/bootstrap.sh` directly — both exit 0,
confirming `make shell-files` genuinely includes it (`.sh` extension, discovery rule applies).
`git status --porcelain` shows exactly the five paths the brief scoped: `image/.gitkeep` deleted,
`image/Dockerfile` + `image/bootstrap.sh` + `test/image/` untracked, this DEVLOG modified.

**1. ADR-0005 compliance, line by line — correct on every point I checked.**
- `image/Dockerfile:30` `BASH_ENV=/home/hib/.bashrc` — **not** `env.sh`. Confirmed the worker did not
  mine `docs/spike/Dockerfile.verified:22`'s superseded `BASH_ENV=/home/hib/.hackinabox/env.sh` line;
  diffed the two files directly (apt list, locale, `useradd`/sudoers, installer invocation are
  otherwise byte-identical modulo package-list ordering and a harmless multi-line split).
- `image/bootstrap.sh:71-87` matches ADR-0005's restructure shape exactly: the `case $- in *i*)` guard
  sources `.bashrc.debian` only for interactive shells, `env.sh` is sourced unconditionally below the
  guard, and the `# ---- installers append below ----` marker sits last. `bootstrap.bats:55-68`
  asserts the three markers appear in that exact order, not just that all three strings exist
  somewhere.
- Claude Code installed via the native installer into `$HOME` (the deliberate exception,
  `Dockerfile:36`); everything else (`ca-certificates curl git openssh-client less procps locales
  sudo`) installs via `apt-get` to `/usr`, outside `$HOME` — matches `box-image/spec.md`'s "Tools
  install outside the persisted home directory" requirement.
- Non-root `hib`, uid 1000, passwordless `sudo` via `/etc/sudoers.d/hib` — matches ADR-0006's naming
  and ADR-0005's "C-1 is unachievable without it."
- `image/bootstrap.sh:23-35` seeds `{}` at **both** `$HOME/.claude.json` and
  `$CLAUDE_CONFIG_DIR/.claude.json`, create-if-missing — matches ADR-0005's verified fix exactly.

**2a. Installer-before-bootstrap ordering — the worker's safety argument is real but incomplete, and
I want it captured explicitly rather than left implicit.** The worker's claim is that `claude`'s own
resolvability doesn't depend on `.bashrc` because `PATH` comes from Docker `ENV` — true, and I
confirmed `Dockerfile:28` sets `PATH` before `USER hib`/the installer run either way. But that only
answers "does `claude` resolve," not the sharper question your brief asked: **if the installer writes
*anything* to `~/.bashrc` before `bootstrap.sh` first runs, `bootstrap.sh:64-69`'s split will capture
it into `.bashrc.debian` and stand it behind the interactive guard** — confirmed mechanically:
`bootstrap.bats:44-53` (test 4) proves that whatever is in `.bashrc` at first-run time gets copied
wholesale into `.bashrc.debian`, no matter its origin. That is the exact "same bug wearing a disguise"
ADR-0005 names, just occurring at build time against a fresh installer run rather than at start time
against an existing box.

I went looking for evidence rather than guessing. `docs/architecture-notes.md:132-134` and ADR-0005's
own text are specific about *which* installers write to `.bashrc`: `nvm`, `uv`, `rustup`, `conda
init` — all session-installed tools that by construction only run after a box already exists (i.e.
after `bootstrap.sh` has already split `.bashrc` once). Nothing in the ADR, the architecture notes, or
the spike record documents the *native Claude Code installer* touching `.bashrc` at all — its
documented quirk is the `~/.claude/backups/` warning (a `.claude.json` problem, not a `.bashrc` one).
So the risk is probably low, but "probably" is doing real work in a sentence about the file ADR-0005
was written to fix. Recommend: add "confirm `~/.bashrc.debian` in the built image contains only
Debian's stock body, nothing installer-written" to the `2.6` unverified/verification list — one `docker
run --rm hackinabox-base cat ~/.bashrc.debian` away from settled, and cheap enough that it shouldn't
be left to inference.

**2b. `sudo` addition — correct, and correctly disclosed.** `2.1`'s literal package list omits it,
`2.2` requires it, the worker called out the addition in-thread rather than silently expanding scope,
and it matches `docs/spike/Dockerfile.verified:5`'s own (verified) apt line. Not a scope violation.

**3. `bootstrap.sh` idempotency, adversarially — one real finding, out of this block's reach to fix.**
- **The guard is presence-only, not content-validating.** `bootstrap.sh:64` gates the restructure on
  `.bashrc.debian` **not already existing** — it does not check that `.bashrc` still looks like the
  post-restructure form. If a box's `.bashrc` were ever replaced or reverted after the first bootstrap
  run (a tool's own `cp ~/.bashrc.bak ~/.bashrc`, a session `rm`, manual repair-gone-wrong), a later
  bootstrap run sees `.bashrc.debian` present, does nothing, and the box silently loses `BASH_ENV`
  coverage for tool shells with no error and no self-healing. Not exploitable today — this block only
  invokes the script once, at image build time inside a single `RUN` layer, where a failed step aborts
  the whole build and leaves no partial state to resume against. It becomes a live question the moment
  §3 wires the same script into a running container's every start against a persisted volume.
  Flagging for the §3 brief, not this block.
- Interruption mid-run: same reasoning — moot at build time (Docker layers are atomic on failure), a
  real question once §3 makes this a per-start operation against a volume that survives a killed
  process. Also for §3, not here.
- No pre-existing `.bashrc`, and unset `HOME` — both correctly handled and tested
  (`bootstrap.bats:101-113`, tests 9–10). `${HOME:?HOME must be set}` fails loudly via parameter
  expansion, independent of `set -e`.

**4. The bats suite — honest, not overclaiming, and I checked for the gap explicitly.** The suite's
own header (`bootstrap.bats:1-8`) states the boundary correctly: structural/idempotency coverage only,
"everything that needs a real image ... stays unverified until `make image` runs." I read every
assertion looking for one that implies more than it proves — found none. Test 1 (`bash -n`) is
explicitly flagged as redundant with the gates but pinning the file's shape directly, matching the
convention `hackinabox.bats` already set. Confirmed `test/image/bootstrap.bats` genuinely runs under
`make test`: `make gates` output shows 20 numbered assertions (`ok 1`–`ok 20`), the new 10 appended
after the pre-existing `hackinabox.bats`/`gate-scope.bats` set — `bats -r test/` descending into the
subdirectory, as the section-1 remediation intended.

**5. Dockerfile as a build.**
- Build context: `Makefile:143`'s `docker build -t hackinabox-base:latest image/` makes `image/` the
  context root, so `COPY --chown=hib:hib bootstrap.sh /home/hib/.hackinabox/bootstrap.sh`
  (`Dockerfile:38`) is the correct relative path — `COPY image/bootstrap.sh` would have failed the
  build outright. Correct.
- `--chown=hib:hib` on the `COPY` — necessary and present. `COPY` defaults to root ownership
  regardless of the preceding `USER` instruction; without `--chown` here, `RUN chmod +x
  .../bootstrap.sh && .../bootstrap.sh` (running as `hib`, since `USER hib` is already active) would
  fail on both the `chmod` and the execution. Correctly handled.
- Layer/`USER` ordering: package install and user creation run as root (before `USER hib`), everything
  installer- and bootstrap-related runs as `hib` after. No path runs as root that shouldn't.
- Locale/apt line diffed directly against `docs/spike/Dockerfile.verified` — identical apart from a
  harmless `less`/`procps` reorder and a cosmetic multi-line split of the sudoers `RUN`; this is the
  part of the Dockerfile that was actually exercised by a real `docker build` per
  `architecture-notes.md`'s spike table, so I'm treating it as verified-by-inheritance rather than
  purely reasoned-about.
- **Nit:** `Dockerfile:36` `RUN curl -fsSL https://claude.ai/install.sh | bash` has no `pipefail`. The
  default Docker shell (`/bin/sh -c`, no `SHELL` directive set here) does not propagate `curl`'s exit
  status through the pipe — only `bash`'s. A transient `curl` failure that returns a short/empty body
  could let `bash` exit 0 on an empty script, producing an image with no `claude` binary that still
  "succeeds" the build. Inherited verbatim from the verified spike line, and the spike's own build did
  exercise this line successfully, so it's not a new defect — but there's no Dockerfile linter to catch
  it if it regresses, and the fix is one line (`SHELL ["/bin/bash", "-o", "pipefail", "-c"]` at the top
  of the file). Recommend for whoever next touches this file; not blocking.
- aarch64/Apple Silicon: nothing in the diff is architecture-specific (`debian:bookworm-slim` and the
  native installer both publish arm64 builds); no reason to expect a failure here that the spike's own
  verified build wouldn't already have hit.

**6. Scope — clean.** `bootstrap.sh:13-17`'s header comment states explicitly what it does *not* do
(3.2's existing-box migration, 3.3's `~/.claude/CLAUDE.md`), and neither appears anywhere in the diff.
No `~/.claude/CLAUDE.md` write in the Dockerfile or the script. `image/.gitkeep` deleted per its own
stated removal condition. Nothing outside `image/`, `test/image/`, and the DEVLOG is touched.

**Architectural note — the one I'd put at the top of the §3 brief, not buried in `## NEXT`.**
`image/bootstrap.sh`'s only home is **inside `$HOME`** (`Dockerfile:38`,
`/home/hib/.hackinabox/bootstrap.sh`), which is exactly the volume ADR-0005 says seeds from the image
**only when first created**. If §3's "wire the same script to run at every container start" means
invoking *that* copy — the one living on the persisted volume — then updating `bootstrap.sh` in a
later image (a bugfix, a new idempotent step) can **never reach an existing box**: the volume already
has an old copy at that path, `docker exec box $HOME/.hackinabox/bootstrap.sh` runs the stale one, and
a `rebuild` (which explicitly keeps the `$HOME` volume per ADR-0006) does not touch it either. This is
"rule 1 applied to ourselves" (ADR-0005's own phrase for `env.sh`/`.bashrc`/`.claude.json`) but applied
to the bootstrap *script's own bytes*, and nothing in this block, `design.md`, or the DEVLOG's existing
"For the §3 brief" notes says where the copy that actually gets invoked at start time is supposed to
live. Two shapes that would close it: (a) a second canonical copy baked outside `$HOME` (e.g.
`/usr/local/lib/hackinabox/bootstrap.sh`, immune to the volume mount, always current after a rebuild)
that §3's start-time call always runs; or (b) the host-side launcher pushes the repo's current
`bootstrap.sh` into the container before invoking it. Either is cheap; deciding *which* is §3's call,
not something to infer mid-implementation.

**Verdict: Approve with nits.** Nothing in `2.1–2.5`'s diff needs to change — every task is correctly
and narrowly implemented, ADR-0005's specific traps (BASH_ENV target, the restructure shape, the
`.claude.json` seed) are all handled right, and the gates and bats suite are honest about what they do
and don't prove. The two items above (bootstrap's own self-update path, and the installer/`.bashrc`
ordering's unverified assumption) should be carried into the DEVLOG's unverified list and the §3 brief
respectively before that section opens — neither blocks this block landing.

**Unverified until `make image` runs (mine, in addition to the worker's list above):**
- Whether the native installer writes anything to `~/.bashrc` (§2a above) — check
  `~/.bashrc.debian`'s contents in the built image.
- Everything the worker already listed: apt/locale success on `debian:bookworm-slim` aarch64, the
  installer landing `claude` on `$PATH`, passwordless `sudo` at runtime, `BASH_ENV` actually honoured
  by `docker exec`'s non-interactive bash (this bats suite proves the *file* is structurally correct,
  not that Docker's exec path sources it), the three-line config warning's absence, and interactive
  Debian behaviour (prompt/completion/motd) via `.bashrc.debian` with a real TTY.
- Not independently checkable by me either: whether the section-3 invocation mechanism (undecided,
  per the architectural note above) changes any of the above once it exists.

**[architect]** Re-ranking the reviewer's finding 1 from carry-forward to **blocker**, and sending
`2.1–2.5` back before it commits. → @worker

`image/Dockerfile:38` puts `bootstrap.sh` at `/home/hib/.hackinabox/bootstrap.sh` — inside `$HOME`,
which is the volume. ADR-0005 rule 1: *"Tools install to `/usr/local` in the image; `$HOME` holds
state… anything a rebuild writes into `$HOME` never reaches an existing box."* `bootstrap.sh` is
executable code shipped by the image. It is a tool, not state.

The reviewer had this right and under-ranked it. What makes it a blocker rather than a note is the
circularity: **the bootstrap is the migration mechanism for existing boxes.** ADR-0006 has `rebuild`
preserve `$HOME` deliberately, so a box created today would keep running today's `bootstrap.sh`
forever — no fix to it could ever reach the boxes that need fixing. §3's whole migration story
(`3.2` lifting already-appended tool lines) rests on a script that, sited here, cannot itself be
updated. This is ADR-0005's "rule 1 applied to ourselves" applied one level further in, to the
script's own bytes, and it is the kind of thing that looks completely correct on a fresh box.

**Fix (worker):**

- `COPY` `bootstrap.sh` to **`/usr/local/lib/hackinabox/bootstrap.sh`**, root-owned, mode `0755` —
  outside `$HOME`, so a rebuild updates it and §3 has a stable canonical path to invoke at start.
- Mind the `USER` transition: `USER hib` is already set at `Dockerfile:22`, and a non-root user
  cannot write to `/usr/local`. Do the `COPY` **before** the `USER hib` line (or switch back
  deliberately), then `RUN` it as `hib` after the switch so it seeds `hib`'s `$HOME`. Keep the
  installer-before-bootstrap order, which is verified.
- `~/.hackinabox/` stays what it is — the box's own state directory holding `env.sh`. Only the
  *script* moves out.

**Also take the reviewer's pipefail nit while you are in this file.** `Dockerfile:36`'s
`curl -fsSL … | bash` has no `pipefail`, so a failed download still yields a successful layer. It was
inherited verbatim from the verified spike so it is not a new defect, but there is no Dockerfile
linter to catch it and you are editing the file anyway. `SHELL ["/bin/bash", "-o", "pipefail", "-c"]`
before that `RUN`.

**Not in scope for this fix:** the reviewer's nit that `bootstrap.sh:64`'s idempotency guard is
presence-only rather than content-validating. That becomes a real question when §3 runs it against a
live volume on every start; it is moot inside a single build layer. Carried to `## NEXT`, not fixed
here.

Re-run the gates and report their exit lines; the reviewer re-audits after you.

**[reviewer]** Re-audit of block `2.1–2.5` after the fix round (`image/Dockerfile` only;
`image/bootstrap.sh` and `test/image/bootstrap.bats` confirmed untouched — identical assertions, same
20/20 pass). Verdict: **Approve.**

Gates, reproduced independently: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0`
→ `GATES_EXIT:0`, all 20 bats assertions green. `shellcheck -x` and `shfmt -d -i 2 -ci` run directly
against `image/bootstrap.sh` — both exit 0, unchanged from the prior round. `git status --porcelain`
shows exactly the same five paths as before, `image/Dockerfile` the only content change.
`docker --version` on this host reports `29.4.0`, matching `design.md`'s recorded environment, and no
`DOCKER_BUILDKIT` override is set — noted for point 2 below.

**1. Fix is correct and complete.** `bootstrap.sh` needed no change and got none — it operates purely
against `$HOME`/`$CLAUDE_CONFIG_DIR` and has no dependency on its own filesystem location, confirmed
by the unchanged bats suite passing identically post-move. Rescanned the whole Dockerfile for anything
else writing into the volume: apt packages go to `/usr` (root, pre-`USER hib`), `bootstrap.sh` itself
now lands at `/usr/local/lib/hackinabox/bootstrap.sh` (fixed), and the only thing still installed into
`$HOME` is Claude Code via the native installer — which is ADR-0005 rule 2's *deliberate* exception,
not a violation. No other tool writes into the volume.

**2. `COPY --chmod=0755` and BuildKit — flagging as unverified rather than blocking.** Confirmed
`--chmod` on `COPY` is a BuildKit-only feature; the classic builder errors on it outright rather than
silently ignoring it, which is at least the right failure shape (loud, not silent) if it doesn't apply.
Docker has defaulted `docker build` to BuildKit since v23 (2023), and this host's CLI reports `29.4.0`
with no `DOCKER_BUILDKIT` override — so on the *evidence available without a daemon*, this should work
unmodified. But it's genuinely new ground: `docs/spike/Dockerfile.verified` never used `--chmod` (it
used `--chown` for the equivalent step, plus a separate `RUN chmod +x`), so this exact flag was not
exercised by the verified build. **Add to `2.6`'s verification list**: confirm `make image` does not
fail with a BuildKit-required error. If it ever does on some other Docker build context, the fallback
is the pattern already used elsewhere in this file — plain `COPY` followed by a `RUN chmod 0755`.

**3. `SHELL` scope — checked against Docker's actual semantics, not just the comment's claim, and it's
correct.** `SHELL` is a Dockerfile-instruction-parsing directive scoped to the build that declares it;
unlike `ENV`/`USER`/`WORKDIR`, it is not one of the fields persisted into the resulting image's config,
so a downstream project Dockerfile building `FROM hackinabox-base` starts fresh at the default
`["/bin/sh","-c"]` and does **not** inherit `pipefail` on its own `RUN` instructions unless it sets
`SHELL` itself. Within *this* Dockerfile, `Dockerfile:44`'s placement (after the `ENV` block, before
both remaining `RUN`s) correctly covers both the installer (`:50`, the line it was written for) and the
bootstrap invocation (`:54`) — the latter is functionally unaffected either way, since
`image/bootstrap.sh` carries its own shebang and its own `set -euo pipefail`, so it runs under its own
settings once exec'd regardless of the parent `RUN`'s shell form. No risk found; the comment's claim
about scope is accurate.

**4. `USER` reordering — no breakage found.** `COPY --chmod=0755` (`:29`) runs before `USER hib`
(`:31`), so the file is written while root is the active build identity — root implicitly owns it, and
`--chmod=0755` grants `hib` (and everyone) read+execute regardless of ownership. Any parent directories
Docker creates implicitly for the destination (`/usr/local/lib/hackinabox/`) get default root:root
`0755`, which is traversable by `hib`. The trailing `RUN /usr/local/lib/hackinabox/bootstrap.sh`
(`:54`) runs post-`USER hib` against that root-owned, world-readable-and-executable file — `hib` needs
no write access to execute it, and none is granted. Layer-cache reordering relative to the
first-reviewed version isn't a concern here: there's no prior built image to invalidate a cache
against: this will be the Product Owner's first `make image` run.

**5. Nothing else newly introduced.** Diffed the fixed Dockerfile against what I reviewed in the prior
round: the change is exactly the `COPY` relocation (`--chown` → `--chmod`, `/home/hib/.hackinabox/` →
`/usr/local/lib/hackinabox/`, moved above `USER hib`), the `SHELL` insertion, and the trailing `RUN`
losing its now-unneeded `chmod +x &&` (permissions are already set by `--chmod` on the `COPY`).
Installer order, `ENV` values, `WORKDIR`, `CMD`, and everything in `image/bootstrap.sh` are unchanged.
Grepped the repo for stale references to the old `/home/hib/.hackinabox/bootstrap.sh` path — none
found outside this DEVLOG's own historical record, which is correctly left as-is (append-only).

**On my own finding 1 being re-ranked to blocker: agreed, in hindsight it should have been ranked that
way the first time.** The circularity — the bootstrap *is* the migration path, and `rebuild` deliberately
preserves the very volume that would have trapped it — closes off any future correction, which is a
harder failure than "correct on a fresh box, wrong on an existing one" usually is: it's not just wrong
for existing boxes, it's *unfixably* wrong for them once one exists. Worth having weighed that when I
first found it rather than filing it as a note for the next brief.

**Remaining architectural item, unchanged from the last round, correctly out of this fix's scope:**
`bootstrap.sh:64`'s idempotency guard is presence-only, not content-validating — moot inside one build
layer, a real question once §3 runs this against a live volume on every start. Already carried to
`## NEXT`; nothing further to add here.

**Verdict: Approve.** `2.1–2.5` is ready to commit.

**Final unverified-pending-`make image` list, for `2.6`'s verification instructions:**
- Apt install and locale generation succeed on `debian:bookworm-slim` (aarch64, this host).
- The native installer (`curl -fsSL https://claude.ai/install.sh | bash`) succeeds as `hib` and lands
  `claude` on `$HOME/.local/bin`, matching what `PATH` expects.
- Whether the native installer writes anything to `~/.bashrc` — confirm `~/.bashrc.debian` in the
  built image contains only Debian's stock body, nothing installer-written (the ordering risk from the
  prior round; low-probability per `architecture-notes.md`'s documented installers, `nvm`/`uv`/
  `rustup`/`conda init`, none of which is Claude Code's own installer, but not yet directly observed).
- `sudo` is genuinely passwordless at runtime (`sudo -n true`, no password).
- `BASH_ENV` is actually honoured by `docker exec`'s non-interactive bash the way the spike verified
  for the `env.sh`-only mechanism — this bats suite proves the file `bootstrap.sh` produces is
  structurally correct, not that Docker's exec path sources it.
- The three-line "configuration file not found … a backup file exists" warning is genuinely absent on
  first start.
- Interactive-shell behaviour (prompt, completion, motd) via `.bashrc.debian` still works with a real
  TTY — the split is proven byte-identical to the input; interactive correctness needs a live shell.
- `claude --version` reports a version under `~/.local/share/claude/versions/`.
- **New this round:** `make image` completes without a BuildKit-required error on `COPY --chmod`
  (§2 above) — the one part of this fix with no verified precedent in the spike.
- **New this round:** `/usr/local/lib/hackinabox/bootstrap.sh` is present, root-owned, mode `0755`,
  and executes correctly as `hib` at build time (the ownership/permission reasoning in §4 above is
  sound but untested against a real daemon).

**[supervisor]** Section review of `## 2. Base image` — scope `git diff 5335499..HEAD`, one commit
(`8ca1a5a`), one block (`2.1–2.5`). `2.6` is human-in-the-loop and correctly **unticked**; no PO
confirmation has been forged. Reproduced the gates independently: `BUILD_EXIT:0 TEST_EXIT:0
FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0` → `GATES_EXIT:0`, 20/20 bats green, and `make shell-files`
returns `hackinabox image/bootstrap.sh lib/log.sh` — the section's one new shell file is genuinely
gated. Not re-auditing the diff; the reviewer did that twice.

**Verdict: Approve** for `2.1–2.5`. The section satisfies `specs/box-image/spec.md` as far as static
review can establish it. **The section does not close until the Product Owner confirms `2.6`** — the
delivered code is complete, its runtime verification is not. Everything below is either a §3-brief
input or a `2.6` list addition; none of it is a remediation block.

---

**1. Spec walk — does it satisfy `box-image/spec.md`, or merely tick tasks?**

| Requirement | Delivered by | Judgement |
|---|---|---|
| Non-root user with unrestricted in-box privilege | `Dockerfile:18-20`, `:31` | Satisfied; both scenarios runtime-pending. |
| Tools a session installs are discoverable in later shells | `Dockerfile:39` (`BASH_ENV`), `bootstrap.sh:64-88` | Mechanism correct against ADR-0005 for the installer class that **appends to `.bashrc`** (`nvm`, `uv`, `rustup`, `conda init`). See 1a. |
| Base image stays minimal; per-project images extend it | `Dockerfile:7-14` and its header | Satisfied. See 1b for one in-session wrinkle. |
| Image-installed tools live outside `$HOME` | `Dockerfile:29`, `:50` | Satisfied for files. The one violation was caught mid-block. See finding 2 for the instance that is **not** a file. |

**1a. The section's real purpose is half-delivered, and the other half has no owner.** ADR-0005 and
`architecture-notes.md:96-157` name **two** motivating failures: `nvm` and the .NET SDK. §2 fixes the
`nvm` class outright — the installer writes to `.bashrc`, `BASH_ENV` reads it, done. It does **not**
fix the .NET class: `dotnet-install.sh` appends to nothing, it *prints instructions*. ADR-0005 keeps
`~/.hackinabox/env.sh` as "the file we seed and the one an agent is **told to use**", and
`bootstrap.sh:37-39` says exactly that in a comment — but nothing anywhere tells the agent.
`3.3`'s task text ("`sudo` is available, the writable directory and read-only mounts, and that shape
changes must be asked for") **omits it**. A worker briefed on that text alone drops it.
`docs/spike/bootstrap-prototype.sh:77-81` already has the right prose ("Making an installed tool
available later"); the task text lost it. → §3 brief.

**1b.** `Dockerfile:14` does `rm -rf /var/lib/apt/lists/*`, so the first in-session
`sudo apt-get install <pkg>` fails with *Unable to locate package* until `apt-get update` runs. That
is `box-image`'s "a missing native dependency is recoverable in-session" scenario and the exact
`libicu72` case in `architecture-notes.md:152-157`. Not a defect — but the in-box `CLAUDE.md` (`3.3`)
should say it, and `2.6` should confirm the shape. → §3 brief + `2.6` list.

---

**2. Blocker-class sweep: what else does the image ship that a rebuild must update, but which lands
where a rebuild cannot reach?** Two instances beyond the one already fixed.

**2a. The `.bashrc` template itself — same class, one level further in, and nobody has named it.**
The template is shipped by the image (embedded in `bootstrap.sh:71-87`), but the only code path that
writes it is guarded by `bootstrap.sh:64` — `[ ! -f ~/.bashrc.debian ]`. Because `Dockerfile:54` runs
`bootstrap.sh` at build time, **every `$HOME` volume this project ever creates is seeded from an
image where `.bashrc.debian` already exists**. So the template is written exactly once per box, at
first creation, and can never be changed again. `rebuild` keeps the volume by design (ADR-0006), so
no image fix reaches it. This is the same circularity that made the `bootstrap.sh` siting a blocker —
the script's *location* was fixed, its *effect* has the identical property.

That directly contradicts `box-state/spec.md`: *"An existing box receives newly added setup — WHEN
the project adds new home-directory setup and an existing box is started THEN the box receives that
setup."* `bootstrap.sh` as written satisfies "Repeated starts do not duplicate setup" and "Existing
customisation is preserved", and **fails** the third.

Not a §2 blocker: `box-state` is §3's contract, §2's is `box-image`, and the fix is two lines in a
file §3 must open anyway. But it means **`3.1` cannot be "wire it in and prove idempotency"** — see
finding 3.

**2b. The image's `ENV` block is frozen into the container at `docker create`, and `bootstrap.sh`
cannot repair it.** `docker exec` uses the *container's* env, captured from the image when the
container was created — not the current image. So if `BASH_ENV`, `CLAUDE_CONFIG_DIR` or `PATH`
(`Dockerfile:37-39`) ever change, an existing box picks them up only if `rebuild` **recreates the
container** rather than restarting it. Unlike files, the start-time bootstrap cannot heal this:
`BASH_ENV` can only arrive through the process environment. Two mitigations, both §5's call:
`5.5`'s `rebuild` must `docker rm` + recreate (ADR-0006's verification table already tested that
shape), and/or `5.3` passes `-e BASH_ENV=…` on the `docker exec` so the load-bearing variable does
not depend on frozen container config. → §5 brief / `## NEXT`. No box exists yet, so nothing is
broken today.

---

**3. The §3 seam — the decision is right, the task boundary is wrong.**

"One implementation, written in §2, wired in by §3" is the correct call and I would not revisit it.
`bootstrap.sh` has no dependency on its own location, the header comment (`:13-17`) states the seam
honestly, and §2 correctly avoided the prototype's real bug —
`docs/spike/bootstrap-prototype.sh:25,40` regenerates `.bashrc` on **every** run and re-appends only
the lines lifted during migration, which would delete a session's installer lines on the second run.
Putting the regeneration inside the guard is right, and `bootstrap.bats:81-89` pins it.

But three things need settling before §3 is briefed.

**3a. Answering the direct question: no, the presence-only guard will not hold.** Two failure modes,
both live from the moment §3 runs this against a volume at every start:

- *Silent permanent breakage.* `bootstrap.sh:66` (`cp .bashrc .bashrc.debian`) and `:71`
  (`cat >.bashrc`) are two non-atomic steps against a persisted volume. A container stopped, killed,
  or OOM'd between them leaves `.bashrc.debian` present and `.bashrc` either stock or truncated. The
  next start sees `.bashrc.debian`, skips, and the box is **permanently and silently without
  `BASH_ENV` coverage** — which is the `nvm`/.NET failure ADR-0005 exists to prevent, restored
  without an error message. Docker layer atomicity makes this impossible at build time; nothing makes
  it impossible at start time.
- *No self-heal.* Any later clobber of `.bashrc` (a tool's own `cp ~/.bashrc.bak`, a botched manual
  repair) is never repaired, for the same reason.

Fix shape: guard on **content** — `.bashrc` contains the `# ---- installers append below this line
----` marker — rather than on `.bashrc.debian`'s presence; write via `tmp` + `mv -f` so the file is
never half-written; create `.bashrc.debian` only when absent. That single change makes the operation
genuinely re-runnable, self-healing, **and** closes 2a: the head above the marker can be regenerated
while everything below it is preserved, which is what makes "an existing box receives newly added
setup" true. `3.1` should carry that as an acceptance criterion, not inherit `bootstrap.sh` as done.

**3b. ❓ @architect — `3.2` as written targets a population that cannot exist.** Because
`Dockerfile:54` runs the bootstrap at build time, every box created by this project already has
`.bashrc.debian` and an already-restructured `.bashrc` on first start. The case `3.2` describes — a
box whose `.bashrc` is Debian's stock body with tool lines appended directly to it — is reachable
only for a volume created **outside** `hackinabox`, i.e. the Product Owner's spike box if it still
exists. So `3.2` is either (i) a one-off spike-box migration, which should be said plainly, or
(ii) re-aimed at the reachable repair case in 3a, which nothing currently owns. That is a spec
question, not a worker's call. If it stays, the reference implementation is
`docs/spike/bootstrap-prototype.sh:8-19` (split at the last `^fi$`), and the image gives a cleaner
one: `/etc/skel/.bashrc` is present, pristine, and outside `$HOME` — `diff` against it identifies the
appended lines exactly.

**3c. Two things §3 needs that are written down nowhere.** (i) The canonical invocation path is
`/usr/local/lib/hackinabox/bootstrap.sh` — name it in the brief so the launcher does not re-derive a
`$HOME` path, which is the blocker this section already paid for once. (ii) `bootstrap.sh` prints
nothing and fails with raw bash diagnostics; it does not use `lib/log.sh`. Fine for a build layer.
Once it sits on the launch path its failure must fail the launch in the same vocabulary as
`lib/log.sh`'s `die`, or §3 introduces a second failure dialect on the F-6 path.

---

**4. Dead scaffolding / premature abstraction — none found.** `image/.gitkeep` deleted per its own
stated condition; no stubs, flags, or shims; nothing left behind from the fix round (the old
`/home/hib/.hackinabox/bootstrap.sh` path survives only in this DEVLOG's append-only history, which
is correct). `bootstrap.sh` is one function and two inline steps — no abstraction grown ahead of a
second caller. `seed_claude_json`'s `CLAUDE_CONFIG_DIR` default (`:21`) is the right call and answers
the worker's open question (b): it keeps the script host-testable and is harmless when the ENV is
set.

**5. Gate coverage — intact, with one honest hole.** `image/bootstrap.sh` is in `SHELL_FILES`;
`test/image/bootstrap.bats` runs under `bats -r`; `gate-scope.bats` test 1 ("a script planted under
`image/` appears in gate scope") was already asserting this shape before the section landed. The hole
is that `image/Dockerfile` — the section's principal deliverable — has **no automated check at all**,
which the brief disclosed up front. A `hadolint` target would close it and would match this project's
"anything shell-shaped is gated the moment it appears" posture, but it adds a host dependency and a
gate mid-change. → `## NEXT`, Architect's call, not a §2 finding.

---

**6. Additions to the `2.6` list.** The reviewer's list is good on *build* risk and thin on *runtime*
risk. Six gaps, ranked by what would waste a Product Owner round trip.

- **A. Nothing on the list checks that the build-time bootstrap ran at all.** Docker does not
  guarantee `HOME` in a `RUN` after `USER`; `bootstrap.sh:20` fails loudly if it is unset, but no
  check confirms the four artifacts exist at the right paths. This is the single check that proves
  `2.4` and `2.5` landed, and it is missing.
- **B. Half of `2.6`'s literal wording has no check.** "Interactive-only setup does not run in
  command shells" appears nowhere in the list. `architecture-notes.md:145` verified it in the spike
  ("PS1 / bash_completion in tool shells — not loaded"); the handover dropped it.
- **C. The list tests a *simulated* installer.** The acceptance case is a real one. Run `nvm`'s own
  installer; that is the failure ADR-0005 was written for.
- **D. Exit-status hygiene.** After `nvm` appends, `.bashrc`'s last command is a trailing conditional
  (`[ -s "$NVM_DIR/bash_completion" ] && …`). `.bashrc` is now sourced via `BASH_ENV` by **every**
  non-interactive bash in the box. If a non-zero status from a `BASH_ENV` file can disturb a `bash
  -e` script, every scripted tool call in the box breaks in a way that reads as the tool's fault.
  One command to settle; expensive to diagnose later.
- **E. The real session path.** `docker exec bash -c` proves `BASH_ENV` works for a fresh shell.
  Claude Code's Bash tool runs commands through a **persistent** shell, so a tool installed
  mid-session may not resolve until the next session — which is fine (the spec's scenario is "*a
  later* shell" and "survives leaving and re-entering the box"), but it must be observed, not
  assumed, because it is the only path that actually matters.
- **F. Free de-risking for `3.1`.** The PO will have a live box in hand. Re-running
  `/usr/local/lib/hackinabox/bootstrap.sh` against it, *after* `nvm` has appended, settles finding 3a
  empirically before §3 is briefed, at the cost of one command.

**Copy-pasteable, in order. Expected result stated for each.**

*Build:*

```
make image
# → IMAGE_EXIT:0
```

*Image-only checks (no container kept):*

```
# A — the build-time bootstrap actually seeded /home/hib
docker run --rm hackinabox-base ls -a /home/hib /home/hib/.hackinabox /home/hib/.claude
# → /home/hib: .bashrc .bashrc.debian .claude .claude.json .hackinabox .local
# → .hackinabox: env.sh      .claude: .claude.json

# Installer pollution — settles the ordering question outright
docker run --rm hackinabox-base diff /etc/skel/.bashrc /home/hib/.bashrc.debian && echo STOCK-CLEAN
# → STOCK-CLEAN, no diff output

docker run --rm hackinabox-base ls -l /usr/local/lib/hackinabox/bootstrap.sh
# → -rwxr-xr-x 1 root root

docker run --rm hackinabox-base bash -c 'id -un; sudo -n true && echo SUDO-OK'
# → hib / SUDO-OK

docker run --rm hackinabox-base bash -c 'command -v claude; claude --version'
# → /home/hib/.local/bin/claude, a version, and NO three-line
#   "configuration file not found … a backup file exists" warning

docker run --rm hackinabox-base locale
# → no "Cannot set LC_*" warnings; LANG=en_GB.UTF-8
```

*Live box — this is `2.6` proper:*

```
docker volume create hib-verify
docker run -d --name hib-verify -v hib-verify:/home/hib hackinabox-base

# C — the real installer, then a FRESH non-interactive shell
docker exec hib-verify bash -c 'curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash'
docker exec hib-verify bash -c 'nvm --version'
docker exec hib-verify bash -c 'nvm install --lts'
docker exec hib-verify bash -c 'node --version'
# → a version from a shell that never existed when nvm was installed. THIS is 2.6 (i).

# B — interactive-only setup must NOT run in a command shell
docker exec hib-verify bash -c 'echo "PS1=[$PS1]"; type -t _completion_loader || echo NO-COMPLETION'
# → PS1=[]  and  NO-COMPLETION. THIS is 2.6 (ii).

# …and the converse: Debian's setup IS intact interactively
docker exec -it hib-verify bash
# → a coloured Debian prompt; Tab-completion works; `exit` when satisfied

# D — a trailing conditional in .bashrc must not poison scripted shells
docker exec hib-verify bash -c 'true'; echo "status=$?"
docker exec hib-verify bash -ec 'echo E-OK'
# → status=0  and  E-OK

# F — re-run bootstrap against the live volume (de-risks 3.1)
docker exec hib-verify bash -c 'md5sum ~/.bashrc ~/.bashrc.debian ~/.hackinabox/env.sh'
docker exec hib-verify /usr/local/lib/hackinabox/bootstrap.sh
docker exec hib-verify bash -c 'md5sum ~/.bashrc ~/.bashrc.debian ~/.hackinabox/env.sh; node --version'
# → identical checksums, node still resolves. If either differs, finding 3a is live.

# 1b — apt with no package lists
docker exec hib-verify bash -c 'sudo -n apt-get install -y libicu72'; echo "status=$?"
docker exec hib-verify bash -c 'sudo -n apt-get update && sudo -n apt-get install -y libicu72'; echo "status=$?"
# → first FAILS "Unable to locate package"; second succeeds. Informs 3.3's wording.

# E — the path that actually matters
docker exec -it hib-verify claude --dangerously-skip-permissions
#   in-session: ask it to run `node --version`  → resolves
#   exit, re-enter, ask again                   → still resolves
#   note whether login/trust prompts appear only once

docker rm -f hib-verify && docker volume rm hib-verify
```

Everything already on the reviewer's list (aarch64 apt/locale, BuildKit `--chmod`, installer landing
`claude` on `$PATH`, `~/.local/share/claude/versions/`) is covered by the block above.

---

**Verdict: Approve** `2.1–2.5`. No remediation block. The section stays open until the Product Owner
runs the above and confirms `2.6`. Findings 1a, 1b, 2a, 3a, 3b and 3c are §3-brief inputs — **3a and
3b should be settled before `3.1` is briefed**, since both change what `3.1` and `3.2` are. Finding
2b is a §5 input. Finding 5 (no Dockerfile linter) is `## NEXT`.

**[architect]** `2.6` — Product Owner ran the verification. **All substantive checks passed.**

- **`BASH_ENV` is honoured through `docker exec`'s non-interactive shell.** A line appended to
  `.bashrc` in the installer's style was resolved by a later `bash -c`. This is `2.5`'s central
  claim and the thing two earlier real sessions failed (`nvm` and the .NET SDK each installed
  cleanly and then vanished from `$PATH`). It now works.
- **`~/.bashrc.debian` contains only Debian's stock body** — closing the reviewer's open risk that
  the native Claude Code installer might write to `.bashrc` before `bootstrap.sh` splits it, which
  would have stranded those lines behind the interactive guard.
- `sudo` passwordless, `claude --version` on `PATH`, `bootstrap.sh` present at
  `/usr/local/lib/hackinabox/` as root-owned `0755`.
- **`COPY --chmod=0755` did not error** — BuildKit is active by default on this host, so the
  fallback (plain `COPY` + `RUN chmod`) is not needed.

**One check failed, and the defect was in my instructions, not the image.** I wrote
`docker exec -u hib hib-verify cat ~/.claude.json` — unquoted, with no `bash -c`. The Product
Owner's zsh expanded `~` **on the host** before `docker exec` ran, so `cat` was invoked inside the
container against `/Users/rendle/.claude.json`, a path that exists only on the host. The other `~`
uses in the same list survived only because they sat inside single-quoted `bash -c '…'`, where the
host shell never touched them.

**This is task `4.2a` happening for real**, in an Architect-written command, before any launcher code
exists to get it wrong: *"Never pass an unexpanded `~` across the boundary."* Worth recording as
evidence rather than as an embarrassment — the task was written from the reviewer's forward-looking
note in §1, and it has now cost a round trip in §2. It stops being theoretical.

Two consequences, both carried to `## NEXT`:

- **§4's brief cites this incident.** `4.2a` is not a style rule; the failure mode is silent when the
  host path happens to exist, and this time it only surfaced because `/Users/rendle` is absent inside
  the box. A host path that *does* exist in both places would have produced a confident wrong answer.
- **§8's docs, and any verification instructions we hand the Product Owner, must quote container-side
  paths absolutely or wrap them in `bash -c '…'`.** I got this wrong in four commands out of five.

`2.6` is not ticked yet — awaiting the corrected `cat` result.

**[architect]** Corrected command returned `{}`. **`2.6` verified in full and ticked** — every check
in the list passed against a live container, and the one failure was traced to my instruction, not
the image.

Section 2's code is complete and its runtime behaviour is confirmed on the real target. The image
does the thing the whole change exists to make possible: a session can install a toolchain and the
box's tool shells will find it.

**[architect]** Supervisor's six additional `2.6` checks all run by the Product Owner, all passing.
**`2.6` ticked, in full this time. Section 2 is closed.**

- **B — 2.6's actual second half**, which my original handover omitted: `PS1` empty and
  `_completion_loader` absent in a command shell. Debian's stock body does not leak out from behind
  the interactive guard. The task's literal wording is now verified rather than reasoned about.
- **C** — the *real* `nvm` installer, not my simulated append: installs and resolves.
- **D** — `bash -c 'true'` → 0 and `bash -ec 'echo E-OK'` → `E-OK`. `.bashrc` is now sourced by every
  non-interactive bash via `BASH_ENV`, so a trailing conditional in it could have poisoned every
  command's exit status. It does not.
- **F** — re-ran the bootstrap against the live volume *after* `nvm` had appended: checksums
  unchanged, `nvm` still resolving.

**What F does and does not settle, precisely.** It proves the presence-only guard is a correct no-op
on the **happy path** — an already-restructured box with tool lines appended is not damaged by a
re-run, which is the case §3 will hit on virtually every start. It does **not** touch the supervisor's
finding `3a`, which is about the **interrupted** path: `image/bootstrap.sh:66`'s `cp` and `:71`'s
`cat >` are not atomic against a persisted volume, so a container killed between them leaves
`.bashrc.debian` present and `.bashrc` stock-or-truncated, after which the guard skips forever and
the box is permanently and silently without `BASH_ENV` coverage. No amount of happy-path testing
reaches that. §3 still needs the marker-based guard and the `tmp` + `mv -f` write.

Being explicit about the limit because the opposite mistake — reading a green happy-path result as
covering the failure path — is the mistake this change has now made twice at the gate layer.

**Section 2 closed.** Supervisor `Approve` on `2.1–2.5`; `2.6` confirmed by the Product Owner.
Blocks landed: `8ca1a5a` (code), `ee9616c` + this commit (verification record).
