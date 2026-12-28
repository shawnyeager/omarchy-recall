#!/usr/bin/env bash
# Reproducible SemVer release builder & tagger for Omarchy Recall.
#
# Usage:
#   ./scripts/release.sh 0.1.0             # validate, test, build dist/ tarball + SHA256SUMS
#   ./scripts/release.sh 0.1.0 --tag       # also create annotated git tag v0.1.0
#   ./scripts/release.sh 0.1.0 --publish   # tag, push, and create GitHub Release via gh

set -euo pipefail

VERSION="${1:-}"
[[ $VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.]+)?$ ]] || {
  echo "Usage: $0 <semver> [--tag | --publish]" >&2
  exit 2
}
shift
MODE="build"
while (($#)); do
  case "$1" in
    --tag) MODE="tag" ;;
    --publish) MODE="publish" ;;
    *) echo "Unknown flag: $1" >&2; exit 2 ;;
  esac
  shift
done

TAG="v${VERSION}"
ARCH="$(uname -m)"
ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BLOOD_BIN="${BLOOD:-$(command -v blood || true)}"
if [[ -z $BLOOD_BIN ]]; then
  for cand in "$HOME"/Work/bloodshot/.toolchain/blood-*/bin/blood; do
    [[ -x $cand ]] && { BLOOD_BIN="$cand"; break; }
  done
fi
if [[ -z ${BLOOD_STD_STORE:-} && -n $BLOOD_BIN && -d "$(dirname "$BLOOD_BIN")/std-store" ]]; then
  export BLOOD_STD_STORE="$(dirname "$BLOOD_BIN")/std-store"
fi

say() { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

[[ -x $BLOOD_BIN ]] || die "Blood compiler not found at $BLOOD_BIN"
[[ -d "$ROOT_DIR/plugin/qml" ]] || die "Missing plugin/qml directory in repo"

cd "$ROOT_DIR"

say "1/6 Checking Blood sources, lint, and release unit tests..."
"$BLOOD_BIN" check
"$BLOOD_BIN" lint
"$BLOOD_BIN" test --release

say "2/6 Checking shell & Python scripts..."
bash -n install.sh uninstall.sh omarchy-recall-open scripts/release.sh scripts/demo-sandbox.sh scripts/record-demo.sh
python3 -m py_compile omarchy-recall-live

say "3/6 Building optimized release binary (--release --opt 3 --lto thin)..."
"$BLOOD_BIN" build --release --opt 3 --lto thin
[[ -x "$ROOT_DIR/recall" ]] || die "Expected built binary at $ROOT_DIR/recall"

say "4/6 Staging release tarball for ${TAG} (${ARCH})..."
DIST_DIR="$ROOT_DIR/dist"
STAGE_NAME="omarchy-recall-${TAG}-linux-${ARCH}"
STAGE_DIR="$DIST_DIR/$STAGE_NAME"
rm -rf "$STAGE_DIR" "$DIST_DIR/${STAGE_NAME}.tar.gz"
mkdir -p "$STAGE_DIR/bin" "$STAGE_DIR/plugin/qml" "$STAGE_DIR/plugin/i18n"

install -m 755 "$ROOT_DIR/recall" "$STAGE_DIR/bin/omarchy-recall"
rm -f "$ROOT_DIR/recall"
install -m 755 "$ROOT_DIR/omarchy-recall-open" "$STAGE_DIR/bin/omarchy-recall-open"
install -m 755 "$ROOT_DIR/omarchy-recall-live" "$STAGE_DIR/bin/omarchy-recall-live"
cp -a "$ROOT_DIR/plugin/qml/." "$STAGE_DIR/plugin/qml/"
cp -a "$ROOT_DIR/plugin/i18n/." "$STAGE_DIR/plugin/i18n/"
install -m 644 "$ROOT_DIR/LICENSE" "$STAGE_DIR/LICENSE"
install -m 644 "$ROOT_DIR/README.md" "$STAGE_DIR/README.md"

cat > "$STAGE_DIR/plugin/manifest.json" <<JSON
{
  "schemaVersion": 1,
  "id": "shawn.recall",
  "name": "Recall",
  "version": "${VERSION}",
  "author": "shawn",
  "description": "Sub-millisecond search across all Omarchy AI agents (live & history), local files, and clipboard powered by Blood.",
  "kinds": ["overlay"],
  "keepLoaded": true,
  "entryPoints": {
    "overlay": "qml/RecallOverlay.qml"
  }
}
JSON

if command -v omarchy >/dev/null 2>&1; then
  say "5/6 Validating staged Omarchy plugin manifest..."
  omarchy plugin validate "$STAGE_DIR/plugin"
fi

say "6/6 Packing tarball and SHA256SUMS..."
tar -C "$DIST_DIR" -czf "$DIST_DIR/${STAGE_NAME}.tar.gz" "$STAGE_NAME"
(
  cd "$DIST_DIR"
  sha256sum "${STAGE_NAME}.tar.gz" > SHA256SUMS
)
rm -rf "$STAGE_DIR"
ls -lh "$DIST_DIR/${STAGE_NAME}.tar.gz" "$DIST_DIR/SHA256SUMS"
cat "$DIST_DIR/SHA256SUMS"

if [[ $MODE == "tag" || $MODE == "publish" ]]; then
  git rev-parse "$TAG" >/dev/null 2>&1 && die "Git tag $TAG already exists."
  git tag -a "$TAG" -m "Omarchy Recall ${TAG}"
  say "Created annotated tag ${TAG}."
fi

if [[ $MODE == "publish" ]]; then
  command -v gh >/dev/null 2>&1 || die "gh CLI required for --publish"
  git push origin HEAD --tags
  NOTES_FILE=$(mktemp)
  trap 'rm -f "$NOTES_FILE"' EXIT
  awk -v ver="## [${VERSION}]" '
    index($0, ver) == 1 { show = 1; next }
    show && /^## \[/ { exit }
    show { print }
  ' "$ROOT_DIR/CHANGELOG.md" > "$NOTES_FILE"
  [[ -s $NOTES_FILE ]] || printf 'Omarchy Recall %s\n' "$TAG" > "$NOTES_FILE"
  gh release create "$TAG" \
    "$DIST_DIR/${STAGE_NAME}.tar.gz" \
    "$DIST_DIR/SHA256SUMS" \
    --title "Omarchy Recall ${TAG}" \
    --notes-file "$NOTES_FILE"
  say "Published GitHub Release ${TAG}."
fi
