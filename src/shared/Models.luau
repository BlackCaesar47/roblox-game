-- ModuleScript (ReplicatedStorage.Shared.Models)
-- Builds the 3D models: pickaxes, ores, fragments, boats, NPCs, rock nodes.
-- Used by the server (real objects) AND the client (inventory pictures).
local C = require(script.Parent:WaitForChild("MiningConfig"))
local M = {}
local rgb = C.rgb
local V3, CF = Vector3.new, CFrame.new
local Mat = Enum.Material

local function part(parent, size, cf, color, mat, shape)
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat or Mat.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
M.Part = part

local function light(parent, color, range, bright)
	local l = Instance.new("PointLight"); l.Color, l.Range, l.Brightness = color, range, bright or 1; l.Parent = parent
	return l
end

-- Welds every part in a model to its PrimaryPart (unanchored, massless, no collisions)
function M.WeldAll(model)
	local root = model.PrimaryPart
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.Massless = false, false, true
			if p ~= root then local w = Instance.new("WeldConstraint"); w.Part0, w.Part1 = root, p; w.Parent = p end
		end
	end
end

-- ================= PICKAXE =================
-- Handle points up (+Y), head at the top, tips point left/right (X).
function M.Pickaxe(pick)
	local m = Instance.new("Model"); m.Name = "PickaxeModel"
	local st, col = pick.Style, pick.Color
	local acc = pick.Accent or col
	local glowy = st == "diamond" or st == "mythril" or st == "celestial"
	local headMat = st == "wood" and Mat.Wood or st == "stone" and Mat.Slate or (glowy and Mat.Neon or Mat.Metal)
	local woodCol = (st == "mythril" or st == "celestial") and rgb(60, 45, 70) or rgb(125, 90, 55)
	local steel, leather = rgb(70, 70, 78), rgb(80, 55, 40)

	local h = part(m, V3(0.45, 4.6, 0.45), CF(), woodCol, Mat.Wood); h.Name = "Handle"; m.PrimaryPart = h
	-- grip wrap (spiral of bands)
	for k = 0, 4 do
		part(m, V3(0.55, 0.16, 0.55), CF(0, -1.9 + k * 0.28, 0) * CFrame.Angles(0, k * 0.5, math.rad(8)), leather, Mat.Fabric)
	end
	part(m, V3(0.7, 0.35, 0.7), CF(0, -2.35, 0), (st == "gold" or st == "celestial") and rgb(255, 205, 70) or steel, Mat.Metal) -- pommel
	if st ~= "wood" then part(m, V3(0.62, 0.18, 0.62), CF(0, 0.2, 0), steel, Mat.Metal) end -- mid band
	-- socket / collar
	local socket = part(m, V3(0.85, 0.9, 0.85), CF(0, 2.0, 0), (st == "wood" or st == "stone") and rgb(190, 165, 120) or steel, (st == "wood" or st == "stone") and Mat.Fabric or Mat.Metal)
	if st ~= "wood" and st ~= "stone" then
		for _, x in {-0.43, 0.43} do part(m, V3(0.08, 0.2, 0.2), CF(x, 2.0, 0), rgb(40, 40, 44), Mat.Metal, Enum.PartType.Ball) end -- rivets
	end
	-- head block
	local head = part(m, V3(1.1, 0.85, 0.85), CF(0, 2.5, 0), col, headMat)
	-- two curved tips, each in segments that bend down and get thinner, ending in a sharp point
	local segs = ({wood = 2, stone = 2, iron = 3, gold = 3, diamond = 3, mythril = 4, celestial = 4})[st] or 3
	local len = st == "mythril" and 1.05 or 0.95
	for side = -1, 1, 2 do
		local p0, thick = V3(side * 0.55, 2.5, 0), 0.75
		for s = 1, segs do
			local ang = math.rad(10 + s * 12)
			local dir = V3(side * math.cos(ang), -math.sin(ang), 0)
			thick *= 0.78
			part(m, V3(len + 0.12, thick, 0.62 - s * 0.06), CF(p0 + dir * (len / 2)) * CFrame.Angles(0, 0, -ang * side), col, headMat)
			p0 += dir * len
		end
		local tip = part(m, V3(0.45, 0.3, 0.3), CF(p0) * CFrame.Angles(0, 0, -math.rad(10 + segs * 12) * side), acc, glowy and Mat.Neon or Mat.Metal) -- sharp point
		tip.Name = "Tip"
	end
	-- tier details
	if st == "iron" then
		part(m, V3(1.15, 0.12, 0.9), CF(0, 2.75, 0), steel, Mat.Metal)
	elseif st == "gold" then
		part(m, V3(0.5, 0.5, 0.5), CF(0, 2.5, 0.45), rgb(230, 40, 60), Mat.Neon, Enum.PartType.Ball) -- ruby set in the head
		part(m, V3(0.5, 0.5, 0.5), CF(0, 2.5, -0.45), rgb(230, 40, 60), Mat.Neon, Enum.PartType.Ball)
		light(head, rgb(255, 200, 90), 7, 0.6)
	elseif st == "diamond" then
		for k = -1, 1 do
			local c = part(m, V3(0.4, k == 0 and 1.5 or 1.1, 0.4), CF(k * 0.38, 3.25, 0) * CFrame.Angles(0, 0, -k * 0.35), col, Mat.Glass); c.Transparency = 0.1
		end
		light(head, col, 9, 1)
	elseif st == "mythril" then
		part(m, V3(0.1, 3.2, 0.5), CF(0, 0.3, 0), acc, Mat.Neon) -- glowing rune line down the handle
		for _, y in {2.5} do part(m, V3(0.4, 0.4, 0.95), CF(0, y, 0) * CFrame.Angles(0, 0, math.rad(45)), acc, Mat.Neon) end
		light(head, acc, 10, 1.1)
	elseif st == "celestial" then
		for side = -1, 1, 2 do part(m, V3(2.2, 0.14, 0.85), CF(side * 1.35, 3.0, 0) * CFrame.Angles(0, 0, side * 0.6), acc, Mat.Neon) end -- wings
		local halo = part(m, V3(0.12, 2.4, 2.4), CF(0, 3.7, 0) * CFrame.Angles(0, 0, math.pi / 2), acc, Mat.Neon, Enum.PartType.Cylinder); halo.Transparency = 0.3
		local core = part(m, V3(0.6, 0.6, 0.6), CF(0, 2.5, 0), rgb(255, 255, 255), Mat.Neon, Enum.PartType.Ball)
		local e = Instance.new("ParticleEmitter"); e.Rate, e.Lifetime, e.Speed, e.LightEmission, e.Color = 14, NumberRange.new(1.2), NumberRange.new(1), 1, ColorSequence.new(col)
		e.Size, e.Transparency = NumberSequence.new(0.3), NumberSequence.new(0, 1); e.Parent = core
		light(head, col, 12, 1.2)
	end
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CanCollide, p.Massless = false, true end end
	return m
