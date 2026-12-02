--!strict
-- Enterable, gameplay-relevant buildings. Interactive spots are tagged anchors:
--   CollectPoint (Kind, Id, Label)   physical money collection (server prompts)
--   UIPrompt     (UI, Id, Action, Object) opens a client menu after server validation
--   NPCSpot      (Npc)               where NPCService spawns a character
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Kit = require(script.Parent.Kit)
local Props = require(script.Parent.Props)

local Buildings = {}
local C = Kit.C
local M = Kit.mat

local function B(id: string)
	return Layout.Buildings[id]
end

local function at(b: any, name: string): CFrame
	return b.cf * CFrame.new(b.points[name])
end

-- Interactive helpers ---------------------------------------------------------
function Buildings.collectPoint(parent: Instance, cf: CFrame, kind: string, id: string, label: string, style: string?): Part
	-- a heavy steel safe with a gold dial; the anchor sits in front of it
	local m = Kit.model(parent, "Safe_" .. kind .. "_" .. id)
	local safeCf = cf * CFrame.new(0, 0, 2.5)
	local body = if style == "box" then Color3.fromRGB(70, 50, 30) else Color3.fromRGB(42, 44, 48)
	Kit.part(m, Vector3.new(4, 5, 3.4), safeCf * CFrame.new(0, 2.9, 0), body, M("Metal"))
	Kit.deco(m, Vector3.new(3.2, 4.2, 0.3), safeCf * CFrame.new(0, 2.9, -1.75), body:Lerp(C.black, 0.3), M("Metal"))
	Kit.cyl(m, 0.4, 1.4, safeCf * CFrame.new(0.4, 3.4, -1.95) * CFrame.Angles(0, math.pi / 2, 0), C.gold, M("Metal"), false)
	Kit.deco(m, Vector3.new(0.3, 1.6, 0.3), safeCf * CFrame.new(-1, 2.6, -2), C.gold, M("Metal"))
	-- green floor marker
	local ring = Kit.deco(m, Vector3.new(0.12, 6, 6), cf * CFrame.new(0, 0.48, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(40, 220, 110), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 0.45 })
	local _ = ring
	local a = Kit.anchor(m, "CollectAnchor", cf.Position, "CollectPoint", { Kind = kind, Id = id, Label = label })
	a.CFrame = cf * CFrame.new(0, 2.6, 0)
	-- cash pallet spot (client stacks visible cash here)
	local pallet = Kit.part(m, Vector3.new(3.4, 0.4, 3.4), safeCf * CFrame.new(3.8, 0.6, 0), C.wood, M("WoodPlanks"))
	pallet.Name = "CashPallet"
	a:SetAttribute("PalletPath", pallet:GetFullName())
	return a
end

function Buildings.uiPrompt(parent: Instance, pos: Vector3, ui: string, id: string, action: string, object: string, radius: number?): Part
	return Kit.anchor(parent, "UI_" .. ui .. "_" .. id, pos, "UIPrompt", { UI = ui, Id = id, Action = action, Object = object, Radius = radius or 10 })
end

function Buildings.npcSpot(parent: Instance, cf: CFrame, npcId: string): Part
	local a = Kit.anchor(parent, "NPC_" .. npcId, cf.Position, "NPCSpot", { Npc = npcId })
	a.CFrame = cf * CFrame.new(0, 2.6, 0)
	return a
end

-- Furniture -------------------------------------------------------------------
local function desk(parent: Instance, cf: CFrame, color: Color3?, computer: boolean?)
	local m = Kit.model(parent, "Desk")
	local c = color or Color3.fromRGB(80, 56, 40)
	Kit.part(m, Vector3.new(6, 0.4, 3), cf * CFrame.new(0, 3, 0), c, M("Wood"))
	Kit.part(m, Vector3.new(5.6, 2.8, 0.3), cf * CFrame.new(0, 1.5, 1.3), c:Lerp(C.black, 0.2), M("Wood"))
	for _, x in ipairs({ -2.8, 2.8 }) do
		Kit.deco(m, Vector3.new(0.3, 2.8, 2.8), cf * CFrame.new(x, 1.5, 0), c:Lerp(C.black, 0.2), M("Wood"))
	end
	if computer then
		Kit.deco(m, Vector3.new(2.2, 1.4, 0.2), cf * CFrame.new(0, 4.1, 0.8), C.black, M("SmoothPlastic"))
		Kit.deco(m, Vector3.new(2, 1.2, 0.05), cf * CFrame.new(0, 4.1, 0.68), Color3.fromRGB(80, 150, 230), Enum.Material.Neon)
	end
	-- chair behind the desk
	Kit.part(m, Vector3.new(2, 0.4, 2), cf * CFrame.new(0, 1.8, 3), Color3.fromRGB(30, 30, 32), M("Leather"))
	Kit.deco(m, Vector3.new(2, 2.4, 0.3), cf * CFrame.new(0, 3.2, 4), Color3.fromRGB(30, 30, 32), M("Leather"))
	return m
end
Buildings.desk = desk

local function counter(parent: Instance, cf: CFrame, length: number, color: Color3, top: Color3?)
	Kit.part(parent, Vector3.new(length, 3.4, 2.4), cf * CFrame.new(0, 2.1, 0), color, M("Wood"))
	Kit.part(parent, Vector3.new(length + 0.4, 0.3, 2.8), cf * CFrame.new(0, 3.95, 0), top or C.black, M("Marble"))
end

local function sofa(parent: Instance, cf: CFrame, color: Color3, length: number?)
	local L = length or 7
	local m = Kit.model(parent, "Sofa")
	Kit.part(m, Vector3.new(L, 1.4, 3), cf * CFrame.new(0, 1.3, 0), color, M("Fabric"))
	Kit.part(m, Vector3.new(L, 2.2, 0.8), cf * CFrame.new(0, 2.4, 1.2), color, M("Fabric"))
	Kit.part(m, Vector3.new(0.8, 1.8, 3), cf * CFrame.new(-L / 2, 2, 0), color, M("Fabric"))
	Kit.part(m, Vector3.new(0.8, 1.8, 3), cf * CFrame.new(L / 2, 2, 0), color, M("Fabric"))
	return m
end
Buildings.sofa = sofa

local function plant(parent: Instance, pos: Vector3)
	Kit.pillar(parent, pos + Vector3.new(0, 0.4, 0), 2, 1.8, Color3.fromRGB(60, 50, 45), M("Concrete"))
	Props.bush(parent, pos + Vector3.new(0, 2.2, 0), 3)
end

local function rug(parent: Instance, cf: CFrame, size: Vector2, color: Color3)
	Kit.deco(parent, Vector3.new(size.X, 0.08, size.Y), cf * CFrame.new(0, 0.44, 0), color, M("Fabric"))
end

local function chandelier(parent: Instance, pos: Vector3)
	Kit.deco(parent, Vector3.new(0.2, 3, 0.2), CFrame.new(pos + Vector3.new(0, 1.5, 0)), C.gold, M("Metal"))
	local core = Kit.ball(parent, 2.4, pos, C.warmLight, Enum.Material.Neon, false)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		Kit.ball(parent, 0.7, pos + Vector3.new(math.cos(a) * 2, -0.6, math.sin(a) * 2), C.warmLight, Enum.Material.Neon, false)
	end
	Kit.pointLight(core, 30, 1.4, C.warmLight)
end

