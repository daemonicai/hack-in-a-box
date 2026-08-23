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

## NEXT

- **§1 closed.** §2 (the placeholder gate) is next: 2.1–2.5, and per `tasks.md` it lands after §1 so
  it commits green rather than red.
- **Open question above** — box-shape's "all three opening types" vs session-git-access's fourth.
  Product Owner's call; does not block §2, whose subject is placeholder prose, not enumerations.
- **Parked prose notes, supervisor ruled both non-blocking** — `session-git-access`'s Purpose omits
  *"key material is not readable from inside the box"*; it fails in the safe direction (understating
  what the box protects), so fold it in next time something legitimately touches that Purpose.
  `session-launcher` running to four sentences is proportionate to its six requirements.
- **Vocabulary now load-bearing** (supervisor): "opening" spans `box-shape` and `host-mcp-bridge`,
  and its scope — filesystem and MCP, *not* network — is defined only at `box-shape/spec.md:29–33`.
  If a future change blurs that term, the round-1 blocker returns with no edit to box-shape.
