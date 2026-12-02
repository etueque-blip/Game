local Runtime = require("./harness/Runtime")
local process = require("@lune/process")
Runtime.mountProject((process.cwd:gsub("/$", "")))
local CityBuilder = Runtime.require(Runtime.ServerScriptService.Server.World.CityBuilder)
local city = CityBuilder.build()
local parts, lights, models = 0, 0, 0
for _, d in ipairs(city:GetDescendants()) do
	if d:IsA("BasePart") then parts += 1 elseif d:IsA("Light") then lights += 1 elseif d:IsA("Model") then models += 1 end
end
print(string.format("City built: %d parts, %d lights, %d models", parts, lights, models))
local CS = Runtime.CollectionService
for _, tag in ipairs({ "CollectPoint", "UIPrompt", "NPCSpot", "TurfPoint", "TrafficLight", "NightLight", "NightWindow", "DanceTile", "CarPodium", "JailExit", "PriceBoard" }) do
	print(tag, #CS:GetTagged(tag))
end
if Runtime.errors then print("ERRORS", #Runtime.errors) end