end

-- ================= ORE + FRAGMENT =================
-- A chunk of rock with crystals of the ore's color sticking out. Fragments are one small shard.
function M.Ore(oreName, kind, mutation)
	local o = C.OreInfo[oreName]
	local col = o and o.Color or rgb(200, 200, 200)
	local mut = mutation and C.Mutations[mutation]
	if mut then col = col:Lerp(mut.Color, 0.3) end
	local rIdx = o and C.RarityIndex[o.Rarity] or 1
	local crystalMat = rIdx >= 4 and Mat.Neon or (rIdx >= 2 and Mat.Glass or Mat.Slate)
	local m = Instance.new("Model"); m.Name = "OreModel"
	local rng = Random.new(#oreName * 7 + (kind == "frag" and 3 or 0))
	if kind == "frag" then
		local shard = part(m, V3(0.45, 1.3, 0.45), CF() * CFrame.Angles(0.3, 0.6, 0.25), col, crystalMat); m.PrimaryPart = shard
		part(m, V3(0.3, 0.7, 0.3), CF(0.25, -0.3, 0.1) * CFrame.Angles(-0.4, 0, -0.5), col, crystalMat)
	else
		local base = part(m, V3(1.4, 1.1, 1.3), CF() * CFrame.Angles(0.2, 0.5, 0.1), rgb(110, 105, 105):Lerp(col, 0.25), Mat.Slate); m.PrimaryPart = base
		for k = 1, 3 + math.min(rIdx, 3) do
			local a = k * 2.2
			local hgt = rng:NextNumber(0.6, 1.1) + rIdx * 0.08
			part(m, V3(0.35, hgt, 0.35), CF(math.cos(a) * 0.45, 0.45 + hgt * 0.25, math.sin(a) * 0.45) * CFrame.Angles(rng:NextNumber(-0.6, 0.6), 0, rng:NextNumber(-0.6, 0.6)), col, crystalMat)
		end
	end
	if mut then
		for k = 1, 4 do -- droplets / acid spots
			part(m, V3(0.18, 0.18, 0.18), CF(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.3, 0.6), rng:NextNumber(-0.5, 0.5)), mut.Color, Mat.Neon, Enum.PartType.Ball)
		end
	end
	if o and o.Glow then light(m.PrimaryPart, o.Glow, 6, 1) end
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CanCollide, p.Massless = false, true end end
	return m
