## 1. Repository and gate surface

- [x] 1.1 Create the repository layout: `hackinabox` (entry script), `lib/`, `image/`, `test/`
- [x] 1.2 Write the root `Makefile` with `build`, `test`, `format`, `lint`, `validate` targets, each
      printing `LABEL_EXIT:<n>` and exiting with it
- [x] 1.3 Add a non-gate `make image` target that builds the base image (needs a live Docker daemon,
      so it must not be wired into any gate)
- [x] 1.4 Add a `bats` harness under `test/` with one passing smoke test, so `make test` is real
- [x] 1.5 Verify all five gates run non-interactively and exit non-zero on failure

## 2. Base image

- [x] 2.1 Write `image/Dockerfile` for `hackinabox-base` on Debian slim: ca-certificates, curl, git,
      openssh-client, less, procps, locales
- [x] 2.2 Create the non-root user and grant it passwordless `sudo`
- [x] 2.3 Install Claude Code into the user's home directory via the native installer, so its
      self-update persists in the volume
- [x] 2.4 Seed an empty `.claude.json` at both the home root and the configured config directory, to
      suppress the "configuration file not found / a backup file exists" warning at every start
- [x] 2.5 Set `BASH_ENV` to the user's `.bashrc` and restructure `.bashrc` so Debian's stock body
      sits behind an interactive guard and appended installer lines run in both shell kinds
- [x] 2.6 Verify: a tool installer appending to `.bashrc` is picked up by a non-interactive shell,
      and interactive-only setup does not run in command shells — **confirmed in full by the Product
      Owner 2026-08-13** against a live container: the real `nvm` installer's append resolved in a
      later non-interactive `bash -c`; `PS1` empty and `_completion_loader` absent, so Debian's stock
      body does not leak into command shells; exit status clean under `bash -c` and `bash -ec`

## 3. Start-time bootstrap

- [x] 3.1 Wire the bootstrap into every container start, invoking the canonical copy at
      `/usr/local/lib/hackinabox/bootstrap.sh` — never a volume-resident copy, which a rebuild
      could not update. The script itself was written in 2.4/2.5; this is its start-time path
- [x] 3.2 Make the bootstrap safe against a persisted volume: guard on the marker line's presence in
      `.bashrc` rather than on `.bashrc.debian` existing, and write via a temp file plus `mv -f`, so
      a start interrupted mid-restructure is repaired on the next start instead of skipped forever.
      Regenerate the head above the marker while preserving everything below it, so a template
      change in a rebuilt image reaches an existing box — **re-aimed 2026-08-13 (Product Owner)**
      from "lift already-appended tool lines out of Debian's stock body", whose target population is
      unreachable for any box the launcher itself created
- [x] 3.3 Bootstrap the in-box `~/.claude/CLAUDE.md` stating the box contract: `sudo` is available,
      the writable directory and read-only mounts, that shape changes must be asked for, that
      `~/.hackinabox/env.sh` is where an installer that only *prints* instructions should have its
      environment written, and that `apt-get update` is needed before the first in-session
      `apt-get install`
- [x] 3.4 Verify: an existing box receives a bootstrap addition on next start, repeated starts make
      no further changes, and a box left half-restructured by an interrupted start is repaired
      rather than skipped — **partially verified 2026-08-13**: repeated-start idempotency, the
      interrupted-start repair, a real `nvm` install surviving a restart, interactive-shell
      behaviour and exit-status hygiene all confirmed live. **Blocked on `5.3a`** for the remaining
      part: a fresh session could not resolve a tool installed in a previous one, because Claude
      Code's tool shell takes its `PATH` from the container process environment rather than
      `.bashrc`. Section waved on by the Product Owner; re-verify once `5.3a` lands

## 4. Shape declaration

- [x] 4.1 Define the shape file format (sourced Bash fragment) and its location outside every
      writable path
- [x] 4.2 Implement shape resolution: parse the declaration into the writable directory, read-only
      mounts, host MCP servers, and credential options
- [x] 4.2a Translate host paths to container paths explicitly — the shape file declares host paths
      for mounts, while every path handed to Claude Code (`--settings`, `--mcp-config`) is a
      container path. Never pass an unexpanded `~` across the boundary
