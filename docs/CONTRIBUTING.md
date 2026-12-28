# Development, Packaging & Zero-PII Demo Pipeline

## Building from Source

Dependencies:
- [Blood](https://github.com/anomalyco/bloodshot) (`0.0.23+`, with `BLOOD` and `BLOOD_STD_STORE` set if not on `PATH`)
- `libsqlite3` (linked directly by Blood's native FFI via `package.blood`)
- Runtime helpers: `jq`, `python3`, `wl-copy`, `sqlite3`

```bash
blood check
blood lint
blood test --release
blood build --release --opt 3 --lto thin

# Install locally (binaries + versioned Quickshell plugin + binding + reload)
./install.sh --from-local
```

---

## Release & Tagging Workflow

```bash
# 1. Check, lint, test, build, validate plugin manifest, and create dist/ tarball + SHA256SUMS
./scripts/release.sh 0.1.0

# 2. Create annotated SemVer tag locally
./scripts/release.sh 0.1.0 --tag

# 3. Push tag and publish GitHub Release with release notes extracted from CHANGELOG.md
./scripts/release.sh 0.1.0 --publish
```

Pushing any `v*` tag also triggers [`.github/workflows/release.yml`](../.github/workflows/release.yml).

### Arch Linux / `omarchy-pkgs`

[`packaging/PKGBUILD`](../packaging/PKGBUILD) packages `omarchy-recall`, `omarchy-recall-open`, `omarchy-recall-live`, and the Quickshell plugin tree for Arch Linux / `makepkg -si`.

---

## Zero-PII Demo & Screenshot Capture

Never capture screenshots or videos against your real `$HOME` transcripts or live desktop. Recall spawns an isolated nested Hyprland compositor silently on Omarchy's hidden agent workspace (`special:agent silent`), runs the real Omarchy shell (`quickshell -n -p /usr/share/omarchy/shell`) with Omarchy's Afterglow (Retro 82) theme and synthetic data, drives real `wtype` keystrokes, and captures real compositor frames via `grim`:

```bash
# Generates 4 clean 1080p README screenshots (assets/recall-*.png)
# and a 1080p 30 fps feature walkthrough (demo-out/demo.mp4 + demo-out/demo.gif)
./scripts/record-demo.sh
```

`omarchy-recall-live` honors `RECALL_LIVE_FIXTURE`, and `RecallOverlay.qml` honors `RECALL_BIN` / `RECALL_OPEN_BIN` / `RECALL_LIVE_BIN` when `HOME` points to the sandbox, guaranteeing zero real transcripts, filenames, or live panes can ever leak.
