# Omarchy Recall Launch Film (`video-project/`)

Reproducible programmatic video project for the Omarchy Recall launch film (`1920x1080 @ 60fps`).

## Pipeline

1. **HiDPI Real-Desktop Capture (`capture.sh`)** — Spawns an isolated `2400x1350 @ 1.5x` nested Hyprland compositor on Omarchy's hidden `special:agent` workspace running the genuine Omarchy shell (`afterglow` / Retro 82 theme, `3-the-canyon.webp`), zero-PII sandbox data, and real `wtype` keystrokes. Saves `footage/raw.mkv`, `footage/beats.json`, and supersampled `1920x1080` README screenshots in `../assets/`.
2. **Programmatic 60fps Compositor (`scene.html` + `engine.js` + `render.mjs`)** — Renders every frame as a pure function of time `t` inside headless Chrome (Inter Variable editorial super-titles, frosted 3D hardware keycaps, smooth spring camera choreography, blur-through transition, and animated closing lockup).
3. **Synced Soundscape (`audio.py`)** — Generates subtle tactile UI clicks, transitions, and a warm low-passed harmonic bed normalized to `-14 LUFS / -1.2 dBTP`.

## One-Line Rebuild

```bash
# Re-capture fresh real-desktop footage + re-render 1080p60 MP4 & GIF:
./scripts/record-demo.sh

# Re-render copy, pacing, camera, or end-card edits ONLY (no re-capture, ~10s):
node video-project/render.mjs demo-out
```

## Where to Edit

- **Copy, camera curves, timing, keycap pulses:** `video-project/engine.js`
- **Typography, keycap styling, closing lockup layout:** `video-project/scene.html`
- **Soundscape & UI foley mix:** `video-project/audio.py`
- **Synthetic sessions / live agents / theme:** `scripts/demo-sandbox.sh` and `video-project/capture.sh`
