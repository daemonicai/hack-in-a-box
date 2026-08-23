# session-launcher Specification

## Purpose
The launcher turns a single command into a running Claude Code session attached to a project's box,
launched as a non-root user so permission checks can be disabled without the CLI refusing to start.
Once attached, the session preserves host-like terminal behaviour across the container boundary,
and the launcher fails fast with a named reason rather than hanging when a precondition isn't met.
It also exposes the rest of a box's lifecycle explicitly — sharing a running box from a second
terminal, rebuilding, and removing state — so nothing happens as a side effect of something else.

## Requirements

### Requirement: One command starts work on a project

The launcher SHALL start an interactive Claude Code session on a project with a single command.
First run for a project MAY take minutes; every subsequent run SHALL take seconds.

#### Scenario: First run for a project
- **WHEN** the Product Owner runs `hackinabox <box>` for a box that has no container yet
- **THEN** the launcher creates the container from the project's image, starts it, and attaches an
  interactive Claude Code session
- **AND** the run MAY take minutes

#### Scenario: Every subsequent run
- **WHEN** the Product Owner runs `hackinabox <box>` for a box whose container already exists
- **THEN** the launcher starts the container if stopped and attaches to it without rebuilding or
  re-downloading anything
- **AND** the session is ready in seconds

### Requirement: Sessions run with permission checks disabled

A session SHALL run with permission checks disabled and SHALL NOT prompt for permission to act. The
launcher SHALL launch Claude Code as a non-root user, because Claude Code refuses to bypass
permission checks when launched as root.

#### Scenario: A session acts without asking
- **WHEN** a session edits files, runs commands, or installs packages inside the box
- **THEN** no permission prompt is shown

#### Scenario: Launched as a non-root user
- **WHEN** the launcher starts a session
- **THEN** Claude Code runs as the box's non-root user
- **AND** it accepts the permission-bypass flag rather than refusing to start

#### Scenario: Root launch is refused
- **WHEN** Claude Code would be launched as uid 0 with permission checks disabled
- **THEN** the launcher SHALL NOT attempt it, because the CLI exits with an error in that
  configuration

### Requirement: The session behaves as it does on the host

The session SHALL be interactive and SHALL preserve terminal behaviour across the container
boundary, so that the confinement is unnoticeable.

#### Scenario: Interrupting a running tool call
- **WHEN** the Product Owner presses `Ctrl-C` while the session is running a command
- **THEN** the command is cancelled and the session returns to its prompt
- **AND** the session remains alive

#### Scenario: Resizing the terminal
- **WHEN** the terminal window is resized during a session
- **THEN** the session's interface reflows to the new size

#### Scenario: Resuming a previous conversation
- **WHEN** the Product Owner exits a session and later resumes it
- **THEN** the previous conversation history is restored

#### Scenario: Exit codes propagate
- **WHEN** a command run through the box exits with a non-zero status
- **THEN** that same status is observed on the host

### Requirement: The launcher fails fast and readably

The launcher SHALL detect unusable preconditions before attaching a session and SHALL exit with a
message naming the specific problem, rather than hanging or failing later.

#### Scenario: Container runtime unavailable
- **WHEN** the Docker socket cannot be reached
- **THEN** the launcher exits with a message saying the container runtime is not running
- **AND** it does not hang

#### Scenario: A declared mount is missing
- **WHEN** a path declared as a read-only mount does not exist on the host
- **THEN** the launcher exits with a message naming that path
- **AND** no container is created or started

### Requirement: An interactive shell can be opened in a running box

The launcher SHALL provide a command that opens an interactive shell in a box, so that a second
terminal can share one box with a running session.

#### Scenario: Second terminal shares the box
- **WHEN** a session is running in one terminal and the Product Owner runs the shell command in
  another
- **THEN** an interactive shell opens in the same container
- **AND** it resolves the same tools and environment the session sees

### Requirement: Box lifecycle is explicit

The launcher SHALL provide commands to rebuild and to remove a box, and rebuilding SHALL NOT destroy
a box's persisted state.

#### Scenario: Rebuilding a box
- **WHEN** the Product Owner rebuilds a box
- **THEN** the container is recreated from the project's image definition
- **AND** the box's persisted state survives

#### Scenario: Removing a box is deliberate
- **WHEN** a box's persisted state would be destroyed
- **THEN** it SHALL only happen through an explicit, separately named command
- **AND** never as a side effect of rebuilding
