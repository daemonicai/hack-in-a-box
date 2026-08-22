## 1. The launcher publishes the host's git configuration

- [x] 1.1 Copy the host's `~/.gitconfig` into the generated config directory as `gitconfig`, in
      `hib_config_generate`, alongside `settings.json`, `mcp.json` and `known_hosts` — same atomic
      write, same read-only directory mount, regenerated on every start so host edits arrive at the
      next start. **A host with no `~/.gitconfig` writes no file and is not an error.**
- [x] 1.2 Surface the git-identity opening in `hackinabox shape`, and state whether it is present or
      absent on this host — `shape` is the enumeration of what reaches a box, and this is new
- [x] 1.3 Cover both in `test/config.bats` and `test/shape.bats`: present, absent, and that the
      generated copy matches the host's content. **Force each assertion to fail before trusting it** —
      per near-miss 11, proving one guard fires says nothing about the guard beside it

## 2. The bootstrap seeds a writable identity

- [x] 2.1 Seed `$HOME/.gitconfig` in `image/bootstrap.sh` as an **`[include]` of**
      `/run/hackinabox/gitconfig` above a marker line, preserving everything below it verbatim — the
      mechanism `.bashrc` and `~/.claude/CLAUDE.md` already use. **The head must reference the
      mounted copy, never embed its content** (design decision 1, amended 2026-08-22): embedding it
      puts host sections above the marker, where `git config --global`'s in-place edit silently
      loses a session's override of any host-set key. **State in the DEVLOG which top-level call site
      it was wired at and why**: the file has no `main()` and executes at seven sites, and a
      regression test here has already failed because two people independently got the order wrong
- [x] 2.2 Handle the three marker states as the existing consumers do, and in particular **state 3**
      (file present, marker absent): the existing content is the tail to **preserve**, never to
      discard. This mechanism has had exactly that bug once already
- [x] 2.3 No source file present (host had no `~/.gitconfig`) → seed nothing, touch nothing, exit 0
- [x] 2.4 Extend `test/image/bootstrap.bats`: seeds on first run; second run changes nothing; content
      below the marker survives regeneration; a changed host config reaches an already-bootstrapped
      box; absent source is a clean no-op; and — the case that drove 2.1's amendment — **a session's
      override of a host-set key (`user.name`) lands below the marker and survives regeneration**,
      which is the assertion that would have caught the embedding design. **Break each guard
      individually and observe the specific test redden**, then restore

## 3. Verify against a real box

- [x] 3.1 Verify: a session commits with **no `-c` overrides** and the commit is authored with the
      Product Owner's name and email. **This is the task `6.3` should have run.** The negative control
      is the current behaviour — `git commit` exiting 128 with `Author identity unknown` — so run it
      **before** the fix lands and quote both. Architect's, against a real container
- [x] 3.2 Verify: `git config --global` inside a box **succeeds**, and the value survives
      `hackinabox rebuild`. Read-only delivery would pass a commit test and fail this one, which is
      why it is a separate task
- [x] 3.3 Verify: a box whose host has no `~/.gitconfig` starts and behaves as it does today. Rename
      the host file for the duration, restore it after, and **show the restoration** rather than
      asserting it

**No-diff tick record for 3.1–3.3.** These are verification tasks: they produced no code, so no
worker wrote them and no reviewer saw a diff. Per the Product Owner's 2026-08-22 rule, the tick
carries its own evidence.

- **Implementing code** (not written by this section): `lib/config.sh` publishes the host copy —
  commit `725332f`; `image/bootstrap.sh:385-403` seeds the `[include]` — commit `b56eb1d`;
  `hib_config_generate`'s gitconfig branch and `hib_config_copy` at `lib/config.sh:262-284`.
  Reached a real box only via `make image` (Product Owner, `hackinabox-base:latest`, rebuilt
  2026-08-22 21:10:25 BST) — verified present in the image, not assumed from the working tree.
