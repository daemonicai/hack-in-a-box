# DEVLOG — git-identity

## 0. Pre-flight

**[architect]** Pre-flight before section 1. Branch `change/git-identity`, rebased onto
`origin/main` (`cd4d73b`) — working tree clean, `openspec validate git-identity --strict` →
`VALIDATE_EXIT:0`. Product Owner selected this change and the block carving: one block per
section (§1 = 1.1–1.3, §2 = 2.1–2.4, §3 = 3.1–3.3 Architect-run, §4 = 4.1–4.3).

**[architect]** **Task 3.1's negative control, captured BEFORE any fix lands.** 3.1 requires the
pre-fix reading to be quoted, so it had to be taken now or be unrecoverable. Taken against the
live box `spike50`, container **`hackinabox-spike50`** (created `2026-08-22T17:35:54Z`), in a
throwaway repo at `/home/hib/.negctl`, as user `hib`.

*First attempt was against the wrong container.* `docker ps` also lists `hib-spike50` (up 7 days)
— the **old** container naming, from before `hib_box_container_name` settled on
`hackinabox-<box>`. It has no config-directory mount, no SSH socket and a stale project bind, so
any reading from it describes an 8-day-old launcher, not this one. Recorded because the readings
looked identical and nothing but `docker inspect` would have shown the difference.

Box git is **2.39.5**, matching design.md's premise (`GIT_CONFIG_GLOBAL` needs ≥ 2.32).

**The box's state, before the fix:**

```
$ ls -la /home/hib/.gitconfig
ls: cannot access '/home/hib/.gitconfig': No such file or directory
$ echo "GIT_CONFIG_GLOBAL=[${GIT_CONFIG_GLOBAL:-<unset>}]"
GIT_CONFIG_GLOBAL=[<unset>]
```

**Negative control — `git commit` with no `-c` overrides:**

```
$ git config --get user.name
GETNAME_EXIT:1
$ git commit -m "negative control"
Author identity unknown

*** Please tell me who you are.

Run

  git config --global user.email "you@example.com"
  git config --global user.name "Your Name"

to set your account's default identity.
Omit --global to set the identity only in this repository.

fatal: unable to auto-detect email address (got 'hib@c191e6277b73.(none)')
COMMIT_EXIT:128
```

**Positive control — the same commit, in the same repo, seconds later, with `-c` overrides.**
This is exactly what `6.3` ran, and it is why 6.3 could not fail:

```
$ git -c user.name=Rendle -c user.email=rendle@gmail.com commit -m "positive control"
 1 file changed, 1 insertion(+)
COMMIT_C_EXIT:0
$ git log -1 --pretty=format:"%an <%ae>"
Rendle <rendle@gmail.com>
```

The positive control is what makes the 128 evidence rather than a broken harness: the commit
path works, and the only thing standing between it and success is the identity the box does not
have. `git commit` in a box exits **128** — the merged requirement *"a session SHALL be able to
commit and push"* is violated in production today.

**[architect]** The `spike50` shape's `readonly_mounts=(/Users/rendle/.gitconfig)` confirmed
inert, as proposal.md claims — and the claim is confirmed by measurement, not repeated on trust:

```
$ docker inspect hackinabox-spike50 --format '{{range .Mounts}}...'
bind /Users/rendle/.gitconfig -> /Users/rendle/.gitconfig (ro=true)
$ docker exec -u hib hackinabox-spike50 ls -la /Users/rendle/.gitconfig
-rw-r--r-- 1 hib hib 338 Jul  7 08:11 /Users/rendle/.gitconfig
```

Present, readable, mounted at the **host** path — while git reads `$HOME/.gitconfig` =
`/home/hib/.gitconfig`, which does not exist, and `GIT_CONFIG_GLOBAL` is unset. Declared,
present, never read.

**[architect]** **Restoration, shown rather than asserted** (near-miss shape 6 — a measurement
that changes the state it measures). The probe created `/home/hib/.negctl` and one commit inside
it; nothing else was written, and in particular **no `git config --global` was ever run in the
box**, which would have created the very file whose absence is the finding.

```
$ rm -rf /home/hib/.negctl && ls -d /home/hib/.negctl
ls: cannot access '/home/hib/.negctl': No such file or directory
$ ls -a /home/hib
.  ..  .bash_history  .bash_logout  .bashrc  .bashrc.debian  .cache  .claude
.claude.json  .hackinabox  .local  .npm  .nvm  .profile  SHARED-FROM-TAB-2
$ ls -la /home/hib/.gitconfig
ls: cannot access '/home/hib/.gitconfig': No such file or directory
```

