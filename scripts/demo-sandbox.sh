#!/usr/bin/env bash
# Zero-PII synthetic demo sandbox for Omarchy Recall screenshots and demo videos.
# Creates a completely isolated $DEMO_HOME styled with Omarchy's vibrant Afterglow
# (Retro 82) theme by default, with realistic synthetic sessions across Claude Code,
# Grok, Antigravity/T3, Codex, Cursor, OpenCode (SQLite WAL), local repos, Hyprland
# bindings, clipboard history, and a mock live-agents fixture.
#
# Never reads or touches real user data under $HOME.
#
# Usage:
#   ./scripts/demo-sandbox.sh [/tmp/omarchy-recall-demo]
#   THEME=ethereal ./scripts/demo-sandbox.sh /tmp/omarchy-recall-demo

set -euo pipefail

DEMO_HOME="${1:-/tmp/omarchy-recall-demo}"
THEME_NAME="${THEME:-afterglow}"
OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
THEME_SRC="${OMARCHY_PATH}/themes/${THEME_NAME}"
RECALL_BIN="${HOME}/.local/bin/omarchy-recall"
NOW=$(date +%s)
NOW_MS=$(( NOW * 1000 ))
DEMO_ENC=$(printf '%s' "$DEMO_HOME" | sed 's|/|%2F|g')
DEMO_SLUG=$(printf '%s' "${DEMO_HOME#/}" | tr '/' '-')

rm -rf "$DEMO_HOME"
mkdir -p \
  "$DEMO_HOME/.claude/projects/-${DEMO_SLUG}-Work-vulkan-stage" \
  "$DEMO_HOME/.claude/projects/-${DEMO_SLUG}-Work-omarchy-dots" \
  "$DEMO_HOME/.claude/projects/-${DEMO_SLUG}-Work-payments-api" \
  "$DEMO_HOME/.grok/sessions/${DEMO_ENC}%2FWork%2Fpayments-api/01a90001-1111-7000-8000-000000000001" \
  "$DEMO_HOME/.grok/sessions/${DEMO_ENC}%2FWork%2Fvulkan-stage/01a90002-2222-7000-8000-000000000002" \
  "$DEMO_HOME/.codex/sessions/2026/12/27" \
  "$DEMO_HOME/.gemini/antigravity/brain/99990001-aaaa-4000-8000-000000000001" \
  "$DEMO_HOME/.cursor/projects/${DEMO_SLUG}-Work-payments-api/agent-transcripts/88880001-bbbb-4000-8000-000000000001" \
  "$DEMO_HOME/.local/share/opencode" \
  "$DEMO_HOME/.local/state/omarchy/current/theme" \
  "$DEMO_HOME/.config/hypr" \
  "$DEMO_HOME/.config/omarchy" \
  "$DEMO_HOME/Work/vulkan-stage/src" \
  "$DEMO_HOME/Work/payments-api/src" \
  "$DEMO_HOME/Work/omarchy-dots/hypr"

# 0. Install genuine Omarchy theme (default: Afterglow / Retro 82) into sandbox state
#    so Commons.Color & Style load the real theme without touching the user's live desktop.
if [[ -f "$THEME_SRC/colors.toml" ]]; then
  cp "$THEME_SRC/colors.toml" "$DEMO_HOME/.local/state/omarchy/current/theme/colors.toml"
  python3 - "$THEME_SRC/colors.toml" "$OMARCHY_PATH/default/themed/shell.toml.tpl" "$DEMO_HOME/.local/state/omarchy/current/theme/shell.toml" <<'PY'
import re, sys

colors_path, tpl_path, out_path = sys.argv[1], sys.argv[2], sys.argv[3]
vals = {}
with open(colors_path, "r", encoding="utf-8") as f:
    for ln in f:
        m = re.match(r'^\s*([a-zA-Z0-9_]+)\s*=\s*"([^"]*)"', ln)
        if m:
            vals[m.group(1)] = m.group(2)

