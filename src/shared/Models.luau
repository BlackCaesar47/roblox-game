-- ModuleScript (ReplicatedStorage.Shared.Models)
-- Builds the 3D models: pickaxes, ores, fragments, boats, NPCs, rock nodes.
-- Used by the server (real objects) AND the client (inventory pictures).
local C = require(script.Parent:WaitForChild("MiningConfig"))
local CS = game:GetService("CollectionService")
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
function M.Pickaxe(pick, scale)
	-- Low-poly style like Nihal's reference: long wooden handle with dark bands, a crescent head that
	-- curves down into two sharp points, and a diamond-shaped gem set in the middle of the head.
	local m = Instance.new("Model"); m.Name = "PickaxeModel"
	local st, col = pick.Style, pick.Color
	local acc = pick.Accent or col
	-- Mythical: black pickaxe with glowing rainbow (RGB) bands, edges, gem and tips, like Nihal's glowing rod picture
	local mythic = st == "mythril"
	local function rgbify(p) if mythic and p then p.Material = Mat.Neon; CS:AddTag(p, "RGB") end; return p end
	if mythic then col = rgb(34, 34, 40) end
	local function shade(c, k) return c:Lerp(k > 0 and Color3.new(1, 1, 1) or Color3.new(0, 0, 0), math.abs(k)) end
	local headMat = st == "wood" and Mat.Wood or st == "stone" and Mat.Slate or Mat.SmoothPlastic
	local wood = mythic and rgb(26, 26, 30) or st == "celestial" and rgb(85, 62, 92) or rgb(150, 100, 62)
	local band = (st == "gold" or st == "celestial") and rgb(200, 150, 50) or rgb(72, 48, 32)

	-- handle: a few slightly different blocks so it looks hand-carved
	local h = part(m, V3(0.5, 4.8, 0.5), CF(), wood, Mat.SmoothPlastic); h.Name = "Handle"; m.PrimaryPart = h
	part(m, V3(0.56, 1.1, 0.56), CF(0, -2.0, 0) * CFrame.Angles(0, 0, math.rad(3)), shade(wood, -0.08), Mat.SmoothPlastic) -- grip end
	part(m, V3(0.42, 0.25, 0.42), CF(0, -2.62, 0), shade(wood, -0.2), Mat.SmoothPlastic) -- butt
	-- dark bands: two near the bottom, one in the middle, one collar under the head
	for _, y in {-1.45, -1.1, -0.1, 1.55} do rgbify(part(m, V3(0.64, 0.24, 0.64), CF(0, y, 0), mythic and acc or band, Mat.SmoothPlastic)) end
	if mythic then rgbify(part(m, V3(0.6, 0.2, 0.6), CF(0, -2.62, 0), acc, Mat.Neon)) end -- glowing butt cap
	-- head core (two stacked blocks give a faceted, chunky look)
	local hy = 2.45
	local head = part(m, V3(1.35, 0.95, 0.72), CF(0, hy, 0), col, headMat)
	part(m, V3(1.0, 0.3, 0.66), CF(0, hy + 0.58, 0), shade(col, 0.18), headMat) -- lighter top face
	part(m, V3(1.0, 0.25, 0.66), CF(0, hy - 0.55, 0), shade(col, -0.15), headMat) -- darker underside
	-- crescent blades: segments that bend down and get thinner, then a sharp point
	for side = -1, 1, 2 do
		local p0, thick, depth = V3(side * 0.6, hy + 0.05, 0), 0.7, 0.6
		local angs = {6, 18, 32, 48}
		for s, a in angs do
			local ang = math.rad(a)
			local len = ({0.42, 0.4, 0.38, 0.32})[s]
			local dir = V3(side * math.cos(ang), -math.sin(ang), 0)
			local cf = CF(p0 + dir * (len / 2)) * CFrame.Angles(0, 0, -ang * side)
			local last = s == #angs
			local seg = part(m, V3(len + 0.1, thick, depth), cf, col, headMat)
			-- light upper edge + darker lower edge = the faceted low-poly look
			rgbify(part(m, V3(len + 0.1, thick * 0.28, depth * 0.9), cf * CF(0, thick * 0.4, 0), mythic and acc or shade(col, 0.25), headMat))
			part(m, V3(len + 0.1, thick * 0.22, depth * 0.9), cf * CF(0, -thick * 0.42, 0), shade(col, -0.18), headMat)
			if last then seg.Name = "Tip"; rgbify(seg); if mythic then seg.Color = acc end end
			p0 += dir * len
			thick *= 0.72; depth *= 0.85
		end
		-- the point itself (a wedge)
		local w = Instance.new("WedgePart"); w.Size = V3(0.3, 0.3, 0.55); w.Color = shade(col, 0.1); w.Material = headMat
		w.CFrame = CF(p0 + V3(side * 0.08, -0.12, 0)) * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.Angles(math.rad(-50), 0, 0)
		w.Parent = m; rgbify(w); if mythic then w.Color = acc end
	end
	-- diamond socket + gem on both faces of the head
	local gemCol = ({wood = rgb(110, 110, 115), stone = rgb(80, 80, 88), iron = rgb(120, 200, 255), gold = rgb(230, 40, 60),
		diamond = rgb(215, 245, 255), mythril = acc, celestial = acc})[st] or acc
	local gemMat = (st == "wood" or st == "stone" or st == "iron") and Mat.SmoothPlastic or Mat.Neon
	for face = -1, 1, 2 do
		part(m, V3(0.66, 0.66, 0.08), CF(0, hy, face * 0.38) * CFrame.Angles(0, 0, math.rad(45)), shade(col, 0.35), headMat) -- light rim
		rgbify(part(m, V3(0.44, 0.44, 0.1), CF(0, hy, face * 0.4) * CFrame.Angles(0, 0, math.rad(45)), gemCol, gemMat)) -- gem
	end
	-- tier extras (kept small so every pickaxe keeps the same shape)
	if st == "gold" then light(head, rgb(255, 200, 90), 7, 0.6)
	elseif st == "diamond" then light(head, col, 9, 0.9)
	elseif mythic then light(head, acc, 11, 1.3); CS:AddTag(head, "RGBLight")
	elseif st == "celestial" then
		light(head, col, 12, 1.2)
		local e = Instance.new("ParticleEmitter"); e.Rate, e.Lifetime, e.Speed, e.LightEmission, e.Color = 14, NumberRange.new(1.2), NumberRange.new(1), 1, ColorSequence.new(acc)
		e.Size, e.Transparency = NumberSequence.new(0.25), NumberSequence.new(0, 1); e.Parent = head
	end
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CanCollide, p.Massless = false, true end end
	m:ScaleTo(scale or 0.8) -- 0.8 = the size in your hand / on your back
	return m
