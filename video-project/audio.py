#!/usr/bin/env python3
"""
Synthesizes a restrained, clean UI soundscape + warm low-passed harmonic bed
synchronized to video-project/footage/beats.json, then loudness-normalizes to
-14 LUFS / -1.2 dBTP via ffmpeg.

Note: Agents cannot audition audio; flag final mix for a quick human ear-check.
"""
import json
import math
import os
import struct
import subprocess
import sys

SR = 48000


def add_click(buf, t_sec, amp=0.14, freq=1850.0, decay=0.016):
    i0 = int(t_sec * SR)
    n = int(decay * 5 * SR)
    for k in range(n):
        idx = i0 + k
        if idx < 0 or idx >= len(buf):
            continue
        dt = k / SR
        env = math.exp(-dt / decay)
        sig = (
            math.sin(2 * math.pi * freq * dt) * 0.65
            + math.sin(2 * math.pi * (freq * 0.42) * dt) * 0.35
        )
        buf[idx] += amp * env * sig


def add_whoosh(buf, t_sec, dur=0.34, amp=0.07):
    i0 = int(t_sec * SR)
    n = int(dur * SR)
    seed = 1337
    lp = 0.0
    for k in range(n):
        idx = i0 + k
        if idx < 0 or idx >= len(buf):
            continue
        u = k / max(1, n - 1)
        env = math.sin(math.pi * u) ** 1.8
        # Deterministic LCG white noise -> smooth moving low-pass filter
        seed = (1103515245 * seed + 12345) & 0x7FFFFFFF
        wn = (seed / 0x7FFFFFFF) * 2.0 - 1.0
        alpha = 0.025 + 0.08 * math.sin(math.pi * u)
        lp = lp + alpha * (wn - lp)
        buf[idx] += amp * env * lp


def add_chord_bloom(buf, t_sec, dur=3.4, amp=0.11):
    # Warm Dmaj9 harmonic bloom (D3, A3, E4, F#4, C#5)
    freqs = [146.83, 220.00, 329.63, 369.99, 554.37]
    weights = [0.34, 0.28, 0.18, 0.12, 0.08]
    i0 = int(t_sec * SR)
    n = int(dur * SR)
    for k in range(n):
        idx = i0 + k
        if idx < 0 or idx >= len(buf):
            continue
        dt = k / SR
        attack = min(1.0, dt / 0.22)
        release = math.exp(-max(0.0, dt - 0.35) / 1.35)
        tail = 1.0 if dt < dur - 0.45 else max(0.0, (dur - dt) / 0.45)
        env = (attack ** 1.4) * release * tail
        val = 0.0
        for f, w in zip(freqs, weights):
            val += w * math.sin(2 * math.pi * f * dt)
        buf[idx] += amp * env * val