local function shelf(parent: Instance, cf: CFrame, length: number, colors: { Color3 })
	local m = Kit.model(parent, "Shelf")
	Kit.part(m, Vector3.new(length, 7, 1.6), cf * CFrame.new(0, 3.9, 0), Color3.fromRGB(210, 210, 210), M("Metal"))
	for row = 0, 2 do
		for i = 0, math.floor(length / 1.6) - 1 do
			local col = colors[(i + row) % #colors + 1]
			Kit.deco(m, Vector3.new(1.2, 1.4, 0.8), cf * CFrame.new(-length / 2 + 0.9 + i * 1.6, 1.6 + row * 2.2, -0.9), col, M("SmoothPlastic"))
		end
	end
	return m
end

local function frontSign(parent: Instance, b: any, text: string, bg: Color3, fg: Color3, font: Enum.Font?, neon: boolean?, y: number?, width: number?)
	local w = width or math.min(b.size.X * 0.7, 40)
	local cf = b.cf * CFrame.new(0, y or (b.size.Y - 3), -b.size.Z / 2 - 0.6)
	return Kit.sign(parent, text, Vector3.new(w, 4, 0.6), cf, bg, fg, font, neon)
end

local function glassFront(parent: Instance, b: any, height: number, doorWidth: number)
	-- big shop windows either side of the door
	local W = b.size.X
	local side = (W - doorWidth) / 2 - 2
	for _, s in ipairs({ -1, 1 }) do
		Kit.deco(parent, Vector3.new(side, height * 0.6, 0.3), b.cf * CFrame.new(s * (doorWidth / 2 + side / 2 + 1), height * 0.45, -b.size.Z / 2 - 0.2), Color3.fromRGB(30, 45, 60), M("Glass"), { Reflectance = 0.3, Transparency = 0.35 })
	end
end

-- Business "for sale / manage" board next to the door.
local function businessBoard(parent: Instance, b: any, businessId: string, label: string)
	local cf = at(b, "sign")
	local post = Kit.part(parent, Vector3.new(0.4, 6, 0.4), cf * CFrame.new(0, 3, 0), C.black, M("Metal"))
	local board = Kit.deco(parent, Vector3.new(4.5, 3, 0.3), cf * CFrame.new(0, 5.5, -0.3), Color3.fromRGB(20, 20, 22), M("SmoothPlastic"))
	Kit.signText(board, label, C.gold, Enum.Font.GothamBold)
	local _ = post
	Buildings.uiPrompt(parent, cf.Position, "business", businessId, "Manage", label, 10)
end

-- Sunset Apartments: hideout + spawn ---------------------------------------------
function Buildings.hideout(parent: Instance)
	local b = B("hideout")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local m = Kit.shell(parent, "SunsetApartments", b.cf, Vector3.new(W, 12, D), {
		wallColor = Color3.fromRGB(190, 120, 90),
		wallMat = M("Brick"),
		floorColor = Color3.fromRGB(120, 92, 70),
		floorMat = M("WoodPlanks"),
		doorWidth = 10,
		lights = 3,
	})
	-- upper floors (solid) with windows and balconies
	local upper = Props.apartment(m, "SunsetUpper", b.cf * CFrame.new(0, 12.6, 0), W, H - 12, D, Color3.fromRGB(190, 120, 90))
	local _ = upper
	glassFront(m, b, 12, 10)
	frontSign(m, b, "SUNSET APARTMENTS", Color3.fromRGB(30, 20, 20), Color3.fromRGB(255, 150, 90), Enum.Font.Garamond, true, 11, 30)
	-- lobby furnishing
	counter(m, b.cf * CFrame.new(-18, 0, 8), 10, Color3.fromRGB(90, 60, 40))
	sofa(m, b.cf * CFrame.new(8, 0, -6) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(110, 40, 40))
	rug(m, b.cf * CFrame.new(6, 0, -10), Vector2.new(14, 9), Color3.fromRGB(120, 30, 30))
	plant(m, (b.cf * CFrame.new(-28, 0, -18)).Position)
	plant(m, (b.cf * CFrame.new(28, 0, -18)).Position)
	-- mailboxes wall + elevator
	Kit.deco(m, Vector3.new(10, 6, 0.6), b.cf * CFrame.new(-8, 4, D / 2 - 1.4), Color3.fromRGB(160, 140, 90), M("Metal"))
	Kit.deco(m, Vector3.new(6, 9, 0.4), b.cf * CFrame.new(10, 4.9, D / 2 - 1.3), C.metal, M("Metal"))
	-- tips board (onboarding)
	local board = Kit.deco(m, Vector3.new(12, 7, 0.3), b.cf * CFrame.new(0, 5.5, D / 2 - 1.3) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(20, 18, 16), M("SmoothPlastic"))
	Kit.signText(
		board,
		"WELCOME TO MAFIA EMPIRE\nHustle (click) for cash  •  Take a job from the menu\nYour Street Network income piles up in the STASH here\nBuy businesses, collect their safes in person\nRank up, make friends in high places, own the city",
		Color3.fromRGB(240, 210, 140),
		Enum.Font.GothamMedium
	)
	-- stash safe
	Buildings.collectPoint(m, at(b, "stash") * CFrame.Angles(0, math.pi, 0), "stash", "stash", "Hideout Stash")
	-- ATM outside
	Buildings.atm(m, at(b, "atm"))
	-- spawn plaza
	local spawnCf = at(b, "spawn")
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 0.4, 12)
	spawn.CFrame = spawnCf * CFrame.new(0, 0.2, 0)
	spawn.Color = Color3.fromRGB(60, 55, 50)
	spawn.Material = M("Cobblestone")
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = m
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	Props.bench(m, spawnCf * CFrame.new(-10, 0, 0) * CFrame.Angles(0, math.pi / 2, 0))
	Props.bench(m, spawnCf * CFrame.new(10, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	Props.streetLamp(m, (spawnCf * CFrame.new(-14, 0, -8)).Position, Vector3.new(1, 0, 0))
	return m
end

function Buildings.atm(parent: Instance, cf: CFrame)
	local m = Kit.model(parent, "ATM")
	Kit.part(m, Vector3.new(3, 6, 2), cf * CFrame.new(0, 3.6, 1), Color3.fromRGB(30, 34, 40), M("Metal"))
	local screen = Kit.deco(m, Vector3.new(2, 1.4, 0.1), cf * CFrame.new(0, 4.8, -0.05), Color3.fromRGB(60, 200, 120), Enum.Material.Neon)
	local top = Kit.deco(m, Vector3.new(3.2, 1, 2.2), cf * CFrame.new(0, 7, 1), C.gold, M("Metal"))
	Kit.signText(top, "ATM", C.black, Enum.Font.GothamBlack)
	local _ = screen
	Buildings.uiPrompt(m, cf.Position, "atm", "atm", "Use ATM", "Empire Bank ATM", 8)
	return m
end

-- Corner Shop ----------------------------------------------------------------------
function Buildings.shop(parent: Instance)
	local b = B("shop")
	local m = Kit.shell(parent, "CornerShop", b.cf, b.size, {
		wallColor = Color3.fromRGB(230, 225, 210),
		wallMat = M("Plaster"),
		floorColor = Color3.fromRGB(200, 200, 195),
		floorMat = M("CeramicTiles"),
		lightColor = Color3.fromRGB(235, 245, 255),
	})
	glassFront(m, b, b.size.Y, 8)
	frontSign(m, b, "CORNER SHOP", Color3.fromRGB(200, 30, 30), C.white, Enum.Font.GothamBlack, true, b.size.Y - 2.5, 24)
	Kit.deco(m, Vector3.new(b.size.X, 0.6, 4), b.cf * CFrame.new(0, 10, -b.size.Z / 2 - 2), Color3.fromRGB(30, 120, 60), M("Fabric"))
	local colors = { Color3.fromRGB(220, 60, 50), Color3.fromRGB(240, 200, 40), Color3.fromRGB(60, 140, 220), Color3.fromRGB(80, 180, 90), Color3.fromRGB(240, 130, 40) }
	for _, z in ipairs({ -4, 3 }) do
		shelf(m, b.cf * CFrame.new(-6, 0, z), 12, colors)
	end
	-- fridge wall
	local fridge = Kit.part(m, Vector3.new(1.6, 7, 12), b.cf * CFrame.new(-b.size.X / 2 + 1.8, 3.9, 2), Color3.fromRGB(200, 230, 255), M("Glass"), { Transparency = 0.3 })
	Kit.pointLight(fridge, 8, 0.8, Color3.fromRGB(200, 230, 255))
	counter(m, b.cf * CFrame.new(8, 0, -6) * CFrame.Angles(0, math.pi / 2, 0), 8, Color3.fromRGB(150, 40, 40))
	Kit.deco(m, Vector3.new(1.6, 1, 1.4), b.cf * CFrame.new(8, 4.6, -6), C.black, M("Metal"))
	Buildings.npcSpot(m, b.cf * CFrame.new(10.5, 0, -6) * CFrame.Angles(0, math.pi / 2, 0), "clerk_shop")
	Buildings.collectPoint(m, at(b, "safe") * CFrame.Angles(0, math.pi, 0), "business", "shop", "Corner Shop Safe")
	Buildings.collectPoint(m, at(b, "familySafe") * CFrame.Angles(0, math.pi, 0), "family", "shop", "Family Safe")
	businessBoard(m, b, "shop", "CORNER SHOP")
	return m
end

-- Decorative storefront (not enterable) with an awning and lit window.
function Buildings.storefront(parent: Instance, cf: CFrame, W: number, D: number, H: number, name: string, color: Color3, awning: Color3)
	local m = Kit.model(parent, "Store_" .. name)
	Kit.part(m, Vector3.new(W, H, D), cf * CFrame.new(0, H / 2, 0), color, M("Brick"))
	local win = Kit.deco(m, Vector3.new(W - 4, 7, 0.3), cf * CFrame.new(0, 4.5, -D / 2 - 0.15), Color3.fromRGB(255, 225, 170), Enum.Material.Neon, { Transparency = 0.25 })
	local _ = win
	Kit.deco(m, Vector3.new(W, 0.5, 4), cf * CFrame.new(0, 9.5, -D / 2 - 2), awning, M("Fabric"))
	local s = Kit.sign(m, string.upper(name), Vector3.new(W * 0.8, 2.5, 0.4), cf * CFrame.new(0, 11.5, -D / 2 - 0.3), Color3.fromRGB(25, 25, 25), C.warmLight, Enum.Font.GothamBold, false)
	local _2 = s
	return m
end

-- Police Station -------------------------------------------------------------------
function Buildings.police(parent: Instance)
	local b = B("police")
	local W, D = b.size.X, b.size.Z
	local m = Kit.shell(parent, "PoliceStation", b.cf, Vector3.new(W, 13, D), {
		wallColor = Color3.fromRGB(205, 210, 215),
		wallMat = M("Concrete"),
		floorColor = Color3.fromRGB(150, 155, 160),
		floorMat = M("CeramicTiles"),
		doorWidth = 10,
		lights = 4,
		lightColor = Color3.fromRGB(230, 240, 255),
	})
	-- second floor (solid) with windows
	Kit.part(m, Vector3.new(W, 12, D), b.cf * CFrame.new(0, 19.6, 0), Color3.fromRGB(205, 210, 215), M("Concrete"))
	Kit.windows(m, b.cf * CFrame.new(0, 13.6, -D / 2 - 0.15), W - 8, 1, 11, 0, Color3.fromRGB(40, 60, 90), 10, C.darkConcrete)
	Kit.deco(m, Vector3.new(W + 0.4, 1.4, D + 0.4), b.cf * CFrame.new(0, 13.3, 0), Color3.fromRGB(30, 60, 140), M("SmoothPlastic"))
	frontSign(m, b, "POLICE", Color3.fromRGB(20, 40, 110), C.white, Enum.Font.GothamBlack, true, 22, 30)
	glassFront(m, b, 13, 10)
	-- flag pole
	local fp = (b.cf * CFrame.new(-W / 2 + 6, 0, -D / 2 - 10)).Position
	Kit.pillar(m, fp, 30, 0.6, C.metal, M("Metal"))
	Kit.deco(m, Vector3.new(0.2, 5, 8), CFrame.new(fp + Vector3.new(0, 26, 4)), Color3.fromRGB(30, 60, 150), M("Fabric"))
	-- front desk
	counter(m, at(b, "frontDesk"), 16, Color3.fromRGB(40, 50, 80), Color3.fromRGB(200, 200, 205))
	Buildings.npcSpot(m, at(b, "frontDesk") * CFrame.new(0, 0, 2.6), "desk_sergeant")
	-- contact desks
	for _, id in ipairs({ "police_traffic", "police_officer", "police_detective", "police_sergeant", "police_lieutenant", "police_captain" }) do
		local cf = at(b, id)
		local side = if b.points[id].X < 0 then -1 else 1
		local faceIn = cf * CFrame.Angles(0, if side < 0 then -math.pi / 2 else math.pi / 2, 0)
		desk(m, faceIn * CFrame.new(0, 0, -2.5), Color3.fromRGB(70, 74, 84), true)
		Buildings.npcSpot(m, faceIn * CFrame.new(0, 0, 0.6), id)
	end
	-- chief's glass office (back-left)
	local chief = at(b, "police_chief")
	Kit.part(m, Vector3.new(26, 12, 0.4), b.cf * CFrame.new(-26, 6.4, 19), Color3.fromRGB(180, 210, 230), M("Glass"), { Transparency = 0.6 })
	Kit.part(m, Vector3.new(0.4, 12, 15), b.cf * CFrame.new(-13, 6.4, 27), Color3.fromRGB(180, 210, 230), M("Glass"), { Transparency = 0.6 })
	-- door gap into the chief's office
	desk(m, chief * CFrame.new(0, 0, -3), Color3.fromRGB(90, 60, 40), true)
	Buildings.npcSpot(m, chief * CFrame.new(0, 0, 0.4), "police_chief")
	local plate = Kit.deco(m, Vector3.new(6, 1.4, 0.2), b.cf * CFrame.new(-26, 9.5, 18.7), C.black, M("SmoothPlastic"))
	Kit.signText(plate, "CHIEF OF POLICE", C.gold, Enum.Font.GothamBold)
	-- holding cells (back-right)
	local cellsCf = b.cf * CFrame.new(28, 0, 0)
	for i = 0, 4 do
		local x = 9 + i * 10
		Kit.part(m, Vector3.new(0.6, 12, 13), b.cf * CFrame.new(x, 6.4, 28.5), Color3.fromRGB(170, 172, 175), M("Concrete"))
	end
	for i = 1, 4 do
		local cx = 4 + i * 10
		for bar = -4, 4 do
			Kit.part(m, Vector3.new(0.3, 10, 0.3), b.cf * CFrame.new(cx + bar * 1.05, 5.4, 22), C.metal, M("Metal"))
		end
		Kit.part(m, Vector3.new(9.6, 0.4, 0.5), b.cf * CFrame.new(cx, 10.5, 22), C.metal, M("Metal"))
		Kit.part(m, Vector3.new(9.6, 1.8, 0.5), b.cf * CFrame.new(cx, 11.6, 22), Color3.fromRGB(170, 172, 175), M("Concrete"))
		Kit.part(m, Vector3.new(6, 1, 2.2), b.cf * CFrame.new(cx, 1.4, 33), Color3.fromRGB(120, 120, 120), M("Metal"))
		local lamp = Kit.deco(m, Vector3.new(2, 0.2, 2), b.cf * CFrame.new(cx, 12.7, 29), Color3.fromRGB(255, 240, 210), Enum.Material.Neon)
		Kit.pointLight(lamp, 10, 0.8, Color3.fromRGB(255, 240, 210))
	end
	local _ = cellsCf
	local cellsSign = Kit.deco(m, Vector3.new(10, 1.6, 0.2), b.cf * CFrame.new(29, 11.6, 21.6), C.black, M("SmoothPlastic"))
	Kit.signText(cellsSign, "HOLDING CELLS", Color3.fromRGB(255, 80, 80), Enum.Font.GothamBold)
	-- bail kiosk / jail exit marker
	Kit.anchor(m, "JailExit", at(b, "jailExit").Position, "JailExit")
	-- parking lot lines
	for i = -3, 3 do
		Kit.deco(m, Vector3.new(0.4, 0.06, 14), b.cf * CFrame.new(i * 12, 0.03, -D / 2 - 18), C.white, M("SmoothPlastic"))
	end
	return m
end

-- City Hall --------------------------------------------------------------------------
function Buildings.cityhall(parent: Instance)
	local b = B("cityhall")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local stone = Color3.fromRGB(232, 226, 212)
	local m = Kit.shell(parent, "CityHall", b.cf * CFrame.new(0, 3, 0), Vector3.new(W, 16, D), {
		wallColor = stone,
		wallMat = M("Limestone"),
		floorColor = Color3.fromRGB(230, 228, 222),
		floorMat = M("Marble"),
		doorWidth = 12,
		doorHeight = 12,
		lights = 3,
	})
	-- podium + grand steps (front)
	Kit.part(m, Vector3.new(W + 6, 3, D + 6), b.cf * CFrame.new(0, 1.5, 0), stone:Lerp(C.sidewalk, 0.3), M("Limestone"))
	for s = 1, 5 do
		Kit.part(m, Vector3.new(40, 0.6, 2.2), b.cf * CFrame.new(0, 3 - s * 0.6 + 0.3, -D / 2 - 3 - s * 2.2 + 1.1), stone, M("Limestone"))
	end
	-- upper storey + attic
	Kit.part(m, Vector3.new(W, H - 19, D), b.cf * CFrame.new(0, 19.6 + (H - 19) / 2, 0), stone, M("Limestone"))
	Kit.windows(m, b.cf * CFrame.new(0, 19.6, -D / 2 - 0.15), W - 10, 1, 12, 0, Color3.fromRGB(40, 50, 60), 9, stone)
	-- columns + pediment
	for i = -4, 4 do
		Kit.pillar(m, (b.cf * CFrame.new(i * 5, 3, -D / 2 - 5)).Position, H - 3, 2.6, stone, M("Marble"))
	end
	Kit.part(m, Vector3.new(48, 2, 10), b.cf * CFrame.new(0, H + 1, -D / 2 - 4), stone, M("Limestone"))
	Kit.wedge(m, Vector3.new(48, 8, 5), b.cf * CFrame.new(0, H + 6, -D / 2 - 6.5), stone, M("Limestone"))
	Kit.wedge(m, Vector3.new(48, 8, 5), b.cf * CFrame.new(0, H + 6, -D / 2 - 1.5) * CFrame.Angles(0, math.pi, 0), stone, M("Limestone"))
	-- dome
	local domeBase = (b.cf * CFrame.new(0, H + 0.6, 8)).Position
	Kit.pillar(m, domeBase, 8, 30, stone, M("Limestone"))
	Kit.ball(m, 30, domeBase + Vector3.new(0, 8, 0), Color3.fromRGB(110, 150, 130), M("Metal"))
	Kit.pillar(m, domeBase + Vector3.new(0, 22, 0), 6, 2, C.gold, M("Metal"))
	frontSign(m, b, "CITY HALL", stone, Color3.fromRGB(60, 50, 40), Enum.Font.Garamond, false, H - 2, 26)
	-- interior: rotunda + offices
	rug(m, b.cf * CFrame.new(0, 3, -6), Vector2.new(10, 40), Color3.fromRGB(130, 20, 30))
	chandelier(m, (b.cf * CFrame.new(0, 15, 4)).Position)
	for _, id in ipairs({ "gov_council", "gov_commissioner", "gov_deputymayor", "gov_mayor", "gov_governor", "gov_minister" }) do
		local p = b.points[id]
		local cf = b.cf * CFrame.new(p.X, 3, p.Z)
		local face: CFrame
		if math.abs(p.X) > 30 then
			face = cf * CFrame.Angles(0, if p.X < 0 then -math.pi / 2 else math.pi / 2, 0)
		else
			face = cf
		end
		desk(m, face * CFrame.new(0, 0, -2.5), Color3.fromRGB(70, 40, 25), false)
		Buildings.npcSpot(m, face * CFrame.new(0, 0, 0.6), id)
		local flag = Kit.deco(m, Vector3.new(0.2, 3, 2), face * CFrame.new(3.5, 6, 1.5), Color3.fromRGB(30, 60, 150), M("Fabric"))
		local _ = flag
	end
	-- plaza fountain in front
	local fc = b.cf * CFrame.new(0, -0.6, -D / 2 - 28)
	Kit.pillar(m, fc.Position, 1.6, 22, stone, M("Marble"))
	local water = Kit.cyl(m, 0.3, 20, CFrame.new(fc.Position + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(60, 150, 200), M("Glass"), false)
	water.Transparency = 0.3
	Kit.pillar(m, fc.Position + Vector3.new(0, 1.6, 0), 6, 2, stone, M("Marble"))
	local spray = Instance.new("ParticleEmitter")
	spray.Rate = 40
	spray.Lifetime = NumberRange.new(1, 1.4)
	spray.Speed = NumberRange.new(10, 14)
	spray.SpreadAngle = Vector2.new(12, 12)
	spray.Acceleration = Vector3.new(0, -30, 0)
	spray.Size = NumberSequence.new(0.5, 0.2)
	spray.Color = ColorSequence.new(Color3.fromRGB(200, 230, 255))
	spray.Transparency = NumberSequence.new(0.3, 0.9)
	local nozzle = Kit.deco(m, Vector3.new(1, 1, 1), CFrame.new(fc.Position + Vector3.new(0, 8, 0)), C.white, M("SmoothPlastic"), { Transparency = 1 })
	spray.Parent = nozzle
	return m
end

-- Velvet Nightclub ----------------------------------------------------------------------
function Buildings.nightclub(parent: Instance)
	local b = B("nightclub")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local m = Kit.shell(parent, "VelvetNightclub", b.cf, b.size, {
		wallColor = Color3.fromRGB(22, 20, 26),
		wallMat = M("Concrete"),
		floorColor = Color3.fromRGB(15, 15, 18),
		floorMat = M("Marble"),
		ceilColor = Color3.fromRGB(10, 10, 12),
		lights = 1,
		lightColor = Color3.fromRGB(150, 60, 200),
	})
	-- facade neon
	local pink = Color3.fromRGB(255, 60, 170)
	local purple = Color3.fromRGB(150, 70, 255)
	frontSign(m, b, "VELVET", Color3.fromRGB(10, 8, 14), pink, Enum.Font.Garamond, false, H - 4, 26)
	for _, x in ipairs({ -W / 2, W / 2 }) do
		local strip = Kit.deco(m, Vector3.new(0.6, H, 0.6), b.cf * CFrame.new(x, H / 2, -D / 2 - 0.4), purple, Enum.Material.Neon)
		Kit.tag(strip, "NightNeon")
	end
	local top = Kit.deco(m, Vector3.new(W, 0.6, 0.6), b.cf * CFrame.new(0, H - 0.3, -D / 2 - 0.4), pink, Enum.Material.Neon)
	Kit.tag(top, "NightNeon")
	-- velvet rope line
	for i = 0, 3 do
		Kit.pillar(m, (b.cf * CFrame.new(-6 - i * 3, 0, -D / 2 - 4)).Position, 3, 0.4, C.gold, M("Metal"))
	end
	Kit.deco(m, Vector3.new(9, 0.3, 0.3), b.cf * CFrame.new(-10.5, 2.6, -D / 2 - 4), Color3.fromRGB(150, 20, 40), M("Fabric"))
	Buildings.npcSpot(m, b.cf * CFrame.new(6, 0, -D / 2 - 3), "bouncer")
	-- dance floor
	local dance = at(b, "dance")
	for x = -3, 2 do
		for z = -2, 2 do
			local tile = Kit.part(m, Vector3.new(3.9, 0.2, 3.9), dance * CFrame.new(x * 4 + 2, 0.5, z * 4), purple, Enum.Material.Neon)
			Kit.tag(tile, "DanceTile")
		end
	end
	-- DJ booth + speakers
	Kit.part(m, Vector3.new(12, 4, 3), b.cf * CFrame.new(0, 2.4, D / 2 - 5), Color3.fromRGB(20, 20, 24), M("Metal"))
	local djLight = Kit.deco(m, Vector3.new(12, 0.3, 0.3), b.cf * CFrame.new(0, 4.5, D / 2 - 6.5), Color3.fromRGB(80, 200, 255), Enum.Material.Neon)
	local _ = djLight
	for _, x in ipairs({ -9, 9 }) do
		Kit.part(m, Vector3.new(3, 8, 3), b.cf * CFrame.new(x, 4.4, D / 2 - 5), C.black, M("Fabric"))
	end
	Buildings.npcSpot(m, b.cf * CFrame.new(0, 0, D / 2 - 3) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, math.pi, 0), "dj")
	-- bar
	counter(m, b.cf * CFrame.new(-W / 2 + 4, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), 22, Color3.fromRGB(40, 10, 30), Color3.fromRGB(230, 230, 235))
	for i = 0, 10 do
		local col = ({ Color3.fromRGB(80, 200, 120), Color3.fromRGB(200, 120, 40), Color3.fromRGB(240, 240, 255), purple })[i % 4 + 1]
		Kit.deco(m, Vector3.new(0.5, 1.6, 0.5), b.cf * CFrame.new(-W / 2 + 1.4, 6, -10 + i * 2), col, M("Glass"), { Transparency = 0.2 })
	end
	local barGlow = Kit.deco(m, Vector3.new(0.3, 0.3, 22), b.cf * CFrame.new(-W / 2 + 5.4, 1, 0), pink, Enum.Material.Neon)
	Kit.pointLight(barGlow, 16, 1.2, pink)
	Buildings.npcSpot(m, b.cf * CFrame.new(-W / 2 + 2, 0, 4) * CFrame.Angles(0, -math.pi / 2, 0), "bartender")
	-- VIP booths
	for _, z in ipairs({ -8, 2 }) do
		sofa(m, b.cf * CFrame.new(W / 2 - 4, 0, z) * CFrame.Angles(0, -math.pi / 2, 0), Color3.fromRGB(120, 20, 60), 8)
		Kit.part(m, Vector3.new(3, 2.4, 5), b.cf * CFrame.new(W / 2 - 8, 1.6, z), C.black, M("Marble"))
	end
	-- coloured spotlights
	for i, x in ipairs({ -12, 0, 12 }) do
		local fixture = Kit.deco(m, Vector3.new(1.2, 1, 1.2), b.cf * CFrame.new(x, H - 1, 4), C.black, M("Metal"))
		local col = ({ pink, purple, Color3.fromRGB(80, 200, 255) })[i]
		Kit.spotLight(fixture, 30, 4, 50, Enum.NormalId.Bottom, col)
	end
	-- music
	local speaker = Kit.deco(m, Vector3.new(1, 1, 1), b.cf * CFrame.new(0, 8, 4), C.black, M("SmoothPlastic"), { Transparency = 1, Name = "ClubSpeaker" })
	Kit.tag(speaker, "ClubSpeaker")
	-- office: safe + family safe
	Buildings.collectPoint(m, at(b, "safe") * CFrame.Angles(0, math.pi, 0), "business", "nightclub", "Velvet Safe")
	Buildings.collectPoint(m, at(b, "familySafe") * CFrame.Angles(0, math.pi, 0), "family", "nightclub", "Family Safe")
	businessBoard(m, b, "nightclub", "VELVET NIGHTCLUB")
	return m
end

-- Empire Bank -----------------------------------------------------------------------------
function Buildings.bank(parent: Instance)
	local b = B("bank")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local m = Kit.shell(parent, "EmpireBank", b.cf, Vector3.new(W, 14, D), {
		wallColor = Color3.fromRGB(60, 62, 66),
		wallMat = M("Granite"),
		floorColor = Color3.fromRGB(235, 232, 225),
		floorMat = M("Marble"),
		doorWidth = 10,
		lights = 3,
	})
	Props.tower(m, "EmpireBankTower", b.cf * CFrame.new(0, 14.6, 0), W, H - 14, D, {
		glass = Color3.fromRGB(45, 70, 95),
		frame = Color3.fromRGB(40, 40, 44),
		slab = Color3.fromRGB(70, 70, 76),
		crown = C.gold,
	})
	glassFront(m, b, 14, 10)
	frontSign(m, b, "EMPIRE BANK", Color3.fromRGB(20, 20, 22), C.gold, Enum.Font.Garamond, false, 12, 30)
	Buildings.atm(m, at(b, "atm1"))
	Buildings.atm(m, at(b, "atm2"))
	counter(m, b.cf * CFrame.new(0, 0, 14), 34, Color3.fromRGB(70, 50, 35), Color3.fromRGB(230, 225, 215))
	for _, x in ipairs({ -10, 0, 10 }) do
		Buildings.npcSpot(m, b.cf * CFrame.new(x, 0, 17) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, math.pi, 0), "teller")
	end
	-- vault door on the back wall
	Kit.cyl(m, 1.2, 10, b.cf * CFrame.new(0, 6, D / 2 - 1.2) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(170, 172, 178), M("DiamondPlate"))
	chandelier(m, (b.cf * CFrame.new(0, 11.5, -2)).Position)
	return m
end

-- Shield Security (security guard job) ------------------------------------------------------
function Buildings.security(parent: Instance)
	local b = B("security")
	local m = Kit.shell(parent, "ShieldSecurity", b.cf, b.size, {
		wallColor = Color3.fromRGB(50, 55, 65),
		wallMat = M("Concrete"),
		floorColor = Color3.fromRGB(80, 85, 95),
		floorMat = M("Rubber"),
		lightColor = Color3.fromRGB(220, 235, 255),
	})
	frontSign(m, b, "SHIELD SECURITY", Color3.fromRGB(20, 30, 60), Color3.fromRGB(120, 190, 255), Enum.Font.GothamBlack, true, b.size.Y - 2.5, 26)
	glassFront(m, b, b.size.Y, 8)
	desk(m, at(b, "desk") * CFrame.new(0, 0, -2.5), Color3.fromRGB(60, 64, 72), true)
	Buildings.npcSpot(m, at(b, "desk") * CFrame.new(0, 0, 0.6), "job_security")
	for i = 0, 5 do
		Kit.part(m, Vector3.new(2, 7, 2), b.cf * CFrame.new(-b.size.X / 2 + 2, 4, -6 + i * 2.2), Color3.fromRGB(90, 100, 120), M("Metal"))
	end
	-- CCTV wall
	for r = 0, 1 do
		for c = 0, 2 do
			Kit.deco(m, Vector3.new(2.6, 1.8, 0.2), b.cf * CFrame.new(-4 + c * 3, 5.5 + r * 2.2, b.size.Z / 2 - 1.2), Color3.fromRGB(60, 120, 90), Enum.Material.Neon)
		end
	end
	Buildings.collectPoint(m, at(b, "payroll") * CFrame.Angles(0, math.pi, 0), "job", "security", "Security Payroll", "box")
	return m
end

-- Construction site (worker job) -----------------------------------------------------------
function Buildings.construction(parent: Instance)
	local b = B("construction")
	local center = Layout.blockCenter(1, 3)
	local m = Kit.model(parent, "ConstructionSite")
	-- dirt lot
	Kit.part(m, Vector3.new(140, 0.2, 140), CFrame.new(center.X, Layout.LOT_Y + 0.1, center.Z), Color3.fromRGB(120, 95, 70), M("Ground"))
	-- fence
	for _, s in ipairs({ { 0, -70, 140, 0 }, { 0, 70, 140, 0 }, { -70, 0, 0, 140 }, { 70, 0, 0, 140 } }) do
		local len = math.max(s[3], s[4])
		local horizontal = s[3] > 0
		for i = 0, math.floor(len / 10) do
			local off = -len / 2 + i * 10
			local p = Vector3.new(center.X + s[1] + (if horizontal then off else 0), Layout.LOT_Y, center.Z + s[2] + (if horizontal then 0 else off))
			Kit.pillar(m, p, 7, 0.4, C.metal, M("Metal"))
		end
		local gapped = s[2] == -70 -- gate on the north side
		local size = if horizontal then Vector3.new(len, 6, 0.2) else Vector3.new(0.2, 6, len)
		if gapped then
			Kit.part(m, Vector3.new(len / 2 - 10, 6, 0.2), CFrame.new(center.X - len / 4 - 5, Layout.LOT_Y + 3.4, center.Z + s[2]), Color3.fromRGB(30, 90, 50), M("Fabric"), { Transparency = 0.2 })
			Kit.part(m, Vector3.new(len / 2 - 10, 6, 0.2), CFrame.new(center.X + len / 4 + 5, Layout.LOT_Y + 3.4, center.Z + s[2]), Color3.fromRGB(30, 90, 50), M("Fabric"), { Transparency = 0.2 })
		else
			Kit.part(m, size, CFrame.new(center.X + s[1], Layout.LOT_Y + 3.4, center.Z + s[2]), Color3.fromRGB(30, 90, 50), M("Fabric"), { Transparency = 0.2 })
		end
	end
	local gateSign = Kit.sign(m, "IRONWORKS CONSTRUCTION", Vector3.new(18, 3, 0.4), CFrame.new(center.X, Layout.LOT_Y + 8, center.Z - 70.5), C.yellow, C.black, Enum.Font.GothamBlack, false)
	local _ = gateSign
	-- steel skeleton of the tower being built
	local frameC = Color3.fromRGB(170, 90, 50)
	local base = CFrame.new(center.X, Layout.LOT_Y, center.Z)
	for x = -2, 2 do
		for z = -2, 2 do
			if x == -2 or x == 2 or z == -2 or z == 2 then
				Kit.part(m, Vector3.new(1.2, 36, 1.2), base * CFrame.new(x * 8, 18, z * 8), frameC, M("Metal"))
			end
		end
	end
	for level = 1, 3 do
		Kit.part(m, Vector3.new(34, 0.6, 34), base * CFrame.new(0, level * 12, 0), C.concrete, M("Concrete"))
	end
	Props.crane(m, Vector3.new(center.X + 30, Layout.LOT_Y, center.Z + 30), 70, Vector3.new(-1, 0, 0))
	-- material piles + drop zones + generators (gameplay points are owned by the JobService)
	for _, p in ipairs(Layout.Construction.pickups) do
		for i = 0, 2 do
			Props.crate(m, CFrame.new(p + Vector3.new(-4 + i * 4, 0, 4)), 3.5, Color3.fromRGB(150, 110, 70))
		end
		Kit.part(m, Vector3.new(4, 4, 8), CFrame.new(p + Vector3.new(0, 2, -5)), Color3.fromRGB(150, 70, 50), M("Brick"))
	end
	for _, p in ipairs(Layout.Construction.drops) do
		Kit.deco(m, Vector3.new(10, 0.08, 10), CFrame.new(p + Vector3.new(0, 0.3, 0)), C.yellow, M("SmoothPlastic"), { Transparency = 0.3 })
	end
	for _, p in ipairs(Layout.Construction.generators) do
		Kit.part(m, Vector3.new(5, 4, 3), CFrame.new(p + Vector3.new(0, 2, 3)), C.yellow, M("Metal"))
		Kit.deco(m, Vector3.new(1, 3, 1), CFrame.new(p + Vector3.new(1.5, 5, 3)), C.black, M("Metal"))
	end
	-- site office trailer with payroll window
	local office = Kit.part(m, Vector3.new(b.size.X, b.size.Y, b.size.Z), b.cf * CFrame.new(0, b.size.Y / 2 + 1, 0), Color3.fromRGB(230, 230, 225), M("CorrugatedSteel"))
	local _2 = office
	Kit.deco(m, Vector3.new(6, 3, 0.3), b.cf * CFrame.new(4, 6, -b.size.Z / 2 - 0.15), Color3.fromRGB(40, 60, 80), M("Glass"))
	local osign = Kit.sign(m, "SITE OFFICE", Vector3.new(10, 1.6, 0.3), b.cf * CFrame.new(-4, 9, -b.size.Z / 2 - 0.2), C.yellow, C.black, Enum.Font.GothamBold, false)
	local _3 = osign
	Buildings.npcSpot(m, at(b, "foreman"), "job_worker")
	Buildings.collectPoint(m, at(b, "payroll"), "job", "worker", "Site Payroll", "box")
	-- cones
	for i = 0, 5 do
		local p = Vector3.new(center.X - 20 + i * 8, Layout.LOT_Y, center.Z - 58)
		Kit.part(m, Vector3.new(1.4, 2.4, 1.4), CFrame.new(p + Vector3.new(0, 1.2, 0)), Color3.fromRGB(255, 120, 20), M("Plastic"), { CanCollide = false })
	end
	return m
end

-- Swift Delivery Depot ------------------------------------------------------------------
function Buildings.depot(parent: Instance)
	local b = B("depot")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local m = Kit.shell(parent, "DeliveryDepot", b.cf, b.size, {
		wallColor = Color3.fromRGB(200, 205, 210),
		wallMat = M("CorrugatedSteel"),
		floorColor = Color3.fromRGB(120, 120, 120),
		floorMat = M("Concrete"),
		doorWidth = 18,
		doorHeight = 14,
		lights = 3,
		lightColor = Color3.fromRGB(240, 245, 255),
	})
	frontSign(m, b, "SWIFT DELIVERY", Color3.fromRGB(240, 120, 30), C.white, Enum.Font.GothamBlack, true, H - 3, 34)
	-- package racks
	for _, x in ipairs({ -24, -12, 12, 24 }) do
		local rack = Kit.part(m, Vector3.new(8, 10, 3), b.cf * CFrame.new(x, 5.4, D / 2 - 4), Color3.fromRGB(60, 90, 160), M("Metal"))
		local _ = rack
		for row = 0, 2 do
			for i = 0, 2 do
				Kit.deco(m, Vector3.new(2.2, 2, 2.2), b.cf * CFrame.new(x - 2.6 + i * 2.6, 2 + row * 3.2, D / 2 - 6), Color3.fromRGB(190, 150, 100), M("Cardboard"))
			end
		end
	end
	-- conveyor
	Kit.part(m, Vector3.new(30, 3, 4), b.cf * CFrame.new(0, 1.9, 6), Color3.fromRGB(40, 40, 44), M("Metal"))
	for i = 0, 6 do
		Kit.deco(m, Vector3.new(2.4, 2, 2.4), b.cf * CFrame.new(-13 + i * 4.4, 4.4, 6), Color3.fromRGB(190, 150, 100), M("Cardboard"))
	end
	-- pickup counter
	counter(m, at(b, "pickup") * CFrame.new(0, 0, 2), 10, Color3.fromRGB(240, 120, 30))
	-- dispatcher + payroll
	desk(m, at(b, "dispatcher") * CFrame.new(0, 0, -2.5), Color3.fromRGB(60, 64, 72), true)
	Buildings.npcSpot(m, at(b, "dispatcher") * CFrame.new(0, 0, 0.6), "job_delivery")
	Buildings.collectPoint(m, at(b, "payroll") * CFrame.Angles(0, -math.pi / 2, 0), "job", "delivery", "Depot Payroll", "box")
	Buildings.atm(m, at(b, "atm"))
	return m
end

-- Harbor Warehouse (business) --------------------------------------------------------
function Buildings.warehouse(parent: Instance)
	local b = B("warehouse")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local m = Kit.shell(parent, "HarborWarehouse", b.cf, b.size, {
		wallColor = Color3.fromRGB(120, 80, 60),
		wallMat = M("CorrugatedSteel"),
		floorColor = Color3.fromRGB(110, 110, 112),
		floorMat = M("Concrete"),
		doorWidth = 16,
		doorHeight = 16,
		lights = 3,
	})
	frontSign(m, b, "HARBOR WAREHOUSE", Color3.fromRGB(30, 30, 30), C.yellow, Enum.Font.GothamBlack, false, H - 4, 40)
	for x = -3, 3 do
		for z = -1, 1 do
			if math.abs(x) > 1 then
				local stack = Props.rng:NextInteger(1, 3)
				for s = 0, stack - 1 do
					Props.crate(m, b.cf * CFrame.new(x * 10, 0.4 + s * 5, z * 12), 5, Color3.fromRGB(140, 100, 60))
				end
			end
		end
	end
	-- forklift
	local fl = b.cf * CFrame.new(0, 0, 4)
	Kit.part(m, Vector3.new(5, 3, 7), fl * CFrame.new(0, 2, 0), C.yellow, M("Metal"))
	Kit.part(m, Vector3.new(4, 4, 0.4), fl * CFrame.new(0, 5.4, 1.5), C.black, M("Metal"))
	Kit.part(m, Vector3.new(4, 0.3, 4), fl * CFrame.new(0, 0.8, -5), C.metal, M("Metal"))
	-- office box
	Kit.part(m, Vector3.new(16, 10, 0.5), b.cf * CFrame.new(W / 2 - 9, 5.4, D / 2 - 14), Color3.fromRGB(200, 200, 195), M("Plaster"))
	Kit.deco(m, Vector3.new(6, 3, 0.3), b.cf * CFrame.new(W / 2 - 9, 6, D / 2 - 14.4), Color3.fromRGB(40, 60, 80), M("Glass"))
	Buildings.collectPoint(m, at(b, "safe") * CFrame.Angles(0, math.pi, 0), "business", "warehouse", "Warehouse Safe")
	Buildings.collectPoint(m, at(b, "familySafe") * CFrame.Angles(0, math.pi, 0), "family", "warehouse", "Family Safe")
	businessBoard(m, b, "warehouse", "HARBOR WAREHOUSE")
	return m
end

-- Lucky Suds laundromat (front) + Underground Casino (back) --------------------------------
function Buildings.casino(parent: Instance)
	local b = B("casino")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local m = Kit.shell(parent, "LuckySuds", b.cf, b.size, {
		wallColor = Color3.fromRGB(170, 200, 210),
		wallMat = M("Plaster"),
		floorColor = Color3.fromRGB(60, 20, 25),
		floorMat = M("Carpet"),
		lights = 2,
		lightColor = Color3.fromRGB(255, 200, 150),
	})
	glassFront(m, b, H, 8)
	frontSign(m, b, "LUCKY SUDS", Color3.fromRGB(40, 150, 200), C.white, Enum.Font.FredokaOne, true, H - 2.5, 22)
	-- laundromat room (front third)
	Kit.part(m, Vector3.new(W, 0.42, 14), b.cf * CFrame.new(0, 0.21, -D / 2 + 7), Color3.fromRGB(220, 220, 215), M("CeramicTiles"))
	for i = 0, 5 do
		local x = -W / 2 + 4 + i * 4.2
		Kit.part(m, Vector3.new(3.6, 4, 3), b.cf * CFrame.new(x, 2.4, -D / 2 + 13), C.white, M("SmoothPlastic"))
		Kit.cyl(m, 0.3, 2.2, b.cf * CFrame.new(x, 2.6, -D / 2 + 11.4) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(40, 50, 60), M("Glass"), false)
	end
	-- partition with a back door to the casino
	Kit.wall(m, b.cf * CFrame.new(0, 0, -D / 2 + 15.5), W - 2, H, 0.8, Color3.fromRGB(170, 200, 210), M("Plaster"), 4, 8)
	-- casino floor
	local green = Color3.fromRGB(20, 110, 60)
	for _, p in ipairs({ { -12, 4 }, { 0, 4 } }) do
		local cf = b.cf * CFrame.new(p[1], 0, p[2])
		Kit.part(m, Vector3.new(8, 3, 4.5), cf * CFrame.new(0, 1.9, 0), Color3.fromRGB(60, 35, 20), M("Wood"))
		Kit.deco(m, Vector3.new(7.4, 0.1, 4), cf * CFrame.new(0, 3.45, 0), green, M("Fabric"))
	end
	-- roulette
	Kit.cyl(m, 0.6, 5, b.cf * CFrame.new(12, 3.2, 4) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(120, 20, 20), M("Wood"))
	-- slot machines
	for i = 0, 4 do
		local cf = b.cf * CFrame.new(-W / 2 + 4 + i * 4, 0, D / 2 - 3)
		Kit.part(m, Vector3.new(3, 6, 2.4), cf * CFrame.new(0, 3.4, 0), Color3.fromRGB(150, 20, 30), M("Metal"))
		local screen = Kit.deco(m, Vector3.new(2.4, 1.8, 0.1), cf * CFrame.new(0, 4.4, -1.25), Color3.fromRGB(255, 210, 60), Enum.Material.Neon)
		Kit.pointLight(screen, 6, 0.8, Color3.fromRGB(255, 200, 80))
	end
	Buildings.npcSpot(m, b.cf * CFrame.new(-6, 0, 8.5) * CFrame.Angles(0, math.pi, 0), "dealer_casino")
	Buildings.collectPoint(m, at(b, "safe") * CFrame.Angles(0, math.pi, 0), "business", "casino", "Casino Safe")
	Buildings.collectPoint(m, at(b, "familySafe") * CFrame.Angles(0, math.pi, 0), "family", "casino", "Family Safe")
	businessBoard(m, b, "casino", "LUCKY SUDS")
	return m
end

-- Rusty's Chop Shop -------------------------------------------------------------------------
function Buildings.chopshop(parent: Instance)
	local b = B("chopshop")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local m = Kit.shell(parent, "ChopShop", b.cf, b.size, {
		wallColor = Color3.fromRGB(90, 85, 80),
		wallMat = M("CorrugatedSteel"),
		floorColor = Color3.fromRGB(70, 70, 72),
		floorMat = M("Concrete"),
		doorWidth = 18,
		doorHeight = 12,
	})
	frontSign(m, b, "RUSTY'S", Color3.fromRGB(150, 60, 20), Color3.fromRGB(255, 220, 160), Enum.Font.GothamBlack, false, H - 2.5, 18)
	Kit.part(m, Vector3.new(8, 0.6, 16), b.cf * CFrame.new(-8, 5, 4), C.metal, M("Metal"))
	for _, x in ipairs({ -12, -4 }) do
		Kit.part(m, Vector3.new(0.8, 5, 0.8), b.cf * CFrame.new(x, 2.9, 4), C.yellow, M("Metal"))
	end
	for i = 0, 3 do
		Kit.cyl(m, 1.2, 3, b.cf * CFrame.new(W / 2 - 3, 1.2 + i * 1.25, 8) * CFrame.Angles(0, 0, math.pi / 2), C.black, M("Rubber"))
	end
	for i = 0, 2 do
		Kit.pillar(m, (b.cf * CFrame.new(W / 2 - 3, 0.4, -4 + i * 3)).Position, 4, 2.4, Color3.fromRGB(40, 70, 120), M("Metal"))
	end
	Buildings.npcSpot(m, b.cf * CFrame.new(6, 0, 4), "rusty")
	-- drop zone on the lot in front of the garage
	local drop = at(b, "drop")
	local pad = Kit.deco(m, Vector3.new(16, 0.1, 18), drop * CFrame.new(0, 0.05, 0), Color3.fromRGB(255, 180, 40), M("SmoothPlastic"), { Transparency = 0.4 })
	local _ = pad
	-- driveway ramp from the road
	Kit.wedge(m, Vector3.new(16, 0.6, 4), CFrame.new(drop.Position.X, 0.3, Layout.roadCoord(4) - 22) * CFrame.Angles(0, math.pi, 0), C.sidewalk, M("Concrete"))
	return m
end

-- Glimmer Lab ------------------------------------------------------------------------------
function Buildings.lab(parent: Instance)
	local b = B("lab")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local m = Kit.shell(parent, "GlimmerLab", b.cf, b.size, {
		wallColor = Color3.fromRGB(160, 165, 170),
		wallMat = M("Concrete"),
		floorColor = Color3.fromRGB(200, 205, 210),
		floorMat = M("CeramicTiles"),
		lightColor = Color3.fromRGB(220, 200, 255),
	})
	frontSign(m, b, "NOVA CHEMICALS", Color3.fromRGB(30, 30, 40), Color3.fromRGB(190, 140, 255), Enum.Font.GothamBold, false, H - 2.5, 24)
	local glow = Color3.fromRGB(180, 90, 255)
	for _, x in ipairs({ -14, -5, 4 }) do
		local base = (b.cf * CFrame.new(x, 0.4, 6)).Position
		Kit.pillar(m, base, 6, 5, C.metal, M("Metal"))
		local liquid = Kit.cyl(m, 0.4, 4.6, CFrame.new(base + Vector3.new(0, 6.2, 0)) * CFrame.Angles(0, 0, math.pi / 2), glow, Enum.Material.Neon, false)
		Kit.pointLight(liquid, 10, 1.5, glow)
		Kit.deco(m, Vector3.new(0.6, H - 7, 0.6), CFrame.new(base + Vector3.new(0, 6.5 + (H - 7) / 2, 0)), C.metal, M("Metal"))
	end
	for _, z in ipairs({ -8, -2 }) do
		Kit.part(m, Vector3.new(16, 3.2, 3), b.cf * CFrame.new(-8, 2, z), C.white, M("Metal"))
		for i = 0, 4 do
			Kit.deco(m, Vector3.new(0.6, 1.2, 0.6), b.cf * CFrame.new(-14 + i * 3, 4.2, z), Color3.fromRGB(200, 180, 255), M("Glass"), { Transparency = 0.3 })
		end
	end
	-- hazard stripe floor
	for i = 0, 7 do
		Kit.deco(m, Vector3.new(1.5, 0.05, 6), b.cf * CFrame.new(10 + i * 1.5, 0.43, 12) * CFrame.Angles(0, math.rad(30), 0), if i % 2 == 0 then C.yellow else C.black, M("SmoothPlastic"))
	end
	-- glimmer crates near the output
	for i = 0, 2 do
		local crate = Kit.part(m, Vector3.new(3, 3, 3), b.cf * CFrame.new(18, 1.9, 4 + i * 0) * CFrame.new(0, i * 3, 0), Color3.fromRGB(120, 60, 180), M("Metal"))
		local _ = crate
	end
	Buildings.npcSpot(m, b.cf * CFrame.new(-8, 0, 0.5) * CFrame.Angles(0, math.pi, 0), "chemist")
	Buildings.collectPoint(m, at(b, "safe") * CFrame.Angles(0, math.pi, 0), "business", "lab", "Glimmer Output", "box")
	Buildings.collectPoint(m, at(b, "familySafe") * CFrame.Angles(0, math.pi, 0), "family", "lab", "Family Output", "box")
	businessBoard(m, b, "lab", "GLIMMER LAB")
	return m
end

-- Glimmer Exchange (docks) ----------------------------------------------------------------
function Buildings.exchange(parent: Instance)
	local b = B("exchange")
	local m = Kit.shell(parent, "GlimmerExchange", b.cf, b.size, {
		wallColor = Color3.fromRGB(60, 70, 80),
		wallMat = M("CorrugatedSteel"),
		floorColor = Color3.fromRGB(90, 90, 95),
		floorMat = M("DiamondPlate"),
		lightColor = Color3.fromRGB(200, 180, 255),
	})
	frontSign(m, b, "GLIMMER EXCHANGE", Color3.fromRGB(25, 20, 35), Color3.fromRGB(200, 150, 255), Enum.Font.GothamBlack, true, b.size.Y - 2.5, 26)
	local board = Kit.deco(m, Vector3.new(14, 5, 0.3), b.cf * CFrame.new(0, 6, b.size.Z / 2 - 1.2) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(10, 10, 14), M("SmoothPlastic"), { Name = "PriceBoard" })
	Kit.tag(board, "PriceBoard")
	board:SetAttribute("Market", "exchange")
	counter(m, at(b, "trade") * CFrame.new(0, 0, 3), 10, Color3.fromRGB(40, 40, 50))
	Buildings.npcSpot(m, at(b, "trade") * CFrame.new(0, 0, 5.5) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, math.pi, 0), "broker_exchange")
	Buildings.uiPrompt(m, at(b, "trade").Position, "market", "exchange", "Trade Glimmer", "Glimmer Exchange", 10)
	return m
