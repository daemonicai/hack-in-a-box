# Architecture notes — staged for `design.md`

**Status:** Decisions made 2026-08-13 (Architect ↔ Product Owner). Awaiting the verification spike,
then `opsx:propose`.

The load-bearing decisions are in [`docs/adrs/`](adrs/). This file holds the decisions that belong in
the change's `design.md ## Decisions` but have nowhere to live until `opsx:propose` runs — including
the **verbatim gate commands**, which `/dmons:scaffold` harvests to fill the `Makefile`.

---

## Decisions not promoted to an ADR

| Decision | Why |
|---|---|
| **This project owns a base image, `hackinabox-base`.** It carries the non-root user, passwordless `sudo` (ADR-0006), the Claude Code install, git, the ssh client, locale setup, the `BASH_ENV` env file, and a seeded `.claude.json` — the parts C-1, S-1 and F-6 depend on. A scaffolded project Dockerfile starts `FROM hackinabox-base` and adds only its own toolchains. | Keeps the clean line with §8: this project owns the base and the *format*, `dmons:scaffold` owns the contents. A bug in the C-1-critical setup is then fixed once, not in every project. Also keeps F-2's first run to minutes rather than tens of minutes. |
| **Base image distro: Debian slim**, matching Anthropic's reference container. | It is the configuration Claude Code is actually tested in; deviating buys nothing this project needs. |
| **The launcher generates `settings.json` and `mcp.json` into a read-only mount on every start**, from the shape file. | ADR-0004's mechanism. Regenerating on every start means no stale copy of the shape can survive inside a box. |
| **The launcher fails fast with a readable message** when the Docker socket is dead, the SSH agent is empty, or a declared read-only mount is missing. | Under F-6 a hang or a late failure reads as the tool being broken. |
| **No `publish` target.** The project ships nothing to a registry — it is cloned and used in place. `make image` builds the base image locally and is deliberately *not* a gate (it needs a live Docker daemon). | Per the Apply Workflow: a publish target exists only where a project genuinely ships an artefact. |

## Feature ideas — captured from the Product Owner, not yet decided

### `hackinabox shell` — an interactive shell in a running box

**Asked for 2026-08-13.** Opens a plain interactive `bash` in the same box a session is running in,
so the Product Owner can keep two terminal tabs on one box: one running Claude, one for their own
commands. It also gives them a way to change things inside the box by hand.

Notes for `design.md`:

- **ADR-0006 is what makes this possible.** A long-lived container accepts any number of concurrent
  `docker exec` attachments to the same box. Under the rejected ephemeral model the second tab would
  have been a *different* container with a different `/usr` — the feature would not have existed.
