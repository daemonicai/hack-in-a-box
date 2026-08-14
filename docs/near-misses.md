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

Four distinct mechanisms so far. Recognising the shape is faster than rediscovering the instance.

1. **Scoped to nothing.** The check runs, passes, and covers almost none of the material — because
   its scope was derived from what existed when it was written. Instances 1, 7.
2. **Unreachable cleanup.** A trap or handler that is present, correctly written, and never executes
   on the path it exists for. Instances 3, 4, 6.
3. **An assertion that cannot fail.** The test passes against both the bug and the fix. Instance 5.
4. **The wrong runtime.** The check exercises a shell, shell version, or environment that production
   never uses. Instance 7.

Two of these — 4 and 6 — were introduced *by the fix for the previous instance*. Fix rounds are not
safer than the code they repair; they are less reviewed.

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
