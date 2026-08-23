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

## NEXT

- Section 1 opening. Blocks: 1.1–1.6 as one block (six sibling prose edits, one reviewer pass that
  can compare them against each other — which is exactly where the boilerplate failure mode shows).
- Section 2 (the placeholder gate) opens only after section 1 has a supervisor `Approve`.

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
