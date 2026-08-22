## 1. The launcher publishes the host's git configuration

- [ ] 1.1 Copy the host's `~/.gitconfig` into the generated config directory as `gitconfig`, in
      `hib_config_generate`, alongside `settings.json`, `mcp.json` and `known_hosts` — same atomic
      write, same read-only directory mount, regenerated on every start so host edits arrive at the
      next start. **A host with no `~/.gitconfig` writes no file and is not an error.**
- [ ] 1.2 Surface the git-identity opening in `hackinabox shape`, and state whether it is present or
      absent on this host — `shape` is the enumeration of what reaches a box, and this is new
- [ ] 1.3 Cover both in `test/config.bats` and `test/shape.bats`: present, absent, and that the
      generated copy matches the host's content. **Force each assertion to fail before trusting it** —
      per near-miss 11, proving one guard fires says nothing about the guard beside it

## 2. The bootstrap seeds a writable identity

- [ ] 2.1 Seed `$HOME/.gitconfig` in `image/bootstrap.sh` from `/run/hackinabox/gitconfig` above a
      marker line, preserving everything below it verbatim — the mechanism `.bashrc` and
      `~/.claude/CLAUDE.md` already use. **State in the DEVLOG which top-level call site it was wired
      at and why**: the file has no `main()` and executes at seven sites, and a regression test here
      has already failed because two people independently got the order wrong
- [ ] 2.2 Handle the three marker states as the existing consumers do, and in particular **state 3**
      (file present, marker absent): the existing content is the tail to **preserve**, never to
      discard. This mechanism has had exactly that bug once already
- [ ] 2.3 No source file present (host had no `~/.gitconfig`) → seed nothing, touch nothing, exit 0
- [ ] 2.4 Extend `test/image/bootstrap.bats`: seeds on first run; second run changes nothing; content
      below the marker survives regeneration; a changed host config reaches an already-bootstrapped
      box; absent source is a clean no-op. **Break each guard individually and observe the specific
      test redden**, then restore

## 3. Verify against a real box

- [ ] 3.1 Verify: a session commits with **no `-c` overrides** and the commit is authored with the
      Product Owner's name and email. **This is the task `6.3` should have run.** The negative control
      is the current behaviour — `git commit` exiting 128 with `Author identity unknown` — so run it
      **before** the fix lands and quote both. Architect's, against a real container
- [ ] 3.2 Verify: `git config --global` inside a box **succeeds**, and the value survives
      `hackinabox rebuild`. Read-only delivery would pass a commit test and fail this one, which is
      why it is a separate task
- [ ] 3.3 Verify: a box whose host has no `~/.gitconfig` starts and behaves as it does today. Rename
      the host file for the duration, restore it after, and **show the restoration** rather than
      asserting it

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
