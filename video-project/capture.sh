#!/usr/bin/env bash
# Captures clean, zero-PII HiDPI (2560x1440 @ 1.6x scale = exact 1600x900 logical)
# real nested-Hyprland + real Omarchy Shell footage showing FOUR completed real OS actions:
#   1. Live Agent Jump (Enter -> Hyprland live slide to Workspace 2 running Claude pane)
#   2. Show in Files (Ctrl+K -> real Omarchy Folio file manager in ~/Work/payments-api/src)
#   3. Open File (fil + Tab + bindings + Enter -> real Omarchy Plain editor on bindings.lua)
#   4. Open in Terminal (claude: + Ctrl+K -> real Afterglow foot terminal in ~/Work/vulkan-stage)
#
# Records 0ms-drift per-frame timestamps in /dev/shm and exports supersampled 1920x1080 README assets.

set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
PROJ_DIR="$ROOT_DIR/video-project"
FOOTAGE_DIR="$PROJ_DIR/footage"
ASSETS_DIR="$ROOT_DIR/assets"
THEME_NAME="${THEME:-afterglow}"
OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
WALLPAPER_SRC="${WALLPAPER:-${OMARCHY_PATH}/themes/${THEME_NAME}/backgrounds/3-the-canyon.webp}"

for dep in start-hyprland hyprctl quickshell omarchy-shell foot plain folio grim wtype ffmpeg ffprobe jq python3; do
  command -v "$dep" >/dev/null 2>&1 || { echo "Missing required tool: $dep" >&2; exit 1; }
