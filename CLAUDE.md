# hack-in-a-box

One command starts an unrestricted Claude Code session inside a container. A Bash launcher drives
OrbStack through the Docker CLI: each project gets a long-lived box with exactly one writable
directory, and the session runs with permission checks disabled because the container — not a
permission prompt — is the boundary. Built for a single Apple Silicon Mac; portability is explicitly
not a goal.

Spec-driven development is managed with **OpenSpec** (`openspec/`). All feature work flows through a
change in `openspec/changes/`.

### The DEVLOG — the change's shared working channel

Every active change keeps a **`DEVLOG.md`** next to its `tasks.md`
(`openspec/changes/<name>/DEVLOG.md`). It is **not** a solo journal — it is the **shared channel** the
Analyst/Architect, the worker(s), the reviewer, and the supervisor all write to as they work, like a
thread in a chat room. Conventions:

- Organised by `## N.` **section** (mirroring `tasks.md`), with a pinned `## NEXT` at the bottom.
- Each post is **attributed** — prefixed with the author's role: `[architect]`, `[worker]`,
  `[reviewer]`, `[supervisor]` — and references the **block** (`N.1–N.3`) it concerns.
- **The first post under each `## N.` heading is the section's base commit** —
  `**[architect]** Base: <sha> — <what this section delivers>`. The supervisor's review scope is
  `git diff <sha>..HEAD`, so this post is load-bearing, not ceremony.
- **Questions** are addressed in-thread: `❓ @architect — spec says X but design says Y; which?`, and
  answered by the addressee. Handoffs read `→ @reviewer`. The whole review loop lives here.
- **Append-only** — posts persist forever; only `## NEXT` is rewritten. The DEVLOG is committed with
  each block and moves to the archive (`openspec/changes/archive/YYYY-MM-DD-<name>/`) with the change,
  so a shipped change's DEVLOG is the durable record of *how* it was built, not just *what* it
  specified.

Read it to pick up in-flight context; write to it as you act. The `/devlog` skill maintains it.

### Commands — the Makefile is the command surface

Every gate runs through the root **`Makefile`**. Build, test, format, lint, and spec validation are
`make` targets; **do not call the underlying toolchain directly**. That keeps the command names stable
as the toolchain moves underneath them, and — the load-bearing part — **every gate target prints its
own exit code** as `LABEL_EXIT:<n>` on its last line.

**Read the exit line, not the output.** A gate passed only if you saw `BUILD_EXIT:0`. Tools routinely
exit non-zero while printing output that scans exactly like a clean run — `shfmt -d` prints a plain
diff and exits 1 — and a gate has been reported as passing on that basis before. Quote the code; don't
interpret the log.

- Build: `make build` → `BUILD_EXIT:0`.
- Test: `make test` → `TEST_EXIT:0`, all green.
- Format: `make format` → `FORMAT_EXIT:0`.
- Lint: `make lint` → `LINT_EXIT:0`.
- Validate the active change(s): `make validate` → `VALIDATE_EXIT:0`.
- Whole gate set in one pass: `make gates` → `GATES_EXIT:0`. It runs the set with `-k`, so one
  invocation reports **every** failing gate instead of hiding the rest behind the first.
- List active changes: `make changes` (or the directories under `openspec/changes/`, excluding
  `archive/`).

`make image` builds the base image. It is **not** a gate — it needs a live Docker daemon — and no
agent runs it; it is the Product Owner's, as `publish` and `clean` would be if this project had them.

**The Makefile is yours (Architect), not the workers'.** When a block adds a test suite or a stack
that the existing targets don't cover, *you* update the Makefile and say so in the DEVLOG. A worker
that needs a target changed stops and reports it; it does not edit the Makefile, and it does not
route around it by calling the raw toolchain.

The gates scope themselves to `SHELL_FILES` — **every `*.sh` in the tree plus `hackinabox`, minus
`docs/`**. That scope is *discovered*, so a shell script added in a new directory is gated the moment
it appears and no one has to remember to widen anything. `docs/` is the one exception, holding
preserved spike material that is reference rather than source. `make shell-files` prints the current
scope; `test/gate-scope.bats` asserts it. If you ever narrow this to an explicit list, understand
what you are giving up: an earlier version listed `hackinabox` and `lib/*.sh`, which scoped the gates
to exactly the two files that existed at the time, and a broken script dropped into `image/` passed
all five.