end

-- ================= ROCK NODE LOOK =================
-- Re-dresses an ore node (the big rock you mine) to match its ore. Server only.
function M.DressNode(node, oreName, rng)
	for _, c in node:GetChildren() do if c.Name == "Deco" or c:IsA("Light") or c:IsA("ParticleEmitter") then c:Destroy() end end
	local o = C.OreInfo[oreName]
	local rIdx = C.RarityIndex[o.Rarity]
	local col = o.Color
	local s = node.Size.X
	local cf = node.CFrame
	node.Color = rgb(115, 110, 110):Lerp(col, 0.18 + rIdx * 0.04)
	node.Material = Mat.Slate
	local function deco(size, off, color, mat, t)
		local p = part(node, size, cf * off, color, mat); p.Name = "Deco"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false
		p.Transparency = t or 0; p:SetAttribute("T0", t or 0); return p
	end
	for _ = 1, 3 do -- lumpy rock
		deco(V3(s * rng:NextNumber(.35, .55), s * rng:NextNumber(.3, .5), s * rng:NextNumber(.35, .55)),
			CF(rng:NextNumber(-1, 1) * s * .42, rng:NextNumber(-.25, .2) * s, rng:NextNumber(-1, 1) * s * .42) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 3), rng:NextNumber(0, 1)),
			node.Color:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, .25)), Mat.Rock)
	end
	-- crystals: more, bigger and glowier the rarer the ore
	local crystalMat = rIdx >= 4 and Mat.Neon or (rIdx >= 2 and Mat.Glass or Mat.Slate)
	for _ = 1, 2 + rIdx do
		local h, ang = rng:NextNumber(1.2, 2.2) + rIdx * 0.35, rng:NextNumber(0, 6.28)
		deco(V3(0.5 + rIdx * 0.08, h, 0.5 + rIdx * 0.08), CF(math.cos(ang) * s * 0.32, s * 0.375 + h * 0.25, math.sin(ang) * s * 0.32) * CFrame.Angles(rng:NextNumber(-.5, .5), 0, rng:NextNumber(-.5, .5)),
			col, crystalMat, crystalMat == Mat.Glass and 0.1 or 0)
	end
	if rIdx >= 3 then light(node, o.Glow or col, 8 + rIdx * 2, 0.5 + rIdx * 0.15) end
	if rIdx >= 5 then
		local e = Instance.new("ParticleEmitter"); e.Rate, e.Lifetime, e.Speed, e.LightEmission = 6, NumberRange.new(1, 2), NumberRange.new(1, 2), 1
		e.Color, e.Size, e.Transparency = ColorSequence.new(o.Glow or col), NumberSequence.new(0.35, 0), NumberSequence.new(0, 1); e.Parent = node
	end
	node:SetAttribute("Ore", oreName)
	node:SetAttribute("Rarity", o.Rarity)
end