def hex_to_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

def mix_hex(a, b, pct):
    ra, ga, ba = hex_to_rgb(vals.get(a, a))
    rb, gb, bb = hex_to_rgb(vals.get(b, b))
    t = pct / 100.0
    return f"#{int(ra*t + rb*(1-t)):02x}{int(ga*t + gb*(1-t)):02x}{int(ba*t + bb*(1-t)):02x}"

with open(tpl_path, "r", encoding="utf-8") as f:
    tpl = f.read()

def repl(m):
    expr = m.group(1).strip()
    if expr in vals:
        return vals[expr]
    if expr.startswith("shell_gradient "):
        parts = expr.split()
        # Use theme's hyprland_active_border if present, else accent/fallback
        return vals.get(parts[1], vals.get(parts[2], vals.get("accent", "#faa968")))
    mm = re.match(r'^mix\s+(\S+)\s+(\S+)\s+(\d+)%$', expr)
    if mm:
        return mix_hex(mm.group(1), mm.group(2), int(mm.group(3)))
    return vals.get("accent", "#faa968")

rendered = re.sub(r'\{\{\s*([^}]+?)\s*\}\}', repl, tpl)
# Give Afterglow / Retro 82 rich translucent glass card styling over wallpaper.
rendered = re.sub(
    r'(\[menu\][^\[]*?background-alpha\s*=\s*)[0-9.]+',
    r'\g<1>0.94',
    rendered,
    count=1,
)
with open(out_path, "w", encoding="utf-8") as f:
    f.write(rendered)
PY
fi

TS_1M=$(date -u -d "@$((NOW - 120))" +%Y-%m-%dT%H:%M:%SZ)
TS_8M=$(date -u -d "@$((NOW - 480))" +%Y-%m-%dT%H:%M:%SZ)
TS_22M=$(date -u -d "@$((NOW - 1320))" +%Y-%m-%dT%H:%M:%SZ)
TS_1H=$(date -u -d "@$((NOW - 3600))" +%Y-%m-%dT%H:%M:%SZ)
TS_2H=$(date -u -d "@$((NOW - 7200))" +%Y-%m-%dT%H:%M:%SZ)
TS_4H=$(date -u -d "@$((NOW - 14400))" +%Y-%m-%dT%H:%M:%SZ)

# 1. Synthetic Claude Code transcripts
cat > "$DEMO_HOME/.claude/projects/-${DEMO_SLUG}-Work-vulkan-stage/c1a00001-1111-4000-8000-000000000001.jsonl" <<JSONL
{"type":"user","sessionId":"c1a00001-1111-4000-8000-000000000001","cwd":"${DEMO_HOME}/Work/vulkan-stage","timestamp":"${TS_8M}","content":"Eliminate frame pacing jitter on dual 120Hz Wayland monitors when compositing HDR layers"}
{"type":"assistant","sessionId":"c1a00001-1111-4000-8000-000000000001","cwd":"${DEMO_HOME}/Work/vulkan-stage","timestamp":"${TS_8M}","message":{"content":[{"type":"text","text":"Root cause is waiting on the swapchain fence inside the input thread. Moving presentation pacing to a dedicated present queue with VK_PRESENT_MODE_FIFO_RELAXED cuts 99th-percentile frame variance from 4.8 ms to 0.3 ms."}]}}
JSONL

cat > "$DEMO_HOME/.claude/projects/-${DEMO_SLUG}-Work-omarchy-dots/c1a00002-2222-4000-8000-000000000002.jsonl" <<JSONL
{"type":"user","sessionId":"c1a00002-2222-4000-8000-000000000002","cwd":"${DEMO_HOME}/Work/omarchy-dots","timestamp":"${TS_1H}","content":"Audit Hyprland bindings.lua for conflicts with Omarchy defaults before tagging v2"}
{"type":"assistant","sessionId":"c1a00002-2222-4000-8000-000000000002","cwd":"${DEMO_HOME}/Work/omarchy-dots","timestamp":"${TS_1H}","message":{"content":[{"type":"text","text":"Found one collision on SUPER+SHIFT+K with the built-in kill binding. Moved the workspace switcher to SUPER+SHIFT+W and verified zero overlaps with omarchy keybindings."}]}}
JSONL

