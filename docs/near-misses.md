# Near misses — verification that didn't verify

Every entry here is a check that reported success without having checked. **None was caught by a
passing test suite**, and that is not bad luck: each one *is* a passing test suite that isn't
measuring what it claims. A suite cannot detect that it is measuring the wrong thing.

**The rule these generate:** a guard, trap, gate or assertion that has never been observed failing is
not evidence. Force the failure and watch it fire, or you have only read the code, not checked it.

This file outlives any single change. A change's `DEVLOG.md` moves to
`openspec/changes/archive/` when it ships, so an incident recorded only there survives only inside an
archived change — which is where nobody looks.

---

## The shapes that recur

Ten distinct mechanisms so far. Recognising the shape is faster than rediscovering the instance.

1. **Scoped to nothing.** The check runs, passes, and covers almost none of the material — because
   its scope was derived from what existed when it was written. Instances 1, 7. The standing remedy
   is to discover the scope and assert the discovery — see instance 16 for that remedy applied and
   coming out hollow, because its fixture was drawn to the shape of the tree it was testing.
2. **Unreachable cleanup.** A trap or handler that is present, correctly written, and never executes
   on the path it exists for. Instances 3, 4, 6.
3. **An assertion that cannot fail.** The test passes against both the bug and the fix. Instances 5,
   10, 11, 13, 15, 16, 17, 19 — 19 is the largest, at 21 simultaneous instances of one idiom, and the
   only one where a hollow assertion encoded a demand that contradicted its own capability's spec.
4. **The wrong runtime.** The check exercises a shell, shell version, or environment that production
   never uses. Instance 7, 12.
5. **A failure the language swallows.** The command fails, the status is discarded by the construct
   around it, and the caller proceeds as if it succeeded. Instance 8.
6. **The measurement changed the state it was measuring.** Answering the prompt wrote the key that
   suppresses it into the box's own `$HOME`, so every later run agreed with the run that answered it
   for a reason that run had created. Instance 12.
7. **The harness supplied the missing precondition.** The check runs against a setup that hands the
   subject exactly what production does not, so the requirement being checked can be violated and
   the check still passes. Instance 13, also shape 3 — the mechanism is what supplied 13's assertion
   with the input that made it unfalsifiable.
8. **The harness read before production had finished.** Shape 7 inverted: instead of a harness
   supplying what production lacks (a false positive), the harness reads the subject before an
   asynchronous step production depends on has completed, so a correct fix looks exactly like a
   failure (a false negative). Instance 14.
9. **The record outlived the condition it recorded.** A note accurately describing an open problem is
   read later as though it still describes one, because nothing revisits it when the problem is closed
   elsewhere. Instance 18. Distinguish it from the rest by what was consulted: shapes 1–8 are checks
   run against the subject that fail to measure it, while this one never reaches the subject at all —
   a secondary record stands in for it. The remedy is a reading order, not a check: a parked note says
   something *was* true, and only the source says whether it *is*.
10. **The control proved a narrower claim than the one drawn from it.** The apparatus worked, the
   control fired, and the inference still overreached — because the fixture exercised one case and
   the conclusion was stated for all of them. Instance 19: `! cmd` was shown not to abort a test, in
   a fixture that happened to place a command after it, and "a bare negation can never fail" was
   propagated from that. Distinguish from 17, where the instrument is broken: here the instrument is
   sound and the *generalisation* is the defect, which is harder to see precisely because the
   evidence is real. Ask what the control did **not** vary.

**Shape 6 outranks the rest.** This project's standing defence against a lucky single reading (entry
9) is *repeat until you have a number* — and shape 6 is exactly what defeats that defence. Runs 6
onward agreed with run 5, and their agreement was manufactured by run 5, not independent of it:
repeating the measurement did not surface the defect, because the state the later runs read had
already been overwritten by run 5. Recognising this shape means asking not just "did I
repeat it" but "did the act of measuring change what the next measurement would see" — and, where a
box can accumulate suppressive state, restoring it before re-measuring is not enough on its own:
instance 12's box was restored by cleaning `skipDangerousModePermissionPrompt` from its `$HOME` and
that alone still left it dirty — `hasCompletedOnboarding` and the credential store were untouched, so
login and onboarding stayed invisible to the instrument a second time.

Seven fixes in this project introduced the next blocker — counting only ones whose introduced defect
actually landed, not the two §9 drafts a reviewer caught before they landed: instances 4 and 6; a
temp-file sweep added to tidy a cosmetic leftover that could delete a concurrent run's in-flight file;
three from §9's own remediation work — the spec fix's "after a first session has run" predicate
(`435952d`), the flag-citation range widened past its target (`e31bed7`), and the S1 retraction's
README claim (also `e31bed7`), each caught downstream by the supervisor; and one from this change's
own §3 remediation — the fix for instance 14 (wait for the bootstrap) introduced instance 15 (a
timezone-inverted guard that never waited). **Fix rounds are not safer than the code they repair;
they are less reviewed.** Twice the correct answer turned out to be deleting the mechanism rather
than repairing it — both times it was solving a problem nobody had.

---

## Catalogue

### 1. Gates scoped to exactly the files the section shipped

**Section 1.** `SHELL_FILES` listed `hackinabox` and `lib/*.sh` — precisely the two files section 1
had produced. `make gates` reported `GATES_EXIT:0` over a deliberately broken script in `image/`.
Section 3's start-time bootstrap, the most fragile Bash in the project, would have landed completely
unchecked while its worker correctly read the exit code and trusted it.

