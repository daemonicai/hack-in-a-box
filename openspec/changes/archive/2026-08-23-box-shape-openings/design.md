## Context

See `proposal.md` — Why. Three constraints shape the approach.

**The corrected content is already measured, not inferred.** `hackinabox shape spike50` was run on
2026-08-23 (`SHAPE_EXIT:0`, box declares `ssh_agent="yes"`, host `~/.gitconfig` present) and printed
six opening groups. A negative control confirmed the reading did not create the state it measured: the
generated config directory's files were all still dated `22 Aug 21:19` after a run at `23 Aug 19:35`,
so `shape` wrote nothing — which matters, because `print_shape`'s own comment claims it never calls
`hib_config_generate`, and that claim had never been observed holding. The branches that run did not
exercise are pinned by named passing tests in `test/hackinabox.bats`, cited by name in the tasks.

**Revised 2026-08-23 — the paragraph below was true when written and section 3 falsified it.** The
change is no longer prose-only: `lib/config.sh` changes behaviour, that change is covered by a test
forced red before the fix, and the reviewer and supervisor are therefore no longer the only real
verification. Left standing with this correction rather than rewritten, because the sweep that
carefully struck the Non-Goal twelve lines below missed this paragraph stating the same assumption as
a *premise* — governed statements got corrected, ungoverned prose did not, and that asymmetry is worth
seeing. Everything below still holds for sections 1 and 2.

**This change is prose-only, and prose has no gate.** No behaviour changes; `print_shape` is already
correct. `make build`, `make test`, `make lint` and `make format` cannot see a wrong sentence — the one
gate with any purchase is `make validate`, and §"Decisions" records what it does *not* check. The
practical consequence: the reviewer and the supervisor are the only real verification this change gets,
so the tasks must give them the measured output to check the prose against rather than expecting them
to re-derive it.

**The defect being fixed is itself a propagated citation.** `hackinabox:59` quotes the stale sentence
as the justification for how `print_shape` behaves. The code is right and the citation is wrong, which
is precisely the shape `docs/near-misses.md` entry 12 describes — so the comment must be corrected in
the same change, or the fix leaves the stale text alive in the place most likely to be read next.

## Goals / Non-Goals

**Goals:**

- `box-shape`'s spec, its Purpose, and the comment citing it all describe the box the launcher builds.
- *Enumerable* and *declared in the shape file* become separately stated claims, because collapsing
  them is what made the README's honest account read as contradicting the spec.
- The requirement's surviving intent — nothing arrives by discovery — is preserved rather than diluted
  while correcting the parts around it.

**Non-Goals:**

- **No gate asserting the spec's enumeration matches `print_shape`'s output.** Offered and declined
  (Product Owner, 2026-08-23). Stated here so its absence is a recorded decision rather than an
  oversight: until it exists, this class of drift is caught only by a human reading both artefacts.
- ~~**No change to `print_shape`, the launcher, or any test's assertions.**~~ **Revised 2026-08-23 by
  the Product Owner.** Struck rather than deleted, because the reasoning behind it was sound and the
  circumstance that overturned it is the interesting part: the Non-Goal assumed any apparent need to
  touch code meant the *spec* had been mis-corrected. Section 1's supervisor review found the opposite —
  the spec's claim was right and `lib/config.sh` did not honour it. `print_shape` still does not change;
  `lib/config.sh` does, under a new section 3.
- **No change to `README.md`.** It is the artefact that was already right, and rewriting it to match a
  freshly corrected spec would destroy the independent account that exposed the defect.
- **No change to `session-git-access` or `host-mcp-bridge`.** Both are correct; they are the evidence.

## Decisions

**Rename both requirements rather than only fixing their bodies.** Both names are themselves defective:
"Every opening is declared" is flatly false, and "A box has exactly one writable directory" is the
nearly-true absolute that made the `$HOME` volume look like a contradiction. Leaving a false name above
a corrected body reproduces the original failure one level up — the name is what gets quoted.
*Alternative rejected:* body-only edits, keeping both names. Cheaper and avoids `RENAMED`, but a
requirement heading is the most-cited line in a spec.

