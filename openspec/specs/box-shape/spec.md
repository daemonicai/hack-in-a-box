# box-shape Specification

## Purpose
A box's shape is the fixed boundary of what it can reach: exactly one writable directory, and every
other opening — read-only mounts, exposed MCP servers — declared rather than discovered. That
boundary is set once, outside anywhere a session can write, and a session can change everything
inside it freely but never the shape itself; changing the shape is the Product Owner's act, done
outside the session.

## Requirements

### Requirement: A box has exactly one writable directory

A session SHALL have exactly one writable directory: the project it is working on. There SHALL be no
ambient access to the host filesystem.

#### Scenario: Writing to the project
- **WHEN** a session writes a file in the project directory
- **THEN** the write succeeds and is visible on the host

#### Scenario: Writing outside the project
- **WHEN** a session attempts to write to a path that was mounted read-only
- **THEN** the write fails

#### Scenario: Reaching an undeclared host path
- **WHEN** a session attempts to read a host path that was not declared
- **THEN** the path is not present in the box

### Requirement: Every opening is declared

Anything a session can read beyond its writable directory SHALL be an explicitly declared read-only
mount. All three opening types — the writable directory, read-only mounts, and exposed MCP servers —
SHALL be enumerable and declared. Nothing SHALL be reached by discovery.

#### Scenario: Declaring a read-only mount
- **WHEN** a path is declared as a read-only mount in the box's shape
- **THEN** it is present in the box and cannot be written to

#### Scenario: Enumerating a box's openings
- **WHEN** the Product Owner asks the launcher to show a box's shape
- **THEN** it prints the resolved writable directory, every read-only mount, and every exposed MCP
  server

### Requirement: A session cannot change the shape of its box

A session SHALL NOT be able to change its box's mounts, network reach, credentials, or which MCP
servers are exposed. The shape declaration SHALL live outside every path a session can write.

#### Scenario: The shape declaration is out of reach
- **WHEN** a session attempts to locate or edit the file declaring its box's shape
- **THEN** that file is not present inside the box

#### Scenario: Shape is fixed at creation
- **WHEN** a session attempts to add a mount or alter network reach from inside the box
- **THEN** the attempt does not change the running box's shape

#### Scenario: Changing the shape requires the human
- **WHEN** the box's shape needs to change
- **THEN** the Product Owner edits the declaration outside the session and recreates the box

### Requirement: A session may freely change what is inside the box

A session SHALL be able to change the box's contents — installing packages, SDKs and CLI tools — with
no prompt and no human involvement. It SHALL be able to propose a durable contents change by editing
the project's image definition.

#### Scenario: Installing a tool during a session
- **WHEN** a session installs a package, SDK or CLI tool inside the box
- **THEN** it succeeds with no prompt and no human involvement

#### Scenario: Proposing a durable tool change
- **WHEN** a session edits the project's image definition to add a tool
- **THEN** the edit succeeds with no prompt
- **AND** the running box is unchanged until the Product Owner rebuilds it
