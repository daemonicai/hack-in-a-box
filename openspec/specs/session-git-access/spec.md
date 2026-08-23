# session-git-access Specification

## Purpose
A session can commit and push the project it works on, authored under the Product Owner's own git
identity, with no prompt for either. The credential and the identity it commits under both arrive
as declared openings sourced from the host rather than ambient access or invented values, and the
launcher checks the credential is usable before a session ever starts rather than letting the
failure surface at the moment of pushing. The credential is usable from inside the box without its
key material being readable there.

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

### Requirement: A session commits under the Product Owner's git identity

A session SHALL commit under the Product Owner's git identity without being told it, and that identity
SHALL be writable inside the box so a session can add to it. The identity SHALL arrive from the host's
own git configuration rather than being invented, and a host with no git configuration SHALL NOT cause
a box to fail.

This makes explicit the half of "a session can commit and push its project" that was never exercised:
the push was verified with the identity supplied by hand, which is not how a session runs.

#### Scenario: Committing without being told who you are
- **WHEN** a session commits in its project with no identity given on the command line
- **THEN** the commit succeeds
- **AND** it is authored with the Product Owner's name and email

#### Scenario: The identity is the host's own
- **WHEN** a box is created on a host that has a git configuration
- **THEN** the session's git configuration carries the host's settings

#### Scenario: A session can extend its own git configuration
- **WHEN** a session sets a global git option inside the box
- **THEN** the option is set rather than refused
- **AND** it is still set after the box is rebuilt

#### Scenario: A host with no git configuration is not a failure
- **WHEN** a box is created on a host with no git configuration
- **THEN** the box starts normally
- **AND** no git configuration is seeded

#### Scenario: The git identity is a declared opening
- **WHEN** the Product Owner enumerates a box's openings
- **THEN** the git identity opening is listed among them
