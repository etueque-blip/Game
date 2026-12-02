# MAFIA EMPIRE (Roblox)

Mafia tycoon + roleplay: start as a Nobody, hustle, work jobs, buy businesses, corrupt police
and politicians, build a family and take over the city.

## Play it in Roblox Studio
1. Open `build/MafiaEmpire.rbxlx` in Roblox Studio (or rebuild it: `rojo build -o build/MafiaEmpire.rbxlx`).
2. Press **Play** (F5). The city is generated when the server starts (~10 seconds).
3. To save progress in Studio: *Game Settings → Security → Enable Studio Access to API Services*
   (otherwise saves are kept in memory for that session only).
4. To play online: *File → Publish to Roblox*, then open the experience from the Roblox website.

## Develop
- Live sync: `rojo serve` + the Rojo Studio plugin.
- Tests (no Studio needed): `lune run tests/stage1.luau`, `lune run tests/client.luau`, `lune run tests/city.luau`.
- Progress & roadmap: `docs/PROGRESS.md`.
