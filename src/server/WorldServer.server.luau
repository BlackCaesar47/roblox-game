-- Script (ServerScriptService.Server.WorldServer)
-- Builds the ocean, the big islands, landmarks, rock nodes, merchants, docks and lighting.
local RS, CS, Lighting = game:GetService("ReplicatedStorage"), game:GetService("CollectionService"), game:GetService("Lighting")
local Shared = RS:WaitForChild("Shared")
local C = require(Shared:WaitForChild("MiningConfig"))
local Models = require(Shared:WaitForChild("Models"))
local rng = Random.new(1337)
local Mat = Enum.Material
local rgb, V3, CF = C.rgb, Vector3.new, CFrame.new

-- Remove the Studio template's Baseplate + spawn (they block the ocean and boats)
for _, n in {"Baseplate", "SpawnLocation"} do local old = workspace:FindFirstChild(n); if old then old:Destroy() end end
local old = workspace:FindFirstChild("MiningWorld"); if old then old:Destroy() end
local world = Instance.new("Folder"); world.Name = "MiningWorld"; world.Parent = workspace

local function P(name, size, cf, color, mat, parent)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame, p.Color = name, true, size, cf, color
	p.Material = mat or Mat.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent or world
	return p
end
local function D(...) local p = P(...); p.CanCollide = false; p.CanQuery = false; return p end -- decoration
local function glow(part, color, range, bright)
	local l = Instance.new("PointLight"); l.Color, l.Range, l.Brightness = color, range or 12, bright or 1; l.Parent = part; return l
end
local function label(part, text, offset, color)
	local b = Instance.new("BillboardGui"); b.Size = UDim2.fromOffset(240, 44); b.StudsOffset = V3(0, offset or 4, 0); b.AlwaysOnTop = true; b.MaxDistance = 140; b.Parent = part
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Text = text; t.TextScaled = true
	t.Font = Enum.Font.GothamBold; t.TextColor3 = color or Color3.new(1, 1, 1); t.TextStrokeTransparency = 0.4; t.Parent = b
	return b
end
local function prompt(part, action, object, hold)
	local pp = Instance.new("ProximityPrompt"); pp.ActionText, pp.ObjectText, pp.HoldDuration, pp.MaxActivationDistance = action, object, hold or 0, 14
	pp.RequiresLineOfSight = false; pp.Parent = part
	return pp
end
local function cyl(parent, name, diam, h, pos, color, mat)
	return P(name, V3(h, diam, diam), CF(pos) * CFrame.Angles(0, 0, math.pi / 2), color, mat, parent)
end

-- ===== Lighting (golden-hour look; EnvironmentServer moves the clock) =====
Lighting.Brightness, Lighting.OutdoorAmbient = 2, rgb(120, 110, 140)
local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere", Lighting)
atm.Density, atm.Color, atm.Decay, atm.Haze = 0.3, rgb(255, 200, 170), rgb(255, 150, 120), 1.2
local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect", Lighting); bloom.Intensity, bloom.Size, bloom.Threshold = 0.4, 30, 1.2
local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect", Lighting); cc.Saturation, cc.Contrast = 0.15, 0.05
local rays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect", Lighting); rays.Intensity, rays.Spread = 0.15, 0.8

-- ===== Ocean =====
local T = workspace.Terrain
T.WaterColor, T.WaterTransparency, T.WaterWaveSize, T.WaterWaveSpeed, T.WaterReflectance = rgb(40, 120, 170), 0.7, 0.3, 8, 0.4
if not T:FindFirstChildOfClass("Clouds") then local cl = Instance.new("Clouds", T); cl.Cover, cl.Density = 0.55, 0.6 end
for x = -2, 1 do for z = -2, 1 do -- sea floor (parts max out at 2048 studs)
	P("SeaFloor", V3(2048, 2, 2048), CF(x * 2048 + 1024, -17, z * 2048 + 1024), rgb(200, 185, 140), Mat.Sand)
end end
task.spawn(function()
	for x = -4, 3 do for z = -4, 3 do
		T:FillBlock(CF(x * 1000 + 500, -5, z * 1000 + 500), V3(1000, 10, 1000), Mat.Water); task.wait()
	end end
end)

