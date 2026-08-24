## 1. The proposal path, and proving inertness

- [x] 1.1 Add a proposal-path helper to `lib/shape.sh` alongside `hib_shape_file`, deriving
      `<project>/.hackinabox/shape.sh` from a project directory. Keep `hib_shape_file` as the only
      place a *box name* becomes a path; the proposal path comes from the project directory instead.
- [x] 1.2 Add a test asserting the start path never sources a proposal: plant a proposal whose body
      has an observable side effect (writes a marker file), run the launcher's shape resolution, and
      assert the marker is absent.
- [x] 1.3 **Force 1.2.** Make the code source the proposal, confirm the test goes red naming the
      marker, then revert. A never-red inertness test is the near-miss shape this project keeps
      producing — record the red output in the DEVLOG.
- [x] 1.4 Add a test that a project with no proposal resolves and starts exactly as before, so the
      new path is optional rather than assumed.
- [x] 1.5 Pin the spec's *"A proposal does not open anything"* scenario at launcher altitude: a
      proposal declaring a read-only mount and an MCP server the adopted shape does not, asserted
      against `hackinabox shape`'s output and the `docker run -d` argv — not against a side effect.
      Added after the section-1 supervisor found no task in the change claimed this scenario.
- [x] 1.6 Pin the spec's *"Editing a proposal is not a shape change"* scenario, including the
      stop/start leg the scenario names, which nothing currently exercises.
- [x] 1.7 Add `hib_shape_proposal_file` to the `readonly -f` lock at `lib/shape.sh:224–225`. The
      header states the invariant as *"every function this module relies on after sourcing"*
      (`lib/shape.sh:46–58`); task 3.1 calls this function after the adopted shape is sourced, so the
      gap is latent now and live then.

## 2. `hackinabox adopt <box>`

- [ ] 2.1 Add `adopt` to **all three** copies of the verb list at once — `hib_shape_reserved_names`
      (`lib/shape.sh:114`), the `usage()` heredoc, and a `case` dispatch arm in `hackinabox`. The test
      at `test/hackinabox.bats:496` asserts the three are equal, so any one of them alone goes red.
      This also makes `adopt` an illegal box name via `hib_shape_validate_name` (`lib/shape.sh:123–137`,
      reserved loop at `133–136`).
- [ ] 2.2 Implement the subcommand: run from the project, resolve the proposal from `$PWD` and the
      adopted shape from the box name, and fail — naming the path it looked for — when either is
      absent (design decisions 1, 7).
- [ ] 2.3 Show the difference through a control-character filter before asking anything (decision 5),
      and report "nothing to adopt" without writing when the files already match.
- [ ] 2.4 Read confirmation from the terminal; refuse with a clear message when not interactive,
      defaulting neither way (decision 6).
- [ ] 2.5 On confirmation, write the adopted shape **byte-identical** to the proposal (decision 2),
      and print that the change takes effect when the box is next created (decision 10).
- [ ] 2.6 Test the four spec scenarios: adopt, decline leaves the file unchanged, missing proposal,
      already-identical proposal.
- [ ] 2.7 **Force 2.5's verbatim guarantee.** Add a byte-comparison assertion, then break it by having
      `adopt` append a single newline or header comment; confirm the test goes red and — the point of
      the exercise — that a launch then reports permanent undismissable drift. Revert, and record both
      observations in the DEVLOG.

## 3. The drift notice on launch

- [ ] 3.1 Compare the proposal against the adopted shape on the start path, by contents only, never
      sourcing (decision 3). Take the project directory from the adopted shape's writable-directory
      declaration, not `$PWD` (decision 8).
- [ ] 3.2 Report a difference on stderr, naming the adopt command and **not** printing the proposal's
      contents (decision 4). Say nothing when there is no proposal or no difference.
- [ ] 3.3 Make every failure mode of the check non-fatal: unreadable proposal, unreadable directory,
      no proposal at all. A session must start regardless.
- [ ] 3.4 **Force 3.3.** Make the proposal unreadable (mode `000`, then a directory where the file
      should be) and confirm the session still starts, rather than asserting it from the code's shape.
- [ ] 3.5 Test the notice fires on drift and is silent without it, asserting on stderr specifically so
      a notice cannot leak into stdout the launcher hands to Claude.

- [ ] 3.6 Force `3.1`'s "never sourcing" claim at **launcher altitude**, which `1.2`/`1.3` cannot
      reach: they anchor at `hib_shape_resolve`, and `3.1`'s check runs outside it, so from section 3
      on the only launcher code reading a proposal is code those tests never execute. Plant a
      `touch`-marker proposal and drive it through `hackinabox <box>` **and** `hackinabox shape <box>`,
      then force it red. Added after the section-1 supervisor found the round-one anchoring blocker
      recurs here, displaced.

## 4. Documentation and the ADR amendment

- [ ] 4.1 Amend `docs/adrs/ADR-0004-shape-contents-split.md`: record that an in-repo *shape* was
      measured and rejected — the `--tmpfs` mask holds against reads, direct writes and root without
      `CAP_SYS_ADMIN`, but a session's commit reaches the host's `.git` and a later `git checkout`
      clobbers the real file — and that an in-repo *proposal* is the resolution. Cite the measurement
      rather than asserting it.
- [ ] 4.2 Update `image/bootstrap.sh`'s in-box guidance so a session is told it may edit the shape
      proposal, that doing so changes nothing until a human adopts it, and that this is the same
      standing the `Dockerfile` already has.
- [ ] 4.3 Add the `--tmpfs` finding to `docs/near-misses.md` only if a reviewer judges it a near miss;
      it was caught before anything shipped, so the default is to leave the catalogue alone and let
      ADR-0004 carry the record.