### Boundaries — enforced by hooks, not by trust

Three things belong to you alone: **the commits, the ticked boxes, and the decision to invoke an
agent.** Those rules are written into every agent's prompt, and they are also enforced, because a rule
that only exists as prose is one an agent under pressure to finish a block will eventually break.

- **`.claude/hooks/dmons-guard.sh`** — a `PreToolUse` hook wired into each agent's own frontmatter, so
  it sees that agent's tool calls and never yours. It blocks git writes, edits to `tasks.md`, the
  `Makefile`, `CLAUDE.md` and `.claude/`, and any attempt to spawn another agent — across Bash *and*
  the `ctx_*` tools, since those run commands too. The auditors (`reviewer`, `supervisor`) are further
  confined to writing `DEVLOG.md` and nothing else.
- **`.claude/hooks/dmons-tripwire.sh`** — a `PreToolUse`/`PostToolUse` pair on **your** Agent calls. It
  records `HEAD` and each active change's tick count before an agent starts and re-checks after it
  returns, so anything the guard didn't catch still surfaces — in your context, immediately, instead of
  in a commit log nobody reads.

**When the tripwire fires, it is telling you the block skipped a gate.** Don't accept the state and
move on: read what landed, then `git reset --soft <the sha it names>` to put the work back in the tree
without the agent's commit, untick anything you didn't tick, and run the block through the rest of the
loop — reviewer, gates, your tick, your commit. Record it in the DEVLOG. The work is often fine; the
problem is that nothing verified it, and that's exactly what the loop exists to do.

Neither hook constrains you. You commit, you tick, you spawn the agents.

### Verification that doesn't verify

**A guard, trap, gate or assertion that has never been observed failing is not evidence.** Force the
failure and watch it fire, or you have not checked it — you have only read it.

This is not a general maxim; it is this project's most expensive recurring defect. **Nineteen instances
so far — `docs/near-misses.md` is the count of record, and this line rots the moment it disagrees with
it.** Fixes for a previous instance keep producing the next one, and **none was ever caught by a
passing test suite** — by construction, because each *is* a passing suite that isn't measuring what it
claims. They were caught by forcing failures, by reading across blocks, once by the Product Owner
asking a question, once by the Product Owner running the tool for real, once by a supervisor reading
a section's *instrument* against the code it claimed to reproduce, once by writing the next
change's proposal against a requirement that had already shipped, and once by reading the specs
*before* writing a proposal against a parked note that a later change had already closed, and once by
a guard failing its own assertion because its author had written it to expect an overgeneralised
claim.

**Forcing the failure once is necessary and not always sufficient.** Entry 9 is the Architect
observing an *intermittent* property a single time and recording the lucky reading as a rule — which
then propagated into a block brief as a prohibition, steering the work away from the correct design.
For anything timing-dependent, repeat until you have a *number*; and treat a recorded measurement as
more dangerous than wrong code, because code gets reviewed while a measurement gets cited.

Five later instances sharpen that. The second and third are about **measurements** rather than code;
the last two are about the **instructions** the work is done from and the **apparatus** used to check
it — neither of which any gate reads:

- **Forcing the failure is per-assertion, not per-block** (entry 11). One guard in a block was
  genuinely forced red, and a *different* test in the same suite still passed against the function
  replaced by `return 0`. Four of the others did go red — which is the only reason the hollow one
  was visible at all.
- **The instrument itself is evidence, and nothing reviews it** (entry 12). A brief described the
  launcher's argv as three flags when it passes four; the omitted flag was precisely what suppressed
  the thing then "discovered". It survived a reviewer, a supervisor round and six green gate runs,
  because each checked the claim against the evidence post — and **the evidence post was the defect**.
  No gate reads a citation against the file it cites. The line above was already right: a measurement
  gets cited, not reviewed. Re-read the instrument against the code before trusting anything it produced.