**Found by:** the section supervisor, by planting a broken file — not by reading the Makefile.
**Fix:** scope discovered tree-wide (minus `docs/` and `archive/`) rather than listed.
**Cost:** a remediation block, plus everything below it — it was chasing this that exposed #2.

### 2. `bash -n a.sh b.sh` syntax-checks only `a.sh`

**Section 1.** Later arguments become the checked script's positional parameters. The `build` gate had
therefore **never once checked `lib/log.sh`**. Every `BUILD_EXIT:0` in the section — the worker's, the
reviewer's independent rerun, and the Architect's own cold rerun before ticking the boxes — was a
syntax check of one file.

All three roles quoted the exit code exactly as `CLAUDE.md` demands, and the code was honest about
what it had run. Nobody asked what that was.

**Found by:** the Architect, while verifying the fix for #1 — a broken `image/` script reddened
`format` and `lint` but not `build`.
**Fix:** `build` loops per file. `design.md`'s gate table carried the bug too, so the spec was wrong,
not just the code.

### 3. `atomic_write`'s cleanup trap, unreachable from a subshell

**Section 3.** Cleanup used a global variable plus a script-level `EXIT` trap. Every call site invokes
`atomic_write` as the last stage of a pipe, which bash runs in a **subshell**, so the global never
reached the parent's trap and the cleanup could never fire.

**Found by:** the worker, by tracing the execution path by hand.

### 4. Its replacement expanded `$tmp` too late

**Section 3, fixing #3.** The trap moved to function-local scope — right instinct — but the body was
single-quoted, so `$tmp` expanded when the trap *fired*, after `set -e` had begun unwinding and the
local scope was gone. Under `nounset` the trap then died on `tmp: unbound variable` before `rm -f` ran.

**Found by:** the reviewer, by shadowing `mv` via `PATH` to force a mid-write failure — after the
worker had reported the failure path untestable, and the Architect had endorsed carrying it as a
disclosed gap. **A disclosure is a claim and gets audited like any other claim.** Being honest that
something is untested does not establish that it is untestable.

### 5. An assertion grepping a phrase the heredoc line-wrapped

**Section 3.** `! grep -qF 'sourced by every shell in this box'` could never fail against either the
old text or the new, because the heredoc it checked wraps that exact phrase across two physical lines.
A permanently-green assertion, written to catch a false claim, inside the block whose subject was false
claims.

**Found by:** the reviewer.
**Note:** the first instance inside the safety net rather than the code. A permanently-green assertion
is worse than no assertion, because it reads as coverage.

### 6. `EXIT` trap restore placed after the `source` it must survive

**Section 4.** The restore of a caller's pre-existing `EXIT` trap sat *after* `source "$shape_file"`.
When the shape file calls `exit`, control never reaches it — so the caller's cleanup was silently
discarded in exactly the case the restore existed for.

**Found by:** the reviewer, after the Architect named it as a risk in the brief.

### 7. The suite ran container scripts under the host's shell

**Section 4.** `test/image/bootstrap.bats` executes `image/bootstrap.sh` on the **host**, against a
scratch `$HOME`. Those scripts target the container's bash 5.2; the host's `/bin/bash` is 3.2.57 and
`#!/usr/bin/env bash` resolves by `PATH` ordering. The fidelity of 44 assertions silently depended on
Homebrew's bash preceding `/bin` on `PATH`, and a version check inside `hackinabox` could not cover it,
because `make test` invokes `bats` directly and never goes through the launcher.

**Found by:** the Product Owner, asking whether the bash-version concern applied to the Debian image.
It did not — and the question exposed that the *test path* had the problem instead.
**Fix:** `make test` refuses to run under an `env bash` older than 4, naming the reason.

### 8. A failing command inside `$(...)` returns exit 0 under `set -e`

**Section 4.** With `jq` removed from `PATH`, the config generator printed two `command not found`
lines, **returned exit 0**, and overwrote `mcp.json` to effectively empty. The worker's own DEVLOG had
claimed this path "fails loudly… non-zero exit under `set -e`". That claim was untested.

**This is the most portable entry in this file — it is a property of the language, not a specific
mistake.** Minimal repro:

```bash
f() { local x; x=$(nonexistent_cmd); echo "reached, x=[$x]"; }
out=$(f)   # exit 0, despite the command-not-found
```

Bash does not propagate a failing command's status out of a command-substitution subshell under
`set -e` unless that subshell's **own last command** also fails. `inherit_errexit` is not set.

Four things that make it survive careful reading:

- **It is not the well-known `local x=$(cmd)` footgun.** Declaring on a separate line does not fix it.
- **`shellcheck -x -o all` does not flag it.**
- **`die` is not immunity.** The first analysis held that call sites routing failure through `die` were
  safe, because `die`'s `exit` is unconditional. True one level up, false at two: `die`'s `exit`
  terminates the *substitution subshell*, and the caller continues. Confirmed against the shipped
  `lib/shape.sh`: `result=$(hib_shape_resolve "badrelative"; echo "marker: $HIB_SHAPE_PROJECT_HOST")`
  printed the diagnostic and reported exit 0.
- **"Non-nested is immune" is also too broad.** What protects `hackinabox_dir=$(cd … && pwd)` is not
  depth — that line has two nested substitutions — it is that `cd`'s own **direct, un-substituted**
  exit status aborts the script. A substitution used as an *argument* is invisible to `set -e` at any
  depth, including zero.

