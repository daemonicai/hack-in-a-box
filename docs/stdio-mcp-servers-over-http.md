# Exposing stdio MCP servers to a hack-in-a-box container

**Status:** note, not a decision. Originally written in `mcp-toolchain/docs/`; moved here 2026-08-22,
and its two `hack-in-a-box` constraints re-checked against the code on arrival — see the corrections
inline below.

## The problem

`hackinabox` boxes reach host MCP servers over HTTP — `host_mcp=("name=url")` in the shape file. Many
useful MCP servers are **stdio only**: they're spawned as a child process and speak JSON-RPC over
stdin/stdout. `chrome-devtools-mcp` is one, and it *must* run host-side regardless, because it drives
host Chrome over CDP.

So: can an stdio MCP server be wrapped in HTTP generically, and does something already do it?

Yes to both.

## Why a generic wrapper works

MCP is JSON-RPC 2.0 with pluggable transports. The *messages* are identical across stdio and
Streamable HTTP; only the framing differs — newline-delimited JSON on stdin/stdout versus `POST /mcp`
plus an SSE stream for server→client traffic. A proxy is therefore: spawn the child, pump bytes both
ways, re-frame. It needs no per-server knowledge.

## What already exists

| Tool | Direction | Notes |
|---|---|---|
| **`supergateway`** (supercorp-ai) | stdio → SSE / WS / streamable HTTP | The most-used one. `npx -y supergateway --stdio "<cmd>"` |
| **`mcp-proxy`** (sparfenyuk, Python/uvx) | both ways | stdio→SSE and SSE→stdio |
| **FastMCP** (Python) | any → any | `FastMCP.as_proxy(client).run(transport="http")`, ~5 lines |
| **Official SDKs** (TS/Python) | any → any | Wire `StdioClientTransport` to `StreamableHTTPServerTransport`, ~30 lines |
| **`mcpo`** (Open WebUI) | stdio → OpenAPI | If you want REST rather than MCP |
| **Docker MCP Gateway, IBM ContextForge** | multi-server | Heavier gateways; do this as one feature among many |
| **`mcp-remote`** | HTTP → stdio | The reverse, for clients that only speak stdio |

`supergateway` is the right choice here: it does one thing, it's off the shelf, and there is no reason
to build another.

## The sharp edges in any such proxy

A naïve pump works for one client. What bites:

1. **Session multiplexing.** Streamable HTTP carries `Mcp-Session-Id` and expects N concurrent
   sessions; a stdio child is one process, one `initialize` handshake, one session. Either spawn a
   child per session, or share one and accept that request-id collisions and per-session notification
   routing are unsolved.
2. **Server→client traffic.** Notifications, progress, cancellation, and server-initiated requests
   (sampling / roots / elicitation) have to land on the right SSE stream. Simple proxies broadcast or
   drop them.
3. **Auth.** stdio has none — it's implicitly trusted because you spawned it. On a socket, it needs a
   bearer token. See the constraint below: today, nothing in this path supplies one.
4. **stdout hygiene.** A child that prints a stray log line to stdout corrupts the framing. Some do.
5. **Statefulness.** `chrome-devtools` holds a live CDP connection. Two boxes sharing one gateway share
   one browser — which breaks the isolation the boxes exist to provide.

## What this actually grants the box

This is not abstract. Proxying `chrome-devtools` into a box hands the session:

- **`evaluate_script`** — arbitrary JavaScript in a real Chrome, in the user's profile. That is every
  logged-in session: GitHub, cloud consoles, mail. Cookies aren't the interesting part; the session can
  simply *act as you* in an authenticated tab.
- **`navigate_page`** — a full SSRF primitive from the host's network position. `http://localhost:*`
  reaches every service on host loopback (including `mcp-toolchain`'s own listener), plus the LAN and
  any metadata endpoint.
- **`upload_file`** — reads host paths. An exfiltration channel: read `~/.ssh/id_ed25519`, upload it.
- **`take_screenshot` / `take_snapshot`** — reads whatever is on screen in that browser.

Stated plainly: this is a **wider** host capability than `mcp-toolchain`'s entire allowlist, and unlike
that allowlist it is unbounded. `xcodebuild` under an allowlist is a smaller thing than "run any JS in
my authenticated browser."

That is an argument for making the decision consciously, not an argument against doing it. It also
lines up with what the hack-in-a-box README already says: *"a declared host MCP server bounds what
Claude Code loads, not what the box can reach over the network"* — and loopback binding is not a
boundary against a box.

**Argument-level policy is not available.** `evaluate_script`'s argument is a Turing-complete program;
there is nothing to validate. For a proxied upstream, the unit of policy is the *tool*, not its
arguments — allow or deny, nothing between. `supergateway` implements neither, and shouldn't: transport
bridging is its one job. Any policy layer belongs in front of it, not inside it.

## Two hard constraints in the hack-in-a-box path

Both were read out of `hack-in-a-box` at the time of writing (`lib/config.sh`, `lib/shape.sh`) —
re-check if either has moved. Both were re-checked on 2026-08-22 and **both are narrower than stated
below**; the corrections follow each one.

**1. Streamable HTTP only, not SSE.** The launcher generates exactly:

```json
{"mcpServers": {"<name>": {"type": "http", "url": "<url>"}}}
```

`type: "http"` means Streamable HTTP. `supergateway`'s original output transport was SSE (the
deprecated 2024-11-05 two-endpoint style); streamable HTTP came later. **You must pass
`--outputTransport streamableHttp`**, and you must confirm the version you pull actually supports it.
There is no way to declare an SSE server through `host_mcp` today.

