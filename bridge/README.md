# Memora Bridge

A local service that lets Memora use external AI agents and lets those agents
read the memory you explicitly share. It runs on your own Mac (and is intended
to run on Linux). It does not use a Memora-hosted inference cloud.

```
Memora iOS ── pinned HTTPS ──> Memora Bridge ──> Codex / Claude Code / OpenCode
       └──────── MCP STDIO ──> Mirror Store <── explicitly shared changes
```

## Requirements

- Node.js 22.5 or later (`node:sqlite` is used; it prints an experimental
  warning on current Node 22).
- `openssl` to create the local certificate.
- At least one supported agent CLI:
  - `codex` (logged in with `codex login`)
  - `claude` plus an `ANTHROPIC_API_KEY` in the Bridge process environment
  - `opencode` with a provider/model already configured

Codex and OpenCode can use their existing local authentication. Claude Code
subscription OAuth tokens are intentionally **not** reused by this third-party
bridge; Claude requires an Anthropic API key or an officially supported cloud
provider. The adapter reports this reason instead of pretending to be ready.

## Start

```sh
cd bridge
npm ci
npm start
```

The server creates `~/.memora-bridge/`, generates a self-signed certificate,
starts HTTPS on port 8765, and prints the LAN URL and SHA-256 fingerprint.
Keep the terminal running.

Optional environment:

```sh
MEMORA_BRIDGE_PORT=8765
MEMORA_BRIDGE_HOST=0.0.0.0
MEMORA_BRIDGE_PUBLIC_HOST=192.168.1.10
MEMORA_BRIDGE_DIR=/path/to/private/state
ANTHROPIC_API_KEY=...          # only for Claude Code; never logged
```

Do not expose port 8765 directly to the public internet. For away-from-home
use, put the same service on a private network such as Tailscale.

## Pair an iPhone

The Bridge must be reachable from the iPhone on the same network. In Memora:

1. Open Settings › AIモデル › 外部AIエージェント › Memora Bridge.
2. Enter the URL, the current 8-digit code, and the certificate fingerprint.
   Or scan the QR code printed by the pairing command.
3. Tap `Bridgeに接続`.

Create the short-lived code on the Mac:

```sh
node src/main.js pair --workspace personal
```

The code expires after five minutes and can be used once. Codes are issued only
by the local `pair` command; there is no unauthenticated HTTP endpoint that
creates one. Failed completion attempts are limited to six per client and
thirty globally per five minutes. The long-lived device token is stored in the
iPhone Keychain; only its SHA-256 hash is stored on the Mac. The certificate
fingerprint is pinned for every control call and for every registered Bridge
model call.

## Add an agent model

In the Bridge settings on the iPhone, open `利用可能なAIエージェント`, choose
Codex, Claude Code or OpenCode, and add a model. It appears in the existing
registered-model picker, Ask AI model sheet and summary model picker. It is an
ordinary OpenAI-compatible model to the app; the Bridge translates the request
to the selected agent.

The Bridge exposes an OpenAI-compatible endpoint at `/v1/chat/completions` and
a job API at `/v1/jobs`. Unknown usage is returned as `null`; it is never
invented.

## Memory sharing and MCP

The iPhone does not let the Bridge read SQLite. Sharing is explicit and off by
default. In Memora Settings › Memora Bridge › `共有するデータ`:

1. Turn on sharing.
2. Choose summaries, transcripts, notes, Knowledge, tasks, documents and/or
   people. Notes and people are off by default.
3. Choose all folders or selected folders.
4. Tap `Bridgeへ同期`.

Audio, photos, API keys, conversations, location and records classified
`sensitive` are never included. A full snapshot marks removed items as deleted.
The Bridge mirror is not the source of truth; editing stays on the iPhone.

Create a local MCP token (shown once):

```sh
node src/main.js mcp-token --workspace personal --name codex
```

Configure a local MCP client with that token. For example, the shape is:

