# Prompt: host_mcp findings for hack-in-a-box

**Status: answered 2026-08-22.** Kept as the record of what was asked; the answers landed as doc
edits, not as a change. Point 1 and point 2 were both narrower than stated — the constraint is
`lib/config.sh`, not `mcp.json`'s format — and the corrections are inline in the companion note.
Point 3 was upheld and is now named explicitly in the README's "does not protect" list, along with
the finding that per-box gateways do not isolate. No code has changed; the outstanding candidate is a
single small change widening `host_mcp` to declare a transport and a header, deferred until a server
actually needs it.

Companion to [`stdio-mcp-servers-over-http.md`](stdio-mcp-servers-over-http.md).

Paste the block below into a Claude Code session in the `hack-in-a-box` repo. It's written as a
Product Owner brief: it reports findings and asks for a read, rather than instructing the Architect to
edit anything.

Findings were read out of `lib/config.sh` and `lib/shape.sh` on 2026-08-22. The ADRs were not read —
point 2 in particular may already have an answer.

---

```
I've been looking at exposing stdio-only MCP servers (chrome-devtools-mcp specifically)
to a box via a host-side HTTP wrapper — supergateway. Working through it surfaced three
things about host_mcp I want your read on. I'm not asking for code yet; explore first and
tell me whether these are real, whether they're in scope, and what you'd propose.

I'm dropping a note in docs/ with the full background — read that first.

--- 1. host_mcp can only express one transport ---

lib/config.sh generates {"type": "http", "url": "<url>"} and nothing else. That's
Streamable HTTP.

Why it matters: a host MCP server that speaks the older SSE transport can't be declared
at all, and neither can a stdio one. In practice a lot of servers are stdio-only, and the
wrapper that fixes that (supergateway) defaults to SSE — its streamable-HTTP output is a
later addition. So the shape file silently constrains which host servers are usable, and
the failure is a confusing one: the server loads, then produces no tools.

Possible fixes, cheapest first:
  a. Document it. Say in the README that host_mcp entries must be Streamable HTTP, and
     why. Zero code.
  b. Let the entry declare its transport — "name=sse:URL" or a parallel array — and carry
     it through to mcp.json.
  c. Let the shape declare an stdio command and have hackinabox run the gateway itself.
     I suspect this is scope creep and the wrong shape for this project — say so if you
     agree.

--- 2. host_mcp can't carry a token ---

The generated entry has type and url only. There's no slot for an Authorization header.

Why it matters: any host MCP server that authenticates can't be declared. mcp-toolchain
is exactly that — it's token-protected by design, and ADR-0003's worked example
("xcode=http://host.docker.internal:8765/mcp") carries no token. I'd like to know whether
that's a gap, or whether the token reaches the box by some route I haven't found. Please
check before assuming either way.

One thing to be clear about if you do propose a fix: a token in mcp.json is readable from
inside the box, because that file is mounted there. That is not a leak — the box needs the
token to make the requests. The thing to protect is the shape file, which is already never
mounted. Don't design around a threat that isn't there.

--- 3. an unauthenticated host gateway is reachable by every box, not just the one that
       declared it ---

This is the one I care most about. The README already says it: a declared host MCP server
bounds what Claude Code *loads*, not what the box can *reach*, and loopback binding is not
a boundary against a box.

So if I start supergateway on 127.0.0.1:8931 for box A, box B can reach it too — it just
won't have it in its tool list, and a session with a shell doesn't need it to be in the
tool list. supergateway has no serving auth at all, which follows from #2: even if I
wanted to authenticate it, host_mcp couldn't declare the token.

And what's behind that particular gateway is wide. chrome-devtools gives arbitrary JS in
my real logged-in Chrome (evaluate_script), host filesystem reads (upload_file), and a
navigate primitive that reaches anything on host loopback — including other host MCP
servers. That's a bigger capability than anything currently declared, and #3 means every
box has it whether declared or not.

What I want from you on this one:
  - Is the existing README paragraph enough, or does this specific case deserve to be
    named in "does not protect"? It's a sharper example than the ones there now.
  - Is there anything hackinabox can actually do about it, or is it purely mine to manage
    on the host? Per-box gateways, or a token once #2 exists, are host-side answers, not
    launcher ones — I think this may be a documentation problem rather than a code one,
    but I'd rather you tell me.

--- what I want back ---

Your read on each: real or not, in scope or not, and what you'd propose. If any of it
warrants a change, propose it and I'll decide — don't start one. If the answer to some of
it is "document, don't build", I'd rather hear that than get a feature.

Don't touch the in-flight change to do any of this.
```
