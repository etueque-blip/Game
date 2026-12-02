local Runtime = require("./harness/Runtime")
local T = require("./harness/T")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local tree = Runtime.mountProject((process.cwd:gsub("/$", "")))

Runtime.runScript(tree.server.Main)
local S = tree.server.Services
local State = Runtime.require(S.StateService)
local Economy = Runtime.require(S.EconomyService)
local Progression = Runtime.require(S.ProgressionService)
local Formulas = Runtime.require(Runtime.ReplicatedStorage.Shared.Formulas)
local Layout = Runtime.require(Runtime.ReplicatedStorage.Shared.Config.CityLayout)
local CS = Runtime.CollectionService

T.section("boot")
T.check(Runtime.Workspace:FindFirstChild("City") ~= nil, "city exists")
T.check(Runtime.ReplicatedStorage:FindFirstChild("Remotes") ~= nil, "remotes exist")
Runtime.advance(1)
T.check(#Runtime.Workspace.NPCs:GetChildren() > 20, "NPCs spawned: " .. #Runtime.Workspace.NPCs:GetChildren())

T.section("join")
local alice = Runtime.addPlayer("Alice")
local d = State:Data(alice)
T.check(d ~= nil, "profile loaded")
local ok, _, snap = Runtime.request(alice, "Hello")
T.check(ok and snap and snap.cash == 0 and snap.level == 1, "Hello snapshot")
Runtime.advance(0.3)
T.check(alice.Character:FindFirstChild("RankOutfit") ~= nil, "rank outfit applied")

T.section("clicker")
for i = 1, 30 do
	Runtime.fireServer("Click", alice)
	Runtime.advance(0.1)
end
T.check(d.cash >= 30, "clicks earned cash: " .. d.cash)
T.check(d.xp > 0, "clicks earned xp: " .. d.xp)
T.eq(d.stats.clicks, 30, "click stat")
-- spam clicks in one frame are rate-limited
local before = d.stats.clicks
for i = 1, 50 do Runtime.fireServer("Click", alice) end
T.check(d.stats.clicks - before <= 16, "rate limit caps burst clicks: " .. (d.stats.clicks - before))
Runtime.advance(2)

T.section("upgrades")
d.cash = 0
local ok1, msg1 = Runtime.request(alice, "BuyUpgrade", { id = "clickValue" })
T.check(not ok1, "cannot buy without cash: " .. tostring(msg1))
Economy:AddCash(alice, 100000, "test")
local ok2 = Runtime.request(alice, "BuyUpgrade", { id = "clickValue", count = 5 })
T.check(ok2 and d.upgrades.clickValue == 5, "bought 5 click upgrades")
local ok3 = Runtime.request(alice, "BuyUpgrade", { id = "hack" })
T.check(not ok3, "unknown upgrade rejected")
local ok4 = Runtime.request(alice, "BuyUpgrade", { id = "passive", count = 3 })
T.check(ok4 and d.upgrades.passive == 3, "bought passive")
local cashBefore = d.cash
Runtime.fireServer("Click", alice)
T.check(d.cash - cashBefore >= Formulas.clickValue(d.upgrades, d.rank), "click value increased")
Runtime.advance(1)

T.section("stash collection (physical)")
Runtime.advance(120)
local stashAnchor
for _, a in ipairs(CS:GetTagged("CollectPoint")) do
	if a:GetAttribute("Kind") == "stash" then stashAnchor = a end
end
T.check(stashAnchor ~= nil, "stash anchor exists")
local prompt = stashAnchor:FindFirstChild("CollectPrompt")
T.check(prompt ~= nil, "stash has prompt")
local c0 = d.cash
Runtime.teleport(alice, Vector3.new(0, 0, 0))
Runtime.triggerPrompt(prompt, alice)
T.eq(d.cash, c0, "cannot collect from far away")
Runtime.teleport(alice, stashAnchor.Position - Vector3.new(0, 2.6, 0))
Runtime.triggerPrompt(prompt, alice)
T.check(d.cash > c0, "collected stash at the safe: +" .. (d.cash - c0))
T.check(#Runtime.sent(alice, "Event", "collect") > 0, "collect effect sent")

T.section("bank")
local ok5 = Runtime.request(alice, "Bank", { op = "deposit", amount = 1000 })
T.check(not ok5, "no ATM nearby -> rejected")
local atm = Layout.point("hideout", "atm")
Runtime.teleport(alice, atm)
local cashB = d.cash
local ok6 = Runtime.request(alice, "Bank", { op = "deposit", amount = 1000 })
T.check(ok6 and d.bank == 1000 and d.cash == cashB - 1000, "deposit at ATM")
local ok7 = Runtime.request(alice, "Bank", { op = "withdraw", amount = 5e9 })
T.check(ok7 and d.bank == 0, "withdraw clamps to balance")
local ok8 = Runtime.request(alice, "Bank", { op = "deposit", amount = -5 })
T.check(not ok8, "negative amount rejected")
local ok9 = Runtime.request(alice, "Bank", { op = "deposit", amount = 0/0 })
T.check(not ok9, "NaN rejected")

T.section("levels & ranks")
local lvl = d.level
Progression:AddXp(alice, 5000)
T.check(d.level > lvl, "levelled up to " .. d.level)
T.check(#Runtime.sent(alice, "Event", "levelup") > 0, "levelup event")
d.cash = 0; d.bank = 0
local okP = Runtime.request(alice, "Promote")
T.check(not okP, "promotion needs money")
Economy:AddCash(alice, 1e6)
local okP2, msgP = Runtime.request(alice, "Promote")
T.check(okP2 and d.rank == 2, "promoted: " .. tostring(msgP))
T.check(#Runtime.sent(alice, "Event", "rankup") > 0, "rankup event")
d.level = 1
local okP3 = Runtime.request(alice, "Promote")
T.check(not okP3, "level gate on promotion")

T.section("persistence")
local cashSaved, rankSaved = d.cash, d.rank
Runtime.removePlayer(alice)
local store = Runtime.stores["MafiaEmpire_Players_v1"]
local saved = store["p_" .. alice.UserId]
T.check(saved ~= nil and saved.cash == cashSaved and saved.rank == rankSaved, "saved on leave")
T.check(saved._lock == nil, "session lock released")
Runtime.Players.list = {}
-- rejoin with the same user id
local again = { Name = "Alice2" }
local p2 = Runtime.addPlayer("Alice")
-- simulate same account: copy saved data under the new id
store["p_" .. p2.UserId] = saved
Runtime.removePlayer(p2)

T.section("plaza: daily reward + taxi")
local carl = Runtime.addPlayer("Carl")
local dc = State:Data(carl)
local chest
for _, a in ipairs(CS:GetTagged("CollectPoint")) do
	if a:GetAttribute("Kind") == "daily" then chest = a end
end
T.check(chest ~= nil and chest:FindFirstChild("CollectPrompt") ~= nil, "daily chest has a prompt")
Runtime.teleport(carl, chest.Position - Vector3.new(0, 2.6, 0))
local before = dc.cash
Runtime.triggerPrompt(chest.CollectPrompt, carl)
T.check(dc.cash > before and dc.daily.streak == 1, "daily reward claimed: +" .. (dc.cash - before))
local before2 = dc.cash
Runtime.triggerPrompt(chest.CollectPrompt, carl)
T.eq(dc.cash, before2, "daily reward cannot be claimed twice")
Runtime.clock.t += 21 * 3600
Runtime.triggerPrompt(chest.CollectPrompt, carl)
T.check(dc.daily.streak == 2, "streak continues next day")
local okT = Runtime.request(carl, "Taxi", { dest = "police" })
T.check(not okT, "taxi needs a stand nearby")
Runtime.teleport(carl, Layout.TaxiStands[1].pos)
local cashT = dc.cash
local okT2, msgT = Runtime.request(carl, "Taxi", { dest = "police" })
Runtime.advance(1.2)
local rootPos = carl.Character.HumanoidRootPart.Position
T.check(okT2 and dc.cash < cashT and (rootPos - Layout.point("police", "door")).Magnitude < 15, "taxi ride works: " .. tostring(msgT))
local okT3 = Runtime.request(carl, "Taxi", { dest = "nowhere" })
T.check(not okT3, "unknown destination rejected")
T.check(dc.stats.taxis == 1, "taxi stat counted")

T.section("sync")
local bob = Runtime.addPlayer("Bob")
Runtime.clearOutbox()
Economy:AddCash(bob, 50)
Runtime.advance(0.3)
local syncs = Runtime.sent(bob, "Sync")
T.check(#syncs > 0 and syncs[#syncs][1].cash == 50, "cash patch synced")

local okAll = T.summary(Runtime)
if Runtime.warnings then
	print("warnings:", #Runtime.warnings)
	for i = 1, math.min(10, #Runtime.warnings) do print("  ", Runtime.warnings[i]) end
end
process.exit(if okAll then 0 else 1)
