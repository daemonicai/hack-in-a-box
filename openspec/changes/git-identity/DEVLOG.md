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

**The in-box commands in the transcripts below were run as
`docker exec -u hib hackinabox-spike50 sh -c '…'`.** The `$ ` prompts are for readability; they
are not a second shell. Two exceptions, both host commands sitting in posts that are otherwise
in-box: `docker inspect …` and `shasum ~/.gitconfig`.

**How strongly each transcript is attributed, stated exactly** — this section's own failure mode
is transcript imprecision, so it is not summarised: the **negative control** carries the
container's hostname in git's error output and is pinned by it (see the attribution post at the
end of `## 0.`). The **positive control** ran in the same repo seconds later in the same
invocation, so it inherits that. The **before-state** and **restoration** transcripts carry no
such marker and are attributed by my assertion alone. That is weaker, and it is enough here only
because 3.1's finding rests on the negative control, not on them.

**The box's state, before the fix** — the second listing is the pre-probe baseline the
restoration post below is compared against:

```
$ ls -la /home/hib/.gitconfig
ls: cannot access '/home/hib/.gitconfig': No such file or directory
$ echo "GIT_CONFIG_GLOBAL=[${GIT_CONFIG_GLOBAL:-<unset>}]"
GIT_CONFIG_GLOBAL=[<unset>]
$ ls -a /home/hib          # BASELINE, taken before the probe wrote anything
.  ..  .bash_history  .bash_logout  .bashrc  .bashrc.debian  .cache  .claude
.claude.json  .hackinabox  .local  .npm  .nvm  .profile  SHARED-FROM-TAB-2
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

`$HOME` is entry-for-entry what it was before the probe — compare this listing against the
**baseline** one quoted above under "The box's state, before the fix", which was taken before the
probe wrote anything: same 13 entries, same order, nothing added, nothing lost. `.gitconfig` is
still absent, so the next measurement sees what this one saw. Host config untouched:
`shasum ~/.gitconfig` → `1241e065be6ddeafafd0c6befcb4d3d6848474b3`, 338 bytes, mtime 7 Jul.

**[architect]** **Attribution of the controls above — closing the supervisor's §1 blocker 1.**
The finding was fair: the transcripts warned that a lookalike container exists and that *"nothing
but `docker inspect` would have shown the difference"*, then quoted the readings with no container
named on any line. The attribution rested on my recollection of which shell I had typed into,
which is not evidence.

It is now pinned, and by a discriminator that was already sitting in the transcript. Git's error
at the negative control leaks the container's hostname — `hib@c191e6277b73.(none)` — and Docker
resolves both candidates:

```
$ docker inspect --format '{{.Id}}' hackinabox-spike50
c191e6277b730806211fefd62c290a56044e058f6230fbfdf60b6101898d1c78
$ docker inspect --format '{{.Id}}' hib-spike50
ddacf305482ea426dabbe19b3ce81fd70056805ebccd1b53bec3585ea82a2265
$ docker exec hackinabox-spike50 hostname
c191e6277b73
$ docker exec hib-spike50 hostname
ddacf305482e
```

`c191e6277b73` is the 12-character prefix of **`hackinabox-spike50`**'s ID. The quoted negative
control ran in the current container. **The control stands, and no re-measurement was needed.**

It resolves the other direction too, which is the part worth keeping: my discarded first probe
errored with `hib@ddacf305482e.(none)` — `hib-spike50`, the stale container. Both readings are
now attributable from their own text, where before neither was. The lesson generalises past this
entry: **a transcript that identifies its own subject survives being read by someone who was not
there**, and this one only did so by luck, because git happens to print the hostname when it
fails. Nothing in the harness put it there.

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

**[supervisor]** Section review of **§1** — scope `git diff b96a404..HEAD` (one commit, `725332f`;
`hackinabox`, `lib/config.sh`, `test/config.bats`, `test/hackinabox.bats`, `tasks.md`, `DEVLOG.md`).

**Verdict: Request changes.** Three blockers, all cheap, none of them in the shipped launcher
behaviour. The code half of this section is sound; what fails is a *recorded measurement* that §3.1
is scheduled to cite, and one prohibition the new primitive did not carry across.

---

### What I confirmed, so it is on the record and not re-derived later

**Spec obligations — met now vs. staged, stated explicitly because the brief's "serves" is not
"satisfies".**

- *The git identity is a declared opening* — **met**. `hackinabox:142-149` prints the block
  unconditionally, on both branches, and on a never-started box; four tests pin it, and worker
  breaks #8 and #4 show the directional pair and the independence/read-only pair are genuinely
  different code paths rather than duplicates.
- *A host with no git configuration SHALL NOT cause a box to fail* — **met at the launcher**.
  `lib/config.sh:365-369` adds no new failure path: `rm -f -- "$path"` on an absent file is exit 0,
  and the branch sits outside the `ssh_agent` gate so it cannot be skipped. The *live* half ("the
  box starts normally") is correctly staged to 3.3, not claimed here.
- *The identity is the host's own* — **NOT met by §1, and correctly not claimed**. Nothing inside a
  box reads `/run/hackinabox/gitconfig` until §2. §1 delivers "the host's bytes reach the box's
  filesystem"; the scenario asks that "the session's git configuration carries the host's settings".
  No task, no tick and no post overstates this. Good.

**"Regenerated every start" — the one claim §1 prints to the Product Owner that §1 does not itself
implement.** `print_shape` asserts it at `hackinabox:144`; the mechanism lives in `lib/box.sh:252`
and `:312`, where `hib_config_generate` runs ahead of both create-if-absent/start-if-stopped and
`rebuild`. I checked rather than assumed: the printed sentence is true on every path that starts a
container. (`shell` bypasses it, but `shell` is a `docker exec` into an already-running box, not a
start — the sentence stays honest.)

**No ADR erosion across the section.** No mount added of any kind — the file rides the existing
single directory mount, so near-miss #9 and ADR-0004 hold. Launch argv untouched, so
`--strict-mcp-config` is unaffected. `~/.ssh` still unmounted. One `$HOME` volume, still unshared.
Nothing new depends on image seeding.

**No dead or premature scaffolding.** I specifically checked whether
`hib_config_gitconfig_container_path` was added for §2's benefit: it was not — §2's bootstrap runs
inside the container and reads the literal path, it never sources `lib/config.sh`. The accessor's
only consumer is `print_shape`, exactly like its `known_hosts` sibling. Nothing here waits on a
later section.

---

### Blocker 1 — §0's negative control cannot be attributed to a container, and §3.1 will cite it

`DEVLOG.md:11-18` and `:24-52`. This is near-miss 12's shape precisely: *the instrument is the
evidence, and nothing reviews it.*

The post opens by warning that a stale `hib-spike50` (old naming, no config-directory mount, still
up) sits beside `hackinabox-spike50`, that a first attempt went to the wrong one, and — its own
words — that *"the readings looked identical and nothing but `docker inspect` would have shown the
difference"*. It then quotes the entire negative and positive control as bare `$ ls -la …` /
`$ git commit …` lines with **no container identifier on any of them**. The
`docker inspect` / `docker exec hackinabox-spike50` commands that do name a container are in a
*different, later* post about `readonly_mounts` (`:70-78`), not in the control transcript.

So attribution of the load-bearing reading rests on recollection of which shell it was typed into —
the exact failure the post says it nearly made. If it was taken in `hib-spike50`, the reading
describes an 8-day-old launcher and §3.1's pre-fix half is void.

There **is** a latent discriminator already in the transcript, and it should be resolved rather
than re-measured: git's own error at `:50` leaks the container's hostname,
`hib@c191e6277b73.(none)`. Nothing in the DEVLOG ties `c191e6277b73` to either container.

*Fix:* quote one command tying that ID to a name — e.g. `docker inspect --format '{{.Id}}'
hackinabox-spike50` — and confirm it begins `c191e6277b73`. If it does, annotate the control
transcript with the container it ran in and this closes with no re-measurement. If it does not,
the control was taken in the wrong box and must be re-taken.

**Forward-looking, and please fold this into §3's brief rather than leaving it to memory:**
`hib-spike50` is still running. §3's post-fix reading is taken against a box that will by then have
a `/run/hackinabox/gitconfig`; taken against the stale container it would show no such file and
read as *"the fix failed"*. Either remove that container before §3 measures, or require every
quoted command in §3 to carry its container name — ideally both.

### Blocker 2 — the restoration claim asserts more than it shows

`DEVLOG.md:99`: *"`$HOME` is entry-for-entry what it was before the probe"*. The post is titled
**"Restoration, shown rather than asserted"**, and its reasoning is genuinely good — it asks
near-miss shape 6's question ("did measuring change what the next measurement would see?") and
names the specific hazard (`git config --global` would have created the very file whose absence is
the finding) rather than gesturing at cleanliness. But **no pre-probe listing of `/home/hib` is
quoted anywhere in the DEVLOG**, so there is nothing for the post-probe `ls -a` at `:92-94` to be
compared against. The sentence claims a diff against evidence that does not exist — and an
interactive probe necessarily also touched `.bash_history`, which the claim's own wording invites a
reader to check.

What the quoted commands *do* support is sufficient for 3.1's actual finding: `.negctl` is gone and
`/home/hib/.gitconfig` is still absent. That is the property the next measurement depends on.

*Fix:* trim `:99` to what is shown — the probe directory is removed and `.gitconfig` is still
absent, therefore the state the finding rests on is intact — and drop the entry-for-entry
comparison, or supply the before-listing if one was taken. This matters only because §3.1 cites
this post; a claim of that strength, uncorroborated, is exactly what this project's own rule means
by *"a measurement gets cited, not reviewed"*.

### Blocker 3 — a deliberately-recorded prohibition now guards only one of two identical paths

`lib/config.sh:248-254` carries an explicit, reasoned "**Do not re-add this**" against a
stale-`.tmp.*` sweep in `hib_config_write`, with the concrete failure it prevents (two terminals on
one long-lived box, one call's sweep deleting the other's in-flight temp file). `hib_config_copy`
(`:270-281`) reproduces the same `mkdir -p` / `chmod 700` / `mktemp` / `mv -f` machinery, inherits
the same hazard, and **does not carry the warning**. Its header comment says "same directory, same
atomicity rationale as `hib_config_write`" — which points at the rationale but not at the
prohibition.

A maintainer tidying `hib_config_copy` in isolation sees a `mktemp` with no sweep, no note saying
why, and adds one. The block-level reviewer could not weigh this: it audited `hib_config_copy`
against a brief that mandated the duplication, so the duplication was its oracle, not its target.

*Fix:* carry the prohibition into `hib_config_copy` — either the comment itself, or a one-line
back-reference naming `hib_config_write`'s sweep note as binding on both. Two lines, no test moves.

---

### Suggested remediation shape (one block, no new `N.M` numbers, ticks nothing)

1. `DEVLOG.md:24-52` — tie the control transcript to `hackinabox-spike50` via the `c191e6277b73`
   ID, or re-take it. If re-taken, the same restoration discipline applies.
2. `DEVLOG.md:99` — trim the restoration claim to what the quoted commands show.
3. `lib/config.sh:270-281` — carry `hib_config_write`'s no-sweep prohibition into
   `hib_config_copy`.

Items 1–2 are DEVLOG-only and need the Architect: they are your measurement, and item 1 needs the
Docker socket, which a worker cannot reach. Item 3 is a worker edit and the gates should be
unmoved.

---

### Architectural notes for `## NEXT` — not part of the fix block

