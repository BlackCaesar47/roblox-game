-- ModuleScript (ServerScriptService.Server.PickaxeStands)
-- Puts a pickaxe stand on each island's plaza (which pickaxe goes where = Island in MiningConfig).
-- Walk up to a stand and press E to buy that pickaxe. The game adds any missing stands when it starts.
--
-- TO SAVE THE STANDS INTO YOUR PLACE (so you can move or edit them in Studio):
--   NOT playing. View tab -> Command Bar. Paste and press Enter:
--   require(game.ServerScriptService.Server.PickaxeStands).Build()
--   Then save. This only ADDS stands that are missing. It never wipes your world.
local RS, CS = game:GetService("ReplicatedStorage"), game:GetService("CollectionService")
local Shared = RS:WaitForChild("Shared")
local C = require(Shared:WaitForChild("MiningConfig"))
local Models = require(Shared:WaitForChild("Models"))
local Mat = Enum.Material
local rgb, V3, CF = C.rgb, Vector3.new, CFrame.new
local M = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = {workspace.Terrain}
params.IgnoreWater = true
local function groundAt(x, z)
	local hit = workspace:Raycast(V3(x, 500, z), V3(0, -600, 0), params)
	return hit and hit.Position.Y or 4
end

local function part(parent, name, size, cf, color, mat, shape)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame, p.Color, p.Material = name, true, size, cf, color, mat
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end

local function makeStand(idx, p, isl, at, faceTo)
	local m = Instance.new("Model"); m.Name = "PickaxeStand (" .. p.Name .. ")"
	local base = CFrame.lookAt(at, V3(faceTo.X, at.Y, faceTo.Z))
	local look = isl.Look or {}
	local trim = isl.Crystal or p.Color
	-- stone pedestal
	part(m, "Base", V3(1.2, 6, 6), base * CF(0, 0.6, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(150, 145, 140), Mat.Cobblestone, Enum.PartType.Cylinder)
	part(m, "Pillar", V3(3.2, 3, 3), base * CF(0, 1.2 + 1.6, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(185, 180, 172), Mat.Marble, Enum.PartType.Cylinder)
	local top = part(m, "Top", V3(0.5, 4.2, 4.2), base * CF(0, 4.55, 0) * CFrame.Angles(0, 0, math.pi / 2), trim:Lerp(Color3.new(1, 1, 1), 0.3), Mat.SmoothPlastic, Enum.PartType.Cylinder)
	local l = Instance.new("PointLight"); l.Color, l.Range, l.Brightness = p.Color, 14, 1; l.Parent = top
	m.PrimaryPart = top
	-- the pickaxe floating above (the game slowly spins it for players)
	local show = Models.Pickaxe(p, 1.2); show.Name = "Display"
	local showCF = base * CF(0, 8.2, 0) * CFrame.Angles(0, 0, math.rad(-20))
	for _, d in show:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanQuery = false end end
	show:PivotTo(showCF); show.Parent = m
	m:SetAttribute("DisplayOffset", top.CFrame:ToObjectSpace(showCF)) -- kept relative to the top, so moving the stand in Studio still works
	-- name + price sign
	local b = Instance.new("BillboardGui"); b.Size = UDim2.fromOffset(220, 64); b.StudsOffset = V3(0, 7.2, 0); b.MaxDistance = 70; b.Parent = top
	local function txt(text, y, h, color, font)
		local t = Instance.new("TextLabel"); t.Size = UDim2.new(1, 0, 0, h); t.Position = UDim2.fromOffset(0, y); t.BackgroundTransparency = 1
		t.Text = text; t.TextScaled = true; t.Font = font; t.TextColor3 = color; t.TextStrokeTransparency = 0.45; t.Parent = b
	end
	txt(p.Name, 0, 30, Color3.new(1, 1, 1), look.Font or Enum.Font.GothamBold)
	txt(("$%s  ·  Level %d"):format(C.Fmt(p.Price), p.Level), 32, 24, rgb(255, 214, 120), Enum.Font.GothamBold)
	-- press E to buy
	local pp = Instance.new("ProximityPrompt"); pp.Name = "StandPrompt"
	pp.ActionText = "Buy / Equip"; pp.ObjectText = p.Name .. "  ($" .. C.Fmt(p.Price) .. ")"
	pp.HoldDuration = 0.3; pp.MaxActivationDistance = 12; pp.RequiresLineOfSight = false; pp.Parent = top
	top:SetAttribute("Pickaxe", idx)
	CS:AddTag(top, "PickaxeStand")
	return m
end

-- Adds every stand that isn't there yet. Safe to run as many times as you like.
function M.Build()
	local world = workspace:FindFirstChild("MiningWorld"); if not world then warn("No MiningWorld yet"); return end
	local have = {}
	for _, top in CS:GetTagged("PickaxeStand") do if top:IsDescendantOf(world) then have[top:GetAttribute("Pickaxe")] = true end end
	local made, perIsland = 0, {}
	for idx, p in C.Pickaxes do
		local i = p.Island; local isl = i and C.Islands[i]
		local f = isl and world:FindFirstChild(isl.Name)
		if f then
			local k = (perIsland[i] or 0); perIsland[i] = k + 1
			if not have[idx] then
				local pos = isl.Pos
				local dir = i == 1 and V3(0, 0, 1) or V3(-pos.X, 0, -pos.Z).Unit -- same "towards the dock" direction as WorldBuilder
				local right = dir:Cross(V3(0, 1, 0))
				local spot = pos - dir * 26 + right * (k * 12)
				local at = V3(spot.X, groundAt(spot.X, spot.Z), spot.Z)
				makeStand(idx, p, isl, at, pos).Parent = f
				made += 1
			end
		end
	end
	if made > 0 then print(("Pickaxe stands added: %d"):format(made)) end
end

return M