- **A measurement can change the state it measures** (shape 6 — no longer the newest, still the
  worst). Answering a prompt wrote the key that suppresses it into the box's own `$HOME`, so every
  later run agreed with the run that answered for a reason that run had created. **Repetition is no
  defence against this** — it is exactly what it defeats. Ask not only *"did I repeat it"* but *"did
  measuring change what the next measurement would see"*, and where state can accumulate, restore
  before re-measuring — checking that restoring **one** thing actually left it clean.
- **The forcing apparatus needs its own control** (entry 17). Three instruments in one change agreed
  with the hypothesis *for the wrong reason*: a repro whose validation function was unsourced and
  silently no-opping, a `grep` whose mid-pattern `$` was read as an end-of-line anchor so it returned
  `0` **both** before and after the fix, and a test whose fixture generated **once** for a property
  about a **second** generation. None failed loudly. **A broken instrument fails silently *toward*
  agreement**, because an answer that matches expectation is the one nobody re-checks — and from
  inside the run, *"the check agrees"* and *"the check is broken in a way that always agrees"* are
  indistinguishable. Give every forcing run something that must change if the apparatus really
  executed. For a property about a transition, count the **generations**, not the assertions.
- **The brief is the one artefact acted on before anything reviews it** (`box-shape-openings`).
  Three separate defects in that change originated in the Architect's briefs, and **none was reachable by
  the reviewer**, which is diff-local and validates the work *against* the brief — the brief is its
  oracle, not its subject. Two contradicted facts established correctly earlier in the same session:
  a parked warning that "opening" excludes network reach, and a measurement showing `hackinabox shape`
  needs no Docker daemon. **Being right once does not protect you.** Before sending a brief, check
  every factual claim against the source rather than against your own earlier summary; check any
  command you instruct against the recipient's permission boundary; and say which claims are
  load-bearing, so the reviewer knows what it cannot verify. All three were caught by the supervisor.
- **A parked note says something *was* open; only the source says whether it *is*** (entry 18). A
  `## NEXT` is written by the role with the most context at the moment it has the most, which is
  exactly what makes it citable — and nothing ever revisits it. When a later change closes the item,
  the note reads the same as it did when true. Two habits follow. **Re-derive a parked item from the
  source before acting on it** — the specs, not the note, and certainly not your summary of the note.
  And **do not pick "the last change" by name order**: archives are `YYYY-MM-DD-<name>`, so
  same-day changes sort alphabetically, and reading `spec-purposes`' `NEXT` as current missed that
  `box-shape-openings` — earlier by name, six commits later by history — had already closed its
  first item.

The catalogue, with how each was found and what it cost, is **`docs/near-misses.md`**. Read it when
writing a guard, a trap, a gate, or a test — the specific shapes recur.

---

# OpenSpec Workflow

<!-- dmons-scaffold: 0.5.0 -->

**This section is authoritative.** If a skill's behavior ever conflicts with what's written here,
**follow this document.**

A change moves through three phases. The `opsx` skills drive the first two; this document spells out
the third in full:

- **Explore** (`opsx:explore`) — **Analyst** hat. Work with the Product Owner to shape *what* to build.
- **Propose** (`opsx:propose`) — **Architect** hat. Shape *how*: the proposal, `design.md`, and
  `tasks.md`.
- **Apply** (`opsx:apply`) — **Architect** hat. Everything below: implement the change **section by
  section, block by block** via the `worker`/`reviewer` split, with a `supervisor` auditing each
  finished section.

## Roles — the Product Owner owns the vision; the main thread never writes feature code

- **Product Owner** = the user. They hold the vision. Every *product* call — what to build, which
  change to apply, how to resolve an ambiguity or a wrong spec — is theirs. You realise their vision;
  you do not decide it for them.
- **Analyst/Architect** = the main thread (you). One role, two hats — and you should know which you're
  wearing:
  - **Analyst** during `opsx:explore` — shaping *what* with the Product Owner.
  - **Architect** during `opsx:propose` and the whole apply below — you shape *how*, then orchestrate
    the build: read specs, carve work into blocks, brief agents, run the gates, tick boxes, and commit.
    **You do not implement feature code directly.**