-- ===== Scenery =====
local function palm(parent, base, h)
	local a, lean = rng:NextNumber(0, 6.28), rng:NextNumber(0.08, 0.25)
	local top = base + V3(math.cos(a) * h * lean, h, math.sin(a) * h * lean)
	local len = (top - base).Magnitude
	D("Trunk", V3(len, 1.3, 1.3), CFrame.lookAt((base + top) / 2, top) * CFrame.Angles(0, math.rad(90), 0), rgb(120, 90, 60), Mat.Wood, parent)
	for k = 1, 7 do
		D("Frond", V3(2.4, 0.2, 8.5), CF(top) * CFrame.Angles(0, k * math.pi * 2 / 7, 0) * CFrame.Angles(math.rad(-28), 0, 0) * CF(0, 0, -4.2),
			rgb(70, 140, 60):Lerp(rgb(110, 170, 70), rng:NextNumber()), Mat.Grass, parent)
	end
end
local function pine(parent, base, h)
	D("Trunk", V3(h, 1.2, 1.2), CF(base + V3(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), rgb(95, 70, 50), Mat.Wood, parent)
	for k = 0, 2 do
		local d = 9 - k * 2.8
		D("Tier", V3(3, d, d), CF(base + V3(0, h * 0.45 + k * 3.2, 0)) * CFrame.Angles(0, 0, math.pi / 2), k == 2 and rgb(235, 245, 255) or rgb(40, 95, 70), Mat.Grass, parent)
	end
end
local function spire(parent, base, color)
	for k = 1, 3 do
		local h = rng:NextNumber(6, 13)
		local s = D("Spire", V3(1.3, h, 1.3), CF(base + V3(rng:NextNumber(-2, 2), h / 2 - 1, rng:NextNumber(-2, 2))) * CFrame.Angles(rng:NextNumber(-.3, .3), rng:NextNumber(0, 6), rng:NextNumber(-.3, .3)), color, Mat.Glass, parent)
		s.Transparency = 0.15; if k == 1 then glow(s, color, 14, 1) end
	end
end
local function campfire(parent, pos)
	for k = 1, 5 do D("Log", V3(2.6, 0.5, 0.5), CF(pos) * CFrame.Angles(0, k * 1.25, 0.2), rgb(90, 60, 40), Mat.Wood, parent) end
	local f = D("Fire", V3(0.5, 0.5, 0.5), CF(pos + V3(0, 0.6, 0)), rgb(255, 140, 40), Mat.Neon, parent); f.Transparency = 1
	Instance.new("Fire", f).Size = 4; glow(f, rgb(255, 150, 60), 18, 1.5)
end

-- ===== Landmarks =====
local landmarks = {}
landmarks[1] = function(f, at) -- lighthouse
	for k = 0, 5 do cyl(f, "Lighthouse", 14 - k, 8, at + V3(0, 6 + k * 8, 0), k % 2 == 0 and rgb(240, 240, 240) or rgb(210, 60, 60), Mat.SmoothPlastic) end
	local top = P("Lamp", V3(6, 6, 6), CF(at + V3(0, 56, 0)), rgb(255, 230, 150), Mat.Neon, f); top.Shape = Enum.PartType.Ball; glow(top, rgb(255, 230, 150), 60, 3)
	campfire(f, at + V3(22, 4.3, 10))
end
landmarks[2] = function(f, at) -- giant clam + coral arches
	local b = P("Clam", V3(30, 8, 26), CF(at + V3(0, 6, 0)), rgb(235, 200, 215), Mat.SmoothPlastic, f)
	P("ClamTop", V3(30, 3, 26), CF(at + V3(0, 15, 8)) * CFrame.Angles(math.rad(-40), 0, 0), rgb(235, 200, 215), Mat.SmoothPlastic, f)
	local pearl = P("Pearl", V3(8, 8, 8), CF(at + V3(0, 13, 0)), rgb(255, 250, 255), Mat.Glass, f); pearl.Shape = Enum.PartType.Ball; glow(pearl, rgb(200, 255, 255), 30, 2)
	for k = 1, 4 do
		local c = at + V3(math.cos(k * 1.6) * 60, 0, math.sin(k * 1.6) * 60)
		for s = -1, 1, 2 do P("Coral", V3(3, 22, 3), CF(c + V3(s * 7, 14, 0)) * CFrame.Angles(0, 0, s * 0.25), rgb(255, 110, 140):Lerp(rgb(255, 170, 90), k / 4), Mat.SmoothPlastic, f) end
		P("Coral", V3(20, 3, 3), CF(c + V3(0, 25, 0)), rgb(255, 120, 150), Mat.SmoothPlastic, f)
	end
	b.Name = "Clam"
end
landmarks[3] = function(f, at) -- snowy peak + frozen lake
	for k = 0, 6 do cyl(f, "Peak", 140 - k * 19, 14, at + V3(0, 8 + k * 13, 0), k >= 4 and rgb(245, 250, 255) or rgb(150, 160, 175), k >= 4 and Mat.Snow or Mat.Rock) end
	local lake = cyl(f, "FrozenLake", 90, 1, at + V3(110, 4.2, -40), rgb(170, 220, 255), Mat.Ice); lake.Transparency = 0.2
end
landmarks[4] = function(f, at) -- volcano
	for k = 0, 7 do cyl(f, "Volcano", 160 - k * 18, 14, at + V3(0, 8 + k * 13, 0), rgb(60, 45, 40):Lerp(rgb(110, 50, 30), k / 7), Mat.Basalt) end
	local lava = cyl(f, "Lava", 26, 2, at + V3(0, 112, 0), rgb(255, 90, 20), Mat.Neon); glow(lava, rgb(255, 100, 30), 60, 3)
	local smoke = Instance.new("Smoke", lava); smoke.Size, smoke.RiseVelocity, smoke.Color, smoke.Opacity = 25, 12, rgb(60, 55, 55), 0.25
	for k = 1, 6 do D("LavaRiver", V3(70, 0.6, 5), CF(at + V3(math.cos(k) * 90, 4.2, math.sin(k) * 90)) * CFrame.Angles(0, k, 0), rgb(255, 100, 30), Mat.Neon, f) end
end
landmarks[5] = function(f, at) -- portal ring + floating rocks
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		P("Portal", V3(4, 4, 6), CF(at + V3(math.cos(a) * 20, 26 + math.sin(a) * 20, 0)) * CFrame.Angles(0, 0, a), rgb(110, 60, 190), Mat.Slate, f)
	end
	local core = D("PortalCore", V3(1, 36, 36), CF(at + V3(0, 26, 0)) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(200, 120, 255), Mat.Neon, f)
	core.Shape = Enum.PartType.Cylinder; core.Transparency = 0.4; glow(core, rgb(200, 120, 255), 60, 3)
	for k = 1, 10 do
		local r = P("FloatingRock", V3(rng:NextNumber(8, 20), rng:NextNumber(6, 12), rng:NextNumber(8, 20)), CF(at + V3(rng:NextNumber(-120, 120), rng:NextNumber(30, 80), rng:NextNumber(-120, 120))) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 3), 0), rgb(60, 45, 90), Mat.Rock, f)
		r.Shape = Enum.PartType.Ball
	end