cat > "$DEMO_HOME/.claude/projects/-${DEMO_SLUG}-Work-payments-api/c1a00003-3333-4000-8000-000000000003.jsonl" <<JSONL
{"type":"user","sessionId":"c1a00003-3333-4000-8000-000000000003","cwd":"${DEMO_HOME}/Work/payments-api","timestamp":"${TS_2H}","content":"Harden Stripe webhook signature verification and replay-window tolerance"}
{"type":"assistant","sessionId":"c1a00003-3333-4000-8000-000000000003","cwd":"${DEMO_HOME}/Work/payments-api","timestamp":"${TS_2H}","message":{"content":[{"type":"text","text":"Switched signature checks to constant-time HMAC-SHA256 comparison with a strict 300-second tolerance window and unit tests covering clock skew and forged headers."}]}}
JSONL

# 2. Synthetic Grok sessions
cat > "$DEMO_HOME/.grok/sessions/${DEMO_ENC}%2FWork%2Fpayments-api/01a90001-1111-7000-8000-000000000001/chat_history.jsonl" <<JSONL
{"type":"user","timestamp":"${TS_22M}","content":[{"type":"text","text":"<user_query>\nMake Stripe webhook retries idempotent under concurrent Postgres transactions\n</user_query>"}]}
{"type":"assistant","timestamp":"${TS_22M}","content":"Insert the Stripe event_id into webhook_receipts with ON CONFLICT DO NOTHING inside the same transaction as ledger writes, then return 200 immediately on duplicate delivery without touching downstream queues."}
JSONL

cat > "$DEMO_HOME/.grok/sessions/${DEMO_ENC}%2FWork%2Fvulkan-stage/01a90002-2222-7000-8000-000000000002/chat_history.jsonl" <<JSONL
{"type":"user","timestamp":"${TS_2H}","content":[{"type":"text","text":"<user_query>\nBenchmark AVX2 256-bit trigram radix build vs scalar sort on 140k docs\n</user_query>"}]}
{"type":"assistant","timestamp":"${TS_2H}","content":"Switching buckets above 4,096 postings to a two-pass 16-bit counting scatter eliminates O(N log N) sorting completely, dropping build time from 310 ms to 68 ms across 16 threads."}
JSONL

# 3. Synthetic Codex session
cat > "$DEMO_HOME/.codex/sessions/2026/12/27/rollout-2026-12-27-d0d00001.jsonl" <<JSONL
{"type":"session_meta","payload":{"id":"d0d00001-3333-4000-8000-000000000001","cwd":"${DEMO_HOME}/Work/payments-api"}}
{"type":"response_item","timestamp":"${TS_1H}","payload":{"type":"message","role":"user","content":[{"type":"input_text","text":"Write property tests for Stripe ledger rounding across multi-currency settlements"}]}}
{"type":"response_item","timestamp":"${TS_1H}","payload":{"type":"message","role":"assistant","content":[{"type":"output_text","text":"Added 1,000 randomized round-trip invariants verifying zero-sum integer minor-unit conservation across USD, EUR, JPY, and GBP splits."}]}}
JSONL

# 4. Synthetic Antigravity / T3 transcript
cat > "$DEMO_HOME/.gemini/antigravity/brain/99990001-aaaa-4000-8000-000000000001/transcript.jsonl" <<JSONL
{"type":"USER_INPUT","created_at":"${TS_1M}","content":"Command Working Directory: ${DEMO_HOME}/Work/vulkan-stage\n<user_request>Design a sub-millisecond Quickshell overlay with Raycast keycaps and live agent previews</user_request>"}
{"type":"PLANNER_RESPONSE","created_at":"${TS_1M}","content":"Built a split-pane Omarchy overlay with tactile kbd badges, natural colon prefix chips, Ctrl+P dynamic scope discovery, and live Herdr terminal snapshots in Quick Look."}
JSONL

