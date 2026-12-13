#!/usr/bin/env python3
"""Step 5b: music + sound effects + voice -> out/<lang>/burj-khalifa-<lang>.mp4

  python3 audio.py en

Everything here is synthesized, so there is no third-party music to license.
"""
import json, os, subprocess, sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
SR = 44100
rnd = np.random.default_rng(5)


def tt(d):
    return np.arange(int(d * SR)) / SR


def bandpass(x, lo, hi):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X[(f < lo) | (f > hi)] = 0
    return np.fft.irfft(X, len(x))


def env(n, attack=0.005, decay=0.2):
    t = np.arange(n) / SR
    return np.minimum(t / attack, 1) * np.exp(-t / decay)


def sweep(f0, f1, d):
    t = tt(d)
    f = np.linspace(f0, f1, len(t))
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


# ---------------------------------------------------------------- sound effects
def sfx(kind):
    if kind == "pop":
        x = sweep(380, 950, 0.09) * env(int(0.09 * SR), 0.002, 0.035)
        return 0.5 * x
    if kind == "tick":
        x = np.sin(2 * np.pi * 1800 * tt(0.03)) * env(int(0.03 * SR), 0.001, 0.008)
        return 0.35 * x
    if kind == "whoosh":
        n = int(0.45 * SR)
        x = bandpass(rnd.standard_normal(n), 300, 3500)
        x *= np.sin(np.linspace(0, np.pi, n)) ** 2
        return 0.10 * x / np.abs(x).max() * 2.5
    if kind == "stamp":
        a = np.sin(2 * np.pi * np.cumsum(np.linspace(140, 60, int(0.2 * SR))) / SR) * env(int(0.2 * SR), 0.001, 0.06)
        b = bandpass(rnd.standard_normal(int(0.05 * SR)), 200, 2500) * env(int(0.05 * SR), 0.001, 0.015)
        b = np.pad(b, (0, len(a) - len(b)))
        return 0.7 * a + 0.25 * b / np.abs(b).max()
    if kind == "ching":
        d = 0.9
        x = sum(np.sin(2 * np.pi * f * tt(d)) * env(int(d * SR), 0.001, dec) * g
                for f, dec, g in [(2093, .35, 1), (2637, .3, .8), (3136, .25, .6), (4186, .18, .4)])
        click = np.zeros_like(x)
        c = bandpass(rnd.standard_normal(int(0.03 * SR)), 1500, 6000) * env(int(0.03 * SR), 0.001, 0.008)
        click[:len(c)] = c / np.abs(c).max()
        x = np.concatenate([click[:int(0.07 * SR)] * 0.6, x])
        return 0.22 * x / np.abs(x).max()
    if kind == "coin":
        a = np.sin(2 * np.pi * 988 * tt(0.06))
        b = np.sin(2 * np.pi * 1319 * tt(0.16)) * env(int(0.16 * SR), 0.001, 0.07)
        return 0.18 * np.concatenate([a * 0.8, b])
    if kind == "sad":  # wah-wah-waaah
        out = []
        for f, d in [(392, .32), (370, .32), (349, .32), (330, .9)]:
            t = tt(d)
            vib = 1 + 0.012 * np.sin(2 * np.pi * 6 * t) * (d > .5)
            ph = 2 * np.pi * np.cumsum(f * vib) / SR
            x = sum(np.sin(k * ph) / k for k in range(1, 8))
            x *= np.minimum(t / 0.03, 1) * np.minimum((d - t) / 0.06, 1)
            out.append(x)
        x = np.concatenate(out)
        return 0.16 * x / np.abs(x).max()
    if kind == "boom":
        n = int(1.1 * SR)
        thump = np.sin(2 * np.pi * np.cumsum(np.linspace(90, 40, n)) / SR) * env(n, 0.002, 0.18)
        noise = bandpass(rnd.standard_normal(n), 60, 1200) * env(n, 0.003, 0.25)
        crackle = np.zeros(n)
        for _ in range(40):
            i = int(rnd.uniform(0.25, 1.0) * n) - 300
            crackle[i:i + 200] += rnd.standard_normal(200) * np.exp(-np.arange(200) / 30)
        x = 0.8 * thump + 0.5 * noise / np.abs(noise).max() + 0.25 * crackle / np.abs(crackle).max()
        return 0.2 * x / np.abs(x).max()
    if kind == "flip":
        c = bandpass(rnd.standard_normal(int(0.02 * SR)), 800, 5000) * env(int(0.02 * SR), 0.001, 0.005)
        x = np.zeros(int(0.2 * SR))
        for i in range(4):
            x[int(i * 0.045 * SR):int(i * 0.045 * SR) + len(c)] += c
        return 0.35 * x / np.abs(x).max()
    if kind == "sparkle":
        x = np.zeros(int(0.8 * SR))
        for i, f in enumerate([2349, 2794, 3136, 3520, 4186, 3520]):
            s = np.sin(2 * np.pi * f * tt(0.35)) * env(int(0.35 * SR), 0.001, 0.09)
            j = int(i * 0.06 * SR)
            x[j:j + len(s)] += s
        return 0.10 * x / np.abs(x).max()
    raise ValueError(kind)