end
landmarks[6] = function(f, at) -- wizard tower
	for k = 0, 5 do cyl(f, "Tower", 26 - k * 2, 10, at + V3(0, 9 + k * 10, 0), rgb(110, 95, 140), Mat.Cobblestone) end
	local roof = P("Roof", V3(26, 18, 26), CF(at + V3(0, 72, 0)), rgb(90, 50, 160), Mat.Slate, f); roof.Shape = Enum.PartType.Ball
	local orb = P("Orb", V3(6, 6, 6), CF(at + V3(0, 86, 0)), rgb(200, 140, 255), Mat.Neon, f); orb.Shape = Enum.PartType.Ball; glow(orb, rgb(200, 140, 255), 50, 3)
end

-- ===== Islands =====
local function islandPoint(isl, minD, maxD)
	local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(minD, maxD)
	return isl.Pos + V3(math.cos(a) * d, 0, math.sin(a) * d)
end
local styles = {palm = palm, pine = pine}

for i, isl in C.Islands do
	local pos, r = isl.Pos, isl.Radius
	local f = Instance.new("Folder"); f.Name = isl.Name; f.Parent = world
	local sand = rgb(230, 210, 160)
	cyl(f, "BeachShelf", r * 2 + 40, 6, pos + V3(0, -4, 0), sand:Lerp(rgb(120, 200, 200), 0.35), Mat.Sand)
	cyl(f, "BeachStep", r * 2 + 16, 8, pos + V3(0, -2.5, 0), sand, Mat.Sand)
	cyl(f, "Sand", r * 2, 26, pos + V3(0, -10, 0), sand, Mat.Sand)
	cyl(f, "Grass", r * 1.7, 2, pos + V3(0, 3, 0), isl.Color, isl.Index == 3 and Mat.Snow or (isl.Index == 4 and Mat.Basalt or Mat.Grass))

	-- direction to the dock (toward the starter island)
	local dir = i == 1 and V3(0, 0, 1) or V3(-pos.X, 0, -pos.Z).Unit
	local right = dir:Cross(V3(0, 1, 0))
	local landmarkAt = pos - dir * (r * 0.45)
	landmarks[i](f, landmarkAt)

	-- trees + boulders + campfires (kept away from the middle plaza and the landmark)
	local function freeSpot(minD, maxD)
		for _ = 1, 20 do
			local p = islandPoint(isl, minD, maxD)
			if (p - pos).Magnitude > 60 and (p - landmarkAt).Magnitude > 90 then return p end
		end
		return islandPoint(isl, minD, maxD)
	end
	for _ = 1, 14 do
		local s = rng:NextNumber(4, 10)
		local b = P("Boulder", V3(s, s * 0.8, s * 1.1), CF(freeSpot(30, r * 0.82) + V3(0, 4 + s * 0.1, 0)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), 0), rgb(120, 118, 115):Lerp(isl.Crystal, 0.15), Mat.Rock, f)
		b.Shape = Enum.PartType.Ball
	end
	for _ = 1, (isl.Tree == "pine" and 34 or 26) do
		local base = freeSpot(30, r * 0.84) + V3(0, 4, 0)
		if isl.Tree == "spire" then spire(f, base, isl.Crystal) else styles[isl.Tree](f, base, rng:NextNumber(11, 17)) end
	end
	for _ = 1, 3 do campfire(f, freeSpot(40, r * 0.7) + V3(0, 4.3, 0)) end

	-- plaza in the middle: spawn pad, spawn merchant, shop
	local pad = P("SpawnPad", V3(12, 1, 12), CF(pos + V3(0, 4.5, 0)), rgb(150, 150, 150), Mat.Cobblestone, f)
	pad:SetAttribute("Island", i); CS:AddTag(pad, "SpawnPad")
	cyl(f, "PlazaRing", 50, 0.4, pos + V3(0, 4.1, 0), rgb(200, 180, 140), Mat.Cobblestone)

	local function npcAt(offset, faceTo, shirt, hat, title, tag, action)
		local at = pos + offset + V3(0, 4, 0)
		local model, head = Models.NPC(CFrame.lookAt(at, V3(faceTo.X, at.Y, faceTo.Z)), shirt, hat)
		model.Name = title; model.Parent = f
		label(head, title, 2.5)
		local pp = prompt(head, action, title); pp.Name = "NPCPrompt"
		head:SetAttribute("Island", i); CS:AddTag(head, tag)
		return model, head
	end
	-- spawn merchant (every island)
	npcAt(-right * 14, pos, rgb(70, 120, 200), rgb(40, 60, 120), "Spawn Keeper", "SpawnMerchant", "Set Spawn Here")

	-- merchant shop stall (every island except the wizard's)
	if not isl.Special then
		local sp = pos + right * 30
		local sf = CFrame.lookAt(sp + V3(0, 4, 0), pos + V3(0, 4, 0))
		local function S(size, off, color, mat) return D("Stall", size, sf * off, color, mat or Mat.Wood, f) end
		P("Counter", V3(11, 3.5, 3.5), sf * CF(0, 1.75, 0), rgb(150, 105, 65), Mat.WoodPlanks, f)
		S(V3(11, 7, 0.6), CF(0, 3.5, 3.4), rgb(125, 88, 56))
		S(V3(0.6, 7.6, 0.6), CF(-5.3, 3.8, -2), rgb(90, 62, 42)); S(V3(0.6, 7.6, 0.6), CF(5.3, 3.8, -2), rgb(90, 62, 42))
		for k = 0, 6 do S(V3(1.6, 0.3, 6.5), CF(-5.1 + k * 1.7, 7.7, 0.3) * CFrame.Angles(math.rad(-8), 0, 0), k % 2 == 0 and rgb(200, 60, 55) or rgb(245, 235, 215), Mat.Fabric) end
		for k, o in isl.Ores do
			if k <= 4 then local g = S(V3(0.7, 1.2, 0.7), CF(-3 + k * 1.4, 4.1, 0) * CFrame.Angles(0, 0, 0.2 * k), o.Color, Mat.Glass); g.Transparency = 0.1 end
		end
		local lamp = S(V3(0.8, 1, 0.8), CF(0, 6.4, -1.2), rgb(255, 210, 120), Mat.Neon); glow(lamp, rgb(255, 200, 120), 25, 1.2)
		local shopkeeper, shead = Models.NPC(sf * CF(0, 0, 2.4), rgb(200, 150, 60), rgb(120, 80, 40)) -- behind the counter, facing the plaza
		shopkeeper.Name = "Merchant"; shopkeeper.Parent = f
		label(shead, "⛏ " .. isl.Name .. " Merchant", 2.5, rgb(255, 225, 120))
		prompt(shead, "Open Shop", "Merchant").Name = "NPCPrompt"
		shead:SetAttribute("Island", i); CS:AddTag(shead, "ShopNPC")
	else
		npcAt(right * 22, pos, rgb(110, 60, 190), rgb(70, 30, 140), "The Wizard", "ShopNPC", "Enchant")
	end

	-- dock + boat seller
	local dockPos = pos + dir * (r + 8) + V3(0, 0.8, 0)
	local dcf = CFrame.lookAt(dockPos, dockPos + dir)
	local dock = P("Dock", V3(12, 1, 24), dcf, rgb(150, 110, 72), Mat.WoodPlanks, f)
	for _, o in {{-5.4, -11}, {5.4, -11}, {-5.4, 11}, {5.4, 11}} do D("Post", V3(6, 1, 1), dcf * CF(o[1], 1, o[2]) * CFrame.Angles(0, 0, math.pi / 2), rgb(80, 55, 38), Mat.Wood, f) end
	local lamp = D("Lantern", V3(0.8, 1, 0.8), dcf * CF(5.4, 4.7, -11), rgb(255, 210, 120), Mat.Neon, f); glow(lamp, rgb(255, 200, 120), 22, 1.2)
	local boatCF = CFrame.lookAt(pos + dir * (r + 34) + V3(0, 0.7, 0), pos + dir * (r + 80) + V3(0, 0.7, 0))
	dock:SetAttribute("Island", i); dock:SetAttribute("BoatCF", boatCF)
	label(dock, "⚓ Spawn Boat", 5); prompt(dock, "Spawn Boat", "Dock").Name = "DockPrompt"; CS:AddTag(dock, "Dock")
	npcAt(dir * (r - 10) + right * 10, pos, rgb(60, 140, 160), rgb(230, 230, 230), "Boat Seller", "BoatSeller", "Buy Boats")

	-- island sign (+ unlock prompt for locked islands)
	local sp = pos + dir * (r * 0.8) + V3(0, 4, 0)
	local scf = CFrame.lookAt(sp, sp + dir)
	D("SignPost", V3(0.6, 5, 0.6), scf * CF(-2.8, 2.5, 0), rgb(80, 55, 38), Mat.Wood, f); D("SignPost", V3(0.6, 5, 0.6), scf * CF(2.8, 2.5, 0), rgb(80, 55, 38), Mat.Wood, f)
	local sign = D("Sign", V3(7, 3, 0.6), scf * CF(0, 4, 0), rgb(150, 105, 65), Mat.WoodPlanks, f)
	label(sign, isl.Name, 3)
	if isl.Unlock > 0 then
		sign:SetAttribute("Island", i)
		prompt(sign, "Unlock Island ($" .. C.Fmt(isl.Unlock) .. ")", isl.Name, 0.8).Name = "UnlockPrompt"
		CS:AddTag(sign, "UnlockSign")
	end

	-- ore rock nodes
	if #isl.Ores > 0 then
		local nf = Instance.new("Folder"); nf.Name = "Nodes"; nf.Parent = f
		for _ = 1, C.NodesPerIsland do
			local p = freeSpot(40, r * 0.8)
			local s = rng:NextNumber(4.5, 7.5)
			local node = P("OreNode", V3(s, s * 0.75, s), CF(p.X, 4 + s * 0.375 - 0.6, p.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rgb(120, 120, 120), Mat.Slate, nf)
			local o = C.RollOre(isl, 1, function() return rng:NextNumber() end)
			Models.DressNode(node, o.Name, rng)
			node:SetAttribute("Island", i)
			local hp = math.floor(isl.NodeHP * o.HPMult)
			node:SetAttribute("HP", hp); node:SetAttribute("MaxHP", hp)
			CS:AddTag(node, "OreNode")
		end
	end
end

world:SetAttribute("Ready", true)
