#!/usr/bin/env python3
"""Step 3a: turn script.json into a voiced timeline.

  python3 voice.py en            # ElevenLabs voice + word timings
  python3 voice.py ru --estimate # no API call: guessed timings for previewing the animation
  python3 voice.py en --audio my.mp3 [--tempo 1.04]
                                 # your own recording (e.g. made on elevenlabs.io): pauses are
                                 # tightened, word timings come from speech recognition

Writes out/<lang>/timeline.json (and voice.mp3 when voiced).
The ElevenLabs key is read from ELEVENLABS_API_KEY; in a Claude cloud session the
network proxy adds it, so any placeholder value works there.
"""
import argparse, base64, json, os, re, subprocess, sys, urllib.request

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
FPS = 30
LEAD = 0.35   # seconds of picture before the voice starts
TAIL = 1.3    # seconds after the voice ends

# Premade voices that every ElevenLabs account can use through the API.
DEFAULT_VOICE = "TX3LPaxmHKxFdv7VOQHJ"  # Liam: energetic narrator
MODEL = "eleven_multilingual_v2"


def parse(scenes):
    """Return spoken text and words [{show, s, e, scene, anchors}] with char offsets."""
    spoken, words = "", []
    for si, text in enumerate(scenes):
        if spoken:
            spoken += " "
        pending, i = [], 0
        cur, cur_start = "", None

        def flush():
            nonlocal cur, cur_start
            if cur:
                words.append(dict(show=cur, s=cur_start, e=cur_start + len(cur), scene=si, anchors=list(pending)))
                pending.clear()
            cur, cur_start = "", None

        while i < len(text):
            ch = text[i]
            if ch == "[":
                j = text.index("]", i)
                flush()
                pending.append(text[i + 1:j])
                i = j + 1
            elif ch == "{":
                j = text.index("}", i)
                flush()
                show, _, say = text[i + 1:j].partition("|")
                say = say or show
                # punctuation glued to the closing brace belongs to the same word
                k = j + 1
                while k < len(text) and text[k] not in " [{":
                    k += 1
                tail = text[j + 1:k]
                start = len(spoken)
                spoken += say + tail
                words.append(dict(show=show + tail, s=start, e=len(spoken), scene=si, anchors=list(pending)))
                pending.clear()
                i = k
            elif ch.isspace():
                flush()
                spoken += " "
                i += 1
            else:
                if cur_start is None:
                    cur_start = len(spoken)
                cur += ch
                spoken += ch
                i += 1
        flush()
        spoken = re.sub(r" +$", "", spoken)
    # glue stand-alone punctuation (like a dash) to the word before it
    out = []
    for w in words:
        if out and not re.search(r"\w", w["show"]):
            out[-1]["show"] += " " + w["show"]
            out[-1]["e"] = w["e"]
            out[-1]["anchors"] += w["anchors"]
        else:
            out.append(w)
    return spoken, out


def estimate_times(spoken):
    """Fake per-character timings: ~18 chars/s with pauses after punctuation."""
    starts, ends, t = [], [], 0.0
    for ch in spoken:
        d = 1 / 18
        if ch in ",:;—":
            d += 0.18
        elif ch in ".!?":
            d += 0.35
        starts.append(t)
        t += d
        ends.append(t)
    return starts, ends


def eleven(spoken, voice, speed):
    url = f"https://api.elevenlabs.io/v1/text-to-speech/{voice}/with-timestamps?output_format=mp3_44100_128"
    body = dict(
        text=spoken,
        model_id=MODEL,
        voice_settings=dict(stability=0.38, similarity_boost=0.8, style=0.35, use_speaker_boost=True, speed=speed),
    )
    req = urllib.request.Request(url, data=json.dumps(body).encode(), method="POST", headers={
        "xi-api-key": os.environ.get("ELEVENLABS_API_KEY", "proxy-injected"),
        "Content-Type": "application/json",
    })
    try:
        with urllib.request.urlopen(req, timeout=180) as r:
            res = json.load(r)
    except urllib.error.HTTPError as e:
        sys.exit(f"ElevenLabs error {e.code}: {e.read().decode()[:400]}")
    al = res["alignment"]
    if "".join(al["characters"]) != spoken:
        sys.exit("ElevenLabs alignment does not match the text sent")
    return base64.b64decode(res["audio_base64"]), al["character_start_times_seconds"], al["character_end_times_seconds"]


