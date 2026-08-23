## 1. The spec text

- [x] 1.1 Check both `FROM:` strings in `specs/box-shape/spec.md` character-for-character against the
      requirement headings currently in `openspec/specs/box-shape/spec.md`. **`make validate` does not
      check this** — a `FROM:` naming a requirement that does not exist was probed on 2026-08-23 and
      reported `valid`. Confirm by hand that `A box has exactly one writable directory` and
      `Every opening is declared` both still exist verbatim; report if either has moved or changed.
- [x] 1.2 Read the delta's rewritten requirements against the measured output of
      `hackinabox shape spike50` (recorded in the DEVLOG brief) and against `print_shape`
      (`hackinabox:88–152`). Every opening group the launcher prints must appear in the enumeration,
      and every opening the delta names must be one the launcher actually grants. Report any
      mismatch rather than editing the launcher — a mismatch means the spec is wrong, not the code.
- [x] 1.3 Rewrite `box-shape`'s `## Purpose` **directly in `openspec/specs/box-shape/spec.md`** —
      OpenSpec ignores a `## Purpose` in a delta for an existing capability, so this cannot be done
      through `specs/box-shape/spec.md`. Derive it from the corrected requirements in this change's
      delta. It currently says "exactly one writable directory, and every other opening — read-only
      mounts, exposed MCP servers — declared rather than discovered": all three of those clauses are
      part of the defect.
- [x] 1.4 Re-read 1.3's new Purpose hunting only for absolutes — "all", "every", "only", "never",
      "exactly" — and confirm each surviving one is true of the six opening groups rather than of the
      three the old text described. Five defects in a prose-only section were introduced this way, one
      of them by the fix for another (`docs/near-misses.md`).

## 2. The citation in the code

- [x] 2.1 Correct the comment at `hackinabox:59`, which quotes the stale sentence — "all three opening
      types ... SHALL be enumerable and declared" — as the justification for `print_shape`'s behaviour.
      Describe what the requirement now means and name it; **do not paste the new sentence verbatim**,
      which would create a fresh citation to go stale. `print_shape`'s behaviour is correct and must
      not change.
- [x] 2.2 Confirm **this block** altered no behaviour: its `git diff` touches only comments and
      `openspec/`, and no test assertion changed. **Revised 2026-08-23** — as originally written this
      task said "this change altered no behaviour", which section 3 made false: the `known_hosts` fix
      in `lib/config.sh` is a deliberate behaviour change, approved by the Product Owner as a scope
      extension (`b62f640`). Section 2 itself stays prose-only. The branches not covered by the 2026-08-23
      manual run stay pinned by the existing tests, cited here by name rather than line number:
      `hackinabox shape omits the SSH agent socket line when ssh_agent is not declared`,
      `hackinabox shape omits the known_hosts opening and GIT_SSH_COMMAND when ssh_agent is not declared`,
      `hackinabox shape prints the Git identity opening, absent, when the host has no ~/.gitconfig`, and
      `hackinabox shape works on a box that has never been started, with no config directory on disk`.
      If any of these now fails, the change has done something it was not supposed to do.

## 3. The stale known_hosts opening

- [x] 3.1 Write a test in `test/config.bats` for the two-generation property: generate for a box
      declaring `ssh_agent=yes`, assert `known_hosts` is present, remove the declaration, generate
      again, assert it is gone. Model it on the gitconfig equivalent, `generate: a stale gitconfig
      from an earlier start is removed once the host file is gone` — that test generates twice and
      is why the gitconfig bug does not exist. **Do not fix the code yet.**
- [x] 3.2 **Force the new test red against unfixed `lib/config.sh` and quote the failing output.**
      A test that has never been observed failing is not evidence. Note `test/config.bats:299`
      asserts the same property, passes today, and cannot fail for this bug — its fixture generates
      once on a clean scratch home, so it never enters the state where the bug exists. If your new
      test passes before the fix, its fixture has the same flaw and the test is worthless.
- [x] 3.3 Add the missing `rm -f` symmetry to `hib_config_generate` in `lib/config.sh` so a
      regenerated configuration directory never carries a `known_hosts` the box no longer declares —
      matching what `gitconfig` already does at `lib/config.sh:368–372`, and matching that block's
      stated reason rather than inventing a new rule. Then confirm the test from 3.1 goes green.
- [x] 3.4 Re-check `test/config.bats:299` in light of 3.1: it asserts the right property with a
      fixture that cannot observe it. Decide whether it is now redundant, worth strengthening, or
      worth keeping as the single-generation case — and say which and why. Do not silently leave two
      tests whose names claim the same thing when only one can fail.
- [x] 3.5 Confirm the fix did not change the declared case: a box that still declares
      `ssh_agent=yes` must keep getting its `known_hosts`, and the existing tests naming that
      behaviour must still pass — `generate: known_hosts is written when ssh_agent=yes`,
      `generate: known_hosts is empty-but-present when the host has none`, and
      `generate: known_hosts carries the host's $HOME/.ssh/known_hosts content verbatim`.

## 4. The record

- [x] 4.1 Add **entry 17** to `docs/near-misses.md`, following the form of entry 16: the
      `known_hosts` guard whose fixture generated once for a two-generation property.
      `test/config.bats:299` asserts the correct property, passes, and cannot fail for the bug,
      because a box that never declares `ssh_agent=yes` never receives the file on any generation.
      Its `gitconfig` counterpart at `:419` generates twice and is why the equivalent bug does not
      exist. Record how it was found (a supervisor reading the section's claim against
      `lib/config.sh`, not any gate), what it cost, and place it against the existing shapes — note
      whether it is a new shape or belongs to an existing one, as entry 16 does.
- [x] 4.2 In the same entry, record the **companion finding about forcing itself**: three instruments
      in this change agreed with the hypothesis for the wrong reason — a repro that "confirmed" the
      bug while `hib_shape_validate_name` was unsourced and silently no-opping the box check; a
      `grep -c 'rm -f -- "$known_hosts_path"'` whose double quotes let the shell expand the variable
      to empty, returning `0` both before and after a revert; and `:299` itself. State the sharpened
      rule: **the forcing apparatus needs its own control**, because a broken instrument fails
      silently toward agreement. The positive control that worked — deleting `mcp.json` and asserting
      it reappears — is the pattern to name.
- [x] 4.3 Update the count of record in `CLAUDE.md:102` from "Sixteen instances" to match
      `docs/near-misses.md` after 4.1. CLAUDE.md says this line rots the moment it disagrees, so the
      two must land together. **Architect-only file** — the worker must not edit `CLAUDE.md`; report
      that 4.1 is ready and the Architect makes this edit.
- [x] 4.4 Re-run the archive probe against the **current** delta and record its exit line here and in
      the DEVLOG. §0's probe was run against a delta since edited twice, including a changed
      `RENAMED TO:` string, so it no longer verifies byte-for-byte what will be archived. Making this
      a task rather than an intention is the point: this project's record is that an intention stated
      in a thread is not recorded. Must be done before `/opsx:archive`.
