# "Who owns Burj Khalifa?" — code-made cartoon

A 30–40 s vertical (1080×1920) cartoon for TikTok / YouTube Shorts, in English and Russian,
made the way the reference reel shows: **idea → facts → code → check → render**.

| Step | File | What it does |
|---|---|---|
| 1. Idea | `script.json` → `idea` | one line: *Who owns Burj Khalifa?* |
| 2. Facts | `script.json` → `en` / `ru` | narration, one entry per scene |
| 3. Code | `scene.html` | the whole cartoon drawn on a canvas: camel narrator, Dubai skyline, tower, cards, captions |
| 4. Check | `render.js --sheet 3` | stills every 3 s to look over before the full render |
| 5. Render | `render.js`, `audio.py` | every frame → H.264, plus synthesized music, sound effects and the voice |

## Build

```bash
./build.sh en               # needs an ElevenLabs API key (ELEVENLABS_API_KEY, or the cloud proxy)
./build.sh ru
./build.sh en --estimate    # preview without a voice
```

### With a voice made on elevenlabs.io

Paste the narration into ElevenLabs, download the MP3 into `voices/`, then:

```bash
python3 voice.py en --audio voices/en-brian.mp3 --tempo 1.04   # tightens pauses, speeds up 4% (pitch kept)
node render.js en && python3 audio.py en
```

Word timings come from speech recognition (`pip install faster-whisper`) matched against the script.

Output: `out/<lang>/burj-khalifa-<lang>.mp4`.
Open `scene.html?lang=en` from a local web server to watch the animation live in a browser.

## Script markup

- `{shown|spoken}` — captions show the first part and the voice says the second, e.g. `{828|восемьсот двадцать восемь}`.
- `[name]` — marks the moment the next word is spoken; `scene.html` makes things happen at `A.name`.

## Facts used

- Owned and operated by **Emaar Properties**, founded by Mohamed Alabbar.
- Opened 4 January 2010; renamed from *Burj Dubai* to *Burj Khalifa* at the opening, after Sheikh Khalifa bin Zayed,
  ruler of Abu Dhabi, weeks after Abu Dhabi's $10 billion lifeline to Dubai.
- 828 m, 163 floors. Apartments were sold to private owners; B.R. Shetty bought the entire 100th floor.

Requirements: Python 3 + numpy, Node + Playwright (Chromium), ffmpeg.
Font: Rubik (SIL Open Font License), in `fonts/`.
