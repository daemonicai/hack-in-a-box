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

Six distinct mechanisms so far. Recognising the shape is faster than rediscovering the instance.

1. **Scoped to nothing.** The check runs, passes, and covers almost none of the material — because
   its scope was derived from what existed when it was written. Instances 1, 7.
2. **Unreachable cleanup.** A trap or handler that is present, correctly written, and never executes
   on the path it exists for. Instances 3, 4, 6.
3. **An assertion that cannot fail.** The test passes against both the bug and the fix. Instances 5,
   10, 11.
4. **The wrong runtime.** The check exercises a shell, shell version, or environment that production
   never uses. Instance 7, 12.
5. **A failure the language swallows.** The command fails, the status is discarded by the construct
   around it, and the caller proceeds as if it succeeded. Instance 8.
6. **The measurement changed the state it was measuring.** Answering the prompt wrote the key that
   suppresses it into the box's own `$HOME`, so every later run agreed with the run that answered it
   for a reason that run had created. Instance 12.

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

Six fixes in this project introduced the next blocker — counting only ones whose introduced defect
actually landed, not the two §9 drafts a reviewer caught before they landed: instances 4 and 6; a
temp-file sweep added to tidy a cosmetic leftover that could delete a concurrent run's in-flight file;
and three from §9's own remediation work — the spec fix's "after a first session has run" predicate
(`435952d`), the flag-citation range widened past its target (`e31bed7`), and the S1 retraction's
README claim (also `e31bed7`), each caught downstream by the supervisor. **Fix rounds are not safer
than the code they repair; they are less reviewed.** Twice the correct answer turned out to be
deleting the mechanism rather than repairing it — both times it was solving a problem nobody had.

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

## What actually catches these

Ranked by what has worked here, not by what sounds rigorous:

- **Forcing the failure.** Revert the fix, plant the broken file, shadow the binary, strip the marker —
  then watch the check go red. Three instances were caught this way and no other.
- **Reading across blocks.** The supervisor sees what a diff-local review structurally cannot: a gate
  green over almost nothing, a guard correct on a fresh box and wrong on an existing one.
- **Asking what a green result actually covered**, rather than whether it was green. The exit code is
  honest; the question is what it ran over.
- **A question from outside the loop.** One instance came from the Product Owner asking which runtime
  was meant. Roles deep in a change share its assumptions.

And what has *not* worked: reading the code carefully. Every instance here was read carefully, often
by three people, and passed.
