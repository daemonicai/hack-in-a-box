# box-state Specification

## Purpose
A box behaves like a durable machine rather than a disposable one: conversation history, package
caches and an updated Claude Code survive both restart and rebuild, and authenticating is a cost
paid once per box, not per session. What makes that durability safe rather than accumulating cruft
is a start-time bootstrap that reapplies setup idempotently and prunes superseded Claude Code
installs, so a persisted volume never drifts from what the box currently needs.

## Requirements

### Requirement: Session state survives restart and rebuild

Session state, Claude Code's memory and history, and package caches SHALL survive both restart and
rebuild. Each box SHALL have its own persisted state, shared with no other box.

#### Scenario: Restarting a box
- **WHEN** a box is stopped and started again
- **THEN** conversation history, session state and package caches are intact

#### Scenario: Rebuilding a box
- **WHEN** a box's container is destroyed and recreated from its image definition
- **THEN** conversation history, session state and package caches are intact

#### Scenario: State is not shared between boxes
- **WHEN** two boxes exist for two projects
- **THEN** neither box can read or write the other's persisted state or caches

### Requirement: Authentication is a first-run cost only

Authenticating Claude Code once per box SHALL be accepted as a first-run cost, together with the
workspace-trust confirmation that a first session raises, scoped per project directory. The host's
Claude Code credentials and session store SHALL NOT be mounted into a box. After the first
authentication and workspace-trust acceptance for a box's project directory, no further
authentication or workspace-trust interruption SHALL occur for that box on the launcher's path.

#### Scenario: First run asks for authentication
- **WHEN** a session starts in a newly created box
- **THEN** it asks the Product Owner to authenticate

#### Scenario: First run also confirms trust
- **WHEN** a session starts in a newly created box
- **THEN** it asks the Product Owner to trust the workspace

#### Scenario: Later runs do not
- **WHEN** a session starts in a box where authentication and workspace-trust have already been
  accepted for its project directory
- **THEN** it does not ask for authentication
- **AND** it does not show a workspace-trust dialog

#### Scenario: Host credentials stay on the host
- **WHEN** a box is created
- **THEN** the host's Claude Code credential and session store are not mounted into it

### Requirement: Claude Code stays current without manual intervention

Claude Code SHALL be able to update itself inside a box, and an applied update SHALL survive both
restart and rebuild.

#### Scenario: An update persists across a restart
- **WHEN** Claude Code is updated inside a box and the box is restarted
- **THEN** the updated version is still in use

#### Scenario: An update persists across a rebuild
- **WHEN** Claude Code is updated inside a box and the box's container is destroyed and recreated
- **THEN** the updated version is still in use, rather than reverting to the image's version

### Requirement: Superseded Claude Code installs are pruned at start

A box SHALL remove superseded Claude Code installs from its `$HOME` volume at container start,
retaining the install currently in use together with the two highest-versioned installs present.
Pruning SHALL be limited to superseded Claude Code installs; no other content of the volume is
removed.

#### Scenario: Superseded installs are removed
- **WHEN** a box holding more than two Claude Code installs starts
- **THEN** installs (plain files) other than the one in use and the two highest-versioned ones are
  removed

#### Scenario: Only plain-file installs are removed
- **WHEN** the versions directory holds an entry that is not a plain file, whatever its name
- **THEN** it is retained

#### Scenario: The install in use is retained even when it is not the newest
- **WHEN** the install currently in use is not among the two highest-versioned ones
- **THEN** it is retained

#### Scenario: A box with two or fewer installs is left unchanged
- **WHEN** a box holding two or fewer Claude Code installs starts
- **THEN** nothing is removed

### Requirement: Box setup is applied idempotently at start

Setup that lives in a box's persisted home directory SHALL be applied by an idempotent start-time
bootstrap — creating what is missing and appending what is absent — because a persisted volume is
seeded from the image only when first created.

#### Scenario: An existing box receives newly added setup
- **WHEN** the project adds new home-directory setup and an existing box is started
- **THEN** the box receives that setup

#### Scenario: Repeated starts do not duplicate setup
- **WHEN** a box is started repeatedly
- **THEN** the bootstrap makes no further changes after the first application

#### Scenario: Existing customisation is preserved
- **WHEN** the bootstrap restructures shell configuration that already contains tool-installed
  environment setup
- **THEN** that setup remains in effect for non-interactive command shells, or the bootstrap reports
  clearly that it does not
