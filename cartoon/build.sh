#!/usr/bin/env bash
# All five steps in one command (idea -> facts -> code -> check -> render).
#   ./build.sh en             voiced by ElevenLabs
#   ./build.sh ru --estimate  no voice, guessed timings (preview)
set -euo pipefail
cd "$(dirname "$0")"
lang=${1:-en}; shift || true
python3 voice.py "$lang" "$@"                 # voice + word timings
rm -rf "out/$lang/stills"
node render.js "$lang" --sheet 3 >/dev/null   # stills to check by eye
node render.js "$lang"                        # every frame -> frames.mp4
python3 audio.py "$lang"                      # music + effects + voice -> final mp4
