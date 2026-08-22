## Context

`requirements.md` captured the *what* with no technology assumed. The Architect then made the
technology decisions against it and verified them with a spike before this change was written — so
the decisions below are measured, not asserted. The authoritative records are:

- **`docs/adrs/ADR-0001`–`ADR-0006`** — the load-bearing, hard-to-reverse decisions.
- **`docs/architecture-notes.md`** — smaller decisions, the gate commands, and three rounds of spike
  results.

Both are **binding constraints on implementation**, not background reading. Where this document
summarises them, the ADR wins on any conflict.

Target is a single machine: Apple Silicon, macOS 26.6.1, OrbStack 2.2.3 / Docker 29.4.0, Claude Code
2.1.231. Portability is explicitly not a requirement (§2).

**The acceptance bar is verified.** A real session under `--dangerously-skip-permissions` installed
`nvm` + Node and the .NET SDK with no prompt and no human involvement. Every interruption §10.3
feared is eliminated or accounted for; authentication is the single accepted first-run cost (F-4).

## Goals / Non-Goals

**Goals:**

- Type `hackinabox` instead of `claude` and get a session that never asks permission (C-1, F-1).
- First run per project may take minutes; every later run takes seconds (F-2).
- Session state, auth, history and package caches survive restart **and** rebuild (F-3, F-4, F-5).
- The session feels the same as running `claude` on the host (F-6) — verified for resize, `Ctrl-C`,
  `--resume` and paging.
- Exactly one writable directory; every other opening declared and enumerable (C-2, C-3, C-5).
- A session changes the box's *contents* freely; only a human changes its *shape* (S-1, S-2, S-3).

**Non-Goals:**

- Egress filtering, and defence against deliberate escape from the container (§9).
- Portability to any other machine, or replacing the host Claude Code install (§2, §9).
- Owning any particular host MCP server — this project owns the mechanism only (§5).
- Per-repository scoped git credentials — deliberately dropped from the prior project (§5).

## Decisions

Each row summarises a binding decision; the ADR carries the rationale and the rejected alternatives.

| # | Decision | Source |
|---|---|---|
| 1 | Launcher targets the **Docker Engine CLI/API**; the runtime run here is **OrbStack**. `--network host` is never used; the host is reached via `host.docker.internal`. | ADR-0001 |
| 2 | Git authenticates through a **forwarded SSH agent socket** — `/run/host-services/ssh-auth.sock` (the magic path; the raw `$SSH_AUTH_SOCK` fails). `~/.ssh` is never mounted. | ADR-0002 |
| 3 | The launcher is **Bash**, and its final act is `exec docker exec -it <box> claude …`. Shape is a **sourced Bash fragment** in `~/.hackinabox/boxes/<name>.sh`. | ADR-0003 |
| 4 | **Contents** = `Dockerfile` in the project (session may edit; that is how S-3 is served). **Shape** = the fragment outside it. Claude Code is launched with `--settings` and `--mcp-config` from a read-only mount plus **`--strict-mcp-config`**. | ADR-0004 |
| 5 | **One named volume per box at `$HOME`.** Tools install to `/usr/local`; `$HOME` holds state *and* the self-updating Claude Code install. `BASH_ENV=$HOME/.bashrc`, with Debian's stock body moved behind an interactive guard. | ADR-0005 |
| 6 | A box is a **long-lived container** with **passwordless `sudo`**. Restart preserves everything; **rebuild resets `/` and keeps the `$HOME` volume**. | ADR-0006 |

Additional decisions, from `docs/architecture-notes.md`:

- **This project owns `hackinabox-base`** (non-root user, `sudo`, Claude Code, git, ssh client,
  locale, the shell env, a seeded `.claude.json` and the in-box `CLAUDE.md`). Per-project Dockerfiles
  build `FROM` it. Distro is **Debian slim**, matching Anthropic's reference container.
- **The base image stays minimal.** Toolchain OS dependencies (e.g. `libicu` for .NET) belong in the
  project Dockerfile, or are installed at runtime by the session with `sudo`.
- **Nothing in `$HOME` may rely on image seeding** — a named volume seeds only when first created.
  `env.sh`, the `.bashrc` restructure, the seeded `.claude.json` and the in-box `CLAUDE.md` are
  therefore created by an **idempotent start-time bootstrap**: create-if-missing, append-if-absent.
- **The launcher regenerates `settings.json` and `mcp.json` into a read-only mount on every start**,
  so the shape file stays the single source of truth and no stale copy survives inside a box.
- **The launcher fails fast, readably**, when the Docker socket is dead, the SSH agent is empty, or a
  declared read-only mount is missing. Under F-6 a hang reads as the tool being broken.
- **No `publish` target.** The project is cloned and used in place. `make image` builds the base
  image locally and is deliberately *not* a gate — it needs a live Docker daemon.

### Gate commands

Single stack, so targets are unprefixed. Every tool is confirmed installed on this host. Each target
prints `LABEL_EXIT:<n>` and exits with it.

**`SHELL_FILES`** is the gates' scope: every `*.sh` in the tree, plus the `hackinabox` entry script,
**minus `docs/`**. Discovery rather than an explicit list, so a script added in any later section is
gated the moment it appears. `docs/` is the deliberate exception — it holds preserved spike material
that is reference, not source, and `docs/spike/bootstrap-prototype.sh` does not satisfy `shfmt -i 2
-ci`. `*.bats` files are excluded: `@test` is not valid Bash, so the syntax and lint gates would
reject the suite; the test gate covers them.