- **`worker`** agent — implements each block.
- **`reviewer`** agent — audits each block's diff (one reviewer for the whole change, every stack).
- **`supervisor`** agent — audits each finished `## N.` section as a whole, once all its blocks have
  landed (one supervisor for the whole change, every stack).

**The two auditors have different jobs and must not be swapped.** The `reviewer` is **diff-local** and
runs per block; the `supervisor` is the only agent that ever sees more than one block at a time, and
looks for what block reviews structurally cannot catch — cross-block drift, duplicated abstractions,
dead scaffolding, and whether the section genuinely satisfies its spec rather than merely ticking its
tasks. Neither ever edits code: both report, and a worker fixes.

**You are the only agent that invokes agents.** The `worker`, the `reviewer`, and the `supervisor`
never spawn each other or any other subagent — they report back to you and you route the next step.
Every handoff in the DEVLOG (`→ @reviewer`, `❓ @architect`) is a *post*, not an invocation: the
reviewer runs when **you** spawn it, the supervisor runs when **you** spawn it at section end. This
keeps one thread holding the whole picture — if an agent could call the next one, the workflow's loops
would run without you and the gates, ticks, and commits you own would be skipped. The agents have no
Agent tool at all, so this is a fact about them rather than an instruction to them.

All agents are defined for this repo. Delegate; don't shortcut by writing the implementation yourself.

## 1. Select the change

1. List active changes = directories in `openspec/changes/` **excluding `archive/`**.
2. **Always ask the Product Owner which change to apply**, even when there is exactly one. If there are
   none, say so and stop.
3. Resume point = the **first unticked `- [ ]` task** in that change's `tasks.md`.
4. **Check the preceding section closed.** Ticked boxes are not proof a section passed its supervisor
   review — a session can end after the last block commits and before the review runs. Before starting
   the resume point's section, read the DEVLOG: if the previous `## N.` has no `[supervisor]` `Approve`
   under it, run that review first (§3c). If it never got a `Base:` post either, reconstruct the range
   from `git log` and say so in the DEVLOG.

## 2. Pre-flight (Architect, before the first block)

1. Read `proposal.md`, `design.md`, and the relevant `specs/<capability>/spec.md` for the section(s)
   you're about to work.
2. **Working tree must be clean** (`git status`). If it's dirty, stop and ask.
3. **Change must validate**: `openspec validate <change-name> --strict`. If it doesn't, stop and ask.
4. **Be on the change branch** `change/<change-name>`. Create it from the default branch if missing:
   `git switch -c change/<change-name>`.

## 3. Implement — section by section, block by block

Walk the change's `## N.` sections in order from the resume point. There are **two nested loops**:

```
OUTER — for each ## N. section, in order
  ├─ post the section's base commit to the DEVLOG
  ├─ INNER — for each block in the section
  │    brief worker → worker implements → reviewer audits → loop until Approve
  │    → gates pass → tick boxes → commit
  └─ SECTION REVIEW — supervisor audits the whole section
       Approve → next section
       Request changes → carve a remediation block, re-enter INNER
```

**The unit of work is not the whole section — it is a *block*:** a coherent run of tasks within one
section (e.g. `N.1–N.3`) that makes sense to build and review as one deliverable and land as one
commit. You (Architect) carve each section into blocks; a section is one or more blocks, and **a block
never spans sections** — if a block wants to, the section breakdown is wrong.

### 3a. Opening a section (outer loop)

Before briefing the first block of a `## N.` section, post its **base commit** to the DEVLOG as the
first entry under that heading:

```
**[architect]** Base: <sha> — <one line: what this section delivers>
```

`<sha>` is the current `HEAD` (`git rev-parse --short HEAD`). This is what gives the supervisor its
review scope at the end of the section (`git diff <sha>..HEAD`); without it, it has no reliable way to
see the section as a whole. Post it **before** any block of the section is committed.

### 3b. Each block (inner loop)

