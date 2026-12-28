#!/usr/bin/env bash
# Non-destructive uninstaller for Omarchy Recall.
set -euo pipefail

BIN_DIR="${HOME}/.local/bin"
PLUGIN_DIR="${HOME}/.config/omarchy/plugins/shawn.recall"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/omarchy-recall"
BINDINGS_FILE="${HOME}/.config/hypr/bindings.lua"

say() { printf '\033[1;36m==>\033[0m %s\n' "$*"; }

say "Removing binaries from $BIN_DIR..."
rm -f "$BIN_DIR/omarchy-recall" "$BIN_DIR/omarchy-recall-open" "$BIN_DIR/omarchy-recall-live"

if command -v omarchy >/dev/null 2>&1; then
  say "Disabling Omarchy plugin..."
  omarchy plugin disable shawn.recall >/dev/null 2>&1 || true
fi

say "Removing plugin directory $PLUGIN_DIR..."
rm -rf "$PLUGIN_DIR"

say "Removing local index cache $CACHE_DIR..."
rm -rf "$CACHE_DIR"

if command -v omarchy-shell >/dev/null 2>&1; then
  say "Reloading Omarchy shell plugins..."
  omarchy-shell shell reloadPlugins >/dev/null 2>&1 || true
fi

if [[ -f $BINDINGS_FILE ]] && grep -q "shawn\.recall" "$BINDINGS_FILE"; then
  say "Note: remove the shawn.recall binding line from $BINDINGS_FILE when convenient."
fi

say "Omarchy Recall uninstalled cleanly."
