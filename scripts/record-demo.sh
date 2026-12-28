#!/usr/bin/env bash
# End-to-end real nested-Hyprland + programmatic Chrome 60fps launch film studio.
#
#   1. Captures clean 2400x1350 HiDPI real Omarchy Afterglow footage + supersampled
#      1920x1080 README screenshots (zero PII, hidden special:agent workspace).
#   2. Renders the 1080p60 marketing film, social GIF, synced audio, and QA contact
#      sheet via video-project/render.mjs (Inter Variable, frosted 3D keycaps,
#      spring camera choreography, and animated closing lockup).
#
# Usage:
#   ./scripts/record-demo.sh [out_dir]

set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
OUT_DIR="${1:-$ROOT_DIR/demo-out}"

"$ROOT_DIR/video-project/capture.sh"
node "$ROOT_DIR/video-project/render.mjs" "$OUT_DIR"
ls -lh "$OUT_DIR/demo.mp4" "$OUT_DIR/demo.gif" "$ROOT_DIR/assets"/recall-*.png
