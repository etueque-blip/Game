-- Adds rank (and company) tags in front of chat messages.

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ranks = require(Shared.Config.Ranks)

local ChatTags = {}

function ChatTags.init()
	if TextChatService.ChatVersion ~= Enum.ChatVersion.TextChatService then
		return
	end
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local props = Instance.new("TextChatMessageProperties")
		local source = message.TextSource
		local player = source and Players:GetPlayerByUserId(source.UserId)
		if player then
			local rank = Ranks.get(player:GetAttribute("RankIndex") or 1)
			local tag = player:GetAttribute("CompanyTag")
			local prefix = string.format("<font color=\"#%s\">[%s %s]</font> ", rank.color:ToHex(), rank.icon, rank.name)
			if tag and tag ~= "" then
				prefix ..= "<font color=\"#96DCFF\">[" .. tag .. "]</font> "
			end
			props.PrefixText = prefix .. message.PrefixText
		end
		return props
	end
end

return ChatTags