end

-- ================= ORE + FRAGMENT =================
-- Gem ores look like chunky faceted crystals (light, mid and dark faces), like Nihal's reference picture.
-- Metal ores stay as rock with metal nuggets. Rarer = glow + sparkles. Wet / Rusted / Acidic show on the model.
local VERTEX_UP = CFrame.Angles(math.rad(45), 0, math.rad(35.26)) -- turns a cube so a corner points up (gem point)

-- One faceted crystal standing on "base": a 6-sided body (3 crossed slabs, each a different shade) and a pointed top.
function M.Crystal(parent, base, w, h, color, glassy)
	local light, dark = color:Lerp(Color3.new(1, 1, 1), 0.32), color:Lerp(Color3.new(0, 0, 0), 0.3)
	local shades = {light, color, dark}
	local mat = glassy and Mat.Glass or Mat.SmoothPlastic
	local first
	for k = 0, 2 do
		local slab = part(parent, V3(w, h, w * 0.58), base * CF(0, h / 2, 0) * CFrame.Angles(0, math.rad(k * 60), 0), shades[k + 1], mat)
		slab.Reflectance = 0.08
		if glassy then slab.Transparency = 0.08 end
		first = first or slab
	end
	-- pointed top: a big gem point, then a smaller sharper one
	part(parent, V3(w * 0.82, w * 0.82, w * 0.82), base * CF(0, h + w * 0.02, 0) * CFrame.Angles(0, math.rad(15), 0) * VERTEX_UP, light, mat).Reflectance = 0.1
	part(parent, V3(w * 0.45, w * 0.45, w * 0.45), base * CF(0, h + w * 0.42, 0) * CFrame.Angles(0, math.rad(40), 0) * VERTEX_UP, light:Lerp(Color3.new(1, 1, 1), 0.2), mat)
	-- a bright edge highlight down the front
	local hl = part(parent, V3(w * 0.08, h * 0.85, w * 0.08), base * CF(w * 0.3, h * 0.5, -w * 0.18) * CFrame.Angles(0, math.rad(30), 0), Color3.new(1, 1, 1), Mat.Neon)
	hl.Transparency = 0.55
	return first