**Found by:** the reviewer, by removing `jq` from `PATH` — an attack the brief asked for specifically
because `jq` had just become a launcher runtime dependency. The worker then found two further
instances by auditing for the shape rather than the symptom, and produced the `die` escalation.
**Fix:** explicit `|| die` at every `$(...)` whose contents can fail, in `lib/config.sh` **and** in
already-committed `lib/shape.sh`, plus regression tests that reproduce the swallow.
**Why it mattered beyond its own block:** section 5 is entirely `docker` output captured into
variables. Left unrecorded, this recurs there — where a silently-succeeding `docker` call means a
launcher that reports success and attaches nothing.

---

### 9. One observation of an intermittent property, recorded as a rule

**Section 5, and the Architect's own error.** During the `5.0` spike I regenerated a running box's
mounted config once, read it back once, saw fresh content, and concluded that "OrbStack's VirtioFS
share resolves by path, not by inode". That went into `docs/architecture-notes.md` as a durable
constraint, into the DEVLOG as a finding, and into block A's brief as an explicit instruction:
*"Mount the two generated files individually — do **not** 'improve' this to a directory mount."*

It is false. A single-file bind mount frequently does **not** survive `hib_config_write`'s
`mktemp`+`mv`: the container's entry becomes a dangling `-????????? ?` and opens return `ENOENT`
until VirtioFS re-resolves. Repeating the experiment eight times: **4/8 broken** with file mounts,
**0/8** with a directory mount. My single reading had landed after the window closed.

The cost was a launcher that failed roughly half the time it attached to an existing box — Claude
Code exiting with `Settings file not found: … (deleted)` — shipped through two block reviews and a
green suite, because every test stubs `docker` and no stub models an inode.

Three things make this one distinct from the eight above:

- **The check wasn't skipped — it was performed, once.** Entries 1–8 are mostly guards nobody forced.
  Here the failure *was* forced and observed; the error was generalising a single sample of an
  **intermittent** property. "Force the failure and watch it fire" is necessary and was not
  sufficient: for anything timing-dependent, once is an anecdote and the repetition is what converts
  it into a number.
- **A wrong finding propagates further than wrong code.** Code gets reviewed; a recorded measurement
  gets *cited*. This one was quoted into a brief as a prohibition, so the block was steered away from
  the correct design by an instruction that sounded like evidence. The reviewer had no way to catch
  it — it audits the diff against the brief, and the brief was the defect.
- **No amount of the existing test discipline would have found it.** The suite must not need a live
  daemon, so `docker` is stubbed, so inodes do not exist in it. This class needs a real box.

**Found by:** the Product Owner, running `verify.sh path` against a real box for task `3.4` — the
first time the committed launcher was pointed at an existing container by a human rather than a test.
**Fix:** mount the directory read-only at `/run/hackinabox`, keeping the atomic rename; correct the
architecture note, this file, and the block A instruction that repeated the error.

---

### 10. A here-string is not EOF

**Section 5, block C review.** `hib_box_reset`'s confirmation prompt reads `read -r reply || true`,
where `|| true` exists specifically to survive genuinely closed stdin: without it, a failed `read`
under `set -e` aborts the function immediately, before the `die "...cancelled..."` message that
explains why nothing happened ever runs. The regression test for "closed stdin" fed it via
`run_box_script_stdin ""`, a Bash here-string (`<<<"$data"`).

A here-string does **not** close stdin. It hands `read` one line — the empty string plus the
here-string's own trailing newline — which `read -r reply` consumes successfully: `status=0`,
`reply=""`. Minimal repro:

```bash
read -r x <<<""      ; echo "status=$? x=[$x]"   # status=0 x=[]  -- NOT EOF
read -r x </dev/null ; echo "status=$?"           # status=1      -- genuine EOF
```

The test therefore exercised "typed a blank line and pressed enter" (a real, valid input, worth its
own coverage) while claiming to exercise "closed stdin" — a different condition that happens to
produce the same die message today, for an unrelated reason (the `[[ "$reply" == "yes" ]] || die`
check downstream of the `read`, not the `|| true` guard itself). Deleting `|| true` and running the
existing test unmodified left it green: **an assertion that cannot fail**, the same shape as
instance 5, this time in the block whose own brief called out exactly this failure mode by name — for
the `bash`/`-l` pin, one guard over.

**Found by:** the reviewer, forcing the guard per the review's own instructions — delete it, run the
existing test unmodified, watch it stay green — rather than reading the code and trusting it.
**Fix:** a second test harness (`</dev/null`, genuine EOF) alongside the here-string one; the original
test kept and renamed to what it actually covers (a blank typed answer), a new test added for true EOF
and confirmed, by forcing, to redden when `|| true` is removed while the blank-line test stays green.
**Cost:** nil — caught in review, before commit.

---

### 11. `prune_claude_versions`'s "non-version entry" test measured nothing

**Section 9, block B.** `prune_claude_versions` (9.4) keeps the live symlink's target plus the two
highest `sort -V` version entries under `~/.local/share/claude/versions/` and removes the rest, with
two independent guards excluding what it doesn't understand: a name-regex match and a `[ -f ]`
plain-file check. The test "a non-version entry in the versions directory is left alone" asserted only
that a stray `README.txt` and a directory `2.1.0-a-directory-not-a-file` **survived** the run — which
is exactly what a prune that does nothing also produces. It never asserted that a genuinely prunable
entry (`2.1.1`, present alongside two newer versions) was actually removed. The fixture compounded it:
the directory's name was already excluded by the regex path, so the `-f` guard it claimed to cover was
never reached at all — two mechanisms, one test, neither exercised.

Deleting the entire function body (`return 0` as its first statement) left the test green. So did
breaking each guard individually. The rest of the block B suite was sound: **4 of the 7 other new
tests correctly went red** against the same do-nothing prune, which is what made this one assertion's
silence visible rather than just another green line.