# ---------------------------------------------------------------- music: 100 bpm, D hijaz, darbuka groove
def music(dur):
    bpm = 100
    e8 = 60 / bpm / 2
    n = int(dur * SR) + SR
    out = np.zeros(n)
    hz = dict(D3=146.83, A3=220.0, D4=293.66, Eb4=311.13, Fs4=369.99, G4=392.0, A4=440.0, Bb4=466.16, C5=523.25, D5=587.33)

    def put(x, t, g=1.0):
        i = int(t * SR)
        if i >= n:
            return
        x = x[:n - i]
        out[i:i + len(x)] += g * x

    def pluck(f, d=0.5):
        t = tt(d)
        x = sum(np.sin(2 * np.pi * f * k * t) * np.exp(-t * (5 + 3 * k)) / k for k in range(1, 7))
        return x * np.minimum(t / 0.004, 1)

    def doum():
        d = 0.35
        return np.sin(2 * np.pi * np.cumsum(np.linspace(110, 55, int(d * SR))) / SR) * env(int(d * SR), 0.002, 0.11)

    tek_src = bandpass(rnd.standard_normal(int(0.06 * SR)), 2500, 9000)
    tek = tek_src / np.abs(tek_src).max() * env(len(tek_src), 0.001, 0.012)
    melody = ["D5", None, "A4", "Bb4", "A4", None, "G4", "Fs4", "G4", None, "A4", None, "Fs4", "Eb4", "D4", None,
              "D4", "Eb4", "Fs4", None, "G4", "A4", None, "Bb4", "A4", None, "G4", "Fs4", "Eb4", None, "D4", None]
    groove = {0: "D", 2: "T", 3: "T", 4: "D", 6: "T"}  # maqsum, in eighths
    steps = int(dur / e8) + 2
    for s in range(steps):
        t = s * e8
        note = melody[s % len(melody)]
        if note and s >= 4:
            put(pluck(hz[note]), t, 0.22)
        hit = groove.get(s % 8)
        if hit == "D":
            put(doum(), t, 0.9)
        elif hit == "T":
            put(tek, t, 0.35)
        put(tek, t + e8 / 2, 0.08)  # soft shaker on sixteenths
    # drone pad
    t = np.arange(n) / SR
    pad = sum(np.sin(2 * np.pi * f * t + np.sin(2 * np.pi * 0.2 * t) * 0.3) for f in (hz["D3"], hz["A3"], hz["D3"] * 2 * 1.003))
    out += 0.05 * pad * np.minimum(t / 2, 1)
    return out / np.abs(out).max() * 0.5