`$HOME` is entry-for-entry what it was before the probe, and `.gitconfig` is still absent — so
the next measurement sees what this one saw. Host config untouched:
`shasum ~/.gitconfig` → `1241e065be6ddeafafd0c6befcb4d3d6848474b3`, 338 bytes, mtime 7 Jul.

## 1. The launcher publishes the host's git configuration

**[architect]** Base: `b96a404` — the launcher copies the host's `~/.gitconfig` into the
generated config directory and `hackinabox shape` declares the opening.

**[architect]** Brief → @worker, block **1.1–1.3**.

**Tasks.** 1.1 copy the host `~/.gitconfig` into the generated config directory as `gitconfig`;
1.2 surface the git-identity opening in `hackinabox shape`, stating present or absent on this
host; 1.3 cover both in `test/config.bats` and `test/shape.bats`.

**Spec this serves** (`specs/session-git-access/spec.md`): *"The identity SHALL arrive from the
host's own git configuration rather than being invented, and a host with no git configuration
SHALL NOT cause a box to fail"*, plus the scenarios **The identity is the host's own**, **A host
with no git configuration is not a failure**, and **The git identity is a declared opening**.
This block delivers the launcher half only — `$HOME/.gitconfig` inside the box is §2's job, so
do **not** touch `image/bootstrap.sh`.

**Binding decisions.**

- **Decision 1** (design.md) — copy into the generated config **directory**, which already rides
  a single directory mount at `/run/hackinabox`. **Decision 2** — a single-**file** bind mount of
  `~/.gitconfig` is forbidden: near-miss #9, atomic-rename over VirtioFS measured at 4/8
  failures, and `git config --global` on the host writes via lock-file plus rename. Do not add a
  mount of any kind; the file rides the existing directory mount.
- **Copy unconditionally**, not gated on `ssh_agent`. Identity is independent of the credential
  path — `known_hosts` is inside the `ssh_agent == yes` branch because it serves *pushing*; this
  serves *committing*, which every box does.
- **Copy wholesale.** Do not filter, rewrite or validate stanzas — decision 4. The host config's
  `[filter "lfs"] required = true` will make an LFS repo fail in a box until the project's own
  Dockerfile installs `git-lfs`; that is the toolchain rule working, and it fails loudly.

**Two places the obvious analogy to `known_hosts` will mislead you — brief by side effect, not by
resemblance:**

1. **Absent source is NOT the same.** `hib_config_generate` writes an **empty** `known_hosts`
   when the host has none (`lib/config.sh:289-299`), deliberately. For `gitconfig` an absent host
   file must write **no file at all** — task 1.1 says so, and §2.3 keys "seed nothing, touch
   nothing" on the source file's *absence*. An empty file would be present-but-empty and would
   seed an empty `$HOME/.gitconfig`, which is not "behaves exactly as it does today". If a stale
   `gitconfig` from an earlier start is sitting in the config directory and the host file has
   since gone, remove it — a regenerated directory must not carry a file the host no longer has.
2. **`hib_config_write` normalises bytes.** It takes CONTENT and does `printf '%s\n'`, and every
   caller feeds it `$(cat ...)`, which strips trailing newlines. Round-tripping a config through
   that changes it. 1.3 asks you to assert the generated copy **matches the host's content**, so
   add a sibling primitive — `hib_config_copy SRC DEST` — that is byte-exact *and* keeps the
   atomicity `hib_config_write`'s comment explains is load-bearing (a `docker run` can race a
   regeneration): `mktemp` in DEST's own directory, `cat -- "$src" >"$tmp"`, `mv -f -- "$tmp"
   "$dest"`. Same `mkdir -p`/`chmod 700` on the directory, same no-`--`-for-BSD-`chmod` note.
   Do not reimplement `hib_config_write`; do not make it take a "raw" flag.

**Shape of the work.**

- `lib/config.sh` — `hib_config_gitconfig_path BOX` and `hib_config_gitconfig_container_path`,
  mirroring the `known_hosts` siblings including their comment discipline; `hib_config_copy`;
  and the copy-or-remove logic in `hib_config_generate`.
- `hackinabox` — a `Git identity:` block in `print_shape`, after the `SSH agent forwarded:`
  section and before `Home volume`. Say the host source path, the container path, that it is a
  wholesale copy regenerated every start, and **whether it is present or absent on this host**.
  `print_shape` must stay read-only: no `docker`, no `hib_config_generate` — testing `[[ -f
  "$HOME/.gitconfig" ]]` is a pure filesystem check and is fine. It must keep working on a box
  that has never been started.

**Done-gates.** `make gates` → `GATES_EXIT:0`; report every `LABEL_EXIT:<n>` line verbatim.

**On 1.3, and read this before writing the tests.** Task 1.3 says *"force each assertion to fail
before trusting it"* and cites near-miss 11 — where one guard in a block was genuinely forced red
while a **different** test in the same suite still passed against a function replaced by
`return 0`. Forcing is **per-assertion, not per-block**. So: break each behaviour individually —
the copy, the absent-source no-op, the stale-file removal, the byte-exactness, each half of the
shape output — confirm the **specific** test reddens and no other explanation fits, then restore.
Report in the DEVLOG *which* assertion you broke, *how*, and *which* test named itself. A test
you did not force is not covered by this block.

**Do not**: commit, tick a box in `tasks.md`, edit the `Makefile`, or touch
`image/bootstrap.sh`. Post progress to this DEVLOG as `[worker]` under `## 1.`, then hand off
`→ @reviewer`.