end

function M.Ore(oreName, kind, mutation, scale)
	local o = C.OreInfo[oreName]
	local col = o and o.Color or rgb(200, 200, 200)
	local mut = mutation and C.Mutations[mutation]
	local rusted = mutation == "Wet" and o and o.Metal
	local rIdx = o and C.RarityIndex[o.Rarity] or 1
	local metal = o and o.Metal
	if rusted then col = col:Lerp(rgb(150, 75, 40), 0.55) elseif mut then col = col:Lerp(mut.Color, mut.Glow and 0.45 or 0.25) end
	local glassy = rIdx == 2 or rIdx == 3
	local m = Instance.new("Model"); m.Name = "OreModel"
	local rng = Random.new(#oreName * 7 + (kind == "frag" and 3 or 0))

	if metal then
		-- rock chunk with metal nuggets (fragments are a single nugget)
		local rock = rgb(95, 90, 92):Lerp(col, 0.15)
		if kind == "frag" then
			local n = part(m, V3(0.55, 0.42, 0.48), CF() * CFrame.Angles(0.4, 0.9, 0.2), col, Mat.Metal); m.PrimaryPart = n
			part(m, V3(0.34, 0.3, 0.3), CF(0.22, 0.12, 0.1) * CFrame.Angles(0.8, 0.3, 0.5), col:Lerp(Color3.new(1, 1, 1), 0.15), Mat.Metal)
		else
			local base = part(m, V3(1.25, 0.8, 1.1), CF() * CFrame.Angles(0.15, 0.4, 0.1), rock, Mat.Rock); m.PrimaryPart = base
			part(m, V3(0.8, 0.6, 0.75), CF(-0.35, 0.15, 0.25) * CFrame.Angles(0.5, 1.1, 0.3), rock:Lerp(Color3.new(0, 0, 0), 0.15), Mat.Rock)
			for k = 1, 3 + math.min(rIdx, 4) do
				local a = k * 2.1
				part(m, V3(0.3, 0.24, 0.28), CF(math.cos(a) * 0.45, 0.32 + rng:NextNumber(0, 0.12), math.sin(a) * 0.4) * CFrame.Angles(rng:NextNumber(0, 1), a, rng:NextNumber(0, 1)), col, Mat.Metal)
			end
			for k = 1, 2 do part(m, V3(0.08, 0.7, 1.15), CF(-0.25 + k * 0.3, 0.02, 0) * CFrame.Angles(0, 0.4, 0.35 * k), col, Mat.Metal) end
		end
	elseif kind == "frag" then
		-- one faceted shard + a small chip
		local root = M.Crystal(m, CF(0, -0.45, 0) * CFrame.Angles(0.15, 0.3, -0.12), 0.38, 0.7, col, glassy); m.PrimaryPart = root
		M.Crystal(m, CF(0.28, -0.45, 0.1) * CFrame.Angles(0.2, 1.2, 0.5), 0.2, 0.3, col, glassy)
	else
		-- like Nihal's ore picture: a chunky rounded rock tinted by the ore, with faceted crystals of the ore poking out
		local rock = rgb(74, 68, 72):Lerp(col, 0.28)
		local base = part(m, V3(1.5, 0.55, 1.3), CF(0, -0.68, 0) * CFrame.Angles(0, 0.4, 0), rock, Mat.Slate); m.PrimaryPart = base
		part(m, V3(1.15, 0.5, 1.05), CF(0.05, -0.32, -0.02) * CFrame.Angles(0.12, 1.1, -0.08), rock:Lerp(Color3.new(1, 1, 1), 0.06), Mat.Slate)
		part(m, V3(0.75, 0.42, 0.7), CF(-0.05, -0.02, 0.04) * CFrame.Angles(-0.1, 0.3, 0.15), rock:Lerp(Color3.new(0, 0, 0), 0.08), Mat.Slate)
		for k = 1, 3 do -- lumps round the side so it reads as a mound, not a box
			local a = k * 2.1 + 0.4
			part(m, V3(0.55, 0.4, 0.5), CF(math.cos(a) * 0.55, -0.55, math.sin(a) * 0.5) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), a, rng:NextNumber(-0.4, 0.4)), rock:Lerp(Color3.new(0, 0, 0), 0.12), Mat.Slate)
		end
		-- crystals: one big one near the top, the rest smaller, all pointing outward
		local spots = {{0, 0.12, 0, 0.0, 0.34, 0.5}, {0.45, -0.35, 0.2, 0.55, 0.24, 0.36}, {-0.42, -0.3, 0.25, -0.5, 0.22, 0.32},
			{0.15, -0.38, -0.48, 0.5, 0.2, 0.3}, {-0.3, -0.1, -0.3, -0.4, 0.18, 0.26}, {0.3, -0.05, 0.3, 0.35, 0.16, 0.24}, {-0.55, -0.5, -0.2, -0.7, 0.14, 0.2}}
		local n = math.clamp(3 + rIdx, 4, #spots)
		for k = 1, n do
			local sp = spots[k]
			local tilt = CFrame.Angles(rng:NextNumber(-0.25, 0.25) + (sp[3] * 0.9), rng:NextNumber(0, 6.28), -sp[4] * 0.9)
			M.Crystal(m, CF(sp[1], sp[2], sp[3]) * tilt, sp[5], sp[6], col, glassy)
		end
		if rIdx >= 3 then light(base, o.Glow or col, 6, 0.9) end
	end
	if rIdx >= 4 then light(m.PrimaryPart, o.Glow or col, 7, 1.1) end
	if rIdx >= 5 then -- sparkles for Legendary / Mythical
		local e = Instance.new("ParticleEmitter"); e.Rate, e.Lifetime, e.Speed, e.LightEmission = 5, NumberRange.new(0.8, 1.4), NumberRange.new(0.3, 0.8), 1
		e.Color, e.Size, e.Transparency = ColorSequence.new(o.Glow or col), NumberSequence.new(0.18, 0), NumberSequence.new(0, 1); e.Parent = m.PrimaryPart
	end
	if mut and mut.Glow then -- Golden / Glowing / Starlit (from pickaxe abilities)
		light(m.PrimaryPart, mut.Color, 9, 1.4)
		local e = Instance.new("ParticleEmitter"); e.Rate, e.Lifetime, e.Speed, e.LightEmission = 7, NumberRange.new(0.6, 1.2), NumberRange.new(0.3, 0.7), 1
		e.Color, e.Size, e.Transparency = ColorSequence.new(mut.Color), NumberSequence.new(0.16, 0), NumberSequence.new(0, 1); e.Parent = m.PrimaryPart
		if mut.RGB then -- the colours cycle through the rainbow (HUD script)
			for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.Material = Mat.Neon; CS:AddTag(p, "RGB") end end
		end
	elseif mut then
		local mc = rusted and rgb(170, 90, 45) or mut.Color
		for k = 1, 5 do -- droplets / rust spots / acid drips
			local p = part(m, V3(0.14, rusted and 0.1 or 0.18, 0.14), CF(rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.5, 0.4), rng:NextNumber(-0.4, 0.4)), mc,
				rusted and Mat.CorrodedMetal or (mutation == "Acid" and Mat.Neon or Mat.Glass), (not rusted) and Enum.PartType.Ball or nil)
			if mutation == "Wet" and not rusted then p.Transparency = 0.25; p.Reflectance = 0.4 end
		end
		if mutation == "Acid" then
			local e = Instance.new("ParticleEmitter"); e.Rate, e.Lifetime, e.Speed = 4, NumberRange.new(0.6, 1), NumberRange.new(0.4, 0.8)
			e.Color, e.Size, e.LightEmission, e.Acceleration = ColorSequence.new(mut.Color), NumberSequence.new(0.12, 0.02), 0.8, V3(0, 1.5, 0); e.Parent = m.PrimaryPart
		end
	end
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CanCollide, p.Massless, p.CanQuery, p.CanTouch = false, true, false, false end end
	if scale and scale ~= 1 then m:ScaleTo(scale) end -- heavier ores look bigger
	return m
