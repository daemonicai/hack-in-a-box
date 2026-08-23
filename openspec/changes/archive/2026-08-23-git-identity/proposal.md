## Why

**A session cannot commit.** `git commit` inside a box exits **128** with *"Author identity unknown —
Please tell me who you are"*, because the box has no git identity: `git config --get user.name`
returns nothing. This is not a missing nicety — it violates a requirement already merged into
`openspec/specs/session-git-access/spec.md`, which states that *"a session SHALL be able to **commit
and push** the project it is working on"* and whose scenario opens *"WHEN a session **commits a
change** and pushes it"*.

The gap survived `boxed-claude-sessions` because `6.3`'s verification passed `-c user.name`/`-c
user.email` explicitly. **The measurement supplied the very thing that was missing**, so it could not
fail, and the push half was confirmed while the commit half was never exercised. The box has never
been able to do what the spec says it does.

The `spike50` shape declares `readonly_mounts=(/Users/rendle/.gitconfig)` in an attempt to fix this.
It does nothing: the mount lands at the **host** path while git reads `$HOME/.gitconfig` =
`/home/hib/.gitconfig`, and nothing sets `GIT_CONFIG_GLOBAL`. Declared, present, never read.

The goal is that a box "should feel like it's running as normal as much as possible". Being unable to
commit is the least normal thing a development environment can do.

## What Changes

- The launcher **copies the host's `~/.gitconfig` into the generated config directory** on every
  start, exactly as it already does for `known_hosts`, and mounts it read-only at
  `/run/hackinabox/`.
- `image/bootstrap.sh` **seeds `$HOME/.gitconfig` as an `[include]` of that copy, above a marker
  line**, preserving everything below the marker verbatim — the mechanism `.bashrc` and
  `~/.claude/CLAUDE.md` already use. The result is a **writable** `$HOME/.gitconfig`, so `git
  config --global` works inside a session and a session's own additions survive a rebuild.

  **The `[include]` form, rather than embedding the copy's content, is load-bearing** (design
  decision 1, amended by the Product Owner 2026-08-22). `git config --global` edits in place, so
  with the host's content embedded in the head, a session overriding a host-set key — `user.name`
  most likely of all — writes *above* the marker and loses it at the next start, silently. With an
  include there are no host sections in the file to edit in place, so every session write lands
  below the marker, and git's last-value-wins precedence makes it override the host value.
- The config is copied **wholesale**, not filtered. `git-lfs` and `git-xet` are absent from the base
  image and the host config's `[filter "lfs"]` carries `required = true`, so an LFS repo will fail in
  a box until the **project's own Dockerfile** installs `git-lfs` — which is what this project's
  toolchain rule already requires. Failing loudly beats a box whose git config silently differs from
  the host's.
- A box with **no host `~/.gitconfig`** gets no seeded file and behaves exactly as it does today. This
  change adds identity where the host has one; it does not invent one.
- `hackinabox shape` **lists the git-identity opening**, because it is a new thing that reaches every
  box from the host and the shape output is the enumeration of exactly that.
- `docs/near-misses.md` gains **entry 13**: a verification whose own setup supplied the missing thing.
  Distinct from the existing shapes — nothing was mutated and no guard was unforced; the harness
  simply handed the box what production does not.

**Not** doing, and deliberately:

- **No single-file bind mount** of the host `~/.gitconfig` into `/home/hib/`. It is the obvious
  one-liner and it is **near-miss #9**: `git config --global` on the host writes via lock-file plus
  rename, the atomic-rename pattern measured at **4/8 failures** for single-file VirtioFS binds. It
  would work until the Product Owner next edited their own git config, then break intermittently.
- **No read-only `GIT_CONFIG_GLOBAL`** pointed at the mounted copy. A third of the work, and it does
  deliver the settings — but `git config --global` inside a box then fails, which is the same species
  of papercut this change exists to remove.

## Capabilities

### New Capabilities

None. The behaviour is already required; what is missing is its delivery.

### Modified Capabilities

- `session-git-access`: gains a requirement that a session's **git identity** arrives from the host
  and is usable and writable inside the box, and a scenario pinning **commit** specifically — the half
  of the existing "commit and push" requirement that has never been exercised. The existing
  requirements are correct and are not being rewritten.

## Impact

- `lib/config.sh` — copy the host `~/.gitconfig` into the generated config directory alongside
  `settings.json`, `mcp.json` and `known_hosts`.
- `lib/shape.sh` / `hackinabox shape` — surface the git-identity opening.
- `image/bootstrap.sh` — a fourth marker-seeded file. The file has **no `main()`** and top-level
  execution at seven sites; call-order mistakes here have cost this project a regression already.
- `test/config.bats`, `test/shape.bats`, `test/image/bootstrap.bats` — coverage, including the
  no-host-gitconfig case and the preserve-below-the-marker case.
- `docs/near-misses.md` — entry 13 and its shape.
- `README.md` — what a box does with your git config, and the `git-lfs`/Dockerfile consequence.
- No change to the launch argv, the SSH agent path, or any existing mount.
