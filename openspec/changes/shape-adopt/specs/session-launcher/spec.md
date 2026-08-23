## ADDED Requirements

### Requirement: A shape proposal is adopted by an explicit human act

The launcher SHALL provide a command that adopts a project's shape proposal as a box's shape. It
SHALL be run from within the project and take the box name, matching every other subcommand in taking
the box explicitly rather than inferring it.

Adoption SHALL be the act that authorises a proposal to be sourced, so it SHALL show the Product Owner
what would change and SHALL require confirmation before writing. Declining SHALL leave the adopted
shape byte-for-byte unchanged. Adopting SHALL replace the box's adopted shape with the proposal's
contents.

Adoption changes a box's declaration, not a running container. A box's mounts and environment are
fixed when the container is created, so an adopted shape SHALL take effect when the box is next
created, and the launcher SHALL say so rather than implying a running box has changed.

#### Scenario: Adopting a proposal
- **WHEN** the Product Owner runs the adopt command from a project carrying a shape proposal that
  differs from the box's adopted shape
- **THEN** the launcher shows how the two differ and asks for confirmation
- **AND** on confirmation the box's adopted shape matches the proposal
- **AND** the output says the change takes effect when the box is next created

#### Scenario: Declining leaves the shape alone
- **WHEN** the Product Owner is asked to confirm an adoption and declines
- **THEN** the box's adopted shape is unchanged
- **AND** the launcher exits without error

#### Scenario: Adopting with nothing to adopt
- **WHEN** the adopt command is run from a directory carrying no shape proposal
- **THEN** the launcher fails with a message naming the path it looked for
- **AND** the box's adopted shape is unchanged

#### Scenario: Adopting an unchanged proposal
- **WHEN** the adopt command is run and the proposal already matches the box's adopted shape
- **THEN** the launcher reports there is nothing to adopt and writes nothing

### Requirement: A launch reports a proposal that differs from the adopted shape

When a box is started, the launcher SHALL compare the project's shape proposal against the box's
adopted shape and SHALL report a difference on standard error. A proposal SHALL NOT block, delay, or
alter a launch: the launcher does not obey the proposal, so it SHALL NOT let one prevent a session
from starting.

The project directory examined SHALL be the writable directory the box's adopted shape declares, so
that starting a box continues to require only a box name and gains no dependence on the working
directory.

#### Scenario: Launching with a drifted proposal
- **WHEN** the Product Owner starts a box whose project carries a shape proposal differing from its
  adopted shape
- **THEN** the launcher reports the difference and names the command that would adopt it
- **AND** the session starts normally

#### Scenario: Launching with no drift
- **WHEN** the Product Owner starts a box whose project carries no proposal, or one identical to the
  adopted shape
- **THEN** the launcher reports nothing about proposals
- **AND** the session starts normally

#### Scenario: An unreadable proposal does not stop a session
- **WHEN** the Product Owner starts a box whose project carries a proposal that cannot be read
- **THEN** the session still starts
