# Dubai Sheikh Tycoon: progress & how to continue

_Last updated: 2026-12-02_

## Where things are

- **GitHub:** repository `etueque-blip/Game`, branch **`claude/dubai-sheikh-tycoon-n6x8nk`**. All work is committed and pushed there. `main` does not contain this game.
- **Playable place:** `build/DubaiSheikhTycoon.rbxlx`. Open it in Roblox Studio and press Play.
- **Source:** `src/` (a Rojo project, `default.project.json`). The README describes every system.

## Status: complete and tested

| Area | State |
|---|---|
| Oil business (rigs, surveys, storage, refineries, pipelines, fleet, contracts, staff, tech, incidents) | ✅ Done |
| 8 businesses with upgrades | ✅ Done |
| Luxury lifestyle (cars, helicopters, jets, yachts, mansions, penthouses, islands, garages, bodyguards, paints) | ✅ Done |
| Dubai city map (Sky Tower, Marina, Palm, malls, airport, port, highways, oil fields) | ✅ Done |
| Multiplayer (visits, partnerships, trading, companies, car meets, yacht parties, challenges, global leaderboard) | ✅ Done |
| 7 ranks, daily/weekly/seasonal/weekend/limited content | ✅ Done |
| Click-to-earn (EXTRACT OIL button, 7 click levels, 5 auto extractors, boosts, VIP, 13 achievements) | ✅ Done |
| Graphics (Future lighting, day/night, window and street lights, traffic, aircraft, boats, vehicle lights, doors and engine sound) | ✅ Done |
| Performance (StreamingEnabled, LOD, distance culling, Low/Medium/High/Ultra settings) | ✅ Done |
| Saving (session-locked DataStores, autosave, offline earnings) | ✅ Done |
| Map QC (0 floating parts) and preview pictures in `docs/screenshots/` | ✅ Done |
| Building upgrade: facade fins, 8 tower styles, 7 rooftop designs, new Sail Hotel, Golden Frame, Future Museum | ✅ Done |
| Slots for your own building models (`ServerStorage/ImportedModels`, see README) | ✅ Done |

Checks at the last commit: `selene src` reports 0 errors and 0 warnings, `lune run tests/server_test` and `lune run tests/client_test` both pass, and `rojo build` succeeds.

## Still to check by hand in Roblox Studio

The headless tests cannot simulate Roblox physics or rendering, so these need a real playtest:

1. How the vehicles drive. Tuning values are in the vehicle configs and `src/client/Controllers/VehicleController.lua`.
2. How the UI looks on a real phone and console.
3. Frame rate on low-end phones at the Low and Medium settings.
4. Sounds. Engine sounds are built-in placeholders; put uploaded audio IDs in `src/shared/Config/Audio.lua`.
5. Before publishing: enable *Studio Access to API Services*, set the server size to 8, and optionally set `VIP_GAMEPASS_ID` in `src/shared/Config/Clicker.lua`.

## Ideas if you want to keep developing

- Replace the placeholder engine sounds with real recorded audio.
- Import real 3D building or car models in Studio and drop them into `ServerStorage/ImportedModels` (README → "Using your own building models"). Buildings swap in automatically; cars would need a similar hook.
- Upgrade the Grand Mall, the dealership and the Exchange facades the same way as the towers.
- Run a balance pass after real players have tried it. The pacing targets are in the README.

## Continuing in a new Claude Code session

1. Start the session on repository `etueque-blip/Game` and tell Claude:
   > Continue Dubai Sheikh Tycoon on branch `claude/dubai-sheikh-tycoon-n6x8nk`. Read PROGRESS.md and README.md first.
2. Check out the branch: `git fetch origin claude/dubai-sheikh-tycoon-n6x8nk && git checkout claude/dubai-sheikh-tycoon-n6x8nk`
3. Tools used (install if missing): Rojo 7.7.1, selene 0.33.0, Lune 0.11.2, Node 22 with Playwright. Rendering pictures also needs Blender's `bpy` Python module.
4. Before changing anything, run these to confirm a clean start:
   ```bash
   selene src
   lune run tests/server_test
   lune run tests/client_test
   rojo build default.project.json -o build/DubaiSheikhTycoon.rbxlx
   ```
5. After every finished step: run the tests, rebuild the place, update this file, then commit and push.

## Restoring from the ZIP backup

The ZIP holds this whole branch as of the last commit. Unzip it, then either open `build/DubaiSheikhTycoon.rbxlx` in Studio, or run `rojo serve default.project.json` and connect from the Rojo plugin.