end

-- ================= ROCK NODE LOOK =================
-- Re-dresses an ore node (the big rock you mine) to match its ore. Server only.
-- Put an ore rock exactly on the ground under it: its bottom sits on the surface (not buried, not floating)
-- and it tilts with the slope. Everything attached to the rock (crystals, nuggets) moves with it.
-- includeList = the ground to look for (island ground parts, or terrain). Returns false if no ground was found.
function M.SeatNode(node, includeList, maxTilt)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = includeList
	params.IgnoreWater = true
	local p = node.Position
	local hit = workspace:Raycast(Vector3.new(p.X, p.Y + 120, p.Z), Vector3.new(0, -400, 0), params)
	if not hit then return false end
	local up = hit.Normal
	local limit = math.cos(math.rad(maxTilt or 35)) -- very steep spots: tilt only part of the way
	if up.Y < limit then up = up:Lerp(Vector3.yAxis, 0.5).Unit end
	local look = node.CFrame.LookVector
	local fwd = look - up * look:Dot(up)
	if fwd.Magnitude < 0.01 then fwd = Vector3.zAxis - up * up.Z end
	fwd = fwd.Unit
	local rightV = fwd:Cross(up)
	local sink = math.min(0.5, node.Size.Y * 0.1) -- a little into the ground so no gap shows under it
	local newCF = CFrame.fromMatrix(hit.Position + up * (node.Size.Y / 2 - sink), rightV, up)
	local old = node.CFrame
	for _, d in node:GetDescendants() do
		if d:IsA("BasePart") then d.CFrame = newCF * old:ToObjectSpace(d.CFrame) end
	end
	node.CFrame = newCF
	return true
