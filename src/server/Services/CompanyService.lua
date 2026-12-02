-- Player-founded companies: members, roles, a shared treasury funded by
-- members' oil sales and deposits, and company-wide perk upgrades.
-- Company records persist in their own DataStore and work across servers.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Social = require(Shared.Config.Social)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)

local Registry = require(script.Parent.Parent.Registry)

local CompanyService = {}

local RequestEvent = Remotes.event("Request")
local STORE_NAME = "DST_Companies_v1"
local REFRESH_INTERVAL = 60

local store
local mock = {}
local cache = {} -- [id] = { record, fetchedAt, pending }

local function ps()
	return Registry.PlayerState
end

-- Storage -------------------------------------------------------------------------------
local function update(id: string, transform)
	if not store then
		local result = transform(Util.deepCopy(mock[id]))
		if result ~= nil then
			mock[id] = Util.deepCopy(result)
		end
		return true, mock[id]
	end
	local out
	local ok, err = pcall(function()
		out = store:UpdateAsync(id, transform)
	end)
	if not ok then
		warn("[CompanyService] update failed:", err)
	end
	return ok, out
end

-- returns record (or nil if it doesn't exist), failed (true on a network error)
local function fetch(id: string)
	if not store then
		return Util.deepCopy(mock[id]), false
	end
	local ok, result = pcall(function()
		return store:GetAsync(id)
	end)
	if not ok then
		return nil, true
	end
	if result and result.disbanded then
		return nil, false
	end
	return result, false
end

local function cached(id: string, force: boolean?)
	local c = cache[id]
	if c and not force and os.clock() - c.fetchedAt < REFRESH_INTERVAL then
		return c.record, false
	end
	local record, failed = fetch(id)
	if failed then
		return c and c.record or nil, true
	end
	if record then
		cache[id] = { record = record, fetchedAt = os.clock(), pending = c and c.pending or 0 }
	elseif c then
		cache[id] = nil
	end
	return record, false
end

local function setCache(id: string, record)
	local c = cache[id]
	cache[id] = { record = record, fetchedAt = os.clock(), pending = c and c.pending or 0 }
end

local function memberCount(record): number
	return Util.count(record.members)
end

local function roleOf(record, userId: number): string?
	local m = record and record.members[tostring(userId)]
	return m and m.role or nil
end

local function companyOf(profile)
	local id = profile.data.companyId
	if id == "" then
		return nil
	end
	return cached(id)
end

local function setTag(profile, record)
	profile.player:SetAttribute("CompanyTag", record and record.tag or "")
	profile.player:SetAttribute("CompanyName", record and record.name or "")
end

local function filter(text: string, userId: number): string?
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(text, userId)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		return nil
	end
	return result
end

-- Modifiers & contributions -------------------------------------------------------------------
function CompanyService.applyMods(profile, mods)
	local id = profile.data.companyId
	if id == "" then
		return
	end
	local c = cache[id]
	local record = c and c.record
	if not record or not roleOf(record, profile.userId) then
		return
	end
	local perks = record.perks or {}
	mods.income += (perks.income or 0) * Social.PerkById.income.per
	mods.oilPrice += (perks.price or 0) * Social.PerkById.price.per
	mods.storage += (perks.storage or 0) * Social.PerkById.storage.per
end

function CompanyService.contribute(profile, saleValue: number)
	local id = profile.data.companyId
	if id == "" then
		return
	end
	local c = cache[id]
	if c then
		c.pending += saleValue * Social.COMPANY_CONTRIBUTION
	end
end

local function flush()
	for id, c in pairs(cache) do
		if c.pending > 0 then
			local amount = c.pending
			c.pending = 0
			local ok, record = update(id, function(old)
				if not old then
					return nil
				end
				old.treasury = (old.treasury or 0) + amount
				return old
			end)
			if ok and record then
				setCache(id, record)
			else
				c.pending += amount
			end
		end
	end
end

-- Membership ---------------------------------------------------------------------------------
local function invalidate(record)
	for userIdStr in pairs(record.members) do
		local player = Players:GetPlayerByUserId(tonumber(userIdStr) or 0)
		local profile = player and ps().get(player)
		if profile then
			ps().invalidateMods(profile)
			ps().markDirty(profile)
		end
	end
end

local function onLoaded(profile)
	local id = profile.data.companyId
	if id == "" then
		setTag(profile, nil)
		return
	end
	local record, failed = cached(id, true)
	if failed and not record then
		setTag(profile, nil)
		return
	end
	if not record or not roleOf(record, profile.userId) then
		profile.data.companyId = ""
		setTag(profile, nil)
		if record == nil then
			ps().notify(profile.player, "Your company no longer exists.", "warning")
		else
			ps().notify(profile.player, "You are no longer a member of " .. record.name .. ".", "warning")
		end
		return
	end
	-- keep the stored display name fresh
	if record.members[tostring(profile.userId)].name ~= profile.player.DisplayName then
		task.spawn(update, id, function(old)
			if old and old.members[tostring(profile.userId)] then
				old.members[tostring(profile.userId)].name = profile.player.DisplayName
				return old
			end
			return nil
		end)
	end
	setTag(profile, record)
	ps().invalidateMods(profile)
end

-- Actions ------------------------------------------------------------------------------------
local function registerActions()
	local Actions = Registry.Actions

	Actions.register("CompanyCreate", function(player, profile, payload)
		local data = profile.data
		if data.companyId ~= "" then
			return false, "Leave your current company first"
		end
		if data.rank < Social.COMPANY_RANK then
			return false, "Reach Oil Company Owner rank to found a company"
		end
		local name = Actions.str(payload.name, Social.COMPANY_NAME_MAX)
		local tag = Actions.str(payload.tag, Social.COMPANY_TAG_MAX)
		if not name or #name < Social.COMPANY_NAME_MIN then
			return false, "Company name must be " .. Social.COMPANY_NAME_MIN .. "-" .. Social.COMPANY_NAME_MAX .. " characters"
		end
		if not tag or #tag < Social.COMPANY_TAG_MIN or not string.match(tag, "^%w+$") then
			return false, "Tag must be " .. Social.COMPANY_TAG_MIN .. "-" .. Social.COMPANY_TAG_MAX .. " letters/numbers"
		end
		tag = string.upper(tag)
		local cleanName = filter(name, player.UserId)
		local cleanTag = filter(tag, player.UserId)
		if not cleanName or not cleanTag then
			return false, "Couldn't verify the name right now. Try again."
		end
		if string.find(cleanName, "#") or string.find(cleanTag, "#") then
			return false, "That name isn't allowed. Try another."
		end
		if data.cash < Social.COMPANY_FOUND_COST then
			return false, "Founding a company costs " .. Format.money(Social.COMPANY_FOUND_COST)
		end
		local id = "c_" .. HttpService:GenerateGUID(false)
		local record = {
			id = id,
			name = cleanName,
			tag = cleanTag,
			owner = player.UserId,
			members = { [tostring(player.UserId)] = { role = "owner", name = player.DisplayName } },
			treasury = 0,
			perks = { income = 0, price = 0, storage = 0 },
			created = os.time(),
		}
		local ok = update(id, function()
			return record
		end)
		if not ok then
			return false, "Company registry is busy. Try again."
		end
		ps().spend(profile, Social.COMPANY_FOUND_COST, "company founding", false)
		data.companyId = id
		setCache(id, record)
		setTag(profile, record)
		ps().invalidateMods(profile)
		ps().notifyAll("🏢 " .. player.DisplayName .. " founded the company " .. cleanName .. " [" .. cleanTag .. "]!", "event")
		return true, "Company founded! Invite players from the Social menu."
	end)

	Actions.register("CompanyInvite", function(player, profile, payload)
		local record = companyOf(profile)
		if not record then
			return false, "You're not in a company"
		end
		local role = roleOf(record, profile.userId)
		if role ~= "owner" and role ~= "executive" then
			return false, "Only owners and executives can invite"
		end
		if memberCount(record) >= Social.COMPANY_MAX_MEMBERS then
			return false, "Company is full"
		end
		local userId = Actions.int(payload.userId, 1, 2 ^ 53)
		local target = userId and Players:GetPlayerByUserId(userId)
		local targetProfile = target and ps().get(target)
		if not targetProfile or target == player then
			return false, "Player not found"
		end
		if targetProfile.data.companyId ~= "" then
			return false, target.DisplayName .. " is already in a company"
		end
		if targetProfile.data.rank < Social.COMPANY_RANK then
			return false, target.DisplayName .. " must reach Oil Company Owner first"
		end
		targetProfile.rt.companyInvites = targetProfile.rt.companyInvites or {}
		targetProfile.rt.companyInvites[record.id] = os.clock()
		RequestEvent:FireClient(target, "company", { id = record.id, name = record.name, tag = record.tag, from = player.DisplayName })
		return true, "Invitation sent to " .. target.DisplayName
	end)

	Actions.register("CompanyRespond", function(player, profile, payload)
		local id = Actions.str(payload.id, 60)
		local invites = profile.rt.companyInvites or {}
		if not id or not invites[id] then
			return false, "No pending invitation"
		end
		invites[id] = nil
		if payload.accept ~= true then
			return true, "Invitation declined"
		end
		if profile.data.companyId ~= "" then
			return false, "Leave your current company first"
		end
		local full = false
		local ok, record = update(id, function(old)
			if not old then
				return nil
			end
			if memberCount(old) >= Social.COMPANY_MAX_MEMBERS then
				full = true
				return nil
			end
			old.members[tostring(player.UserId)] = { role = "member", name = player.DisplayName }
			return old
		end)
		if full then
			return false, "That company is full"
		end
		if not ok or not record then
			return false, "Company not found"
		end
		profile.data.companyId = id
		setCache(id, record)
		setTag(profile, record)
		invalidate(record)
		for userIdStr in pairs(record.members) do
			local p = Players:GetPlayerByUserId(tonumber(userIdStr) or 0)
			if p and p ~= player then
				ps().notify(p, "🏢 " .. player.DisplayName .. " joined " .. record.name .. "!", "success")
			end
		end
		return true, "Welcome to " .. record.name .. "!"
	end)

	Actions.register("CompanyLeave", function(player, profile)
		local id = profile.data.companyId
		if id == "" then
			return false, "You're not in a company"
		end
		local disbanded = false
		local ok, record = update(id, function(old)
			if not old then
				return nil
			end
			local key = tostring(player.UserId)
			local wasOwner = old.members[key] and old.members[key].role == "owner"
			old.members[key] = nil
			if memberCount(old) == 0 then
				disbanded = true
				old.disbanded = true
				return old
			end
			if wasOwner then
				-- hand ownership to an executive, or any member
				local heir = nil
				for k, m in pairs(old.members) do
					if m.role == "executive" then
						heir = k
						break
					end
				end
				if not heir then
					heir = next(old.members)
				end
				old.members[heir].role = "owner"
				old.owner = tonumber(heir)
			end
			return old
		end)
		profile.data.companyId = ""
		setTag(profile, nil)
		ps().invalidateMods(profile)
		if ok and record then
			if disbanded then
				cache[id] = nil
				if store then
					pcall(function()
						store:RemoveAsync(id)
					end)
				else
					mock[id] = nil
				end
				return true, "You left and the company was disbanded"
			end
			setCache(id, record)
			invalidate(record)
		end
		return true, "You left the company"
	end)

	Actions.register("CompanyKick", function(player, profile, payload)
		local record = companyOf(profile)
		local role = record and roleOf(record, profile.userId)
		if role ~= "owner" and role ~= "executive" then
			return false, "Only owners and executives can remove members"
		end
		local userId = Actions.int(payload.userId, 1, 2 ^ 53)
		if not userId or userId == player.UserId then
			return false, "Invalid member"
		end
		local targetRole = roleOf(record, userId)
		if not targetRole or targetRole == "owner" or (role == "executive" and targetRole == "executive") then
			return false, "You can't remove that member"
		end
		local ok, updated = update(record.id, function(old)
			if not old then
				return nil
			end
			old.members[tostring(userId)] = nil
			return old
		end)
		if not ok or not updated then
			return false, "Company registry is busy"
		end
		setCache(record.id, updated)
		local target = Players:GetPlayerByUserId(userId)
		local targetProfile = target and ps().get(target)
		if targetProfile and targetProfile.data.companyId == record.id then
			targetProfile.data.companyId = ""
			setTag(targetProfile, nil)
			ps().invalidateMods(targetProfile)
			ps().notify(target, "You were removed from " .. record.name .. ".", "warning")
		end
		invalidate(updated)
		return true, "Member removed"
	end)

	Actions.register("CompanyPromote", function(_player, profile, payload)
		local record = companyOf(profile)
		if not record or roleOf(record, profile.userId) ~= "owner" then
			return false, "Only the owner can change roles"
		end
		local userId = Actions.int(payload.userId, 1, 2 ^ 53)
		local targetRole = userId and roleOf(record, userId)
		if not targetRole or targetRole == "owner" then
			return false, "Invalid member"
		end
		local newRole = targetRole == "executive" and "member" or "executive"
		local ok, updated = update(record.id, function(old)
			if not old or not old.members[tostring(userId)] then
				return nil
			end
			old.members[tostring(userId)].role = newRole
			return old
		end)
		if not ok or not updated then
			return false, "Company registry is busy"
		end
		setCache(record.id, updated)
		invalidate(updated)
		return true, "Role changed to " .. newRole
	end)

	Actions.register("CompanyDeposit", function(_player, profile, payload)
		local record = companyOf(profile)
		if not record then
			return false, "You're not in a company"
		end
		local amount = Actions.num(payload.amount, 1, 1e18)
		if not amount then
			return false, "Invalid amount"
		end
		amount = math.floor(amount)
		if profile.data.cash < amount then
			return false, "Not enough cash"
		end
		local ok, updated = update(record.id, function(old)
			if not old then
				return nil
			end
			old.treasury = (old.treasury or 0) + amount
			return old
		end)
		if not ok or not updated then
			return false, "Company registry is busy"
		end
		ps().spend(profile, amount, "company deposits", false)
		setCache(record.id, updated)
		invalidate(updated)
		return true, "Deposited " .. Format.money(amount) .. " into the treasury"
	end)

	Actions.register("CompanyUpgrade", function(_player, profile, payload)
		local record = companyOf(profile)
		local role = record and roleOf(record, profile.userId)
		if role ~= "owner" and role ~= "executive" then
			return false, "Only owners and executives can buy upgrades"
		end
		local perkId = Actions.str(payload.perk, 20)
		local perk = perkId and Social.PerkById[perkId]
		if not perk then
			return false, "Invalid upgrade"
		end
		local result = "busy"
		local ok, updated = update(record.id, function(old)
			if not old then
				return nil
			end
			old.perks = old.perks or {}
			local level = old.perks[perkId] or 0
			if level >= perk.max then
				result = "max"
				return nil
			end
			local cost = Social.perkCost(perkId, level)
			if (old.treasury or 0) < cost then
				result = "funds"
				return nil
			end
			old.treasury -= cost
			old.perks[perkId] = level + 1
			result = "ok"
			return old
		end)
		if result == "max" then
			return false, "Already at max level"
		elseif result == "funds" then
			return false, "Not enough money in the treasury"
		elseif not ok or not updated then
			return false, "Company registry is busy"
		end
		setCache(record.id, updated)
		invalidate(updated)
		return true, perk.name .. " upgraded!"
	end)
end

local function snapshotHook(profile, snap)
	local id = profile.data.companyId
	local c = id ~= "" and cache[id]
	local record = c and c.record
	if not record then
		snap.calc.company = false
		return
	end
	local members = {}
	for userIdStr, m in pairs(record.members) do
		local userId = tonumber(userIdStr)
		table.insert(members, {
			userId = userId,
			name = m.name,
			role = m.role,
			online = userId ~= nil and Players:GetPlayerByUserId(userId) ~= nil,
		})
	end
	table.sort(members, function(a, b)
		local order = { owner = 1, executive = 2, member = 3 }
		return (order[a.role] or 4) < (order[b.role] or 4)
	end)
	snap.calc.company = {
		id = record.id,
		name = record.name,
		tag = record.tag,
		role = roleOf(record, profile.userId) or "member",
		treasury = (record.treasury or 0) + (c.pending or 0),
		perks = record.perks or {},
		members = members,
	}
end

function CompanyService.Start()
	if not Registry.DataService.usingMock then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore(STORE_NAME)
		end)
		store = ok and result or nil
	end
	registerActions()
	Registry.PlayerState.addSnapshotHook(snapshotHook)
	Registry.PlayerState.ProfileLoaded:Connect(function(_player, profile)
		onLoaded(profile)
	end)
	task.spawn(function()
		while true do
			task.wait(REFRESH_INTERVAL)
			pcall(flush)
			-- refresh records for online members (picks up remote changes)
			local seen = {}
			for _, profile in ipairs(ps().all()) do
				local id = profile.data.companyId
				if id ~= "" and not seen[id] then
					seen[id] = true
					local record, failed = cached(id, true)
					if not failed then
						if not record or not roleOf(record, profile.userId) then
							onLoaded(profile)
						else
							invalidate(record)
						end
					end
				end
			end
		end
	end)
	game:BindToClose(function()
		pcall(flush)
	end)
end

return CompanyService
