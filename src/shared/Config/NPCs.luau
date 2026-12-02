--!strict
-- Visual definitions for every stationary NPC in the city (spawned at NPCSpot anchors).
export type NPCDef = {
	name: string,
	title: string,
	skin: Color3,
	outfit: { [string]: any },
}

local SKIN = {
	Color3.fromRGB(255, 220, 190),
	Color3.fromRGB(234, 192, 158),
	Color3.fromRGB(200, 150, 110),
	Color3.fromRGB(160, 110, 75),
	Color3.fromRGB(110, 75, 50),
}

local POLICE_BLUE = Color3.fromRGB(28, 42, 80)
local function police(extra: { [string]: any }?)
	local o: { [string]: any } = { torso = POLICE_BLUE, arms = POLICE_BLUE, legs = Color3.fromRGB(20, 26, 44), hat = "police", hatColor = POLICE_BLUE, badge = true }
	if extra then
		for k, v in pairs(extra) do
			o[k] = v
		end
	end
	return o
end
local function suit(color: Color3, tie: Color3?, extra: { [string]: any }?)
	local o: { [string]: any } = { torso = color, arms = color, legs = color, tie = tie or Color3.fromRGB(120, 20, 30) }
	if extra then
		for k, v in pairs(extra) do
			o[k] = v
		end
	end
	return o
end