def own_audio(src, dst, tempo, max_pause=0.3):
    """Tighten pauses longer than max_pause, optionally speed up (pitch kept), save as WAV."""
    sr = 44100
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", src, "-ac", "1", "-ar", str(sr), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    a = np.frombuffer(raw, dtype=np.float32)
    hop = sr // 100
    rms = np.array([np.sqrt(np.mean(a[i:i + hop] ** 2)) for i in range(0, len(a), hop)])
    quiet = 20 * np.log10(rms + 1e-9) < -40
    keep, i = np.ones(len(a), bool), 0
    while i < len(quiet):
        if quiet[i]:
            j = i
            while j < len(quiet) and quiet[j]:
                j += 1
            n = j - i
            if n * hop > max_pause * sr:
                half = int(max_pause * sr / 2)
                lo, hi = i * hop + half, j * hop - half
                if i == 0:
                    lo = 0  # leading silence: drop it all
                if j == len(quiet):
                    hi = len(a)  # trailing silence too
                keep[lo:max(lo, hi)] = False
            i = j
        else:
            i += 1
    b = a[keep]
    af = ["-af", f"atempo={tempo}"] if tempo != 1 else []
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(sr), "-ac", "1", "-i", "-", *af, dst],
                   input=b.tobytes(), check=True)
    print(f"voice: {len(a) / sr:.1f}s -> {len(b) / sr / tempo:.1f}s")


def norm(w):
    w = w.lower().replace("ё", "е")
    return re.sub(r"[^\w]", "", w)


def recognize(path, spoken, lang):
    """Word timings for the script's spoken words, from faster-whisper + sequence alignment."""
    import difflib
    from faster_whisper import WhisperModel
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", "16000", "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    audio = np.frombuffer(raw, dtype=np.float32)
    model = WhisperModel("small", device="cpu", compute_type="int8")
    segs, _ = model.transcribe(audio, language=lang, word_timestamps=True, beam_size=5)
    heard = [(w.word.strip(), w.start, w.end) for s in segs for w in s.words]
    # the script's spoken words, with char offsets
    toks = [(m.group(), m.start(), m.end()) for m in re.finditer(r"\S+", spoken)]
    a, b = [norm(t[0]) for t in toks], [norm(h[0]) for h in heard]
    times = [None] * len(toks)
    for blk in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        tag, i1, i2, j1, j2 = blk
        if tag == "equal":
            for k in range(i2 - i1):
                times[i1 + k] = (heard[j1 + k][1], heard[j1 + k][2])
        elif tag == "replace":  # spread the heard span over the script span by length
            t0, t1 = heard[j1][1], heard[j2 - 1][2]
            lens = [len(toks[i][0]) for i in range(i1, i2)]
            tot, acc = sum(lens), 0
            for k, i in enumerate(range(i1, i2)):
                times[i] = (t0 + (t1 - t0) * acc / tot, t0 + (t1 - t0) * (acc + lens[k]) / tot)
                acc += lens[k]
    matched = sum(t is not None for t in times)
    # fill words the recognizer missed from their neighbours
    for i, t in enumerate(times):
        if t is None:
            prev = next((times[j][1] for j in range(i - 1, -1, -1) if times[j]), 0.0)
            nxt = next((times[j][0] for j in range(i + 1, len(times)) if times[j]), prev + 0.4)
            times[i] = (prev, max(prev, nxt))
    print(f"aligned {matched}/{len(toks)} words")
    if os.environ.get("ALIGN_DEBUG"):
        print(" ".join(f"{w}[{s:.2f}]" for w, s, _ in heard))
    cs, ce = [0.0] * len(spoken), [0.0] * len(spoken)
    for (w, s, e), (t0, t1) in zip(toks, times):
        for c in range(s, e):
            k0, k1 = (c - s) / (e - s), (c - s + 1) / (e - s)
            cs[c], ce[c] = t0 + (t1 - t0) * k0, t0 + (t1 - t0) * k1
    for c in range(1, len(spoken)):  # spaces take the time of the char before
        if spoken[c] == " ":
            cs[c] = ce[c] = ce[c - 1]
    return cs, ce