done
[[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] || { echo "Must run inside an active Hyprland session." >&2; exit 1; }
HOST_HIS="$HYPRLAND_INSTANCE_SIGNATURE"

mkdir -p "$FOOTAGE_DIR" "$ASSETS_DIR"
WORK=$(mktemp -d /tmp/omarchy-recall-capture.XXXXXX)
CAP_DIR=$(mktemp -d /dev/shm/omarchy-recall-cap.XXXXXX 2>/dev/null || mktemp -d "$WORK/cap.XXXXXX")
DEMO_HOME="$WORK/home"
SHIM_BIN="$WORK/bin"

NESTED_HIS=""
QS_PID=""
REC_PID=""

cleanup() {
  [[ -n $REC_PID ]] && kill "$REC_PID" 2>/dev/null || true
  [[ -n $QS_PID ]] && kill "$QS_PID" 2>/dev/null || true
  if [[ -n $NESTED_HIS ]]; then
    hyprctl -i "$NESTED_HIS" dispatch "hl.dsp.exit()" >/dev/null 2>&1 || true
    sleep 0.45
  fi
  rm -rf "$WORK" "$CAP_DIR"
}
trap cleanup EXIT

echo "==> [capture 1/4] Preparing zero-PII Afterglow sandbox & native launcher shims..."
THEME="$THEME_NAME" "$ROOT_DIR/scripts/demo-sandbox.sh" "$DEMO_HOME" >/dev/null

mkdir -p \
  "$SHIM_BIN" \
  "$DEMO_HOME/.local/bin" \
  "$DEMO_HOME/.config/omarchy/plugins/shawn.recall" \
  "$DEMO_HOME/.config/foot" \
  "$DEMO_HOME/.local/state/omarchy/current/theme/backgrounds" \
  "$DEMO_HOME/.local/state/omarchy/defaults"

cp -a "$ROOT_DIR/plugin/." "$DEMO_HOME/.config/omarchy/plugins/shawn.recall/"
ln -sfn "$HOME/.local/bin/omarchy-recall" "$DEMO_HOME/.local/bin/omarchy-recall"
ln -sfn "$HOME/.local/bin/omarchy-recall-open" "$DEMO_HOME/.local/bin/omarchy-recall-open"
ln -sfn "$HOME/.local/bin/omarchy-recall-live" "$DEMO_HOME/.local/bin/omarchy-recall-live"

# Inside isolated dbus-run-session there is no systemd --user daemon; let omarchy-launch-app
# spawn real plain/folio/foot directly inside the nested Hyprland session cleanly.
cat > "$SHIM_BIN/systemd-run" <<'SHIM'
#!/usr/bin/env bash
while (( $# > 0 )); do
  if [[ $1 == "--" ]]; then
    shift
    break
  fi
  shift
done
exec "$@"
SHIM
chmod +x "$SHIM_BIN/systemd-run"

# Real Omarchy defaults inside sandbox: foot terminal + Plain editor + crisp Afterglow shell prompt.
# Keep SHIM_BIN at front of PATH across `bash -lc` login shells invoked by Util.execArgv!
printf 'foot.desktop\n' > "$DEMO_HOME/.config/xdg-terminals.list"
printf 'plain\n' > "$DEMO_HOME/.local/state/omarchy/defaults/editor"
cat > "$DEMO_HOME/.bash_profile" <<BASHPROF
export PATH="${SHIM_BIN}:\$PATH"
[[ -f "\$HOME/.bashrc" ]] && source "\$HOME/.bashrc"
BASHPROF
cat > "$DEMO_HOME/.bashrc" <<'BASHRC'
PS1='\[\e[1;33m\]\w\[\e[0m\]  \[\e[36m\]main\[\e[0m\]\n\[\e[33m\]❯\[\e[0m\] '
BASHRC

if [[ -f $WALLPAPER_SRC ]]; then
  BG_NAME=$(basename "$WALLPAPER_SRC")
  cp "$WALLPAPER_SRC" "$DEMO_HOME/.local/state/omarchy/current/theme/backgrounds/$BG_NAME"
  ln -sfn "$DEMO_HOME/.local/state/omarchy/current/theme/backgrounds/$BG_NAME" "$DEMO_HOME/.local/state/omarchy/current/background"
fi
echo "$THEME_NAME" > "$DEMO_HOME/.local/state/omarchy/current/theme.name"
echo "1" > "$DEMO_HOME/.local/state/omarchy/current/theme.generation"

cat > "$DEMO_HOME/.config/omarchy/shell.json" <<'JSON'
{
  "version": 1,
  "plugins": [
    { "id": "shawn.recall" }
  ],
  "bar": {
    "position": "top",
    "background": "opaque",
    "layout": {
      "left": [
        { "id": "omarchy.menu" },
        { "id": "omarchy.workspaces" }
      ],
      "center": [
        { "id": "omarchy.clock", "format": "dddd HH:mm" }
      ],
      "right": [
        { "id": "omarchy.indicators" },
        { "id": "omarchy.bluetooth" },
        { "id": "omarchy.network" },
        { "id": "omarchy.audio" },
        { "id": "omarchy.battery" }
      ]
    }
  }
}
JSON

cat > "$DEMO_HOME/.config/foot/foot.ini" <<'FOOT'
[main]
font=JetBrainsMono Nerd Font:size=9.5
pad=16x14

[colors-dark]
alpha=0.78
blur=yes
background=05182e
foreground=f6dcac
selection-foreground=05182e
selection-background=faa968
cursor=05182e faa968
regular0=031222
regular1=f85525
regular2=028391
regular3=e97b3c
regular4=3f8f8a
regular5=faa968
regular6=8cbfb8
regular7=f6dcac
bright0=2a6b78
bright1=f85525
bright2=028391
bright3=e97b3c
bright4=faa968
bright5=3f8f8a
bright6=8cbfb8
bright7=f6dcac
FOOT

# 2560x1440 physical output at 1.6x HiDPI = exact integer 1600x900 logical workspace
cat > "$WORK/space.lua" <<'LUA'
local active_border = { colors = { "rgba(faa968ee)", "rgba(3f8f8aee)" }, angle = 45 }
local inactive_border = "rgba(2a6b7888)"

hl.config({
  general = {
    gaps_in = 14,
    gaps_out = 26,
    border_size = 2,
    col = {
      active_border = active_border,
      inactive_border = inactive_border,
    },
  },
  decoration = {
    rounding = 8,
    blur = { enabled = true, size = 5, passes = 2, vibrancy = 0.25 },
    shadow = { enabled = true, range = 28, render_power = 3, color = "rgba(020c17cc)" },
  },
  animations = { enabled = true },
  misc = { disable_hyprland_logo = true, disable_splash_rendering = true },
  ecosystem = { no_update_news = true, no_donation_nag = true },
  debug = { suppress_errors = true },
  cursor = { hide_on_key_press = true },
  input = { kb_layout = "us" },
})
hl.bind("SUPER + SHIFT + R", function() hl.exec_cmd("omarchy-shell shell toggle shawn.recall '{}'") end)
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.6, bitdepth = 8 })
LUA

echo "==> [capture 2/4] Spawning 2560x1440 HiDPI nested Hyprland + real Omarchy shell..."
CMD="env -u NOTIFY_SOCKET dbus-run-session -- sh -c 'exec start-hyprland -- -c \"\$0\" >\"\$1\" 2>&1' '${WORK}/space.lua' '${WORK}/hypr.log'"
hyprctl dispatch "hl.dsp.exec_cmd([==[$CMD]==], { workspace = \"special:agent silent\", focus_on_activate = false, float = true, size = \"2560 1440\" })" >/dev/null

NESTED_WL=""
NESTED_PID=""
for _ in $(seq 1 60); do
  INFO=$(hyprctl -j instances | jq -r --arg h "$HOST_HIS" '.[] | select(.instance != $h) | "\(.instance)\t\(.wl_socket)\t\(.pid)"' | head -n 1 || true)
  if [[ -n $INFO ]]; then
    IFS=$'\t' read -r NESTED_HIS NESTED_WL NESTED_PID <<<"$INFO"
    MW=$(hyprctl -i "$NESTED_HIS" -j monitors 2>/dev/null | jq '.[0].width // 0' 2>/dev/null || echo 0)
    (( MW > 0 )) && break
  fi
  sleep 0.15
done
[[ -n $NESTED_HIS && -n $NESTED_WL ]] || { echo "Failed to launch nested Hyprland." >&2; exit 1; }
NESTED_DBUS=$(tr '\0' '\n' < "/proc/$NESTED_PID/environ" | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p' | head -n 1)
MON_JSON=$(hyprctl -i "$NESTED_HIS" -j monitors | jq -c '.[0] | {width, height, scale}')
echo "    Nested monitor: $MON_JSON"

NRUN=(
  env
  PATH="${SHIM_BIN}:${PATH}"
  HOME="$DEMO_HOME"
  XDG_CONFIG_HOME="$DEMO_HOME/.config"
  XDG_STATE_HOME="$DEMO_HOME/.local/state"
  XDG_CACHE_HOME="$DEMO_HOME/.cache"
  XDG_DATA_HOME="$DEMO_HOME/.local/share"
  OMARCHY_PATH="$OMARCHY_PATH"
  HYPRLAND_INSTANCE_SIGNATURE="$NESTED_HIS"
  WAYLAND_DISPLAY="$NESTED_WL"
  DBUS_SESSION_BUS_ADDRESS="$NESTED_DBUS"
  RECALL_BIN="$DEMO_HOME/.local/bin/omarchy-recall"
  RECALL_OPEN_BIN="$DEMO_HOME/.local/bin/omarchy-recall-open"
  RECALL_LIVE_BIN="$DEMO_HOME/.local/bin/omarchy-recall-live"
  RECALL_LIVE_FIXTURE="$DEMO_HOME/live-fixture.json"
  QT_QPA_PLATFORM=wayland
)

"${NRUN[@]}" quickshell -n -p "$OMARCHY_PATH/shell" >"$WORK/qs.log" 2>&1 &
QS_PID=$!

# Workspace 2: Real live Claude Code session terminal (TILED cleanly so Folio tiles beside it!)
"${NRUN[@]}" hyprctl -i "$NESTED_HIS" dispatch "hl.dsp.exec_cmd([==[HOME='$DEMO_HOME' WAYLAND_DISPLAY='$NESTED_WL' foot --app-id=org.omarchy.claude -c '$DEMO_HOME/.config/foot/foot.ini' -D '$DEMO_HOME/Work/payments-api' bash -c '
printf \"\033[1;33m╭──────────────────────────────────────────────────────────────────╮\033[0m\n\"
printf \"\033[1;33m│\033[0m  \033[1;37mClaude Code\033[0m  \033[36m~/Work/payments-api\033[0m  \033[32m● Running\033[0m                    \033[1;33m│\033[0m\n\"
printf \"\033[1;33m╰──────────────────────────────────────────────────────────────────╯\033[0m\n\n\"
printf \"\033[33m❯\033[0m Make Stripe webhook retries idempotent under concurrent transactions\n\n\"
printf \"\033[36m●\033[0m Updated \033[1;37msrc/stripe_webhooks.sql\033[0m with \033[33mON CONFLICT DO NOTHING\033[0m\n\"
printf \"\033[36m●\033[0m Running \033[33mcargo test --workspace stripe_webhook_idempotency\033[0m\n\n\"
printf \"  test webhooks::duplicate_delivery_is_noop ... \033[32mok\033[0m\n\"
printf \"  test webhooks::concurrent_tx_serialization ... \033[32mok\033[0m\n\"
printf \"  test webhooks::replay_window_tolerance     ... \033[32mok\033[0m\n\"
printf \"  test webhooks::hmac_constant_time_verify   ... \033[32mok\033[0m\n\n\"
printf \"  \033[1;32mtest result: ok. 48 passed; 0 failed; finished in 0.18s\033[0m\n\n\"
printf \"\033[32m✓\033[0m Ready for review. Press Enter to commit or continue...\n\"
exec sleep 120
']==], { workspace = \"2 silent\" })" >/dev/null 2>&1 || true

# Workspace 1: Sleek floating Afterglow benchmark terminal on the left
"${NRUN[@]}" hyprctl -i "$NESTED_HIS" dispatch "hl.dsp.exec_cmd([==[HOME='$DEMO_HOME' WAYLAND_DISPLAY='$NESTED_WL' foot -c '$DEMO_HOME/.config/foot/foot.ini' -D '$DEMO_HOME/Work/vulkan-stage' bash -c '
printf \"\033[1;33m~/Work/vulkan-stage\033[0m  \033[36mmain\033[0m\n\"
printf \"\033[33m❯\033[0m blood test --release\n\n\"
printf \"  \033[32mok\033[0m: check · 0 lint · 11 passed (14 ms)\n\n\"
printf \"\033[33m❯\033[0m omarchy-recall bench-suite\n\n\"
printf \"  \033[2mquery              cands  hits    p50\033[0m\n\"
printf \"  \033[2m----------------- ------ ----- -------\033[0m\n\"
printf \"  bloodshot           1801    25  \033[1;33m115 us\033[0m\n\"
printf \"  omarchy theme       6308    25  \033[1;33m322 us\033[0m\n\"
printf \"  @agy bloodshot        93     2   \033[1;33m20 us\033[0m\n\"
printf \"  f:hyprland          6350    25  \033[1;33m198 us\033[0m\n\n\"
printf \"\033[33m❯\033[0m \033[2mcat src/present_queue.blood\033[0m\n\"
printf \"\033[36m/// Wayland presentation pacing queue\033[0m\n\"
printf \"\033[35mpub struct\033[0m \033[1;33mFramePacer\033[0m {\n\"
printf \"    \033[35mpub\033[0m target_hz: \033[36mu32\033[0m\n\"
printf \"    \033[35mpub\033[0m jitter_budget_us: \033[36mu64\033[0m\n\"
printf \"}\n\"
exec sleep 120
']==], { workspace = \"1\", float = true, size = \"540 430\", move = \"36 62\" })" >/dev/null 2>&1 || true

# Discover the live Workspace 2 Claude terminal address and wire it into live-fixture.json
# so pressing Enter on "Stripe webhook idempotency" executes REAL hl.dsp.focus to Workspace 2!
WS2_ADDR=""
for _ in $(seq 1 40); do
  WS2_ADDR=$("${NRUN[@]}" hyprctl -i "$NESTED_HIS" -j clients 2>/dev/null \
    | jq -r '.[] | select(.class == "org.omarchy.claude") | .address' | head -n 1 || true)
  [[ -n $WS2_ADDR ]] && break
  sleep 0.1
done
if [[ -n $WS2_ADDR ]]; then
  python3 - "$DEMO_HOME/live-fixture.json" "$WS2_ADDR" <<'PY'
import json, sys
p, addr = sys.argv[1], sys.argv[2]
with open(p, "r", encoding="utf-8") as f:
    data = json.load(f)
for item in data.get("items", []):
    if item.get("key") == "herdr:w1:p1":
        item["action"] = "focus-window"
        item["target_id"] = addr
        item["pane_id"] = ""
with open(p, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
PY
  echo "    Wired live WS2 Claude pane: $WS2_ADDR"
fi

SHELL_READY=0
for _ in $(seq 1 100); do
  if [[ "$("${NRUN[@]}" omarchy-shell shell ping 2>/dev/null || true)" == "ok" ]]; then
    if "${NRUN[@]}" omarchy-shell shell listPlugins 2>/dev/null | grep -q '"id":"shawn.recall".*"enabled":true'; then
      SHELL_READY=1
      break
    fi
  fi
  sleep 0.15
done
if (( !SHELL_READY )); then
  echo "ERROR: nested omarchy-shell did not register shawn.recall." >&2
  tail -n 60 "$WORK/qs.log" >&2 || true
  exit 1
fi
sleep 2.2

echo "==> [capture 3/4] Recording zero-drift HiDPI frames with 4 real completed OS actions..."
REC_STOP="$WORK/stop_rec"
FRAMES_TSV="$WORK/frames.tsv"
EVENTS_TSV="$WORK/events.tsv"
SHOTS_TSV="$WORK/shots.tsv"
FIRST_FRAME_FILE="$WORK/t0_ms"
: > "$FRAMES_TSV"
: > "$EVENTS_TSV"
: > "$SHOTS_TSV"

(
  idx=0
  while [[ ! -f "$REC_STOP" ]]; do
    idx=$(( idx + 1 ))
    out=$(printf '%s/c_%05d.jpg' "$CAP_DIR" "$idx")
    ts_ms=$(date +%s%3N)
    if "${NRUN[@]}" grim -t jpeg -q 96 "$out" 2>/dev/null; then
      [[ -f "$FIRST_FRAME_FILE" ]] || printf '%s\n' "$ts_ms" > "$FIRST_FRAME_FILE"
      printf '%s\t%s\n' "$ts_ms" "$out" >> "$FRAMES_TSV"
    else
      break
    fi
  done
) &
REC_PID=$!

for _ in $(seq 1 80); do
  [[ -f "$FIRST_FRAME_FILE" ]] && break
  sleep 0.05
done
T0_MS=$(cat "$FIRST_FRAME_FILE")

mark() {
  local now_ms
  now_ms=$(date +%s%3N)
  printf '%s\t%s\n' $(( now_ms - T0_MS )) "$1" >> "$EVENTS_TSV"
}

mark_asset() {
  local now_ms
  now_ms=$(date +%s%3N)
  printf '%s\t%s\n' "$now_ms" "$1" >> "$SHOTS_TSV"
}

summon_recall() {
  "${NRUN[@]}" omarchy-shell shell toggle shawn.recall '{}' >/dev/null 2>&1 || true
  for _ in $(seq 1 40); do
    "${NRUN[@]}" hyprctl -i "$NESTED_HIS" -j layers 2>/dev/null | grep -q 'omarchy-recall' && return 0
    sleep 0.05
  done
  return 1
}

# ── BEAT 0: Clean vibrant Afterglow desktop on Workspace 1 (0.0s -> 1.1s) ──
mark "desktop_open"
sleep 1.10

# ── BEAT 1: Summon Recall -> step to live Claude agent -> PRESS ENTER -> Hyprland slides to Workspace 2! ──
mark "summon_recall"
summon_recall
sleep 0.65
mark_asset "$ASSETS_DIR/recall-overview.png"
sleep 0.55
mark "live_step_1"
"${NRUN[@]}" wtype -k Down
sleep 0.85
mark "action_jump_live"
"${NRUN[@]}" wtype -k Return
sleep 1.35

# ── BEAT 2: Summon Recall over WS2 -> search "stripe" -> Quick Look SQL -> Ctrl+K -> Show in Files (REAL FOLIO!) ──
mark "summon_2"
summon_recall
sleep 0.35
mark "type_stripe"
"${NRUN[@]}" wtype -d 48 "stripe"
sleep 0.60
for _ in 1 2 3 4; do
  "${NRUN[@]}" wtype -k Down
  sleep 0.20
done
mark "quicklook_sql"
"${NRUN[@]}" wtype -k Down
sleep 0.90
mark "open_files_menu"
"${NRUN[@]}" wtype -M ctrl k -m ctrl
sleep 0.45
# Actions on file: Open (0), Copy Path (1), Open in Terminal (2), Show in Files (3)
for _ in 1 2 3; do
  "${NRUN[@]}" wtype -k Down
  sleep 0.14
done
sleep 0.25
mark "action_open_folio"
"${NRUN[@]}" wtype -k Return
# Let real Omarchy Folio file manager launch & display ~/Work/payments-api/src!
sleep 1.65

# ── BEAT 3: Clean Workspace 3 -> Summon Recall -> "fil" -> Tab -> [Files x] -> "bindings" -> PRESS ENTER -> REAL OMARCHY PLAIN! ──
"${NRUN[@]}" hyprctl -i "$NESTED_HIS" dispatch workspace 3 >/dev/null 2>&1 || true
sleep 0.30
mark "summon_3"
summon_recall
sleep 0.35
mark "type_fil"
"${NRUN[@]}" wtype -d 58 "fil"
sleep 0.50
mark "press_tab"
"${NRUN[@]}" wtype -k Tab
sleep 0.35
"${NRUN[@]}" wtype -d 45 "bindings"
sleep 0.55
mark_asset "$ASSETS_DIR/recall-search.png"
sleep 0.60
mark "action_open_plain"
"${NRUN[@]}" wtype -k Return
# Let real Omarchy Plain editor launch & open ~/.config/hypr/bindings.lua cleanly on WS3!
sleep 1.65

# ── BEAT 4: Clean Workspace 4 -> Summon Recall -> Ctrl+P Scope Picker -> OpenCode WAL -> Claude + Ctrl+K -> Open in Terminal! ──
"${NRUN[@]}" hyprctl -i "$NESTED_HIS" dispatch workspace 4 >/dev/null 2>&1 || true
sleep 0.30
mark "summon_4"
summon_recall
sleep 0.35
mark "open_scopes"
"${NRUN[@]}" wtype -M ctrl p -m ctrl
sleep 0.50
mark_asset "$ASSETS_DIR/recall-scopes.png"
sleep 0.45
for _ in 1 2 3 4 5 6 7 8 9 10; do
  "${NRUN[@]}" wtype -k Down
  sleep 0.065
done
sleep 0.18
mark "select_opencode"
"${NRUN[@]}" wtype -k Return
sleep 0.25
"${NRUN[@]}" wtype -d 52 "wal"
sleep 0.90

# Beat 5: Switch to claude: -> Ctrl+K Actions -> Open in Terminal -> PRESS ENTER -> REAL FOOT TERMINAL IN ~/Work/vulkan-stage!
mark "open_actions"
"${NRUN[@]}" wtype -k Escape
sleep 0.14
"${NRUN[@]}" wtype -k BackSpace
sleep 0.14
"${NRUN[@]}" wtype -d 38 "claude:"
sleep 0.48
"${NRUN[@]}" wtype -M ctrl k -m ctrl
sleep 0.48
mark_asset "$ASSETS_DIR/recall-actions.png"
sleep 0.38
# Actions on Claude row: Jump (0), Copy Message (1), Open in Terminal (2)
"${NRUN[@]}" wtype -k Down
sleep 0.22
"${NRUN[@]}" wtype -k Down
sleep 0.30
mark "action_open_terminal"
"${NRUN[@]}" wtype -k Return
# Let fresh Afterglow foot terminal open directly in ~/Work/vulkan-stage on WS4!
sleep 1.45
mark "footage_end"

touch "$REC_STOP"
wait "$REC_PID" 2>/dev/null || true
REC_PID=""

echo "==> [capture 4/4] Assembling zero-drift 60fps master raw.mkv, README assets, and beats.json..."
RAW_MKV="$FOOTAGE_DIR/raw.mkv"
python3 - "$FRAMES_TSV" "$EVENTS_TSV" "$SHOTS_TSV" "$T0_MS" "$RAW_MKV" "$FOOTAGE_DIR/beats.json" "$WORK/concat.txt" <<'PY'
import json, os, subprocess, sys

frames_tsv, events_tsv, shots_tsv, t0_s, raw_mkv, out_json, concat_txt = sys.argv[1:8]
t0 = int(t0_s)

frames = []
with open(frames_tsv, "r", encoding="utf-8") as f:
    for ln in f:
        ts_s, path = ln.rstrip("\n").split("\t", 1)
        if os.path.isfile(path) and os.path.getsize(path) > 10000:
            frames.append((int(ts_s), path))

if len(frames) < 5:
    raise SystemExit(f"Too few captured frames: {len(frames)}")

with open(concat_txt, "w", encoding="utf-8") as out:
    for i, (ts, p) in enumerate(frames):
        out.write(f"file '{p}'\n")
        dt = max(0.016, (frames[i + 1][0] - ts) / 1000.0) if i + 1 < len(frames) else 0.05
        out.write(f"duration {dt:.4f}\n")
    out.write(f"file '{frames[-1][1]}'\n")

subprocess.run([
    "ffmpeg", "-y", "-loglevel", "error",
    "-f", "concat", "-safe", "0", "-i", concat_txt,
    "-r", "60", "-c:v", "libx264", "-preset", "fast", "-crf", "10", "-pix_fmt", "yuv420p",
    raw_mkv,
], check=True)

with open(shots_tsv, "r", encoding="utf-8") as f:
    for ln in f:
        ts_s, out_png = ln.rstrip("\n").split("\t", 1)
        target_ts = int(ts_s)
        best = min(frames, key=lambda item: abs(item[0] - target_ts))[1]
        subprocess.run([
            "ffmpeg", "-y", "-loglevel", "error", "-i", best,
            "-vf", "scale=1920:1080:flags=lanczos", out_png,
        ], check=True)

t_first = frames[0][0]
events = {}
event_list = []
with open(events_tsv, "r", encoding="utf-8") as f:
    for ln in f:
        rel_ms_s, name = ln.rstrip("\n").split("\t", 1)
        sec = round(max(0.0, (t0 + int(rel_ms_s) - t_first) / 1000.0), 3)
        events[name] = sec
        event_list.append({"name": name, "t": sec})

probe = json.loads(subprocess.check_output([
    "ffprobe", "-v", "error", "-select_streams", "v:0",
    "-show_entries", "stream=width,height:format=duration",
    "-of", "json", raw_mkv
], text=True))
stream = probe["streams"][0]
actual_dur = round(float(probe["format"]["duration"]), 3)

payload = {
    "width": int(stream["width"]),
    "height": int(stream["height"]),
    "captured_frames": len(frames),
    "duration": actual_dur,
    "events": events,
    "timeline": event_list,
}
with open(out_json, "w", encoding="utf-8") as f:
    json.dump(payload, f, indent=2)
print(json.dumps(payload, indent=2))
PY
