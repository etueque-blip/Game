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

## Series: "POV: you're homeless" (3 parts)

The story lives in `stories/homeless.json` (part1..part3, en/ru) and is drawn by `story.html`.
For each part and language, with the voice saved as `voices/homeless-partN-<lang>.mp3`:

    python3 voice.py en --script stories/homeless.json --part part1 --out out/homeless/part1/en \
        --name homeless-part1-en --music story --audio voices/homeless-part1-en.mp3
    node render.js en --dir out/homeless/part1/en --page story.html
    python3 audio.py out/homeless/part1/en      # -> out/homeless/part1/en/homeless-part1-en.mp4

Voices (the same as the Burj Khalifa videos): EN "Brian - Deep, Resonant and Comforting", the
professional version `Gubgw9l4dtIoQA9YZHgx`; RU "Leonid Fomichev" `bg9LrEYQkRYwqkxA8VOy`.
Model eleven_v4, stability 40 %, similarity 80 %.

Use `--estimate` instead of `--audio …` to check the drawing without a voice: `audio.py` then
writes `PREVIEW-<name>.mp4`, with music and sound effects only.

## "Who stole the Mona Lisa?"

Script in `stories/mona-lisa.json` (en/ru), drawn by `mona.html`, with a sneaky "heist" music loop.
Voices made with the ElevenLabs connector (eleven_v4): EN Brian `Gubgw9l4dtIoQA9YZHgx`, RU Leonid
`bg9LrEYQkRYwqkxA8VOy`, saved as `voices/mona-lisa-<lang>.mp3`.

    python3 voice.py en --script stories/mona-lisa.json --out out/mona-lisa/en --name mona-lisa-en \
        --music heist --audio voices/mona-lisa-en.mp3 --max-pause 0.45 --tail 2.2
    python3 voice.py ru --script stories/mona-lisa.json --out out/mona-lisa/ru --name mona-lisa-ru \
        --music heist --audio voices/mona-lisa-ru.mp3 --tempo 1.08 --max-pause 0.35 --tail 2.0
    node render.js en --dir out/mona-lisa/en --page mona.html
    python3 audio.py out/mona-lisa/en           # -> out/mona-lisa/en/mona-lisa-en.mp4

Facts: stolen on Monday 21 August 1911, when the Louvre was closed, by Vincenzo Peruggia, an Italian
handyman who had worked at the museum fitting glass over paintings. The theft was noticed the next day.
Police questioned Pablo Picasso (and briefly arrested the poet Guillaume Apollinaire); crowds came to
look at the empty wall. Peruggia kept the painting in a trunk in his Paris room for over two years,
offered it to a dealer in Florence in December 1913 and was arrested. It was back in the Louvre in
January 1914.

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

## Three more: the sewer heist, who owns the Moon, chewing gum after meals

Shared drawing code (helpers, captions, people, the camel, cards, frame, preview) now lives in
`common.js`; each page defines only its text, `world(t)`, `cards(t)`, `camelOpts()` and `sfxEvents()`.

| Video | Script | Page | Music |
|---|---|---|---|
| Ограбление века (Nice, 1976) | `stories/heist.json` | `heist.html` (camel in a burglar mask) | heist |
| Кому принадлежит Луна? | `stories/moon.json` | `moon.html` (camel in a space helmet) | story |
| Жвачка после еды: вредно? | `stories/gum.json` | `gum.html` (camel blows gum bubbles) | story |

Russian voices: Leonid `bg9LrEYQkRYwqkxA8VOy`, eleven_v4, saved as `voices/<name>-ru.mp3`. English scripts
are in the same files, ready to voice with Brian.

    python3 voice.py ru --script stories/heist.json --out out/heist/ru --name heist-ru --music heist \
        --audio voices/heist-ru.mp3 --tempo 1.05 --max-pause 0.35 --tail 2.0
    python3 voice.py ru --script stories/moon.json --out out/moon/ru --name moon-ru --music story \
        --audio voices/moon-ru.mp3 --tempo 1.05 --max-pause 0.35 --tail 2.0
    python3 voice.py ru --script stories/gum.json --out out/gum/ru --name gum-ru --music story \
        --audio voices/gum-ru.mp3 --tempo 1.04 --max-pause 0.4 --tail 2.2
    node render.js ru --dir out/heist/ru --page heist.html && python3 audio.py out/heist/ru

Facts:
- **Heist.** July 1976, over the long Bastille Day weekend, Albert Spaggiari's gang entered the Société
  Générale vault in Nice through a tunnel (~8 m) dug from the sewers over about two months, opened hundreds
  of safe-deposit boxes, ate a meal there and left "Sans armes, ni haine, ni violence" on the wall.
  Loot estimated at 46–50 million francs, mostly never recovered. Spaggiari was arrested in October 1976,
  escaped on 10 March 1977 by jumping from the judge's office window onto a car and riding off on a waiting
  motorcycle, and was never caught again.
- **Moon.** The 1967 Outer Space Treaty bars nations from claiming the Moon. In 1980 Dennis Hope wrote to
  the UN claiming it, got no reply, and has sold "lunar plots" since (historically $19.99 an acre). His
  sales figures are self-reported; legal experts say the certificates have no legal force.
- **Gum.** ADA: chewing sugar-free gum for 20 minutes after meals is linked to fewer cavities (more saliva
  washes food away); it doesn't replace brushing. Swallowed gum doesn't stay 7 years: it passes like other
  indigestible food within days (Duke, Mayo Clinic); swallowing a lot can cause problems.
