# DUBAI SHEIKH TYCOON 🛢️👑

A multiplayer Roblox luxury business simulator. Strike oil in the Dubai desert, build a refining and shipping empire, buy hotels, banks and luxury brands, and climb from **Oil Worker** to **Dubai Royalty** while showing off mansions, islands, yachts, jets and hypercars.

The whole game, including the map, the models and the UI, is generated from Luau code. There are no external asset IDs to break.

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

---

## Controls

| | PC | Mobile / tablet | Console |
|---|---|---|---|
| Move / drive | WASD | Thumbstick | Left stick, RT/LT throttle |
| Interact | E | Tap prompt | X / prompt button |
| Menus | Left menu grid or keys 1–9 | Tap menu grid | **Y** focuses the menu, **B** closes |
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
  Main.server.lua            boots 22 services in order
  Services/                  Data, PlayerState, Oil, Market, Contracts, Business, Shop,
                             Vehicles, Plots, Properties, Bodyguards, Ranks, Daily,
                             Social, Companies, Challenges, Leaderboard, Travel, Events…
  World/                     procedural builders (map, plots, vehicles, properties)
src/client/                  StarterPlayerScripts.Client
  UI/                        HUD, window manager, 9 menu panels, popups
  Controllers/               vehicle physics, effects, guide, chat tags
tests/                       headless test harness (Lune)
```

All gameplay logic runs on the server. The client only displays state and sends validated, rate-limited action requests.

---

## Testing

The repo includes a headless harness that runs the real game code in a mocked Roblox runtime built on [Lune](https://lune-org.github.io/docs). Lune checks every property name and type against Roblox's reflection database.

```bash
lune run tests/server_test   # boots all services, 2 players, every gameplay action, save/reload
lune run tests/client_test   # boots the UI, opens all 9 menus / 33 tabs, clicks every button, drives vehicles
lune run tests/economy_sim   # greedy "optimal player" pacing simulation
selene src                   # lint
```

Economy pacing for a perfect optimizer (real players will be slower):
Oil Company Owner ≈ 11 min · Millionaire ≈ 27 min · Business Tycoon ≈ 1h15 · Billionaire ≈ 3h45 · Sheikh ≈ 9h · Dubai Royalty ≈ 16h.

### What still needs a real Studio playtest
The harness checks logic, data flow, saving and UI construction, but it cannot simulate the Roblox physics engine or rendering. These are worth checking by hand:
- How vehicles feel. All tuning values are vehicle attributes plus constants in `Controllers/VehicleController.lua`.
- How the UI looks on actual phone and console screens.
- Sound effects. They use Roblox's built-in `rbxasset://sounds/…` files.
