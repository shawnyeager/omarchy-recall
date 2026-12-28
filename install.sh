#!/usr/bin/env bash
# Clean installer for Omarchy Recall (GitHub Release tarball or local repo build).
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/shawnyeager/omarchy-recall/main/install.sh | bash
#   ./install.sh --version v0.1.0
#   ./install.sh --from-local [--no-binding]

set -euo pipefail

REPO="${OMARCHY_RECALL_REPO:-shawnyeager/omarchy-recall}"
PLUGIN_ID="shawn.recall"
BIN_DIR="${HOME}/.local/bin"
PLUGIN_DIR="${HOME}/.config/omarchy/plugins/${PLUGIN_ID}"
BINDINGS_FILE="${HOME}/.config/hypr/bindings.lua"

VERSION="latest"
FROM_LOCAL=0
ADD_BINDING=1

while (($#)); do
  case "$1" in
    --version)
      VERSION="${2:?--version requires a tag like v0.1.0}"
      shift 2
      ;;
    --from-local)
      FROM_LOCAL=1
      shift
      ;;
    --no-binding)
      ADD_BINDING=0
      shift
      ;;
    -h|--help)
      cat <<'USAGE'
Usage: install.sh [options]

Options:
  --version <tag>   Install a specific GitHub Release tag (default: latest)
  --from-local      Build and install from the current local git checkout
  --no-binding      Skip adding Super+Shift+R to ~/.config/hypr/bindings.lua
USAGE
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

[[ $(uname -s) == "Linux" ]] || die "Omarchy Recall requires Linux."
ARCH=$(uname -m)
[[ $ARCH == "x86_64" ]] || die "Prebuilt binaries currently target x86_64 (detected: $ARCH). Use --from-local to build from source."

for dep in jq python3 wl-copy; do
  command -v "$dep" >/dev/null 2>&1 || warn "Optional runtime dependency '$dep' not found on PATH."
done

mkdir -p "$BIN_DIR"
TMPDIR_WORK=$(mktemp -d)
trap 'rm -rf "$TMPDIR_WORK"' EXIT