- Mechanically it is the same shape as the main path: `exec docker exec -it <box> bash`. The
  interactive shell reads `.bashrc`, so the human's tab and the session's tool shells resolve
  identical `PATH`s. That property is worth an explicit test — a human debugging a "works in my tab,
  not for Claude" difference is exactly the friction this project exists to remove.

  **Corrected 2026-08-15 (`5.3a`'s measurement).** This note originally proposed `bash -l` and cited
  `~/.hackinabox/env.sh`. Both were wrong, and the first would have defeated the very property the
  paragraph asks for. `-l` runs the login path, where `/etc/profile` **resets** `PATH` for a non-root
  user rather than augmenting it: measured live, it duplicates entries *and drops* `/usr/local/sbin`,
  `/usr/sbin` and `/sbin`, so the human's tab would resolve a **different** `PATH` from the session's.
  Plain interactive `bash` reads `.bashrc` directly and matches. The `env.sh` reference is superseded
  by ADR-0005, which points `BASH_ENV` at `~/.bashrc` because that is where third-party installers
  append. See "The 5.0 launch-flag spike" and `lib/session.sh`.
- **It is contents access, not shape access.** The shell lands inside a box whose mounts, network
  and MCP config were fixed at creation time from outside, so S-2 is untouched. With ADR-0006's
  `sudo`, the human can do anything a session can — which is the point.
- ~~Open: whether it should refuse to open a shell on a box that is not running, or start it, and
  whether the two commands share the create-if-absent path.~~ **Decided 2026-08-15 by the Product
  Owner (`9.3`): `shell` starts a stopped box but never creates one.** It refuses with a named
  message when no box exists, pointing at `hackinabox <box>`. The reasoning is that asking for a
  shell should never trigger a multi-minute image build as a side effect, while a box that merely
  happens to be stopped should not cost a second command.

### Shared Claude Code configuration across boxes — skills, plugins, global `CLAUDE.md`

**Asked about 2026-08-13, explicitly as a question rather than a request. Deferred to post-v1 — not
in scope for `boxed-claude-sessions`.** The Product Owner keeps a lot of shared skills and
marketplace plugins and wondered whether a host directory (e.g. `~/.hackinabox/.claude`) could be
mounted at `~/.claude` inside every box, instead of each box holding its own copy.

The reason this is a *future investigation* and not a small change is that `~/.claude` is not one
kind of thing. It holds two sets with opposite requirements:

| Wants to be shared | Must stay per-box |
|---|---|
| `skills/`, `plugins/`, `agents/`, `commands/` | `.credentials.json` — auth |
| `CLAUDE.md` — global instructions | `.claude.json` — per-project trust, MCP state |
| `settings.json` | `projects/`, `sessions/` — history and `--resume` |

Mounting the path wholesale merges them, and Claude Code writes into that directory constantly, so a
read-only mount over the whole of `~/.claude` breaks it outright.

Notes for whoever picks this up:

- **A writable host mount already has a rejection on the record.** ADR-0005 rejected bind-mounting
  host caches under C-3: *"it is ambient host filesystem access, and it is writable, so a box could
  corrupt the host's own toolchain state."*
- **This variant is sharper than the cache case it resembles.** `hooks/`, `skills/` and marketplace
  `plugins/` are **executable code**, and `settings.json` can declare hooks. Sessions run
  unrestricted. So a writable shared `~/.claude` lets box A plant a hook that box B executes on its
  next start — cross-box *code execution*, where the rejected shared-cache proposal only reached
  dependency poisoning. Same threat named in §6, worse payload.
- Siting it under `~/.hackinabox/` rather than the host's real `~/.claude` does keep the host's own
  Claude Code out of the blast radius. It does nothing about box-to-box.
- **The read-only variant may need no new mechanism.** `box-shape` already makes declared read-only
  mounts first-class, so a shared skills directory is arguably expressible the day section 4 lands,
  with the shape file staying the single enumerable source of openings. The wrinkle is placement: it
  cannot land *at* `~/.claude`, so it needs a read-only mount elsewhere plus bootstrap work to link
  or copy it into place. That is real design work, not free.
- **Two unknowns block a recommendation**, and neither was resolved when this was captured: whether
  Claude Code follows symlinks out of `~/.claude/skills/` and `plugins/`, and whether plugins write
  state back into their own directories. If they write back, read-only is not viable and the choice
  collapses to per-box duplication versus the cross-box execution risk.
- If pursued, this is a **new change proposal**, not an addition to `boxed-claude-sessions` — it
  touches the `box-shape` capability and cuts against a recorded ADR-0005 rejection, so it needs its
  own proposal and its own ADR rather than being folded into a change already in flight.

## Durable constraints discovered during implementation

*These outlive the change that found them. `tasks.md` and a change's `DEVLOG.md` both move into
`openspec/changes/archive/` when the change ships, so a constraint recorded only there survives only
inside an archived change — which is where nobody looks. Anything that binds future work lands here.*

### `rebuild` must recreate the container, never restart it

**Found 2026-08-13, sections 2 and 3.** Image layers, `ENTRYPOINT` **and** `ENV` all freeze into a
container at `docker create`. A plain `docker start` therefore runs the **old** start-time bootstrap
and regenerates the **old** file heads, and `ENV` changes never arrive at all — the bootstrap cannot
repair `ENV`, because it arrives through the process environment rather than through a file.

So `hackinabox rebuild` must be `docker rm` + `docker run`. If it ever reaches for `docker restart`,
`box-state`'s *"an existing box receives newly added setup"* silently reverts to unmet, with nothing
in the gates to catch it.

Found twice independently — as `2b` in section 2's review and again as the `ENTRYPOINT` caveat in
section 3's — and promoted late both times, which is why it is written here rather than left in a
thread.

### Claude Code's tool shell does not read `.bashrc` for `PATH`

**Measured 2026-08-13, section 3 task `3.4`.** Claude Code's Bash tool is a persistent shell seeded
from a snapshot in `~/.claude/shell-snapshots/`. Its `PATH` is the container process environment
verbatim — character-for-character the image's `ENV PATH`. A child `bash -c` *does* get the augmented
`PATH`, because it is non-interactive and so honours `BASH_ENV`; the tool shell is not a child bash.

Consequences, all verified rather than reasoned:

- `.bashrc` **does** reach the tool shell — the `nvm` *function* resolves there. It is `PATH`
  specifically that does not survive, because the snapshot supplies functions while `docker exec`
  supplies `PATH`. "`.bashrc` has no effect on the tool shell" is the wrong lesson and is false.
- Needing a new shell after an install is normal host behaviour, so the mid-session case is
  **host-parity**, not a defect (Product Owner, 2026-08-13), and `--resume` makes the recovery cheap.
- The genuinely broken case is a *later* session not resolving an earlier session's install. The
  launcher resolving the box's real shell `PATH` at launch and passing it into the session's process
  environment is the fix (task `5.3a` of `boxed-claude-sessions`).
- Because the tool shell is persistent, an in-session `export PATH=…` **does** survive to the next
  tool call. That is the cheapest mid-session remedy and it works today.

### An authenticated `$HOME` cannot be cloned between boxes

**Found 2026-08-15, task `5.0`.** To avoid a second interactive login, a spike box's `$HOME` volume
was cloned from an already-authenticated box (`cp -a`, ownership preserved, source read-only). An
interactive session in the clone worked and rewrote `~/.claude/.credentials.json`; a print-mode run
four minutes later failed with `Failed to authenticate: OAuth session expired and could not be
refreshed`. The source box's own credentials file was untouched throughout, so it was not a
concurrent refresh from that side. The mechanism was not chased and is not worth chasing; the
constraint is that **one OAuth credential in two boxes does not stay usable in both**.

Two things follow. **Every box costs one interactive login** — there is no seeding trick, and the
onboarding state that would suppress the first-run dialogs lives in `~/.claude/.claude.json`, not in
`settings.json`, so pre-writing settings does not avoid it either. And the "shared configuration
across boxes" idea above now has evidence rather than only a hypothesis: `.credentials.json` is not
merely *unwise* to share, it does not work.

### A single-FILE bind mount does not survive `mktemp`+`mv`. Mount the directory

**Found 2026-08-15 by the Product Owner running the launcher for real (`3.4` verification); corrected
from a wrong conclusion recorded the same day.**

`hib_config_write` writes a temp file and renames it. A single-file bind mount of the result does not
reliably survive that: the container's entry becomes a dangling `-????????? ?` and every open returns
`ENOENT`, until VirtioFS re-resolves some time later. Because `hackinabox <box>` regenerates the
config and then *immediately* attaches, the session frequently opens the file inside that window and
Claude Code exits with `Settings file not found: /run/hackinabox/settings.json (deleted)`.

Measured, 8 trials of regenerate-then-immediately-read:

| Mount shape | Failures |
|---|---|
| two single-file bind mounts | **4 / 8** |
| one read-only **directory** mount at `/run/hackinabox` | **0 / 8** |

**Mount the directory.** It keeps `hib_config_write`'s atomic rename — which exists so no reader ever
sees a half-written file — while letting each `open()` resolve the name afresh. Writing in place
instead would fix the mount and lose the atomicity, which is the wrong trade.

**The correction matters more than the finding.** An earlier version of this section claimed the
opposite — "OrbStack's VirtioFS share resolves by path", so the two files "may be mounted
individually" — on the strength of **one** observation during `5.0`: a single regenerate-then-read
that happened to land after the window closed. That single reading became a durable constraint here
*and* an explicit instruction to section 5's worker not to use a directory mount. A property that is
intermittent cannot be established by observing it once; it needs repetition, and the repetition is
what turned 4/8 into a number instead of an impression. Entry 9 in `docs/near-misses.md`.

## Open, deliberately deferred to `opsx:propose`

- The exact command surface of the launcher beyond `hackinabox <box>` — `shape`, `rebuild`, `reset`
  are named in the ADRs, plus `shell` above; whether there are others is a design question.
- Where `~/.hackinabox` sits and how a box is registered the first time.
- §10.4.5 — how F-6 is verified beyond the spike (editor integration and resume semantics in
  particular are untested).

## Gate commands

Single stack, so targets are unprefixed. Every tool below is confirmed installed on this host.

| Gate | Command | Exit label |
|---|---|---|
| build | `bash -n hackinabox lib/*.sh` | `BUILD_EXIT` |
| test | `bats test/` | `TEST_EXIT` |
| format | `shfmt -d -i 2 -ci .` | `FORMAT_EXIT` |
| lint | `shellcheck -x hackinabox lib/*.sh` | `LINT_EXIT` |
| validate | `openspec validate --all --strict` | `VALIDATE_EXIT` |

`openspec validate` needs an explicit target: the bare `--strict` form validates nothing and exits 1,
so it must never be used as the gate. `--all --strict` exits 0 when valid.

`shfmt -d` is the **check** mode — it prints a diff and exits non-zero without rewriting anything.
There is no compile step for a Bash project, so `bash -n` (syntax check across all scripts) is what
`build` means here. All five are non-interactive and exit non-zero on failure.

## The verification spike — results, 2026-08-13

§10.3 records that "zero permission prompts" is an unverified empirical claim about a configuration
nobody has run. The Product Owner chose to measure the bar before the architecture is built against
it. Run on OrbStack 2.2.3 / Docker 29.4.0, Debian bookworm-slim, Claude Code 2.1.231 native install.

| # | Question | Result |
|---|---|---|
| 1 | Does `--dangerously-skip-permissions` refuse as root? | **Yes.** uid 0 → exit 1, `cannot be used with root/sudo privileges`. uid 1000 → accepted, proceeds to `Not logged in · Please run /login`. C-1 depends on the non-root user. |
| 2 | Does the OrbStack SSH agent socket work? | **Yes.** `/run/host-services/ssh-auth.sock` mounts live and `ssh-add -l` reaches the host agent. The raw host `$SSH_AUTH_SOCK` path fails with `Permission denied` — only the magic path works. ADR-0002 stands; the `~/.ssh` fallback is unused. |
| 3 | Is `host.docker.internal` reachable (H-1)? | **Yes**, resolves to `0.250.250.254`. |
| 4 | Is a loopback-bound host port a control for H-2? | **No.** A host service bound to `127.0.0.1` only answered HTTP 200 from inside a box. Recorded in ADR-0004 as the measured extent of the H-2 gap. |
| 5 | Do C-2/C-3 mounts behave? | **Yes.** The writable bind accepted writes; the `:ro` bind rejected them with `Read-only file system`. |
| 6 | Does a `$HOME` named volume seed from the image (ADR-0005 rule 2)? | **Yes.** `claude --version` → 2.1.231 from `~/.local/share/claude/versions/`. Session state (`sessions/`, `projects/`) and **both** copies of `.claude.json` land in the volume. |
| 7 | Exit code passthrough | **Yes**, `exit 42` propagated intact. |

**New finding, not predicted.** Running the installer during the image build leaves
`~/.claude/backups/` with no `.claude.json` beside it, and every start then prints a three-line
`Claude configuration file not found … a backup file exists` warning. It is noise rather than a
prompt, but it is on the F-6 path and it is exactly the class of interruption §10.3 asks us to hunt.
Mitigation recorded in ADR-0005.

### Round 2 — from the Product Owner's first real session

The first interactive session **installed `nvm` and Node LTS with no prompt and no human
involvement**: S-1 confirmed in practice, and the strongest evidence so far that the headline bar is
reachable. It also surfaced two things, one reported and one behind it.

**Reported:** tools installed at runtime were missing from `$PATH` in later sessions. Not a broken
`.bashrc` — the standard Debian interactivity guard (`case $- in *i*) ;; *) return;;`) means
`.bashrc` deliberately does nothing for the non-interactive shells Claude Code's Bash tool spawns.
Fixed in the base image with `BASH_ENV` (ADR-0005), verified: a fresh non-interactive shell picks up
exports a session appended.

**Behind it:** the session reached for `nvm` because it had no choice — no `sudo`, so `apt` was
unavailable and S-1 was only half true. Resolved by ADR-0006 (passwordless `sudo`, long-lived box).

Re-verified end to end on a rebuilt base image:

| Check | Result |
|---|---|
| `sudo apt-get install jq` from a session | succeeded, no prompt — S-1 as written |
| Session appends to `env.sh`, new shell reads it | picked up in a fresh non-interactive shell |
| Stop → start | `/usr` package and `$HOME` tool both survived |
| Recreate container, same volume | `/usr` package gone, `$HOME` tool survived — the intended rebuild contract |
| Seeded `.claude.json` | the three-line config warning is gone; startup goes straight to login |
| Exit code through `docker exec` | `42` intact |

### Round 3 — the second session, and the correction it forced

The .NET SDK installed with no permission prompts (S-1 again), and was again missing from `$PATH`
afterwards — the `nvm` failure repeating with a different toolchain.

The first diagnosis was wrong in an instructive way. Both the in-box session and the initial fix here
assumed Debian's interactivity guard was what stopped a tool shell reading `.bashrc`. It is not:
**`bash -c` never sources `.bashrc` at all**, verified with the target line placed above the guard.
Any "move the exports above line 5" fix would have looked correct and changed nothing.

The Product Owner then supplied the fact that settles the design: **those lines are written by the
installers themselves**, not by the agent — `nvm`, `uv`, `rustup` and `conda init` all append to
`.bashrc`. That rules out the education-only approach outright. No `CLAUDE.md`, however well
written, reaches a `curl | bash` installer. The box must make `.bashrc` work rather than teach
everyone to avoid it.

Resolved in ADR-0005: `BASH_ENV=$HOME/.bashrc`, with Debian's body moved behind an interactive
guard so tool shells skip it. Verified:

| Check | Result |
|---|---|
| Installer appends to `.bashrc`, non-interactive tool shell | tool resolves, env var set — the failing case, fixed |
| Same, interactive shell | works |
| PS1 / bash_completion in tool shells | not loaded — no per-command tax |
| Debian setup in interactive shells | intact |
| `~/.hackinabox/env.sh` route | still works |

The box also gains a `~/.claude/CLAUDE.md` stating its contract (ADR-0004) — no longer needed for
`$PATH`, but it is the mechanism S-3 was assuming and lacked.

**Migration of the existing box exposed one more thing, and it is the S-1/S-3 loop working for
real.** With `$PATH` fixed, `dotnet` resolved in both shell kinds but the runtime still failed:
`bookworm-slim` ships no `libicu`, which .NET requires. `dotnet --list-sdks` had masked it, because
that path never loads the managed runtime. The session fixed it itself — `sudo apt-get install
libicu72`, no prompt — and it survived a restart. Under ADR-0006 it would be reset by a rebuild,
which is precisely the signal that it belongs in the project's Dockerfile.

Two things follow for `design.md`:

- **The base image stays minimal, and toolchain OS dependencies are the project Dockerfile's job**
  (`dmons:scaffold`'s territory per §8). `hackinabox-base` should not accumulate every language's
  native dependencies.
- **A first-run gap between "installed" and "working" is normal and self-healing**, because S-1 gives
  the session `sudo`. Worth stating in the README so it does not read as a defect.

### Verdict on §10.3

**The bar is real.** Of the interruptions §10.3 warned might survive `--dangerously-skip-permissions`,
every one is now either eliminated or accounted for: the root refusal (non-root user), the workspace
trust dialog (persisted config), MCP approval (no prompt), and update notices (none observed).
Authentication remains the single accepted first-run cost, exactly as F-4 states. A real session
installed two toolchains and worked in the project without asking for anything.

Two caveats stay attached to that verdict, both recorded above: the eight undeclared claude.ai
connectors are latent authentication interruptions until `--strict-mcp-config` is in the launch
path, and whether the auto-updater interrupts on interactive start is still unobserved.

### Remaining observations



Everything above is mechanical and now settled, and one real session has run clean through an
unattended toolchain install. What is still unobserved — each of it an interactive behaviour that
cannot be exercised by driving a TTY from a tool harness:

- ~~the workspace **trust dialog**~~ — **confirmed absent** (2026-08-13). It does not appear on start,
  including after the box was recreated from a new container against the same volume. `~/.claude.json`
  persisting on the `$HOME` volume (ADR-0005) is what buys this.
- ~~**MCP server approval**~~ — **tested 2026-08-13** against a minimal HTTP MCP fixture on the host.
  No approval prompt arose; more usefully, **H-1 was proved end to end** (a box reached
  `host.docker.internal:18777/mcp`, completed `initialize` / `tools/list`, and the model could call
  the tool). Two results recorded in ADR-0004: a `.mcp.json` planted in the writable project *is*
  loaded without the flag, and `--strict-mcp-config` reduces the session to exactly the declared
  server. **Settled:** an interactive `/mcp` lists all eight of the account's claude.ai connectors,
  each reporting *needs authentication*. The box holds no working credentials to them — the earlier
  `✔ Connected` from `claude mcp list` was transport reachability, not access — but they are
  undeclared openings and latent auth interruptions. Recorded in ADR-0004; `--strict-mcp-config` is
  the mitigation and is now load-bearing for C-5. **Confirmed interactively:** launched with a
  declared config and the flag, `/mcp` reports *no servers* instead of the eight connectors.
- ~~**first-run onboarding/theme** selection~~ — **settled 2026-08-15 (`5.0`).** First-run only, and
  **unavoidable**: the state that suppresses it lives in `~/.claude/.claude.json`
  (`hasCompletedOnboarding`, `hasTrustDialogAccepted`), *not* in `settings.json`, so pre-seeding
  settings does not help. Claude Code also **rewrites `~/.claude/settings.json` itself** — reordering
  keys and adding its own — so that file is maintained by the application, not inert state a box
  merely carries. Combined with the credential constraint above, every new box costs one login and
  one onboarding pass.
- **update notices** under F-5 — **partly settled 2026-08-13.** A box pinned to 2.1.200 ran a print-mode
  session with no notice, no interruption and no auto-update. `claude update` inside the box then
  fetched 2.1.231, and that new version survived both a restart **and** a rebuild (container
  destroyed, `$HOME` volume kept) — the ADR-0005 rule 2 claim, proved with a real version change.
  **Advanced 2026-08-15 (`5.0`).** A box created at 2.1.232 auto-updated to 2.1.233 mid-spike across
  a mix of interactive and print-mode runs, with **no interruption observed** and `claude doctor`
  reporting `Auto-updates: enabled`. That is not yet a deliberate test of the *interactive start*
  case, so `9.1` still wants one, but the failure it guards against did not occur in ordinary use.
  **Accumulation is now measured, not suspected:** `~/.local/share/claude/versions/` held **three
  versions totalling 907 MB after about two days**, per box, each box having its own volume. `9.4`'s
  "if it proves necessary" is answered — it is.
- ~~**F-6 in anger**~~ — **passed, 2026-08-13.** Terminal resize fine. `Ctrl-C` fine. `--resume`
  fine — the item §10.4.5 flagged as least likely to be free across the boundary, and the one whose
  failure would have reshaped the design. `less` pages correctly in a real terminal tab.

  One apparent failure was **not** one: `! less file` does not page, because the `!` shell-out
  captures output instead of allocating a TTY. That is identical to host behaviour, so it is
  host-parity rather than a container regression — exactly what F-6 asks for.

§10.4.5 already flagged that "feels the same" covers editor integration and resume semantics, and
neither is free across a container boundary. Those stay open going into `opsx:propose`.