local NPCs: { [string]: NPCDef } = {
	-- police hierarchy (contacts)
	desk_sergeant = { name = "Sgt. Bill Murphy", title = "Front Desk", skin = SKIN[1], outfit = police() },
	police_traffic = { name = "Officer Danny Ruiz", title = "Traffic Officer", skin = SKIN[3], outfit = police({ vest = Color3.fromRGB(200, 230, 40) }) },
	police_officer = { name = "Officer Mike Kowalski", title = "Police Officer", skin = SKIN[1], outfit = police() },
	police_detective = { name = "Det. Sarah Lin", title = "Detective", skin = SKIN[2], outfit = { torso = Color3.fromRGB(150, 125, 90), arms = Color3.fromRGB(150, 125, 90), legs = Color3.fromRGB(40, 40, 45), badge = true } },
	police_sergeant = { name = "Sgt. Maria Delgado", title = "Sergeant", skin = SKIN[3], outfit = police() },
	police_lieutenant = { name = "Lt. Victor Hale", title = "Lieutenant", skin = SKIN[2], outfit = police({ tie = Color3.fromRGB(10, 10, 12) }) },
	police_captain = { name = "Capt. Harold Brooks", title = "Captain", skin = SKIN[5], outfit = police({ tie = Color3.fromRGB(10, 10, 12), hatColor = Color3.fromRGB(15, 15, 20) }) },
	police_chief = { name = "Chief Eleanor Vance", title = "Chief of Police", skin = SKIN[1], outfit = suit(POLICE_BLUE, Color3.fromRGB(212, 175, 55), { badge = true }) },

	-- government (contacts)
	gov_council = { name = "Peter Grant", title = "City Council Member", skin = SKIN[2], outfit = suit(Color3.fromRGB(90, 90, 98)) },
	gov_commissioner = { name = "Alan Reyes", title = "Police Commissioner", skin = SKIN[4], outfit = suit(Color3.fromRGB(30, 34, 50), Color3.fromRGB(30, 60, 150), { badge = true }) },
	gov_deputymayor = { name = "Claire Whitmore", title = "Deputy Mayor", skin = SKIN[1], outfit = suit(Color3.fromRGB(120, 30, 45), Color3.fromRGB(240, 240, 240)) },
	gov_mayor = { name = "Richard Stanton", title = "Mayor", skin = SKIN[2], outfit = suit(Color3.fromRGB(25, 30, 45), Color3.fromRGB(30, 60, 150)) },
	gov_governor = { name = "Helen Ashford", title = "Governor", skin = SKIN[3], outfit = suit(Color3.fromRGB(60, 60, 70), Color3.fromRGB(212, 175, 55)) },
	gov_minister = { name = "Viktor Sokolov", title = "Minister of the Interior", skin = SKIN[1], outfit = suit(Color3.fromRGB(15, 15, 18), Color3.fromRGB(90, 10, 20), { glasses = true }) },

	-- jobs
	job_worker = { name = "Foreman Hank", title = "Worker Jobs", skin = SKIN[2], outfit = { torso = Color3.fromRGB(230, 120, 30), arms = Color3.fromRGB(70, 80, 110), legs = Color3.fromRGB(60, 70, 100), hat = "hardhat", hatColor = Color3.fromRGB(240, 200, 30) } },
	job_delivery = { name = "Dispatcher Gail", title = "Delivery Jobs", skin = SKIN[4], outfit = { torso = Color3.fromRGB(240, 120, 30), arms = Color3.fromRGB(240, 120, 30), legs = Color3.fromRGB(40, 40, 46), hat = "flatcap", hatColor = Color3.fromRGB(240, 120, 30) } },
	job_security = { name = "Chief Guard Morris", title = "Security Jobs", skin = SKIN[5], outfit = { torso = Color3.fromRGB(25, 25, 30), arms = Color3.fromRGB(25, 25, 30), legs = Color3.fromRGB(25, 25, 30), badge = true, hat = "police", hatColor = Color3.fromRGB(25, 25, 30) } },

	-- mafia
	don = { name = "Vincent Moretti", title = "Don of the Moretti Family", skin = SKIN[2], outfit = suit(Color3.fromRGB(236, 230, 218), Color3.fromRGB(20, 20, 22), { hat = "fedora", hatColor = Color3.fromRGB(240, 236, 226), bandColor = Color3.fromRGB(20, 20, 20), chain = true }) },
	consigliere = { name = "Paolo Ricci", title = "Consigliere - Families", skin = SKIN[2], outfit = suit(Color3.fromRGB(40, 40, 46), Color3.fromRGB(212, 175, 55), { glasses = true }) },

	-- businesses & services
	clerk_shop = { name = "Raj", title = "Shop Clerk", skin = SKIN[4], outfit = { torso = Color3.fromRGB(30, 120, 60), arms = Color3.fromRGB(230, 230, 230), legs = Color3.fromRGB(50, 50, 60) } },
	bouncer = { name = "Big Sal", title = "Bouncer", skin = SKIN[5], outfit = { torso = Color3.fromRGB(15, 15, 15), arms = Color3.fromRGB(15, 15, 15), legs = Color3.fromRGB(15, 15, 15), glasses = true } },
	dj = { name = "DJ Nyx", title = "Resident DJ", skin = SKIN[3], outfit = { torso = Color3.fromRGB(120, 40, 200), arms = Color3.fromRGB(20, 20, 20), legs = Color3.fromRGB(20, 20, 20), hat = "beanie", hatColor = Color3.fromRGB(255, 60, 170) } },
	bartender = { name = "Lola", title = "Bartender", skin = SKIN[1], outfit = suit(Color3.fromRGB(20, 20, 20), Color3.fromRGB(150, 20, 60)) },
	teller = { name = "Bank Teller", title = "Empire Bank", skin = SKIN[2], outfit = suit(Color3.fromRGB(40, 50, 70), Color3.fromRGB(212, 175, 55)) },
	dealer_casino = { name = "Ace", title = "Croupier", skin = SKIN[3], outfit = suit(Color3.fromRGB(20, 20, 20), Color3.fromRGB(150, 20, 20)) },
	rusty = { name = "Rusty", title = "Chop Shop", skin = SKIN[1], outfit = { torso = Color3.fromRGB(60, 80, 110), arms = Color3.fromRGB(60, 80, 110), legs = Color3.fromRGB(60, 80, 110), hat = "flatcap", hatColor = Color3.fromRGB(150, 60, 20) } },
	chemist = { name = "Dr. Nova", title = "Chemist", skin = SKIN[2], outfit = { torso = Color3.fromRGB(240, 240, 240), arms = Color3.fromRGB(240, 240, 240), legs = Color3.fromRGB(50, 50, 60), glasses = true } },
	broker_exchange = { name = "Broker Lou", title = "Glimmer Exchange", skin = SKIN[4], outfit = suit(Color3.fromRGB(70, 60, 90), Color3.fromRGB(190, 140, 255)) },
	broker_lounge = { name = "Madame Celeste", title = "The Gilded Lounge", skin = SKIN[1], outfit = suit(Color3.fromRGB(20, 18, 16), Color3.fromRGB(212, 175, 55), { chain = true }) },
	dealer = { name = "Sal Benedetto", title = "Prestige Motors", skin = SKIN[2], outfit = suit(Color3.fromRGB(30, 30, 36), Color3.fromRGB(212, 175, 55)) },
	vendor = { name = "Hot Dog Hal", title = "Street Vendor", skin = SKIN[3], outfit = { torso = Color3.fromRGB(240, 240, 240), arms = Color3.fromRGB(240, 240, 240), legs = Color3.fromRGB(60, 60, 70), hat = "flatcap", hatColor = Color3.fromRGB(200, 40, 40) } },
	concierge = { name = "Henri", title = "Aurum Concierge", skin = SKIN[2], outfit = suit(Color3.fromRGB(20, 20, 20), Color3.fromRGB(212, 175, 55)) },
}

return NPCs