end

-- Prestige Motors (dealership) ---------------------------------------------------------
function Buildings.dealership(parent: Instance)
	local b = B("dealership")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local m = Kit.shell(parent, "PrestigeMotors", b.cf, b.size, {
		wallColor = Color3.fromRGB(235, 235, 238),
		wallMat = M("Plaster"),
		floorColor = Color3.fromRGB(245, 245, 248),
		floorMat = M("Marble"),
		doorWidth = 12,
		lights = 4,
		lightColor = Color3.fromRGB(245, 250, 255),
	})
	-- glass front showroom
	for _, s in ipairs({ -1, 1 }) do
		Kit.part(m, Vector3.new(W / 2 - 7, H - 2, 0.4), b.cf * CFrame.new(s * (W / 4 + 3.5), (H - 2) / 2 + 0.4, -D / 2 - 0.3), Color3.fromRGB(180, 210, 230), M("Glass"), { Transparency = 0.6, Reflectance = 0.2 })
	end
	frontSign(m, b, "PRESTIGE MOTORS", Color3.fromRGB(15, 15, 18), C.gold, Enum.Font.Garamond, false, H - 1.5, 40)
	for i = 1, 6 do
		local cf = at(b, "car" .. i)
		Kit.cyl(m, 0.6, 20, cf * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(30, 30, 34), M("Marble"))
		local ring = Kit.cyl(m, 0.62, 20.4, cf * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, math.pi / 2), C.gold, Enum.Material.Neon, false)
		ring.Transparency = 0.6
		local spot = Kit.deco(m, Vector3.new(1, 0.5, 1), cf * CFrame.new(0, H - 0.5, 0), C.black, M("Metal"))
		Kit.spotLight(spot, 22, 2, 45, Enum.NormalId.Bottom, Color3.fromRGB(255, 250, 240))
		local podium = Kit.anchor(m, "Podium" .. i, cf.Position, "CarPodium", { Index = i })
		podium.CFrame = cf * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, math.rad(25), 0)
	end
	desk(m, at(b, "desk") * CFrame.new(0, 0, -2.5), Color3.fromRGB(20, 20, 22), true)
	Buildings.npcSpot(m, at(b, "desk") * CFrame.new(0, 0, 0.6), "dealer")
	Buildings.uiPrompt(m, (at(b, "desk") * CFrame.new(0, 0, -5)).Position, "dealer", "dealer", "Browse Cars", "Prestige Motors", 10)
	Buildings.atm(m, at(b, "atm"))
	return m
