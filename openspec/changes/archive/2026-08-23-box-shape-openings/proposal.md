## Why

`box-shape`'s "Every opening is declared" requirement describes a box that stopped existing several
changes ago. It names **three** opening types and asserts every one of them is an *explicitly declared
read-only mount*. The launcher hands a box **six** opening groups, two of them read-write, and four of
them handed to every box regardless of what its shape file declares.

The README already documents this accurately (`README.md:30–41`, `60–67`) and `hackinabox shape` prints
it correctly. The spec is the single stale artefact — and because `box-shape`'s Purpose is derived from
its own file, the Purpose faithfully inherits the error, as does a load-bearing comment at
`hackinabox:59` that quotes the stale sentence back as justification for the implementation.

This is the floor of the "derive each Purpose from its own file" rule that the `spec-purposes` change
recorded in its `## NEXT`: the rule guarantees a Purpose matches its spec, and therefore propagates a
wrong spec verbatim. That note logged the defect as a miscount by one. It is three independent errors.

## What Changes

- **BREAKING (spec-level)** — rewrite `box-shape`'s **Every opening is declared** requirement. Three
  distinct corrections, none of which subsumes the others:
  1. **The enumeration is short.** "All three opening types — the writable directory, read-only mounts,
     and exposed MCP servers" omits the SSH agent socket and its `known_hosts` copy, the git identity
     copy, and the `$HOME` volume.
  2. **"an explicitly declared read-only mount" is false.** The SSH agent socket is mounted read-write
     (connecting to a socket requires write access) and the `$HOME` volume is read-write by design —
     that is what lets a session install a tool in one run and have it resolve in the next.
  3. **"declared" conflates two different things.** Some openings are declared *in the box's shape
     file*; others are handed to *every* box by the launcher. Both are enumerable and neither is
     discovered — but the spec currently claims all of them are declared, which is what makes the
     README's honest account read as a contradiction of the spec rather than an elaboration of it.
- **Preserve the requirement's actual intent**, which remains correct and is the reason it exists:
  nothing reaches a box by discovery, and every opening is enumerable via `hackinabox shape`.
- **Split the conflated sentence** so *enumerable* and *declared-in-the-shape-file* are separate
  claims, and add a scenario pinning the openings that every box receives undeclared — today those are
  asserted only by the README and by tests, never by a requirement.
- **Rewrite `box-shape`'s Purpose** to match the corrected requirement.
- **Correct the stale citation at `hackinabox:59`**, which quotes the old sentence as its rationale.
- **Soften the nearly-true absolute at `box-shape/spec.md:14`** — "A session SHALL have exactly one
  writable directory" was already contradicted by `box-state`'s persisted `$HOME` volume before git
  access existed. The requirement's second sentence ("no ambient access to the **host** filesystem")
  is what carries the real meaning; the first should say so rather than rely on it.

- **Scope extended by the Product Owner, 2026-08-23 — a behaviour fix in `lib/config.sh`.** The
  supervisor's section-1 review found that `known_hosts` is written under
  `if [[ "$HIB_SHAPE_SSH_AGENT" == "yes" ]]` with **no else branch**, while `gitconfig` twelve lines
  below carries an explicit `rm -f` whose comment gives the reason — *"so a regenerated directory never
  carries a file the host no longer has."* That reasoning was never applied to `known_hosts`. Forced
  and reproduced: a box that once declared `ssh_agent="yes"` and no longer does keeps a copy of the
  host's entire `~/.ssh/known_hosts` in the directory mounted read-only into every box start
  (`lib/box.sh:211`), while `hackinabox shape` prints `SSH agent forwarded: no` and omits the line.
  The launcher under-reports a live opening — the same defect class this change exists to correct, in
  the code rather than the prose. Fixing it makes section 1's spec text true as written rather than
  requiring it to be weakened.
- **The existing test cannot catch this and must be replaced, not trusted.**
  `test/config.bats:299` ("known_hosts is NOT written when ssh_agent is not declared") generates
  **once** on a clean scratch home; the property is about a **second** generation. Its gitconfig
  counterpart at `:419` generates twice and does catch the equivalent bug. The new test must be forced
  red against the unfixed code before the fix lands.

**Explicitly not in scope:** no gate asserting the spec's enumeration matches `print_shape`'s output.
That was offered and declined (Product Owner, 2026-08-23) — it stays available as a follow-up, and
until it exists this class of drift is still caught only by a human reading the two artefacts together.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `box-shape`: the **Every opening is declared** requirement is rewritten — corrected enumeration,
  the read-only claim dropped, and *enumerable* separated from *declared in the shape file*, with a new
  scenario covering the openings every box receives undeclared. The **A box has exactly one writable
  directory** requirement is reworded to scope its absolute to the host filesystem.

## Impact

- **Specs**: `openspec/specs/box-shape/spec.md` — Purpose and two requirements. No other spec changes;
  `session-git-access` and `host-mcp-bridge` are already correct and are the evidence the count is wrong.
- **Code**: `hackinabox:59`'s comment is corrected because it cites the stale sentence; `print_shape`
  itself is right and stays as it is. **`lib/config.sh` changes behaviour** (scope extension, above):
  `known_hosts` gains the `rm -f` symmetry `gitconfig` already has, so a regenerated configuration
  directory never carries a `known_hosts` the box no longer declares.
- **Tests**: no enumeration gate (see above). One new test in `test/config.bats` pinning the
  two-generation property, and `:299`'s single-generation fixture reconsidered in light of it.
  `test/spec-prose.bats` must still pass; its floor of 6 capabilities is unaffected because no
  capability is added or removed.
- **Docs**: `README.md` needs no change — it is the artefact that was already right.
- **Evidence this rests on**: a real `hackinabox shape spike50` run (`SHAPE_EXIT:0`, 2026-08-23,
  `ssh_agent="yes"`, host `~/.gitconfig` present), plus the named tests in `test/hackinabox.bats` that
  pin the branches that run did not exercise — the `ssh_agent` unset branch, the gitconfig-absent
  branch, and the never-started box.
