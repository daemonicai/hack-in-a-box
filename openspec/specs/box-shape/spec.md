# box-shape Specification

## Purpose
A box's shape is the fixed set of openings it is given: one writable host directory for the project
it's working on, and what else it can reach beyond that. Declared read-only mounts and host MCP
servers are openings the shape file declares directly. The generated configuration directory is a
read-only mount too, but handed to every box whether or not the shape file declares any others. The
forwarded SSH agent socket, and the copy of the host's `known_hosts` that comes with it, exist only
on a box whose shape declares SSH agent forwarding — everywhere else the whole pair is simply
absent. The copy of the host's git identity and the box's own `$HOME` volume are handed to every
applicable box regardless of what else it declares. Every one of these, once present, is enumerable
by the launcher, and none of it is reached by discovery. Beyond the writable project directory,
every other filesystem opening is read-only except the socket and the `$HOME` volume, which are
read-write by design. That's fixed at creation, outside anywhere a session can write, and a session
can change what's inside it freely but never the shape itself; changing the shape is the Product
Owner's act, done outside the session.

## Requirements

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

### Requirement: A box has exactly one writable host directory

A session SHALL have exactly one writable **host** directory: the project it is working on. There
SHALL be no ambient access to the host filesystem.

Storage that is not host content SHALL NOT count against this. A box's own `$HOME` volume is
read-write by design — that is what lets a session install a tool in one run and have it resolve in
the next — and it carries the box's own state rather than anything reaching in from the host. Where a
host path must be mounted read-write for a mechanism to function at all, that SHALL be stated as such
in the box's enumerated openings rather than described as read-only.

#### Scenario: Writing to the project
- **WHEN** a session writes a file in the project directory
- **THEN** the write succeeds and is visible on the host

#### Scenario: Writing outside the project
- **WHEN** a session attempts to write to a path that was mounted read-only
- **THEN** the write fails

#### Scenario: Reaching an undeclared host path
- **WHEN** a session attempts to read a host path that was not declared
- **THEN** the path is not present in the box

#### Scenario: The box's own state is writable without being a second host directory
- **WHEN** a session writes outside the project directory into the box's `$HOME`
- **THEN** the write succeeds
- **AND** no host directory other than the project has been written to

### Requirement: Every opening is enumerable and none is discovered

An **opening** is a filesystem path or an MCP server the launcher grants a session beyond its
writable directory. Every opening SHALL be enumerable by the launcher, and no opening SHALL be
reached by discovery.

Network reach is not an opening. A box can reach hosts and ports over the network regardless of what
its shape declares; `host-mcp-bridge`'s requirement that the host MCP boundary be stated honestly
governs that reach, and this requirement neither restates nor narrows it.

A box's openings are:

- the writable project directory;
- read-only mounts — those declared in the box's shape, together with the generated configuration
  directory that every box receives;
- exposed host MCP servers;
- the forwarded SSH agent socket and the copy of the host's `known_hosts`, present only on a box that
  declares SSH agent forwarding;
- the copy of the host's git identity, present on every box whose host has one;
- the box's own `$HOME` volume.

**Enumerable and declared are not the same claim.** An opening SHALL be enumerable whether or not the
box's shape file declares it. The generated configuration directory, the git identity copy, the
`known_hosts` copy and the `$HOME` volume are handed to every applicable box regardless of what it
declares; enumeration SHALL report these alongside the declared openings rather than presenting the
shape file's contents as the complete list. Being undeclared does not make an opening discovered — the
launcher grants each one deliberately.

**Openings are not uniformly read-only.** Read-only mounts SHALL be read-only, while the forwarded SSH
agent socket and the `$HOME` volume SHALL be read-write. Enumeration SHALL identify which of these an
opening is rather than describing all of them as read-only mounts.

#### Scenario: Declaring a read-only mount
- **WHEN** a path is declared as a read-only mount in the box's shape
- **THEN** it is present in the box and cannot be written to

#### Scenario: Enumerating a box's openings
- **WHEN** the Product Owner asks the launcher to show a box's shape
- **THEN** it prints the resolved writable directory, every read-only mount, every exposed host MCP
  server, the git identity opening, and the `$HOME` volume
- **AND** it prints the forwarded SSH agent socket and the `known_hosts` copy when the box declares
  SSH agent forwarding

#### Scenario: An opening the shape file never declares is still enumerated
- **WHEN** the Product Owner enumerates the openings of a box whose shape declares no read-only
  mounts and no host MCP servers
- **THEN** the generated configuration directory and the `$HOME` volume are still listed
- **AND** each is marked as an opening every box receives rather than one this box declared

#### Scenario: An opening the shape no longer declares does not persist
- **WHEN** a box that declared SSH agent forwarding is regenerated after that declaration is removed
- **THEN** the copy of the host's `known_hosts` is not present in the box's generated configuration
  directory
- **AND** enumeration does not list it among the box's openings

#### Scenario: A read-write opening is not reported as read-only
- **WHEN** the Product Owner enumerates the openings of a box that forwards the SSH agent
- **THEN** the agent socket is identified as read-write rather than as a read-only mount