end

-- The Gilded Lounge (luxury Glimmer buyer) ------------------------------------------------
function Buildings.lounge(parent: Instance)
	local b = B("lounge")
	local m = Kit.shell(parent, "GildedLounge", b.cf, b.size, {
		wallColor = Color3.fromRGB(25, 22, 20),
		wallMat = M("Marble"),
		floorColor = Color3.fromRGB(20, 18, 16),
		floorMat = M("Marble"),
		lightColor = Color3.fromRGB(255, 210, 140),
	})
	frontSign(m, b, "THE GILDED LOUNGE", Color3.fromRGB(15, 12, 10), C.gold, Enum.Font.Garamond, true, b.size.Y - 2.5, 28)
	local gold = Kit.deco(m, Vector3.new(b.size.X + 0.4, 0.4, 0.4), b.cf * CFrame.new(0, b.size.Y - 0.2, -b.size.Z / 2 - 0.4), C.gold, Enum.Material.Neon)
	Kit.tag(gold, "NightNeon")
	counter(m, at(b, "trade") * CFrame.new(0, 0, 3), 12, Color3.fromRGB(40, 25, 15), C.gold)
	for _, x in ipairs({ -13, 13 }) do
		sofa(m, b.cf * CFrame.new(x, 0, -4) * CFrame.Angles(0, if x < 0 then math.pi / 2 else -math.pi / 2, 0), Color3.fromRGB(90, 20, 30), 8)
	end
	chandelier(m, (b.cf * CFrame.new(0, b.size.Y - 3, -2)).Position)
	local board = Kit.deco(m, Vector3.new(10, 4, 0.3), b.cf * CFrame.new(0, 7, b.size.Z / 2 - 1.2) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(10, 8, 6), M("SmoothPlastic"), { Name = "PriceBoard" })
	Kit.tag(board, "PriceBoard")
	board:SetAttribute("Market", "lounge")
	Buildings.npcSpot(m, at(b, "trade") * CFrame.new(0, 0, 5.5), "broker_lounge")
	Buildings.uiPrompt(m, at(b, "trade").Position, "market", "lounge", "Sell Glimmer", "The Gilded Lounge", 10)
	return m