> **Correction (2026-08-22).** The limit is `lib/config.sh`, not the file format. Claude Code's
> `mcp.json` accepts `"type": "sse"` perfectly well — confirmed by having the CLI write the file
> itself (`claude mcp add --transport sse`, v2.1.240). `hib_config_mcp_json` hard-codes `type: "http"`
> at `lib/config.sh:263`. Widening it is a one-field change at each of two sites, not a format
> problem. The practical advice stands: pass `--outputTransport streamableHttp` today.

**2. No headers, so no token.** The generated entry has `type` and `url` and nothing else — the shape
format cannot carry an `Authorization` header. That's consistent with `supergateway` having no serving
auth anyway, but it means: **the port is unauthenticated, and there is currently no way to change that
through the shape file.** If a token is ever wanted here, both ends need work — the gateway and
`host_mcp`'s format.

> **Correction (2026-08-22).** Same shape of error, and one live workaround.
>
> The file format *does* carry headers — the same probe produced
> `{"type":"http","url":"…","headers":{"Authorization":"Bearer XYZ"}}` from
> `claude mcp add --transport http … --header`. So only our end needs work, and only a little:
> `lib/config.sh` doesn't emit a `headers` key and `lib/shape.sh` has nowhere to declare one.
>
> A token can nonetheless be declared **today**, if the server will take it in the URL.
> `lib/shape.sh:246-247` splits an entry on its *first* `=` only, so
> `xcode=http://host.docker.internal:8765/mcp?token=abc=def` parses as name `xcode` and URL
> `http://host.docker.internal:8765/mcp?token=abc=def` — verified. Note `hackinabox shape` prints
> URLs verbatim, so such a token appears in its output.
>
> Searched on the same date: nothing in `lib/`, `hackinabox`, `image/` or the archived change supplies
> an `Authorization` header by any route. A token-protected host server genuinely cannot be
> *header*-authenticated from a box right now.

## Wiring it up

**Host — start the gateway.** Bind loopback; never `0.0.0.0`.

```sh
npx -y supergateway \
  --stdio "npx -y chrome-devtools-mcp@latest --autoConnect" \
  --outputTransport streamableHttp \
  --port 8931 \
  --host 127.0.0.1
```

**Shape file** — `~/.hackinabox/boxes/<box>.sh`:

```sh
project="/path/to/the/project"
host_mcp=("chrome-devtools=http://host.docker.internal:8931/mcp")
```

Confirm the path segment matches what your `supergateway` version serves for streamable HTTP; it is
not necessarily `/mcp`. Check its output on start rather than assuming.

**Verify, in this order** — do not assume the transport negotiated cleanly:

1. On the host: `curl -sv http://127.0.0.1:8931/mcp` returns something, not connection-refused.
2. In the box: `curl -sv http://host.docker.internal:8931/mcp` — proves reachability across the wall.
3. In the box: start a session and check the `chrome-devtools` tools appear in the tool list. A server
   that loads but returns no tools means the handshake half-worked.
4. Drive one harmless tool (`list_pages`) end to end.

## Operating notes

- **One gateway per box** if boxes must not share a browser. A shared gateway means a shared Chrome
  and shared tabs across boxes. **This is not isolation** — per-box gateways on distinct ports are
  still all reachable from every box, since none of them authenticates and `host_mcp` cannot declare
  a token if they did (constraint 2). It stops boxes sharing a *browser*; it does not stop a box
  reaching a gateway it never declared. A token is the only thing that would, which makes constraint
  2 the prerequisite for the only real answer here.
- **Lifecycle is yours.** `supergateway` is a long-lived host process with no supervision from
  `hackinabox`. Nothing restarts it, and nothing cleans it up when a box stops.
- **Port allocation is manual.** Two gateways on one port fail at bind time, not at use time.
- **The gateway inherits your host environment** — user, `$HOME`, Chrome profile. The child runs as
  you, not as the box.

## What was not verified

Verified since (2026-08-22): `mcp.json`'s support for `sse` and for `headers`, by making the Claude
Code CLI generate the file rather than by reading its docs; and `lib/shape.sh`'s first-`=` split.
Still open:

- `supergateway`'s current flag names and its streamable-HTTP endpoint path — taken from
  documentation, not exercised.
- Whether `chrome-devtools-mcp` behaves correctly with concurrent sessions through one gateway.
- Anything about `claude-in-chrome`: it isn't a configured stdio server at all. It's built into the
  CLI and talks to the Chrome extension over a local bridge, so there is no child process to wrap.
  Getting *that* into a box is a different problem — exposing the bridge, not proxying a transport —
  and probably not one we control.

## The thing not to do

Don't grow `mcp-toolchain` into a proxy. It answers a different question: an enumerated, bounded,
token-protected set of host capabilities, with the allowlist as configuration. A generic transport
bridge is the inverse — it publishes whatever surface a third-party package chose to expose. Running
both is fine and correct; *merging* them would mean the unbounded one silently defines the posture.

If a policy layer over proxied upstreams is ever wanted, it is its own project, in front of
`supergateway`, and it starts by turning `evaluate_script` off.