install_plugin_tree() {
  local src_plugin=$1
  local slot=$2

  mkdir -p "$PLUGIN_DIR/i18n"
  cp -a "$src_plugin/i18n/." "$PLUGIN_DIR/i18n/"

  # Deploy QML into a fresh versioned subdirectory BEFORE updating manifest.json
  # so a running omarchy-shell compiles fresh QML bytecode with zero restart.
  rm -rf "${PLUGIN_DIR:?}/${slot}"
  mkdir -p "$PLUGIN_DIR/$slot"
  cp -a "$src_plugin/qml/." "$PLUGIN_DIR/$slot/"

  local ver="${slot#rel-}"
  ver="${ver#v}"
  [[ $ver =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || ver="0.1.0"

  cat > "$PLUGIN_DIR/manifest.json" <<JSON
{
  "schemaVersion": 1,
  "id": "${PLUGIN_ID}",
  "name": "Recall",
  "version": "${ver}",
  "author": "shawn",
  "description": "Sub-millisecond search across all Omarchy AI agents (live & history), local files, and clipboard powered by Blood.",
  "kinds": ["overlay"],
  "keepLoaded": true,
  "entryPoints": {
    "overlay": "${slot}/RecallOverlay.qml"
  }
}
JSON

  # Prune previous QML slots cleanly once manifest points at the new slot.
  for old in "$PLUGIN_DIR"/*; do
    local base
    base=$(basename "$old")
    if [[ -d $old && $base != "i18n" && $base != "$slot" ]]; then
      rm -rf "$old"
    fi
  done
}

if (( FROM_LOCAL )); then
  SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
  BLOOD_BIN="${BLOOD:-$(command -v blood || true)}"
  [[ -n $BLOOD_BIN && -x $BLOOD_BIN ]] || die "Blood compiler not found. Set BLOOD=/path/to/blood and BLOOD_STD_STORE=/path/to/std-store."
  [[ -d "$SCRIPT_DIR/plugin/qml" ]] || die "Expected plugin/qml in $SCRIPT_DIR."

  say "Building omarchy-recall with Blood (--release --opt 3 --lto thin)..."
  (
    cd "$SCRIPT_DIR"
    "$BLOOD_BIN" build --release --opt 3 --lto thin
  )
  install -m 755 "$SCRIPT_DIR/recall" "$BIN_DIR/omarchy-recall"
  rm -f "$SCRIPT_DIR/recall"
  install -m 755 "$SCRIPT_DIR/omarchy-recall-open" "$BIN_DIR/omarchy-recall-open"
  install -m 755 "$SCRIPT_DIR/omarchy-recall-live" "$BIN_DIR/omarchy-recall-live"

  SLOT="rel-$(date +%Y%m%d%H%M%S)"
  say "Installing Omarchy Quickshell plugin to $PLUGIN_DIR..."
  install_plugin_tree "$SCRIPT_DIR/plugin" "$SLOT"
else
  command -v curl >/dev/null 2>&1 || die "curl is required."
  command -v tar >/dev/null 2>&1 || die "tar is required."
  command -v sha256sum >/dev/null 2>&1 || die "sha256sum is required."

  if [[ $VERSION == "latest" ]]; then
    say "Resolving latest release from github.com/${REPO}..."
    VERSION=$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest" \
      | jq -r '.tag_name // empty')
    [[ -n $VERSION ]] || die "Could not resolve latest release tag for ${REPO}."
  fi

  TARBALL="omarchy-recall-${VERSION}-linux-${ARCH}.tar.gz"
  BASE_URL="https://github.com/${REPO}/releases/download/${VERSION}"

  say "Downloading ${TARBALL} and SHA256SUMS..."
  curl -fsSL "${BASE_URL}/${TARBALL}" -o "$TMPDIR_WORK/${TARBALL}"
  curl -fsSL "${BASE_URL}/SHA256SUMS" -o "$TMPDIR_WORK/SHA256SUMS"

  say "Verifying SHA-256 checksum..."
  ( cd "$TMPDIR_WORK" && grep "  ${TARBALL}\$" SHA256SUMS | sha256sum -c - )

  tar -xzf "$TMPDIR_WORK/${TARBALL}" -C "$TMPDIR_WORK"
  STAGE="$TMPDIR_WORK/omarchy-recall-${VERSION}-linux-${ARCH}"
  [[ -d $STAGE ]] || STAGE="$TMPDIR_WORK"

  say "Installing binaries to $BIN_DIR..."
  install -m 755 "$STAGE/bin/omarchy-recall" "$BIN_DIR/omarchy-recall"
  install -m 755 "$STAGE/bin/omarchy-recall-open" "$BIN_DIR/omarchy-recall-open"
  install -m 755 "$STAGE/bin/omarchy-recall-live" "$BIN_DIR/omarchy-recall-live"

  say "Installing Omarchy Quickshell plugin to $PLUGIN_DIR..."
  install_plugin_tree "$STAGE/plugin" "rel-${VERSION}"
fi

SHELL_JSON="${HOME}/.config/omarchy/shell.json"

if command -v omarchy >/dev/null 2>&1; then
  say "Validating and enabling Omarchy plugin..."
  omarchy plugin validate "$PLUGIN_DIR"
  if command -v omarchy-shell >/dev/null 2>&1; then
    omarchy-shell -q shell rescanPlugins >/dev/null 2>&1 || true
  fi
  if ! omarchy plugin enable "$PLUGIN_ID" >/dev/null 2>&1; then
    # Offline / TTY fallback when omarchy-shell IPC isn't running yet
    if [[ -f $SHELL_JSON ]] && command -v jq >/dev/null 2>&1; then
      if ! jq -e --arg id "$PLUGIN_ID" 'any(.plugins[]?; .id == $id)' "$SHELL_JSON" >/dev/null 2>&1; then
        tmp_sj=$(mktemp)
        jq --arg id "$PLUGIN_ID" '.plugins = ((.plugins // []) + [{"id": $id}])' "$SHELL_JSON" > "$tmp_sj" && mv "$tmp_sj" "$SHELL_JSON"
      fi
    fi
  fi
fi

if (( ADD_BINDING )) && [[ -f $BINDINGS_FILE ]]; then
  if grep -q "shawn\.recall" "$BINDINGS_FILE"; then
    say "Hyprland binding already configured in $BINDINGS_FILE."
  elif grep -q "SUPER + SHIFT + R" "$BINDINGS_FILE"; then
    warn "SUPER + SHIFT + R is already bound in $BINDINGS_FILE; skipping automatic edit."
    echo '  Add manually: o.bind("SUPER + SHIFT + R", "Recall", { panel = "shawn.recall" })'
  else
    say "Adding Super + Shift + R binding to $BINDINGS_FILE..."
    printf '\n-- Omarchy Recall\no.bind("SUPER + SHIFT + R", "Recall", { panel = "shawn.recall" })\n' >> "$BINDINGS_FILE"
  fi
fi

say "Building initial local search index..."
"$BIN_DIR/omarchy-recall" index

if command -v omarchy-shell >/dev/null 2>&1; then
  say "Reloading Omarchy shell plugins..."
  omarchy-shell shell reloadPlugins >/dev/null 2>&1 || true
fi

if [[ ":$PATH:" != *":$BIN_DIR:"* ]]; then
  warn "$BIN_DIR is not on your PATH. Add: export PATH=\"\$HOME/.local/bin:\$PATH\""
fi

say "Omarchy Recall is ready. Press Super + Shift + R to launch."
