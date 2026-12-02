# DUBAI SHEIKH TYCOON 🛢️👑

A multiplayer Roblox luxury business simulator. Strike oil in the Dubai desert, build a refining and shipping empire, buy hotels, banks and luxury brands, and climb from **Oil Worker** to **Dubai Royalty** while showing off mansions, islands, yachts, jets and hypercars.

The whole game, including the map, the models and the UI, is generated from Luau code. There are no external asset IDs to break.

![Downtown at sunset](docs/screenshots/world_downtown_sunset.jpg)

## Screenshots

> **What these pictures are.** They are made from the game's own code, but they are **not Roblox engine screenshots**. The world shots are Blender Cycles renders of the exact parts and terrain that the game generates (`tests/scene_dump.luau` → `tests/render/blender_render.py`). The UI shots re-draw the live `PlayerGui` tree in Chromium (`tests/ui_dump.luau` → `tests/render/ui_render.js`): every size, position, colour, gradient and text comes from the running UI code. In Studio, Roblox's own lighting, materials and fonts will look somewhat different. Builder Sans is shown here with the similar Figtree font.

| | |
|---|---|
| ![HUD](docs/screenshots/ui_hud.jpg) HUD with the **EXTRACT OIL** button, live oil price and toasts | ![Downtown at night](docs/screenshots/world_downtown_night.jpg) Downtown at night: window lights and street lamps |
| ![Oil panel](docs/screenshots/ui_panel_oil.jpg) Oil Empire panel | ![Oil field](docs/screenshots/world_oilfield_day.jpg) A player's oil field: rigs, refinery, tanks and HQ |
| ![Oil Rush panel](docs/screenshots/ui_panel_clicker.jpg) Oil Rush: auto extractors | ![Oil field at night](docs/screenshots/world_oilfield_night.jpg) The same field at night |
| ![Dealership](docs/screenshots/ui_panel_shop_cars.jpg) Dealership with rotating 3D previews | ![Car meet](docs/screenshots/world_carmeet_day.jpg) Car Meet Plaza |
| ![Properties](docs/screenshots/ui_panel_shop_properties.jpg) Property shop | ![Palm mansion](docs/screenshots/world_palm_mansion.jpg) Palm mansions with pools |
| ![Market](docs/screenshots/ui_panel_market.jpg) Oil market with live price chart | ![Marina](docs/screenshots/world_marina_day.jpg) Dubai Marina, with balcony and twisted towers |
| ![Dashboard](docs/screenshots/ui_panel_dashboard.jpg) Empire dashboard | ![Palm aerial](docs/screenshots/world_palm_aerial.jpg) The Palm and World Islands |
| ![Business](docs/screenshots/ui_panel_business.jpg) Business empire | ![Island estate](docs/screenshots/world_island_estate.jpg) A private island estate |
| ![Settings](docs/screenshots/ui_panel_settings.jpg) Graphics settings (Auto/Low/Medium/High/Ultra) | ![Skyline](docs/screenshots/world_skyline_day.jpg) Skyline by day |
| ![Goals](docs/screenshots/ui_panel_goals.jpg) Daily missions | ![Supercar close-up](docs/screenshots/world_supercar_closeup.jpg) Supercars at sunset |
| ![Phone HUD](docs/screenshots/ui_hud_phone.jpg) Phone (844×390): the UI scales down | ![Phone panel](docs/screenshots/ui_panel_phone.jpg) A phone-sized panel |
| ![Sail Hotel](docs/screenshots/world_sail_hotel.jpg) The Sail Hotel in front of the skyline | ![Sail Hotel at night](docs/screenshots/world_sail_hotel_night.jpg) Its sail glows at night |
| ![Golden Frame](docs/screenshots/world_golden_frame.jpg) The Golden Frame | ![Future Museum](docs/screenshots/world_future_museum.jpg) The ring-shaped Future Museum |
| ![Future Museum at night](docs/screenshots/world_future_museum_night.jpg) Its calligraphy windows light up at night | |

![Map overview](docs/map-overview.png)

---

## Play it in Roblox Studio

**Option A: open the prebuilt place**
1. Open `build/DubaiSheikhTycoon.rbxlx` in Roblox Studio.
2. Press **Play**, or use **Test → Start** with 2+ players to try the multiplayer features.

