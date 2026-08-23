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

## NEXT

- Section 1 (`1.1–1.4`, the spec text) is one block; section 2 (`2.1–2.2`, the citation in the code)
  is one block. No block spans sections.
- **The corrected enumeration is hand-maintained.** The next change that adds an opening must update
  `box-shape/spec.md` by hand — no gate will catch it. Carry this forward.
- Parked from `spec-purposes`, still open and untouched here: `session-git-access`'s Purpose omits
  *"key material is not readable from inside the box"*. It fails in the safe direction — fold it in
  next time something legitimately touches that Purpose.