-- ================= BOATS =================
-- Returns a model with PrimaryPart "Hull", a VehicleSeat named "Seat" and a part named "Motor".
function M.Boat(style, cf)
	local m = Instance.new("Model"); m.Name = "Boat"
	local wood, dark, plank, sailC = rgb(105, 70, 45), rgb(70, 45, 30), rgb(185, 145, 100), rgb(245, 235, 215)
	local function add(size, off, color, mat, class, shape)
		local p = Instance.new(class or "Part"); p.Size = size; p.CFrame = cf * off; p.Color = color; p.Material = mat or Mat.Wood
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		p.Parent = m; return p
	end
	local W, L = 7, 13
	if style == "galleon" then W, L = 12, 26 elseif style == "speed" then W, L = 6, 14 elseif style == "hover" then W, L = 9, 14 end
	local hullCol = style == "speed" and rgb(235, 240, 245) or style == "hover" and rgb(60, 50, 90) or wood
	local sideCol = style == "speed" and rgb(220, 60, 60) or style == "hover" and rgb(90, 70, 140) or rgb(140, 95, 60)
	local hullMat = (style == "speed" or style == "hover") and Mat.SmoothPlastic or Mat.Wood
	local hull = add(V3(W, 1.2, L), CF(), hullCol, hullMat); hull.Name = "Hull"; m.PrimaryPart = hull
	add(V3(0.7, 2.6, L), CF(W / 2 + 0.15, 1.3, 0), sideCol, hullMat); add(V3(0.7, 2.6, L), CF(-W / 2 - 0.15, 1.3, 0), sideCol, hullMat)
	add(V3(W + 0.4, 2.6, 0.7), CF(0, 1.3, L / 2), sideCol, hullMat)
	add(V3(0.7, 2.6, W * 0.9), CF(W * 0.26, 1.3, -L / 2 - W * 0.3) * CFrame.Angles(0, math.rad(36), 0), sideCol, hullMat)
	add(V3(0.7, 2.6, W * 0.9), CF(-W * 0.26, 1.3, -L / 2 - W * 0.3) * CFrame.Angles(0, math.rad(-36), 0), sideCol, hullMat)
	add(V3(W * 0.5, 1.2, W * 0.75), CF(0, 0, -L / 2 - W * 0.32), hullCol, hullMat)
	add(V3(W - 0.6, 0.2, L - 0.5), CF(0, 0.7, 0), style == "hover" and rgb(40, 35, 60) or plank, style == "hover" and Mat.Metal or Mat.WoodPlanks)
	local seat = add(V3(2.6, 0.8, 2), CF(0, 1.3, L * 0.22), dark, Mat.Wood, "VehicleSeat"); seat.Name = "Seat"
	seat.MaxSpeed, seat.Torque, seat.TurnSpeed = 0, 0, 0
	local motor = add(V3(0.9, 2.2, 0.9), CF(0, 0.3, L / 2 + 0.7), rgb(50, 50, 55), Mat.Metal); motor.Name = "Motor"
	local lamp = add(V3(0.6, 0.8, 0.6), CF(W / 2 - 0.5, 3.2, L / 2 - 0.5), rgb(255, 210, 120), Mat.Neon); light(lamp, rgb(255, 200, 120), 20, 1.2)

	if style == "row" then
		for side = -1, 1, 2 do add(V3(0.25, 0.25, 6), CF(side * (W / 2 + 1.5), 1.8, 0) * CFrame.Angles(0, side * 0.5, 0.3 * side), dark) end -- oars
	elseif style == "sloop" or style == "galleon" then
		local masts = style == "galleon" and {-L * 0.25, L * 0.12} or {-L * 0.2}
		for _, z in masts do
			local mh = style == "galleon" and 16 or 10
			add(V3(0.7, mh, 0.7), CF(0, mh / 2 + 0.8, z), dark)
			add(V3(W * (style == "galleon" and 1.0 or 0.75), mh * 0.55, 0.15), CF(0, mh * 0.62, z - 0.45), sailC, Mat.Fabric)
			add(V3(1.6, 0.8, 0.1), CF(0.9, mh + 0.6, z), style == "galleon" and rgb(20, 20, 20) or rgb(200, 60, 50), Mat.Fabric)
		end
		if style == "sloop" then add(V3(W - 1.5, 3, 3.5), CF(0, 2.3, L * 0.32), rgb(160, 115, 70), Mat.WoodPlanks) end -- cabin
		if style == "galleon" then
			add(V3(W, 4, 6), CF(0, 2.8, L / 2 - 3), rgb(120, 80, 50), Mat.WoodPlanks) -- captain's cabin
			for side = -1, 1, 2 do for z = -2, 1 do add(V3(1.2, 1.2, 2.4), CF(side * (W / 2 + 0.6), 1.6, z * 4) * CFrame.Angles(0, 0, math.pi / 2), rgb(40, 40, 45), Mat.Metal, nil, Enum.PartType.Cylinder) end end -- cannons
		end
	elseif style == "speed" then
		add(V3(W - 1, 1.6, 0.2), CF(0, 2.4, -1) * CFrame.Angles(math.rad(-25), 0, 0), rgb(150, 200, 230), Mat.Glass).Transparency = 0.4 -- windscreen
		add(V3(W + 0.5, 0.4, 3), CF(0, 0.2, -L / 2 + 1), rgb(220, 60, 60), Mat.SmoothPlastic) -- stripe
	elseif style == "hover" then
		for _, x in {-W / 2 + 0.6, W / 2 - 0.6} do for _, z in {-L / 2 + 1.5, L / 2 - 1.5} do
			local c = add(V3(1.2, 2.2, 1.2), CF(x, -1.2, z), rgb(170, 110, 255), Mat.Neon); light(c, rgb(170, 110, 255), 12, 1)
		end end
		add(V3(W - 1, 0.3, L - 1), CF(0, -0.75, 0), rgb(170, 110, 255), Mat.Neon).Transparency = 0.5
	end
	local wake = Instance.new("ParticleEmitter"); wake.Rate, wake.Lifetime, wake.Speed = 25, NumberRange.new(1, 1.6), NumberRange.new(2, 4)
	wake.Size = NumberSequence.new(1.4, 3); wake.Transparency = NumberSequence.new(0.35, 1); wake.SpreadAngle = Vector2.new(25, 25)
	wake.Acceleration = Vector3.new(0, -3, 0); wake.Enabled = false; wake.Name = "Wake"; wake.Parent = motor
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			if p ~= hull then local w = Instance.new("WeldConstraint"); w.Part0, w.Part1 = hull, p; w.Parent = p end
		end
	end
	return m
