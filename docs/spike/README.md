# Spike artefacts (reference only — not the implementation)

These are the exact files the verification spike ran, preserved because the results recorded in
`../architecture-notes.md` and the ADRs were measured against *these*, not against a description.
They are a starting point and a cross-check for the apply phase, not code to ship as-is.

| File | What it proved |
|---|---|
| `Dockerfile.verified` | The base image contract: Debian slim, non-root user, passwordless `sudo`, native Claude Code install in `$HOME`, seeded `.claude.json`, `BASH_ENV`. Verified S-1 (unattended installs), C-1 (root refusal vs non-root), and the rebuild contract. |
| `bootstrap-prototype.sh` | The idempotent start-time bootstrap: the `.bashrc` restructure that makes installer-appended lines work in non-interactive shells, lifting already-appended tool lines into the new tail, and the in-box `CLAUDE.md`. |
| `mcp-fixture.py` | A minimal streamable-HTTP MCP server. Proved H-1 end to end from inside a box via `host.docker.internal`, and was the fixture for the `--strict-mcp-config` tests. |

Note `Dockerfile.verified` sets `BASH_ENV` to `~/.hackinabox/env.sh`, which was the *earlier* design.
ADR-0005 supersedes it: `BASH_ENV` must point at `~/.bashrc`, because that is where third-party tool
installers write. The bootstrap prototype carries the corrected `.bashrc` structure.