# 5. Synthetic Cursor transcript
cat > "$DEMO_HOME/.cursor/projects/${DEMO_SLUG}-Work-payments-api/agent-transcripts/88880001-bbbb-4000-8000-000000000001/88880001-bbbb-4000-8000-000000000001.jsonl" <<JSONL
{"role":"user","timestamp":"${TS_4H}","message":{"content":[{"type":"text","text":"<timestamp>Sun</timestamp>\n<user_query>\nProfile SQL query plan on invoice_lines composite index\n</user_query>"}]}}
{"role":"assistant","timestamp":"${TS_4H}","message":{"content":[{"type":"text","text":"Reordering the composite index to (account_id, created_at DESC) switches the hot dashboard query from a 42 ms bitmap heap scan to a 0.4 ms index-only scan."}]}}
JSONL

# 6. Synthetic OpenCode v2 SQLite WAL database (session_message + session_part)
sqlite3 "$DEMO_HOME/.local/share/opencode/opencode.db" <<SQL
PRAGMA journal_mode = WAL;
CREATE TABLE session_v2 (id TEXT PRIMARY KEY, project_id TEXT, parent_id TEXT, slug TEXT, directory TEXT, title TEXT, version TEXT, time_created INTEGER, time_updated INTEGER, time_archived INTEGER);
CREATE TABLE session_message (id TEXT PRIMARY KEY, session_id TEXT, type TEXT, seq INTEGER, time_created INTEGER, time_updated INTEGER, data TEXT);
CREATE TABLE session_part (message_id TEXT, session_id TEXT, ordinal INTEGER, type TEXT, time_created INTEGER, time_updated INTEGER, data TEXT);
INSERT INTO session_v2 VALUES ('ses_oc_demo_01', 'proj1', NULL, 'oc-demo', '${DEMO_HOME}/Work/vulkan-stage', 'OpenCode Compute Pass', '2', $((NOW_MS - 900000)), $((NOW_MS - 600000)), NULL);
INSERT INTO session_message VALUES ('msg_u1', 'ses_oc_demo_01', 'user', 1, $((NOW_MS - 650000)), $((NOW_MS - 650000)), '{"text":"Read OpenCode SQLite WAL databases directly in-process via libsqlite3 FFI"}');
INSERT INTO session_part VALUES ('msg_a1', 'ses_oc_demo_01', 0, 'text', $((NOW_MS - 600000)), $((NOW_MS - 600000)), '{"text":"Wired in-process libsqlite3 FFI so OpenCode WAL sessions index in under 2 milliseconds with zero subprocess overhead."}');
SQL

# 7. Synthetic local files & Hyprland bindings.lua
cat > "$DEMO_HOME/.config/hypr/bindings.lua" <<'LUA'
local o = require("omarchy")

-- Core workspace & launcher bindings
o.bind("SUPER + SPACE",     "Launcher",  { panel = "omarchy.menu" })
o.bind("SUPER + SHIFT + R", "Recall",    { panel = "shawn.recall" })
o.bind("SUPER + RETURN",    "Terminal",  { exec = "omarchy-launch-terminal" })
o.bind("SUPER + B",         "Browser",   { exec = "omarchy-launch-browser" })
LUA

cat > "$DEMO_HOME/Work/omarchy-dots/hypr/bindings.lua" <<'LUA'
-- Archived dotfiles backup (ranked below live ~/.config/hypr/bindings.lua)
local o = require("omarchy")
o.bind("SUPER + SHIFT + W", "Workspace Switcher", { exec = "omarchy-workspaces" })
LUA

