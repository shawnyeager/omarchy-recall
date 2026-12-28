# Development & Packaging

## Building from Source

Dependencies:
- [Blood](https://github.com/anomalyco/bloodshot) (`0.0.23+`, with `BLOOD` and `BLOOD_STD_STORE` set if not on `PATH`)
- `libsqlite3` (linked directly by Blood's native FFI via `package.blood`)
- Runtime helpers: `python3` (standard library only) and `wl-copy`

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
./scripts/release.sh 0.4.0

# 2. Create annotated SemVer tag locally
./scripts/release.sh 0.4.0 --tag

# 3. Push tag and publish GitHub Release with release notes extracted from CHANGELOG.md
./scripts/release.sh 0.4.0 --publish
```

Set the new version in `package.blood`, `plugin/manifest.json`, and `packaging/PKGBUILD`, and add a `CHANGELOG.md` section first; the script stops if any of them disagree. [`validate.yml`](../.github/workflows/validate.yml) checks scripts, JSON, and the C bridge on every push to `main` and pull request.

### Arch Linux

```bash
cd packaging && makepkg -si
omarchy-recall-setup    # as your user: enables the plugin, adds the binding, builds the index
```

Each user runs `omarchy-recall-setup` once. After an upgrade, run `omarchy restart shell` to load the new overlay. Before `pacman -R omarchy-recall-bin`, run `omarchy-recall-remove`.

---

## Testing Without Real Data

Never capture screenshots or videos against your real `$HOME` transcripts or live desktop. Point `HOME` at a throwaway directory of synthetic sessions, set `RECALL_LIVE_FIXTURE` to a JSON file so `omarchy-recall-live` skips the real probe, and set `RECALL_BIN` / `RECALL_OPEN_BIN` / `RECALL_LIVE_BIN` to point `RecallOverlay.qml` at your build.