end

-- Aurum Hotel (luxury business) ----------------------------------------------------------
function Buildings.hotel(parent: Instance)
	local b = B("hotel")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local m = Kit.shell(parent, "AurumHotel", b.cf, Vector3.new(W, 14, D), {
		wallColor = Color3.fromRGB(30, 28, 26),
		wallMat = M("Marble"),
		floorColor = Color3.fromRGB(240, 236, 228),
		floorMat = M("Marble"),
		doorWidth = 12,
		lights = 3,
	})
	Props.tower(m, "AurumTower", b.cf * CFrame.new(0, 14.6, 0), W, H - 14, D, {
		glass = Color3.fromRGB(70, 55, 35),
		frame = C.gold,
		slab = Color3.fromRGB(40, 36, 30),
		crown = C.gold,
		litChance = 0.6,
	})
	glassFront(m, b, 14, 12)
	frontSign(m, b, "AURUM", Color3.fromRGB(20, 18, 14), C.gold, Enum.Font.Garamond, true, 12.5, 24)
	Kit.deco(m, Vector3.new(24, 0.8, 10), b.cf * CFrame.new(0, 11, -D / 2 - 5), C.gold, M("Metal"))
	counter(m, b.cf * CFrame.new(0, 0, 10), 20, Color3.fromRGB(30, 25, 20), C.gold)
	Buildings.npcSpot(m, b.cf * CFrame.new(0, 0, 13) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, math.pi, 0), "concierge")
	chandelier(m, (b.cf * CFrame.new(0, 11, -4)).Position)
	rug(m, b.cf * CFrame.new(0, 0, -10), Vector2.new(10, 18), Color3.fromRGB(120, 20, 30))
	for _, x in ipairs({ -22, 22 }) do
		sofa(m, b.cf * CFrame.new(x, 0, -8) * CFrame.Angles(0, if x < 0 then math.pi / 2 else -math.pi / 2, 0), Color3.fromRGB(200, 180, 140), 8)
		plant(m, (b.cf * CFrame.new(x, 0, -24)).Position)
	end
	-- valet palms
	Props.palm(m, (b.cf * CFrame.new(-16, 0, -D / 2 - 8)).Position, 1.2)
	Props.palm(m, (b.cf * CFrame.new(16, 0, -D / 2 - 8)).Position, 1.2)
	Buildings.collectPoint(m, at(b, "safe") * CFrame.Angles(0, math.pi, 0), "business", "hotel", "Hotel Vault")
	Buildings.collectPoint(m, at(b, "familySafe") * CFrame.Angles(0, math.pi, 0), "family", "hotel", "Family Vault")
	businessBoard(m, b, "hotel", "AURUM HOTEL")
	return m