cat > "$DEMO_HOME/Work/omarchy-dots/hypr/bindings-vim.lua" <<'LUA'
-- Optional vim-style directional focus bindings for Hyprland
local o = require("omarchy")
o.bind("SUPER + H", "Focus Left",  { dispatch = "movefocus l" })
o.bind("SUPER + L", "Focus Right", { dispatch = "movefocus r" })
LUA

cat > "$DEMO_HOME/Work/vulkan-stage/src/present_queue.blood" <<'BLOOD'
/// Dedicated Wayland presentation pacing queue with FIFO_RELAXED fallback.
namespace stage

pub struct FramePacer {
    pub target_hz: u32
    pub jitter_budget_us: u64
}
BLOOD

cat > "$DEMO_HOME/Work/payments-api/src/stripe_webhooks.sql" <<'SQL'
-- Idempotent Stripe webhook receipt ledger
CREATE TABLE IF NOT EXISTS webhook_receipts (
  event_id    TEXT PRIMARY KEY,
  provider    TEXT NOT NULL DEFAULT 'stripe',
  received_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS webhook_receipts_recent_idx
  ON webhook_receipts (received_at DESC);
SQL

# 8. Synthetic Omarchy clipboard history
cat > "$DEMO_HOME/.local/state/omarchy/clipboard-history.json" <<JSON
[
  {
    "type": "text",
    "timestamp": $((NOW - 180)),
    "text": "curl -fsSL https://raw.githubusercontent.com/shawnyeager/omarchy-recall/main/install.sh | bash"
  },
  {
    "type": "text",
    "timestamp": $((NOW - 540)),
    "text": "https://omarchy.org/docs/plugins"
  },
  {
    "type": "text",
    "timestamp": $((NOW - 900)),
    "text": "stripe listen --forward-to localhost:4242/webhooks/stripe"
  }
]
JSON

# 9. Synthetic live-agents fixture (zero real running sessions exposed)
cat > "$DEMO_HOME/live-fixture.json" <<JSON
{
  "generated_at": ${NOW},
  "counts": { "waiting": 1, "running": 1, "done": 0, "live": 2, "total": 4 },
  "items": [
    {
      "key": "t3:demo-thread-waiting",
      "source": "t3",
      "action": "focus-t3",
      "agent": "agy",
      "proto": "agy",
      "status": "waiting",
      "status_label": "Needs input",
      "title": "HDR Wayland swapchain pacing",
      "subtitle": "T3 Code · gemini-4-neon · ~/Work/vulkan-stage",
      "cwd": "${DEMO_HOME}/Work/vulkan-stage",
      "session_id": "99990001-aaaa-4000-8000-000000000001",
      "target_id": "demo-thread-waiting",
      "pane_id": "",
      "machine": "local",
      "detail": "Ready to switch the Wayland swapchain from MAILBOX to FIFO_RELAXED and run the 120Hz frame-pacing benchmark. Proceed?",
      "ts_sec": $((NOW - 35))
    },
    {
      "key": "herdr:w1:p1",
      "source": "herdr",
      "action": "focus-herdr",
      "agent": "claude",
      "proto": "claude",
      "status": "running",
      "status_label": "Running",
      "title": "Stripe webhook idempotency",
      "subtitle": "Herdr · ~/Work/payments-api",
      "cwd": "${DEMO_HOME}/Work/payments-api",
      "session_id": "c1a00001-1111-4000-8000-000000000001",
      "target_id": "w1:p1",
      "pane_id": "",
      "machine": "local",
      "detail": "Running cargo test --workspace stripe_webhook_idempotency (48/48 passed)",
      "ts_sec": $((NOW - 12))
    },
    {
      "key": "herdr:w2:p1",
      "source": "herdr",
      "action": "focus-herdr",
      "agent": "grok",
      "proto": "grok",
      "status": "live",
      "status_label": "Live",
      "title": "AVX2 trigram radix benchmark",
      "subtitle": "Herdr · ~/Work/vulkan-stage",
      "cwd": "${DEMO_HOME}/Work/vulkan-stage",
      "session_id": "01a90002-2222-7000-8000-000000000002",
      "target_id": "w2:p1",
      "pane_id": "",
      "machine": "local",
      "detail": "Idle at prompt · 16-thread AVX2 radix build 68 ms across 137,040 docs",
      "ts_sec": $((NOW - 240))
    },
    {
      "key": "win:0x55demo01",
      "source": "window",
      "action": "focus-window",
      "agent": "opencode",
      "proto": "opencode",
      "status": "live",
      "status_label": "Live",
      "title": "devbox · build-runner",
      "subtitle": "devbox · ~/Work/payments-api",
      "cwd": "${DEMO_HOME}/Work/payments-api",
      "session_id": "ses_oc_demo_01",
      "target_id": "0x55demo01",
      "pane_id": "",
      "machine": "devbox",
      "detail": "Live OpenCode session in ~/Work/payments-api — WAL reader benchmarks passing",
      "ts_sec": $((NOW - 120))
    }
  ],
  "agents": [
    { "id": "grok",     "name": "Grok",        "prefix": "grok:",     "aliases": ["grok"],     "svg_dark": "/usr/share/omarchy/shell/plugins/agents/assets/grok.svg",     "svg_light": "/usr/share/omarchy/shell/plugins/agents/assets/grok-light.svg",     "sessions": 2, "docs": 4, "live": 1, "installed": true },
    { "id": "claude",   "name": "Claude Code", "prefix": "claude:",   "aliases": ["claude"],   "svg_dark": "/usr/share/omarchy/shell/plugins/agents/assets/claude.svg",   "svg_light": "/usr/share/omarchy/shell/plugins/agents/assets/claude.svg",         "sessions": 3, "docs": 6, "live": 1, "installed": true },
    { "id": "agy",      "name": "Antigravity", "prefix": "agy:",      "aliases": ["agy","t3"], "svg_dark": "/usr/share/omarchy/shell/plugins/agents/assets/agy.svg",      "svg_light": "/usr/share/omarchy/shell/plugins/agents/assets/agy-light.svg",      "sessions": 1, "docs": 2, "live": 1, "installed": true },
    { "id": "codex",    "name": "Codex",       "prefix": "codex:",    "aliases": ["codex"],    "svg_dark": "/usr/share/omarchy/shell/plugins/agents/assets/codex.svg",    "svg_light": "/usr/share/omarchy/shell/plugins/agents/assets/codex-light.svg",    "sessions": 1, "docs": 2, "live": 0, "installed": true },
    { "id": "cursor",   "name": "Cursor",      "prefix": "cursor:",   "aliases": ["cursor"],   "svg_dark": "/usr/share/omarchy/shell/plugins/agents/assets/cursor.svg",   "svg_light": "/usr/share/omarchy/shell/plugins/agents/assets/cursor-light.svg",   "sessions": 1, "docs": 2, "live": 0, "installed": true },
    { "id": "opencode", "name": "OpenCode",    "prefix": "opencode:", "aliases": ["opencode"], "svg_dark": "/usr/share/omarchy/shell/plugins/agents/assets/opencode.svg", "svg_light": "/usr/share/omarchy/shell/plugins/agents/assets/opencode-light.svg", "sessions": 1, "docs": 2, "live": 1, "installed": true }
  ]
}
JSON

if [[ -x $RECALL_BIN ]]; then
  HOME="$DEMO_HOME" XDG_DATA_HOME="$DEMO_HOME/.local/share" XDG_CACHE_HOME="$DEMO_HOME/.cache" \
    "$RECALL_BIN" index
  echo ""
  echo "Synthetic demo sandbox ready at: $DEMO_HOME (theme: $THEME_NAME)"
fi
