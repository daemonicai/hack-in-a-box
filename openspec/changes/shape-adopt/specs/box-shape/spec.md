## ADDED Requirements

### Requirement: A shape proposal carried in the project is inert

A project MAY carry a **shape proposal** — a shape declaration stored inside the project's writable
directory. The launcher SHALL NOT source, execute, or otherwise honour a proposal when creating,
starting, or describing a box. A box SHALL be governed only by its adopted shape, which continues to
live outside every path a session can write.

Because a proposal has no effect until a human adopts it, a session editing one SHALL NOT be treated
as changing its box's shape. This is the same standing the project's image definition has: a session
may propose, and only a human may apply.

A proposal is a session-writable file, and shape declarations are sourced shell fragments. Any
comparison the launcher makes between a proposal and an adopted shape SHALL therefore be made on the
files' contents, and SHALL NOT source, evaluate, or execute either file.

#### Scenario: A proposal does not open anything
- **WHEN** a project's shape proposal declares a read-only mount or an MCP server that the box's
  adopted shape does not
- **THEN** a box created from that adopted shape does not receive the mount or the MCP server
- **AND** enumerating the box's openings does not list it

#### Scenario: The launcher does not execute a proposal
- **WHEN** a session writes a proposal containing a command with an observable side effect, and the
  Product Owner then starts or describes the box
- **THEN** that command does not run on the host
- **AND** the side effect is absent

#### Scenario: Editing a proposal is not a shape change
- **WHEN** a session edits its project's shape proposal
- **THEN** the box's openings are unchanged, including after the box is stopped and started again
- **AND** the adopted shape is unchanged

#### Scenario: A proposal is not required
- **WHEN** a box is created and started from a project carrying no shape proposal
- **THEN** it succeeds, and the box is governed by its adopted shape as before