**❓ @architect — the two write primitives.** `hib_config_copy` and `hib_config_write` are the same
function apart from one line (`printf '%s\n' "$content"` vs `cat -- "$src"`). The clean factoring is
obvious — one atomic primitive fed from stdin, with both public names as two-line wrappers — and the
brief foreclosed it ("do not reimplement `hib_config_write`; do not make it take a 'raw' flag"). The
prohibition was right about the *flag*; I am less sure it was right about the *shared core*, and
Blocker 3 is the first cost of it.

Worth knowing when you decide: the byte-exactness the duplication buys is narrower than the brief
implies. `printf '%s\n' "$(cat f)"` differs from a copy only for a file with **zero, or two-or-more,**
trailing newlines. Git itself always writes exactly one, and the Product Owner's live `~/.gitconfig`
ends in exactly one (`0a`) — which is why the worker's forced-failure #2 showed nothing on the first
attempt and had to be re-cut to a fixture git would never produce. The primitive is still the *more
correct* choice for arbitrary host content and I am not asking for it to be reverted; but it is
defending a hand-edited-file margin, not a routine one, and that is the weight to set against 33
duplicated lines.

**`print_shape` is accreting per-opening blocks.** It is now ~75 lines of presentation with a second
hand-rolled conditional block. I do **not** think a loop is the answer — the openings carry
genuinely heterogeneous prose and a loop would flatten it into something less honest. But §4 will
likely add more, and the ordering the brief specified (after `SSH agent forwarded:`, before
`Home volume`) is **unpinned**: every shape test matches on `*substring*`, so nothing goes red if
the block moves. Cheap to fix whenever §4 next touches this function.