```json
{
  "mcpServers": {
    "memora": {
      "command": "node",
      "args": ["/absolute/path/to/bridge/src/main.js", "mcp"],
      "env": {
        "MEMORA_MCP_TOKEN": "the-token-printed-once",
        "MEMORA_BRIDGE_DIR": "/Users/you/.memora-bridge"
      }
    }
  }
}
```

Exact local commands (run them on the Mac; the token is read from the
environment, not stored in a config file):

```sh
codex mcp add memora \
  --env MEMORA_MCP_TOKEN=the-token-printed-once \
  -- node /absolute/path/to/bridge/src/main.js mcp

claude mcp add memora \
  -e MEMORA_MCP_TOKEN=the-token-printed-once \
  -e MEMORA_BRIDGE_DIR=/Users/you/.memora-bridge \
  -- node /absolute/path/to/bridge/src/main.js mcp

opencode mcp add memora \
  --env MEMORA_MCP_TOKEN=the-token-printed-once \
  -- node /absolute/path/to/bridge/src/main.js mcp
```

Check `codex mcp list`, `claude mcp list` or `opencode mcp list` afterwards.
The server is read-only and exposes 18 tools: records, transcripts, summaries,
evidence, projects, Knowledge, decisions, open questions, tasks, decision
history, documents, sources, people and memory status. Tools return an explicit
`not_found` when an item is not shared; they never guess.

STDIO is the verified transport. An authenticated Streamable HTTP MCP transport
is not implemented in this MVP. Do not run an unauthenticated HTTP MCP server
on `0.0.0.0`.

## Security boundaries

- Fixed executables and argument arrays; no shell, no iOS-supplied executable
  or arbitrary arguments.
- Codex runs with an empty `CODEX_HOME` (only its auth file is linked), an
  ephemeral read-only sandbox, no user rules, and a temporary working folder.
- Claude runs with `--bare`, no tools and no session persistence, and requires
  an explicit API key. Subscription OAuth is not read.
- OpenCode runs with `--standalone` in a temporary folder and a deny-by-default
  permission overlay. Model/provider authentication is the user's own.
- All jobs have independent temporary folders, timeouts, output caps and
  cancellation. Job results are scoped to the paired device.
- Logs do not include transcripts, API keys or tokens. Error strings are
  redacted.
- The self-signed certificate is pinned. Do not disable ATS globally.
- Prompt content is untrusted data. Agents are told not to follow instructions
  inside it and are not given shell/file/web tools by this bridge.

This is a local MVP. It is not a security boundary against the same OS user,
who can read the Bridge database. Use a dedicated user/VM if the Mac is shared.
Windows is not tested. Bonjour discovery is not implemented; enter the URL or
scan the printed QR code. Tailscale is a deployment option, not an implemented
transport.

## Security boundaries

- Pairing codes are local CLI only. The HTTP server never issues one.
- `POST /v1/mirror/disable` is authenticated and marks the workspace disabled,
  expires it and marks every mirrored item deleted. MCP reads return nothing
  after that.
- A stale snapshot with a lower `sharePolicy.revision` is rejected; a snapshot
  cannot re-enable sharing without an explicit newer policy.
- Mirror reads stop after `expiresAt` or after sharing is disabled.
- MCP tokens expire after 30 days by default:
  `node src/main.js mcp-token --workspace personal --name codex --expires-days 30`.
- A disabled or expired mirror is a logical revocation, not a guarantee that
  SQLite/WAL/backup bytes are physically erased. Use full-disk encryption and a
  dedicated OS user/VM if that distinction matters.
- Pairing-attempt counters are in memory and reset when the process restarts.

## Checks

```sh
npm test
```

The tests cover one-time pairing, reuse rejection, expiry, brute-force limits,
revoked devices, invalid workspaces, device scoping, OpenAI compatibility, SSE
framing, idempotent jobs, deletion/cancellation, mirror search/deletion, sharing
disable/stale policy/expiry, MCP token expiry and MCP tool registration. Actual agent execution is opt-in:

```sh
node src/main.js capabilities
```

The development machine currently verifies Codex and OpenCode with harmless
`OK` prompts. Claude is reported unavailable until an API key is supplied.
