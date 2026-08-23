# host-mcp-bridge Specification

## Purpose
This capability lets a session call HTTP MCP servers running on the host, but only the ones its
box's shape declares — nothing planted in the project directory and nothing offered by the
authenticated account widens that surface. It is a declaration of what Claude Code loads, not a
network boundary: the project documents that a box can still reach host ports it was never
declared for, rather than overstating what this capability protects.

## Requirements

### Requirement: A session can reach declared HTTP MCP servers on the host

A session SHALL be able to reach HTTP MCP servers running on the host. Which servers a box can reach
SHALL be declared per box and SHALL be part of the box's shape.

#### Scenario: Calling a declared host MCP server
- **WHEN** a box declares a host MCP server and a session calls one of its tools
- **THEN** the call reaches the server on the host and returns its result

#### Scenario: Declared servers are enumerable
- **WHEN** the Product Owner enumerates a box's openings
- **THEN** every exposed host MCP server is listed

#### Scenario: An undeclared server is not exposed
- **WHEN** a box declares no host MCP servers
- **THEN** the session has no host MCP tools available

### Requirement: A session's MCP surface is exactly what was declared

The session SHALL be launched so that only the declared MCP configuration is loaded. No MCP server
SHALL become available through discovery, through files inside the writable project directory, or
through the authenticated account.

#### Scenario: A server configuration planted in the project is ignored
- **WHEN** a session writes an MCP server configuration file into the writable project directory and
  a new session starts
- **THEN** that server is not available to the session

#### Scenario: Account connectors are not loaded
- **WHEN** the account used to authenticate Claude Code in the box has its own connectors
- **THEN** those connectors are not available to the session
- **AND** they do not produce authentication prompts during a session

#### Scenario: Only declared servers are present
- **WHEN** a session enumerates the MCP servers available to it
- **THEN** the list contains exactly the servers declared in the box's shape

### Requirement: The extent of the host MCP boundary is stated honestly

The project's documentation SHALL describe the host MCP declaration as a declaration rather than as
an enforced network boundary, because a box can reach host ports that were never declared.

#### Scenario: Documenting the boundary
- **WHEN** the project documents what a box protects
- **THEN** it states that declared host MCP servers bound what Claude Code loads, not what the box
  can reach over the network
