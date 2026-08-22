# session-git-access Specification

## Purpose
TBD - created by archiving change boxed-claude-sessions. Update Purpose after archive.

## Requirements

### Requirement: A session can commit and push its project

A session SHALL be able to commit and push the project it is working on, with no permission prompt.

#### Scenario: Pushing from a session
- **WHEN** a session commits a change and pushes it to the project's remote
- **THEN** the push succeeds
- **AND** no permission prompt is shown

### Requirement: The git credential arrives through a declared opening and is not readable

The credential a session uses SHALL arrive through an explicitly declared opening, not ambiently. Key
material SHALL NOT be readable from inside the box.

#### Scenario: Key material is absent from the box
- **WHEN** a session searches the box for private key files
- **THEN** no private key material is present

#### Scenario: The credential is declared
- **WHEN** the Product Owner enumerates a box's openings
- **THEN** the git credential opening is listed among them

#### Scenario: The credential is not ambient
- **WHEN** a box is created without declaring the git credential opening
- **THEN** the session cannot authenticate to the remote

### Requirement: An unusable git credential is reported before a session starts

The launcher SHALL verify at start that the declared credential mechanism is present and usable, and
SHALL report it clearly if not, rather than allowing the failure to surface at the moment of pushing.

#### Scenario: No usable credential at launch
- **WHEN** the declared credential mechanism is present but holds no usable identity
- **THEN** the launcher reports this before attaching the session

#### Scenario: Host key verification does not interrupt
- **WHEN** a session pushes to a remote for the first time in a box
- **THEN** it is not interrupted by a host-key verification prompt