end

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
	-- crystals (gems) or nuggets (metals): more and bigger the rarer the ore
	for _ = 1, 2 + rIdx do
		local h, ang = rng:NextNumber(1.2, 2.2) + rIdx * 0.35, rng:NextNumber(0, 6.28)
		local at = cf * CF(math.cos(ang) * s * 0.3, s * 0.3, math.sin(ang) * s * 0.3) * CFrame.Angles(rng:NextNumber(-.45, .45), rng:NextNumber(0, 6), rng:NextNumber(-.45, .45))
		if o.Metal then
			deco(V3(0.9, 0.7, 0.8) * (1 + rIdx * 0.1), CF(math.cos(ang) * s * 0.32, s * 0.38, math.sin(ang) * s * 0.32) * CFrame.Angles(rng:NextNumber(0, 1), ang, rng:NextNumber(0, 1)), col, Mat.Metal)
		else
			local before = {}
			for _, c in node:GetChildren() do before[c] = true end
			M.Crystal(node, at, 0.6 + rIdx * 0.08, h, col, rIdx == 2 or rIdx == 3)
			for _, c in node:GetChildren() do
				if not before[c] and c:IsA("BasePart") then
					c.Name = "Deco"; c.Anchored, c.CanCollide, c.CanQuery = true, false, false
					c:SetAttribute("T0", c.Transparency)
				end
			end
		end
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
-- The row boat look built from parts, copied from the Blender rowboat (same hull shape): overlapping wood planks,
-- pointed bow, flat stern board, floor boards, ribs, 2 benches, oars, a lantern and a little bell. No import needed.
local function rowBoatLook(m, cf)
	local look = Instance.new("Model"); look.Name = "BoatLook"; look.Parent = m
	local L, KEEL, D = 16.5, -0.6, 3.0
	local function hw(t) -- half width; t = 0 at the stern, 1 at the bow tip
		if t < 0.62 then return 3.2 - 0.35 * (1 - t / 0.62) ^ 2 end
		return 3.2 * math.cos((t - 0.62) / 0.38 * math.pi / 2) ^ 0.85
	end
	local function sheer(t) return KEEL + D + 0.55 * t ^ 2.2 end
	-- a point on the hull side: f = 0 at the top edge, 1 at the bottom
	local function P(t, f, side) local x = math.max(hw(t), 0.08) * (1 - 0.55 * f ^ 1.6); local y = sheer(t) - (sheer(t) - KEEL) * f
		return (cf * CFrame.new(side * x, y, L / 2 - t * L - 2.2)).Position end
	local function piece(name, size, pcf, color, mat)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = pcf; p.Color = color; p.Material = mat or Mat.WoodPlanks
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CanCollide, p.Massless = false, true; p.Parent = look; return p
	end
	-- a plank stretched across 4 corner points (a = t0 top, b = t1 top, c = t1 bottom, d = t0 bottom)
	local function plank(name, a, b, c, d, color, thick, mat)
		local center = (a + b + c + d) / 4
		local along = ((b + c) / 2 - (a + d) / 2)
		local up = ((a + b) / 2 - (c + d) / 2)
		if along.Magnitude < 0.05 or up.Magnitude < 0.05 then return end
		local nrm = along:Cross(up).Unit
		local upU = nrm:Cross(along).Unit
		return piece(name, Vector3.new(thick or 0.28, up.Magnitude + 0.12, along.Magnitude + 0.18), CFrame.fromMatrix(center, nrm, upU), color, mat)
	end
	local woods = {rgb(96, 62, 40), rgb(104, 68, 44), rgb(90, 58, 38), rgb(100, 66, 42), rgb(86, 55, 36)}
	local S, N = 5, 9
	for side = -1, 1, 2 do
		for st = 0, S - 1 do
			local f0, f1 = st / S, (st + 1) / S
			for i = 0, N - 1 do
				local t0, t1 = i / N, (i + 1) / N
				plank("Plank", P(t0, f0, side), P(t1, f0, side), P(t1, f1, side), P(t0, f1, side), woods[st + 1])
			end
		end
		-- gunwale rail along the top edge
		for i = 0, N - 1 do
			local t0, t1 = i / N, (i + 1) / N
			local a, b = P(t0, 0, side) + Vector3.new(0, 0.12, 0), P(t1, 0, side) + Vector3.new(0, 0.12, 0)
			local mid, dir = (a + b) / 2, (b - a)
			piece("Rail", Vector3.new(0.42, 0.26, dir.Magnitude + 0.2), CFrame.lookAt(mid, b), rgb(128, 88, 58), Mat.Wood)
		end
	end
	-- bottom boards between the two sides
	for i = 0, N - 1 do
		local t0, t1 = i / N, (i + 1) / N
		plank("Bottom", P(t0, 1, 1), P(t1, 1, 1), P(t1, 1, -1), P(t0, 1, -1), rgb(80, 52, 34), 0.3)
	end
	-- stern board (transom), one strip per plank row
	for st = 0, S - 1 do
		local f0, f1 = st / S, (st + 1) / S
		plank("Transom", P(0, f0, -1), P(0, f0, 1), P(0, f1, 1), P(0, f1, -1), woods[st + 1], 0.35)
	end
	-- floor boards inside (the floor you stand on)
	local floorY = 0.75
	for k = -2, 2 do
		local x = k * 0.95
		piece("FloorBoard", Vector3.new(0.85, 0.14, L * 0.62), cf * CFrame.new(x, floorY, L * 0.5 - L * 0.36 - 2.2), rgb(152, 110, 72), Mat.WoodPlanks)
	end
	-- ribs up the inside
	for _, t in {0.14, 0.28, 0.42, 0.56, 0.7} do
		for side = -1, 1, 2 do
			local a, b = P(t, 0.05, side), P(t, 0.8, side)
			local inward = (cf.RightVector * -side) * 0.25
			piece("Rib", Vector3.new(0.22, 0.22, (b - a).Magnitude), CFrame.lookAt((a + b) / 2 + inward, b + inward), rgb(78, 50, 33), Mat.Wood)
		end
	end
	-- benches
	local seatSpot
	for _, t in {0.08, 0.34, 0.62} do
		local y = sheer(t) - 0.95
		local w = hw(t) * 2 * 0.92
		local c = cf * CFrame.new(0, y, L / 2 - t * L - 2.2)
		piece("Bench", Vector3.new(w, 0.22, 1.2), c, rgb(138, 96, 60), Mat.Wood)
		piece("BenchPost", Vector3.new(0.3, math.max(y - floorY, 0.2), 0.3), c * CFrame.new(0, -(y - floorY) / 2, 0), rgb(110, 75, 48), Mat.Wood)
		if t == 0.34 then seatSpot = c.Position end
	end
	-- oars resting on the sides
	for side = -1, 1, 2 do
		local a, b = (cf * CFrame.new(side * 2.4, 2.0, 3.5)).Position, (cf * CFrame.new(side * 2.9, 2.4, -4.8)).Position
		piece("Oar", Vector3.new(0.18, 0.18, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), rgb(165, 125, 85), Mat.Wood)
		piece("OarBlade", Vector3.new(0.1, 0.6, 1.9), CFrame.lookAt(b, b + (b - a).Unit) * CFrame.new(0, 0, -0.9), rgb(165, 125, 85), Mat.Wood)
	end
	-- lantern on the right side near the front, like the reference
	local lt = 0.8
	local lb = cf * CFrame.new(hw(lt) * 0.78, sheer(lt) + 0.1, L / 2 - lt * L - 2.2)
	local iron, glassC = rgb(38, 36, 34), rgb(255, 225, 160)
	piece("LanternBase", Vector3.new(0.9, 0.16, 0.9), lb, iron, Mat.Metal)
	for _, o in {{-0.32, -0.32}, {0.32, -0.32}, {-0.32, 0.32}, {0.32, 0.32}} do piece("LanternBar", Vector3.new(0.08, 1.2, 0.08), lb * CFrame.new(o[1], 0.68, o[2]), iron, Mat.Metal) end
	local glass = piece("LanternGlass", Vector3.new(0.6, 1.05, 0.6), lb * CFrame.new(0, 0.66, 0), glassC, Mat.Glass); glass.Transparency = 0.35
	local flame = piece("LanternFlame", Vector3.new(0.25, 0.4, 0.25), lb * CFrame.new(0, 0.6, 0), rgb(255, 190, 90), Mat.Neon); light(flame, rgb(255, 200, 120), 22, 1.6)
	piece("LanternTop", Vector3.new(0.8, 0.16, 0.8), lb * CFrame.new(0, 1.3, 0), iron, Mat.Metal)
	local roof = Instance.new("WedgePart"); roof.Size = Vector3.new(0.75, 0.35, 0.4); roof.CFrame = lb * CFrame.new(0, 1.55, 0.2); roof.Color = iron; roof.Material = Mat.Metal
	roof.CanCollide, roof.Massless = false, true; roof.Parent = look
	local roof2 = roof:Clone(); roof2.CFrame = lb * CFrame.new(0, 1.55, -0.2) * CFrame.Angles(0, math.pi, 0); roof2.Parent = look
	piece("LanternRing", Vector3.new(0.12, 0.35, 0.35), lb * CFrame.new(0, 1.85, 0), iron, Mat.Metal).Shape = Enum.PartType.Cylinder
	-- a small brass bell on a post at the back left
	local bb = cf * CFrame.new(-hw(0.06) * 0.8, sheer(0.06), L / 2 - 0.06 * L - 2.2)
	piece("BellPost", Vector3.new(0.18, 1.6, 0.18), bb * CFrame.new(0, 0.8, 0), rgb(70, 46, 30), Mat.Wood)
	piece("BellArm", Vector3.new(0.6, 0.14, 0.14), bb * CFrame.new(0.25, 1.55, 0), rgb(70, 46, 30), Mat.Wood)
	local bell = piece("Bell", Vector3.new(0.5, 0.5, 0.5), bb * CFrame.new(0.5, 1.25, 0), rgb(205, 160, 60), Mat.Metal); bell.Shape = Enum.PartType.Ball
	return seatSpot
