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

## NEXT

- Section 1 (`1.1–1.4`, the spec text) is one block; section 2 (`2.1–2.2`, the citation in the code)
  is one block. No block spans sections.
- **The corrected enumeration is hand-maintained.** The next change that adds an opening must update
  `box-shape/spec.md` by hand — no gate will catch it. Carry this forward.
- Parked from `spec-purposes`, still open and untouched here: `session-git-access`'s Purpose omits
  *"key material is not readable from inside the box"*. It fails in the safe direction — fold it in
  next time something legitimately touches that Purpose.