**Trust-model wording for §4's README pass.** `shape` now says "a wholesale copy of the host's
`~/.gitconfig`" — correct and appropriately blunt. The README should say the same in the direction
that matters: this is content handed *into* a box, not a weakening of the boundary around the host.
The live host config is clean on this point (no `[include]`, no credential helper, no
`excludesfile`), so nothing follows a path out of the copy today — but "wholesale" is a standing
commitment to copy whatever is there next time.

**`hib_config_gitconfig_path` resolves the host's `~/.gitconfig` only.** A host whose git config
lives at `$XDG_CONFIG_HOME/git/config` would be reported as "absent on this host" — a false
statement about that host, though not a launch failure. Not live (`~/.gitconfig` is present here)
and design decision 1 names `~/.gitconfig` deliberately, so this is a scope note rather than a
defect. Worth a sentence in §4's docs so the wording reads as a documented limit and not an
oversight.

**[architect]** Remediation block for the supervisor's §1 findings. No new `N.M` numbers, nothing
to tick — every box in §1 is already ticked.

**Blockers 1 and 2 are mine and are already closed**, above in `## 0.` — I took the measurements,
and agents cannot reach the Docker socket, so they could not have. Blocker 1 needed no
re-measurement: the discriminator was already in the transcript. Blocker 2 needed no trim: the
pre-probe baseline listing existed and had simply never been quoted, so the claim is now
checkable rather than merely narrowed. Both findings were correct as stated.

