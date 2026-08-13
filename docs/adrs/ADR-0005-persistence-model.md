# ADR-0005 — One named volume per box, mounted at `$HOME`

**Status:** Accepted
**Date:** 2026-08-13
**Deciders:** Product Owner (decision), Architect (recommendation)
**Requirements:** `requirements.md` — F-2, F-3, F-4, F-5, C-1, §6, §10.3, §10.4.3

---

## Context

§10.4.3 left open how F-3's persistence is achieved across *both* restart and rebuild. Rebuild is
the hard half: anything stored in an image layer is destroyed by the next `docker build`.

Investigating it turned up a fact that changes more than persistence. Claude Code stores its OAuth
account, personal MCP servers, **and per-project trust** in `~/.claude.json`, which sits *outside*
the `~/.claude` directory — so persisting `~/.claude` alone does not keep a session signed in, and
does not remember that a directory was trusted. The documented fix is to mount a volume at
`~/.claude` and point `CLAUDE_CONFIG_DIR` at the same path so `.claude.json` is written inside it.

That makes the workspace trust dialog — one of the interruptions §10.3 warns may survive
`--dangerously-skip-permissions` — a first-run-only cost rather than a recurring one.

## Decision

**Each box gets one named Docker volume mounted at the container user's `$HOME`.** It holds
`~/.claude`, `~/.claude.json` (via `CLAUDE_CONFIG_DIR`), shell history, and every package cache.
Nothing is shared between boxes.

A third element makes the volume usable rather than merely present: **the box's shells must see what
a session installs.** Two real sessions failed this — `nvm` and the .NET SDK each installed cleanly
under S-1 and were then absent from `$PATH` in every later tool shell.

The mechanism is `BASH_ENV=$HOME/.bashrc`, with `.bashrc` restructured so it is safe to source
non-interactively. Debian's stock body moves to `~/.bashrc.debian` and is sourced only when
interactive; everything after that runs in both shell kinds:

```bash
# ~/.bashrc — hack-in-a-box
case $- in
  *i*) [ -f "$HOME/.bashrc.debian" ] && . "$HOME/.bashrc.debian" ;;
esac
[ -f "$HOME/.hackinabox/env.sh" ] && . "$HOME/.hackinabox/env.sh"
# ---- installers append below ----
```

It targets `.bashrc` specifically **because that is where third-party installers write.** `nvm`,
`uv`, `rustup` and `conda init` all append to it. No in-box documentation reaches them, so a design
resting on a bespoke file would be correct and still fail every time a session ran `curl | bash`.
`~/.hackinabox/env.sh` is retained as the file we seed and the one an agent is told to use, but
correctness no longer depends on anyone knowing it exists.

Two rules make it work:

1. **Tools install to `/usr/local` in the image; `$HOME` holds state.** A named volume seeds from
   the image only when it is first created and empty — after that, anything a rebuild writes into
   `$HOME` never reaches an existing box. Installing tools outside `$HOME` keeps rebuild meaningful.
2. **Claude Code itself is the deliberate exception and lives in `$HOME`.** Its updater migrates the
   install there, so putting it in the persistent volume is what lets F-5 work: an update applied
   inside a running box survives both restart and rebuild instead of being reverted by the image.

The box also runs as a **non-root user**, which is not a style preference: Claude Code refuses
`--dangerously-skip-permissions` when launched as root, so C-1 is unachievable without it. Verified
directly in the spike (2026-08-13) — as uid 0 the CLI exits 1 with
`--dangerously-skip-permissions cannot be used with root/sudo privileges for security reasons`,
while as uid 1000 it accepts the flag and proceeds to the login prompt.

## Rationale

- **Volume lifetime is independent of image lifetime**, which is precisely the "restart **and**
  rebuild" that F-3 asks for.
- **F-4 becomes a genuine one-off.** Authenticating once per box is accepted as a first-run cost;
  without `CLAUDE_CONFIG_DIR` on the volume it would silently become a cost per rebuild.
- **It removes a §10.3 interruption by construction** — per-project trust persists with the auth.
- **Per-box isolation follows directly from §6.** Dependencies are not trusted, and a shared package
  cache is a write surface one box could use to reach another. Refusing to share caches means no box
  can poison another's dependencies.

## Consequences

