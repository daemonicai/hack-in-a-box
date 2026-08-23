## Why

A box's shape lives at `~/.hackinabox/boxes/<name>.sh`, outside the project, because a session must
never be able to change its own openings (ADR-0004). That works, but it puts the one file describing
how a project is boxed somewhere the project does not travel with: it is unversioned, invisible in
review, and a fresh clone on another machine has no record of what shape the project expects.

The obvious fix — put the shape file in the repo and mask it from the box — was measured and does not
hold. With the project bind-mounted read-write and `--tmpfs` over the shape file's directory, the mask
does stop reads and direct writes, and root inside the box cannot lift it (`umount` fails without
`CAP_SYS_ADMIN`, which the launcher never grants). But **git is a write path straight through the
mask**: to git inside the box the mask reads as a deletion, the session commits its own replacement,
and because the mount is the host directory the commit lands in the host's `.git`. Measured on a real
daemon: host `HEAD` moved with no host action, `git show HEAD:<shape>` returned the session's version,
and a subsequent `git checkout -- .` on the host replaced the real shape file with it. The host's
`git status` shows the poisoning as ` M` — an ordinary uncommitted edit by the Product Owner.

So the shape file cannot live in the repo *and* govern the box. It can live in the repo and **not**
govern it. That is already how contents work: a session edits the project's `Dockerfile` freely
because editing it changes nothing until a human rebuilds. This change gives shape the same shape.

## What Changes

- A project may carry a **shape proposal** at `<project>/.hackinabox/shape.sh` — versioned,
  reviewable, and travelling with the repo.
- **The launcher never sources the proposal.** A box is governed only by its adopted shape at
  `~/.hackinabox/boxes/<name>.sh`, exactly as today. The proposal is inert, so a session editing it
  is as harmless as a session editing the `Dockerfile`.
- New subcommand **`hackinabox adopt <box>`**, run from inside the project. It shows the difference
  between `./.hackinabox/shape.sh` and the box's adopted shape and, on confirmation, copies the
  proposal over it. Adoption is the human act that authorises the file to be sourced.
- A normal launch **prints a one-line notice when the two differ** and starts the box anyway. The
  proposal never blocks a launch — it is a file the launcher deliberately does not obey.
- The drift check compares **bytes, never behaviour**. The proposal is a session-writable file and
  shape files are sourced Bash (ADR-0003), so sourcing one to compare it would execute
  session-controlled code on the host. This is the sharpest hazard in the change.
- **ADR-0004 is amended, not reversed.** Its split stands — contents in the project, shape outside
  it — and the amendment records that a *proposal* for a shape may sit in the project precisely
  because it is not the shape.
- Out of scope: creating a box for the first time from a proposal. `adopt` updates the shape of a box
  that already exists; box creation is unchanged.
- Not adopted: `--tmpfs` masking. It is sound for making something *absent* from a box, but it cannot
  protect a file that git can reach, and this design removes the need for it.

## Capabilities

### New Capabilities

None. The proposal is a new file with no behaviour of its own; everything it does is expressed as
requirements on the two capabilities below.

### Modified Capabilities

- `box-shape`: a new requirement that a shape proposal carried in the project is inert — never
  sourced, never consulted when creating or starting a box — and that a session editing one changes
  nothing about any box. The existing requirement that the shape declaration lives outside every path
  a session can write is unchanged and still describes the adopted shape.
- `session-launcher`: a new requirement for the `adopt` subcommand — run from the project, shows the
  difference, requires confirmation, writes the adopted shape — and for the drift notice on a normal
  launch.

## Impact

- `hackinabox` — new `adopt` subcommand, its usage line, and the reserved-name list that
  `hib_shape_validate_name` checks (`lib/shape.sh:130–137`), since `adopt` becomes a subcommand and
  therefore an illegal box name.
- `lib/shape.sh` — `hib_shape_file` stays the one place a box name becomes a path; a companion is
  needed for the proposal path, which is derived from the project directory rather than the box name.
- The launch path — a byte comparison against the proposal, and the notice. The project directory it
  looks in comes from the adopted shape's own writable-directory declaration, so launching still takes
  only a box name and gains no dependency on the working directory.
- `image/bootstrap.sh` — the in-box guidance already tells a session it may propose contents changes
  by editing the `Dockerfile`; it should say the same about the shape proposal, including that editing
  it affects nothing until a human adopts it.
- `docs/adrs/ADR-0004-shape-contents-split.md` — amended with the measured reason the in-repo shape
  file was rejected, so the next person to have this idea finds the experiment rather than repeating
  it.
- Tests — the drift comparison and the refusal to source a proposal both need forcing, not assertion.
