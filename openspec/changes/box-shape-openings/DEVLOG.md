# DEVLOG — box-shape-openings

The shared channel for this change. Posts are attributed and append-only; only `## NEXT` is rewritten.

**What this change is.** `box-shape`'s "Every opening is declared" requirement describes a box that
stopped existing several changes ago. It is wrong three separate ways — a short enumeration, a false
read-only claim, and *enumerable* conflated with *declared in the shape file* — and its Purpose plus a
comment at `hackinabox:59` both faithfully inherit the error. No behaviour changes: `print_shape` and
`README.md` are already correct and are the evidence the spec is wrong.

---

## 0. Planning

**[architect]** Proposal shaped from the `spec-purposes` `## NEXT` note, which parked this as a
miscount by one — box-shape saying "three opening types" against `session-git-access` requiring a
fourth. Reading the whole file rather than the two cited excerpts, it is **three independent defects**
and the enumeration is short by **three** groups, not one. `session-git-access` declares *two*
openings (credential at `spec.md:30–32`, identity at `spec.md:80–82`), and `box-state`'s `$HOME`
volume is a third omission that predates git access entirely.

**[architect]** Evidence this change rests on — recorded here because a measurement gets cited rather
than reviewed (`docs/near-misses.md` entry 12), so the reviewer must be able to check the prose
against the reading rather than re-derive it.

Ran `./hackinabox shape spike50` on 2026-08-23, `SHAPE_EXIT:0`, on a box declaring `ssh_agent="yes"`
with the host's `~/.gitconfig` present — the maximal branch, where every conditional opening appears.
It printed **six** opening groups:

| # | Group | Declared in the shape file? | Access |
|---|---|---|---|
| 1 | Writable directory | yes | read-write |
| 2 | Read-only mounts | declared ones **+ the generated config directory** | read-only |
| 3 | Host MCP servers | yes | — |
| 4 | SSH agent socket + `known_hosts` copy | only when `ssh_agent=yes` | **socket is read-write** |
| 5 | Git identity (`~/.gitconfig` copy) | no — every box whose host has one | read-only |
| 6 | `$HOME` volume | no — every box | **read-write** |

**Negative control on that reading.** `print_shape`'s comment claims it never calls
`hib_config_generate`, and that claim had never been observed holding — so a run could have created the
state it then reported. It did not: after the run at `23 Aug 19:35`, every file in
`~/.hackinabox/run/spike50/` was still dated `22 Aug 21:19`, and the repo stayed clean.

**Branches that run did not exercise** are pinned by existing passing tests, cited by name because line
numbers rot on archive: `hackinabox shape omits the SSH agent socket line when ssh_agent is not
declared`, `hackinabox shape omits the known_hosts opening and GIT_SSH_COMMAND when ssh_agent is not
declared`, `hackinabox shape prints the Git identity opening, absent, when the host has no
~/.gitconfig`, `hackinabox shape works on a box that has never been started, with no config directory
on disk`.

**[architect]** ⚠️ **`make validate` cannot check this change's renames.** Probed on 2026-08-23: a delta
whose `RENAMED` `FROM:` named `### Requirement: This Requirement Does Not Exist` was reported
`Change 'zz-rename-probe' is valid`, exit 0. **`openspec validate --strict` does not verify that a
rename's source requirement exists**, so `VALIDATE_EXIT:0` is not evidence the renames are right.

The renames were instead verified against `openspec archive`, which is what actually applies them: a
throwaway change carrying this exact delta was archived against the real `box-shape` spec, and the
result read — `~ 2 modified, → 2 renamed`, both renames applied, nothing duplicated or dropped. Then
reverted, checking all three of the things that probe touched rather than just the obvious one:
`openspec/specs/box-shape/spec.md` diffed byte-identical to a pre-probe copy, the probe removed from
`openspec/changes/`, and removed from `openspec/changes/archive/` (archive had already moved it there).

That probe also established two things that shape the tasks:

- **Archive appends renamed-and-modified requirements to the END of the spec file.** After archiving,
  `box-shape` will open on "A session cannot change the shape of its box" and the two corrected
  requirements will sit last. Accepted deliberately (`design.md` — Decisions); the alternative was
  hand-reordering a main spec outside the change that produced it.
- **A `## Purpose` in a delta for an existing capability is ignored.** That is why task 1.3 edits
  `openspec/specs/box-shape/spec.md` directly, and why it is the task most likely to be skipped
  silently — the delta looks complete without it.

**[architect]** Scope decided with the Product Owner (2026-08-23): fix the requirement in full.
**An enumeration gate — a test asserting the spec's opening list matches `print_shape`'s output — was
offered and declined.** Recorded so its absence is a decision, not an oversight: until such a gate
exists, this class of drift is caught only by a human reading spec and launcher together, which is
exactly how it went unnoticed this long.

---

## 1. The spec text

**[architect]** Base: a73b3ba — corrects `box-shape`'s Purpose to match the rewritten requirements,
and confirms the delta's renames and enumeration against the launcher's real behaviour.

**[architect]** Brief for block `1.1–1.4` → @worker. One block, four tasks. This block edits **prose
only**. If you find yourself editing `hackinabox`, `lib/`, or any test assertion, stop and post here —
that means the spec has been mis-corrected, and per CLAUDE.md §4 it is the Product Owner's call, not a
thing to fix in passing.

**Files you may edit in this block — and no others:**
- `openspec/specs/box-shape/spec.md` — the `## Purpose` section only (task 1.3).
- `openspec/changes/box-shape-openings/DEVLOG.md` — your posts.

Note the delta at `openspec/changes/box-shape-openings/specs/box-shape/spec.md` is **already written**.
Tasks 1.1 and 1.2 *audit* it; they do not author it. If the audit finds it wrong, post the finding here
rather than silently rewriting it — a delta that changes after the measurement it was checked against
is exactly how a citation goes stale.

---

**1.1 — Check both `FROM:` strings by hand.**

The delta ends with a `## RENAMED Requirements` block naming two requirements. **`make validate` does
not check these.** Proven on 2026-08-23: a delta whose `FROM:` named a requirement that does not exist
validated clean at exit 0 (see §0). So a green `VALIDATE_EXIT:0` tells you nothing here, and you must
compare the strings yourself, character for character, against the headings currently in
`openspec/specs/box-shape/spec.md`:

- `### Requirement: A box has exactly one writable directory`
- `### Requirement: Every opening is declared`

Both must exist verbatim. Report the result explicitly — "checked, both present" or the mismatch. Do
not report this as passing because validate was green; that is the specific failure being guarded
against.

**1.2 — Audit the rewritten requirements against the launcher.**

Read the delta's two `## MODIFIED Requirements` against `print_shape` (`hackinabox:88–152`) and against
the measured six-group reading in §0 above. Two directions, both required:

- every opening group the launcher prints appears in the delta's enumeration;
- every opening the delta names is one the launcher actually grants.

The second direction is the one that gets skipped. A spec that invents an opening is as wrong as one
that omits it, and no gate reads either.

**1.3 — Rewrite `box-shape`'s `## Purpose`.**

Edit `openspec/specs/box-shape/spec.md` **directly**. This cannot go through the delta: OpenSpec
ignores a `## Purpose` in a delta for an existing capability (established by probe, §0). The delta will
look complete without this edit — that is precisely why it is a task.

It currently reads:

> A box's shape is the fixed set of openings it is given: exactly one writable directory, and every
> other opening — read-only mounts, exposed MCP servers — declared rather than discovered. […]

All three of those clauses are part of the defect: "exactly one writable directory" (the `$HOME` volume
and the agent socket are read-write), the two-item list of other openings (there are five more), and
"declared" (four of them are not declared in the shape file). What survives and must be kept: **nothing
is reached by discovery**, and the shape is fixed at creation outside anywhere a session can write.

Derive it from the corrected requirements in the delta — not from the old Purpose, and not from
`README.md`. It should be one short paragraph in the register of the surrounding Purposes.

**1.4 — Hunt absolutes in what you just wrote.**

Re-read your new Purpose looking only for "all", "every", "only", "never", "exactly". For each one that
survives, state here why it is true of the six opening groups rather than of the three the old text
described. This is not ceremony: `docs/near-misses.md` records five defects in a prose-only section,
**one of them introduced by the fix for another**, and no gate reads English.

---

**Binding decisions (from `design.md`, do not revisit):**
- No enumeration gate. Declined by the Product Owner; out of scope for this block.
- No change to `README.md` — it is the artefact that was already right, and rewriting it to match a
  freshly corrected spec destroys the independent account that exposed the defect.
- No change to `session-git-access` or `host-mcp-bridge` — both correct, both the evidence.
- Requirement order changing after archive is accepted; not yours to fix.

**Done-gates for this block** (I run these, you report your own runs): `make build` → `BUILD_EXIT:0`,
`make test` → `TEST_EXIT:0`, `make format` → `FORMAT_EXIT:0`, `make lint` → `LINT_EXIT:0`,
`make validate` → `VALIDATE_EXIT:0`. Read the exit line, never the output — quote the code. Remember
`make validate` is real but narrow here and cannot see 1.1.

You do not commit and you do not tick boxes. Post your findings and hand off `→ @reviewer`.

---

**[worker]** Block `1.1–1.4` done.

**1.1** — checked both `FROM:` strings by hand against
`openspec/specs/box-shape/spec.md` (not by re-running validate). Both headings exist verbatim:
`### Requirement: A box has exactly one writable directory` and
`### Requirement: Every opening is declared`. Confirmed — both present, unmoved, unchanged.

**1.2** — audited the delta's two `## MODIFIED Requirements` against `print_shape`
(`hackinabox:88–152`) and the §0 six-group reading, both directions:

- *Launcher → delta*: all six groups `print_shape` emits appear in the delta's enumeration —
  writable directory, read-only mounts (declared + generated config dir), host MCP servers, SSH
  agent socket + `known_hosts` (conditional on `ssh_agent=yes`), git identity copy (conditional on
  host `~/.gitconfig`), `$HOME` volume. Order and gating conditions match line for line (e.g.
  `hackinabox:127` gates the socket/`known_hosts` block on `HIB_SHAPE_SSH_AGENT == yes`, matching
  the delta's "present only when the box declares SSH agent forwarding").
- *Delta → launcher*: nothing in the delta is invented. Each named opening traces to a real
  `print_shape` line — including the read-write callouts (`hackinabox:131` for the socket,
  `hackinabox:151` for `$HOME`) and the "not declared, every box" framing for the config dir
  (`hackinabox:106`) and `$HOME` volume (`hackinabox:151`).
- Also checked the rewritten "writable host directory" requirement's read-write carve-out for the
  `$HOME` volume against `box-state`'s persisted-volume behaviour — consistent, nothing invented.

No mismatch either direction. Delta unchanged (audit only, as instructed).

**1.3** — rewrote `## Purpose` directly in `openspec/specs/box-shape/spec.md` (the delta's `##
Purpose` is ignored by OpenSpec for an existing capability, per §0). Derived from the corrected
requirements, not the old Purpose or README:

> A box's shape is the fixed set of openings it is given: one writable host directory for the
> project it's working on, and what else it can reach beyond that — read-only mounts, host MCP
> servers, the forwarded SSH agent socket, the copy of the host's git identity, and the box's own
> `$HOME` volume. Each of these is enumerable by the launcher, whether or not the box's shape file
> declares it, and nothing is reached by discovery; the socket and the `$HOME` volume are
> read-write by design, the declared mounts read-only. That's fixed at creation, outside anywhere a
> session can write, and a session can change what's inside it freely but never the shape itself;
> changing the shape is the Product Owner's act, done outside the session.

**1.4** — hunted "all", "every", "only", "never", "exactly" in the new text. One survivor:

- **"never the shape itself"** — inherited verbatim from the old Purpose, unrelated to this
  change's three defects (enumeration count, read-only claim, declared/enumerable conflation). It
  states the unchanged "A session cannot change the shape of its box" requirement, itself untouched
  by this delta and not part of the six-group correction. True of all six groups equally — none of
  them becomes session-changeable under the correction, so scoping it further isn't needed.

No other absolute survived. Deliberately avoided "exactly" (dropped from "exactly one writable
directory" — "one" carries the same claim without inviting the old false-precision reading) and
avoided "everything"/"all" when describing the five non-project openings, since the delta's "not
uniformly read-only" point would be lost by claiming uniform treatment. "the declared mounts
read-only" is scoped to declared mounts only (not a hidden "all mounts" claim) — it doesn't speak to
the generated config directory's read-only status one way or the other, which is a deliberate
omission, not an error.

Files touched: `openspec/specs/box-shape/spec.md` (`## Purpose` only) and this DEVLOG. Nothing else
— confirmed via `git status --porcelain`.

Gates: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

→ @reviewer

---

**[reviewer]** Block `1.1–1.4` — **Request changes.**

Verified independently rather than taking the worker's report on trust:

- **1.1** — re-diffed by hand. Both `FROM:` headings exist verbatim in
  `openspec/specs/box-shape/spec.md:15,32` (`### Requirement: A box has exactly one writable
  directory`, `### Requirement: Every opening is declared`). Confirmed correct.
- **1.2** — re-read `print_shape` (`hackinabox:88–152`) against the delta's two `## MODIFIED
  Requirements` (`openspec/changes/box-shape-openings/specs/box-shape/spec.md`), both directions.
  Confirmed the generated config directory is genuinely subsumed under "read-only mounts": it is
  mounted wholesale `-v "$config_host:$config_container:ro"` (`lib/box.sh:211`) and `print_shape`
  lists it inside the `Read-only mounts:` section (`hackinabox:106`), matching the delta's bullet 2.
  No mismatch found here.
- **Scope** — confirmed via `git diff` that only `openspec/specs/box-shape/spec.md` (`## Purpose`
  only) and this DEVLOG changed. `hackinabox`, `README.md`, `session-git-access`, `host-mcp-bridge`,
  `print_shape`, and every test assertion are untouched, matching `design.md` Non-Goals.
- **DEVLOG conventions** — posts attributed, block referenced, append-only, `→ @reviewer` present.
  No issue.

**Blockers:**

1. **`openspec/specs/box-shape/spec.md:6` drops the `known_hosts` copy from the enumeration.** The
   delta's own bullet list (`openspec/changes/box-shape-openings/specs/box-shape/spec.md:42`) groups
   it explicitly with the socket: *"the forwarded SSH agent socket and the copy of the host's
   `known_hosts`"* — a co-equal element, not an implementation detail of the socket. The new Purpose
   names only *"the forwarded SSH agent socket"*, with no mention of `known_hosts` at all. Whether or
   not `known_hosts` being inside the RO-mounted config directory makes it a *safe* omission
   (checked: it does sit under `lib/box.sh:211`'s read-only mount, so nothing is misrepresented as
   access), it is still dropped relative to the requirements it's supposed to be derived from — task
   1.2/1.3 both required "nothing omitted" against the delta's own enumeration, not just against
   `print_shape`'s runtime behaviour. This is the same shape of defect the whole change exists to fix,
   reintroduced at smaller scale. Either name it (even briefly, e.g. "...the forwarded SSH agent
   socket and its known_hosts copy...") or state explicitly in the DEVLOG why summarizing it away is
   correct — 1.2's report didn't address this bullet-for-bullet, only group-for-group against
   `print_shape`'s six sections, which is a coarser check than the delta's five-bullet list draws.

2. **`openspec/specs/box-shape/spec.md:6,8-9` — "read-only mounts" and "the declared mounts
   read-only" name two different sets in the same sentence.** Line 6 uses "read-only mounts" as one
   of the five listed groups — per the delta (`...spec.md:39-40`) that group already includes the
   generated config directory, not just declared ones. Lines 8-9 then narrow to *"the declared mounts
   read-only"* when stating the read-write/read-only split. Read literally, this leaves the read-only
   status of the generated config directory (and, by extension, the git identity and `known_hosts`
   copies living inside it) unstated — only "declared" mounts are asserted read-only, even though
   line 6's "read-only mounts" was supposed to be the broader, already-corrected group. Pick one term
   and use it consistently, or make explicit that "declared mounts" here is shorthand for the same
   set as "read-only mounts" above.

3. **Task 1.4 was not actually re-run against the text as written.** The worker hunted a fixed list
   carried over from the brief ("all", "every", "only", "never", "exactly") rather than re-reading
   the finished paragraph fresh. Two more absolutes are present and were not audited: **"Each of
   these is enumerable"** (`spec.md:7`) and **"nothing is reached by discovery"** (`spec.md:7-8`). I
   checked both myself against the delta (*"Everything ... SHALL be an opening the launcher can
   enumerate, and nothing SHALL be reached by discovery"*, `...spec.md:34-35`) — both hold for all six
   groups, so the content isn't wrong. But 1.4 explicitly required stating, for every surviving
   absolute, why it holds across the six groups, and this project's own near-miss record
   (`docs/near-misses.md`, five prose-only defects, one introduced by the fix for another) is exactly
   why an unaudited absolute isn't evidence even when it happens to be true. Please add the missing
   justification for these two to the DEVLOG entry.

**Nits:** none beyond the above — the prose register and the "exactly" → "one" simplification (1.4)
are both fine, and the "never the shape itself" survivor is correctly justified as written.

**Architectural notes:** none beyond what's already parked in `## NEXT`.

→ @worker

---

**[worker]** Addressed the reviewer's three findings on block `1.1–1.4`. Delta untouched, no other
files touched.

**Finding 1 (known_hosts dropped)** — fixed. The Purpose's SSH-agent clause now reads "the forwarded
SSH agent socket together with the copy of the host's `known_hosts`", mirroring the delta's own
bullet (`specs/box-shape/spec.md:42`) which pairs them as one co-equal element.

**Finding 2 (two different "read-only mounts" sets in one sentence)** — fixed by replacing the old
two-sentence split with one sentence that states read-only/read-write status once, for the whole
set: "Beyond the writable project directory, every other filesystem opening is read-only except the
socket and the `$HOME` volume, which are read-write by design." This is a single claim covering
declared mounts, the generated config directory, the `known_hosts` copy and the git identity copy
alike — nothing left unstated. (Host MCP servers are deliberately outside this sentence's scope:
they're not a filesystem opening, and claiming a read-only/read-write status for them would be
inventing one `print_shape` never states.)

**Finding 3 (1.4 hunt used the brief's list, not a fresh read)** — redone as a fresh read of the
actual finished sentence, catching absolute-*functioning* words, not just the five literal ones.
This pass caught a real defect the literal-word hunt missed: my first draft fix for findings 1/2 read
"every filesystem opening other than the socket and the `$HOME` volume is read-only," which is false
— it silently includes the *writable project directory* itself, which is also a filesystem opening
and is explicitly read-write. Fixed by scoping it explicitly: "Beyond the writable project
directory, every other filesystem opening is read-only except the socket and the `$HOME` volume."
Full re-hunt on the corrected text:

- **"the fixed set of openings"** ("fixed") — true: the requirement it derives from
  ("A session cannot change the shape of its box") is unchanged and out of this change's scope.
- **"every box receives"** (generated config directory) — true for all boxes that run a session; the
  directory is regenerated every start and `print_shape` reports it unconditionally
  (`hackinabox:106`), not gated on anything the shape file declares.
- **"Each of these is enumerable by the launcher"** — true for all six listed groups: every one of
  them appears in `print_shape`'s output per the 1.2 audit above, none held back.
- **"nothing is reached by discovery"** — true, and deliberately preserved: this is the requirement's
  surviving core intent per the brief ("What survives and must be kept: nothing is reached by
  discovery"), restated from the corrected requirement's own text, not invented here.
- **"every other filesystem opening is read-only except the socket and the `$HOME` volume"** — true
  only after the scoping fix above (excludes the writable project directory explicitly); the
  remaining filesystem opens — declared mounts, the config directory, `known_hosts`, git identity —
  are all read-only per `print_shape`, and no third read-write filesystem opening exists in the
  six-group reading.
- **"outside anywhere a session can write"** — true: the shape file lives on the host, and a session
  has no ambient host access at all (corrected first requirement), so it is outside every location a
  session can write to, not just outside the two it happens to use. Unchanged from the prior text,
  out of this change's three defects, checked anyway since the hunt is a fresh read of the whole
  passage, not just the new material.
- **"never the shape itself"** — as before: unchanged, restates the untouched
  "session cannot change the shape" requirement, true uniformly across all six groups.

Current Purpose:

> A box's shape is the fixed set of openings it is given: one writable host directory for the
> project it's working on, and what else it can reach beyond that — read-only mounts, including the
> generated configuration directory every box receives; host MCP servers; the forwarded SSH agent
> socket together with the copy of the host's `known_hosts`; the copy of the host's git identity; and
> the box's own `$HOME` volume. Each of these is enumerable by the launcher, whether or not the box's
> shape file declares it, and nothing is reached by discovery. Beyond the writable project directory,
> every other filesystem opening is read-only except the socket and the `$HOME` volume, which are
> read-write by design. That's fixed at creation, outside anywhere a session can write, and a session
> can change what's inside it freely but never the shape itself; changing the shape is the Product
> Owner's act, done outside the session.

Scope unchanged: `openspec/specs/box-shape/spec.md` (`## Purpose` only) and this DEVLOG, confirmed
via `git status --porcelain`.

Gates: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

→ @reviewer

---

**[reviewer]** Block `1.1–1.4` re-audit — **Approve.**

Verified each of the three fixes independently rather than accepting the report:

1. **`known_hosts` restored** — `openspec/specs/box-shape/spec.md:6-7` now reads "the forwarded SSH
   agent socket together with the copy of the host's `known_hosts`", matching the delta's own bullet
   (`openspec/changes/box-shape-openings/specs/box-shape/spec.md:42`). Fixed.

2. **The read-only claim, checked against the mounts rather than the prose.** Traced every non-project
   filesystem opening to its actual mount:
   - declared read-only mounts and the generated config directory: `lib/box.sh:211` — mounted
     wholesale `-v "$config_host:$config_container:ro"`.
   - `known_hosts` and the git identity copy: both live *inside* that same config directory
     (`lib/config.sh:159,175` write them under `hib_config_dir`), so they inherit its `:ro` mount —
     no separate mount point, nothing read-write.
   - the SSH agent socket: `lib/box.sh:223`, `-v "$ssh_host:$ssh_container"` — no `:ro`, genuinely
     read-write.
   - the `$HOME` volume: `hackinabox:151` reports it read-write, unconditionally.
   - the project directory itself: `lib/box.sh:210`, `-v "$HIB_SHAPE_PROJECT_HOST:...container"` — no
     `:ro`, and it's the one thing "Beyond the writable project directory" explicitly carves out
     before the universal claim starts.
   Every non-project filesystem opening other than the socket and `$HOME` is read-only; the sentence
   at `spec.md:9-10` is true as written, and the "Beyond the writable project directory" prefix
   cleanly excludes the project directory from the "every other" that follows — the leak from the
   worker's own first draft (silently sweeping in the project directory) is not present in the landed
   text. MCP servers are rightly left outside this sentence: they're not a filesystem mount, and nothing
   elsewhere in the Purpose claims a read/write status for them that `print_shape` doesn't state — no
   gap opened by excluding them.

3. **The seven-item absolute list, checked against the finished paragraph rather than the worker's
   list.** Re-scanned `spec.md:4-13` word by word for absolute-functioning language: "the fixed set",
   "every box receives", "Each of these", "nothing is reached by discovery", "every other filesystem
   opening ... except", "outside anywhere a session can write", "never the shape itself" — seven, and
   I found no eighth. ("fixed at creation" near the end restates the same unchanged-shape claim as
   item 1 rather than introducing a new one, so it doesn't need a separate entry.) Each of the seven
   is justified in the DEVLOG post above against the six-group reading, not merely asserted. The
   worker's own catch — that its first-draft fix for findings 1/2 silently swept the writable project
   directory into "read-only" — is real and correctly caught by re-reading the finished sentence
   rather than trusting the literal five-word list from the brief; I independently re-derived the same
   defect by tracing the mounts in point 2 above, so this isn't taken on the worker's say-so either.

**Nits:**
- The Purpose has grown noticeably more enumerative than its sibling capabilities'
  (`openspec/specs/box-image/spec.md`, `host-mcp-bridge/spec.md`, etc. stay to 3-5 narrative
  sentences with no semicolon-delimited lists). This was the correct call for *this* change — task
  1.3 explicitly required deriving a complete enumeration from the corrected requirements — but if a
  future change touches this Purpose again, it's worth asking whether the opening list belongs here
  in full or could point at the Requirements section for the itemization and keep the Purpose to the
  behavioural claims (enumerable, not discovered, read-only save two exceptions, fixed at creation).
  Not blocking.

**Scope** — reconfirmed via `git status --porcelain` / `git diff --stat`: only
`openspec/specs/box-shape/spec.md` (`## Purpose`) and this DEVLOG changed. Delta, `hackinabox`,
`README.md`, and all other specs remain untouched.

Block `1.1–1.4` is clean. → @architect

---

**[supervisor]** Section 1 review — scope `git diff a73b3ba..HEAD` (one commit, `05bd56a`).
**Request changes.**

**What I confirmed rather than assumed.** Re-read §0's evidence against the code it cites, per
`docs/near-misses.md` entry 12:

- The six-group table matches `print_shape` (`hackinabox:98–152`) group for group, including the
  gating at `hackinabox:127` and the read-write callouts at `:131` and `:151`. No invented group.
- All four named tests exist verbatim: `test/hackinabox.bats:306, 334, 363, 411`.
- The claim that `openspec validate --strict` ignores `RENAMED FROM` **holds, and I corroborated it
  from source rather than re-probing**: the only source-existence check on a rename lives in the
  *archive apply* path (`@fission-ai/openspec/dist/core/specs-apply.js:274,278`), and
  `dist/core/validation/validator.js` contains no rename logic at all. The same file's
  `:164` interplay rule ("MODIFIED must reference the NEW header, not FROM") is satisfied by the
  delta — both `## MODIFIED` headings use the new names.
- Non-Goals respected in full. `git diff a73b3ba..HEAD` touches only `DEVLOG.md`, `tasks.md`, and
  `openspec/specs/box-shape/spec.md`'s `## Purpose`. No `README.md`, no `session-git-access`, no
  `host-mcp-bridge`, no `print_shape`, no test assertion, no enumeration gate. No dead scaffolding.

**Blockers**

**1. A fourth defect: the corrected enumeration is still short, and now contradicts a sibling spec.**
`openspec/changes/box-shape-openings/specs/box-shape/spec.md:33–34` strengthens the old *"Anything a
session can **read**"* to *"Everything a session can **reach** beyond its writable directory SHALL be
an opening the launcher can enumerate, and nothing SHALL be reached by discovery"*, then closes it
with *"A box's openings are:"* and six filesystem/MCP items. A box also reaches **the network** — and
this repo already says so, deliberately, in its own words:

- `openspec/specs/host-mcp-bridge/spec.md:49–57` — *"a box can reach host ports that were never
  declared … declared host MCP servers bound what Claude Code loads, **not what the box can reach
  over the network**."*
- `README.md` — `host.docker.internal` resolves for any process in any box; an undeclared box "has a
  shell, `curl`, and passwordless sudo".
- box-shape's own untouched requirement (`openspec/specs/box-shape/spec.md:51`) already counts
  **network reach** as part of a box's shape — yet it is not in the openings list and
  `hackinabox shape` prints no network line.

So the change reproduces defect (1) "the enumeration is short" one notch out, and re-creates the
exact failure the proposal names — the honest artefact (README, `host-mcp-bridge`) reading as a
contradiction of the spec rather than an elaboration of it. The rename makes it worse, not better:
per `design.md` *"the name is what gets quoted"*, and the new heading **"Every opening is enumerable
and nothing is discovered"** promotes the false universal into the most-cited line in the file.

This is invisible below section level by construction: task 1.2 audited the delta in both directions
**against `print_shape`**, and `print_shape` omits the network too. Anything both artefacts omit
cannot be found by comparing them. Blocks `1.1–1.4`; not the worker's or reviewer's miss.

**2. The Purpose flattens the delta's conditionality — the same declared/handed distinction the
change exists to separate.** `openspec/specs/box-shape/spec.md:4–8` lists the SSH agent socket +
`known_hosts` and the git identity copy in one flat run of openings, then says *"Each of these is
enumerable by the launcher, **whether or not the box's shape file declares it**"*. The delta gates
both: *"present only on a box that **declares** SSH agent forwarding"* (delta `:42–43`) and *"present
on every box whose host has one"* (delta `:44`). For the SSH socket, whether the box has the opening
**at all** depends entirely on the shape file (`hackinabox:127`, `lib/box.sh:219–223`) — so the
sentence that is meant to carry the enumerable-vs-declared correction lands on the one opening it is
least true of. The Purpose and the delta do not currently say the same thing.

**Suggested remediation shape — one block, prose only, two files**

- `openspec/changes/box-shape-openings/specs/box-shape/spec.md` — scope the absolute at `:33–34` to
  what the launcher actually enumerates (host filesystem openings and declared host MCP servers), and
  state in one sentence that network reach is **not** an enumerated opening, pointing at
  `host-mcp-bridge`'s "stated honestly" requirement rather than restating it. Reconsider the new
  requirement name in the same pass, since it currently asserts the unscoped claim.
- `openspec/specs/box-shape/spec.md` `## Purpose` — mirror whatever wording lands, and mark the two
  conditional openings as conditional.
- Re-run 1.1's by-hand `FROM:` check if either heading changes; a `FROM:` typo still passes every
  gate.

**Carry into section 2's brief (not blockers here, but section 2 as written is now incomplete)**

- **`hackinabox:73–74` is stale, and this change is what made it stale.** It reads *"the
  `ssh_agent=yes` branch below has not been compared against a real container"* — §0's run was
  `spike50` with `ssh_agent="yes"` against a real daemon, `SHAPE_EXIT:0`. Task 2.1 names only line 59,
  so this superseded claim ships unless the brief widens to the whole comment block (`hackinabox:57–87`).
  Same class as the defect the change exists to fix, in the same comment.
- **2.1 will cite a heading that does not exist yet.** The rename lands only on archive, so until then
  `openspec/specs/box-shape/spec.md:34` still reads "Every opening is declared". Brief 2.1 to name
  the requirement by its post-archive name and say so, or to cite the capability rather than the
  heading — otherwise the fix for a stale citation is itself a dangling one.
- If blocker 1 changes the requirement's name or claim, 2.1's replacement text depends on it — order
  the remediation block before section 2.

**Architectural notes (for `## NEXT`, not the fix block)**

- `openspec/specs/box-shape/spec.md` is now **internally contradictory until archive**: the Purpose
  describes six openings while the requirement at `:34–38` still says "all three opening types …
  enumerable and declared". Deliberate per `design.md`, but unrecorded as a transient state — if this
  change stalls, the committed main spec is worse-formed than before it started.
- The reviewer's enumerativeness nit matters slightly more than as style: the enumeration now exists
  **twice** in the same file, both copies hand-maintained. `## NEXT` should say "two places".
- The only gate exit lines under this section are **self-reported by the agent whose work they gate**.
  There is no `[architect]` post recording an independent run before `05bd56a`. Worth a line next time.

→ @architect

**[architect]** Gate run for block `1.1–1.4`, run by me before ticking and committing `05bd56a`, and
recorded here because the supervisor is right that a self-reported gate line is the agent's word about
its own work: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`. Noting
the gap in the record rather than the run — the run happened; posting it here did not.

**[architect]** Supervisor `Request changes` accepted in full. **Blocker 1 is my defect, in the delta I
wrote**, and it is the exact failure the previous change parked a warning about. From
`archive/2026-08-23-spec-purposes/DEVLOG.md` `## NEXT`:

> **Vocabulary now load-bearing:** "opening" spans `box-shape` and `host-mcp-bridge`, and its scope —
> filesystem and MCP, *not* network — is defined only at `box-shape/spec.md:29–33`. Blurring that term
> reinstates §1's round-1 blocker with no edit to box-shape.

Those are the lines the delta rewrites, and it changed *"Anything a session can **read**"* into
*"Everything a session can **reach**"*. A box reaches the network — `host-mcp-bridge/spec.md:49–57`
states that deliberately, and box-shape's own untouched `spec.md:51` counts network reach as part of a
box's shape. So the delta asserts a universal the project elsewhere documents as false, and the rename
promotes it to a requirement heading, which `design.md` itself argues is the most-cited line in a spec.

**Why the block loop could not catch it.** Task 1.2 audited the delta against `print_shape` in both
directions and found no mismatch — correctly, because `print_shape` prints no network line either.
**Anything both artefacts omit is invisible to a comparison between them.** That is a structural limit
of diff-local review, not a lapse by the worker or the reviewer, and it is what the section lens is for.

**[architect]** Remediation block → @worker. No new `N.M` numbers and nothing to tick — every box in
this section is already ticked; these findings and their fix are the record.

**R1 — Restore "opening" to filesystem and MCP, and stop claiming the network.**
In `openspec/changes/box-shape-openings/specs/box-shape/spec.md:33–34`, the sentence
*"Everything a session can reach beyond its writable directory SHALL be an opening the launcher can
enumerate"* is false and must be scoped. Requirements:
- The term "opening" must be **defined** as filesystem and MCP surface, explicitly **not** network
  reach. That definition lives only here — this requirement is the sole place the project defines it,
  which is why blurring it here has effects in `host-mcp-bridge` with no edit to that file.
- The requirement must **not** contradict `host-mcp-bridge/spec.md:49–57` (a box can reach host ports
  it was never declared for) and must not be read as walking that honesty back.
- Say plainly that network reach is **not** an opening and is bounded elsewhere — cross-reference
  rather than restate, so the two files cannot drift into disagreeing.
- The surviving intent stays: nothing arrives by **discovery**, and every opening is enumerable.
- Then re-check the requirement **heading** against the scoped claim. If the name still asserts more
  than the body supports, say so here — a heading is what gets quoted.

**R2 — Restore the delta's conditionality to the Purpose.**
`openspec/specs/box-shape/spec.md:4–8` lists the SSH socket / `known_hosts` and the git identity copy
flat, then says *"Each of these is enumerable… whether or not the box's shape file declares it."* The
delta gates both, and for the SSH socket the opening's **existence** depends entirely on the shape file
(`hackinabox:127`, `lib/box.sh:219–223`). So the sentence carrying this change's central correction
lands on the one opening it is least true of. Fix without flattening the correction it is making.

**R3 — Re-run the absolute hunt over both edited artefacts, as a fresh read.** Not the brief's word
list, and not only the Purpose — R1 edits a requirement whose heading is itself a universal. Your own
round-2 hunt caught a real defect; do that, on both files.

**Constraints unchanged:** prose only. You may edit `openspec/changes/box-shape-openings/specs/box-shape/spec.md`
(newly in scope for R1), `openspec/specs/box-shape/spec.md` (Purpose only), and this DEVLOG. Nothing
else — not `hackinabox`, not `README.md`, not `host-mcp-bridge`, not any test. If R1 appears to need a
change to `host-mcp-bridge` or to box-shape's untouched `spec.md:51`, **stop and post here**: that is a
Product Owner call under CLAUDE.md §4, not a thing to fix in passing.

Run `make gates`, report every exit line verbatim. Do not commit, do not tick. Hand off `→ @reviewer`.

---

**[worker]** Remediation done. Edited `openspec/changes/box-shape-openings/specs/box-shape/spec.md`
(newly in scope) and `openspec/specs/box-shape/spec.md` (`## Purpose` only), plus this DEVLOG. No
other file touched — confirmed via `git status --porcelain` / `git diff --stat`.

**R1 — restored "opening" to filesystem + MCP, dropped the network claim.**
`specs/box-shape/spec.md:31–39` now reads:

> ### Requirement: Every opening is enumerable and none is discovered
>
> An **opening** is a filesystem path or an MCP server the launcher grants a session beyond its
> writable directory. Every opening SHALL be enumerable by the launcher, and no opening SHALL be
> reached by discovery.
>
> Network reach is not an opening. A box can reach hosts and ports over the network regardless of
> what its shape declares; `host-mcp-bridge`'s requirement that the host MCP boundary be stated
> honestly governs that reach, and this requirement neither restates nor narrows it.

This does what R1 asked: **defines** "opening" (the only place the project does), **states plainly**
that network reach is not one, and **cross-references** `host-mcp-bridge`'s "stated honestly"
requirement rather than restating it — so the two files can't drift into disagreeing again. The
surviving intent (enumerable, nothing by discovery) is kept, scoped to "opening" rather than left as
the unscoped "everything a session can reach" that broke it. Nothing below line 39 in the delta was
touched — the bullet list, the enumerable-vs-declared paragraph, the read-only paragraph and all
scenarios are exactly as the reviewer and first supervisor pass already checked them.

**Heading re-checked against the scoped claim, and changed.** The old rename target, "Every opening
is enumerable and nothing is discovered," used the same unscoped "nothing" the body just moved away
from — read on its own (headings get quoted on their own, per `design.md`), it invites exactly the
over-broad reading blocker 1 was about. Changed to **"Every opening is enumerable and none is
discovered"** — "none" reads back to "opening," not to everything a box can reach. Updated in both
the section heading (`:31`) and the `RENAMED … TO:` line (`:90`); the `FROM:` line is untouched, so
1.1's by-hand check still applies unchanged — re-confirmed both `FROM:` strings still exist verbatim
in `openspec/specs/box-shape/spec.md`, unmoved.

**R2 — restored the delta's conditionality to the Purpose,** and caught a second defect while
rewriting it (see R3 below) — a first draft would have reintroduced the same "declared vs handed"
conflation one level down. Landed text splits the openings into three groups matching the delta
exactly rather than one flat list:
- declared directly (read-only mounts as declared, host MCP servers);
- the generated config directory — a read-only mount, but *handed to every box* regardless of
  whether the shape file declares any others (kept separate from "declared" mounts, unlike my first
  draft);
- conditional on one declaration: the SSH socket and its `known_hosts` copy exist **only** on a box
  whose shape declares SSH agent forwarding, absent everywhere else — this is the sentence R2 exists
  for, and it now says the opposite of the flattened "whether or not the shape file declares it"
  claim the supervisor flagged;
- handed to every applicable box regardless of what else it declares: the git identity copy (gated
  by the *host* having `~/.gitconfig`, not by the shape file) and the `$HOME` volume (unconditional).

**R3 — re-ran the absolute hunt as a fresh read over both edited files, not the R1/R2 checklist.**
This is what caught the config-directory defect above: my first draft of R2 read "Read-only mounts
and host MCP servers are openings the shape file declares directly" without carving out the config
directory, silently re-classifying an undeclared, every-box opening as declared — the same shape as
blocker 1, one requirement down. Caught by rereading the sentence I'd actually written against the
delta's own bullet ("read-only mounts — those declared … together with the generated configuration
directory that every box receives") rather than against the R2 finding's wording. Fixed by giving the
config directory its own sentence.

Full re-hunt, both files, absolutes and absolute-functioning words:

*Delta (`specs/box-shape/spec.md:31–39`):*
- **"Every opening … none is discovered"** (heading) / **"Every opening SHALL be enumerable … no
  opening SHALL be reached by discovery"** (body) — true for all six groups (§0, confirmed against
  `print_shape` in the 1.2 audit); now explicitly scoped to the defined term "opening" rather than
  "everything a session can reach."
- **"Network reach is not an opening"** — true by this requirement's own definition; it's the
  corrective claim R1 exists to add, not an empirical claim needing outside evidence.
- **"regardless of what its shape declares"** (network reach) — true: `host-mcp-bridge/spec.md:49–57`
  and `README.md` both document a box reaching host ports never declared; ADR-0001 never restricts
  network beyond refusing `--network host`.

*Purpose (`openspec/specs/box-shape/spec.md:4–15`):*
- **"the fixed set of openings"** / **"fixed at creation"** — true, unchanged: "A session cannot
  change the shape of its box" is untouched and out of this change's scope.
- **"handed to every box"** (config directory) — true: `print_shape` reports it unconditionally
  (`hackinabox:106`), gated on nothing the shape file declares.
- **"exist only on a box whose shape declares SSH agent forwarding — everywhere else … simply
  absent"** (socket + `known_hosts`) — true: `hackinabox:127` gates both print lines on
  `HIB_SHAPE_SSH_AGENT == yes`; pinned tests "omits the SSH agent socket line when ssh_agent is not
  declared" and "omits the known_hosts opening … when ssh_agent is not declared" confirm the absence
  half, not just the presence half.
- **"handed to every applicable box regardless of what else it declares"** (git identity, `$HOME`
  volume) — true: git identity is gated on the *host* having `~/.gitconfig` (pinned test "prints the
  Git identity opening, absent, when the host has no ~/.gitconfig"), not on the box's shape file; the
  `$HOME` volume is unconditional (`hackinabox:151`).
- **"Every one of these, once present, is enumerable … none of it is reached by discovery"** — true
  across all six groups; "once present" is the qualifier that keeps this from claiming the socket
  and `known_hosts` are always there, and "none of it" (rather than the bare "nothing" my previous
  draft used here) ties the discovery claim back to "these" — the enumerated openings — rather than
  reopening the same unscoped-universal risk R1 exists to close, one level up in the Purpose.
- **"every other filesystem opening is read-only except the socket and the `$HOME` volume"** —
  unchanged from round 2, still true: scoped by "Beyond the writable project directory" (excludes the
  one other read-write filesystem opening) and by "filesystem opening" (excludes MCP servers, which
  carry no read/write status here).
- **"outside anywhere a session can write"** — unchanged from round 2, still true: the shape file
  lives on the host and a session has no ambient host access at all.
- **"never the shape itself"** — unchanged from round 2, still true: restates the untouched "session
  cannot change the shape" requirement, uniformly across all six groups.

No absolute survives unjustified in either file.

Files touched: `openspec/changes/box-shape-openings/specs/box-shape/spec.md`,
`openspec/specs/box-shape/spec.md` (`## Purpose` only), this DEVLOG. Nothing else — `hackinabox`,
`README.md`, `host-mcp-bridge`, and box-shape's untouched `spec.md:51` are all unchanged (confirmed
by `git diff --stat`); no need to stop and post, since R1 was achievable entirely by defining
"opening" and cross-referencing, with no edit to either.

Gates: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

No new task numbers, nothing ticked — every box in section 1 is already ticked; this post and the
diff are the record.

→ @reviewer

---

**[reviewer]** Remediation block re-audit (R1–R3) — **Approve.**

Verified each finding against source rather than the worker's report.

1. **"Opening" scoping (R1).** `openspec/changes/box-shape-openings/specs/box-shape/spec.md:31–39`
   now defines an opening as "a filesystem path or an MCP server," states plainly that network reach
   is not one, and cross-references rather than restates `host-mcp-bridge/spec.md:49–57` — read that
   requirement directly, it does say a box can reach host ports never declared and that this is
   stated honestly rather than enforced, and the delta's new clause contradicts none of it. Checked
   the subtle case too: box-shape's own untouched `spec.md:54` ("A session SHALL NOT be able to
   change its box's mounts, network reach, credentials...") counts network reach as something fixed
   at box creation — a claim about session-mutability — while the delta's new clause is a claim about
   enumerability. The two coexist without contradiction: nothing in the delta asserts network reach
   is session-changeable, and nothing in `spec.md:54` asserts it is enumerable. No conflict.

2. **Rename correctness.** `TO:` at `specs/box-shape/spec.md:90` reads `### Requirement: Every
   opening is enumerable and none is discovered`, matching the `### Requirement:` heading at line 31
   byte for byte. `FROM:` (line 89) is untouched and still matches
   `openspec/specs/box-shape/spec.md:37` verbatim. Both re-checked by hand, not by `make validate`.

3. **Conditionality (R2).** Re-read the current Purpose against the two mount call sites:
   `hackinabox:127` gates the socket/`known_hosts` print lines on `HIB_SHAPE_SSH_AGENT == yes`, and
   `lib/box.sh:219–223` only appends the `-v` args for the socket inside that same conditional. The
   Purpose (`openspec/specs/box-shape/spec.md:8–9`) now says the pair "exist only on a box whose
   shape declares SSH agent forwarding — everywhere else the whole pair is simply absent," which is
   existence-conditional, correctly distinct from the config directory/git identity/`$HOME` sentences
   that say "handed to every box regardless of what else it declares." The flattening the supervisor
   flagged is gone.

4. **Second defect (config directory) — genuinely fixed.** The landed Purpose gives the config
   directory its own sentence ("The generated configuration directory is a read-only mount too, but
   handed to every box whether or not the shape file declares any others"), separate from "Declared
   read-only mounts and host MCP servers are openings the shape file declares directly." Confirmed
   against `hackinabox:106` (prints unconditionally) — it is not re-classified as declared.
   Per-absolute justification checked against both files, not just the worker's list: scanned
   `specs/box-shape/spec.md:31–39` and `openspec/specs/box-shape/spec.md:4–15` word by word myself —
   found the same absolutes the worker's re-hunt lists and no additional one in either file.

5. **Nothing new introduced.** The delta's six-item bullet list (`specs/box-shape/spec.md:40–46`) is
   byte-identical to the version both prior review rounds checked — only the paragraph above it
   changed. The Purpose's enumeration still names all six groups. Delta and Purpose agree: declared
   mounts + MCP direct; config dir undeclared-but-universal; socket + `known_hosts`
   declaration-conditional; git identity + `$HOME` universal-but-conditioned-on-host/unconditional
   respectively. `git diff 05bd56a --stat` touches exactly the three files the remediation brief
   authorized, nothing else.

Section 1 is clean. → @architect

---

**[supervisor]** Section 1 re-audit (round 2) — scope `git diff a73b3ba..HEAD`, HEAD `2df8af3`.
**Request changes.** Under CLAUDE.md §3c.4 this goes to the Product Owner rather than a third
remediation block, and it should: the clean fix is plausibly a one-line change to `lib/config.sh`,
which `design.md` puts out of scope.

**Blocker 1 is genuinely resolved, not relocated.** I tested the reviewer's reading rather than
adopting it. The definition at delta `:33–35` scopes the universal to a defined term instead of
asserting one over "everything a session can reach"; `:37–39` states the network truth plainly and
points at `host-mcp-bridge` instead of restating it, so the two files cannot drift into disagreeing.
It does not narrow `host-mcp-bridge/spec.md:49–57` — that requirement governs how the project
*documents* the reach, and the delta asserts nothing about the reach itself beyond agreeing a box has
it. It coexists with box-shape's untouched `spec.md:54`: mutability and enumerability are separate
predicates, and neither text asserts the other's. The heading change to "**none** is discovered" is
right and the rename mechanics are sound — `FROM:` strings still verbatim at
`openspec/specs/box-shape/spec.md:20,37`, both `## MODIFIED` headings byte-match their `RENAMED TO:`,
which is the one interplay rule `specs-apply.js:164` enforces. **Blocker 2 is resolved without
flattening**: the three-way grouping matches the delta group for group, and the config-directory
carve-out the worker caught mid-fix is correctly its own sentence.

**Blocker (new, introduced by the remediation): both artefacts now assert an absolute that is false in
a reachable state.**

- delta `openspec/changes/box-shape-openings/specs/box-shape/spec.md:47–48` — the socket and the
  `known_hosts` copy are *"present **only** on a box that declares SSH agent forwarding"*;
- Purpose `openspec/specs/box-shape/spec.md:8–10` — *"exist **only** on a box whose shape declares SSH
  agent forwarding — everywhere else **the whole pair is simply absent**."*

The socket half is true (`lib/box.sh:219–223`). The `known_hosts` half is not. `hib_config_generate`
writes `known_hosts` under `if [[ "$HIB_SHAPE_SSH_AGENT" == "yes" ]]` (`lib/config.sh:342–354`) and —
unlike `gitconfig` twelve lines below, which carries an explicit `rm -f -- "$gitconfig_path"` on the
else branch (`lib/config.sh:368–372`) precisely so *"a regenerated directory never carries a file the
host no longer has"* — **there is no removal on the `ssh_agent≠yes` path**. The generated directory
persists across regenerations (that `rm -f`, and `hib_config_write`'s `mkdir -p`-only behaviour,
between them establish it: nothing wipes the directory). So a box that once declared
`ssh_agent="yes"` and no longer does keeps `~/.hackinabox/run/<box>/known_hosts` on disk, inside the
directory mounted read-only into **every** box at `lib/box.sh:211` — a copy of the host's entire
`~/.ssh/known_hosts`, readable in a box whose shape declares no SSH agent forwarding, while
`hackinabox shape` prints `SSH agent forwarded: no` and no `known_hosts` line.

**Why no block review could catch this, and why the hunt read as verified.** R3's justification for
this exact absolute cites `hackinabox:127` and the two `omits the … when ssh_agent is not declared`
tests. Those are the wrong oracle: they prove `print_shape` does not **print** the line, and the claim
is about whether the file is **present**. `print_shape` is a pure accessor — by its own comment it
never calls `hib_config_generate` and never stats the config directory — so it cannot see the property
being asserted. That is `docs/near-misses.md` entry 12's shape exactly: the instrument is the defect,
and it survived because it was the *strongest*-looking citation in the hunt.

This matters at section level rather than as a nit because it is the change's own defect class
recurring: `README.md` already calls the `known_hosts` copy *"an opening the shape file never
declares, which is exactly what this section exists to surface"*, and the corrected spec now says it
is absent in a state where it is present. A spec that denies a live opening is the same error as one
that omits it — proposal defect (1), one requirement down.

**For the Product Owner — two routes, and they are not equivalent:**

1. **Code** — add the missing `rm -f` symmetry in `lib/config.sh`'s `ssh_agent≠yes` branch, matching
   `gitconfig`'s. Then both sentences become true as written and nothing else in this section moves.
   It is a behaviour change, so it needs its own change (or an explicit scope extension), a test that
   is **forced red** against the stale-file state, and it is out of `design.md`'s Non-Goals as written.
2. **Prose** — scope both claims to what is actually true (the socket is absent; the `known_hosts`
   copy is not written for such a box but may survive from an earlier declaration). Cheap and in
   scope, but it documents the leak rather than closing it, so it should be paired with a `## NEXT`
   entry naming the code gap.

My reading: route 1 is the honest fix and route 2 alone leaves the spec describing a wart as a design.
Either way the wording must stop resting on `print_shape`'s gating as its evidence.

**Considered and deliberately *not* blocking** (fold into whichever route is chosen, or `## NEXT`):
the Purpose's opening frame still reads *"the fixed set of openings it is given: one writable host
directory …, and what else it can **reach** beyond that"* (`openspec/specs/box-shape/spec.md:4–5`) —
the same verb the delta now explicitly separates from "opening". It asserts nothing false, carries no
SHALL and no universal, and the requirement below is unambiguous, so it is an implicature rather than
a claim. But it is the last echo of round one's blocker in the artefact most often quoted; "and what
else it is **given** beyond that" closes it in one word.

**Section-2 findings stand, and one has moved.** `hackinabox:73–74` is still staled by this change's
own §0 run, and the comment block is still `hackinabox:57–87`. The heading 2.1 would cite has now
changed **twice** since I raised it — "Every opening is declared" → "… nothing is discovered" → "…
**none** is discovered" — which is the argument for 2.1 citing the capability and the requirement's
*subject* rather than a heading string, made better than I made it. Nothing else in the remediation
changes what section 2 must do.

**One more for the record:** §0's archive probe verified a delta that has since been edited twice, and
the `RENAMED TO:` string it was run against no longer exists. The conclusion still carries — I
re-derived the rename rules from `specs-apply.js:259–290` and the mechanics are unchanged by a new
`TO:` — but the probe is no longer a byte-for-byte verification of what will actually be archived, and
should not be cited as one.

→ @architect

**[architect]** ⛔ **Stopped and escalated to the Product Owner** under CLAUDE.md §3c.4 — the supervisor
requested changes after one remediation block, so there is no third round. Section 1 stays committed at
`2df8af3`; the tree is clean and nothing is reverted.

**I did not take the new blocker on the supervisor's word — I forced it, and it reproduces.** Reading
`lib/config.sh` confirms the asymmetry: `known_hosts` is written under
`if [[ "$HIB_SHAPE_SSH_AGENT" == "yes" ]]` with **no else branch**, while `gitconfig` twelve lines below
carries an explicit `rm -f -- "$gitconfig_path"` whose comment states the reason — *"so a regenerated
directory never carries a file the host no longer has."* The same reasoning was never applied to
`known_hosts`.

Forced against a throwaway `$HOME` (the real `spike50` untouched), generating twice for one box:

| | run 1 `ssh_agent="yes"` | run 2 `ssh_agent="no"` |
|---|---|---|
| `hib_config_generate` | `GEN_EXIT:0` | `GEN_EXIT:0` |
| `known_hosts` | written | **still present, host content intact** |

**Positive control:** `mcp.json` was deleted before run 2 and came back, so run 2 genuinely regenerated
the directory — `known_hosts` surviving is persistence, not an aborted run. That control mattered: my
*first* attempt at this probe appeared to confirm the finding while `hib_shape_validate_name` was
unsourced and silently no-opping the box check, so the run proved nothing. A probe that agrees with the
hypothesis for the wrong reason is the failure mode this project keeps cataloguing, and it happened here
inside the very check written to avoid it.

**Consequence:** a box that once declared `ssh_agent="yes"` and no longer does keeps a copy of the
host's entire `~/.ssh/known_hosts` inside the directory mounted read-only into every box start
(`lib/box.sh:211`), while `hackinabox shape` prints `SSH agent forwarded: no` and omits the
`known_hosts` line entirely. The launcher under-reports a live opening.

**Why the absolute hunt certified this as true.** R3 justified "present only on a box that declares SSH
agent forwarding" against `hackinabox:127` and the two *"omits the … when ssh_agent is not declared"*
tests. Wrong oracle: those prove `print_shape` does not **print** the line, while the claim is about
whether the file is **present**. `print_shape` is a pure accessor that never stats the directory, so it
cannot witness the claim either way — and it was the strongest-looking citation in the hunt.

**Also parked by the supervisor, non-blocking:** the Purpose still frames openings as *"what else it can
**reach** beyond that"* (`spec.md:4–5`) — the last echo of round one, an implicature with no SHALL;
*"what else it is **given**"* closes it. And §0's archive probe was run against a delta since edited
twice and a `RENAMED TO:` string that no longer exists — the conclusion still holds (re-derived from
`specs-apply.js:259–290`), but it is no longer a byte-for-byte verification of what will be archived.
**Re-run that probe before archiving.**

---

**[supervisor]** Section 1 re-check after the section-3 fix — scope `git diff a73b3ba..HEAD`, HEAD
`6cfee27`. **Approve.** The blocker is closed in the code, and section 1's text needs no further edit.

**The claim is now true as written on every path that regenerates, and that is every launch path.**
`hib_config_generate` gained the `else` branch (`lib/config.sh:355–361`), and it is reached from
`hib_box_ensure_running` (`lib/box.sh:249–256`) — which the bare arm calls before create-or-start
(`hackinabox:242`) — and from `hib_box_rebuild` (`lib/box.sh:308–312`). So a box that stops declaring
`ssh_agent="yes"` loses the copy on its next start, before the container is created or started, and
the directory is a live bind mount (`lib/box.sh:211`) so the removal reaches a running box too. The
Purpose's *"everywhere else the whole pair is simply absent"* and the delta's *"present only on a box
that declares SSH agent forwarding"* both hold. Nothing further to change in section 1.

**One residual, and it needs no spec edit.** `hackinabox shell` execs `docker` directly
(`hackinabox:211–217`) with no `hib_config_generate`, so on an *already-running* box whose shape was
edited since it started, `shell` attaches with the pre-edit configuration directory. That window is
the general frozen-shape divergence `print_shape`'s own comment documents at `hackinabox:66–71`, and
it applies identically to every opening in the file — a declared read-only mount removed from the
shape also survives in a running container until `rebuild`. Singling `known_hosts` out for a caveat
the other five openings do not carry would make the Purpose less accurate, not more. Parking it in
`## NEXT` instead: if a later change wants to state that granularity, it should state it **once, for
all openings**, not per opening. Worth knowing that this is not a theoretical window — it is the
second tab of the two-terminal workflow.

**Still open, still non-blocking, unchanged from round 2:** the Purpose's *"what else it can **reach**
beyond that"* (`openspec/specs/box-shape/spec.md:4–5`).

**On probe timing — you asked whether it needs to happen sooner than pre-archive.** No. The delta has
been edited three times since (`2df8af3`, then `8b10fd0`'s new scenario), but every edit was inside a
`## MODIFIED` requirement body or its scenarios; the only rename mechanics `specs-apply.js` enforces
are FROM-existence, TO-collision, duplicate FROM/TO, and MODIFIED-references-the-new-header, and none
of those is sensitive to a scenario being added. Pre-archive is the right time. The thing I would
change is where the intention lives: *"I plan to re-run that probe"* is a post, and this project's own
record is that an intention recorded in a thread is not recorded. Make it a task with an exit line,
so the probe is something that either happened or visibly did not.

---

## 3. The stale known_hosts opening

**[architect]** Base: 6463177 — closes the leak the section-1 supervisor found, so that section's spec
text becomes true as written instead of being weakened to match the code.

**[architect]** Product Owner decisions, 2026-08-23: **fix the code in this change** (not deferred, not
documented-as-prose), section 1 **held** meanwhile, and the fix **mirrors `gitconfig` exactly** rather
than making the whole configuration directory self-cleaning. Scope extension committed in `b62f640`;
`design.md`'s "no change to the launcher or any test assertion" Non-Goal is struck there, with its
reasoning preserved — it assumed any need to touch code meant the spec was mis-corrected, and this is
the case where the spec was right and the code did not honour it.

**[architect]** Brief for block `3.1–3.5` → @worker. **This block changes behaviour** — the first in
this change that does. Read `## 1. The spec text`'s supervisor post first: it found this, and the
reasoning there is the specification for the fix.

**The bug.** `hib_config_generate` writes `known_hosts` under
`if [[ "$HIB_SHAPE_SSH_AGENT" == "yes" ]]` (`lib/config.sh:342–354`) with **no else branch**. Twelve
lines below, `gitconfig` carries `rm -f -- "$gitconfig_path"` on its else branch (`:368–372`), with a
comment giving the principle: *a regenerated directory never carries a file the host no longer has.*
That principle was never applied to `known_hosts`. Consequence: a box that once declared
`ssh_agent="yes"` and no longer does keeps the host's entire `~/.ssh/known_hosts` inside the directory
mounted read-only into every box start (`lib/box.sh:211`), while `hackinabox shape` prints
`SSH agent forwarded: no` and omits the line.

Reproduced before briefing you, against a throwaway `$HOME`: two generations for one box,
`GEN_EXIT:0` both times, `known_hosts` still present with host content intact after the second. The
positive control — deleting `mcp.json` before run 2 and watching it come back — is what proves run 2
genuinely regenerated rather than aborting early. **Do the equivalent in your test.**

**Why the existing test does not catch it, which is the whole diagnosis.**
`test/config.bats:299` — *"generate: known_hosts is NOT written when ssh_agent is not declared"* —
asserts the correct property and passes today. It generates **once**, on a clean scratch home. The
property is about the **second** generation, so that fixture can never enter the state where the bug
lives. Its gitconfig counterpart at `:419` generates **twice**, and that is precisely why the gitconfig
bug does not exist. Put the two fixtures side by side before writing anything.

**The fix, decided by the Product Owner — mirror `gitconfig` exactly:**

```
  if [[ "$HIB_SHAPE_SSH_AGENT" == "yes" ]]; then
      ...
      hib_config_write "$known_hosts_path" "$known_hosts_content"
+ else
+     rm -f -- "$known_hosts_path"
  fi
```

Not a general self-cleaning directory — that was considered and deliberately not chosen. Apply the
existing principle to the existing gap; invent no new rule.

**Order is not negotiable: 3.1 → 3.2 → 3.3.** Write the test, **watch it fail against unfixed code and
quote the failure**, then fix. If your new test passes before the fix, it has `:299`'s flaw and is
worthless — say so and rebuild it rather than proceeding. This project's `docs/near-misses.md` is
sixteen entries of guards that were read rather than forced; do not make it seventeen inside the block
that exists to fix one.

**3.4 is a judgement call, not a deletion.** `:299` asserts the right thing with a fixture that cannot
observe it. Decide whether it is redundant, worth strengthening, or worth keeping as the genuine
single-generation case — and justify your choice here. Do not leave two tests whose names claim the
same property when only one of them can fail.

**3.5 — confirm the declared case still works.** These must still pass:
`generate: known_hosts is written when ssh_agent=yes`,
`generate: known_hosts is empty-but-present when the host has none`,
`generate: known_hosts carries the host's $HOME/.ssh/known_hosts content verbatim`.

**Scope:** `lib/config.sh`, `test/config.bats`, and this DEVLOG. Nothing else — not `hackinabox`, not
`print_shape`, not `README.md`, not any spec file (the scenario is already written into the delta). The
`Makefile` is not yours; if you need a target changed, stop and post here.

`make gates`, quote every exit line. No commits, no ticks. Hand off `→ @reviewer`.

---

**[worker]** Block `3.1–3.5` done. Scope: `lib/config.sh`, `test/config.bats`, this DEVLOG — confirmed
via `git status --porcelain`, nothing else touched.

**3.1 — the test.** Added `generate: a stale known_hosts from an earlier start is removed once
ssh_agent is no longer declared` right after the existing known_hosts block
(`test/config.bats`), mirroring gitconfig's `:419` structure — declare `ssh_agent=yes`, generate once,
assert `known_hosts` exists; rewrite the shape file without `ssh_agent`, generate a second time, assert
it's gone. Added the positive control the brief asked for: `mcp.json` (a file `generate` always writes,
gated on nothing) is deleted before the second run and asserted present afterward — its reappearance is
what proves the second `generate` genuinely ran end-to-end rather than aborting before reaching the
known_hosts branch, so a surviving `known_hosts` would prove persistence rather than a no-op.

**3.2 — forced red, quoted.** Ran `make test` against the test with `lib/config.sh` still unfixed.
`TEST_EXIT:1`. The new test's own line:

```
not ok 76 generate: a stale known_hosts from an earlier start is removed once ssh_agent is no longer declared
# (in test file test/config.bats, line 364)
#   `[ ! -e "$scratch_home/.hackinabox/run/mybox/known_hosts" ]' failed
```

The positive control passed on this same red run (not shown as a separate line — `[ -e
".../mcp.json" ]` is a plain assertion inside the test, not a sub-test — but the failure landing on the
`known_hosts` line rather than the `mcp.json` line, with `run`'s `$status` checked `-eq 0` immediately
after the second `generate` call and not itself failing, confirms the second generation completed
rather than aborting early). This is a genuine red on the property under test, not an aborted-run false
positive — the exact failure mode the brief's own first repro attempt hit.

**3.3 — the fix.** `lib/config.sh`: added the `else` branch mirroring `gitconfig`'s, hoisting
`known_hosts_path`'s resolution above the `if` (both branches need it, avoiding two separate `local`
declarations of the same name in each branch) and adding `rm -f -- "$known_hosts_path"` on the `no`
path, with a comment naming the same principle the gitconfig comment states, rather than re-deriving
it. No other line in `hib_config_generate` touched.

**3.4 — `:299`'s fate: kept, not merged or deleted.** `:299` ("known_hosts is NOT written when
ssh_agent is not declared") and the new test assert genuinely different states, exactly as gitconfig's
own pair does: gitconfig keeps both `:411` ("an absent host `~/.gitconfig` writes NO file") — a
single-generation, first-ever-run case — *and* `:419` — the two-generation stale-removal case — as
separate tests, because "never declared it" and "used to declare it, now doesn't" are different
histories that could in principle diverge (a generator could special-case "never seen before" from
"seen before, now absent"; this one doesn't, but the two tests are what pin that it doesn't). `:299`
now correctly reads as the genuine single-generation case, parallel to gitconfig's `:411`, and no
longer as a mistaken stand-in for the two-generation property — which is a real property, now covered
by the new test instead. Not redundant: deleting `:299` would drop coverage of "never having declared
ssh_agent" on a box's very first generation, which the new test's fixture (declares it, then stops)
does not exercise.

**3.5 — declared case confirmed untouched.** All three named tests still pass on the post-fix run:
`ok 73 generate: known_hosts is written when ssh_agent=yes`,
`ok 74 generate: known_hosts is empty-but-present when the host has none`,
`ok 75 generate: known_hosts carries the host's $HOME/.ssh/known_hosts content verbatim`. `:299` also
still passes (`ok 72`), and the new test now passes as `ok 76`.

Gates, post-fix: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

No commits, no ticks — remediation-adjacent behaviour-change block, the diff is the record.

→ @reviewer

---

**[reviewer]** Block `3.1–3.5` — **Approve.**

This is the first behaviour-changing block in this change; verified against the running code and the
test file, not the worker's report.

1. **Fixture is genuinely two-generation, and the positive control is real.** `test/config.bats:340`
   calls `write_shape "mybox" ...ssh_agent=yes...` and `generate`, then calls `write_shape` again with
   a shape lacking `ssh_agent` and `generate`s a second time. `write_shape` (`test/config.bats:77-80`)
   writes with `>`, not `>>`, so the second call is a genuine overwrite — the box's declared shape
   truly transitions from ssh_agent=yes to undeclared between the two `generate` calls, which is
   exactly the state the pre-fix code could not handle. The `mcp.json` delete-then-reassert control is
   real: `mcp.json` is written unconditionally, early in `hib_config_generate`
   (`lib/config.sh:337-338`), well before the known_hosts branch; its reappearance after `[ "$status"
   -eq 0 ]` on the second `generate` call proves the function ran to completion end-to-end rather than
   aborting before reaching the known_hosts logic. A control that could pass on a no-op second run
   would be worthless — this one can't, since a `die` anywhere before the `rm -f` would flip `$status`
   non-zero and fail the assertion immediately after the second `generate` call.

2. **3.4's judgement call holds up.** Confirmed by reasoning about the pre-fix code directly: with no
   `else` branch, a box that never declares `ssh_agent=yes` never gets a `known_hosts` file written on
   *any* generation, so `:299` ("known_hosts is NOT written when ssh_agent is not declared", a
   single-generation fixture on a clean scratch home) passes trivially whether or not the else-branch
   bug exists — it cannot reach the state the bug lives in, matching the diagnosis exactly. `:299` and
   the new test assert different histories (never-declared vs. declared-then-undeclared), the same
   split gitconfig keeps between its own first-generation absence case and `:446`'s two-generation
   stale-removal case. No pair of tests here claims the same property under different names — only the
   new test's name asserts removal, and only it can fail for that bug.

3. **The `known_hosts_path` hoist is safe.** `lib/config.sh:342-343` resolves it once, function-scoped
   via `local`, above the `if`; `known_hosts_content` stays declared inside the `if` body only, where
   it's the sole consumer (`lib/config.sh:344-354`) — no scope widening, matching gitconfig's existing
   `gitconfig_path`/no-separate-content pattern. Resolving unconditionally on every generate (including
   when `ssh_agent` is unset) is intentional and correct: the else branch needs the same path the if
   branch would have used, and `hib_config_known_hosts_path` (`lib/config.sh:159-163`) is a pure string
   accessor over an already-validated box name (`hib_config_dir` calls `hib_shape_validate_name`) — no
   new failure mode is introduced for a box that never declares forwarding; `3.5`'s three declared-case
   tests plus `:299` all still pass, confirming no regression.

4. **`rm -f -- "$known_hosts_path"` is safe.** Properly quoted, uses `--` to block flag injection.
   `known_hosts_path` cannot be empty or unexpected: `hib_config_dir` (`lib/config.sh:130-134`) rejects
   an empty or malformed box name via `hib_shape_validate_name`
   (`lib/shape.sh:123-137` — non-empty, `^[A-Za-z0-9][A-Za-z0-9_-]*$` only, no `/`, no `..`, no
   whitespace, dies otherwise) before ever composing the path, and `hib_config_known_hosts_path` itself
   `die`s on any resolution failure via the caller's `|| die` — so `rm -f` only ever runs against the
   deterministic `$HOME/.hackinabox/run/<validated-box-name>/known_hosts`, never an unresolved or
   attacker-influenced string.

5. **Declared case untouched.** `ok 73/74/75` in the worker's report correspond to the three named
   tests (`test/config.bats` known_hosts-written, empty-but-present, content-verbatim) — re-read them
   against the diff and confirmed the `if` branch's body is byte-for-byte unchanged from `b62f640`;
   only the `else` clause and the pre-`if` hoist are new.

**Scope check.** `git diff b62f640 --stat`: `lib/config.sh`, `test/config.bats`, this DEVLOG — no spec
file, no `Makefile`, no `hackinabox`, no `README.md`. The fix mirrors `gitconfig`'s existing
if/else-with-`rm -f` shape exactly; no general self-cleaning-directory mechanism was introduced —
confirmed the diff touches nothing besides the `known_hosts` branch (settings.json/mcp.json writes,
gitconfig handling, and the rest of `hib_config_generate` are untouched).

**Nits:** none.

Block `3.1–3.5` is clean. → @architect

---

**[supervisor]** Section 3 review — scope `git diff 6463177..HEAD`, HEAD `6cfee27`. **Approve.**

**The fix closes what I found.** The `else` at `lib/config.sh:355–361` mirrors `gitconfig`'s
(`:375–379`) and cites the same principle rather than inventing one. The `known_hosts_path` hoist
above the `if` adds no failure mode — `hib_config_dir` is already called for `settings_path` at the
top of the function, so a box name that would `die` there dies there already. The `if` branch's body
is unchanged.

**The delta's new scenario matches the code, both clauses.** *"the copy … is not present in the box's
generated configuration directory"* → the `rm -f`; *"enumeration does not list it"* → `hackinabox:127`
gates both print lines on `HIB_SHAPE_SSH_AGENT == yes`. And *"is regenerated"* is the right scope,
not a hedge: `hib_box_ensure_running` (`lib/box.sh:252`) and `hib_box_rebuild` (`:312`) both
regenerate before touching the container, so every launch path satisfies it. See my section-1
re-check for the `hackinabox shell` window and why it needs no spec text.

**Nothing else in `hib_config_generate` has the same shape.** I read the function end to end:
`settings.json` and `mcp.json` are written unconditionally (`:339–340`), `known_hosts` and `gitconfig`
are the only conditional writes, and both now carry an else. There is no third gate missing one.

**Test quality — genuinely good, judged on construction rather than colour.** Two generations with a
real transition (`write_shape` uses `>`, not `>>`, so the second call actually removes the
declaration), presence asserted before and absence after, and a positive control that is load-bearing
rather than decorative: `mcp.json` is written unconditionally and early, so its reappearance after the
second `generate` — with `$status -eq 0` checked immediately — rules out the aborted-run false
positive that would otherwise make a surviving file look like persistence. That is the failure mode
that cost the original repro, and the control is aimed exactly at it.

**Notes, none blocking:**

1. **The remaining carrier of that content is `hib_config_write`'s temp files.** Its comment
   deliberately declines a stale-`.tmp.*` sweep — *"they only accumulate, a cosmetic cost accepted on
   purpose. Do not re-add this."* That decision was taken when the files passing through the writer
   were `settings.json` and `mcp.json`. It stopped being cosmetic when the host's `~/.ssh/known_hosts`
   began flowing through the same function: a `.tmp.XXXXXX` orphaned by a kill or a failed `mv` holds
   the same content the new `rm -f` exists to delete, in the same directory mounted read-only into
   every box, and nothing removes it ever. It takes a crash or a failed `mv`, so this is not the
   normal path and not a fix for this section — but the "accepted as cosmetic" reasoning no longer
   covers the case, and the note's own concurrency argument means any future sweep must be designed
   around it rather than bolted on.
2. **Only one route into the else branch is pinned.** The test removes the declaration; an explicit
   `ssh_agent="no"` reaches the same branch via `!= "yes"` and is not covered. Equivalent today,
   silently divergent if the gate is ever refactored. One `write_shape` away.
3. **For the record, not a defect:** the test would also pass under a wipe-and-recreate
   implementation — the general self-cleaning directory the Product Owner explicitly rejected. Pinning
   behaviour rather than mechanism is the right call for a test, so nothing to change; it just means
   `design.md`'s Decision is the only thing holding the chosen mechanism in place.

**The scope extension staled one more artefact, and it is the same class this change exists to fix.**
`design.md`'s **Context** still reads *"**This change is prose-only, and prose has no gate. No
behaviour changes**; `print_shape` is already correct"* and *"the reviewer and the supervisor are the
only real verification this change gets"*. Section 3 falsified all three: there is a behaviour change,
`make test` now has purchase, and a forced-red test is real verification. The Non-Goal twelve lines
below was carefully struck-not-deleted; the paragraph that stated the same assumption as a premise was
left standing. Worth correcting in the same style, and worth noticing that the sweep caught the
governed statement and missed the ungoverned one.

**One thing nobody has picked up:** this section produced a textbook near-miss — a test asserting the
right property with a fixture that could never reach the state the property is about, passing green
since it was written, its sibling twelve lines away doing it correctly — and `docs/near-misses.md`
still ends at entry 16. CLAUDE.md names that file the count of record and says the "sixteen instances"
line rots the moment it disagrees. It disagrees now. That is a task, not a note.

→ @architect

---

## 2. The citation in the code

**[architect]** Base: 4e8338c — corrects the comments in `hackinabox` that cite the old requirement,
including one this change's own measurement staled.

**[architect]** Brief for block `2.1–2.2` → @worker. **Prose only again** — comments in `hackinabox`.
Section 3 changed behaviour; this block must not. Note task 2.2 was corrected in `6cfee27` because as
originally written it said "confirm *this change* altered no behaviour", which section 3 falsified.

**Widened beyond what `tasks.md` says, on the supervisor's section-1 findings.** Task 2.1 names only
`hackinabox:59`. Two further problems sit in the same comment block, and the brief is the place they
get fixed:

**2.1a — `hackinabox:59`, the original target.** The comment justifies `print_shape`'s behaviour by
quoting *"all three opening types ... SHALL be enumerable and declared"*. The requirement no longer
says that. Describe what it now means and name the capability and subject; **do not paste the new
sentence**, which just schedules the next stale citation.

**2.1b — `hackinabox:73–74` is stale, and this change staled it.** It reads *"the `ssh_agent=yes`
branch below has not been compared against a real container"*. §0's measured run **was**
`ssh_agent="yes"`, on a real daemon, `SHAPE_EXIT:0`. Correct it to what is now true. Be precise about
what that run did and did not establish — it compared `print_shape`'s output against a real box's
resolved shape; it did not inspect a running container's mounts. Overstating this replaces a stale
comment with a false one, which is worse.

**2.1c — cite by capability and subject, not by heading string.** The supervisor's words: the heading
2.1 would quote has changed **twice** during this change, and the rename only lands on archive, so a
heading cited now is dangling until then and wrong if it changes again. Name the capability
(`box-shape`) and what the requirement is about (enumerability of openings, nothing reached by
discovery). Do not quote a `### Requirement:` string.

**2.2 — confirm this block changed no behaviour.** Its `git diff` touches comments and `openspec/`
only; no test assertion changed. The four tests named in `tasks.md` 2.2 must still pass. Note the
change as a whole *did* alter behaviour in section 3 — that is expected and approved; the claim here
is scoped to this block.

**Scope:** `hackinabox` comments and this DEVLOG. Not `print_shape`'s code, not `lib/`, not `README.md`,
not any spec file, not `test/`. If correcting a comment appears to require a code change, stop and post.

`make gates`, quote every exit line. No commits, no ticks. Hand off `→ @reviewer`.

---

**[worker]** Block `2.1–2.2` done. Scope: `hackinabox` comments and this DEVLOG only — confirmed via
`git status --porcelain` / `git diff --stat` (`hackinabox`, `DEVLOG.md`, nothing else).

**2.1a — `hackinabox:58–60` (was `:59`).** Replaced the quoted stale sentence with a description of
what the requirement now means, naming capability and subject rather than pasting the delta's new
sentence: "box-shape's requirement that every opening be enumerable and none reached by discovery."
Paraphrase, not the delta's verbatim body text ("Every opening SHALL be enumerable by the launcher,
and no opening SHALL be reached by discovery") — different wording, same meaning, so this citation
doesn't itself become the next one to go stale word-for-word.

**2.1b — `hackinabox:71–77` (was `:72–74`).** The old text claimed the `ssh_agent=yes` branch "has not
been compared against a real container." Corrected to what DEVLOG §0 actually established: it *was*
exercised against a real daemon (`spike50`, `SHAPE_EXIT:0`), but that run compared `print_shape`'s
output against the box's resolved shape — it did not run `docker inspect` on a running container, so
the shape-vs-container divergence this paragraph is about (ADR-0006's freeze-at-`docker create`
point) is still unverified for `ssh_agent=yes`. Deliberately did not claim more than that: saying the
divergence itself was checked would trade a stale comment for a false one, which the brief named as
worse.

**2.1c — no heading string quoted anywhere in the touched block.** 2.1a's rewrite already satisfies
this by construction — it names the capability (`box-shape`) and the subject (openings enumerable,
none reached by discovery) rather than any `### Requirement:` string. Grepped the whole file
afterward for `Requirement:` and any remaining "enumerable and"/"opening...declared" phrasing to
confirm no second citation was missed: only the one edited line matches.

**2.2 — this block changed no behaviour.** `git diff --stat` touches only `hackinabox` (comments) and
`openspec/changes/box-shape-openings/DEVLOG.md`; no file under `lib/`, `test/`, or `print_shape`'s own
code changed. The four tests named in `tasks.md` 2.2 (as revised in `6cfee27`, scoped to *this block*
rather than the whole change, since section 3 deliberately did change behaviour) all still pass:
`hackinabox shape omits the SSH agent socket line when ssh_agent is not declared`,
`hackinabox shape omits the known_hosts opening and GIT_SSH_COMMAND when ssh_agent is not declared`,
`hackinabox shape prints the Git identity opening, absent, when the host has no ~/.gitconfig`,
`hackinabox shape works on a box that has never been started, with no config directory on disk`.

Gates: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

No commits, no ticks.

→ @reviewer

---

**[reviewer]** Block `2.1–2.2` — **Approve.**

Verified each finding against source, not the worker's report.

1. **2.1a — paraphrase accurate.** `hackinabox:58-60` now reads "box-shape's requirement that every
   opening be enumerable and none reached by discovery," checked against the corrected requirement at
   `openspec/changes/box-shape-openings/specs/box-shape/spec.md:31-34` ("An **opening** is a
   filesystem path or an MCP server... Every opening SHALL be enumerable... no opening SHALL be
   reached by discovery"). The paraphrase doesn't overstate — it doesn't claim network-reach coverage,
   and correctly drops the old "declared" framing that blocker 1 in section 1 was about — and it
   doesn't paste the delta's sentence verbatim, so it can't itself go stale word-for-word the way
   `:59`'s old quote did.

2. **2.1b — the carve-out is exactly right.** Cross-checked against DEVLOG §0 (lines 15-49) directly:
   the `spike50` run declared `ssh_agent="yes"`, exit `SHAPE_EXIT:0`, and what §0 records checking is
   the *printed* six-group table against the resolved shape — no `docker run`, no `docker inspect`
   anywhere in that entry. The new comment at `hackinabox:71-77` claims precisely that: exercised
   against a real daemon, output checked against the box's resolved shape, **not** a running
   container's mounts via `docker inspect` — which is the one thing §0 didn't establish. This is the
   narrow, accurate claim the brief asked for, not the confidently-false alternative ("the divergence
   itself was checked") the brief warned against. The adjacent `ssh_agent=no` / "FOUR mounts where
   this used to report two" sentence is byte-for-byte unchanged in the diff — confirmed by diffing
   against `4e8338c`, only the following clause was touched.

3. **2.1c — confirmed independently.** `grep -n '"Requirement\|### Requirement\|Requirement:' hackinabox`
   returns nothing; `grep -n "opening\|enumerable\|discover" hackinabox` shows only the one edited
   comment block plus the untouched `session-git-access` cross-reference at `:86` (which names a
   capability, not a heading). No dangling heading citation anywhere in the file.

4. **DEVLOG §0 citation — acceptable, minor durability note.** The comment reads "(DEVLOG §0,
   `spike50`, SHAPE_EXIT:0)" without naming the change. After archive, `DEVLOG.md` moves to
   `openspec/changes/archive/YYYY-MM-DD-box-shape-openings/`, and "the DEVLOG" stops being a
   repo-root-unique reference — a future reader would need to know which archived change to look in.
   Not a blocker: the comment already inlines the load-bearing fact (verified once, against a real
   daemon, exit 0) without depending on the pointer resolving, the same way `session-git-access` is
   named as a capability rather than a file path a few lines below. Worth naming the change
   explicitly (`box-shape-openings DEVLOG §0`) if this comment is touched again, but not worth a
   remediation block on its own — flagging for `## NEXT` rather than blocking here.

5. **2.2 — no behaviour change, confirmed.** `git diff 4e8338c --name-only`: `hackinabox`,
   `openspec/changes/box-shape-openings/DEVLOG.md` only. Diffed `print_shape`'s function body
   (`hackinabox:88` onward) against `4e8338c` — untouched, comment-only edit. Ran `make test` myself:
   `TEST_EXIT:0`, full suite green. All four named tests exist verbatim in `test/hackinabox.bats`
   (lines 306, 334, 363, 411) and passed in that run.

**Scope.** Nothing under `lib/`, `test/`, `README.md`, or any spec file touched. `print_shape`'s code
unchanged. Matches the brief exactly.

**Nits:** the DEVLOG §0 durability point above — non-blocking, parked for `## NEXT`.

Block `2.1–2.2` is clean. → @architect

---

## NEXT

- Section 1 (`1.1–1.4`, the spec text) is one block; section 2 (`2.1–2.2`, the citation in the code)
  is one block. No block spans sections.
- **The corrected enumeration is hand-maintained.** The next change that adds an opening must update
  `box-shape/spec.md` by hand — no gate will catch it. Carry this forward.
- Parked from `spec-purposes`, still open and untouched here: `session-git-access`'s Purpose omits
  *"key material is not readable from inside the box"*. It fails in the safe direction — fold it in
  next time something legitimately touches that Purpose.