| Gate | Command | Exit label |
|---|---|---|
| build | `bash -n` **per file** across `SHELL_FILES` | `BUILD_EXIT` |
| test | `bats -r test/` | `TEST_EXIT` |
| format | `shfmt -d -i 2 -ci $(SHELL_FILES)` | `FORMAT_EXIT` |
| lint | `shellcheck -x $(SHELL_FILES)` | `LINT_EXIT` |
| validate | `openspec validate <change> --strict`, per active change | `VALIDATE_EXIT` |

`shfmt -d` is **check** mode — it prints a diff and exits non-zero without rewriting. There is no
compile step for a Bash project, so `build` means a syntax check across all scripts. All five run
non-interactively and exit non-zero on failure.

Three details in that table are load-bearing and were each corrected after they let a gate report
green over work it had not checked:

- **`build` iterates.** `bash -n a.sh b.sh` syntax-checks **only `a.sh`** — every later argument
  becomes a positional parameter of the script being checked, so a syntax error anywhere but the
  first file exits 0. `shellcheck` and `shfmt` do accept file lists; `bash -n` does not.
- **`test` needs `-r`.** Plain `bats test/` does not descend into subdirectories, so a suite
  organised per capability would silently not run while `TEST_EXIT:0` claimed it had.
- **`format` is scoped to `SHELL_FILES`, not `.`.** Scoping it is what keeps `docs/` ungated; the
  cost is that `format` no longer covers files outside the scope by accident, which is why the scope
  is discovered rather than listed.

## Risks / Trade-offs

- **H-2 is a declaration, not a boundary.** `--strict-mcp-config` bounds what Claude Code loads, but
  `host.docker.internal` reaches *any* host port — verified: a service bound to `127.0.0.1` only
  answered from inside a box. Accepted as a knowing trade, in the same class as N-1.
  → **Mitigation: none technical. The README must not describe H-2 as a boundary** (§6).
- **Eight undeclared claude.ai connectors follow the login into the box.** `/mcp` lists them, each
  reporting *needs authentication*; the box holds no working credentials, and obtaining them needs a
  human OAuth flow. They remain undeclared openings and latent interruptions.
  → **Mitigation: `--strict-mcp-config` is mandatory in the launch path, not optional.**
- **Boxes are pets and drift from their Dockerfile** between rebuilds (ADR-0006).
  → Mitigation: `hackinabox rebuild` reconciles; the launcher can report a box's image age.
- **A forwarded agent grants use of every key it holds**, for the box's lifetime.
  → Mitigation: none — accepted when per-repository scoping was dropped. Strictly better than
  mounting the keys.
- **A box's volume holds its Claude Code credentials**, reachable by anything running in the box.
  → Mitigation: removing a box must be an explicit named action, never a side effect of rebuilding.
- **Scaffold can silently break updates** by installing a toolchain into `$HOME`: correct on a fresh
  box, never updated on an existing one.
  → Mitigation: state the `/usr/local` rule where scaffold's authors will see it.
- **The bootstrap's `.bashrc` migration is not free.** On an existing box, tool lines already
  appended sit above the split point and would become interactive-only.
  → Mitigation: lift already-appended lines into the new tail, or report clearly that it has not.
- **Old Claude Code versions accumulate** under `~/.local/share/claude/versions/` in the volume.
  → **Resolved 2026-08-22 (`9.4`)**: measured at 3 versions / 933 MB after 8 days on one box, ~320 MB
  each, which Claude Code's own housekeeping does not remove. `image/bootstrap.sh` prunes at box
  start, retaining the version in use together with the two highest-versioned installs.

## Migration Plan

Greenfield — there is nothing to migrate from. The prior project (`../claude-in-a-box/`) is
superseded and its ADR-0001 is already recorded as reversed.

The only migration concern is *within* this system: an existing box created by an earlier version of
the base image never receives later `$HOME` additions. The start-time bootstrap is the migration
path and must stay idempotent for the life of the project.

Rollback is trivial and always available: the host `claude` install remains, per §8.

## Open Questions

- ~~Does the auto-updater fire on **interactive** start, and does it interrupt?~~ **Answered
  2026-08-22: it fires, and it does not interrupt.** Measured through the launcher's real argv
  against a box one version behind `latest`, with a negative control at `latest`. A new version is
  downloaded and installed unprompted during a live session; the whole of what reaches the terminal
  is one status line, `✔ Update installed · Restart to update`. The session keeps running the old
  binary and picks the new one up on next start. **The delay is not a property** — 5 s, 7 s and
  120 s were all observed from the TUI becoming live. The box had `autoUpdates=false`, and the
  updater fired anyway across all three positives; `installMethod=native` and
  `autoUpdatesProtectedForNative=true` sit alongside it, so that setting, already off, does not stop
  a native install from updating itself. Whether some other control (an env var, a `settings.json`
  key, a managed policy) stops it is unmeasured.
- ~~Does `--strict-mcp-config` clear the connector list in an interactive `/mcp`?~~ **Answered
  2026-08-13: yes** — `/mcp` reported no servers in place of the eight connectors. C-5 is
  satisfiable, and the flag is mandatory in the launch path.
- Should `hackinabox shell` start a stopped box, and should it share the create-if-absent path with
  `hackinabox <box>`? (Captured as a feature idea in `docs/architecture-notes.md`.)
- Where exactly `~/.hackinabox` sits, and how a box is registered the first time.
- §10.4.5 — how F-6 is verified on an ongoing basis, beyond the one-off spike.