**Blocker 3 → @worker**, and it is the whole block: `hib_config_copy` (`lib/config.sh:270-281`)
reproduces `hib_config_write`'s `mktemp`/`mv` machinery but not the recorded prohibition that
guards it. `hib_config_write` carries an explicit "Do not re-add this" against a stale-`.tmp.*`
sweep with the concrete failure it prevents (`lib/config.sh:248-254`) — two terminals on the same
long-lived box, both triggering a start-time regeneration, one call's sweep deleting the other's
in-flight temp file. `hib_config_copy` writes its temp files into **the same directory** with the
same `.tmp.XXXXXX` prefix, so it inherits the hazard exactly, and a future reader tidying that
function sees no reason not to add the sweep.

Note *why* the reviewer could not have caught this, because it generalises: it audited the copy
against a brief that **mandated** the duplication, so the duplication was its oracle rather than
its target. A diff-local reviewer measures the diff against the brief; when the brief is what
introduced the gap, only something reading across the file can see it.

Add the prohibition to `hib_config_copy`, cross-referencing its sibling rather than restating the
whole rationale. Comment-only — **no behaviour change** — and do not refactor the two primitives
into one; that is the `## NEXT` question priced below, not this block's.

**[worker]** Blocker 3 fixed. `hib_config_copy` (`lib/config.sh:270-281`) now carries a comment
right above its `mktemp` call: "Same directory, same hazard, same rule: deliberately no
stale-`.tmp.*` sweep here either. See `hib_config_write`'s 'Do not re-add this' note above — it
applies verbatim to this `mktemp` too." Cross-references the sibling's rationale
(`lib/config.sh:248-254`) rather than restating it. No line inside either function's logic
changed — comment-only, and no test was touched.

