## ADDED Requirements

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