**[worker]** Implemented block **1.1–1.3**.

`lib/config.sh`: added `hib_config_gitconfig_path` (:165-178) and
`hib_config_gitconfig_container_path` (:219-225), mirroring the `known_hosts` siblings'
comment discipline. Added `hib_config_copy SRC DEST` (:262-284) as a byte-exact atomic sibling to
`hib_config_write` — `mktemp` in DEST's directory, `cat -- "$src" >"$tmp"`, `mv -f -- "$tmp"
"$dest"`, same `mkdir -p`/`chmod 700` (no `--` on chmod, same BSD reason). Wired into
`hib_config_generate` (:352-370) **unconditionally**, outside the `ssh_agent == yes` branch:
present host `~/.gitconfig` → `hib_config_copy`; absent → `rm -f -- "$gitconfig_path"` (removes
any stale copy from an earlier start, never writes an empty file).

`hackinabox`: `Git identity:` block in `print_shape` (:138-150), after the `SSH agent forwarded`
section's `fi` and before `Home volume`, unconditional on `ssh_agent`. Reports host path,
container path, "wholesale copy... regenerated every start", and present/absent via a bare
`[[ -f "$HOME/.gitconfig" ]]` — no docker, no `hib_config_generate`. Extended the function's own
header comment (:82-86) to say so explicitly, matching the existing known_hosts precedent.

**Test placement note.** The brief said `test/config.bats` and `test/shape.bats`; the actual
`print_shape`/`hackinabox shape` coverage lives in `test/hackinabox.bats`, not `test/shape.bats` —
that file's own header says so ("lib/shape.sh and lib/config.sh have their own... suites
(test/shape.bats, test/config.bats); this file only exercises the entry script's own dispatch and
presentation") and its content confirms it: no `print_shape` test exists in `test/shape.bats`
today, all of it (including the existing `known_hosts` shape-output tests) is in
`test/hackinabox.bats`. Followed the existing convention rather than the letter of the brief;
flagging in case that's wrong.

`test/config.bats`: 2 path-accessor tests, 3 `hib_config_copy` unit tests (byte-exact,
no-trailing-newline, atomic-rename-failure), 4 `hib_config_generate` gitconfig tests (written
unconditional of ssh_agent, byte-exact match, absent-source no-file, stale-file removal).
`test/hackinabox.bats`: 4 `hackinabox shape` tests (present, absent, ssh_agent-independence,
never-started/no-side-effect).

**Forced failures, per assertion (near-miss 11) — each broken alone, confirmed only its own
test(s) reddened, then restored:**

1. *Copy happens when host file present* — commented out the `hib_config_copy` call
   (`if false && [[ -f ... ]]`). Reddened: "generate: gitconfig is written...", "...byte-for-byte",
   and "...stale gitconfig...is removed" (its setup relies on a first successful write). Green:
   the absent-source test.
2. *Byte-exactness* — swapped `hib_config_copy` for `hib_config_write "$path" "$(cat ...)"`
   (the normalising round-trip). First attempt showed nothing, because my fixture happened to end
   in exactly one newline — round-tripped identically either way. Fixed the fixture (no trailing
   newline) in both `test/config.bats`'s generate-level test and `hib_config_copy`'s own unit
   test, then re-broke: reddened only "...byte-for-byte" (generate) and "...reproduces the source
   content byte-for-byte" + "...does not append a trailing newline..." (the `hib_config_copy`
   units). This is exactly the class of hollow assertion near-miss 11 warns about — recorded so
   the reviewer can see it was caught, not missed.
3. *Absent source writes no file* — replaced `rm -f` with `hib_config_write "$path" ""` (the
   known_hosts empty-file pattern). Reddened: "absent host...writes NO file" and "stale gitconfig
   is removed" (both — an empty file is still a file). Green: the two present-host tests.
4. *Stale-file removal is a distinct guard from "no file when absent"* — dropped only the `else`
   branch (`rm -f` gone, `if` no longer paired with an `else`). Reddened *only* "stale gitconfig...
   is removed"; the fresh-absent test stayed green (never wrote anything to begin with either
   way) — confirms the two tests exercise genuinely different code paths, not duplicates.
5. `hib_config_copy` no-trailing-newline + byte-exact — covered together in (2) above.
6. `hib_config_copy` atomicity — replaced the `mktemp`+`mv` pair with a direct `cat -- "$src"
   >"$dest"`. Reddened only "...leaves dest's original content untouched when the final rename
   fails" (the fake-`mv`-on-PATH is now irrelevant, `cat` succeeds directly). Green: the other two
   `hib_config_copy` tests (content itself is still correct, just not atomic).
7. `hackinabox shape` — whole `Git identity:` block deleted. Reddened all 4 new shape tests.
8. `hackinabox shape` — present/absent condition inverted (`[[ ! -f ... ]]` guarding "present").
   Reddened only the two directional tests ("...present, when the host has..." and "...absent,
   when the host has no..."); the ssh_agent-independence and never-started tests (which don't
   assert present/absent wording) stayed green.
9. `hackinabox shape` — moved the `Git identity:` block inside the `ssh_agent == yes` `if`
   (the known_hosts analogy the brief warned about). Reddened all 4 tests (none of their fixtures
   declare `ssh_agent=yes`).
10. `hackinabox shape` — injected `mkdir -p -- "$(dirname -- "$gitconfig_host")"` before the
    block (a read-only violation). Reddened only "...works on a box that has never been started,
    with no config directory on disk"; the other 3 stayed green.

Gates: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

→ @reviewer

**[reviewer]** Audited block **1.1–1.3**. Diff scope confirmed: only `hackinabox`, `lib/config.sh`,
`test/config.bats`, `test/hackinabox.bats` touched (258 lines, `git diff --stat`) — `image/bootstrap.sh`
and the `Makefile` untouched, no commits, no `tasks.md` ticks. `make gates` re-run independently →
`BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