# ---------------------------------------------------------------- music for stories: 88 bpm lo-fi, A minor, Am-F-C-G
def story_music(dur):
    bpm = 88
    beat = 60 / bpm
    n = int(dur * SR) + SR
    out = np.zeros(n)

    def put(x, t, g=1.0):
        i = int(t * SR)
        if i >= n:
            return
        x = x[:n - i]
        out[i:i + len(x)] += g * x

    def keys(freqs, d):  # soft electric-piano chord
        t = tt(d)
        x = sum(np.sin(2 * np.pi * f * t) * (1 + 0.3 * np.sin(2 * np.pi * 2 * f * t)) for f in freqs)
        return x * np.exp(-t * 1.6) * np.minimum(t / 0.01, 1)

    def kick():
        d = 0.3
        return np.sin(2 * np.pi * np.cumsum(np.linspace(120, 45, int(d * SR))) / SR) * env(int(d * SR), 0.002, 0.09)

    snare_src = bandpass(rnd.standard_normal(int(0.2 * SR)), 900, 7000)
    snare = snare_src / np.abs(snare_src).max() * env(len(snare_src), 0.001, 0.05)
    hat_src = bandpass(rnd.standard_normal(int(0.04 * SR)), 6000, 12000)
    hat = hat_src / np.abs(hat_src).max() * env(len(hat_src), 0.001, 0.01)
    chords = [[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [261.63, 329.63, 392.0], [196.0, 246.94, 293.66]]
    bass = [110.0, 87.31, 130.81, 98.0]
    bars = int(dur / (4 * beat)) + 2
    for b in range(bars):
        t0 = b * 4 * beat
        c = b % 4
        put(keys(chords[c], 4 * beat), t0, 0.25)
        put(keys(chords[c], 2 * beat), t0 + 2.5 * beat, 0.12)
        put(np.sin(2 * np.pi * bass[c] * tt(4 * beat)) * np.exp(-tt(4 * beat) * 0.8), t0, 0.35)
        if b >= 1:  # drums come in after the first bar
            for k in (0, 2.5):
                put(kick(), t0 + k * beat, 0.8)
            for k in (1, 3):
                put(snare, t0 + k * beat, 0.25)
            for k in range(8):
                put(hat, t0 + k * beat / 2, 0.07 if k % 2 else 0.1)
    return out / np.abs(out).max() * 0.5


# ---------------------------------------------------------------- music for a heist: 104 bpm, D minor, tiptoe bass + finger snaps
def heist_music(dur):
    bpm = 104
    e8 = 60 / bpm / 2
    n = int(dur * SR) + SR
    out = np.zeros(n)

    def put(x, t, g=1.0):
        i = int(t * SR)
        if i >= n:
            return
        x = x[:n - i]
        out[i:i + len(x)] += g * x

    def pluck(f, d=0.22, bright=3):  # pizzicato: short, plucked, a few harmonics
        t = tt(d)
        x = sum(np.sin(2 * np.pi * f * k * t) * np.exp(-t * (14 + 6 * k)) / k ** 1.2 for k in range(1, bright + 1))
        return x * np.minimum(t / 0.003, 1)

    def vibe(f, d=0.9):  # soft vibraphone-like bell with tremolo
        t = tt(d)
        x = (np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * 4 * f * t) * np.exp(-t * 6)) * np.exp(-t * 2.6)
        return x * (1 + 0.25 * np.sin(2 * np.pi * 5.5 * t)) * np.minimum(t / 0.005, 1)

    snap_src = bandpass(rnd.standard_normal(int(0.05 * SR)), 1800, 7000)
    snap = snap_src / np.abs(snap_src).max() * env(len(snap_src), 0.0008, 0.012)
    hat_src = bandpass(rnd.standard_normal(int(0.03 * SR)), 6000, 12000)
    hat = hat_src / np.abs(hat_src).max() * env(len(hat_src), 0.001, 0.008)
    hz = lambda m: 440.0 * 2 ** ((m - 69) / 12)
    # one bar = 8 eighths; a creeping bass line over Dm | Dm | Bb | A
    bass = [[38, None, 41, None, 45, None, 44, 45],
            [38, None, 41, None, 45, None, 46, 45],
            [34, None, 38, None, 41, None, 40, 41],
            [33, None, 37, None, 40, None, 43, 44]]
    tune = {1: [(0, 74), (3, 77), (5, 76)], 3: [(0, 73), (2, 76), (4, 79), (6, 81)]}  # sparse bells, bars 2 and 4
    bars = int(dur / (8 * e8)) + 2
    for b in range(bars):
        t0 = b * 8 * e8
        for s, m in enumerate(bass[b % 4]):
            if m:
                put(pluck(hz(m)), t0 + s * e8, 0.55)
        for beat in (2, 6):
            put(snap, t0 + beat * e8, 0.35)
        for s in range(8):
            put(hat, t0 + s * e8 + (e8 * 0.12 if s % 2 else 0), 0.05 if s % 2 else 0.08)
        if b >= 2:
            for s, m in tune.get(b % 4, []):
                put(vibe(hz(m)), t0 + s * e8, 0.16)
    t = np.arange(n) / SR
    pad = sum(np.sin(2 * np.pi * f * t) for f in (hz(50), hz(57)))  # low D + A drone
    out += 0.025 * pad * np.minimum(t / 2, 1)
    return out / np.abs(out).max() * 0.5


def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def main():
    # python3 audio.py en   |   python3 audio.py out/homeless/part1/en
    arg = sys.argv[1] if len(sys.argv) > 1 else "en"
    d = os.path.join(HERE, arg) if "/" in arg else os.path.join(HERE, "out", arg)
    tl = json.load(open(os.path.join(d, "timeline.json"), encoding="utf-8"))
    events = json.load(open(os.path.join(d, "sfx.json")))
    n = int(tl["duration"] * SR)

    voice = np.zeros(n)
    if tl["voiced"]:
        v = load(os.path.join(d, tl.get("voice_file") or "voice.mp3"))
        i = int(tl["lead"] * SR)
        voice[i:i + len(v)] = v[:n - i]
        voice /= max(np.abs(voice).max(), 1e-6) / 0.9

    m = {"story": story_music, "heist": heist_music}.get(tl.get("music"), music)(tl["duration"])[:n]
    # duck the music under the voice (envelope smoothed over ~150 ms)
    k = int(0.15 * SR)
    venv = np.convolve(np.abs(voice), np.ones(k) / k, mode="same")
    duck = 1 - 0.55 * np.clip(venv / 0.05, 0, 1)
    fade = np.minimum(1, (n - np.arange(n)) / (1.2 * SR))
    mix = 0.55 * m * duck * fade + voice

    for e in events:
        x = sfx(e["type"])
        i = int(e["t"] * SR)
        if i < n:
            mix[i:i + len(x)] += x[:n - i]

    mix /= max(np.abs(mix).max(), 1e-6) / 0.95
    wav = os.path.join(d, "mix.wav")
    pcm = (mix * 32767).astype(np.int16)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-", wav],
                   input=pcm.tobytes(), check=True)

    # without a voice it is only a preview of the drawing and the music
    final = os.path.join(d, ("" if tl["voiced"] else "PREVIEW-") + tl.get("name", "video") + ".mp4")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", os.path.join(d, "frames.mp4"), "-i", wav,
                    "-af", "loudnorm=I=-14:TP=-1.5:LRA=11", "-ar", "44100", "-ac", "2",
                    "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", final],
                   check=True)
    print("wrote", final)


if __name__ == "__main__":
    main()
