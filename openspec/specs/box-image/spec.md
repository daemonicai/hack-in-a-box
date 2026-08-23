# box-image Specification

## Purpose
The base image gives every box a non-root user with unrestricted in-box privilege and a shell
environment where a tool a session installs keeps resolving in later shells, whether interactive or
not. It stays deliberately minimal so project-specific toolchains belong in per-project images built
on top of it, and anything it installs lives outside the persisted home so a rebuild actually
delivers an update rather than being masked by an already-seeded volume.

## Requirements

### Requirement: The base image provides a non-root user with unrestricted in-box privilege

The base image SHALL define a non-root user that sessions run as, and SHALL grant that user
passwordless root escalation inside the box, so that a session can install anything with no prompt
and no human involvement.

#### Scenario: Sessions run as a non-root user
- **WHEN** a box is started from the base image
- **THEN** the default user is not root

#### Scenario: Installing a system package during a session
- **WHEN** a session installs a system package that requires root inside the box
- **THEN** the installation succeeds with no password prompt and no human involvement

### Requirement: Tools a session installs are discoverable in later shells

The base image SHALL configure the shell environment so that environment changes written by tool
installers take effect in **both** interactive shells and the non-interactive shells the session
uses to run commands.

#### Scenario: An installer writes its own environment setup
- **WHEN** a tool installer appends its environment setup to the user's shell configuration
- **THEN** a later non-interactive command shell resolves that tool
- **AND** an interactive shell resolves it too

#### Scenario: The tool survives leaving and re-entering the box
- **WHEN** a session installs a toolchain, exits, and a new session starts
- **THEN** the toolchain is still on the path

#### Scenario: Interactive-only setup does not run in command shells
- **WHEN** a non-interactive command shell starts
- **THEN** interactive-only shell setup is not executed

### Requirement: The base image stays minimal and per-project images extend it

The base image SHALL carry only what every box needs. A project's own toolchains and their operating
system dependencies SHALL be declared in that project's image definition, which builds from the base
image.

#### Scenario: A project adds its own toolchain
- **WHEN** a project's image definition declares a toolchain and its dependencies
- **THEN** the built image contains them alongside everything the base image provides

#### Scenario: A missing native dependency is recoverable in-session
- **WHEN** an installed toolchain fails because an operating system dependency is absent
- **THEN** a session can install that dependency itself with no prompt

### Requirement: Image-installed tools live outside the persisted home directory

Tools installed by an image definition SHALL be installed outside the user's home directory, because
the home directory is a persisted volume that is seeded from the image only when first created.

#### Scenario: A rebuilt image delivers an updated tool
- **WHEN** an image definition is changed to update a tool installed outside the home directory, and
  an existing box is rebuilt
- **THEN** the box has the updated tool

#### Scenario: Home-directory installs do not reach existing boxes
- **WHEN** an image definition writes a tool into the home directory and an existing box is rebuilt
- **THEN** that box does not receive it, because its home volume is already populated
