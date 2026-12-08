-- ModuleScript (ServerScriptService.Server.PickaxeStands)
-- Hides one pickaxe on each island (which pickaxe goes where = Island in MiningConfig).
-- No signs: it is stuck in a rock somewhere away from the spawn, with a soft glow and sparkles,
-- so you have to explore to find it. Walk up and hold E to buy it.
-- The game adds any missing pickaxes when it starts. Running Build() again never wipes your world.
local RS, CS = game:GetService("ReplicatedStorage"), game:GetService("CollectionService")
local Shared = RS:WaitForChild("Shared")
local C = require(Shared:WaitForChild("MiningConfig"))
local Models = require(Shared:WaitForChild("Models"))
local Mat = Enum.Material
local rgb, V3, CF = C.rgb, Vector3.new, CFrame.new
local M = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include

local function makeHidden(idx, p, at)
	local m = Instance.new("Model"); m.Name = "Hidden " .. p.Name
	local rng = Random.new(idx * 97)
	-- a small pile of rocks
	local rock
	for k = 1, 3 do
		local s = k == 1 and 4.5 or rng:NextNumber(2, 3)
		local r = Instance.new("Part"); r.Name = k == 1 and "Rock" or "Pebble"; r.Anchored = true
		r.Size = V3(s, s * 0.7, s * 1.1); r.Material = Mat.Slate; r.Color = rgb(115, 112, 108)
		r.CFrame = CF(at + (k == 1 and V3(0, s * 0.2, 0) or V3(rng:NextNumber(-3, 3), s * 0.15, rng:NextNumber(-3, 3)))) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3))
		r.Parent = m
		if k == 1 then rock = r end
	end
	m.PrimaryPart = rock
	-- the pickaxe stuck in the rock, handle down, leaning a bit
	local show = Models.Pickaxe(p, 1)
	show.Name = "Pickaxe"
	for _, d in show:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanQuery = false end end
	show:PivotTo(CF(at + V3(0, 3.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0) * CFrame.Angles(0, 0, math.rad(18)))
	show.Parent = m
	-- soft glow + sparkles so you can spot it once you're close-ish
	local glowPart = show.PrimaryPart
	local l = Instance.new("PointLight"); l.Color, l.Range, l.Brightness = p.Color, 14, 1.4; l.Parent = glowPart
	local e = Instance.new("ParticleEmitter"); e.Rate, e.Lifetime, e.Speed, e.LightEmission, e.SpreadAngle = 6, NumberRange.new(1, 1.8), NumberRange.new(0.6, 1.2), 1, Vector2.new(40, 40)
	e.Color, e.Size, e.Transparency = ColorSequence.new(p.Color:Lerp(Color3.new(1, 1, 1), 0.4)), NumberSequence.new(0.25, 0), NumberSequence.new(0, 1); e.Parent = glowPart
	-- hold E to buy (the name and price only show when you are right next to it)
	local pp = Instance.new("ProximityPrompt"); pp.Name = "StandPrompt"
	pp.ActionText = "Pull out ($" .. C.Fmt(p.Price) .. ")"; pp.ObjectText = p.Name
	pp.HoldDuration = 0.6; pp.MaxActivationDistance = 10; pp.RequiresLineOfSight = false; pp.Parent = rock
	rock:SetAttribute("Pickaxe", idx)
	CS:AddTag(rock, "PickaxeStand")
	return m
end

-- Adds every hidden pickaxe that isn't there yet (and removes the old pickaxe stands).
function M.Build()
	local world = workspace:FindFirstChild("MiningWorld"); if not world then warn("No MiningWorld yet"); return end
	for _, d in world:GetDescendants() do
		if d:IsA("Model") and d.Name:sub(1, 13) == "PickaxeStand " then d:Destroy() end
	end
	local have = {}
	for _, t in CS:GetTagged("PickaxeStand") do if t:IsDescendantOf(world) then have[t:GetAttribute("Pickaxe")] = true end end
	local made = 0
	for idx, p in C.Pickaxes do
		local isl = p.Island and C.Islands[p.Island]
		local f = isl and world:FindFirstChild(isl.Name)
		if f and not have[idx] then
			local ground = f:FindFirstChild("Ground")
			params.FilterDescendantsInstances = {ground or workspace.Terrain}
			local rng = Random.new(idx * 31 + 7)
			local spot
			for _ = 1, 60 do -- somewhere on land, well away from the spawn plaza
				local a, d = rng:NextNumber(0, math.pi * 2), isl.Radius * rng:NextNumber(0.4, 0.7)
				local x, z = isl.Pos.X + math.cos(a) * d, isl.Pos.Z + math.sin(a) * d
				local hit = workspace:Raycast(V3(x, 500, z), V3(0, -600, 0), params)
				if hit and hit.Position.Y > 3 and hit.Normal.Y > 0.8 then spot = hit.Position; break end
			end
			if spot then makeHidden(idx, p, spot).Parent = f; made += 1 end
		end
	end
	if made > 0 then print(("Hidden pickaxes added: %d"):format(made)) end
end

return M