**Re-forced three of the worker's claimed assertions myself, against the unmodified diff, rather than
trusting the DEVLOG post** (near-miss 12 discipline):

1. Swapped `hib_config_copy "$HOME/.gitconfig" "$gitconfig_path"` for
   `hib_config_write "$gitconfig_path" "$(cat -- "$HOME/.gitconfig")"` (`lib/config.sh:366`) — only
   "generate: gitconfig content matches the host's ~/.gitconfig byte-for-byte" reddened; the other
   generate-level gitconfig tests stayed green. Confirms the fixture (no trailing newline,
   `test/config.bats:353`) genuinely distinguishes byte-exact copy from `hib_config_write`'s `printf
   '%s\n'` normalisation, unlike the worker's own first attempt — this is the fixed version, not the
   hollow one.
2. Swapped the absent-source `rm -f -- "$gitconfig_path"` for `hib_config_write "$gitconfig_path" ""`
   (`lib/config.sh:368`) — reddened exactly "writes NO file" and "a stale gitconfig...is removed"
   (an empty file is still a file, so removal-of-stale also fails); the present-host tests stayed
   green. Matches the worker's claim #3 exactly.
3. Replaced `hib_config_copy`'s `mktemp`+`mv` pair with a direct `cat -- "$src" >"$dest"`
   (`lib/config.sh:279-280`) — reddened only "leaves dest's original content untouched when the final
   rename fails"; the byte-exact and no-trailing-newline unit tests stayed green (content is still
   correct, just not atomic). Matches claim #6.

All three match the worker's report exactly, each isolates the specific test it claims to, and none of
the other gitconfig assertions moved as a side effect — no hollow-guard pattern (near-miss 11) found in
what I re-checked.

**Correctness / ADR / idiom.**
- `hib_config_copy` (`lib/config.sh:270-281`) correctly parallels `hib_config_write`'s atomicity:
  `mktemp` in `dest`'s own directory, `mv -f --` for the same-filesystem rename, same `mkdir -p`/
  `chmod 700` (no `--` on `chmod`, same documented BSD reason). It does not reimplement or flag-branch
  `hib_config_write` — a genuine sibling, per the brief.
- `set -e` hazard respected throughout: every new `local x; x=$(...) || die` pair is declared and
  assigned on separate lines (`lib/config.sh:363-364`, `hackinabox:139-141`). No bare `$(...)` under
  `local`.
- Quoting and `--` handling are correct everywhere touched: `rm -f -- "$gitconfig_path"`,
  `cat -- "$src" >"$tmp"`, `mv -f -- "$tmp" "$dest"`. No unquoted expansions, no arrays involved (none
  needed here).
- Copy is unconditional on `ssh_agent` (`lib/config.sh:365`, outside any `ssh_agent` branch) — decision
  matches the brief, not the `known_hosts` analogy.
- Absent host `~/.gitconfig` writes no file and removes any stale generated copy
  (`lib/config.sh:365-368`) — matches spec scenario "A host with no git configuration is not a
  failure" and decision 5, and is distinct from the `known_hosts` empty-file precedent as required.
- `print_shape`'s `Git identity:` block (`hackinabox:139-150`) stays read-only — pure accessor calls
  plus a bare `[[ -f "$HOME/.gitconfig" ]]` filesystem check, no `docker`, no `hib_config_generate` —
  and the "never-started box" test (`test/hackinabox.bats`, new) confirms no config directory is
  created as a side effect. Host-vs-container paths are correct throughout: `hib_config_gitconfig_path`
  returns the host-side generated-copy path under `$HOME/.hackinabox/run/<box>/`, never the container
  path, and `hib_config_gitconfig_container_path` composes from `hib_config_container_dir`, matching
  every other accessor in the file.
- Printed "host path" in `print_shape` is the **generated copy's** path (inside the config directory),
  not the literal `$HOME/.gitconfig` source — this exactly mirrors the existing `known_hosts` line
  immediately above it (`hackinabox:132`, same "(inside the config directory above) ->" phrasing), so
  it is consistent with precedent rather than a new inconsistency. Not a blocker.
- Scope: nothing from §2/§3/§4 present; `image/bootstrap.sh` and `Makefile` untouched, confirmed by
  `git diff --name-only`.

**Nit.** The worker's test-placement deviation (`test/hackinabox.bats` instead of the brief's
`test/shape.bats`) is correctly justified against the file's own header comment and existing
`known_hosts` precedent — no action needed, just noting I checked it rather than taking it on trust.

**Verdict: Approve.**

**[architect]** Block 1.1–1.3 closed. Gates re-run by me, not taken on report —
`BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