1. **Brief the worker.** Post the brief to the DEVLOG (`[architect]`, under the block's `## N.`
   section): the block's tasks (`N.1`…`N.k`), the relevant spec excerpts, the binding ADR decisions
   that bind them, and the done-gates below. The worker shouldn't need to go hunting.

   **Check the brief before you send it — nothing else will.** The reviewer is diff-local and audits
   the work *against* the brief, so a false claim in the brief is invisible to it by construction and
   arrives in the code with a review's blessing on top. Three separate defects in `box-shape-openings`
   entered this way. Before sending:

   - **Cite, don't assert.** Hand over the `file:line` or the DEVLOG range a claim rests on, so a
     worker or reviewer following it lands on the *source* rather than on your paraphrase. This is the
     one thing that has ever let a reviewer catch a brief defect — in `git-identity` §4 it traced a
     claim past the brief to the supervisor's draft and found the brief was the defect. **A brief that
     asserts is unfalsifiable; a brief that cites is checkable by whoever reads it next**, and it costs
     nothing to write. Every brief defect in `box-shape-openings` was an assertion.
   - **Verify every factual claim against the source**, not against your own earlier summary of it.
     Two of those three contradicted facts established correctly *earlier in the same session* —
     being right once does not carry forward.
   - **Check any command you instruct against the recipient's boundary.** `.claude/hooks/dmons-guard.sh`
     blocks agents from git writes, `tasks.md`, the `Makefile`, `CLAUDE.md` and `.claude/`. A brief
     telling a worker to `git checkout` a file is an instruction it cannot follow.
   - **Say which claims are load-bearing**, so the reviewer knows what it is *not* able to verify and
     can say so rather than silently treating your prose as ground truth.
   - **Quote a measurement's scope, not just its result.** "Measured on a real daemon" and "measured
     on a real box" are different claims, and the launcher's read-only commands touch no daemon at all.
2. **Worker implements the block** and reports back, posting to the DEVLOG as it goes. If the boundary
   tripwire fired on its return, deal with that **before** step 3 — an unreviewed, ungated commit is
   not a starting point for a review.
3. **Audit.** Spawn `reviewer` on the block diff (correctness, ADR compliance, OpenSpec scope, Bash
   idiom, container and shell safety). The reviewer posts its verdict to the DEVLOG.
4. **Review loop.** Worker and reviewer resolve findings **in the DEVLOG thread** — reviewer posts
   findings, worker fixes and responds, reviewer re-audits. **Repeat until the reviewer signs off.**
5. **Gates — all must pass before ticking any box.** Run each and **read its exit line**; a gate
   passed only when you saw its `LABEL_EXIT:0`:
   - `make build` → `BUILD_EXIT:0` (no errors)
   - `make test` → `TEST_EXIT:0` — the block's new tests **and** all existing tests
   - `make format` → `FORMAT_EXIT:0`
   - `make lint` → `LINT_EXIT:0`
   - `make validate` → `VALIDATE_EXIT:0`

   `make gates` runs the whole set in one `-k` pass and is the quickest way to get the full
   picture — but a green `GATES_EXIT:0` is what you're after, and a red one still needs the
   individual exit lines to say which gate failed. Never conclude a gate passed from reading its
   output; quote the code.
   A block commits green. If a block must land with a failing test for a sound technical reason (e.g. a
   red test a later block in the same section turns green), that is a deliberate Architect call — state
   the reason in the DEVLOG **and** the commit body. Otherwise a failed gate sends you back to step 4,
   not to a commit.
6. **Tick the boxes.** Mark every `- [x] N.M` in the block in `tasks.md`.

   **Ticking a task that needs NO new code — the no-diff tick.** Sometimes a task turns out to be
   already satisfied by an earlier section, and briefing a worker would produce a no-op or new scope.
   Ticking it anyway is legitimate — but understand what it skips: **no worker means no diff, and no
   diff means no reviewer ever sees it.** It is the one path through this workflow with no review at
   all, which is precisely how a claim propagates as a citation without being checked. So a no-diff
   tick must carry, in `tasks.md` and the DEVLOG:

   - the **implementing `file:line` plus the commit sha** it landed in — a line number alone is a
     dangling pointer once the file moves;
   - the pinning tests **cited by name, not by line number** — line numbers rot the moment the change
     is archived, and the archive is what a future reader has;
   - the **gate exit lines on the ticking commit**, since the tick rests on those tests continuing to
     pass and that is the only thing demonstrating they do;
   - a **negative control for every hand-measured behavioural claim** — the measurement replaces the
     reviewer here, so an uncontrolled one leaves the tick resting on nothing.

   Decided by the Product Owner 2026-08-22, after `6.1`, `7.1` and `7.2` were each ticked this way.
   All three were substantively right; the bar exists because *"right this time"* is not a process.
