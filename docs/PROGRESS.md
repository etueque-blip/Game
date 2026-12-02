# MAFIA EMPIRE — Progress & Continuation Guide

_Last saved: 2026-12-02 — Stage 1 playable + Sunset Plaza update (pending in-Studio playtest)_

## How the project is built
- **Roblox Studio + Luau**, synced with **Rojo 7** (`default.project.json`).
  - `src/shared` → `ReplicatedStorage.Shared` (configs, formulas, utils, Net)
  - `src/server` → `ServerScriptService.Server` (Main.server.luau bootstrap, Services, Core, World)
  - `src/client` → `StarterPlayer.StarterPlayerScripts.Client` (Store, UI, Controllers)
- Build a place file: `rojo build -o MafiaEmpire.rbxlx` then open in Studio,
  or `rojo serve` + the Rojo Studio plugin.
- The city is generated procedurally at server start (`src/server/World`), ~9.7k parts.
- Tests (Lune harness that emulates Roblox, validates property names against the API dump):
  - `lune run tests/city.luau` — builds the whole city headless
  - `lune run tests/stage1.luau` — boots the real server code with fake players (34 checks, all passing)

## Stage status
| Stage | Scope | Status |
|---|---|---|
| 1 | City, data, money, clicker, XP, ranks, level-up | **Done.** Server + client written; tests pass (stage1 34/34, client 8/8). Playable via `build/MafiaEmpire.rbxlx`. Needs a real in-Studio playtest for feel/visual tuning. |
| 1b | Spawn plaza, Daily Reward, Taxi fast travel, leaderboard, leaderstats, First Steps guide with arrows/compass, sunset start, terrain grass, clouds | **Done** (stage1 42/42, client 14/14) |
| 2 | 4 jobs, physical collection, businesses, passive income | Not started (CollectService + safes/payroll anchors already exist) |
| 3 | Police NPCs, traffic stops, bribery, arrests, police contacts | Not started (NPC configs for police hierarchy exist) |
| 4 | Government officials, corruption, influence, phone | Not started (NPC configs exist) |
| 5 | Families, district control, 6 vehicles, final graphics | Not started (turf points, dealership podiums exist) |

## Server files (done)
Core: `Remote` (secure router, rate limits, validation), `DataSchema`, `Outfits`.
Services: `DataService` (session-locked DataStore, autosave, BindToClose), `StateService` (sync),
`EconomyService` (cash/bank/ATM), `ProgressionService` (XP, levels, 12 ranks, promotion),
`ClickerService` (clicks, upgrades, stash), `CollectService` (physical COLLECT prompts),
`PromptService`, `AppearanceService` (rank outfits + name tags), `EnvironmentService`
(day/night, rain, post FX), `NPCService`.

## Verified assets
All sound ids in `src/shared/Config/Sounds.luau` are public Roblox / ProSoundEffects / APM assets.
Animations: R15Idle 507766388, R15Walk 507777826 (Roblox).

## To continue in a new session
1. Clone the repo, checkout branch `claude/mafia-empire-roblox-25brcn`.
2. Install tools if missing: `cargo install rojo selene lune --locked`.
3. Run `lune run tests/stage1.luau` to confirm the baseline.
4. Continue with Stage 2 (jobs, businesses, vehicles core), then 3 → 5 in order.
5. Also run `lune run tests/client.luau` (client smoke test).
