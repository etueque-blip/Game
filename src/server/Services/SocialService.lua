-- Multiplayer social systems: business partnerships, resource trading,
-- mansion stars, car meets, yacht parties and cross-server announcements.

local Players = game:GetService("Players")
local MessagingService = game:GetService("MessagingService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Social = require(Shared.Config.Social)
local Events = require(Shared.Config.Events)
local Vehicles = require(Shared.Config.Vehicles)
local Locations = require(Shared.Locations)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local Registry = require(script.Parent.Parent.Registry)

local SocialService = {}

local RequestEvent = Remotes.event("Request")
local ANNOUNCE_TOPIC = "DST_Announce"

local trades = {} -- [id] = trade
local tradeSeq = 0
local socialEvent = nil
local hostCooldowns = {} -- [userId] = os.clock()

local function ps()
	return Registry.PlayerState
end

local function profileOf(userId: number?)
	local player = userId and Players:GetPlayerByUserId(userId)
	return player and ps().get(player), player
end

-- Partnerships --------------------------------------------------------------------------
local function isPartner(data, userId: number): boolean
	return table.find(data.partners, userId) ~= nil
end

function SocialService.partnerBonus(profile): number
	local count = 0
	for _, userId in ipairs(profile.data.partners) do
		local other = profileOf(userId)
		if other and isPartner(other.data, profile.userId) then
			count += 1
		end
	end
	return math.min(count, Social.MAX_PARTNERS) * Social.PARTNER_BONUS
end

local function invalidateAll()
	for _, p in ipairs(ps().all()) do
		ps().invalidateMods(p)
	end
end

-- Trades ------------------------------------------------------------------------------------
local function cleanBundle(b)
	if type(b) ~= "table" then
		return nil
	end
	local out = {}
	for _, key in ipairs({ "cash", "crude", "refined" }) do
		local v = b[key]
		if v ~= nil then
			if type(v) ~= "number" or v ~= v or v < 0 or v > 1e18 then
				return nil
			end
			out[key] = math.floor(v)
		else
			out[key] = 0
		end
	end
	return out
end

local function hasBundle(data, b): boolean
	return data.cash >= b.cash and data.crude >= b.crude and data.refined >= b.refined
end

local function freeStorage(profile): number
	local data = profile.data
	return Formulas.storageCapacity(data, ps().mods(profile)) - data.crude - data.refined
end

local function bundleText(b): string
	local parts = {}
	if b.cash > 0 then
		table.insert(parts, Format.money(b.cash))
	end
	if b.crude > 0 then
		table.insert(parts, Format.barrels(b.crude) .. " crude")
	end
	if b.refined > 0 then
		table.insert(parts, Format.barrels(b.refined) .. " refined")
	end
	return #parts > 0 and table.concat(parts, " + ") or "nothing"
end

local function transfer(from, to, b)
	if b.cash > 0 then
		ps().spend(from, b.cash, "trades", false)
		ps().addCash(to, b.cash, "trades", false)
	end
	from.data.crude -= b.crude
	to.data.crude += b.crude
	from.data.refined -= b.refined
	to.data.refined += b.refined
end

-- Social events ---------------------------------------------------------------------------
local function publishEvent()
	if not socialEvent then
		Registry.GlobalState.set("social", false)
		return
	end
	Registry.GlobalState.set("social", {
		type = socialEvent.type,
		host = socialEvent.hostName,
		hostId = socialEvent.hostId,
		pos = socialEvent.pos,
		endsAt = socialEvent.endsAt,
		attendees = Util.count(socialEvent.attendees),
	})
end

local function eventPosition(): Vector3?
	if not socialEvent then
		return nil
	end
	if socialEvent.type == "carmeet" then
		return Locations.CAR_MEET
	end
	local host = Players:GetPlayerByUserId(socialEvent.hostId)
	local active = host and Registry.VehicleService.active(host)
	if active and active.def.class == "yacht" and active.root.Parent then
		return active.root.Position
	end
	return nil
end

local function finishEvent()
	local e = socialEvent
	socialEvent = nil
	if not e then
		return
	end
	local qualified = {}
	for userId, seconds in pairs(e.attendees) do
		if seconds >= 60 then
			table.insert(qualified, userId)
		end
	end
	local count = #qualified
	local label = e.type == "carmeet" and "car meet" or "yacht party"
	for _, userId in ipairs(qualified) do
		local profile, player = profileOf(userId)
		if profile and player then
			local cash = ps().incomeReward(profile, Events.SOCIAL_REWARD_MINUTES, 10_000) * (1 + 0.1 * count)
			if userId == e.hostId then
				cash *= 1 + 0.15 * (count - 1)
			end
			ps().addCash(profile, cash, "social events", false)
			ps().progress(profile, "social", 1)
			ps().notify(player, "🎉 The " .. label .. " was a hit! You earned " .. Format.money(cash) .. ".", "success")
		end
	end
	ps().notifyAll("🏁 " .. e.hostName .. "'s " .. label .. " has ended with " .. count .. " attendee(s).", "event")
	publishEvent()
end

local function tickEvent()
	if not socialEvent then
		return
	end
	local now = os.time()
	if now >= socialEvent.endsAt then
		finishEvent()
		return
	end
	local pos = eventPosition()
	if not pos then
		if socialEvent.type == "yacht" then
			ps().notifyAll("The yacht party was cancelled - the host's yacht left.", "warning")
			socialEvent = nil
			publishEvent()
		end
		return
	end
	socialEvent.pos = pos
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude <= Events.SOCIAL_EVENT_RADIUS then
			local ok = true
			if socialEvent.type == "carmeet" then
				-- attendees must bring one of their cars
				local active = Registry.VehicleService.active(player)
				ok = active ~= nil and active.def.class == "car" and (active.root.Position - pos).Magnitude <= Events.SOCIAL_EVENT_RADIUS + 20
			end
			if ok then
				local id = player.UserId
				socialEvent.attendees[id] = (socialEvent.attendees[id] or 0) + 5
			end
		end
	end
	publishEvent()
end

-- Cross-server ------------------------------------------------------------------------------
function SocialService.crossServerAnnounce(text: string)
	task.spawn(function()
		pcall(function()
			MessagingService:PublishAsync(ANNOUNCE_TOPIC, { text = text, job = game.JobId })
		end)
	end)
end

-- Actions -------------------------------------------------------------------------------------
local function registerActions()
	local Actions = Registry.Actions

	Actions.register("PartnerRequest", function(player, profile, payload)
		local target, targetPlayer = profileOf(Actions.int(payload.userId, 1, 2 ^ 53))
		if not target or targetPlayer == player then
			return false, "Player not found"
		end
		if profile.data.rank < Social.PARTNER_RANK or target.data.rank < Social.PARTNER_RANK then
			return false, "Both players must be Oil Company Owners or higher"
		end
		if isPartner(profile.data, target.userId) then
			return false, "You are already partners"
		end
		if #profile.data.partners >= Social.MAX_PARTNERS or #target.data.partners >= Social.MAX_PARTNERS then
			return false, "Partnership limit reached (" .. Social.MAX_PARTNERS .. ")"
		end
		target.rt.partnerRequests = target.rt.partnerRequests or {}
		target.rt.partnerRequests[profile.userId] = os.clock()
		RequestEvent:FireClient(targetPlayer, "partner", { userId = profile.userId, name = player.DisplayName })
		return true, "Partnership proposal sent to " .. targetPlayer.DisplayName
	end)

	Actions.register("PartnerRespond", function(player, profile, payload)
		local fromId = Actions.int(payload.userId, 1, 2 ^ 53)
		local requests = profile.rt.partnerRequests or {}
		if not fromId or not requests[fromId] then
			return false, "No pending proposal"
		end
		requests[fromId] = nil
		local other, otherPlayer = profileOf(fromId)
		if not other then
			return false, "That player left"
		end
		if payload.accept ~= true then
			ps().notify(otherPlayer, player.DisplayName .. " declined your partnership.", "info")
			return true, "Proposal declined"
		end
		if #profile.data.partners >= Social.MAX_PARTNERS or #other.data.partners >= Social.MAX_PARTNERS then
			return false, "Partnership limit reached"
		end
		if not isPartner(profile.data, fromId) then
			table.insert(profile.data.partners, fromId)
		end
		if not isPartner(other.data, profile.userId) then
			table.insert(other.data.partners, profile.userId)
		end
		invalidateAll()
		ps().notify(otherPlayer, "🤝 " .. player.DisplayName .. " accepted your partnership! +5% income while you play together.", "success")
		return true, "🤝 You are now business partners with " .. otherPlayer.DisplayName .. "!"
	end)

	Actions.register("PartnerRemove", function(_player, profile, payload)
		local userId = Actions.int(payload.userId, 1, 2 ^ 53)
		local i = userId and table.find(profile.data.partners, userId)
		if not i then
			return false, "Not a partner"
		end
		table.remove(profile.data.partners, i)
		local other, otherPlayer = profileOf(userId)
		if other then
			local j = table.find(other.data.partners, profile.userId)
			if j then
				table.remove(other.data.partners, j)
			end
			ps().notify(otherPlayer, profile.player.DisplayName .. " ended your partnership.", "warning")
		end
		invalidateAll()
		return true, "Partnership ended"
	end)

	Actions.register("TradeOffer", function(player, profile, payload)
		local target, targetPlayer = profileOf(Actions.int(payload.userId, 1, 2 ^ 53))
		if not target or targetPlayer == player then
			return false, "Player not found"
		end
		if profile.data.rank < Social.TRADE_RANK or target.data.rank < Social.TRADE_RANK then
			return false, "Both players must be Oil Company Owners or higher to trade"
		end
		local give = cleanBundle(payload.give)
		local want = cleanBundle(payload.want)
		if not give or not want then
			return false, "Invalid trade"
		end
		if give.cash + give.crude + give.refined + want.cash + want.crude + want.refined <= 0 then
			return false, "Add something to the trade"
		end
		if not hasBundle(profile.data, give) then
			return false, "You don't have what you're offering"
		end
		tradeSeq += 1
		local id = tostring(tradeSeq)
		trades[id] = {
			id = id,
			from = profile.userId,
			to = target.userId,
			give = give,
			want = want,
			expires = os.clock() + Social.TRADE_TIMEOUT,
		}
		RequestEvent:FireClient(targetPlayer, "trade", {
			id = id,
			userId = profile.userId,
			name = player.DisplayName,
			give = bundleText(give),
			want = bundleText(want),
			expires = Social.TRADE_TIMEOUT,
		})
		return true, "Trade offer sent to " .. targetPlayer.DisplayName
	end)

	Actions.register("TradeRespond", function(player, profile, payload)
		local id = Actions.str(payload.id, 12)
		local trade = id and trades[id]
		if not trade or trade.to ~= profile.userId then
			return false, "Trade not found"
		end
		trades[id] = nil
		local from, fromPlayer = profileOf(trade.from)
		if not from then
			return false, "The other player left"
		end
		if payload.accept ~= true then
			ps().notify(fromPlayer, player.DisplayName .. " declined your trade.", "info")
			return true, "Trade declined"
		end
		if os.clock() > trade.expires then
			return false, "Trade offer expired"
		end
		if not hasBundle(from.data, trade.give) then
			return false, fromPlayer.DisplayName .. " no longer has the offered goods"
		end
		if not hasBundle(profile.data, trade.want) then
			return false, "You don't have what they asked for"
		end
		local toOil = trade.give.crude + trade.give.refined - trade.want.crude - trade.want.refined
		if toOil > 0 and freeStorage(profile) < toOil then
			return false, "Not enough free storage for the incoming oil"
		end
		if toOil < 0 and freeStorage(from) < -toOil then
			return false, fromPlayer.DisplayName .. " lacks storage space"
		end
		transfer(from, profile, trade.give)
		transfer(profile, from, trade.want)
		ps().flush(from)
		ps().notify(fromPlayer, "✅ Trade with " .. player.DisplayName .. " completed!", "success")
		return true, "✅ Trade completed!"
	end)

	Actions.register("StarMansion", function(player, profile, payload)
		local target, targetPlayer = profileOf(Actions.int(payload.userId, 1, 2 ^ 53))
		if not target then
			return false, "Owner not online"
		end
		if targetPlayer == player then
			return false, "You can't star your own mansion"
		end
		local given = profile.data.starGiven
		local day = Util.dayNumber(os.time())
		if given.day ~= day then
			given.day = day
			given.list = {}
		end
		if table.find(given.list, target.userId) then
			return false, "You already starred this mansion today"
		end
		table.insert(given.list, target.userId)
		target.data.stars = (target.data.stars or 0) + 1
		ps().markDirty(target)
		Registry.PropertyService.refresh(target)
		ps().notify(targetPlayer, "⭐ " .. player.DisplayName .. " gave your mansion a star!", "success")
		return true, "You gave " .. targetPlayer.DisplayName .. "'s mansion a star"
	end)

	Actions.register("HostEvent", function(player, profile, payload)
		local kind = payload.type
		if kind ~= "carmeet" and kind ~= "yacht" then
			return false, "Invalid event"
		end
		if socialEvent then
			return false, "Another event is already running on this server"
		end
		local last = hostCooldowns[player.UserId]
		if last and os.clock() - last < Events.SOCIAL_EVENT_COOLDOWN then
			return false, "You can host again in " .. Format.time(Events.SOCIAL_EVENT_COOLDOWN - (os.clock() - last))
		end
		local data = profile.data
		local pos
		if kind == "carmeet" then
			if data.rank < 3 then
				return false, "Reach Millionaire rank to host car meets"
			end
			local ownsCar = false
			for id in pairs(data.vehicles) do
				local def = Vehicles.ById[id]
				if def and def.class == "car" and def.source ~= "starter" then
					ownsCar = true
				end
			end
			if not ownsCar then
				return false, "Buy a luxury car before hosting a car meet"
			end
			pos = Locations.CAR_MEET
		else
			if data.rank < 4 then
				return false, "Reach Business Tycoon rank to host yacht parties"
			end
			local active = Registry.VehicleService.active(player)
			if not active or active.def.class ~= "yacht" then
				return false, "Spawn your yacht first - the party happens on board!"
			end
			pos = active.root.Position
		end
		hostCooldowns[player.UserId] = os.clock()
		socialEvent = {
			type = kind,
			hostId = player.UserId,
			hostName = player.DisplayName,
			pos = pos,
			endsAt = os.time() + Events.SOCIAL_EVENT_DURATION,
			attendees = {},
		}
		if kind == "carmeet" then
			ps().notifyAll("🚘 " .. player.DisplayName .. " is hosting a CAR MEET at Car Meet Plaza! Bring your car for rewards.", "event")
		else
			ps().notifyAll("🛥️ " .. player.DisplayName .. " is throwing a YACHT PARTY! Get near their yacht for rewards.", "event")
		end
		publishEvent()
		return true, "Event started! Stay for at least 1 minute to earn rewards."
	end)
end

local function snapshotHook(profile, snap)
	local partners = {}
	for _, userId in ipairs(profile.data.partners) do
		local other, otherPlayer = profileOf(userId)
		table.insert(partners, {
			userId = userId,
			name = otherPlayer and otherPlayer.DisplayName or ("User " .. userId),
			online = other ~= nil,
			active = other ~= nil and isPartner(other.data, profile.userId),
		})
	end
	snap.calc.partners = partners
	snap.calc.partnerBonus = SocialService.partnerBonus(profile)
end

function SocialService.Start()
	registerActions()
	Registry.PlayerState.addSnapshotHook(snapshotHook)
	pcall(function()
		MessagingService:SubscribeAsync(ANNOUNCE_TOPIC, function(message)
			local data = message.Data
			if type(data) == "table" and data.job ~= game.JobId and type(data.text) == "string" then
				ps().notifyAll("🌍 " .. data.text, "event")
			end
		end)
	end)
	Players.PlayerAdded:Connect(invalidateAll)
	Players.PlayerRemoving:Connect(function(player)
		for id, t in pairs(trades) do
			if t.from == player.UserId or t.to == player.UserId then
				trades[id] = nil
			end
		end
		if socialEvent and socialEvent.hostId == player.UserId then
			finishEvent()
		end
		task.defer(invalidateAll)
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			local ok, err = pcall(tickEvent)
			if not ok then
				warn("[SocialService] event tick error:", err)
			end
			for id, t in pairs(trades) do
				if os.clock() > t.expires then
					trades[id] = nil
				end
			end
		end
	end)
end

return SocialService