end

-- Villa Moretti (Mafia HQ) -----------------------------------------------------------------
function Buildings.hq(parent: Instance)
	local b = B("hq")
	local W, H, D = b.size.X, b.size.Y, b.size.Z
	local cream = Color3.fromRGB(236, 226, 205)
	local m = Kit.shell(parent, "VillaMoretti", b.cf, Vector3.new(W, 13, D), {
		wallColor = cream,
		wallMat = M("Plaster"),
		floorColor = Color3.fromRGB(110, 70, 45),
		floorMat = M("WoodPlanks"),
		doorWidth = 10,
		doorHeight = 10,
		lights = 3,
	})
	Kit.part(m, Vector3.new(W, H - 13, D), b.cf * CFrame.new(0, 13.6 + (H - 13) / 2, 0), cream, M("Plaster"))
	Kit.windows(m, b.cf * CFrame.new(0, 13.6, -D / 2 - 0.15), W - 10, 1, H - 14, 0, Color3.fromRGB(40, 50, 60), 7, C.white)
	Kit.wedge(m, Vector3.new(W + 4, 6, D / 2 + 2), b.cf * CFrame.new(0, H + 3.6, -D / 4 - 1), Color3.fromRGB(150, 70, 50), M("ClayRoofTiles"))
	Kit.wedge(m, Vector3.new(W + 4, 6, D / 2 + 2), b.cf * CFrame.new(0, H + 3.6, D / 4 + 1) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(150, 70, 50), M("ClayRoofTiles"))
	-- portico
	for _, x in ipairs({ -9, -3, 3, 9 }) do
		Kit.pillar(m, (b.cf * CFrame.new(x, 0, -D / 2 - 6)).Position, 14, 2, C.white, M("Marble"))
	end
	Kit.part(m, Vector3.new(24, 1.2, 8), b.cf * CFrame.new(0, 14.4, -D / 2 - 4), C.white, M("Marble"))
	frontSign(m, b, "MORETTI", cream, Color3.fromRGB(110, 80, 40), Enum.Font.Garamond, false, 16.5, 16)
	-- estate wall with gate + fountain
	local c = Layout.blockCenter(4, 4)
	local wallC = cream:Lerp(C.sidewalk, 0.3)
	Kit.part(m, Vector3.new(56, 6, 2), CFrame.new(c.X - 42, Layout.LOT_Y + 3, c.Z - 68), wallC, M("Plaster"))
	Kit.part(m, Vector3.new(56, 6, 2), CFrame.new(c.X + 42, Layout.LOT_Y + 3, c.Z - 68), wallC, M("Plaster"))
	for _, x in ipairs({ -14, 14 }) do
		Kit.part(m, Vector3.new(3, 9, 3), CFrame.new(c.X + x, Layout.LOT_Y + 4.5, c.Z - 68), wallC, M("Plaster"))
		local lamp = Kit.ball(m, 1.6, Vector3.new(c.X + x, Layout.LOT_Y + 9.8, c.Z - 68), C.warmLight, Enum.Material.Neon, false)
		Kit.pointLight(lamp, 18, 1, C.warmLight, true)
	end
	local fc = b.cf * CFrame.new(0, 0, -D / 2 - 26)
	Kit.pillar(m, fc.Position, 1.4, 14, C.white, M("Marble"))
	local water = Kit.cyl(m, 0.3, 12.6, CFrame.new(fc.Position + Vector3.new(0, 1.3, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(60, 150, 200), M("Glass"), false)
	water.Transparency = 0.3
	Props.hedge(m, b.cf * CFrame.new(-20, 0, -D / 2 - 18), 18, 3)
	Props.hedge(m, b.cf * CFrame.new(20, 0, -D / 2 - 18), 18, 3)
	-- interior: the Don's study
	rug(m, b.cf * CFrame.new(0, 0, 8), Vector2.new(20, 14), Color3.fromRGB(110, 20, 25))
	desk(m, at(b, "don") * CFrame.new(0, 0, -2.5), Color3.fromRGB(70, 35, 20), false)
	Buildings.npcSpot(m, at(b, "don") * CFrame.new(0, 0, 0.6), "don")
	Buildings.uiPrompt(m, (at(b, "don") * CFrame.new(0, 0, -6)).Position, "mafia", "don", "Ask for work", "Vincent Moretti", 10)
	for i = 0, 4 do
		Kit.part(m, Vector3.new(4, 10, 1.6), b.cf * CFrame.new(-10 + i * 5, 5.4, D / 2 - 1.8), Color3.fromRGB(70, 40, 25), M("Wood"))
		for r = 0, 3 do
			Kit.deco(m, Vector3.new(3.4, 1.6, 1), b.cf * CFrame.new(-10 + i * 5, 2 + r * 2.4, D / 2 - 2.4), ({ Color3.fromRGB(120, 30, 30), Color3.fromRGB(30, 60, 40), Color3.fromRGB(150, 120, 60) })[(i + r) % 3 + 1], M("Fabric"))
		end
	end
	-- fireplace
	Kit.part(m, Vector3.new(8, 7, 2), b.cf * CFrame.new(W / 2 - 1.6, 3.9, 0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(150, 140, 130), M("Cobblestone"))
	local fire = Kit.deco(m, Vector3.new(3, 1.5, 1), b.cf * CFrame.new(W / 2 - 2.6, 1.6, 0), Color3.fromRGB(255, 140, 40), Enum.Material.Neon)
	Kit.pointLight(fire, 16, 1.5, Color3.fromRGB(255, 150, 60))
	local flame = Instance.new("Fire")
	flame.Size = 3
	flame.Heat = 4
	flame.Parent = fire
	sofa(m, b.cf * CFrame.new(W / 2 - 10, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), Color3.fromRGB(80, 30, 25), 7)
	-- consigliere / family registry
	desk(m, at(b, "registry") * CFrame.new(0, 0, -2.5), Color3.fromRGB(70, 35, 20), true)
	Buildings.npcSpot(m, at(b, "registry") * CFrame.new(0, 0, 0.6), "consigliere")
	Buildings.uiPrompt(m, (at(b, "registry") * CFrame.new(0, 0, -5)).Position, "family", "registry", "Family Business", "Consigliere Paolo", 10)
	Buildings.collectPoint(m, at(b, "missionSafe") * CFrame.Angles(0, math.pi, 0), "job", "mafia", "Moretti's Payout")
	return m
end

return Buildings