Before trusting those, I checked the reviewer had **restored the tree it broke**. It re-forced
three assertions by editing `lib/config.sh` in place, which is a measurement that mutates what
the next measurement sees (near-miss shape 6). `git diff --stat` is back to the worker's exact
258 insertions across the same four files, and greps for each of the three break patterns it
described return nothing. The gates above therefore ran against the reviewed code, not against a
half-restored break.

Also confirmed against the real launcher rather than a fixture — `./hackinabox shape spike50`
prints the new block in place, after the SSH agent section:

```
Git identity:
  /Users/rendle/.hackinabox/run/spike50/gitconfig (inside the config directory above) -> /run/hackinabox/gitconfig
    a wholesale copy of the host's ~/.gitconfig, regenerated every start
    present on this host
```

**Divergence from `tasks.md`, recorded rather than silently absorbed.** Task 1.3 names
`test/shape.bats` for the shape-output coverage; that file tests `lib/shape.sh` internals, and
`hackinabox shape`'s presentation is tested in `test/hackinabox.bats` — both files say so in
their own headers, and the existing `known_hosts` shape tests live there. The worker followed the
real convention and flagged it; the reviewer checked it independently. **The task text is left as
written** — it is a wording slip, not a spec defect, and rewriting a task after the fact would
erase the divergence this post exists to record. Read 1.3's tick as satisfied by
`test/config.bats` + `test/hackinabox.bats`.

Boxes 1.1–1.3 ticked, block committed.

## NEXT

- §3's remaining verifications (3.2 `git config --global` survives `rebuild`; 3.3 the
  no-host-config case) are Architect-run against a real container and need §1 and §2 landed
  first. 3.1's pre-fix half is already banked above; its post-fix half runs in §3.
- `hackinabox rebuild` preserves the `$HOME` volume by design (`lib/box.sh:277-307`), so 3.2's
  survival check is meaningful and 3.3's rename-and-restore is safe.