- [x] 4.3 Implement `hackinabox shape <box>`, printing every resolved opening
- [x] 4.4 Generate `settings.json` and `mcp.json` from the resolved shape on every start, into a
      read-only mount
- [x] 4.5 Verify: the shape file is absent from inside a box, and a read-only mount rejects writes —
      **blocked on §5**, which builds the only thing that can start a box. §4 closed with a
      supervisor `Approve` regardless: the work is done, the verification is not yet possible.
      **Widen this text when unblocking it** — it predates `4.4`, so it does not cover the generated
      `settings.json`/`mcp.json` mount, which is now the read-only mount most worth testing

## 5. Launcher and box lifecycle

- [x] 5.0 **Spike, Product Owner's to run, before `5.3` ships the launch line.** Three unverified
      assumptions about Claude Code's own flags sit under the launch path, and two of them fail
      *indistinguishably from success*. Precedent: ADR-0004 verified `--strict-mcp-config` live
      precisely because `claude mcp list` had been caught reporting something false.
      **(1)** Does `--settings <path>` **replace** or **merge with** the box's own
      `~/.claude/settings.json`? If it merges, our generated file is inert and its read-only mount is
      dead scaffolding; if it replaces, the mount is load-bearing and nothing documents why. Use a
      **permission-relevant** conflicting value — the question that matters is whether anything a
      session writes into `$HOME` can reintroduce an interruption.
      **(2)** Is `{"mcpServers": {}}` — the default for every MCP-less box — *accepted* rather than
      rejected? Run this in a box that has an MCP server configured in its **own `$HOME`**, so it
      doubles as the negative control and tests C-5 directly. In a fresh box an empty `/mcp` is
      consistent with both "accepted, correctly empty" and "rejected, nothing to show".
      **(3)** Is `{"type": "http", …}` the correct `--mcp-config` schema? Nothing records the JSON
      ADR-0004's spike actually used. A wrong schema means the server silently does not load, and
      under `--strict-mcp-config` that is an empty `/mcp` — **byte-identical to the flag working**.
      Run this one **first**, with a real declared server, so "loaded" is distinguishable from
      "empty"; it is the positive control the other two are read against.
      Launch with the real flags, `--dangerously-skip-permissions` included. Record the outcomes in
      ADR-0004's consequences and `docs/architecture-notes.md`, not only here
- [x] 5.1 Implement preflight: Docker socket reachable, declared mounts present, SSH agent holds an
      identity — each failing with a message naming the specific problem
- [x] 5.2 Implement create-if-absent and start-if-stopped for a box's long-lived container
- [x] 5.3 Implement the session launch: `exec docker exec -it <box> claude` with permission checks
      disabled, as the non-root user, with `--settings`, `--mcp-config` and `--strict-mcp-config`
- [x] 5.3a Resolve the box's real shell `PATH` at launch and pass it into the session's process
      environment. Claude Code's Bash tool does not read `.bashrc` — its `PATH` is the container
      process environment verbatim — so `BASH_ENV` alone leaves a session unable to run the tools it
      installed. **Added 2026-08-13 (Product Owner)** after `3.4` verification found a fresh session
      could not resolve `node` from an `nvm` install that `docker exec bash -c` resolved fine
- [x] 5.4 Implement `hackinabox shell <box>` opening an interactive shell in the running box
- [x] 5.5 Implement `hackinabox stop`, `rebuild`, and a separately named destructive `reset`.
      **`rebuild` MUST be `docker rm` + `docker run`, never `docker restart`** — image layers,
      `ENTRYPOINT` and `ENV` all freeze into a container at `docker create`, so a plain start runs
      the *old* bootstrap and regenerates the *old* head, and `box-state`'s "an existing box
      receives newly added setup" silently reverts to unmet with nothing to catch it