def envelope(mp3, n_frames):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", mp3, "-ac", "1", "-ar", "16000", "-f", "s16le", "-"],
                         capture_output=True, check=True).stdout
    a = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768
    hop = 16000 // FPS
    env = []
    for f in range(n_frames):
        i = int((f / FPS - LEAD) * 16000)
        seg = a[max(i, 0):max(i + hop, 0)]
        env.append(float(np.sqrt(np.mean(seg ** 2))) if len(seg) else 0.0)
    env = np.array(env)
    ref = np.percentile(env[env > 0.01], 90) if (env > 0.01).any() else 1
    return [round(float(x), 3) for x in np.clip(env / ref, 0, 1)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("lang", choices=["en", "ru"])
    ap.add_argument("--estimate", action="store_true")
    ap.add_argument("--voice", default=DEFAULT_VOICE)
    ap.add_argument("--speed", type=float, default=1.08)
    ap.add_argument("--audio", help="use this recording instead of calling the API")
    ap.add_argument("--script", default="script.json", help="script file (relative to this folder)")
    ap.add_argument("--part", help="for a series: which part of the script, e.g. part1")
    ap.add_argument("--out", help="output folder (default out/<lang>)")
    ap.add_argument("--name", help="final video name (default burj-khalifa-<lang>)")
    ap.add_argument("--music", default="hijaz", choices=["hijaz", "story", "heist"])
    ap.add_argument("--tempo", type=float, default=1.0, help="speed up --audio (pitch kept)")
    ap.add_argument("--max-pause", type=float, default=0.3, help="longest pause kept in --audio, seconds")
    ap.add_argument("--tail", type=float, default=TAIL, help="seconds of picture after the last word")
    args = ap.parse_args()

    script = json.load(open(os.path.join(HERE, args.script), encoding="utf-8"))
    if args.part:
        script = script[args.part]
    spoken, words = parse(script[args.lang])
    outdir = os.path.join(HERE, args.out) if args.out else os.path.join(HERE, "out", args.lang)
    os.makedirs(outdir, exist_ok=True)
    print(spoken)

    if args.estimate:
        cs, ce = estimate_times(spoken)
        voice_file = None
    elif args.audio:
        voice_file = os.path.join(outdir, "voice.wav")
        own_audio(args.audio, voice_file, args.tempo, args.max_pause)
        cs, ce = recognize(voice_file, spoken, args.lang)
    else:
        audio, cs, ce = eleven(spoken, args.voice, args.speed)
        voice_file = os.path.join(outdir, "voice.mp3")
        open(voice_file, "wb").write(audio)

    tl_words, anchors = [], {}
    for w in words:
        t0, t1 = cs[w["s"]] + LEAD, ce[w["e"] - 1] + LEAD
        tl_words.append(dict(show=w["show"], t0=round(t0, 3), t1=round(t1, 3), scene=w["scene"]))
        for a in w["anchors"]:
            anchors[a] = round(t0, 3)

    n_scenes = len(script[args.lang])
    first = [min(w["t0"] for w in tl_words if w["scene"] == i) for i in range(n_scenes)]
    duration = round(float(ce[-1]) + LEAD + args.tail, 3)
    scenes = []
    for i in range(n_scenes):
        t0 = 0.0 if i == 0 else first[i] - 0.25
        t1 = first[i + 1] - 0.25 if i + 1 < n_scenes else duration
        scenes.append(dict(t0=round(float(t0), 3), t1=round(float(t1), 3)))

    n_frames = int(round(duration * FPS))
    if voice_file:
        env = envelope(voice_file, n_frames)
    else:  # flap the mouth while a word is "spoken"
        env = [0.8 if any(w["t0"] <= f / FPS <= w["t1"] for w in tl_words) and (f // 3) % 2 else 0.1
               for f in range(n_frames)]

    tl = dict(lang=args.lang, fps=FPS, lead=LEAD, duration=duration, frames=n_frames, voiced=bool(voice_file),
              voice_file=os.path.basename(voice_file) if voice_file else None,
              part=args.part, music=args.music, name=args.name or f"burj-khalifa-{args.lang}",
              words=tl_words, anchors=anchors, scenes=scenes, env=env)
    json.dump(tl, open(os.path.join(outdir, "timeline.json"), "w", encoding="utf-8"), ensure_ascii=False)
    print(f"{args.lang}: {duration:.1f}s, {len(tl_words)} words, scenes at",
          [s["t0"] for s in scenes])


if __name__ == "__main__":
    main()
