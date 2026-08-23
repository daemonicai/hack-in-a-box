## 1. The spec text

- [ ] 1.1 Check both `FROM:` strings in `specs/box-shape/spec.md` character-for-character against the
      requirement headings currently in `openspec/specs/box-shape/spec.md`. **`make validate` does not
      check this** — a `FROM:` naming a requirement that does not exist was probed on 2026-08-23 and
      reported `valid`. Confirm by hand that `A box has exactly one writable directory` and
      `Every opening is declared` both still exist verbatim; report if either has moved or changed.
- [ ] 1.2 Read the delta's rewritten requirements against the measured output of
      `hackinabox shape spike50` (recorded in the DEVLOG brief) and against `print_shape`
      (`hackinabox:88–152`). Every opening group the launcher prints must appear in the enumeration,
      and every opening the delta names must be one the launcher actually grants. Report any
      mismatch rather than editing the launcher — a mismatch means the spec is wrong, not the code.
- [ ] 1.3 Rewrite `box-shape`'s `## Purpose` **directly in `openspec/specs/box-shape/spec.md`** —
      OpenSpec ignores a `## Purpose` in a delta for an existing capability, so this cannot be done
      through `specs/box-shape/spec.md`. Derive it from the corrected requirements in this change's
      delta. It currently says "exactly one writable directory, and every other opening — read-only
      mounts, exposed MCP servers — declared rather than discovered": all three of those clauses are
      part of the defect.
- [ ] 1.4 Re-read 1.3's new Purpose hunting only for absolutes — "all", "every", "only", "never",
      "exactly" — and confirm each surviving one is true of the six opening groups rather than of the
      three the old text described. Five defects in a prose-only section were introduced this way, one
      of them by the fix for another (`docs/near-misses.md`).

## 2. The citation in the code

- [ ] 2.1 Correct the comment at `hackinabox:59`, which quotes the stale sentence — "all three opening
      types ... SHALL be enumerable and declared" — as the justification for `print_shape`'s behaviour.
      Describe what the requirement now means and name it; **do not paste the new sentence verbatim**,
      which would create a fresh citation to go stale. `print_shape`'s behaviour is correct and must
      not change.
- [ ] 2.2 Confirm this change altered no behaviour: `git diff` touches only comments, `openspec/`, and
      nothing else. In particular no test assertion changed. The branches not covered by the 2026-08-23
      manual run stay pinned by the existing tests, cited here by name rather than line number:
      `hackinabox shape omits the SSH agent socket line when ssh_agent is not declared`,
      `hackinabox shape omits the known_hosts opening and GIT_SSH_COMMAND when ssh_agent is not declared`,
      `hackinabox shape prints the Git identity opening, absent, when the host has no ~/.gitconfig`, and
      `hackinabox shape works on a box that has never been started, with no config directory on disk`.
      If any of these now fails, the change has done something it was not supposed to do.