- **Rule 2 verified in the spike.** A named volume mounted at `$HOME` seeded from the image on first
  creation, and `claude --version` inside the volume reported 2.1.231 from
  `~/.local/share/claude/versions/`. The self-updating install does persist.
- **Claude Code writes `.claude.json` in two places** — `$HOME/.claude.json` *and*
  `$CLAUDE_CONFIG_DIR/.claude.json`. A volume scoped to `~/.claude` alone would have caught only
  one; the whole-`$HOME` volume catches both, along with `sessions/`, `projects/` and `downloads/`.
  This is a second, independent reason for the decision.
- **The image must not ship a `~/.claude/backups/` entry without a `.claude.json` beside it.**
  Running the installer during the build leaves exactly that state, and every subsequent start then
  prints a three-line `Claude configuration file not found … a backup file exists` warning — noise
  on the F-6 path and precisely the class of interruption §10.3 asks us to find. **Verified fixed**
  by seeding `{}` at both `$HOME/.claude.json` and `$CLAUDE_CONFIG_DIR/.claude.json` in the image —
  the warning disappears entirely and startup goes straight to the login prompt.
- **`bash -c` never sources `.bashrc` at all** — verified, even with the target line placed *above*
  Debian's interactivity guard. The guard is not what blocks a tool shell; bash simply does not read
  the file when non-interactive (the guard exists for sshd invoking bash with a socket on stdin).
  Any fix of the form "move the exports above the guard" therefore looks right and does nothing.
  `BASH_ENV` is the only lever, which is why the decision above sets it.
- **The `.bashrc` restructure must run in the start-time bootstrap, and migration is not free.** An
  existing box has Debian's original `.bashrc` with tool lines already appended to it. A naive
  restructure sweeps those lines into `.bashrc.debian`, where they become interactive-only — the box
  keeps working in a human's terminal and stays broken for tool shells, which is the same bug wearing
  a disguise. The bootstrap must lift already-appended lines into the new tail, or say clearly that
  it has not.
- **The base image cannot rely on image seeding for anything in `$HOME` — including our own files.**
  `env.sh`, the `.bashrc` line and the seeded `.claude.json` all live in `$HOME`, so a box created
  before those existed never receives them. Verified: mounting an existing volume against the newer
  base image produced no `env.sh` and no `.bashrc` entry. They must therefore be created
  **idempotently at container start** — create-if-missing, append-if-absent — rather than baked in
  and hoped for. This is rule 1 applied to ourselves, and it is easy to miss because a freshly
  created box always looks correct.
- **Rule 1 is a constraint on what `dmons:scaffold` may generate.** A scaffolded Dockerfile that
  installs a toolchain into `$HOME` will appear to work on a fresh box and silently fail to update
  an existing one. This must be stated where scaffold's authors will see it.
- **First run per project pays the full download cost.** F-2 explicitly budgets minutes for it; every
  subsequent run reads from the volume.
- **A box's volume holds its Claude Code credentials.** Deleting it loses auth and history, so
  removing a box must be an explicit, named action (`hackinabox reset`), never a side effect of
  rebuilding.
- Per §6 and Anthropic's own warning, everything in that volume — the OAuth token included — is
  reachable by anything running in the box. This is the accepted trade, not an oversight.

## Alternatives rejected

**Per-box `$HOME` plus shared cross-box cache volumes.** Materially faster first runs, since a new
box would download almost nothing. Rejected against §6: a hostile `postinstall` in one box could
poison a cache another box consumes, which is the exact threat the trust model names, traded for
time F-2 already agreed to spend.

**Bind-mounting host caches (`~/.npm`, `~/.cargo`) into boxes.** Fastest of all and no volume to
manage. Rejected under C-3: it is ambient host filesystem access, and it is writable, so a box could
corrupt the host's own toolchain state.

**Rebuilding the image on every start to stay current.** Would satisfy F-5 without a persistent
install. Rejected against F-2 — it makes every run a first run.

## Sources

- [Development containers — Claude Code Docs](https://docs.claude.com/en/docs/claude-code/devcontainer)
- [Claude Code settings — Claude Code Docs](https://docs.claude.com/en/docs/claude-code/settings)
- [`--dangerously-skip-permissions cannot be used with root/sudo privileges` · claude-code#9184](https://github.com/anthropics/claude-code/issues/9184)