end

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
	-- Blender rowboat (models/RowBoat.fbx imported into Studio): replaces the look of the row boat.
	-- The old parts stay as invisible walls/floor so the physics and the seat work exactly the same.
	if style == "row" and game:GetService("RunService"):IsServer() then
		local SS = game:GetService("ServerStorage")
		local t = SS:FindFirstChild("RowBoat", true) or workspace:FindFirstChild("RowBoat")
		if t and t.Parent == workspace then t.Parent = SS end
		if t then
			local looks = {
				Hull = {rgb(92, 60, 40), Mat.WoodPlanks}, Gunwale = {rgb(120, 82, 55), Mat.Wood}, Floor = {rgb(150, 108, 70), Mat.WoodPlanks},
				Ribs = {rgb(80, 52, 34), Mat.Wood}, Benches = {rgb(135, 95, 60), Mat.Wood}, Oars = {rgb(160, 120, 80), Mat.Wood},
				LanternFrame = {rgb(40, 38, 36), Mat.Metal}, LanternGlass = {rgb(255, 225, 160), Mat.Glass}, LanternFlame = {rgb(255, 190, 90), Mat.Neon},
			}
			local vis = t:Clone(); vis.Name = "BoatLook"
			local bow, spot
			for _, d in vis:GetDescendants() do
				if d:IsA("BasePart") then
					local key = d.Name:match("^%a+") or d.Name
					local lk = looks[key]
					if d:FindFirstChildOfClass("SurfaceAppearance") then d:FindFirstChildOfClass("SurfaceAppearance"):Destroy() end
					if lk then d.Color, d.Material = lk[1], lk[2] end
					if key == "LanternGlass" then d.Transparency = 0.35 end
					if key == "LanternFlame" then light(d, rgb(255, 200, 120), 22, 1.6) end
					if key == "Bow" then bow = d; d.Transparency = 1 elseif key == "SeatSpot" then spot = d; d.Transparency = 1 end
					d.CanCollide, d.Massless, d.Anchored = false, true, true
				end
			end
			-- hide the old look but keep the invisible hull, sides, seat and motor for physics
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					if p.Material == Mat.Neon or (p.Size.Z == 6 and p.Size.X == 0.25) then p:Destroy() else p.Transparency = 1 end
				elseif p:IsA("PointLight") then p:Destroy() end
			end
			vis.Parent = m
			-- turn it so the bow points forward (the boat drives toward -Z of the hull), scale to the hull length
			local _, size = vis:GetBoundingBox()
			local len = math.max(size.X, size.Z)
			if len > 0 then vis:ScaleTo(vis:GetScale() * (L + W * 0.55) / len) end
			if bow then
				local c = vis:GetBoundingBox().Position
				local dir = Vector3.new(bow.Position.X - c.X, 0, bow.Position.Z - c.Z)
				if dir.Magnitude > 0.01 then
					local want = (cf.LookVector * Vector3.new(1, 0, 1)).Unit
					local ang = math.atan2(dir.X, dir.Z) - math.atan2(want.X, want.Z)
					vis:PivotTo(CFrame.new(c) * CFrame.Angles(0, -ang, 0) * CFrame.new(c):Inverse() * vis:GetPivot())
				end
			end
			local bcf, bsz = vis:GetBoundingBox()
			local target = (cf * CFrame.new(0, 0, -W * 0.3)).Position - Vector3.new(0, 1.0, 0) -- keel a bit under the water
			vis:PivotTo(vis:GetPivot() + (target - (bcf.Position - Vector3.new(0, bsz.Y / 2, 0))))
			if spot then -- move the driver seat onto the middle bench
				local seat = m:FindFirstChild("Seat")
				if seat then seat.CFrame = CFrame.new(spot.Position + Vector3.new(0, 0.3, 0)) * cf.Rotation end
			end
			for _, d in vis:GetDescendants() do if d:IsA("BasePart") then d.Anchored = false end end
		end
	end
	if style == "row" and not m:FindFirstChild("BoatLook") then
		-- no imported mesh: use the part-built copy of the Blender rowboat. Old look becomes invisible walls/floor.
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				if p.Material == Mat.Neon or (p.Size.Z == 6 and p.Size.X == 0.25) then p:Destroy() else p.Transparency = 1 end
			elseif p:IsA("PointLight") then p:Destroy() end
		end
		local spot = rowBoatLook(m, cf)
		local seat = m:FindFirstChild("Seat")
		if seat and spot then seat.Size = Vector3.new(2.4, 0.2, 1.2); seat.CFrame = CFrame.new(spot + Vector3.new(0, 0.22, 0)) * cf.Rotation end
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