- **Pinning tests, by name** (not line number — line numbers rot on archive):
  `"first run seeds .gitconfig as an include of the mounted copy, never the host content embedded"`;
  `"a session's override of a host-set key lands below the marker and survives regeneration"`;
  `"a changed host config reaches an already-bootstrapped box through the include"`;
  `"a pre-existing .gitconfig with no marker (state 3) has its entire content preserved as the tail"`;
  `"the git-identity source path defaults to /run/hackinabox/gitconfig when HIB_RUN_DIR is unset"`;
  `"no host gitconfig source is a clean no-op: nothing is created"`;
  `"an absent source leaves an existing session .gitconfig exactly as it is"` — all in
  `test/image/bootstrap.bats`; `"generate: an absent host ~/.gitconfig writes NO file (not an empty
  one)"` and `"generate: gitconfig content matches the host's ~/.gitconfig byte-for-byte"` in
  `test/config.bats`; and the `Git identity` shape tests in `test/hackinabox.bats`. The last two
  bootstrap names above are what actually pin 3.3.
- **Gate exit lines on this ticking commit:** recorded in the commit body.
- **Negative controls, one per hand-measured claim** — the measurement replaces the reviewer here,
  so an uncontrolled one leaves the tick resting on nothing:
  - *3.1* — the same command in the same box before the fix: `COMMIT_EXIT:128`,
    `Author identity unknown` (`DEVLOG.md`, `## 0.`), against `COMMIT_EXIT:0` /
    `Rendle <rendle@gmail.com>` after. Plus `## 0.`'s positive control proving the commit path
    itself worked all along.
  - *3.2* — "survived a rebuild" is vacuous if the bootstrap never ran, so the control is the
    state-3 damage test: the head was destroyed and demonstrably regenerated, with the tail
    preserved. That control initially read as a failure and was itself wrong (see below).
  - *3.3* — controlled **within one box**, not across two. `gitseed` was created while the host
    config existed (seeded, `user.name` resolving to `Rendle`), then the host file was renamed away
    and the *same* box recreated: same shape, same volume, same project dir. Only the host file
    differed. An earlier version of this record claimed the fresh box and the seeded box "differ
    only in whether the host file existed" — false, they differed in box, shape, volume, project
    dir and container, and it was not a control at all. Corrected after the section 3 supervisor
    review.
- **Measurement errors found and corrected** — plural, and recorded because a tick resting on
  measurements must disclose the ones that went wrong:
  1. 3.2's control appeared to show state 3 failing on a real box. It was the read racing the
     entrypoint's bootstrap, which on three runs completed **122 ms, 125 ms and 159 ms** after
     `hackinabox rebuild` returned. Treat that as an observed **range over n=3, not a bound**.
  2. The first fix for (1) was itself hollow. A "wait for bootstrap" guard parsed Docker's UTC
     `StartedAt` as local time, putting the threshold an hour in the past so the wait never waited
     — `polls=0` on every run, a difference of exactly 3600. Caught by reading the numbers rather
     than the guard's own "boot complete" label. Replaced with a timezone-free discriminator
     (the box's `.bashrc` mtime against the **image's** own, and a nanosecond before/after
     comparison across a recreate), and **forced**: the image's filesystem fails the guard, so it
     discriminates.
- **Scope caveat on 3.3**, since the task text under-describes what it measures: reading A
  (stranded) and reading B (fresh box) are different states, and only A is what the task's method
  produces. Both were taken; the spec's scenario is B. Both were **re-taken** after the section 3
  supervisor review, because the first pass proved neither: reading B's finding is "the file is
  absent", which is indistinguishable from reading the box before its bootstrap finished, and
  reading A was taken on a container that a failed preflight had prevented from being recreated,
  so no bootstrap ran to test §2.3's "touch nothing" against.

## 4. Record and document

- [ ] 4.1 Add `docs/near-misses.md` entry 13 — `6.3`'s verification supplied the missing identity via
      `-c`, so it could not fail while the requirement was violated. Include how it was found (writing
      this change's proposal, by reading the merged requirement against the box's actual behaviour)
      and its cost (a requirement shipped unsatisfied into `openspec/specs/`)
- [ ] 4.2 Add its **shape** — a verification whose own setup supplies the missing precondition. It is
      **not** shape 6: nothing is mutated and no guard goes unforced; the harness simply hands the box
      what production does not. Update the mechanism count, and add `13` to the instance list of any
      existing shape it also belongs to
- [ ] 4.3 Document in `README.md` what a box does with the host's git config: copied wholesale,
      writable, host edits arrive at next start — and that an LFS repo needs `git-lfs` from the
      **project's** Dockerfile, per the toolchain rule. Note that a host config referencing
      host-only tooling (a macOS credential helper, a signing key) will not work in a box
