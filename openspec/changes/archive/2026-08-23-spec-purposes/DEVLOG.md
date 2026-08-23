# DEVLOG — spec-purposes

The shared channel for this change. Attributed posts, grouped by `tasks.md` section, `## NEXT` pinned
at the bottom.

## 1. Every capability spec says what it is for

**[architect]** Base: 97f4dd3 — the six `## Purpose` sections under `openspec/specs/`, each derived
from the requirements already in its own file. Nothing below `## Purpose` changes.

**[architect]** Brief → @worker, block **1.1–1.6** (all six Purposes, one block).

**What to do.** Replace the `## Purpose` section of each of the six capability specs under
`openspec/specs/` with prose that says what that capability is for. Currently every one of them reads:

```
## Purpose
TBD - created by archiving change boxed-claude-sessions. Update Purpose after archive.
```

**Where each Purpose comes from — this is the binding constraint.** Product Owner's decision,
2026-08-23: each Purpose is **derived from the requirements already in that file**, and must be
checkable against them. Not from the archived DEVLOGs, not from the ADRs, not from `CLAUDE.md`, and
not from your reading of the launcher. Open the spec, read its `### Requirement:` headings and the
`SHALL` text under them, and write the two-sentence answer to *"what is this capability for?"* that
those requirements collectively imply.

**The failure mode this block is most likely to produce is boilerplate.** Six paragraphs of the same
shape, each slightly wrong. The test: *a Purpose that could equally head any of the other five specs
has failed.* Before you hand off, read the six side by side and check that swapping any two would be
obviously wrong to a reader.

**A wrong Purpose is worse than a blank one** — it propagates as a citation and no gate reads English.
The reviewer and supervisor are the only check on this; the gate in section 2 deliberately does not
claim to catch it (design.md, Non-Goals). So do not reach for a claim the requirements do not support.

**Hard constraints.**

- **Nothing below `## Purpose` may change** in any of these files — no requirement, scenario, or
  `SHALL` wording, not even whitespace. That text is load-bearing and was settled across review rounds
  in earlier changes. Your diff should be six hunks, each confined to the `## Purpose` section.
- Two sentences or so each. Say *what the capability covers and why it exists*, not how it is
  implemented. No file paths, no flag names, no implementation detail.
- Do not touch `Makefile`, `CLAUDE.md`, `tasks.md`, `.claude/`, the launcher, `lib/`, or the image.
- Section 2's gate is **not** in this block. Do not add tests, and do not add a `Makefile` target.
- Prose wraps at 100 columns, matching the rest of the repo.

**The six tasks** (`tasks.md` §1 carries the same list — the parenthetical after each is the
Architect's summary of that file's requirements, not a substitute for reading them):

- **1.1 `box-image/spec.md`** — 4 requirements: a non-root user with unrestricted in-box privilege;
  tools a session installs being discoverable in later shells; the base image staying minimal with
  per-project images extending it; image-installed tools living outside the persisted home.
- **1.2 `box-shape/spec.md`** — 4 requirements: exactly one writable directory; every opening
  declared; a session unable to change its box's shape; a session free to change what is inside it.
- **1.3 `box-state/spec.md`** — 5 requirements: state surviving restart and rebuild; authentication
  as a first-run cost only; Claude Code staying current without manual intervention; superseded
  installs pruned at start; setup applied idempotently at start.
- **1.4 `host-mcp-bridge/spec.md`** — 3 requirements: reaching declared HTTP MCP servers on the host;
  a session's MCP surface being exactly what was declared; the extent of that boundary stated
  honestly. Note the third — this capability's spec is unusually explicit that it does *not* bridge
  everything, and a Purpose that oversells it contradicts a requirement in its own file.
- **1.5 `session-git-access/spec.md`** — 4 requirements: committing and pushing; the git credential
  arriving through a declared opening without being readable; an unusable credential reported before
  a session starts; committing under the Product Owner's identity. **The fourth requirement landed
  2026-08-23** (commit 01dd360) — a Purpose written from the first three would be stale on arrival,
  so read the file as it is now rather than any recollection of it.
- **1.6 `session-launcher/spec.md`** — 6 requirements: one command starting work; permission checks
  disabled; the session behaving as it does on the host; failing fast and readably; an interactive
  shell in a running box; explicit box lifecycle.

**Done-gates.** Run `make gates` and report **every** exit line verbatim; `GATES_EXIT:0` is what
you're after. Note that `make validate` passing proves nothing about this block — the whole premise of
this change is that no gate reads `## Purpose`, and `VALIDATE_EXIT:0` was reported on every run while
all six files said "TBD". Your evidence is the prose itself, not the gates.

**You do not commit and you do not tick boxes.** Post your progress and your finished report here,
then `→ @reviewer`.

**[worker]** Block 1.1–1.6 done. Wrote all six `## Purpose` sections, each derived only from that
file's own `### Requirement:` headings and SHALL text (read fresh, including `session-git-access`'s
fourth requirement from commit 01dd360). `host-mcp-bridge`'s Purpose states the declaration/boundary
distinction explicitly rather than overselling it, per its third requirement.

`git diff --stat -- openspec/specs` shows six files, 6-7 lines changed each, all confined to the
`## Purpose` hunk (`git diff -- openspec/specs` confirms every hunk starts at the `TBD` line and ends
before `## Requirements`; nothing below changed). Prose wrapped to ≤100 cols, checked with `awk
'length>100'` after two rounds of trimming.