**Found by:** the reviewer, auditing block B by breaking the mechanism two separate ways (the whole
function, then the `-f` guard alone) and noticing this one test would not move either time — confirmed
independently by the Architect with the strongest break available (`return 0`) before routing the
finding back as a remediation block.
**Fix:** the fixture now includes an actually-prunable file (`2.1.1`) whose removal the test asserts,
so a do-nothing prune fails it; the directory fixture was renamed to a version-shaped name (`2.1.0`,
oldest present) so it is a genuine deletion *candidate* that only the `-f` guard excludes, rather than
a directory the regex would have rejected regardless. Both guards were then broken individually and
confirmed — by forcing, not by reading — to redden this specific test and no other, then restored.
**Cost:** nil — caught in review, before commit, one round after the worker's own (real, but partial)
forced-failure check on the adjacent symlink-retention guard. **The lesson: forcing one guard to fail
is evidence about that guard, not about the guard next to it — forcing the failure is per-assertion,
not per-block.**

---

### 12. Section 9's evidence post defined the instrument as three flags, not four

**Section 9, S1.** A §9 evidence post described the launch instrument as `lib/session.sh:149-151`
"verbatim" and listed three flags — `--dangerously-skip-permissions`, `--mcp-config`,
`--strict-mcp-config` — omitting the middle one, `--settings "$settings_container"`. That is precisely
the flag that suppresses the bypass-permissions modal the finding then "discovered": the generated
settings file carries `{"skipDangerousModePermissionPrompt": true}`, so a session launched without
`--settings` behaves like a box launched by hand and the modal appears. **ADR-0004 (binding) had
already proved this in both directions on 2026-08-15** — with the key present only in the mounted
file and `$HOME` clean, the modal does not appear; with it absent from both, it does — so the finding
contradicted a decision the change had already settled, in the direction that decision explicitly
covers.

**Re-measuring made it worse before it made it better.** The three-flag harness was run several times
across §9: the modal appeared in runs 3–5, then stopped appearing from run 6 onward — because
answering it by hand wrote `skipDangerousModePermissionPrompt: true` into the box's **own**
`$HOME/.claude/settings.json`, the exact file ADR-0004's proof depends on staying clean. From the run
after that, the modal no longer needed to appear at all, three-flag harness or not — the polluted
`$HOME` alone would have suppressed it. Every later run agreed with the run that answered it, not
because the finding was confirmed independently, but because that run had manufactured the agreement
(near-miss shape 6, below).

It survived **one reviewer across two review passes, a supervisor round, and six green gate runs**,
because every one of them checked the claim against the evidence post, and the evidence post was
where the defect lived. No
gate reads a DEVLOG citation against the file it cites; nobody re-counted the flags in
`lib/session.sh` itself, and nobody re-read ADR-0004 against a finding that contradicted it head-on.
The nit is sharper than "wrong count": the original citation (`lib/session.sh:149-151`) was
**correct** — the range was never the mistake — what was wrong was transcribing three of the four
flags standing inside it. The fix for that mis-transcription then over-widened the range itself, to
`:145-152`, the whole `docker exec` argv (`exec -it`, `-e PATH`, `-w`, `--` and the closing paren),
corrupting a citation that had been right all along; it was restored to `:149-151` in the
remediation.

**Cost:** a false paragraph in `README.md`, a false `SHALL` in `specs/box-state/spec.md`, and three
remediation rounds.
**Found by:** the supervisor, in round 2 of the §9 section review, by reading §9's claimed
instrument against the launcher's actual argv and against ADR-0004 — a check reachable only by
comparing the finding to code and a binding decision, not to the evidence post that cited both. The
Architect's own citation of the flag range had been correct throughout; the defect was in thereafter
re-reading only the evidence post's transcription of it, never the range itself. The Architect then
confirmed the finding by re-measuring on the complete four-flag argv with ADR-0004's own
both-directions control.
**Fix:** the evidence post and derived prose corrected to name all four flags and restored to the
correct, original citation range (`:149-151`); the polluted `$HOME/.claude/settings.json` key
removed before re-measuring; `README.md` and the spec's bypass-permissions clauses struck,
keeping only the workspace-trust half, which the four-flag re-measurement confirms independently.

---

### 13. The verification supplied the missing identity

**This change's own predecessor task.** `6.3` (archived, verifying that a session can commit from
inside a box) ran `git -c user.name=... -c user.email=... commit`. The `-c` overrides supplied
precisely the identity the box did not have, so the check **could not fail while the requirement was
violated**. Measured in this change's own `## 0.`, against container `hackinabox-spike50`:

```
$ git config --get user.name
GETNAME_EXIT:1
$ git commit -m "negative control"
Author identity unknown
...
fatal: unable to auto-detect email address (got 'hib@c191e6277b73.(none)')
COMMIT_EXIT:128
```

against a positive control run seconds later, in the same repo, with the `-c` overrides `6.3` used:
`COMMIT_C_EXIT:0`, `Rendle <rendle@gmail.com>`. That pair is the whole finding — the only thing
standing between the negative and positive readings is the identity the overrides supply, and `6.3`
always supplied it, so it could never observe the 128.

**Found by:** writing this change's proposal — reading the merged requirement in `openspec/specs/`
against the box's actual behaviour. Not by any gate, reviewer or supervisor.
**Cost:** a requirement shipped **unsatisfied** into `openspec/specs/`, and stayed there until this
change.
**Fix:** the launcher now publishes the host's `~/.gitconfig` into the generated config directory and
the bootstrap delivers it into the box as an `[include]`; `git commit` with **no `-c` overrides**
verified against container `hackinabox-spike50` in this change's `## 3.` (3.1): `COMMIT_EXIT:0`,
`Rendle <rendle@gmail.com>`.