- [x] 5.6 Implement listing boxes, reporting each box's state and image age
- [x] 5.7 Verify: first run creates and attaches; a later run attaches in seconds; exit codes
      propagate; two terminals can share one box — **fully verified by the Product Owner against a
      real box, 2026-08-15 and 2026-08-21**. A later run attached in 3s; exit codes propagate through
      `exec docker exec` (0 from `--version`, 1 from an unknown flag); `verify.sh first` dropped the
      container and re-created it, returning `CREATED` with the box up; and two terminals shared one
      box, both reporting `hostname` `43e7b68253a8`. Also confirmed on the live box: `shell` lands in
      the project directory (the `-w` fix), `shell`'s `PATH` matches the session probe byte for byte
      against a working `bash -lc` control, and Ctrl-D in the second terminal left the first running.
      **Two limits on what this covers, deliberately recorded**: the 5s first-run elapsed is a single
      sample and is *not* a property (near-miss #9); and `verify.sh first` keeps the volume, so it
      exercises container creation, not `$HOME` initialisation — the cold login/onboarding path is
      characterised only by the `5.0` spike. The original "two tabs share one box" check was rewritten
      because it could not fail: it compared a file under `~`, which is the volume. See DEVLOG §5.

## 6. Git access

- [x] 6.1 Mount the host SSH agent socket at the documented magic path and set `SSH_AUTH_SOCK` in the
      box, when the box's shape declares it — **required no new code**: implemented in §5
      (`lib/box.sh:219-223`, the ADR-0002 constants at `lib/box.sh:120-125`, and the four `ssh-add -l`
      states at `lib/preflight.sh:92-105`), pinned both directions by `test/box.bats:256,373,386,480`
      and `test/preflight.bats:165-199`. **Ticked on tests PLUS real-daemon evidence**, because the
      suite is stubbed and could never have shown the magic path reaches OrbStack's agent: measured
      2026-08-21 with controls — magic path reaches the agent (exit 1, reachable-but-empty); no mount
      gives exit 2; and the raw `$SSH_AUTH_SOCK` gives `Permission denied`, confirming ADR-0002's
      claim empirically for the first time. See DEVLOG §6
- [x] 6.2 Supply `known_hosts` through a declared read-only mount so a first push is not interrupted
      by host-key verification — **mechanism decided by the Product Owner 2026-08-21**: the launcher
      GENERATES `known_hosts` into the config directory (`~/.hackinabox/run/<box>/`) on every start,
      alongside `settings.json` and `mcp.json`, and the box reads it from the existing read-only
      **directory** mount at `/run/hackinabox`, with `-e GIT_SSH_COMMAND` pointing ssh at it. Chosen
      over a declared single-file mount because `ssh-keygen -R` rewrites `known_hosts` by
      `mktemp`+`mv`, which is near-miss #9; and over mounting `~/.ssh`, which this section's own spec
      forbids. Measured end-to-end with a negative control — see DEVLOG §6
- [x] 6.3 Verify: a session can push, no private key material is present in the box, and an agent
      holding no identity is reported at launch rather than at push time — **two of three legs
      verified by the Architect against real containers 2026-08-22** (neither needs a TTY, so unlike
      `5.7` neither was the Product Owner's). **(a) Empty agent reported at launch: PASS** — a box
      declaring `ssh_agent=yes` with an empty host agent dies with a message naming the problem and
      the remedy, exit 1, and creates **no container, no volume and no config directory**; that
      absence is what distinguishes "at launch" from "at push time". **(b) No private key material:
      PASS with a positive control** — a full-line `BEGIN … PRIVATE KEY` sweep of a faithful
      `ssh_agent=yes` box found nothing, and found a planted key immediately, so the negative result
      is a measurement rather than a silence; `~/.ssh` is absent. The first sweep attempt was
      discarded for matching ~150 public CA certs and every binary mentioning the string.
      **(c) A session can push: PASS with a negative control** — **2026-08-22**, with the Product
      Owner's `id_rsa` in the host agent. `git push -u origin main` from inside the box → `* [new
      branch] main -> main`, exit 0; the **same push with `SSH_AUTH_SOCK` unset → exit 128**, so the
      success is attributable to the forwarded agent and not to some other credential. Landing
      confirmed from three independent vantage points all reporting `41ef17bc` — the box's local
      `HEAD`, `git ls-remote` inside the box, and `git ls-remote` from the **host**. Remote:
      `git@github.com:daemonicai/temp-scratch.git`. Three prerequisites had to be created first and
      only one was on record: the shape did not declare `ssh_agent="yes"` (so forwarding was **off**),
      there was no `known_hosts`, and the project was not a git repository — **the leg could not have
      passed even with the key loaded**.
      **BOTH RECORDED LIMITS ARE NOW CLOSED.** A box **with a key loaded** was swept — clean, with a
      planted-`ssh-keygen` control that fired, and swept **again after the push** so "nothing is
      cached by using the key" is measured too. And `ssh-add -L` with a key loaded returns the
      **public** half only; the agent protocol has no operation returning a private key.
      Implemented by `lib/box.sh:219-231` (socket mount, `SSH_AUTH_SOCK`, `GIT_SSH_COMMAND`) and
      `lib/config.sh:288-300` (`known_hosts`); pinned by `test/box.bats`'s *"create forwards the SSH
      agent socket only when ssh_agent=yes"* and *"create sets GIT_SSH_COMMAND at the known_hosts
      container path only when ssh_agent=yes"*, and by `test/preflight.bats`'s *"ssh agent check dies
      with an 'empty agent' message when the agent is reachable but holds nothing"*. See DEVLOG §6

## 7. Host MCP bridge

- [x] 7.1 Translate declared host MCP servers into the generated `mcp.json`, addressed via
      `host.docker.internal` — **required no new code**: `hib_config_mcp_json` (`lib/config.sh:250-265`)
      already builds one `{"type":"http","url":…}` entry per declared pair with `jq`, pinned both
      directions and in bulk by `test/config.bats:212,221,234`. **The `host.docker.internal` address
      is NOT constructed by the launcher** — ADR-0003 fixes the declaration as
      `host_mcp=( "name=http://host.docker.internal:PORT/mcp" )`, so the shape carries the full URL
      and `lib/config.sh:88-89` states the module neither builds nor validates it; adding a
      translation step would be new scope against an approved ADR. **Ticked on tests PLUS real
      measurement** (2026-08-22): a declared entry produced exactly the expected `mcp.json`, `shape`
      enumerated it, and restoring the shape regenerated `{"mcpServers": {}}` — both directions on the
      real filesystem. `host.docker.internal` resolves in a box to `0.250.250.254`. See DEVLOG §7
- [x] 7.2 Ensure `--strict-mcp-config` is always in the launch path, never conditional — **required no
      new code**: `lib/session.sh:151` carries it unconditionally, and `test/session.bats:174` is the
      never-conditional pin — it asserts the flag is present **even when `host_mcp` servers ARE
      declared**, which is the case a conditional implementation gets wrong. Runtime behaviour was
      already measured by `5.0`: `{"mcpServers": {}}` is accepted, and a server registered inside the
      box via `claude mcp add --scope user` was suppressed, the host fixture logging nothing at all
- [x] 7.3 Verify: a declared server's tool is callable; a `.mcp.json` planted in the project is
      ignored; the account's connectors do not appear in an interactive session — **two of three legs
      verified by the Architect 2026-08-22**; neither needed a TTY, since `claude -p` runs
      non-interactively via `docker exec` without `-it`. **(a) Declared tool callable: PASS** — with
      the launch line's exact flags, calling the fixture's `hib_ping` returned `pong-from-host`, the
      fixture's own literal and not a string a model could invent; the regenerated `mcp.json` reached
      the already-running container through the existing directory mount with no rebuild.
      **(b) Planted `.mcp.json` ignored: PASS** — a `.mcp.json` declaring `plantedserver` was written
      into the writable project and confirmed present and readable **from inside the box**, yet the
      session named only `hibfixture`.
      **(c) Account's connectors absent: PASS** — **measured 2026-08-22 by the Architect**, driving a
      real interactive TUI through a pty harness and typing `/mcp`. Under the launch line's exact flags
      `/mcp` replied `No MCP servers configured.`; in the **positive control** — same box, same
      directory, same session, flags removed — it listed **9 servers**, including the account's
      connectors (`claude.ai Gmail · 28 tools`, `claude.ai Google Calendar · 9 tools`, plus 6 unused).
      The control is load-bearing: a bare "no servers" is equally what a harness that never rendered
      `/mcp` would produce. It also closes both populations at once — the control lists
      `hib-home-bridge` (the box's own `$HOME`-registered C-5 server that `5.0` measured) *beside* the
      account's connectors, and the launcher's flags suppress **both**.
      Implemented by `lib/session.sh:149-151` (`--mcp-config … --strict-mcp-config`, landed in
      `ca5eed5`); pinned by `test/session.bats`'s *"--strict-mcp-config is present even when host_mcp
      servers ARE declared (never conditional)"* and *"argv assembles docker exec -it, the resolved
      PATH, -w, and the full claude launch line"*. **This leg was never the Product Owner's** — it
      needed a TTY, not a human judgement; see DEVLOG §9. See DEVLOG §7 for legs (a) and (b)

## 8. Documentation

- [x] 8.1 Write the README: what the boundary protects (the host and other projects) and what it does
      not (anything handed into a box), per the trust model
- [x] 8.2 State that host MCP declaration bounds what Claude Code loads, not what the box can reach
      over the network
- [x] 8.3 Document the host prerequisites: OrbStack running, and an SSH agent loaded with the key
      (`AddKeysToAgent` / `UseKeychain`, which are not set by default)
- [x] 8.4 Document the `dmons:scaffold` contract: project toolchains install outside the home
      directory, or they will never update on an existing box

## 9. Close the open questions

- [x] 9.1 Determine whether the auto-updater fires on interactive start and whether it interrupts —
      **measured 2026-08-22**: it **fires** and it does **not** interrupt. Six pty-driven runs against
      a real box yielding **three positives** — one under bare `claude`, two through the launcher's own
      argv — plus a **negative control** at `latest` that produced no version, no rewritten
      `.last-update-result.json` and no notice. **Correction 2026-08-22 (supervisor, S1):** those two
      runs used a **three**-flag command, omitting `--settings` — the launcher's argv is the four flags
      at `lib/session.sh:149-151` — the range originally cited here, which was correct; what was wrong
      was transcribing only three of the four flags standing in it. The update finding is
      unaffected (`--settings` carries only
      `skipDangerousModePermissionPrompt`, which has no bearing on the updater), but the runs that
      stalled did so at a modal **the omitted flag suppresses**, so they were runs of the wrong
      command, not confounded runs of the right one.
      A new version installs unprompted mid-session; the whole of what reaches the terminal is
      one status line, `✔ Update installed · Restart to update`, and the session keeps running the old
      binary until next start. **The delay is not a property** — 5 s, 7 s and 120 s were all observed.
      `autoUpdates=false` did **not** prevent it (`installMethod=native`,
      `autoUpdatesProtectedForNative=true`); whether any other control does is unmeasured. Evidence and
      both confounds are in the DEVLOG under `## 9.`; recorded in `design.md` Open Questions and
      `README.md`
- [x] 9.2 Confirm `--strict-mcp-config` clears the account connector list in an interactive `/mcp` —
      **confirmed 2026-08-13**: `/mcp` reports no servers. Keep a regression test for it
- [x] 9.3 Decide whether `hackinabox shell` starts a stopped box and whether it shares the
      create-if-absent path — **decided 2026-08-15 (Product Owner)**: `shell` starts a stopped box
      but **never creates one**, refusing on a missing container with a message naming the box and
      pointing at `hackinabox <box>`. It shares the *start* path, not the *create* path — asking for
      a shell must not trigger a multi-minute image build as a side effect, while a box that merely
      happens to be stopped should not cost a second command. Implemented in `5.4` (block C)
- [x] 9.4 Add a prune step for accumulated Claude Code versions in the volume, if it proves necessary
      — **it proved necessary. Measured 2026-08-22** on a real box, before anything was changed:
      **3 versions, 933 MB, after 8 days** of ordinary use, ~320 MB each. (The same box measured
      4 versions / 1.3 GB in a 1.5 GB volume *after* the `9.1` runs — that figure is post-run and is
      **not** the accumulation-rate evidence, which is the baseline snapshot alone.) Claude Code's own
      housekeeping does **not** remove them — `~/.claude/.last-cleanup` had
      run hours earlier and all three were still present. Nor can a box opt out: `autoUpdates=false`
      was already set and the updater fired anyway (see `9.1`). **Decided by the Product Owner
      2026-08-22**: a bootstrap-time prune, not a `hackinabox prune` verb. Implemented as
      `prune_claude_versions` in `image/bootstrap.sh`, retaining the live symlink target ∪ the two
      highest `sort -V` entries, pinned by the prune tests in `test/image/bootstrap.bats`