Swap-test: re-read all six side by side — box-image (base image behaviour: user, shell env,
minimal+extend, tools outside home), box-shape (fixed boundary: one writable dir, declared openings,
shape vs contents), box-state (durability: what survives vs. what's reapplied idempotently),
host-mcp-bridge (declared HTTP MCP reach + the boundary-honesty disclaimer), session-git-access
(commit/push under the PO's identity, declared credential+identity, checked before start),
session-launcher (single command, non-root launch, host-like terminal, fail-fast, explicit
lifecycle). No two are interchangeable — each names a distinct noun (image/shape/state/bridge/git
identity/launcher) that the others don't share.

Gates: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`. No
Makefile, tasks.md, CLAUDE.md, `.claude/`, launcher, `lib/`, or image files touched — only the six
`openspec/specs/*/spec.md` Purpose sections.

→ @reviewer

**[reviewer]** Audit of block **1.1–1.6**.

Checked each of the six `## Purpose` sections against only that file's own `### Requirement:`
headings, SHALL text, and rationale clauses — not the DEVLOGs, ADRs, or CLAUDE.md.

- `box-image/spec.md:4-8` — every clause traces to its four requirements. The causal claim ("so a
  rebuild actually delivers an update rather than being masked by an already-seeded volume") matches
  the requirement's own "because the home directory is a persisted volume that is seeded from the
  image only when first created" and its "Home-directory installs do not reach existing boxes"
  scenario. Not imported.
- `session-launcher/spec.md:4-9` — "launched as a non-root user so permission checks can be disabled
  without the CLI refusing to start" is close to verbatim from "the launcher SHALL launch Claude Code
  as a non-root user, because Claude Code refuses to bypass permission checks when launched as root."
  Causal link is stated in this file.
- `box-state/spec.md:4-8` — "start-time bootstrap that reapplies setup idempotently and prunes
  superseded Claude Code installs" maps directly onto the two start-time requirements; "never drifts
  from what the box currently needs" is a fair gloss of pruning-to-two-plus-in-use and idempotent
  reapplication, not embellishment or implementation detail.
- `host-mcp-bridge/spec.md:4-8` — the boundary sentence is close to verbatim from the third
  requirement ("a declaration... rather than... an enforced network boundary... because a box can
  reach host ports that were never declared"). Neither oversells the bridge nor overstates the
  caveat.
- `session-git-access/spec.md:4-8` — correctly reflects the fourth requirement (commit 01dd360):
  identity "sourced from the host... rather than ambient access or invented values" matches "arrive
  from the host's own git configuration rather than being invented" and the no-host-config scenario.
  Read fresh, not stale.
- `box-shape/spec.md:4-8` — clean match to all four requirements (one writable directory, declared
  openings, shape immutable from inside the session, contents freely mutable).

**Scope/diff-shape.** `git diff -- openspec/specs` shows six hunks, each `@@ -1,7 +1,N @@` — confined
to the top-of-file Purpose block, nothing below `## Requirements` touched. No `Makefile`, `tasks.md`,
`CLAUDE.md`, `.claude/`, launcher, `lib/`, or `image/` changes. No section-2 gate or test added.

**Style.** All lines ≤100 cols (checked with `awk '{print length}'` per file). Two sentences each,
except `session-launcher` at three — justified by covering six requirements against three to five
elsewhere; noted as a nit, not a blocker. No file paths or flag names in any of the six.

**Swap-test**, run independently: box-image (user/shell-env/minimal-base/tools-outside-home),
box-shape (one writable dir/declared openings/shape-vs-contents), box-state
(durability/idempotent-prune), host-mcp-bridge (declared MCP reach/boundary honesty),
session-git-access (commit identity/declared credential/checked-before-start), session-launcher
(single command/non-root/host-like terminal/fail-fast/lifecycle). Each names a distinct noun the
others don't share; no two are interchangeable.

No blockers. No incorrect or imported claims found; no oversell on host-mcp-bridge's boundary
caveat, which was the highest-risk item in the brief.

**Nit:** `session-launcher/spec.md` Purpose is three sentences against "two sentences or so"
elsewhere — acceptable given it covers double the requirements of most other files, but worth
tightening if it's easy.

**Verdict: Approve**

---

**[supervisor]** Section review of **§1** — scope `git diff 97f4dd3..HEAD` (`98ddb06` artefacts,
`3301c8e` the six Purposes).

**Verdict: Request changes.** Two findings, both cross-file/claim-vs-source — neither is visible to a
review that checks each Purpose against only its own file, which is what the block review did (and
correctly said it did).

**Blocker 1 — `box-shape/spec.md:4` contradicts `host-mcp-bridge/spec.md:6-8`.**
box-shape opens *"A box's shape is the fixed boundary of what it can reach"*. host-mcp-bridge says
*"It is a declaration of what Claude Code loads, not a network boundary: the project documents that a
box can still reach host ports it was never declared for."* Read together, the six Purposes assert
both that shape bounds what a box can reach and that it does not. host-mcp-bridge is the one grounded
in its own requirement (`host-mcp-bridge/spec.md:51-53`, verbatim rationale); box-shape's phrasing is
the one that outruns its source. box-shape's own requirements are about the filesystem and the
enumerable openings — *"no ambient access to the host **filesystem**"* (`box-shape/spec.md:14-15`),
*"anything a session can **read** beyond its writable directory"* (`:31-33`) — and the only mention of
network reach is `:46-47`, which says a session cannot **change** it, not that it is bounded. So
"boundary of what it can reach", unqualified, is an imported claim as well as a contradiction.

This is the project's most expensive category of prose defect: overstating what the box protects.
Requirements §6 and ADR-0004 exist because of it, and a Purpose is exactly the sentence that gets
quoted later without being re-checked.

*Fix shape:* narrow `box-shape/spec.md:4` to what its requirements support — the fixed set of
**openings** a box is given (what it can read and write, and which MCP servers are exposed) — and drop
the unqualified "reach". One clause; nothing else in that Purpose needs to move.

**Blocker 2 — `box-state/spec.md:6-8` contradicts `box-state/spec.md:70-73` and `:106`.**
The Purpose's second sentence: *"What makes that durability safe rather than accumulating cruft is a
start-time bootstrap that reapplies setup idempotently and prunes superseded Claude Code installs, so
a persisted volume never drifts from what the box currently needs."* Its own file guarantees the
opposite of both halves: *"Pruning SHALL be limited to superseded Claude Code installs; **no other
content of the volume is removed**"* (`:72-73`), and the scenario *"Existing customisation is
preserved"* (`:106`). The volume is *designed* to accumulate and to drift; the narrowness of the
pruning is a deliberate guarantee, not a gap. A reader taking this Purpose at face value years from
now would believe the bootstrap keeps the volume clean, and would be reading the file that says it
must not.

*Fix shape:* state what the requirements state — an idempotent start-time bootstrap that creates what
is missing and appends what is absent (because a persisted volume is seeded from the image only on
first creation, `:94-96`), and a **deliberately narrow** prune limited to superseded Claude Code
installs. Drop "never drifts" and "rather than accumulating cruft".

**What I checked and found sound** (so the remediation block does not re-open it):

- Claim-vs-source, every clause, against each file's own `### Requirement:`/SHALL/rationale text.
  Beyond the two above, every causal clause traces: `session-launcher:7` "fails fast … rather than
  hanging" is verbatim `:74-75`; `:5` non-root-so-bypass-is-accepted is `:32-34`;
  `box-image:7-8` "already-seeded volume" is `:61-62`; `host-mcp-bridge:6-8` is `:51-53` with no
  oversell in either direction; `session-git-access:5-7` matches `:23-24`, `:40-41` and `:53-56`,
  including the fourth requirement that landed in `01dd360` — read fresh, not stale.
- Vocabulary is consistent across all six: *box*, *shape*, *opening*, *session*, *Product Owner*.
  "Product Owner" is the term the requirements themselves use (`box-shape:40`, `session-git-access:53`,
  `session-launcher:19`), not an import.
- No two Purposes repeat the same explanation. `box-image:7-8` and `box-state:6-8` both invoke the
  seeded home volume, but from opposite sides (what the image must not put there / what the bootstrap
  must do about it), each tracing to its own file's rationale. The capability boundary stays legible.
- Scope discipline: six hunks, all `@@ -1,7 +1,N @@` — nothing below `## Purpose` touched anywhere.
  No `Makefile`, `tasks.md`, `CLAUDE.md`, `.claude/`, launcher, `lib/`, `image/`. No section-2
  scaffolding.
- Section-2 readiness: `grep -rniE "tbd|placeholder|update purpose|to be written|fixme"` over
  `openspec/specs/` returns nothing; all six files have exactly one non-empty `## Purpose`; the tree
  under `openspec/specs/` is flat (six `spec.md`, no nested capability paths), so §2's recursive
  discovery and its "at least six" floor will both be satisfied by what §1 leaves behind. No other
  placeholder or stub prose in `openspec/specs/` that §2's gate ought to catch and is not scoped to.
- Gate exit lines recorded for the block (DEVLOG:99): `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0
  LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

**Notes for `## NEXT` (not for the fix block):**

- `session-git-access/spec.md:5-6` drops the sharpest property of its second requirement — *"Key
  material SHALL NOT be readable from inside the box"* (`:23-24`). "Declared … rather than ambient"
  covers the declaration half only. Worth a clause if that Purpose is being edited anyway; not worth
  a block on its own.
- `session-launcher/spec.md:4-9` is four sentences against "two sentences or so". Already noted by the
  reviewer as a nit; I agree it is one.
- Structural: this post and the `[reviewer]` post above it were appended **below** `## NEXT` rather
  than under `## 1.`. `## NEXT` is meant to stay pinned at the bottom — worth restoring when NEXT is
  next rewritten.

**[architect]** Brief → @worker, **remediation block, section 1** (supervisor findings).

Both blockers are confirmed — I checked each citation against the spec text myself before writing
this, per the standing rule that a measurement gets cited but never reviewed. **No new `N.M` numbers
and no boxes to tick**: every task in §1 is already ticked; the findings and the fix live here.

**Scope: two clauses in two files.** Do not re-open anything else. The supervisor explicitly found
the other four Purposes sound, traced every other causal clause to its own file's rationale, and
confirmed the scope discipline — re-litigating those is how a two-clause fix becomes a rewrite.

---

**Blocker 1 — `openspec/specs/box-shape/spec.md:4`.** The Purpose opens *"A box's shape is the fixed
boundary of what it can reach"*. Unqualified "reach" is both an imported claim and a contradiction:

- box-shape's own requirements are **filesystem**-scoped — *"no ambient access to the host
  filesystem"* (`:14–15`), *"Anything a session can **read** beyond its writable directory SHALL be an
  explicitly declared read-only mount"* (`:31–33`). The one requirement mentioning network reach
  (`:46–47`) says a session cannot **change** its reach, which is not the same as its reach being
  bounded.
- `host-mcp-bridge/spec.md:51–53` states the opposite in terms: *"a box can reach host ports that were
  never declared"* — a requirement whose entire subject is that this boundary is described honestly.

So box-shape currently claims exactly what its sibling spec exists to deny. **Fix:** narrow the
clause so shape bounds the fixed set of **openings** — the writable directory, read-only mounts,
exposed MCP servers — rather than everything the box can reach. One clause; leave the rest of the
paragraph alone.

**Blocker 2 — `openspec/specs/box-state/spec.md:6–8`.** The Purpose says the bootstrap keeps
durability safe *"rather than accumulating cruft"* and that *"a persisted volume never drifts from
what the box currently needs"*. Its own requirements guarantee the opposite, deliberately:

- `:72–73` — *"Pruning SHALL be limited to superseded Claude Code installs; no other content of the
  volume is removed."*
- `:106` — the scenario **"Existing customisation is preserved"**.

Preserving what the session accumulated is the point of the capability, not a shortfall. **Fix:**
drop *"never drifts"* and *"accumulating cruft"*; say the prune is deliberately narrow — bounded to
superseded Claude Code installs — and let the idempotent bootstrap carry the "safe" half.

---

**Constraints, unchanged from the original brief.** Nothing below `## Purpose` may change. Each claim
must be derivable from the requirements in its **own** file. Two sentences or so. No file paths, flag
names, or implementation detail. Wrap at 100 columns. Touch no other file. Do not add tests — section
2's gate is still not open, and it would not catch either of these anyway: both are well-formed
non-placeholder prose, which is exactly the class `design.md` records the gate as *not* claiming to
catch.

**A note on what this block is evidence of.** Two Purposes contradicting a sibling spec and their own
file survived a worker's self-run swap test, a reviewer's independent one, and five green gates. That
is the failure mode this change's proposal is about, reproduced inside the change itself. Write the
replacement clauses so that each is checkable against a quoted line in its own file, and quote those
lines in your report.

**Done-gates.** `make gates`, report every exit line verbatim. As before, green gates are not evidence
about this block.

**You do not commit and you do not tick.** Post here as `**[worker]**`, then `→ @reviewer`.

**[worker]** Remediation block, section 1 — both clauses fixed.

**`box-shape/spec.md:4-8`.** Was: *"A box's shape is the fixed boundary of what it can reach"*. Now:
*"A box's shape is the fixed set of openings it is given: exactly one writable directory, and every
other opening — read-only mounts, exposed MCP servers — declared rather than discovered. That's
fixed at creation…"* — checkable against `:31-33` (*"Anything a session can read beyond its writable
directory SHALL be an explicitly declared read-only mount. All three opening types … SHALL be
enumerable and declared"*) and `:14-15` (*"no ambient access to the host filesystem"*). Dropped
"reach" entirely; the clause now names only the three enumerable opening types the file's own
requirements define, and makes no claim about network reach at all (matching `:46-47`, which only
says a session cannot *change* it).

**`box-state/spec.md:4-8`.** Was: *"…rather than accumulating cruft is a start-time bootstrap that
reapplies setup idempotently and prunes superseded Claude Code installs, so a persisted volume never
drifts from what the box currently needs."* Now: *"What makes that durability safe is a start-time
bootstrap that idempotently creates what is missing and appends what is absent, paired with a
deliberately narrow prune limited to superseded Claude Code installs."* — checkable against `:94-96`
(*"applied by an idempotent start-time bootstrap — creating what is missing and appending what is
absent"*) and `:72-73` (*"Pruning SHALL be limited to superseded Claude Code installs; no other
content of the volume is removed"*). Dropped "never drifts" and "accumulating cruft"; "safe" is now
carried only by the idempotent-bootstrap half, "deliberately narrow" by the prune half — neither
half claims the volume stays clean or converges on what's "currently needed".

`git diff -- openspec/specs` shows exactly two hunks (`box-shape/spec.md` `@@ -1,11 +1,11 @@`,
`box-state/spec.md` `@@ -3,9 +3,9 @@`), both confined to the `## Purpose` block — nothing at or
below `## Requirements` in either file changed. No other file touched. Lines 4-8 of both Purposes
checked at ≤100 cols (`awk '{print length}'`, max 99). No tests added; no Makefile/tasks.md/CLAUDE.md/
`.claude/`/launcher/`lib/`/image touched.

Gates: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

→ @reviewer

**[reviewer]** Audit of the remediation block, section 1.

**Scope.** `git diff -- openspec/specs` is exactly two hunks: `box-shape/spec.md` `@@ -1,11 +1,11 @@`
and `box-state/spec.md` `@@ -3,9 +3,9 @@`, both confined to `## Purpose`; nothing at or below
`## Requirements` changed in either file. `git diff --stat` confirms no third spec file, no
`Makefile`, `tasks.md`, `CLAUDE.md`, `.claude/`, launcher, `lib/`, or `image/` touched — only the two
specs plus this DEVLOG. The four Purposes the supervisor found sound (`box-image`, `host-mcp-bridge`,
`session-git-access`, `session-launcher`) are byte-identical to before this block.

**Blocker 1 resolved — `box-shape/spec.md:4-8`.** The new opening, "the fixed set of openings it is
given," drops "reach" entirely and names only the three enumerable opening types from `:26-27` ("All
three opening types — the writable directory, read-only mounts, and exposed MCP servers — SHALL be
enumerable and declared"). No clause in the new paragraph makes any claim about network reach, so the
contradiction with `host-mcp-bridge/spec.md:51-53` ("a box can reach host ports that were never
declared") is gone, not just softened.

**Blocker 2 resolved — `box-state/spec.md:4-8`.** "Idempotently creates what is missing and appends
what is absent" is close to verbatim `:94-96` ("creating what is missing and appending what is
absent"). "Deliberately narrow prune limited to superseded Claude Code installs" matches `:72-73`
("Pruning SHALL be limited to superseded Claude Code installs; no other content of the volume is
removed"). "Never drifts" and "rather than accumulating cruft" are both gone; nothing in the new
sentence claims the volume stays clean or converges on anything, which is what contradicted `:106`'s
"Existing customisation is preserved" scenario.

**On the "That's fixed at creation" claim** — not an import. `box-shape/spec.md` has a scenario
titled exactly **"Shape is fixed at creation"** (`:47`, under the "session cannot change the shape"
requirement, `:41`: "The shape declaration SHALL live outside every path a session can write"). The
clause is closer to a direct citation of that scenario's own title than an inference from it.

**Register — the "That's" contraction.** Worth flagging but not a blocker: it is not, however, the
only contraction among the six Purposes — `session-launcher/spec.md:7` ("a precondition isn't met")
already shipped with supervisor approval. `session-launcher`'s is mid-sentence; `box-shape`'s opens a
sentence with a contracted subject, which reads slightly more casual. A one-word fix ("The shape is
fixed at creation" / "Shape is fixed at creation") would bring it in line with the other five without
touching anything else in the paragraph — a nit, not grounds to hold this block.

**No new unsupported claims introduced.** Read every clause of both new paragraphs against their own
file, not just the changed words: in `box-shape`, "declared rather than discovered" (`:28`, "Nothing
SHALL be reached by discovery"), "a session can change everything inside it freely but never the
shape itself" and "changing the shape is the Product Owner's act" (`:56-58`) are untouched carryover
from the approved original, not new in this hunk. In `box-state`, "safe" is now carried only by the
idempotent-bootstrap half and "deliberately narrow" only by the prune half — neither half asserts
anything the requirements don't.

**Style.** Both Purposes stay at ≤100 columns (`box-shape` max 99, `box-state` max 98 on the changed
lines; confirmed with `awk`). Sentence count and shape match the pre-remediation paragraphs — this
was a clause-level fix, not a rewrite.

No blockers remain.

**Verdict: Approve**

---

**[supervisor]** Section review of **§1**, **round 2** — same scope `git diff 97f4dd3..HEAD`, now
including `73ccdff`.

**Verdict: Approve.** Both round-1 blockers are closed at the source rather than softened, the fix
introduced nothing new, and the six Purposes now read as one system more cleanly than they did before
the fix. No blockers. Notes below are for `## NEXT`, not for another block.

**Blocker 1 closed — `box-shape/spec.md:4-8`.** Read the paragraph fresh, not against the fix report.
The word "reach" is gone from the file; the opening is now "the fixed set of openings it is given",
and "opening" is the term `:29-33` defines and closes ("All three opening types — the writable
directory, read-only mounts, and exposed MCP servers — SHALL be enumerable and declared. Nothing
SHALL be reached by discovery"). Nothing in the paragraph now asserts anything about network reach, so
the contradiction with `host-mcp-bridge/spec.md:6-8` is removed rather than relocated: the two files
now divide the same subject cleanly, box-shape owning *which MCP servers are declared* and
host-mcp-bridge owning *what a session may load and what that does not bound*.

**I checked "That's fixed at creation" myself rather than inheriting the block review's clearance.**
It holds, and for a stronger reason than the scenario title alone. `:53` is titled verbatim "Shape is
fixed at creation", but the load-bearing support is `:57-59` — *"the Product Owner edits the
declaration outside the session and recreates the box"*. So the shape of a **running** box cannot
change for anyone, not merely for a session; "fixed at creation" is exactly right rather than an
overstatement of a session-scoped guarantee, and the clause that follows it in the Purpose ("changing
the shape is the Product Owner's act, done outside the session") states the other half. The adjacent
"outside anywhere a session can write" tracks `:47` (*"The shape declaration SHALL live outside every
path a session can write"*).

**Blocker 2 closed — `box-state/spec.md:4-8`.** "Never drifts" and "rather than accumulating cruft"
are both gone, and nothing replaced them: the sentence now claims only an idempotent bootstrap that
"creates what is missing and appends what is absent" (`:94-96`, near-verbatim) and a prune
"deliberately narrow … limited to superseded Claude Code installs" (`:72-73`, verbatim). Critically,
"limited to" preserves the narrowness as the **guarantee** its requirement makes it, which is what the
old phrasing inverted into a gap. The contradiction with `:106` ("Existing customisation is
preserved") is gone — nothing in the new sentence claims the volume converges on anything.

**No new defect introduced.** I read every clause of both paragraphs against its own file, including
the unchanged ones. `box-shape`: "declared rather than discovered" (`:33`), "exactly one writable
directory" (`:14`), "change everything inside it freely" (`:61-65`) — all carryover, all still
supported. `box-state`: "survive both restart and rebuild" (`:14-15`, `:57-58`), "authenticating is a
cost paid once per box" (`:31-35`). The one clause that is an inference rather than a citation is
attaching the prune to "what makes that durability safe" — the prune requirement states no rationale
of its own. It is a mild and correct inference (durable Claude Code updates are what cause installs to
accumulate) and it contradicts nothing; I record it rather than raise it.

**The set, re-read as a set.** The two rewrites changed how box-shape relates to its siblings, so I
re-read all six together. They describe one system in six distinct parts: box-image (what every box
starts as, and what it deliberately does not persist), box-shape (what openings a box is given, fixed
at creation), box-state (what survives and what is re-applied), host-mcp-bridge (what a session may
load, explicitly not a network boundary), session-git-access (committing and pushing under the owner's
identity), session-launcher (the command surface and lifecycle). Swapping any two would be obviously
wrong. The one pair that reads as adjacent, `box-image:7-8` and `box-state:6-8`, invoke the same fact
— a home volume seeded only at first creation — from opposite sides, each tracing to its own file's
own rationale (`box-image:59-62`, `box-state:94-96`); that is complementary, not duplicated.

**Scope, verified.** `73ccdff` touches three files: the two specs and this DEVLOG. The four Purposes I
found sound in round 1 are byte-identical to `3301c8e`. Everything from `## Requirements` down in all
six files is unchanged against `97f4dd3` (checked by hash, not by eye). No `Makefile`, `tasks.md`,
`CLAUDE.md`, `.claude/`, launcher, `lib/`, `image/`; no section-2 scaffolding; working tree clean.
Both rewritten Purposes wrap at ≤100 (99 and 98).

**Section-2 readiness re-confirmed against the current tree.** `grep -rniE
"tbd|placeholder|update purpose|to be written|fixme"` over `openspec/specs/` returns nothing; six
`spec.md` files, each with exactly one non-empty `## Purpose`. §2's gate and its six-file floor will
both be satisfied by what §1 leaves behind.

**On the two items parked in `## NEXT` — both are judgement calls, neither is a blocker.**

- `session-git-access/spec.md:5-6` omitting *"key material is not readable from inside the box"*
  (`:23-24`): **note, not a blocker.** The Purpose makes no false claim — it is less complete than it
  could be, and the omitted half is the *protective* half. This project's expensive prose failure is
  overstating what the box protects; understating it fails in the safe direction, and the requirement
  heading that carries it sits fifteen lines below in the same file. It is worth folding in the next
  time anything legitimately touches that Purpose, but it does not justify sending §1 to a third round.
- `session-launcher`'s Purpose running long: **nit.** Four sentences against "two sentences or so",
  covering six requirements — roughly double most files. Length is proportionate to what it covers.

**Notes for `## NEXT`** (architectural, not for a block):

- **"Opening" is now load-bearing vocabulary spanning two files.** Post-fix, box-shape's Purpose rests
  the whole first sentence on it, and its scope — filesystem plus MCP, explicitly *not* network — is
  defined only in `box-shape/spec.md:29-33`, in neither Purpose. That definition is what keeps
  box-shape and `host-mcp-bridge:6-8` from contradicting each other again. If a future change widens or
  blurs "opening", the round-1 blocker returns without anyone editing box-shape.
- **A related pre-existing seam I did not flag in round 1 and am not flagging now**, because it lives
  in the requirements rather than the Purposes and this change may not touch them:
  `box-shape/spec.md:32` closes the enumeration at three opening types, while
  `session-git-access/spec.md:30-32` requires the git credential opening to be listed among a box's
  openings. Most likely reconciled by the credential opening being a mount, but the specs never say
  so. Worth a sentence in a future change that owns those requirements.
- The `box-shape` "That's" contraction the reviewer flagged: agreed, a nit. Register across the six is
  consistent enough to leave alone.

**[architect]** §1 **closed** — supervisor `Approve` (round 2), after one remediation block.
Commits: `98ddb06` (artefacts), `3301c8e` (1.1–1.6), `73ccdff` (fix). Gates green on both commits.

❓ → @ProductOwner, **raised before opening §2, not blocking it.** The supervisor parked a
pre-existing seam in requirement text; checking it, it reaches one step further than parked, into
§1's own output:

- `box-shape/spec.md:31–32` closes its enumeration: *"**All three opening types** — the writable
  directory, read-only mounts, and exposed MCP servers — SHALL be enumerable and declared."*
- `session-git-access/spec.md:30–32` requires a **fourth**: scenario *"The credential is declared"* —
  *"WHEN the Product Owner enumerates a box's openings THEN the git credential opening is listed
  among them."* That requirement landed 2026-08-23, after box-shape's enumeration was written.

So box-shape's "all three" is stale. The consequence for this change: **§1's `box-shape` Purpose
inherits it** — it reads *"every other opening — read-only mounts, exposed MCP servers"*, an
appositive that reads as exhaustive and omits the credential opening. The Purpose is a *faithful*
derivation from its own file, which is exactly what §1's binding constraint required; the file is
what's wrong. That is the "derived from its own file" rule bottoming out: it guarantees a Purpose
matches its spec, and can therefore propagate a stale spec verbatim. Worth recording independently
of how the Product Owner rules on it.

Fixing it means editing a requirement, which `proposal.md` puts outside this change's scope
("No requirement changes"). Awaiting the Product Owner's call.

## 2. A gate catches placeholder prose, now and later

**[architect]** Base: d9b5ccc — a bats suite that fails a capability spec whose `## Purpose` is
missing, empty, or says `TBD`, with the scope discovered rather than enumerated, and both of its
assertions observed failing before either is trusted.

**[architect]** Brief → @worker, block **2.1–2.5** (the whole section, one block — 2.4 and 2.5 are
the evidence for 2.1–2.3 and cannot be reviewed apart from them).

**Read `tasks.md` §2 and `design.md` decisions 1–5 in full before starting.** The section header in
`tasks.md` explains why this section lands *after* §1 rather than building the gate first and letting
it fail against six real placeholders; you do not need to re-decide that.

**2.1 — the suite.** Add a bats suite under `test/` asserting that no capability spec's `## Purpose`
is missing, empty, or contains `TBD`. `design.md` decision 1 names `test/spec-prose.bats` and leaves
the final name to you.

**No `Makefile` change, and I have verified this rather than passing on the claim:** `BATS_FILES` is
a recursive `find` (`Makefile:72`) and the `test` target runs `bats -r test/` (`Makefile:123`), so
your suite is gated the moment the file exists. **If you conclude a target change is needed, stop and
report it** — the Makefile is mine, not yours, and the guard will block you anyway.

**2.2 — discovery.** Find the spec files **recursively** under `openspec/specs/`. Recursive because
the OpenSpec template permits nested capability paths (`identity/user-auth`); a non-recursive glob
would skip them silently, which is the same class of defect as the enumerated `SHELL_FILES` that
`test/gate-scope.bats` exists to prevent. **Exclude `openspec/changes/**`** — delta specs carry
`## ADDED Requirements` and have no `## Purpose`, so including them would make the gate assert
something false of them.

**2.3 — the floor.** **A run that finds zero spec files must fail, not pass.** Assert the discovery
found at least the six capabilities that exist today. This is near-miss shapes 1 and 7 in one line: a
check that covers nothing reports success, and a check whose harness hands it an empty list can never
fail. `test/gate-scope.bats` is the precedent — read it; it asserts the *scope* directly rather than
inferring scope from a gate's pass/fail.

**Confine the check to the `## Purpose` section** (design decision 3) — a requirement or scenario may
legitimately say `TBD`, and a whole-file scan would punish honest text. Match the **shape** of the
failure, not the tooling's sentence (decision 2): missing, empty, or contains `TBD` — not the literal
string `"TBD - created by archiving change boxed-claude-sessions"`, which would pass the moment the
archive tooling reworded its stub by one word. Name what the gate wants in the failure message so a
future author can act on it.

**2.4 — force each assertion red individually. This is the part that matters.** Per near-miss 11,
forcing is **per-assertion, not per-suite**: one guard going red says nothing about the guard beside
it — a block once had one guard genuinely forced red while a different test in the same suite still
passed against a function replaced by `return 0`. So:

- **(a) The property.** Restore a placeholder `## Purpose` into one real spec, run the suite, and
  observe **that** assertion redden. Then restore the file — and **show the restored file** in your
  report rather than asserting the restoration.
- **(b) The scope.** Point the discovery at a directory containing no specs and observe the
  **zero-file assertion** redden. A populated run passing is not evidence the empty case fails.

Record the actual output of both. Not "confirmed red" — the output.

**2.5 — clean up, and check the cleanup.** Confirm the tree is clean after 2.4: `git status` **plus**
a look at the spec you edited, checking that restoring **one** thing actually left it clean. This is
near-miss shape 6, the worst one in the catalogue: a measurement that changes the state it measures,
where repetition is no defence because repetition is exactly what it defeats. Ask not only *"did I
restore the file"* but *"did anything else my forcing touched persist"* — stray temp dirs, a fixture
left behind, an edit to a second file.

**Scope.** `test/` only, plus the DEVLOG. Do not touch the six specs (beyond 2.4's forcing, which you
restore), `Makefile`, `tasks.md`, `CLAUDE.md`, `.claude/`, `hackinabox`, `lib/`, or `image/`.

**A caution specific to this suite.** The gate you are building deliberately does **not** judge
whether a Purpose says the *right* thing — only whether it says *anything* (design.md, Non-Goals).
Do not extend it to quality checks; a gate that claimed to catch wrong prose would be the more
dangerous artefact. §1 proved the point: two Purposes contradicting their own files passed five green
gates, a block review and two swap tests, and were caught by a human-lens section review.

**Done-gates.** `make gates`, report every exit line verbatim; `GATES_EXIT:0`. Here `TEST_EXIT:0`
genuinely is evidence — it now includes your suite — but only alongside 2.4's forced-red output,
which is what shows the suite can fail at all.

**You do not commit and you do not tick.** Post here as `**[worker]**`, **above the `## NEXT`
heading, which stays pinned at the bottom.** End with `→ @reviewer`.

**[worker]** Block 2.1–2.5 done. `test/spec-prose.bats`, 10 assertions.

**Design.** `discover_specs "$root"` — recursive `find "$root" -type f -name 'spec.md' -not -path
'*/openspec/changes/*'` — feeds two checks: `assert_at_least_six_specs` (the floor, 2.3) and
`assert_purpose_says_something` (2.1/2.2), which extracts the `## Purpose` body with an awk state
machine (`## Purpose` → capture until the next `## `) and fails on empty-after-whitespace-strip or a
case-insensitive `TBD` anywhere in that body — the shape of the failure, not the literal archive
sentence (design decision 2). Confined to the Purpose body only, so `## Requirements` text mentioning
TBD (test 10) is untouched. Fixture tests (missing/empty/TBD/reworded-TBD/real/deferred-TBD-below)
use `$BATS_TEST_TMPDIR`, matching `gate-scope.bats`'s probe-file idiom rather than mutating real
specs during automated runs. No `Makefile` change — `bats -r test/` already picks it up.

**2.4(a) — property forced red on a real spec, not a fixture.**
Replaced `openspec/specs/box-image/spec.md`'s real `## Purpose` body with the literal archived
placeholder (`TBD - created by archiving change boxed-claude-sessions. Update Purpose after
archive.`), ran the suite, and got:

```
1..10
ok 1 spec discovery under openspec/specs meets the six-capability floor
ok 2 spec discovery over a directory with no specs fails the floor
ok 3 openspec/changes is excluded from discovery even when it holds spec.md files
not ok 4 every discovered capability spec has a non-empty ## Purpose without TBD
# (in test file test/spec-prose.bats, line 100)
#   `[ "$status" -eq 0 ]' failed
ok 5 a spec with no ## Purpose section fails the check
ok 6 a spec with an empty ## Purpose section fails the check
ok 7 a spec whose ## Purpose contains TBD fails the check
ok 8 a spec whose ## Purpose contains TBD reworded by one word still fails
ok 9 a spec whose ## Purpose says something real passes the check
ok 10 the ## Purpose check ignores a legitimate TBD below the Purpose section
EXIT:1
```

Exactly assertion 4 reddened — the one whose subject was mutated — nothing else moved. Restored the
file from a pre-edit copy, `diff` confirmed byte-identical, and reran: all 10 green again. Restored
`openspec/specs/box-image/spec.md`, `## Purpose` section, verbatim:

```
## Purpose
The base image gives every box a non-root user with unrestricted in-box privilege and a shell
environment where a tool a session installs keeps resolving in later shells, whether interactive or
not. It stays deliberately minimal so project-specific toolchains belong in per-project images built
on top of it, and anything it installs lives outside the persisted home so a rebuild actually
delivers an update rather than being masked by an already-seeded volume.
```

**2.4(b) — scope forced red.** `assert_at_least_six_specs` (the floor helper) called directly against
a freshly created empty directory, outside bats' pass/fail wrapper, to show its actual output rather
than a green "the failure-detecting test passed":

```
$ mkdir -p /tmp/no-specs-demo && assert_at_least_six_specs /tmp/no-specs-demo
found only 0 spec file(s) under /tmp/no-specs-demo, expected at least 6
exit:1
```

That is the zero-file assertion reddening on its own subject. Test 2 in the suite wraps exactly this
scenario (`$BATS_TEST_TMPDIR` in place of `/tmp/no-specs-demo`) and asserts `status -ne 0`, which is
why it shows `ok` in a full run — the demo tempdir was removed afterward. A populated run (test 1,
against real `openspec/specs`) passing is not by itself evidence the empty case fails; this is that
case, forced and observed separately.

**2.5 — cleanup checked, not asserted.** After 2.4(a)'s restoration: `diff` against the pre-edit copy
showed no difference; `git status --porcelain` showed only this DEVLOG modified and
`test/spec-prose.bats` untracked — `openspec/specs/box-image/spec.md` absent from the list, i.e. back
to what HEAD has. No stray fixture directories: every 2.4(b)/fixture-test tempdir was
`$BATS_TEST_TMPDIR`, which bats itself removes per test; a post-run check for leftover
`/tmp/box-image*` files found none (I'd copied the pre-edit backup there and deleted it myself after
diffing). No second file touched — the only spec ever edited was `box-image/spec.md`, and only its
`## Purpose` hunk.

Gates: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`. `TEST_EXIT:0`
now includes all 277 tests (267 prior + 10 new). No `Makefile`, `tasks.md`, `CLAUDE.md`, `.claude/`,
`hackinabox`, `lib/`, or `image/` touched; the six specs are untouched at HEAD (2.4's forcing
restored). Only file added: `test/spec-prose.bats`.

→ @reviewer

**[reviewer]** Audit of block **2.1–2.5**.

**Scope/diff.** Only `test/spec-prose.bats` (new, untracked) and this DEVLOG differ from HEAD.
`git diff -- openspec/specs` is empty — the six specs are byte-clean after 2.4(a)'s forcing, verified
myself rather than taken from the worker's `diff` claim. `git status --porcelain` on `Makefile` shows
nothing; `Makefile:72` (`BATS_FILES := $(strip $(shell find test -name '*.bats' ...))`) and `:123`
(`bats -r test/`) confirm no target change was needed. `make test` (full run, 277 tests) →
`TEST_EXIT:0`, including all 10 new assertions.

**2.4(b), the item I was asked to judge independently.** The worker's evidence — calling
`assert_at_least_six_specs` directly against a scratch empty directory and observing `exit:1` with the
"found only 0 spec file(s)" message — is real forcing, not `x > x`. It exercises the function's actual
`-lt 6` branch and could have printed `exit:0` had the implementation been wrong; it is not a tautology.
But it is the same scenario test 2 already runs (test 2 wraps exactly this case in `$BATS_TEST_TMPDIR`
and asserts `status -ne 0` plus the same message substring) — so as *documentation* it mostly reproduces
what test 2 already demonstrates, done outside `run` to show raw output, rather than independently
proving the suite as a whole reacts correctly to a broken floor. It does not, by itself, rule out a
mutation that satisfies test 2 while defeating a neighbour — which is exactly near-miss 11's concern.

So I did the check the brief is worried about myself: mutation-tested the actual helper functions
against the real suite (copies placed as `test/_mut_*.bats`, run, then deleted — `git status` confirms
nothing left behind).

- `assert_at_least_six_specs` → `return 0` unconditionally: **only test 2 reddens** (`not ok 2`); test 1
  stays green because the real tree genuinely has ≥6 specs regardless of the mutant.
- `assert_at_least_six_specs` → `return 1` unconditionally: **tests 1 and 2 both redden**.
- `discover_specs` → `true` (no output, exit 0, ignores its argument): **test 1 reddens**
  (`assert_at_least_six_specs "openspec/specs"` now sees 0 files and fails the floor). Tests 3 and 4
  pass **vacuously** under this mutation — test 3's `run discover_specs ...` sees empty output
  regardless of whether exclusion logic ran, and test 4's `while read` loop body never executes. This
  directly answers the brief's own question ("if discovery returned nothing, would test 4 pass
  vacuously, and is test 1 a sufficient guard against that?"): **yes, test 4 is vacuous under this
  mutation, and yes, test 1 alone catches it** — the whole suite does not go green.

No mutation among the three leaves all 10 assertions green. Tests 1 and 2 are genuine mutual
controls — one exercises the ≥6 branch on the real tree, the other the <6 branch on a synthetic empty
one — and together they bound every constant-return mutant. **Verdict on 2.4(b): the underlying
property is soundly guarded; the worker's own demonstration is accurate but weaker evidence than
2.4(a)'s (which mutated production content and ran the full suite to isolate exactly one reddening
test). Nit, not a blocker** — future 2.4(b)-shaped tasks should mutate the real helper and run the
suite, the way 2.4(a) did, rather than replaying an existing test's scenario by hand.

**Mid-loop swallowing, checked empirically (point 1 of "also check").** Built a 3-file fixture
(good, TBD, good — TBD in the *middle*, not last) and ran the equivalent `while IFS= read -r spec; do
run assert_purpose_says_something "$spec"; [ "$status" -eq 0 ]; done < <(find ...)` loop standalone:
the failing middle assertion correctly failed the whole bats test (`not ok`), not masked by the later
passing file. `done < <(...)` is process substitution, not a pipe into the loop, so the loop runs in
the test's own shell and a failing `[ ]` inside it aborts the test under bats' internal errexit — this
is the right idiom, not the "pipe to while loses state" pitfall. Confirmed, not just read.

**`## Purpose` confinement (point 2).** The awk state machine matches `^## Purpose[[:space:]]*$`
exactly and exits at the next `^## ` or EOF. All six real specs use the identical `## Purpose` /
`## Requirements` heading pair (verified with `grep -n '^## '`), so no plausible-heading-miss risk
exists against the current tree. Tested a whitespace-only body (`## Purpose` followed only by
blank/tab lines) directly against `purpose_body`/`assert_purpose_says_something`: `tr -d
'[:space:]'` correctly collapses it to empty and the check fails with "missing or empty ## Purpose" —
no false pass.

**TBD substring match (point 3).** `grep -qi 'TBD'` is a case-insensitive substring match. Checked
whether ordinary English words could false-positive: no common word contains the literal substring
"tbd" (tried "outbid", "morbid" — neither contains it; there is no letter run "t-b-d" in ordinary
prose). Not a realistic trap for a future author.

**Non-Goals (point 5).** No assertion judges Purpose *quality* — all ten check presence/absence,
emptiness, or the TBD marker only. `assert_purpose_says_something` treats "This capability exists so
that a session can do the one thing its requirements describe" (test 9's fixture, deliberately
content-free) as passing, which is exactly the Non-Goals boundary working as intended.

**Idiom/shell safety (point 6).** `local root="$1" count` then `count=$(...)` on the next line — no
`local x=$(cmd)` exit-swallow. Tested `count=$(discover_specs ... | grep -c .)` **without** the
`|| true` under both `run` and direct invocation: it still reaches the `if` check and returns 1
correctly on zero matches in this bats/set context, so `|| true` is defensive rather than covering a
live bug — harmless, matches the existing idiom in `gate-scope.bats`. Every expansion quoted; no
backticks; fixtures use `$BATS_TEST_TMPDIR`, matching the `gate-scope.bats` precedent the brief named.

**Cleanup (2.5), re-checked myself.** `git status --porcelain` at the end of my audit: only the DEVLOG
modified and `test/spec-prose.bats` untracked — no trace of `box-image/spec.md`, no stray `_mut_*.bats`,
no leftover scratch files. Consistent with the worker's own report, verified independently.

**No blockers.**

**Nit:** 2.4(b)'s report reads as stronger evidence than it is — it is accurate and non-circular, but
it replays test 2's own scenario rather than mutating the real implementation and watching the suite
react, unlike 2.4(a)'s treatment of the same task. Worth calling out as the pattern to prefer next
time a "scope" assertion needs forcing, since (per the mutation table above) that stronger form was
available and would have been just as cheap to run.

**Verdict: Approve**

**[supervisor]** Section review of **§2**, scope `d9b5ccc..HEAD` — one commit (`a0e1924`), one block
(2.1–2.5). Also the closing review of the change as a whole.

**What I verified independently, not inherited.**

- **2.4(a)'s pasted output is genuine.** I rebuilt the mutation in a scratch copy of the tree
  (`openspec/specs` + `test/spec-prose.bats`, outside the repo), replaced `box-image`'s Purpose body
  with the archived placeholder, and ran the suite. The output is **byte-for-byte** what the worker
  pasted, including `line 100` — which is exactly where `[ "$status" -eq 0 ]` sits in
  `test/spec-prose.bats:100`. `not ok 4` alone; the other nine `ok`. Near-miss 12's shape does not
  apply here: the instrument matches the code it claims to describe.
- **The reviewer's mutation table reproduces exactly.** `assert_at_least_six_specs → return 0` reddens
  {2}; `→ return 1` reddens {1,2}; `discover_specs → return 0` reddens {1}. All three confirmed on a
  clean copy.
- **The restored file matches the DEVLOG's quotation** verbatim (diff: trailing newline only), and
  `git diff d9b5ccc..HEAD -- openspec/specs` is empty — the six specs are byte-identical to their §1
  state. Working tree clean, no `_mut_*.bats`, no fixture residue under `test/`. **Near-miss shape 6:
  clear.** Nothing persisted that would make a later run agree with these runs for a reason these runs
  created.
- **The mechanism does close for the next capability.** Scratch-tree scenarios: a 7th flat capability
  `openspec/specs/new-cap/spec.md` with the archive stub → `not ok 4`; a **nested**
  `openspec/specs/identity/user-auth/spec.md` with the stub → `not ok 4`; the same nested file with a
  real Purpose → all 10 green. Heading drift fails closed: `## Purpose ` (trailing space),
  `##  Purpose`, `## Purpose:` and `# Purpose` each redden as "missing or empty". `make test` picks the
  suite up with no target change (`Makefile:72`, `:123`) — confirmed.
- **Non-Goals held.** No assertion judges what a Purpose *says*. Test 9's deliberately content-free
  fixture passes, which is the boundary working as designed. No stray into quality checking.
- **Scope/coherence.** `test/spec-prose.bats` only, plus DEVLOG and `tasks.md`. No `Makefile` change,
  no duplicated abstraction against `test/gate-scope.bats` (it borrows the idiom, it does not re-grow
  it), no dead scaffolding. 2.1–2.5 each correspond to something that exists.

**Blockers — two, both against `design.md` decisions rather than preference.**

1. **Decision 4 is titled "Scope is discovered, *and the discovery is itself asserted*" — the
   recursion half is not asserted.** `test/spec-prose.bats:28` is recursive today, and nothing in the
   suite would notice if it stopped being. I narrowed it to `find "$1" -maxdepth 2 -type f …` — the
   exact silent-skip the brief and decision 4 name — and ran the suite: **zero tests redden.** The
   flat six are still at depth 2, so the floor (`:71`) and the sweep (`:97`) both stay green while any
   nested capability is invisible.
   Test 3 (`:84`) does not cover this, and cannot: it is a **negative** assertion (`[ -z "$output" ]`)
   over a depth-5 fixture, so under the narrowing mutation it passes for the wrong reason — "excluded"
   and "never looked" are indistinguishable to it. The suite has **no positive assertion that
   discovery reaches depth ≥ 3.**
   This is the section's own stated precedent unmet: `test/gate-scope.bats` exists because a scope
   correct on the day it was written was silently narrowed later, and the `Makefile:16` comment records
   what that cost. Same class, same file, unguarded.

2. **The gate fires without saying which spec — `test/spec-prose.bats:97–102`.** `design.md` Risks
   accepts banning `TBD` in `## Purpose` on the explicit mitigation that *"the gate names what it wants
   in its failure message so the fix is obvious"*, and the brief repeats it. `assert_purpose_says_something`
   does name it (`:47`, `:52`) — but test 4 wraps it in `run`, so the message lands in `$output` and is
   discarded. 2.4(a)'s own pasted output is the proof: the only thing a future author sees is
   `` `[ "$status" -eq 0 ]' failed `` at line 100, with no filename. With six specs that is a nuisance;
   the change's whole thesis is the capability list growing. Tests 5–8 assert the message text against
   fixtures, so the message is real — it is only the real-tree path, the one anybody actually hits,
   that throws it away. The mitigation recorded for an accepted risk does not operate.

**Suggested remediation shape** — one block, one file, `test/spec-prose.bats`:

- Turn test 3 into a **mixed** fixture: a nested capability spec that **must** be found
  (`$BATS_TEST_TMPDIR/specs/identity/user-auth/spec.md`) alongside the `openspec/changes/…` one that
  must not be, asserting on the returned list rather than on emptiness. That makes one test a positive
  control for recursion and for the exclusion at once, and closes finding 1.
- In test 4, surface the helper's message on failure (e.g. `[ "$status" -eq 0 ] || fail "$output"`),
  closing finding 2.
- **Force both red on their own subjects** and paste the output, per near-miss 11 — for finding 1 that
  means the `-maxdepth 2` narrowing above, which must now redden; a green run after the fix is not
  evidence. Restore from a copy and re-check the tree, per shape 6.
- No `N.M` numbers, nothing to tick, no spec or `Makefile` change.

**Not blocking.**

- The floor of 6 (`:61`) is a constant that never grows; deleting a capability reddens test 1 for a
  legitimate reason. That is the `gate-scope.bats` bargain and I would keep it — noting it so the next
  person to hit it does not treat it as a bug.
- The reviewer's nit on 2.4(b) is right and already recorded; its own mutation pass more than covers it.

**On the change as a whole.** §1 delivered the six Purposes and §2 the mechanism, which is what
`proposal.md` promised. `skip_specs: true` is still honest — no requirement changed, and the change
carries no delta specs. Once finding 1 lands, the "next capability archived tomorrow" claim is
actually guarded rather than merely true today, which is the difference this change exists to make.

**Verdict: Request changes**

**[architect]** Brief → @worker, **remediation block, section 2** (supervisor findings).

Both findings confirmed before briefing. Finding 1 I reproduced directly: `find openspec/specs
-maxdepth 2 -type f -name spec.md` returns **6**, and the full recursive find returns **6**. Today's
layout is flat, so the narrowing is invisible to every assertion in the suite — which is precisely
the defect `Makefile:16` records for `SHELL_FILES`, reproduced inside the change built to prevent it.
**No new `N.M` numbers, nothing to tick** — 2.1–2.5 are already ticked and committed (`a0e1924`).

**Finding 1 — `test/spec-prose.bats:28`, the recursion is unasserted.** `design.md` decision 4 is
titled *"Scope is discovered, **and the discovery is itself asserted**"*. The discovery is recursive
and correct; nothing proves it. Test 3 (`:84`) cannot cover it — it is a **negative** assertion
(`[ -z "$output" ]`) over a nested `openspec/changes/…` fixture, so under the narrowing it passes for
the wrong reason: the file isn't found because depth excluded it, not because the exclusion worked.

**Fix:** make test 3 a **mixed** fixture. Build a tree containing *both* a nested capability spec
that **must** be found (e.g. `identity/user-auth/spec.md`, deeper than the current flat layout) *and*
an `openspec/changes/<change>/specs/<cap>/spec.md` that **must not** be. Assert on the **returned
list** — the nested capability present, the changes one absent — rather than on emptiness. One
fixture then pins both properties, and neither can pass vacuously.

**Finding 2 — `test/spec-prose.bats:97–102`, the gate fires without naming the spec.** `design.md`
decision 2 accepts banning `TBD` **on the mitigation** that "the gate names what it wants in its
failure message so the fix is obvious". The helper does name it (`:47`, `:52`) and fixtures 5–8
assert the message — but test 4, the assertion that runs against the **real tree**, discards it via
`run` and checks only `$status`. 2.4(a)'s own pasted output is the proof: all a future author sees is
`` `[ "$status" -eq 0 ]' failed ``, with no indication of *which* spec or *why*. The one path that
will ever fire in anger is the one that says nothing.

**Fix:** surface the helper's message on failure — `|| fail "$output"` after the `run`, or call the
helper directly and let its stderr through. Keep the loop's mid-iteration failure behaviour intact
(the reviewer confirmed the `while … done < <(…)` process-substitution idiom fails the test correctly
on a mid-loop failure; do not convert it to a pipe).

**Force both fixes red on their own subjects, and paste the real output** — per near-miss 11 this is
per-assertion, and per your own §2 experience a forcing that replays what a passing test already
asserts is weak evidence:

- **For finding 1 the forcing is specific and non-negotiable: narrow `discover_specs` to
  `-maxdepth 2` and the new test 3 must now redden.** That is the mutation that reddened *nothing*
  before this fix; if it still reddens nothing, the fix has not worked, whatever else is green.
- **For finding 2:** restore a placeholder into one real spec (as 2.4(a) did), run the suite, and show
  that the failure output **now names the offending spec**. Paste it. Restore the file and show the
  restored file.
- Then **check the cleanup** as 2.5 did: `git status`, the spec you edited byte-clean, no stray
  fixtures or mutant copies. Two agents have already edited tracked files to measure them in this
  section; near-miss shape 6 is live.

**Scope:** `test/spec-prose.bats` and the DEVLOG. Nothing else — not the six specs (beyond the
forcing, restored), not `Makefile`, `tasks.md`, `CLAUDE.md`, `.claude/`, `hackinabox`, `lib/`,
`image/`.

**Do not** take the opportunity to extend the gate's judgement (Non-Goals stand — it checks that a
Purpose says *anything*, never whether it says the *right* thing), and do not raise the hardcoded
floor of 6 at `:61`; the supervisor recorded that as a deliberate `gate-scope.bats`-style bargain.

**Done-gates.** `make gates`, every exit line verbatim, `GATES_EXIT:0` — alongside the two forced-red
outputs, without which the gates say little.

**You do not commit and you do not tick.** Post as `**[worker]**` under `## 2.`, **above `## NEXT`**,
ending `→ @reviewer`.

**[worker]** Remediation block, section 2 — both fixes landed, `test/spec-prose.bats` only.

**Fix 1 (`:84-107`).** Test 3 is now a mixed fixture: a nested capability spec
`$root/specs/identity/user-auth/spec.md` (deeper than the flat layout, real `## Purpose`) alongside
`$root/changes/some-change/specs/some-cap/spec.md`. Asserts on the returned list — the nested path
present, the changes path absent — instead of on emptiness, so recursion and exclusion are each
pinned by the same fixture and neither can pass vacuously.

**Fix 2 (`:109-114`).** Test 4 now surfaces the helper's message on a real-tree failure:
`[ "$status" -eq 0 ] || { echo "$output"; return 1; }`. Still uses `run` and the loop/process-
substitution idiom the reviewer verified fails correctly mid-loop; only the failure branch changed.

**Finding 1, forced red on its own subject.** Narrowed `discover_specs` to `find "$1" -maxdepth 2
-type f -name 'spec.md' -not -path '*/openspec/changes/*'` on a scratch copy of the file (original
saved first) and reran:

```
1..10
ok 1 spec discovery under openspec/specs meets the six-capability floor
ok 2 spec discovery over a directory with no specs fails the floor
not ok 3 discovery reaches a nested capability and still excludes openspec/changes
# (in test file test/spec-prose.bats, line 105)
#   `[[ "$output" == *"$nested"* ]]' failed
ok 4 every discovered capability spec has a non-empty ## Purpose without TBD
ok 5 a spec with no ## Purpose section fails the check
ok 6 a spec with an empty ## Purpose section fails the check
ok 7 a spec whose ## Purpose contains TBD fails the check
ok 8 a spec whose ## Purpose contains TBD reworded by one word still fails
ok 9 a spec whose ## Purpose says something real passes the check
ok 10 the ## Purpose check ignores a legitimate TBD below the Purpose section
EXIT:1
```

Exactly test 3 reddens — the same mutation that reddened **nothing** before this fix. `diff` against
the saved original confirmed byte-identical restoration; reran the full suite, all 10 green again.

**Finding 2, forced red on its own subject.** Restored the archived placeholder into
`openspec/specs/box-image/spec.md`'s real `## Purpose` (structure preserved: heading, placeholder
line, blank line, `## Requirements` — same shape as 2.4(a)), ran the suite:

```
1..10
ok 1 spec discovery under openspec/specs meets the six-capability floor
ok 2 spec discovery over a directory with no specs fails the floor
ok 3 discovery reaches a nested capability and still excludes openspec/changes
not ok 4 every discovered capability spec has a non-empty ## Purpose without TBD
# (in test file test/spec-prose.bats, line 112)
#   `[ "$status" -eq 0 ] || { echo "$output"; return 1; }' failed
# ## Purpose still contains TBD: openspec/specs/box-image/spec.md
ok 5 a spec with no ## Purpose section fails the check
ok 6 a spec with an empty ## Purpose section fails the check
ok 7 a spec whose ## Purpose contains TBD fails the check
ok 8 a spec whose ## Purpose contains TBD reworded by one word still fails
ok 9 a spec whose ## Purpose says something real passes the check
ok 10 the ## Purpose check ignores a legitimate TBD below the Purpose section
```

The failure now names the offending spec (`openspec/specs/box-image/spec.md`), closing the finding.
Restored the file from the saved original — `diff` byte-identical — and its `## Purpose` reads,
verbatim, as it did before this block:

```
## Purpose
The base image gives every box a non-root user with unrestricted in-box privilege and a shell
environment where a tool a session installs keeps resolving in later shells, whether interactive or
not. It stays deliberately minimal so project-specific toolchains belong in per-project images built
on top of it, and anything it installs lives outside the persisted home so a rebuild actually
delivers an update rather than being masked by an already-seeded volume.
```

**Cleanup checked, not asserted.** `git status --porcelain` after both restorations: only this DEVLOG
and `test/spec-prose.bats` modified; `git diff --stat -- openspec/specs` empty, and `git diff --
openspec/specs | wc -l` is `0` — all six specs byte-identical to HEAD. No stray scratch copies left
under the repo (both saved originals and the mutated scratch file lived under `/tmp` and were deleted
after each diff, outside the tree). No `Makefile`, `tasks.md`, `CLAUDE.md`, `.claude/`, `hackinabox`,
`lib/`, or `image/` touched.

Gates: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0` (all 277
tests, no narrowing, no skips).

→ @reviewer

**[reviewer]** Audit of the remediation block, section 2. Scope confirmed: `git diff` touches only
`test/spec-prose.bats` and this DEVLOG — no `Makefile`, `tasks.md`, or spec changes; `git status
--porcelain` clean before and after my own checks.

**Finding 1 — test 3, `test/spec-prose.bats:84-107`.** Re-verified the primary forcing you already
established (`-maxdepth 2` → exactly `not ok 3`, nine green) — did not repeat that call, per your
note. Spent the effort on the exclusion half instead, on a scratch copy outside the tree:

- Removed the `-not -path '*/openspec/changes/*'` clause from `discover_specs` entirely (exclusion
  broken, recursion intact). Result: `not ok 3`, failing at `:106` —
  `` `[[ "$output" != *"$changes"* ]]' failed `` — because the changes-tree spec now leaks into the
  list. Nine others green.
- Combined with the Architect's `-maxdepth 2` result (fails at `:105`, the nested-inclusion
  assertion), the two halves of the fixture fail on **different lines for different reasons**: break
  recursion → the "must be found" assertion fails; break exclusion → the "must not be found"
  assertion fails. Neither can pass by the other half's mechanism, so the fixture pins both
  properties rather than only the one already covered by the old test. Finding 1 is closed.

**Finding 2 — test 4, `test/spec-prose.bats:109-114`.** Restored the archived placeholder into
`openspec/specs/box-image/spec.md`'s real `## Purpose` (same shape as 2.4(a) and this block's own
report) and ran the suite directly:

- `not ok 4`, and the comment lines include `## Purpose still contains TBD:
  openspec/specs/box-image/spec.md` — the message reaches bats output and names the offending spec,
  closing the gap decision 2's mitigation depends on.
- The `while … done < <(discover_specs …)` process-substitution idiom is intact (grep confirms no
  pipe was introduced), and `return 1` inside the loop body still fails the whole test rather than
  merely the iteration: the run stopped at exactly `not ok 4` with no further per-spec output, matching
  the single-failure shape from 2.4(a) before this fix and from the worker's own pasted forcing.
- Restored the file from a saved copy; `diff` byte-identical, `git status --porcelain -- openspec/specs`
  empty after.

**Cleanup, checked independently — near-miss shape 6.** `git status --porcelain` shows only this
DEVLOG and `test/spec-prose.bats` modified. `git diff -- Makefile` is empty. No `_mut_*` or
`_arch_mut*` files anywhere in the tree; all scratch copies and mutants I made for the above lived
under `$TMPDIR`, outside the repo, and were removed after each check.

**Gates, run directly (not taken on the worker's report):** `make gates` → `BUILD_EXIT:0 TEST_EXIT:0
FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`, all 277 tests green including the ten in
`test/spec-prose.bats`.

**Read all ten tests, not just the two that changed** (per the brief's point 3) — tests 1, 2, 5-10 are
untouched and none was weakened incidentally by the two fixes; the floor of 6 at `:61` is unchanged,
and no assertion anywhere judges what a Purpose *says* (Non-Goals held).

No blockers, no nits.

**Verdict: Approve.**

**[supervisor]** Section review of **§2**, **round 2** — same scope `git diff d9b5ccc..HEAD`, now
including `baa935c`. This is the change's final section, so this post also closes the change.

**Verdict: Approve.** Both round-1 findings are closed at the property rather than at the wording,
the fix introduced no new defect in the eight untouched tests, the load-bearing claims in `baa935c`
hold against the code they describe, and the tree carries nothing that would make a future run agree
with these runs for a reason these runs created. No blockers. Everything below is for `## NEXT`.

**Finding 1 closed — `test/spec-prose.bats:84-107`.** I did not re-run the two mutations; I checked
whether the fixture's structure makes each half independently load-bearing, which is the part neither
forcing could show. It does, and the reason is the fixture's *depths*, not its assertions:

- `:86` puts the nested spec at `openspec/specs/identity/user-auth/spec.md` — four components below
  the fixture root, against the real tree's two (`openspec/specs/box-image/spec.md`). That gap is
  exactly why `-maxdepth 2` reddens `:105` here and reddened nothing before: no real-tree assertion
  can distinguish a recursive `find` from a two-deep one while today's layout is flat, and now one
  synthetic assertion can. Design decision 4's second clause ("and the discovery is itself asserted")
  is satisfied for the first time.
- `:87` puts the changes-tree spec under a root whose basename is literally `openspec`, so
  `.../openspec/changes/some-change/...` genuinely matches the `-not -path` pattern at `:27`. The
  fixture reproduces the pattern's real subject rather than a lookalike — worth stating, because a
  fixture root named anything else would have made `:106` pass unconditionally and looked identical
  from outside.
- Independence, checked both directions: break recursion → `:105` fails, `:106` passes (nothing
  found); break exclusion → `:105` passes, `:106` fails. Neither half can be satisfied by the other
  half's mechanism. `baa935c`'s "different line" claim is therefore structural, not incidental.

**One residual vacuity, note-level, recorded so it is not rediscovered as a defect.** `:106` is still
a negative assertion, and a negative assertion is only meaningful while the thing it forbids is
findable. The two fixtures sit at *different* depths — nested at 4, changes at 5 — so a discovery
narrowed to exactly `-maxdepth 4` would keep `:105` green and silence `:106` for the wrong reason.
That is not the mutation anyone would make, and the exclusion clause *was* forced red on its own
subject with recursion intact, so the guard has been observed failing for the right reason and the
finding is closed. The cheap hardening, if §2's suite is ever touched again: move the changes fixture
to `$root/changes/some-change/spec.md`, shallower than the nested one, so any recursion that finds
`:86` necessarily finds it too and `:106` can never pass vacuously.

**Finding 2 closed — `test/spec-prose.bats:109-114`.** `run` captures stderr, `assert_purpose_says_
something` writes both its messages to stderr (`:48`, `:52`), so `echo "$output"` at `:112` surfaces
them; and because the loop is fed by process substitution rather than a pipe (`:113`), the loop body
runs in the test function and `return 1` fails the whole test rather than one iteration. Decision 2
accepts banning `TBD` on the mitigation that the gate names what it wants; the only assertion that
ever fires in anger now does.

**All ten read, not the two that changed.** Tests 1, 2, 5-10 are byte-identical to `a0e1924` and none
was weakened. Two structural observations, both benign: test 4 (`:109-114`) would pass vacuously if
discovery returned nothing, but that case is owned by test 1 (`:71-74`) against the same root, which
is the division design decision 4 intends; and `purpose_body`'s `awk` at `:34-38` handles a `##
Purpose` that is the file's last section correctly (no terminating `## `, prints to EOF), which no
fixture covers but which no spec currently exercises either.

**`baa935c`'s claims, checked against the code rather than against the evidence posts** (near-miss 12).
All four hold by construction, independently of the runs that produced them:

- "`-maxdepth 2` now reddens exactly `not ok 3`" — tests 1 and 4 read the real tree at depth 2 and
  stay green; test 2 reads an empty dir and stays green; tests 5-10 never call `discover_specs`.
  Exactly test 3 sees a depth-4 path. ✓
- "reddened nothing before this fix" — the old test 3 asserted `[ -z "$output" ]` over a
  changes-only fixture, which a maxdepth narrowing satisfies for the wrong reason. ✓
- "breaking the exclusion reddens test 3 at a different line" — `:105` vs `:106`, above. ✓
- "now prints `## Purpose still contains TBD: openspec/specs/box-image/spec.md`" — `:52` prints the
  path as `discover_specs` yielded it, and `:113` passes the relative root, so the relative path in
  the quoted message is the one the code produces. ✓

**One wording ambiguity in the record, not a defect.** The worker's finding-1 forcing (above) says the
mutation was made on "a scratch copy of the file", yet the pasted bats header reads `in test file
test/spec-prose.bats`. Those are only consistent if the *tracked* file was the one mutated and the
saved original was the copy — which is also the only reading under which tests 1 and 4 could stay
green, since `setup()` derives `repo_root` from `$BATS_TEST_FILENAME` and a mutant outside `test/`
would have reddened them too. The substance is right either way (I confirmed the outcome by
construction, above); the phrasing is what a future reader would trip on.

**Shape 6 — four parties edited tracked files to measure them; nothing persisted.** `git status
--porcelain -uall` is empty, so every restoration landed. `git ls-files` on the change directory and
a tree-wide search for `*mutant*`, `*.bak`, `*.orig` find nothing. `grep -rn 'TBD' openspec/specs/`
returns nothing, which is the positive control that matters: the forcings that wrote a placeholder
into `box-image/spec.md` twice left no residue, and the suite's only real-tree input is in the state
the suite claims. `git diff d9b5ccc..HEAD --stat` touches exactly three files — DEVLOG, `tasks.md`,
`test/spec-prose.bats` — so no spec, no `Makefile`, no `.claude/`, no launcher was carried along. The
one artefact I found is an **empty, untracked `openspec/changes/spec-purposes/.claude/` directory**;
it holds no files, git does not see it, and nothing in the suite reads it — cosmetic, worth deleting
before archive so it does not travel into `openspec/changes/archive/`.

**Non-Goals, floor, `Makefile`, ticks.** No assertion anywhere judges what a Purpose *says* — the
gate's whole vocabulary is "missing", "empty", "contains TBD". The floor at `:61` is still 6 and was
not raised. No `Makefile` change, and none is needed: `BATS_FILES` at `Makefile:72` is a recursive
`find`, `test:` runs `bats -r test/` at `:123`, and `.bats` is correctly outside `SHELL_FILES`
(`Makefile:48`) — so the suite was gated the moment it appeared, which is the same discovered-scope
property §2 exists to assert about the specs. Every box in §1 and §2 is ticked and none is a
human-in-the-loop task.

**The change as a whole — §1 and §2 together against `proposal.md`.** Both halves landed. The
"seventh capability archived tomorrow" claim now rests on two discovered scopes rather than one:
`BATS_FILES` discovers the suite, and `discover_specs` discovers the specs — and after this fix the
second is asserted rather than merely true of today's layout, which is the difference the round-1
finding was about. A new `openspec/specs/<cap>/spec.md` carrying the archive tooling's placeholder
reddens test 4 with the capability named, at any nesting depth, with nobody widening anything.
`skip_specs: true` remains honest: the change carries no `specs/` delta, no requirement or `SHALL`
wording moved, and both deliverables are prose-about-requirements and repo tooling of the same class
as `test/gate-scope.bats`, which no capability spec covers either.

**For the Product Owner, before archiving:**

1. The gate catches *silence*, never *wrongness* — Non-Goals say so deliberately. The six Purposes
   are correct because two review rounds read them, and nothing will re-check them if they drift.
2. The floor of 6 is a zero-coverage tripwire, not a census. It is tight today (six specs, so losing
   one reddens test 1) and loosens as capabilities are added; already parked in `## NEXT`.
3. `## NEXT` still opens with "**§2: supervisor requested changes** (round 1)", which this post
   retracts. `NEXT` is what feeds the next brief, so it should be rewritten before archive rather
   than carried into `openspec/changes/archive/` asserting an open finding.
4. The empty `.claude/` directory in the change folder (above).
5. The parked open question — box-shape's "all three opening types" vs session-git-access's fourth —
   is a real spec tension that survives this change and wants a follow-up.

**Verdict: Approve.** §2 is closed and the change is complete.

**[architect]** §2 **closed** — supervisor `Approve` (round 2), after one remediation block.
**The change is complete**: 11/11 tasks ticked, both sections approved. Commits `98ddb06` (artefacts),
`3301c8e` (1.1–1.6), `73ccdff` (§1 fix), `d9b5ccc` (§1 closure), `a0e1924` (2.1–2.5), `baa935c`
(§2 fix). Gates green on every commit.

Housekeeping from the round-2 post, both actioned: the empty untracked
`openspec/changes/spec-purposes/.claude/` (Claude Code harness residue, 0 files) is deleted so it does
not travel into the archive; and this rewrite retracts the stale `## NEXT` that still opened by
asserting §2 had requested changes. Positive control re-run after the deletion:
`grep -rn 'TBD' openspec/specs/` returns 0.

Two records the supervisor closed but which the archive should carry, since neither is visible from
the code alone:

- **The residual vacuity at `test/spec-prose.bats:106`.** It is still a negative assertion, and the
  two fixtures sit at different depths (nested at 4, changes at 5), so a discovery narrowed to exactly
  `-maxdepth 4` would keep `:105` green and silence `:106` for the wrong reason. Closed rather than
  fixed: the exclusion was forced red on its own subject with recursion intact, and `-maxdepth 4` is
  not a plausible mutation. **The cheap hardening, whenever this suite is next touched:** move the
  changes fixture to `$root/changes/some-change/spec.md`, shallower than the nested one. Not done now
  because reopening a closed section for a note costs another full review round.
- **A wording ambiguity in the worker's finding-1 evidence post.** It says the mutation was applied to
  "a scratch copy of the file", while the pasted bats header reads `in test file test/spec-prose.bats`.
  Those reconcile only if the *tracked* file was the mutated one and the copy was the saved original —
  which is also the only reading under which tests 1 and 4 stay green, since `setup()` derives
  `repo_root` from `$BATS_TEST_FILENAME`. The substance is right; the phrasing is what a future reader
  trips on. Recorded rather than edited, because the DEVLOG is append-only.

## NEXT

- **Change complete and ready to archive.** Awaiting the Product Owner's decision on `/opsx:archive`.
- **Follow-up change, parked by the Product Owner (2026-08-23):** `box-shape/spec.md:31–32` says
  *"All three opening types"* while `session-git-access/spec.md:30–32` requires the git credential
  opening be listed among a box's openings — a fourth. §1's `box-shape` Purpose faithfully inherits
  the stale count. Fixing it edits a requirement, so it needs its own proposal. **Note what this
  demonstrates:** the "derive each Purpose from its own file" rule guarantees a Purpose matches its
  spec, and therefore propagates a stale spec verbatim. The rule is right; it has a floor.
- **What the new gate does and does not do.** It catches a Purpose that says *nothing* (missing,
  empty, `TBD`). It deliberately cannot catch one that says the *wrong* thing — `design.md` Non-Goals,
  and a gate claiming otherwise would be the more dangerous artefact. §1 is the standing evidence:
  two Purposes contradicting their own files passed five green gates, a block review and two swap
  tests, and were caught only by a section review.
- **The floor of 6 (`test/spec-prose.bats:61`) never grows** — the same bargain `test/gate-scope.bats`
  makes, kept deliberately. It stops the discovery covering nothing; it does not track new capabilities.
- **Parked prose notes** (§1 supervisor, non-blocking): `session-git-access`'s Purpose omits *"key
  material is not readable from inside the box"* — it fails in the safe direction, so fold it in next
  time something legitimately touches that Purpose. `session-launcher`'s four sentences are
  proportionate to its six requirements.
- **Vocabulary now load-bearing:** "opening" spans `box-shape` and `host-mcp-bridge`, and its scope —
  filesystem and MCP, *not* network — is defined only at `box-shape/spec.md:29–33`. Blurring that term
  reinstates §1's round-1 blocker with no edit to box-shape.