---

### 14. The harness read the box before its bootstrap had finished

**Section 3, the positive control for `3.2`.** `hackinabox rebuild` returns once the container has
**started**, not once the entrypoint's bootstrap has **finished**. A `docker exec` against
`hackinabox-spike50` landed inside that gap: a deliberately damaged config seed came back
byte-identical to the damage, which read as the state-3 case §2 wrote a test for specifically
**failing in production** — for a few minutes, a real defect.

It was the measurement, not a real defect. The container's own timestamps show the bootstrap ran:
`StartedAt=…58.089`, then `.bashrc` at `…58.281`, `CLAUDE.md` at `…58.284`, `.gitconfig` at `…58.288`
— writes **3 ms and 4 ms** apart, spanning 7 ms, in `bootstrap.sh`'s own top-level call order, all
after `StartedAt`. That establishes only that the bootstrap ran; the failing `docker exec`'s own
timestamp was never recorded, so where the read fell relative to those three writes is inferred, not
shown. What actually refuted the apparent defect is the **polled re-run** — repeating the read until
the seed appeared confirmed the state-3 restore had been correct all along. Repeated until it was a
number rather than one lucky reading (near-miss 9's own lesson): across three rebuilds of
`hackinabox-spike50`, the gap between `rebuild` returning and the seed being present was **159 ms,
122 ms and 125 ms** — an observed range over n=3, explicitly not a bound.

This is entry 13's shape, inverted. 13 is a harness supplying what production lacks — a false
**positive**. This is a harness reading before production has finished — a false **negative**. Both
are the harness, not the code under test, deciding the result.

**Found by:** re-reading a failing control instead of accepting it, during §3.
**Cost:** one falsely-reported defect during §3 (the state-3 restore control's initial reading).

---

### 15. The guard written to close entry 14 was itself unfalsifiable

**Section 3's remediation.** The first "wait for the bootstrap" discriminator compared a seeded
file's mtime against the container's `StartedAt`, parsed with `date -j -f` — **as local time,
against Docker's own UTC**. The threshold therefore sat an hour in the past, so the wait condition
was true on its first evaluation, every time: `polls=0` on every run, the parsed-local-vs-correct-UTC
difference **exactly 3600** seconds:

```
$ raw StartedAt = 2026-08-22T20:19:48.65628736Z
$ date -j -f ... (local, my bug) = 1787426388
$ date -u -j -f ... (UTC, correct) = 1787429988
$ difference                      = 3600 seconds
```

A guard written specifically to fix an unfalsifiable measurement was itself unfalsifiable, and it
reported `[boot complete]` the whole time it was doing nothing of the kind. This is the sharp part
of the entry: the fix *for* an unfalsifiable check does not automatically inherit falsifiability.

Replaced with two timezone-free discriminators: a fresh box's `.bashrc` mtime against **the image's
own** (`docker run --rm --entrypoint stat hackinabox-base:latest -c %Y /home/hib/.bashrc`), and,
across a recreate, the same file's mtime at nanosecond precision, before against after. The first
replacement's own forcing was, on its first attempt, itself on the wrong subject — it showed only
that the **image** does not pass its own test (`x > x` is false), not that an **un-bootstrapped
volume** does. The bridge between the two ("a new volume seeds from the image, so an un-bootstrapped
box carries exactly the image's mtime") had been asserted, not measured, and a copy-time-stamping
volume-seed semantic would have let a broken guard pass by roughly nineteen minutes' margin without
anyone noticing. Forced properly on the actual subject — a brand-new named volume, entrypoint
bypassed so no bootstrap could run — it returned the image's own constant exactly (`1787429425`,
1735 seconds before the reading, ruling out a copy-time coincidence): mtimes survive volume seeding,
so an un-bootstrapped fresh box (box `gitfresh`) genuinely fails the guard and a bootstrapped one
genuinely passes it. Only then was the replacement trustworthy.

15 belongs to **existing shape 3** (an assertion that cannot fail); added to its instance list.

**Cost:** contained to the remediation pass itself — no reading was ever taken against the hollow
guard, so nothing false shipped on its account. But closing it did not end there: the very
replacement written to fix it inherited a version of the same flaw one layer down (its own forcing
tested the image against itself, not an un-bootstrapped volume), caught only by the supervisor in
round 2 of §3's review. Because round 2 was already spent, CLAUDE.md's two-round cap left no third
remediation block to carve — §3 closed only via a single Product Owner-run probe outside the normal
review loop, on the supervisor's recommendation.
**Found by:** reading the numbers the guard emitted (`polls=0`, difference 3600) rather than its own
`[boot complete]` label; the replacement guard's own wrong-subject forcing was then caught by the
supervisor, reading what the forcing's command actually exercised rather than its stated verdict.
**Fix:** the timezone-free `.bashrc`-mtime discriminators above, with the first one's forcing
corrected to the actual subject (a brand-new volume) and re-measured before being trusted.

---

### 16. The guard asserting a discovered scope used a fixture shaped like production

**`spec-purposes`, section 2.** The change existed because six capability specs said `TBD` and no
gate could express that. The gate written to close it (`test/spec-prose.bats`) discovered its own
scope — `find openspec/specs -type f -name 'spec.md'`, recursive precisely so a nested capability
path could never be skipped silently — which is the correct lesson from instance 1. Ten assertions,
all green.

**Narrowing the discovery to `-maxdepth 2` reddened none of them.** Every real capability spec sits
at exactly depth 2, so the recursive find and the narrowed one return the same six files:

```
$ find openspec/specs -maxdepth 2 -type f -name 'spec.md' | wc -l
       6
$ find openspec/specs -type f -name 'spec.md' | wc -l
       6
```

The suite *did* have a nested fixture — but it used it in a **negative** assertion
(`[ -z "$output" ]`, "specs under `openspec/changes/` are excluded"), so under the narrowing it
passed for the wrong reason: the file was not found because depth had excluded it, not because the
exclusion clause worked. One fixture, two properties, and the depth property had no assertion that
could fail. `design.md`'s decision 4 was titled *"Scope is discovered, **and the discovery is itself
asserted**"*; only the first half shipped.

A second, smaller instance of the same shape sat beside it: the exclusion pattern is
`-not -path '*/openspec/changes/*'`, so the fixture's root had to be literally named `openspec` for
the pattern to match its real subject. Under any other root name that assertion would have passed
unconditionally and looked identical from outside.

Note what this is: **`test/gate-scope.bats` is the repo's answer to instance 1** — assert the
discovered scope rather than enumerating it — and this is that answer applied and coming out hollow.
The pattern was right; the fixture was drawn to the shape of today's tree, which is the one shape
that cannot detect a narrowing.

Fixed by replacing the negative fixture with a **mixed** one — a nested capability spec that must be
found alongside an `openspec/changes/…` spec that must not — asserting on the returned list. Both
halves were then forced separately, and the two mutations redden the test at *different lines*
(recursion at `:105`, exclusion at `:106`), which is what shows they are two properties rather than
one wearing two labels. A residual hole was recorded rather than closed: the two fixtures sit at
different depths (nested at 4, changes at 5), so an implausible `-maxdepth 4` would keep `:105` green
while silencing `:106`.

16 belongs to **existing shape 3** (an assertion that cannot fail); added to its instance list. It is
also the first instance where the hollow assertion was specifically the *remedy for shape 1*.

**Cost:** contained to the change — the gate itself was correct throughout, and no spec ever passed
it wrongly. What was defective was the evidence that its scope was asserted, which had already
survived a block review, a green `make gates`, and the worker's own report.
**Found by:** the supervisor mutating the implementation and recording which assertions reddened,
rather than reading the discovery and agreeing it looked recursive. A related weak spot surfaced the
same way: the worker's "forcing" of the zero-file floor was a re-run of the suite's own negative test
— a demonstration that a passing test passes — and the reviewer replaced it with a mutation table
(`return 0` reddens test 2; `return 1` reddens 1 and 2; `discover_specs → true` reddens 1 while two
others pass **vacuously**).
**Fix:** the mixed fixture above, plus surfacing the helper's message in the one assertion that runs
against the real tree — it had been discarding it, so the only path that will ever fire in anger
named neither the offending spec nor the reason.

---

### 17. A single-generation fixture could not observe a two-generation property

**`box-shape-openings`, section 3.** The section existed to close a leak the section-1 supervisor
found by reading a spec claim against `lib/config.sh` rather than trusting the code that was supposed
to justify it: `known_hosts` had no `else` branch, so a box that once declared `ssh_agent="yes"` and
later stopped kept the host's entire `~/.ssh/known_hosts` inside a directory mounted read-only into
every later start, while `hackinabox shape` printed `SSH agent forwarded: no`.

**`test/config.bats:299`** — *"generate: known_hosts is NOT written when ssh_agent is not declared"* —
asserts exactly the right property and has passed since it was written. It calls `write_shape` and
`generate` **once**, on a clean scratch home, with no `ssh_agent` line at all. The bug lived in the
transition from a box that *had* declared forwarding to one that no longer does — a second generation
after a first — and a box that never declared it in the first place never enters that state on any
generation, buggy or fixed. The fixture cannot reach the branch it is nominally about.

Its `gitconfig` counterpart — the next conditional write in the same function, right after
`known_hosts` (`lib/config.sh:355–361` for `known_hosts`, `:376–379` for `gitconfig`) — never had this
problem, and the reason is visible in the test file, not the source: **`test/config.bats:446`**,
*"generate: a stale gitconfig from an earlier start is removed
once the host file is gone"*, generates **twice** — once with `$HOME/.gitconfig` present, then again
after removing it — and asserts absence only after the second call. `gitconfig`'s `else` branch
(`rm -f -- "$gitconfig_path"`) was written and pinned together from the start; `known_hosts`'s `if`
was written alone, and the single-generation fixture next to it read as coverage for a property it
could not observe. Put the two counterparts side by side and the diagnosis is the generation count, not
the assertion text — both tests assert the right thing in English; only one of them generates twice.

This is **existing shape 3** (an assertion that cannot fail), not a new one — added to its instance
list above. It is the same mechanism as instance 16 (a test that asserts a real property against a
fixture that cannot enter the state the property is about) applied to a different kind of scope: 16's
fixture was scoped too narrowly in *breadth* (a `-maxdepth` that excluded the nested case); this one is
scoped too narrowly in *time* (one generation, when the property needs two). Both are the same
underlying failure — the fixture was drawn to a shape that happens to make the assertion pass
regardless of the code under test.

**A companion finding, from the same section: three separate instruments agreed with the hypothesis
before the fix landed, each for a reason that had nothing to do with the code being right.**

1. The Architect's first repro of the bug "confirmed" it while `hib_shape_validate_name` was unsourced
   in the probe script and silently no-opped the box-name check — the probe never validated anything,
   and its agreement with the hypothesis proved nothing about `known_hosts` at all.
2. An early `grep` written to confirm the `else` branch was present or absent used the single-quoted
   pattern `rm -f -- "$known_hosts_path"` — no shell expansion happened at all. The `$` inside it was
   read as a regex end-of-line anchor rather than a literal dollar sign, making the pattern unmatchable
   against any file. It returned `0` before the fix **and** `0` after — agreement with "the branch is
   missing" in both states, because the check could not match its own pattern in either.
3. `test/config.bats:299` itself, for the reason above.

(Item 2's first write-up got its own mechanism wrong — asserted a shell-expansion explanation
without testing it. A reviewer noticed the prose said "double-quoted" while the transcribed command
showed single quotes and flagged the mismatch; the Architect then ran the pattern against a minimal
fixture and found the true mechanism above. Two separate acts, not one: noticing evidence disagrees
with its own description is a reading act available to anyone, and it is what caught this — the test
run confirmed it. A plausible-but-untested account of a broken instrument is itself an instance of the
thing this companion finding is about.)

None of these three failed loudly. Each returned an answer that matched what was expected, and an
answer that matches what is expected is exactly the one nobody re-checks. **The rule this generates:
the forcing apparatus needs its own control, distinct from the property it is trying to force.**
Without one, "the check agrees with my hypothesis" and "the check is broken in a way that always
agrees" are indistinguishable from inside the run that produced them. The control that actually worked
here: before the second `generate` in both the repro and the landed test, `mcp.json` — a file the
function writes unconditionally, early, on every call — was deleted, then asserted present afterward.
Its reappearance is not evidence about `known_hosts`; it is evidence that the second `generate` ran to
completion rather than aborting before reaching the code the real assertion cares about, which is the
one thing a broken or vacuous check cannot also produce by accident.

**Distinct from shape 6, not an instance of it.** Shape 6 is a measurement that *writes* the state a
later measurement then reads back — order and causation matter: run 5 pollutes, run 6 agrees because
of what run 5 left behind. Nothing here was polluted by an earlier run; each of these three instruments
was broken from its very first execution and would have returned the same answer on a fresh box every
time, because the defect was in the instrument's construction (an unsourced function, an unmatchable
regex, a single-generation fixture), not in state accumulated by using it. That makes all three,
including the two forcing-script defects that never got a name of their own, further instances of
**shape 3** — an assertion that cannot fail — recursively applied to the apparatus built to force the
shipped test, rather than to the shipped test itself. The mixed lesson is that shape 3 is not confined
to the artefact under test; a forcing script is itself a check, and it rots the same way.

**Cost:** contained to the section — the fix that finally landed was correct and forced red before it
was written, so no bad `known_hosts` behaviour ever shipped. What was defective was two rounds of
supporting evidence that agreed with the eventual finding for reasons unrelated to it, either of which
could as easily have agreed with a wrong finding.
**Found by:** the section-1 supervisor, reading the section's claim against `lib/config.sh` itself
rather than against `print_shape` — the oracle both the reviewer and the worker had audited the same
claim against, and which cannot witness the property, since it only prints and never calls
`hib_config_generate` or stats the config directory. The fixture's specific failure — the two
counterparts side by side, one generation against two — was named by the Architect while briefing the
`3.1–3.5` block, from reading the two tests rather than running either.
**Fix:** a new two-generation test (`test/config.bats:340`, mirroring the `gitconfig` pattern) with the
`mcp.json` delete-then-reassert control, forced red against the unfixed code and quoted in the DEVLOG
before the `else` branch was written; `:299` kept as the genuine single-generation case rather than
merged or deleted, since it still pins "never declared" as a distinct history from "declared, then
undeclared."

---

### 18. A parked note read as current state, three commits after it was closed

**Session start, 2026-08-23, no change in flight.** Asked where things stood, the Architect listed the
follow-ups parked in the last change's `## NEXT` — first among them a contradiction between
`box-shape/spec.md` saying *"All three opening types"* and `session-git-access/spec.md` requiring the
git credential opening be listed among a box's openings, a fourth. It was reported as the obvious next
change, the Product Owner agreed, and the proposal was one step from being written.

The contradiction no longer existed. `box-shape-openings` had already fixed it: `grep -rn "three"
openspec/specs/` returns nothing, `box-shape/spec.md:90–99` lists six opening categories including
*"the copy of the host's git identity"*, and the enumeration scenario at `:116–122` names the git
identity opening explicitly. The whole Purpose had been rewritten around it.

**The mechanism is the archive's sort order.** The `NEXT` came from
`archive/2026-08-23-spec-purposes/DEVLOG.md`, selected as the newest by `ls | tail -1` — which returns
the alphabetically last name, not the chronologically last change. Both archived on the same day, so
the date prefix cannot separate them; `box-shape-openings` sorts *earlier* by name and landed *later*
by six commits (`5ed1a0c` vs `af43f7f`, positions 6 and 22 in `git log main`). The one change whose
`NEXT` was read was the one whose open items the *next* change had already closed.

**What makes this a near miss rather than a filing error:** a `NEXT` is written by the only role that
can see the whole section, at the moment it has the most context, and it is therefore the most
citable artefact this project produces. Nothing updates it. When the item it parks is closed by a
later change, the note does not change — it is append-only by design and archived besides — so it goes
on reading exactly as it did when true. Every property that makes it good evidence at the time of
writing is preserved verbatim after it stops being evidence at all. This is entry 12's lesson
(**a measurement gets cited, not reviewed**) with the decay running on the *world* rather than on the
instrument: the record was accurate when written and no one had to be careless for it to become false.

**Cost:** none that landed. The proposal was never written. Had it been, the loop would have
absorbed it cleanly: the specs would have validated, and a worker briefed to fix a contradiction that
does not exist would have found nothing to change — but only after a `propose` round, since neither
the reviewer nor the supervisor is ever spawned before an implementation block exists.
**Found by:** the "verify every factual claim against the source" rule in the brief checklist,
applied one step early — the specs were read *before* the proposal rather than while writing it. The
rule had been added to `CLAUDE.md` in `6724ba8`, three commits before this session, for defects in
briefs. Its first catch was a claim that never reached a brief.
**Fix:** none available in code — no gate reads a `NEXT`, and one that tried would be entry 12's
"gate claiming otherwise" all over again. What is available is the reading order, recorded as shape 9
below: a parked note states that something *was* open, and the source states whether it *is*.

---

### 19. An idiom that asserted nothing, 21 times, and one test that demanded a spec violation

**Found during `shape-adopt` section 1, 2026-08-23/24.** A worker reworking a block noticed that
`! log_has "x"` — the suite's idiom for "this string is absent from the docker log" — cannot fail a
test. A command negated with a leading `!` is on POSIX's `errexit` exemption list, alongside
`if`/`while` conditions and non-final `&&`/`||` elements, so neither `set -e` nor bats' `ERR` trap
sees the failure.

**The boundary is narrower than it first looks, and getting it wrong is half this entry.** The
exemption stops errexit *aborting*; it does not change the fact that a bats test's result is the exit
status of its **last** command. A bare negation that ends its test still fails it. Only one with
something after it is silent. Measured across the three suites: **21 hollow, 27 that happened to sit
last** — not 48. Whether an assertion asserted anything depended on whether someone later appended a
line below it.

**The defect it was hiding.** `test/box.bats` carried *"rebuild never names the `$HOME` volume at all,
so it cannot be removed"*. `box-state` requires session state, history and caches to **survive** a
rebuild — which means the volume is re-attached, which means rebuild must name it (`lib/box.sh:209`,
`-v "$volume:$home_container"`). The test asserted the opposite of the requirement it sat beside. It
was one of the 21, so it never ran, and nothing ever said so. **Had it been enforceable it would have
driven the code into violating the requirement** — a hollow assertion is not merely absent coverage;
it can encode a wrong demand that only stays harmless because it is inert. Rewritten to pin
no-removal *and* re-attachment, the positive half the original omitted.

**The fix produced two further instances, both in the fixing pass** — the pattern this file already
records seven times over:

- The first mechanical conversion inserted the helper with a `perl` replacement string containing
  `$1`, which perl expanded to the **capture group** rather than leaving it as the shell positional.
  The generated helper read `log_lacks() { ! grep -qF -- "log_has() {…}" ""; }` — grepping for the
  text of a function definition inside an empty filename, never matching, therefore **always
  returning 0**. All 48 converted assertions passed unconditionally, the suite went green, and the
  conclusion "all fixed, nothing broke" was one step away. Caught only by forcing a converted
  assertion in situ against a string the same test asserted was present.
- The universal claim *"a bare negation can never fail a test"* was verified with a control — `! true`
  in a test passes, a plain `[ 1 -eq 2 ]` aborts — and then **generalised past what that control
  covered**. The fixture happened to place a command after the negation, so it exercised only the
  non-final case. The claim was stated as universal and propagated into a commit message, a DEVLOG
  post and a report to the Product Owner before anything checked it.

**Cost:** none shipped. The rebuild test was wrong rather than the rebuild code, and the two
fix-round defects were caught inside the same session.
**Found by:** a worker reading the idiom while reworking an unrelated block; then, for the broken
helper, forcing a converted assertion rather than trusting a green suite; then, for the
overgeneralisation, `test/negation.bats` **failing its own third assertion** — the guard had been
written to expect the universal claim, and the apparatus disagreed with the author and was right.
**Fix:** the negation moved inside a helper (`log_lacks() { ! grep -qF -- "$1" "$docker_log"; }`), so
every call site is a plain command errexit can see, at all 48 sites rather than only the 21 — "it
happens to be the last line" is not a property anyone should have to preserve while editing a test.
`test/negation.bats` pins the whole thing by running bats on a fixture and reading the result, since
"does this abort a test" cannot be observed from inside the test it aborts: the helper failing, the
helper not false-alarming, both boundary cases, a control that ordinary assertions do fail, the shape
of every `log_lacks` definition, and that no bare idiom returns.

---

## What actually catches these

Ranked by what has worked here, not by what sounds rigorous:

- **Forcing the failure.** Revert the fix, plant the broken file, shadow the binary, strip the marker,
  mutate the implementation one clause at a time — then watch the check go red. Four instances were
  caught this way and no other. Instance 16 sharpens what counts: the mutation has to be one nobody
  has run before, and if it reddens *nothing*, that property is unasserted however many tests are
  green. Re-running a passing negative test is not a forcing; it demonstrates that a passing test
  passes.
- **Reading across blocks.** The supervisor sees what a diff-local review structurally cannot: a gate
  green over almost nothing, a guard correct on a fresh box and wrong on an existing one.
- **Asking what a green result actually covered**, rather than whether it was green. The exit code is
  honest; the question is what it ran over.
- **A question from outside the loop.** One instance came from the Product Owner asking which runtime
  was meant. Roles deep in a change share its assumptions.

And what has *not* worked: reading the code carefully. Every instance here was read carefully, often
by three people, and passed.
