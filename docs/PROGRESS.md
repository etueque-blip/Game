# MAFIA EMPIRE — Progress & Continuation Guide

_Last saved: 2026-12-02 (mid Stage 1, client UI in progress)_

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
| 1 | City, data, money, clicker, XP, ranks, level-up | **Server done & tested.** Client: Theme, Lib, Root, Store, Sound, Notify, Effects, HUD, Clicker, Panels written. **Remaining:** Upgrades panel, Rank panel, ATM dialog, prompt router, collect billboards, WorldFX/Weather, `Main.client.luau`, lint pass, commit. |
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
4. Resume at "Remaining" for Stage 1 above, then Stage 2 → 5 in order.
