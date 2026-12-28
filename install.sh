#!/usr/bin/env bash
# Clean installer for Omarchy Recall (GitHub Release tarball or local repo build).
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/shawnyeager/omarchy-recall/main/install.sh | bash
#   ./install.sh --version v0.2.0
#   ./install.sh --from-local [--no-binding]
#   omarchy-recall-setup [--no-binding]      # after installing the Arch package

set -euo pipefail

REPO="${OMARCHY_RECALL_REPO:-shawnyeager/omarchy-recall}"
PLUGIN_ID="shawn.recall"
BIN_DIR="${HOME}/.local/bin"
PLUGIN_DIR="${HOME}/.config/omarchy/plugins/${PLUGIN_ID}"
BINDINGS_FILE="${HOME}/.config/hypr/bindings.lua"
PKG_DIR="/usr/share/omarchy-recall"

VERSION="latest"
FROM_LOCAL=0
ADD_BINDING=1
PACKAGED=0
[[ $(realpath -- "${BASH_SOURCE[0]:-.}") == "$PKG_DIR/install.sh" ]] && PACKAGED=1

while (($#)); do
  case "$1" in
    --version)
      VERSION="${2:?--version requires a tag like v0.2.0}"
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

command -v python3 >/dev/null 2>&1 || die "python3 is required."
command -v wl-copy >/dev/null 2>&1 || warn "wl-copy not found on PATH; copying will not work."

mkdir -p "$BIN_DIR"
TMPDIR_WORK=$(mktemp -d)
trap 'rm -rf "$TMPDIR_WORK"' EXIT

install_plugin_tree() {
  local src_plugin=$1
  local slot=$2

  [[ -L $PLUGIN_DIR ]] && rm "$PLUGIN_DIR"   # left by the Arch package
  mkdir -p "$PLUGIN_DIR/i18n"
  cp -a "$src_plugin/i18n/." "$PLUGIN_DIR/i18n/"

  # Deploy QML into a fresh versioned subdirectory BEFORE updating manifest.json
  # so a running omarchy-shell compiles fresh QML bytecode with zero restart.
  rm -rf "${PLUGIN_DIR:?}/${slot}"
  mkdir -p "$PLUGIN_DIR/$slot"
  cp -a "$src_plugin/qml/." "$PLUGIN_DIR/$slot/"

  sed "s|qml/RecallOverlay.qml|${slot}/RecallOverlay.qml|" "$src_plugin/manifest.json" > "$PLUGIN_DIR/manifest.json"

  # Prune previous QML slots cleanly once manifest points at the new slot.
  for old in "$PLUGIN_DIR"/*; do
    local base
    base=$(basename "$old")
    if [[ -d $old && $base != "i18n" && $base != "$slot" ]]; then
      rm -rf "$old"
    fi
  done
}

if (( PACKAGED )); then
  # pacman owns the files; this user only needs links to them.
  say "Linking the packaged binaries and plugin into your home..."
  ln -sf /usr/bin/omarchy-recall{,-open,-live} "$BIN_DIR/"
  mkdir -p "$(dirname "$PLUGIN_DIR")"
  rm -rf "$PLUGIN_DIR"
  ln -s "$PKG_DIR/plugin" "$PLUGIN_DIR"
elif (( FROM_LOCAL )); then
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
    LATEST_URL=$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/${REPO}/releases/latest")
    VERSION="${LATEST_URL##*/}"
    [[ $VERSION == v* ]] || die "Could not resolve latest release tag for ${REPO}."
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
  omarchy plugin validate "$(realpath "$PLUGIN_DIR")"
  if command -v omarchy-shell >/dev/null 2>&1; then
    omarchy-shell -q shell rescanPlugins >/dev/null 2>&1 || true
  fi
  if ! omarchy plugin enable "$PLUGIN_ID" >/dev/null 2>&1; then
    # Offline / TTY fallback when omarchy-shell IPC isn't running yet
    if [[ -f $SHELL_JSON ]]; then
      python3 - "$SHELL_JSON" "$PLUGIN_ID" <<'PY'
import json, os, sys
path, plugin = os.path.realpath(sys.argv[1]), sys.argv[2]
with open(path) as f:
    shell = json.load(f)
plugins = shell.setdefault("plugins", [])
if not any(p.get("id") == plugin for p in plugins):
    plugins.append({"id": plugin})
    with open(path + ".recall", "w") as f:
        json.dump(shell, f, indent=2)
    os.replace(path + ".recall", path)
PY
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

if (( ! PACKAGED )) && [[ ":$PATH:" != *":$BIN_DIR:"* ]]; then
  warn "$BIN_DIR is not on your PATH. Add: export PATH=\"\$HOME/.local/bin:\$PATH\""
fi

say "Omarchy Recall is ready. Press Super + Shift + R to launch."