end

-- ================= NPC =================
-- A simple blocky shopkeeper. Returns the model and its Head (for prompts/labels).
function M.NPC(cf, shirt, hat, skin)
	local m = Instance.new("Model"); m.Name = "NPC"
	skin = skin or rgb(234, 184, 146)
	local function p(size, off, color, mat, shape) local x = part(m, size, cf * off, color, mat, shape); x.Anchored = true; return x end
	p(V3(2, 2, 1), CF(0, 3, 0), shirt)                               -- torso
	local head = p(V3(1.2, 1.2, 1.2), CF(0, 4.6, 0), skin); head.Name = "Head"
	p(V3(1, 2, 1), CF(-1.5, 3, 0), skin); p(V3(1, 2, 1), CF(1.5, 3, 0), skin)   -- arms
	p(V3(1, 2, 1), CF(-0.5, 1, 0), rgb(60, 60, 80)); p(V3(1, 2, 1), CF(0.5, 1, 0), rgb(60, 60, 80)) -- legs
	p(V3(0.2, 0.2, 0.05), CF(-0.25, 4.75, -0.6), rgb(20, 20, 20)); p(V3(0.2, 0.2, 0.05), CF(0.25, 4.75, -0.6), rgb(20, 20, 20)) -- eyes
	if hat then p(V3(1.5, 0.35, 1.5), CF(0, 5.3, 0), hat); p(V3(1.1, 0.6, 1.1), CF(0, 5.7, 0), hat) end
	m.PrimaryPart = head
	return m, head
end

return M
