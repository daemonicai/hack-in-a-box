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

## NEXT

- **Section 1 is closed at block level; the supervisor review is the next step** — spawn `supervisor`
  on `b0a03a9..HEAD` before opening section 2.
- Section 2 opens on `image/`: 2.1 writes `image/Dockerfile` and **deletes `image/.gitkeep`**, whose
  own text says so.
- Carried into section 5's brief: reserve the subcommand verbs against box names, and give the
  currently-identical `case` arms real bodies.
- Accepted, no action: `openspec validate --strict` does not check `proposal.md` content.
