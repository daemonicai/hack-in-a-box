## Context

ADR-0004 split the box definition across the writable boundary: contents (the `Dockerfile`) inside the
project where a session may edit them, shape (`~/.hackinabox/boxes/<name>.sh`) outside it where a
session cannot. The shape half is a sourced Bash fragment (ADR-0003), so "the launcher reads it" and
"the launcher executes it" are the same sentence — which is why where that file lives is a security
property and not a filing preference.

This change adds a third object: a *proposal*, which lives inside the project and is never sourced.
The whole design rests on keeping that distinction unambiguous in the code, because the proposal sits
in the one directory a session can write, and the launcher runs on the host.

The measurement behind the proposal (host `HEAD` moved by a session commit through a `--tmpfs` mask,
`git checkout -- .` then clobbering the real shape file) is recorded in `proposal.md` and belongs in
ADR-0004's amendment. It is load-bearing here in one specific way: it is the reason adoption is a copy
performed by a human rather than anything the launcher can be talked into doing on its own.

## Goals / Non-Goals

**Goals:**

- A project can carry a versioned, reviewable shape proposal that travels with the repo.
- The proposal is inert by construction, not by rule — nothing in the launcher's start path sources it,
  and the property is demonstrable by forcing rather than by reading the code.
- Adoption is one explicit, confirmed human act, and the file it writes is byte-identical to the
  proposal.
- Drift between the two is visible without ever being able to block a session from starting.

**Non-Goals:**

- Creating a box from a proposal. `adopt` updates the shape of a box that already has one; first
  creation is unchanged and out of scope.
- Validating a proposal's contents. Validation means sourcing, and sourcing a session-writable file on
  the host is the hazard this design exists to avoid. `hackinabox shape <box>` after adopting is the
  check, and by then the human has authorised the file.
- `--tmpfs` masking of anything. It was measured, it works for absence, and it is not used here.
- Any change to how a running box behaves. Mounts are fixed at container creation (ADR-0006).

## Decisions

| # | Decision | Rationale |
|---|---|---|
| 1 | The proposal lives at `<project>/.hackinabox/shape.sh` — a directory, not a bare file at the repo root. | Leaves room for siblings later without a second naming decision, and keeps one obvious place to look. A directory is also what a project would `.gitignore` if it wanted the proposal untracked. |
| 2 | **Adoption copies the proposal verbatim.** No normalising, no rewriting, no header comment injected. | The drift check is a byte comparison. Any transformation at adoption time makes the adopted file differ from the proposal *immediately*, so every subsequent launch would report drift that no adoption could ever clear. A cosmetic touch here silently destroys the feature. |
| 3 | Comparison is `cmp`-style on file contents. The launcher never sources, evaluates, or interprets a proposal. | Sourcing is execution. This is the single security-relevant line in the change. |
| 4 | The launch-time notice reports **that** the files differ and names the adopt command. It never prints the proposal's contents. | The proposal is session-controlled text and the launcher prints to the Product Owner's terminal. Echoing it verbatim is a terminal-escape injection path. The fact of difference is all the launch path needs. |
| 5 | `adopt` **does** show a textual diff, since a human deciding whether to authorise a file must see it — but it is piped through a control-character filter before display. | Same hazard as 4, different balance: here the content is the point. Filtering is what makes showing it safe. |
| 6 | Confirmation is read from the terminal, and a non-interactive invocation **refuses** rather than defaulting either way. | A gate that reads stdin has bitten this project before. Refusing is the only safe default: assuming "no" silently does nothing, and assuming "yes" adopts a session-writable file with no human in the loop. |
| 7 | `adopt` requires the box's adopted shape to already exist, and fails naming the path when it does not. | Holds the scope decision in the code rather than in prose, and keeps "how a box is created" a single story. |
| 8 | The launch-time drift check finds the project directory from the **adopted** shape's writable-directory declaration, not from `$PWD`. | Starting a box still takes only a box name. Reading `$PWD` on the start path would make where you happen to stand change what the launcher reports. |
| 9 | `adopt` joins the reserved subcommand names checked by `hib_shape_validate_name` (`lib/shape.sh:130–137`). | It is a subcommand, so it cannot also be a legal box name. The existing mechanism already covers this; it just needs the new name. |
| 10 | Adopting while the box is running succeeds and says the change takes effect when the box is next created. | Truthful about ADR-0006 rather than pretending, and refusing would be worse: the file is a declaration, and there is nothing unsafe about editing it. |

## Risks / Trade-offs

- **The start path now reads a file a session can write.** Mitigated by decisions 3 and 4 — bytes only,
  contents never rendered — but it is a genuinely new adjacency between session-controlled data and
  host-side code, and it is where a reviewer should look hardest. The requirement that an unreadable
  proposal must not stop a session exists so that this reading can never become a way to deny service
  to the Product Owner.
- **A proposal makes the wrong thing look authoritative.** Someone finding `.hackinabox/shape.sh` in a
  repo will reasonably assume it governs the box, because in every other tool it would. The launcher
  saying so at adoption time helps; the in-box guidance in `image/bootstrap.sh` helps for sessions;
  neither helps a human reading the repo on GitHub. A header comment in the file itself would — and
  decision 2 forbids the launcher from adding one, so it belongs in whatever documents or generates a
  proposal, not in `adopt`.
- **Verbatim copying preserves mistakes exactly.** A proposal with a typo becomes an adopted shape with
  a typo, and the failure surfaces at the next box creation rather than at adoption. This is the
  deliberate cost of not validating; decision 5's diff is the human's opportunity to catch it.
- **Two files that must be compared can drift in whitespace alone** and will report as different, which
  is noisy but honest. Normalising whitespace before comparison would reintroduce decision 2's failure
  in a subtler form.

## Open Questions

- None blocking. If `.hackinabox/` later needs to carry more than one file, decision 1 accommodates it,
  but nothing here assumes it will.
