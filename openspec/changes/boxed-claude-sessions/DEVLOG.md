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