**Option B: live-sync with [Rojo](https://rojo.space) (for development)**
```bash
rojo serve default.project.json        # then connect from the Rojo Studio plugin
rojo build default.project.json -o build/DubaiSheikhTycoon.rbxlx
```

**Before publishing**
- *Game Settings → Security → Enable Studio Access to API Services*. Saving, the global leaderboard and companies need DataStores. Without it the game still runs in Studio, but progress is kept in memory only and a warning is printed.
- Set the **server size to 8 players**. Each server has 8 oil fields, 8 Palm mansion lots, 8 private islands and 8 penthouse floors.

---

## Features

### 🛢️ Oil business
- Every player gets a desert oil field, **$25,000**, and a Starter Pumpjack on a Common reserve.
- **Survey** 6 sites with seismic scans that take 12 s. Reserves roll a rarity: Common, Rich, Rare, **Legendary Black Gold** or **Sheikh's Fortune** (up to 8x output). The Geology tech improves the odds.
- **Underground reserves** run out over time. Survey again to find new oil. Upgrading a rig drills deeper and extends its reserve.
- **6 rig tiers** (Pumpjack → Sovereign Super Rig), each with its own 3D model and animated pumpjacks.
- **Pipelines** send oil to storage automatically. Without one, walk to the rig and press E to collect.
- **Storage tanks**, **refineries** (refined fuel sells for 1.65x crude), and a **port terminal**.
- **Fleet**: 3 truck types and 3 tanker ships (up to VLCC supertankers). Trucks visibly drive off your field. Vehicles carry oil to buyers, and each trip costs fuel.
- **Dynamic oil prices**: a shared, mean-reverting market with news events (OPEC cut, supply glut, shipping disruption, sandstorm, geological breakthrough…).
- **Contracts**: local, regional and **international export** contracts (ships only), with locked premium prices, deposits and deadlines. Your fleet delivers them automatically.
- **Staff**: workers, engineers, security and managers, each with salaries. An unpaid payroll halves staff efficiency.
- **Field incidents**: breakdowns, pipeline leaks, oil theft and gushers. Repair for free at the rig, or pay for an emergency crew.
- **Technology**: drilling, refining, storage, logistics and geology.
- **Profit & loss**: revenue and expenses by category, 10-minute profit per minute, and lifetime stats.

### ⛏️ Oil Rush: click to earn
- A big black-and-gold **EXTRACT OIL** button at the bottom of the screen (or **C** / **R2**). Each click pays **$10** and shows a floating "+$10", an oil splash, a drill animation and a sound.
- **7 click levels**: $10 → $25 → $50 → $100 → $250 → $500 → $1,000 per click, each upgrade costing more.
- **5 auto extractors**, each paying every 5 seconds, wherever you are in the city: Basic Oil Pump ($100), Advanced Oil Pump ($500), Industrial Oil Rig ($5K), Mega Oil Rig ($25K) and Dubai Super Refinery ($100K). You can own up to 25 of each, prices rise with every one, and the ones you own appear on your oil field. They earn **offline only once you hire a manager**.
- **Multipliers**: 2x / 5x / 10x money boosts (bought, earned from achievements or daily rewards; only the strongest one runs), **VIP** (x1.5 click and pump income and +10% on everything; set `VIP_GAMEPASS_ID` in `Config/Clicker.lua` to sell it as a game pass), and server-wide **💸 Double Money Rush** events. The total is capped at x20.
- **13 achievements**, including First $1,000, $100,000, $1 Million, $1 Billion and **First Oil Empire**, each with a reward.
- **Server-authoritative**: the client only sends "I clicked". The server works out the value, allows at most 12 clicks per second (with a short burst), and saves everything.

### 🏢 Business empire
Real Estate, Hotels, Shopping Malls, Construction, Shipping, Aviation, Banks and Luxury Brands. Each pays income every second and has 50 upgrade levels, with named milestones at 10/25/40/50 that double its income.

### 💎 Dubai luxury lifestyle
- **Cars**, all with original names: Dune Commander G6 (G-Class style), Veloce Rossa F8 (Ferrari style), Tempesta V12 (Lamborghini style), Regalia Phantom (Rolls-Royce style), Aurum Hyperion (Bugatti style), plus pickups, buggies and GTs.
- **Helicopters**, **private jets** and **yachts**, all drivable.
- **Mansions** on your own Palm lot (4 tiers up to a Royal Palace), **penthouses** in the Marina Sky Tower, and **private islands** in the World Islands. All three are built in the world and can be visited.
- **Private garages** raise how many cars you can own and show your cars beside your mansion.
- **Personal security**: bodyguard NPCs follow you and reduce oil theft.
- **Paint shop** with 14 finishes. Gold, Chrome, Diamond and the Royal paints are rank rewards.

### 🏙️ The city
Downtown with the Sky Tower (a Burj Khalifa-style tower with an elevator to its observation deck), dancing fountains and a live global leaderboard screen. Also: Grand Mall, Emirates Motors dealership, Dubai Oil Exchange with a live price ticker, Business Bay, Car Meet Plaza, Dubai Marina, the Palm islands, the Sail Hotel, World Islands, Jebel Port, Dubai International Airport, the desert highway and a day/night cycle. Every building's prompt opens its own menu.

### 🤝 Multiplayer
- Visit other players' mansions, islands, penthouses and oil fields, and give their mansions ⭐ stars.
- **Business partnerships**: +5% income each while partners play together.
- **Trading** of cash, crude and refined fuel, with both sides confirming.
- **Companies**: found one with a filtered name and tag, invite players, set roles, deposit to a shared treasury (members' sales also add 3%), and buy company-wide perks. Companies are saved across servers.
- **Car meets** and **yacht parties**: hosted events where attendees earn rewards.
- **Business challenges**: timed server-wide competitions with live standings and prizes.
- **Global richest-player leaderboard** across all servers, plus a live server leaderboard.

### 📈 Progression
| Rank | Net worth | Highlights unlocked |
|---|---|---|
| Oil Worker | $0 | Starter oil field |
| Oil Company Owner | $150K | Derrick rigs, real estate, partnerships, companies |
| Millionaire | $1M | Port & tankers, international contracts, hotels, malls, yachts, helicopters, penthouses, car meets |
| Business Tycoon | $20M | Mega rigs, construction, shipping, jets, mega mansions, yacht parties |
| Billionaire | $1B | Super rigs, aviation, banks, private islands, hypercars |
| Sheikh | $25B | Luxury brands, Royal Palace, free Golden Falcon hypercar |
| Dubai Royalty | $250B | Free Royal limousine, jet and gigayacht, plus a crown title |

Every rank-up gives cash, unlocks and exclusive rewards. The rank shows on the overhead name tag and in chat.

### 🎁 Daily & live content
7-day login streak (day 7 is a Royal Crate with a rare vehicle), 3 daily business missions plus a bonus, 3 weekly oil contracts, **rare vehicle drops** in the city (first to claim keeps it), a **limited-time luxury shop** that rotates every 4 hours, **Weekend Oil Boom**, and 7 **seasonal Dubai events** (National Day fireworks, Shopping Festival discounts, Desert Rally, Gold Souk, Summer Surprises, Energy Summit, Airshow), each with an exclusive item.

### 💾 Saving
All progress is saved with session-locked DataStores: money, oil, rigs, tech, fleet, staff, businesses, vehicles, paints, properties, missions, contracts and settings. It autosaves every 90 s, saves when you leave and on server shutdown. **Offline earnings** cover 2–10 h depending on managers.

### 🎨 Graphics & performance
- **Future lighting** with a keyframed day/night cycle: sunrise, day, sunset and night, with real colour grading, bloom, sun rays and depth of field.
- Skyscraper **window lights** and **street lamps** switch on at night. Fountains, pool lights, smoke, steam and sandstorms are animated.
- **Living city**: traffic and taxis on the roads, airliners landing at the airport, a helicopter circling the Sky Tower and boats on the sea.
- **Detailed vehicles**: interiors with seats, dashboard and steering wheel; working **headlights, brake lights and indicators**; wheels that spin and steer; suspension that follows the road; doors that open (**F** at the car); and an engine sound whose pitch follows your speed.
- **StreamingEnabled**, `StreamingMesh` LOD on the towers, and distance culling for lights, particles and vehicle effects.
- **Settings → Graphics: Auto / Low / Medium / High / Ultra.** Auto picks Low or Medium on phones (never Ultra), High on consoles and a level based on Roblox's quality slider on PC. Ultra can be chosen by hand, with a warning on mobile.
- **Map QC**: an automated check found and fixed 47 floating objects. 0 of the 9,031 generated parts float now.

### 🏗️ Using your own building models
The buildings are generated in code, but you can replace them with 3D models from the internet without touching any code:

1. **Get a model.** Use the Roblox Creator Store (Toolbox), or download a free `.fbx`, `.obj` or `.glb` (for example a CC0 model from Poly Pizza, Kenney or Sketchfab; check the license).
2. **Import it in Studio:** *File → Import 3D*. This uploads the mesh to your Roblox account; a game script can't download models from the internet itself.
3. Group the parts into a **Model** and put it in **ServerStorage**, in a Folder named `ImportedModels`:
   - `ImportedModels/Towers/…`: any number of models for the city towers (each tower takes one, in turn)
   - `ImportedModels/SailHotel`, `ImportedModels/GoldenFrame`, `ImportedModels/FutureMuseum`: the landmarks
4. Press **Play**. Each import is scaled to the building it replaces, placed on the same spot, anchored, and **stripped of all scripts**, because Toolbox models often hide backdoors. The Output shows how many buildings were replaced.

For good phone performance, keep each model under about 20k triangles and set its MeshParts' *CollisionFidelity* to **Box**. Landmarks with gameplay (the Sky Tower deck, the Exchange, the mall, the dealership) stay procedural so their doors and prompts keep working.

---

## Controls

| | PC | Mobile / tablet | Console |
|---|---|---|---|
| Move / drive | WASD | Thumbstick | Left stick, RT/LT throttle |
| Interact | E | Tap prompt | X / prompt button |
| Extract oil (click) | Click the button or **C** | Tap the button | **R2** |
| Menus | Left menu grid or keys 1–9, 0, −, = | Tap menu grid | **Y** focuses the menu, **B** closes |
| Open / close car doors | **F** at the car | Tap the prompt | Prompt button |
| Aircraft climb / descend | E / Q | On-screen ▲ ▼ buttons | R1 / L1 |
| Exit vehicle | Space | Jump button | A |

The UI scales to any screen size. Every button works with gamepad selection.

---

## Project layout

```
default.project.json         Rojo project
src/shared/                  ReplicatedStorage.Shared
  Config/                    every tunable number (economy, ranks, vehicles, events…)
  Formulas.lua               pure economy maths (server & client)
  Locations.lua              world layout
src/server/                  ServerScriptService.Server
  Models/                    vehicle, property and street-furniture builders (shared so
                             the UI can show 3D previews)
src/server/                  ServerScriptService.Server
  Main.server.lua            boots 23 services in order
  Services/                  Data, PlayerState, Oil, Market, Contracts, Business, Clicker,
                             Shop, Vehicles, Plots, Properties, Bodyguards, Ranks, Daily,
                             Social, Companies, Challenges, Leaderboard, Travel, Events…
  World/                     procedural builders (map, oil plots) and ImportedModels,
                             which swaps in buildings you import in Studio
src/client/                  StarterPlayerScripts.Client
  UI/                        HUD, EXTRACT OIL button, window manager, 12 menu panels
  Controllers/               graphics/lighting, ambient traffic, vehicle physics & FX,
                             effects, guide, chat tags
tests/                       headless test harness (Lune), scene/UI exporters
tests/render/                Blender + Chromium renderers and the map QC script
```

All gameplay logic runs on the server. The client only displays state and sends validated, rate-limited action requests.

---

## Testing

The repo includes a headless harness that runs the real game code in a mocked Roblox runtime built on [Lune](https://lune-org.github.io/docs). Lune checks every property name and type against Roblox's reflection database.

```bash
lune run tests/server_test   # boots all services, 2 players, every gameplay action, save/reload, model imports
lune run tests/client_test   # boots the UI, clicks EXTRACT OIL, opens every menu and tab, clicks every button, drives vehicles
lune run tests/economy_sim   # greedy "optimal player" pacing simulation (oil + businesses + clicking)
selene src                   # lint
```

Economy pacing for a perfect optimizer (real players will be slower):
Oil Company Owner ≈ 6 min · Millionaire ≈ 19 min · Business Tycoon ≈ 1h · Billionaire ≈ 3h25 · Sheikh ≈ 8h15 · Dubai Royalty ≈ 15h.

**Pictures and map QC** (needs Blender's `bpy` module and Node with Playwright):
```bash
lune run tests/scene_dump > scene.txt          # every part + terrain fill as JSON (after the @@JSON@@ marker)
python tests/render/qc_floating.py scene.json  # lists floating parts
python tests/render/blender_render.py scene.json out/      # world renders
lune run tests/ui_dump > ui.txt                # live UI trees as JSON (after the @@UI@@ marker)
python tests/render/blender_previews.py ui.json previews/  # dealership / property card previews
node tests/render/ui_render.js ui.json previews/ out/ ui_out/   # UI screenshots
```

### What still needs a real Studio playtest
The harness checks logic, data flow, saving and UI construction, but it cannot simulate the Roblox physics engine or rendering. These are worth checking by hand:
- How vehicles feel. All tuning values are vehicle attributes plus constants in `Controllers/VehicleController.lua`.
- How the UI looks on actual phone and console screens, and the real Roblox fonts and lighting compared with the preview pictures.
- Sound effects. They use Roblox's built-in `rbxasset://sounds/…` files. Engine sounds are placeholders: swap in uploaded audio IDs in `src/shared/Config/Audio.lua`.
- Frame rate on low-end phones at the Low and Medium settings.