def main():
    beats_json, total_dur_s, out_m4a = sys.argv[1], float(sys.argv[2]), sys.argv[3]
    with open(beats_json, "r", encoding="utf-8") as f:
        beats = json.load(f)
    raw_e = beats.get("events", {})
    trim = float(raw_e.get("desktop_open", 0.0))
    e = {k: max(0.0, float(v) - trim) for k, v in raw_e.items()}
    end_footage = max(1.0, float(beats.get("duration", 24.0)) - trim)
    open_term = float(e.get("action_open_terminal", e.get("open_actions", 18.0) + 1.8))
    outro_start = max(end_footage - 0.16, open_term + 1.25)

    total_samples = int(math.ceil(total_dur_s * SR))
    buf = [0.0] * total_samples

    # 1. Ultra-subtle warm analog bed (D2 + A2 + F#3 soft sine pad)
    pad_freqs = [(73.42, 0.036), (110.00, 0.024), (185.00, 0.012), (220.00, 0.008)]
    for i in range(total_samples):
        t = i / SR
        fade_in = min(1.0, t / 0.65)
        fade_out = 1.0 if t < total_dur_s - 0.75 else max(0.0, (total_dur_s - t) / 0.75)
        breath = 0.85 + 0.15 * math.sin(2 * math.pi * 0.18 * t)
        env = fade_in * fade_out * breath
        s = 0.0
        for f, w in pad_freqs:
            s += w * math.sin(2 * math.pi * f * t)
        buf[i] += env * s

    # 2. Tactile mechanical clicks on key shortcuts & typing cadence
    summon = float(e.get("summon_recall", 1.05))
    add_click(buf, summon - 0.06, amp=0.14, freq=1400.0, decay=0.018)
    add_click(buf, summon - 0.02, amp=0.18, freq=2100.0, decay=0.015)
    add_whoosh(buf, summon, dur=0.38, amp=0.08)

    for k in ("live_step_1", "quicklook_sql", "open_files_menu"):
        if k in e:
            add_click(buf, float(e[k]), amp=0.10, freq=1650.0, decay=0.012)

    # Confirming real actions (Enter -> WS2 live pane, Folio, Plain, Terminal)
    for k in ("action_jump_live", "action_open_folio", "action_open_plain", "action_open_terminal"):
        if k in e:
            add_click(buf, float(e[k]), amp=0.19, freq=2400.0, decay=0.018)
            add_whoosh(buf, float(e[k]) + 0.03, dur=0.30, amp=0.075)

    for k in ("summon_2", "summon_3", "summon_4"):
        if k in e:
            add_click(buf, float(e[k]), amp=0.13, freq=1850.0, decay=0.014)

    if "type_stripe" in e:
        t0 = float(e["type_stripe"])
        for idx in range(6):
            add_click(buf, t0 + idx * 0.055, amp=0.075, freq=1950.0 + (idx % 3) * 140, decay=0.010)

    if "type_fil" in e:
        t0 = float(e["type_fil"])
        for idx in range(3):
            add_click(buf, t0 + 0.20 + idx * 0.065, amp=0.075, freq=1900.0 + idx * 120, decay=0.010)

    if "press_tab" in e:
        add_click(buf, float(e["press_tab"]), amp=0.16, freq=2250.0, decay=0.016)

    if "open_scopes" in e:
        add_click(buf, float(e["open_scopes"]) + 0.30, amp=0.15, freq=2050.0, decay=0.015)

    if "select_opencode" in e:
        add_click(buf, float(e["select_opencode"]), amp=0.16, freq=2300.0, decay=0.016)

    if "open_actions" in e:
        add_click(buf, float(e["open_actions"]) + 0.78, amp=0.15, freq=2050.0, decay=0.015)

    # 3. Crisp blur-through whoosh + warm closing lockup harmonic bloom
    add_whoosh(buf, outro_start - 0.04, dur=0.30, amp=0.11)
    add_chord_bloom(buf, outro_start + 0.06, dur=max(1.0, total_dur_s - outro_start - 0.06), amp=0.15)

    # Soft limiter
    wav_path = out_m4a + ".raw.wav"
    pcm = bytearray(total_samples * 2)
    for i, s in enumerate(buf):
        s = math.tanh(s * 1.15) * 0.92
        struct.pack_into("<h", pcm, i * 2, int(max(-32767, min(32767, s * 32767))))

    with open(wav_path, "wb") as f:
        data_sz = len(pcm)
        f.write(b"RIFF")
        f.write(struct.pack("<I", 36 + data_sz))
        f.write(b"WAVEfmt ")
        f.write(struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16))
        f.write(b"data")
        f.write(struct.pack("<I", data_sz))
        f.write(pcm)

    # Normalize cleanly to -14 LUFS / -1.2 dBTP stereo AAC
    subprocess.run([
        "ffmpeg", "-y", "-loglevel", "error", "-i", wav_path,
        "-af", "pan=stereo|c0=c0|c1=c0,loudnorm=I=-14:TP=-1.2:LRA=11",
        "-c:a", "aac", "-b:a", "192k", out_m4a,
    ], check=True)
    os.remove(wav_path)


if __name__ == "__main__":
    main()
