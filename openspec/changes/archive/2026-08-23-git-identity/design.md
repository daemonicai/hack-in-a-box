## Context

Four facts, all measured on 2026-08-22 against a real box, not assumed:

- `git commit` in a box exits **128**, `Author identity unknown`. `git config --get user.name`
  returns nothing.
- Box git is **2.39.5**, so `GIT_CONFIG_GLOBAL` is supported (needs ≥ 2.32). Verified by forcing it,
  not by reading docs: `user.name` empty without it, `ProbeName` with it.
- `git-lfs` and `git-xet` are **absent** from the base image, while the host config's `[filter "lfs"]`
  carries `required = true`.
- The host config is portable — no `osxkeychain` helper, no GPG signing, no macOS-only paths. **That
  is what makes a wholesale copy safe here and it is a property of this host, not a guarantee.**

The launcher already solves this exact shape twice, and both precedents are load-bearing here:
`known_hosts` is copied into the generated config **directory** and referenced by env var; `.bashrc`
and `~/.claude/CLAUDE.md` are regenerated **above a marker** at every start with everything below
preserved verbatim.

## Goals / Non-Goals

**Goals:**

- A session commits under the Product Owner's identity without being told it.
- The in-box git configuration is **writable**, so `git config --global` works and a session's own
  additions survive a rebuild.
- Host edits reach the box at the next start, by the same route as every other generated file.
- A host with no `~/.gitconfig` keeps working exactly as it does today.

**Non-Goals:**

- Per-box or per-project identities. One host identity, the same everywhere, until someone asks.
- Curating, filtering or rewriting the host's configuration.
- Making LFS work in a box. That is a project's Dockerfile's job under the existing toolchain rule.
- Fixing the six `Purpose: TBD` placeholders the archive left in `openspec/specs/`. Real, out of
  scope here, and recorded as its own follow-up.

## Decisions

**1. Copy into the generated config directory; seed `$HOME/.gitconfig` as an `[include]` of that
copy, above a marker.** The launcher writes `~/.hackinabox/run/<box>/gitconfig`; the bootstrap
regenerates `$HOME/.gitconfig`'s head as an `[include]` of `/run/hackinabox/gitconfig` and preserves
everything below the marker. Two mechanisms already proven in this repo, composed. The result is a
real, writable `$HOME/.gitconfig`.

**Amended 2026-08-22, by the Product Owner, after §1 landed and before §2 was briefed.** This
decision originally said the bootstrap regenerates the head *from* the copy — i.e. embedded its
content. That cannot satisfy the spec's *"A session can extend its own git configuration"*
scenario. `git config --global` edits **in place**, not by appending: a key whose section already
exists is rewritten where that section sits. With the host's content embedded in the head, any
session override of a host-set key — `user.name` above all — is written above the marker and
silently discarded at the next start. Measured, not reasoned: `alias.newone` and `commit.gpgsign`
landed below the marker and survive; `user.name` landed at line 4, above it, and does not.

The `[include]` form fixes this structurally rather than by care: `$HOME/.gitconfig` holds **no
host sections**, so there is nothing above the marker for git to edit in place, and every session
write appends below it. Git's last-value-wins precedence then lets the session's value override
the included host one. Verified end to end before §2 was briefed — `git commit` with no `-c`
overrides, identity arriving only through the include, authored `Rendle <rendle@gmail.com>`
against §0's negative control of exit 128.

Two consequences, documented in §4 rather than fixed: `git config --global --list` and `git config
--global <key>` do not follow includes, so they do not show host values (plain `git config` does);
and `git config --global --unset` of a host value fails, because that value lives in the read-only
include. Setting it to something else works.

**2. Rejected — bind-mounting the host `~/.gitconfig` at `/home/hib/.gitconfig`.** The obvious
one-liner, and it is **near-miss #9**: `git config --global` on the host writes via lock-file plus
rename, the atomic-rename pattern measured at **4/8 failures** for single-file VirtioFS binds. It
would work until the Product Owner next edited their own git config, then fail intermittently — the
worst possible failure mode, since the box would appear to work.

**3. Rejected — read-only `GIT_CONFIG_GLOBAL` at the mounted copy.** A third of the work and it does
deliver the settings, but `git config --global` in a box then fails. **Judge this design against the
sentence that prompted it: a box should feel like it's running as normal as much as possible.** A
global config you cannot write is not normal.

**Still rejected after decision 1's amendment, and the distinction matters** — both now involve the
box reading the mounted copy in place rather than a copy of its bytes, so they can be mistaken for
each other. The difference is what `$HOME/.gitconfig` *is*. Under this rejected option it is not a
file at all: `GIT_CONFIG_GLOBAL` points the global config directly at the read-only mount, so every
`git config --global` write fails. Under decision 1 the global config is a real, writable file that
merely *references* the mount, so writes succeed and land below the marker. Read-only delivery is
what is rejected; reading the host's settings through a read-only file never was.

**4. Copy wholesale; do not filter tool stanzas.** An LFS repo will fail in a box until the project's
Dockerfile installs `git-lfs`. That is the toolchain rule working, not a defect, and it fails loudly.
Filtering would leave a box whose git config silently differs from the host's — the harder problem to
debug.

**5. Absent host config is a no-op, not a fallback.** No invented identity, no placeholder. A box
behaves exactly as it does today, which is the current behaviour and therefore the safe default.

**6. The opening is declared.** `hackinabox shape` lists it. Something new now reaches every box from
the host, and the README already commits to `shape` enumerating exactly that.

## Risks / Trade-offs

- **The bootstrap gains a fourth marker-seeded file, and it has no `main()`** — 400+ lines, top-level
  execution at seven sites. A regression test in this file has already failed because two people
  independently got the call order wrong, both having read it adversarially twice. Wire the call
  deliberately and say where and why.
- **A host config that is *not* portable breaks a box.** This host's is clean; one with
  `credential.helper = osxkeychain`, GPG signing, or absolute macOS paths would produce a box that
  fails in new ways. Out of scope to solve, in scope to **document** — and the failure is loud.
- **`$HOME/.gitconfig` may already exist in a long-lived box**, written by a session. The
  marker mechanism's state-3 case (file present, marker absent) must treat the existing content as
  the tail to preserve, never discard it — the exact bug this mechanism has already had once.
- **Identity is not a credential.** This changes who commits are attributed to, not what the box can
  push to. The credential path (`ssh_agent`) is untouched.
- **Entry 13's shape generalises**, and that is the point of recording it: any verification that
  supplies a missing precondition by hand can pass while the requirement is violated. `6.3` is the
  instance; the class is larger, and it is not the same as near-miss shape 6.