**Renames are verified against archive, not against validate.** `openspec validate --strict` was probed
with a `RENAMED FROM` naming a requirement that does not exist in `box-shape`; it reported
`Change 'zz-rename-probe' is valid`. **Validate does not check that a rename's source exists**, so a
green `VALIDATE_EXIT:0` is not evidence a rename is correct. The rename was therefore verified by
archiving a throwaway copy of this exact delta against the real spec and reading the result: both
renames and both modifications applied, no duplicated or dropped requirement. The probe was reverted
(`box-shape/spec.md` diffed byte-identical to its pre-probe copy, the probe removed from `changes/` and
`archive/`). *Consequence for the apply phase:* the `make validate` gate is real but narrow here — it
will not catch a mistyped `FROM:` line, so the reviewer must check each `FROM:` against
`openspec/specs/box-shape/spec.md` by hand.

**Requirement order will change, and that is accepted.** Archive appends renamed-and-modified
requirements below the untouched ones, so after archiving `box-shape` opens on "A session cannot change
the shape of its box" and the two corrected requirements sit at the end. Observed in the probe, not
predicted. *Alternative rejected:* hand-reordering the spec after archiving, which would mean editing a
main spec outside the change that produced it. The reading order is worth less than that boundary.

**The Purpose is edited directly in `openspec/specs/box-shape/spec.md`, not via the delta.** OpenSpec
ignores a `## Purpose` in a delta for an existing capability. This is a task in its own right, and the
one most likely to be silently skipped, because the delta looks complete without it.

**Derive the Purpose from the corrected requirement, in the same commit.** The `spec-purposes` rule —
derive each Purpose from its own file — is what propagated this defect, and it is still the right rule;
its floor is that it inherits whatever the file says. Correcting requirement and Purpose together is
what keeps the floor from being reached again here.

**The `known_hosts` fix restores a symmetry rather than inventing one.** `gitconfig` already removes its
generated file when the host's is gone (`lib/config.sh:368–372`), with a comment stating the principle:
a regenerated directory never carries a file the host no longer has. `known_hosts` was written under the
`ssh_agent` gate and never given the matching else branch. The fix applies the existing principle to the
existing gap — not a new rule. *Alternative rejected:* weakening the spec to say the pair may persist.
That documents the leak instead of closing it, and `README.md` already describes this copy as an opening
the shape file never declares, so the honest artefact would once again disagree with the spec.

**The test must be forced red before the fix.** `test/config.bats:299` asserts the right property and
passes today, because it generates **once** on a clean scratch home while the property is about a
**second** generation. Its gitconfig counterpart at `:419` generates twice and does catch the equivalent
bug — the two fixtures side by side are the whole diagnosis. The new test must be observed failing
against unfixed `lib/config.sh` and only then made to pass; a green run on a test that has never been
red is exactly what this project's `docs/near-misses.md` says is not evidence.

## Risks / Trade-offs

- **The corrected enumeration goes stale the next time an opening is added.** → Not mitigated by this
  change; the gate that would mitigate it was declined. `## NEXT` must carry it forward so the next
  change touching openings knows the spec is hand-maintained.
- **A `FROM:` line typo passes every gate** (probed above). → Reviewer checks both `FROM:` strings
  against the current spec by hand; the task says so explicitly rather than assuming it.
- **The corrected text is long, and long normative prose invites its own contradictions** — five
  defects in a section with no code, per `docs/near-misses.md`. → The delta states each claim once;
  the reviewer is asked specifically to hunt absolutes ("all", "every", "only", "never") introduced by
  the fix, since that is how the last one was created.
- **`hackinabox:59`'s comment could be corrected into a *new* stale citation** if it quotes the new
  sentence verbatim. → It should describe what the requirement means and name it, not paste it.

## Open Questions

None. The rename semantics, the archive ordering, and the six-group enumeration were each resolved by
observation rather than deferred.