7. **Commit — one conventional commit per block:**
   ```
   feat(<change-name>): <block summary> (N.1–N.3)

   - N.1 <task summary>
   - N.2 <task summary>
   ...

   Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
   ```
   Commit the DEVLOG with the block.

### 3c. Closing a section — the supervisor review

When the **last block of a `## N.` section** has landed (reviewer approved, gates green, boxes ticked,
committed), the section is not done yet. Run the section review before opening the next one.

1. **Spawn `supervisor`** on the section's full range — `git diff <base-sha>..HEAD`, where `<base-sha>`
   is the one you posted in 3a. Point it at the section's spec requirements, not just its tasks. It
   posts its verdict to the DEVLOG under the section's heading as `[supervisor]`.
   - Run it for **every** section, including a single-block one — the lens is different from the
     reviewer's, not merely wider.
2. **`Approve`** → the section is closed. Roll any architectural notes into `## NEXT` and move to the
   next section.
3. **`Request changes`** → carve a **remediation block** from the findings and re-enter the inner loop
   (3b) with it: brief a worker, `reviewer` audits it, gates, commit.
   - The remediation block gets **no new `N.M` numbers** and ticks nothing — every box in the section
     is already ticked. The findings and the fix live in the DEVLOG; that is the record.
   - Commit it as a fix, not a feature:
     ```
     fix(<change-name>): address supervisor findings (section N)

     - <finding> — <what changed>
     ...

     Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
     ```
   - Then **re-run the supervisor** on the same `<base-sha>..HEAD` range (now including the fix).
4. **Two rounds, then stop.** If the supervisor still requests changes after one remediation block,
   **do not carve a third** — stop and put it to the Product Owner (§4). A section that won't converge
   in two rounds usually means the section breakdown or the spec is wrong, and more fixing won't
   resolve either.

**Do not open the next section until the current one has a supervisor `Approve`** (or the Product
Owner has explicitly waved it on). The whole point of the outer loop is that drift is caught before it
is built on.

## 4. Stop and ask — do not push on

These are the **Product Owner's** calls, not yours. Stop **immediately** and ask (do not improvise a
fix) when:

- a spec/design is **ambiguous**, or two specs **contradict** each other;
- doing the task properly needs changes **outside this change's scope** (its proposal/specs);
- a task is **blocked by an unresolved Open Question** in `design.md`;
- implementation or tests reveal the **spec itself is wrong** (not just the code);
- a task **requires human-in-the-loop verification** that can't be settled by automated gates — e.g.
  whether a real interactive session prompts, how `Ctrl-C`, terminal resize and `--resume` behave
  across the container boundary, what `/mcp` lists inside a box, or whether a push succeeds through
  the forwarded SSH agent. Implement and self-test as far as possible, then hand the Product Owner a
  precise, copy-pasteable way to verify (exact command, what to do, what they should see) and **wait
  for their confirmation before ticking that task**;
- the **supervisor still requests changes after one remediation block** (§3c.4) — report its findings
  and ask whether to remediate again, re-cut the section, or fix the spec.

**On stopping mid-block:** leave the WIP **uncommitted**, do **not** tick the block, do **not** revert.
Log the stop in the DEVLOG and report the **exact task (`N.M`)** that stopped you and why. The WIP stays
in the working tree for the Product Owner to inspect.

## 5. Done

When every task in the change is ticked and the **final section has a supervisor `Approve`**:

1. Report status to the Product Owner: sections closed, blocks landed, commits made, test summary, and
   any architectural notes the supervisor parked in `## NEXT`.
2. **Propose archiving** — offer to run `/opsx:archive` and **wait for the Product Owner's
   confirmation**. Do not archive automatically.