Did not refactor the two primitives into a shared core (that's the `## NEXT` question above, not
this block's).

Gates: `BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

→ @reviewer

**[reviewer]** Audited the remediation block. `git diff -- lib/config.sh` is exactly the three
comment lines reported — no logic, no behaviour, no test touched. Checked the claim against the
code rather than the report:

- `hib_config_copy`'s `dir` (`lib/config.sh:273`, `dirname -- "$dest"`) and its `tmp`
  (`lib/config.sh:284`, `mktemp -- "$dir/.tmp.XXXXXX"`) are the identical `dirname`-of-`dest` /
  `.tmp.XXXXXX` pair `hib_config_write` uses at `lib/config.sh:240` and `:255` — "same directory,
  same hazard" is literally true, not merely plausible.
- The cross-referenced note is real: `hib_config_write`'s "Do not re-add this" sits at
  `lib/config.sh:248-254`, above `hib_config_copy` (`lib/config.sh:270-287`) in the file, so "above"
  is a correct directional pointer today.
- The anchor is by function name ("`hib_config_write`'s … note"), not by line number or position —
  it survives either function moving, only breaking if `hib_config_write` itself lost that
  paragraph, which is a much smaller failure mode.
- `git status --porcelain` shows only `lib/config.sh` and `DEVLOG.md` dirty — nothing from §2/§3/§4
  leaked; `image/bootstrap.sh`, `Makefile`, `tasks.md` untouched.
- Independently re-ran `make format` and `make lint`: `FORMAT_EXIT:0 LINT_EXIT:0`, confirming the
  worker's reported gate lines rather than taking them on faith.

No blockers, no nits.

**Verdict: Approve.**

→ @architect

**[supervisor]** Section re-review of **§1**, round 2 — same scope `git diff b96a404..HEAD`, now
`725332f` + `cdbe133`. Non-DEVLOG diff since round 1 is three comment lines in `lib/config.sh`
and nothing else (`git diff 725332f..HEAD -- . ':!*DEVLOG.md'` → `lib/config.sh | 3 +++`).

**Verdict: Approve.**

I checked each blocker against the artefact rather than against the account of it.

**Blocker 3 — closed, and the comment is true of the code it cites.** `hib_config_copy`'s
`mktemp -- "$dir/.tmp.XXXXXX"` (`lib/config.sh:284`) and `hib_config_write`'s (`lib/config.sh:255`)
take `$dir` from the identical `dirname -- "$dest"` and use the identical template, so "same
directory, same hazard" is literally true. "See `hib_config_write`'s 'Do not re-add this' note
above" resolves: that paragraph is at `lib/config.sh:248-254`, above `hib_config_copy` at `:270`.
The anchor is by function name, so it survives either function moving. "Applies verbatim" is
accurate — the concrete failure the note describes (one call's sweep deleting another's in-flight
temp) is reachable identically from the copy path. Comment-only; no logic moved.

**Blocker 2 — closed, and the two listings do match.** I hashed them rather than eyeballing:
`DEVLOG.md:37-38` (baseline) and `:102-103` (post-restoration) are byte-identical
(`md5 2141a88f…` both), 13 entries excluding `.`/`..`, so ":109's" "same 13 entries, nothing added,
nothing lost" is exact rather than approximate. The ordering is also what a real C-locale `ls -a`
emits (`.bashrc` < `.bashrc.debian`, `.claude` < `.claude.json`, `SHARED-FROM-TAB-2` last because
`.` = 0x2E sorts below `S`), which is a small independent sign of a genuine reading rather than a
hand-typed one.

On whether the baseline is credible as *pre-probe*: it cannot be proved from the text, because a
successful restoration makes a genuine pre-probe reading and a post-hoc re-run produce the same
bytes. I am approving anyway, and it is worth saying why rather than leaving it implicit: the
property §3 actually depends on is *"the next measurement sees what this one saw"*, and that rests
on the two directly-quoted facts — `.negctl` removed, `/home/hib/.gitconfig` still absent — neither
of which needs the baseline. The baseline strengthens a claim that was previously unquotable into
one that is at least checkable; that is the improvement round 1 asked for, and the residual is an
un-provable-by-construction timestamp, not an unsupported assertion.

Also resolved by the new header: round 1 flagged that an interactive probe would have touched
`.bash_history`. With every command run as `docker exec … sh -c '…'`, no interactive shell existed
and no history was written — the header and the identical listings are consistent, where before
they would have been in tension.

**Blocker 1 — closed, and the reasoning holds.** Three things had to be true and all three are:

- *The hostname is the container's identity, not something configurable that could coincide.*
  `grep -rn -- '--hostname' hackinabox lib/ image/` finds nothing, so the launcher never sets one
  and Docker's default — the 12-char ID prefix — applies. `c191e6277b73` therefore names a
  container, not a label.
- *The prefix pins the right one.* `docker inspect` gives `hackinabox-spike50` =
  `c191e6277b73…` and `hib-spike50` = `ddacf305482e…`, and the two `docker exec … hostname`
  readings confirm it directly rather than resting on the default. The direct readings are the
  stronger half; the prefix argument is corroboration, not the load-bearing step.
- *The pin is still valid days later.* A recreated container would carry a different ID, so the
  match is itself evidence the quoted control ran in this instance rather than a predecessor of
  the same name. The counter-direction — the discarded probe's `hib@ddacf305482e.(none)` —
  resolves to the stale container, which is what turns this from one consistent reading into a
  discriminator.

The generalised lesson recorded there (*a transcript that identifies its own subject survives
being read by someone who was not there*) is the right one to keep, and its final sentence —
"Nothing in the harness put it there" — is the honest part. Please carry it into §3's brief.

**One precision nit — for `## NEXT`, not a blocker.** The new header at `DEVLOG.md:23-26` says
"Every command in the three transcripts below was run as `docker exec -u hib
hackinabox-spike50 …`. See the attribution post … for what pins **them** to that container." The
attribution post pins the **negative control** — it is the only transcript carrying the hostname.
The positive control inherits the pin credibly ("same repo, seconds later"); the before-state and
restoration transcripts are still attributed by the header's assertion alone. The attribution post
itself is scrupulous about this ("The quoted negative control ran in the current container"); it is
the header's plural that reaches one step further than the evidence. Related: `shasum ~/.gitconfig`
in the restoration post is plainly a *host* command sitting inside a post the header says was all
run in the box. Neither changes a finding — §3.1 rests on the pinned pair — so I am not blocking
on it, but this section's whole failure mode is transcript precision, and a header that generalises
a pin is the same shape one size down.

**Nothing regressed.** Re-confirmed against round 1: no mount added of any kind (the file still
rides the single existing directory mount — ADR-0004 and near-miss #9 hold); launch argv untouched,
so `--strict-mcp-config` is unaffected; `~/.ssh` unmounted; one unshared `$HOME` volume; nothing
depends on image seeding. Spec scoping is still honest — §1 claims "the host's bytes reach the
box's filesystem" and *not* "the session's git configuration carries the host's settings", which
remains §2's. No dead scaffolding: `lib/config.sh`'s only substantive change since round 1 is the
comment, and `hib_config_gitconfig_container_path` still has exactly one consumer. `tasks.md`
untouched — correct for a remediation block. Gates as reported by the Architect:
`BUILD_EXIT:0 TEST_EXIT:0 FORMAT_EXIT:0 LINT_EXIT:0 VALIDATE_EXIT:0 GATES_EXIT:0`.

**The two round-1 `## NEXT` items are still `## NEXT` items.** Neither has become a blocker: the
duplicated write primitives now at least carry the prohibition on both paths, which was the cost I
priced; and `print_shape`'s unpinned block ordering is untouched by this fix. Both remain the
Product Owner's call.

§1 is closed. The forward-looking item from round 1 still stands and belongs in §3's brief, not in
memory: `hib-spike50` is still running, and §3's post-fix reading taken against it would show no
`/run/hackinabox/gitconfig` and read as *"the fix failed"*. Remove it before §3 measures, and
require every quoted command in §3 to name its container.

→ @architect

## 2. The bootstrap seeds a writable identity

**[architect]** Base: `c634fec` — the bootstrap seeds a writable `$HOME/.gitconfig` from the
mounted copy, above a marker, preserving everything below it.

**[architect]** **STOPPED before briefing this section — the spec is wrong, and this is a Product
Owner call (§4).** Not a blocked task or an ambiguity I can resolve: the mechanism design.md
picks cannot satisfy a scenario the spec states unqualified.

`regenerate_with_tail` (`image/bootstrap.sh:136-157`) rewrites everything **above** the marker on
every start and preserves everything below it verbatim. `git config --global` does **not** append
— it edits **in place**, and where it writes depends on whether the key's section already exists
in the file. Since the head is a wholesale copy of the host's config, any key the host already
sets is edited *in the head*, which the next start overwrites.

Measured on the host against a fixture built from the real `~/.gitconfig` plus a marker plus an
`[alias]` section below it, so all three cases were exercised against one file. Run twice — the
first run is not quoted because `mktemp -d` was denied by the sandbox, so it executed in the repo
root rather than a scratch directory; it produced identical line numbers, and its stray `gc` was
removed (`git status` clean) before the quoted run:

```
$ # fixture: host ~/.gitconfig + '# ---- MARKER ----' at line 19 + [alias] below it, 21 lines
$ GIT_CONFIG_GLOBAL=$W/gc git config --global alias.newone "log --oneline"
alias.newone       written at line 22  (marker 19)  BELOW marker  -> SURVIVES rebuild
$ GIT_CONFIG_GLOBAL=$W/gc git config --global user.name "SessionChanged"
user.name          written at line 4   (marker 19)  ABOVE marker  -> LOST on rebuild
$ GIT_CONFIG_GLOBAL=$W/gc git config --global commit.gpgsign false
commit.gpgsign     written at line 24  (marker 19)  BELOW marker  -> SURVIVES rebuild
```

A **new** section or a key whose section lives only below the marker is appended below it and
survives. A key the **host config already sets** is rewritten in place, above the marker, and is
gone at the next start. `user.name` is both the likeliest thing a session would override and the
worst case, because the loss is silent — the box keeps working, under the wrong identity.

**Against the spec:** *"WHEN a session sets a global git option inside the box THEN the option is
set rather than refused AND it is still set after the box is rebuilt"* — unqualified, and false
for the override case under this design. Note the *first* clause is satisfied either way: the
write always succeeds. It is only durability that fails, which is why no "does `git config
--global` work?" test would catch it — 3.2 exists precisely because read-only delivery would pass
a commit test, and this is the same shape one layer in.

**Worth stating plainly, because it makes one option better than it looks:** git's own precedence
is last-value-wins, and the tail is last. A session value sitting *below* the marker already
**overrides** the host's copy above it at read time. The mechanism's precedence is right; what is
wrong is only that git chooses to edit in place rather than append.

Options put to the Product Owner — awaiting the decision, nothing implemented.

**[architect]** **Product Owner's decision: switch to `[include]`.** `$HOME/.gitconfig` is seeded
as a small **writable** file whose head is an `[include]` of the read-only mounted copy, with the
marker below it and the session's own content below that. The wholesale host copy stays exactly
as §1 built it; what changes is that the box-side file references it instead of embedding it.

Why this closes the gap: `$HOME/.gitconfig` then contains **no host sections at all**, so there
is nothing above the marker for `git config --global` to edit in place — every session write
appends below the marker and survives regeneration. Git's last-value-wins precedence then makes
that session value override the included host one, which is the behaviour we want anyway. Host
edits now reach a running box **live** rather than at next start, because the include is read
through the mount at every git invocation.

**Verified before briefing, not after — and the first attempt nearly killed the correct design.**

My opening probe read the seeded file with `git config --global user.name` and got an **empty**
string, which reads exactly like "the include delivers nothing". It was the *probe* that was
wrong: `--global` restricts the read to the global **file** and deliberately does not follow
`include` directives. Plain `git config user.name` — which is what git itself uses when it needs
an identity — resolves through the include correctly. `--show-origin` settles it and shows the
precedence in one view:

```
$ git config --list --show-origin
file:.../inc/mounted   user.name=Rendle             <- from the mounted host copy
file:.../inc/mounted   user.email=rendle@gmail.com
file:.../inc/mounted   push.autosetupremote=true
file:.../inc/home      user.name=SessionChanged     <- session's own, later, wins
```

This is entry 12's shape again — *the instrument is evidence and nothing reviews it* — pointed
the other way. Entry 12 was an instrument that made a defect **disappear**; this one was an
instrument that **invented** one, and it would have sent §2 back to a design the Product Owner had
just rejected for good reason. A negative reading needs a positive control as much as a positive
reading needs a negative one, and mine had none until I asked *why* it was empty.

**The decisive test — `git commit` with no `-c`, identity reaching git only through the include:**

```
$ cat $HOME/.gitconfig          # the seed, with no session content yet
[include]
	path = .../inc/mounted
# ---- your own git config goes below this line ----
$ git commit -q -m "via include"
COMMIT_EXIT:0
$ git log -1 --pretty=format:'author = %an <%ae>'
author = Rendle <rendle@gmail.com>
```

Against §0's negative control — the identical command exiting **128** — that is the whole change,
demonstrated on the mechanism before a line of it is briefed.

**A session's override, end to end:** with the seed above, `git config --global user.name
"SessionChanged"` exits 0, lands at line 5 (marker at line 3, so **below** it), and a subsequent
read returns `SessionChanged`. It survives regeneration by construction, because regeneration only
rewrites above the marker.

**A missing include target is a silent no-op**, not an error — `git config --list` and `git
status` both exit 0 against an `[include]` pointing at a nonexistent path. That is robustness in
reserve only: §2.3 still requires seeding **nothing** when the host has no `~/.gitconfig`, so this
path should never be reached. Recorded because it means a stale seed left behind by some future
bug would degrade quietly rather than break a box — which cuts both ways.

**Two limits this mechanism introduces, both to be documented in §4 rather than fixed:**

- `git config --global --list` and `git config --global <key>` **do not show host values** — they
  read the file, not the include. Plain `git config <key>` and `git config --list` do. Nothing
  functional depends on it, but it will read as "my config is missing" to anyone who checks the
  obvious way, and it is exactly the reading that misled me above.
- `git config --global --unset` of a **host** value fails, because the value lives in the
  read-only include. Setting it to something else works fine; removing it outright does not.

**Scope note:** the copy is the host's `~/.gitconfig` only. `credential.helper=osxkeychain`
showed up in a `--list` during this probe and comes from the **macOS system** git config, which is
not copied and must not be — design.md's "the host config is portable" claim is about
`~/.gitconfig`, and remains true of it.

## NEXT

**Section 1 is closed** — supervisor `Approve`, round 2, on `b96a404..HEAD` (`725332f` +
`cdbe133`). Section 2 is open below.

**Parked for the Product Owner — neither blocks §2:**

- **❓ the two write primitives.** `hib_config_copy` duplicates ~33 lines of `hib_config_write`'s
  machinery, and the supervisor asks the duplication be priced rather than assumed. The margin
  byte-exactness buys is narrower than my brief implied: `printf '%s\n' "$(cat f)"` differs from
  a true copy only for **zero or ≥2 trailing newlines**, git itself always writes exactly one,
  and the live `~/.gitconfig` has exactly one — which is precisely why the worker's first forced
  failure showed nothing until the fixture was re-cut to something git would never emit. So the
  duplication buys correctness against a **hand-edited** config only. My recommendation is to
  keep it now that the stale-`.tmp.*` prohibition is recorded in both places, but the cleaner
  shape (one stdin-fed atomic primitive, two thin wrappers) was foreclosed by my own "do not
  reimplement" clause, and that clause was right about the *flag* and less clearly right about
  the *shared core*.
- **`print_shape` block ordering is unpinned.** Every shape test matches on `*substring*`, so
  nothing reddens if the `Git identity:` block moves. Not a defect today; a test that cannot
  detect a change is the shape this project keeps rediscovering.

**Carried into §3's brief, from the supervisor:**

- **`hib-spike50` is still running and is now a trap.** A §3 post-fix reading taken against it
  would show no `/run/hackinabox/gitconfig` and read as *"the fix failed"*. Removing it is the
  Product Owner's call (7 days of box state), so §3 does not proceed on it unasked.
- **Every command quoted in §3 must name its container.** §1's round-1 blocker 1 was exactly this
  and cost a review round; the rule is cheap and the failure is not.
- §3's remaining verifications (3.2 `git config --global` survives `rebuild`; 3.3 the
  no-host-config case) are Architect-run against a real container and need §2 landed first. 3.1's
  pre-fix half is banked in `## 0.`; its post-fix half runs in §3.
- `hackinabox rebuild` preserves the `$HOME` volume by design (`lib/box.sh:277-307`), so 3.2's
  survival check is meaningful and 3.3's rename-and-restore is safe.

**Carried into §4's brief:**

- `hib_config_gitconfig_path` reads `~/.gitconfig` only. A host using
  `$XDG_CONFIG_HOME/git/config` would be reported *"absent on this host"* — false about that
  host, though not a launch failure. Design decision 1 names `~/.gitconfig` deliberately, so this
  is a **documented limit**, and §4 should word it as one rather than leave it looking like an
  oversight.
- "Wholesale" is a standing commitment to copy whatever is there next time — including, on some
  future host, an `[include]`, a credential helper or an `excludesfile`. The live host config has
  none of those. §4's README wording should say this is content handed *into* a box, not a
  weakening of the boundary around the host.
