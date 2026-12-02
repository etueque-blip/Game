--!nocheck
-- Dumps the built world (parts + terrain fills) to JSON for a top-down map
-- render. Run:  lune run tests/map_dump > map.json
local serde = require("@lune/serde")
local process = require("@lune/process")
local Runtime = require("./runtime")
local tree = Runtime.mountProject(".")
Runtime.run(tree.server.Main)
local task = require("@lune/task")
task.wait(1)
local out = { parts = {}, terrain = {} }
for _, d in ipairs(Runtime.workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		local cf = d.CFrame
		local rx, ry, rz = cf:ToOrientation()
		local c = d.Color
		table.insert(out.parts, {
			x = cf.Position.X, y = cf.Position.Y, z = cf.Position.Z,
			sx = d.Size.X, sy = d.Size.Y, sz = d.Size.Z,
			rx = rx, ry = ry, rz = rz,
			shape = d:IsA("Part") and d.Shape.Name or d.ClassName,
			r = c.R, g = c.G, b = c.B, t = d.Transparency,
			path = d:GetFullName(),
		})
	end
end
for _, e in ipairs(Runtime.terrainLog) do
	local a = e.args
	local entry = { kind = e.kind, material = tostring(a[#a]) }
	if e.kind == "FillBlock" then
		entry.x, entry.z = a[1].Position.X, a[1].Position.Z
		entry.sx, entry.sz = a[2].X, a[2].Z
		local _, ry = a[1]:ToOrientation()
		entry.ry = ry
	elseif e.kind == "FillBall" then
		entry.x, entry.z, entry.r = a[1].X, a[1].Z, a[2]
	elseif e.kind == "FillCylinder" then
		entry.x, entry.z, entry.r = a[1].Position.X, a[1].Position.Z, a[3]
	end
	table.insert(out.terrain, entry)
end
print(serde.encode("json", out))
process.exit(0)
