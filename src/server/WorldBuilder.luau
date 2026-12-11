-- ModuleScript (ServerScriptService.Server.WorldBuilder)
-- Builds the ocean, the islands, landmarks, rock nodes, merchants, docks and lighting.
-- The islands are made of normal parts (low-poly triangles), NOT Roblox terrain. Only the sea is terrain water.
--
-- BUILD IT INTO YOUR PLACE (so you can see and edit everything in Studio):
--   1. Rojo connected, NOT playing. View tab -> Command Bar.
--   2. Paste this and press Enter:   require(game.ServerScriptService.Server.WorldBuilder).Build()
--   3. Wait until Output says "World built". Then File -> Save (or Publish).
-- After that the game uses YOUR saved world and never rebuilds it. Edit it freely.
-- Running Build() again throws away the world and makes a fresh one.
local RS, CS, Lighting = game:GetService("ReplicatedStorage"), game:GetService("CollectionService"), game:GetService("Lighting")
local Shared = RS:WaitForChild("Shared")
local C = require(Shared:WaitForChild("MiningConfig"))
local Models = require(Shared:WaitForChild("Models"))
local rng = Random.new(1337)
local Mat = Enum.Material
local rgb, V3, CF = C.rgb, Vector3.new, CFrame.new
local RunService = game:GetService("RunService")
local M = {}

function M.Build()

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
	local function label(part, text, offset, color, look)
		local sc = look and look.FontScale or 1
		local b = Instance.new("BillboardGui"); b.Size = UDim2.fromOffset(240 * sc, 44 * sc); b.StudsOffset = V3(0, offset or 4, 0); b.AlwaysOnTop = true; b.MaxDistance = 140; b.Parent = part
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Text = text; t.TextScaled = true
		t.Font = look and look.Font or Enum.Font.GothamBold; t.TextColor3 = color or Color3.new(1, 1, 1); t.TextStrokeTransparency = 0.4; t.Parent = b
		return b
	end
	local function prompt(part, action, object, hold)
		local pp = Instance.new("ProximityPrompt"); pp.ActionText, pp.ObjectText, pp.HoldDuration, pp.MaxActivationDistance = action, object, hold or 0, 14
		pp.RequiresLineOfSight = false; pp.Parent = part
		return pp
	end
	local function cyl(parent, name, diam, h, pos, color, mat)
		local p = P(name, V3(h, diam, diam), CF(pos) * CFrame.Angles(0, 0, math.pi / 2), color, mat, parent)
		p.Shape = Enum.PartType.Cylinder -- round (lighthouse, ponds, lava pools, discs)
		return p
	end

	-- ===== Lighting (golden-hour look; EnvironmentServer moves the clock) =====
	Lighting.Brightness, Lighting.OutdoorAmbient = 2, rgb(120, 110, 140)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere", Lighting)
	atm.Density, atm.Color, atm.Decay, atm.Haze = 0.3, rgb(255, 200, 170), rgb(255, 150, 120), 1.2
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect", Lighting); bloom.Intensity, bloom.Size, bloom.Threshold = 0.4, 30, 1.2
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect", Lighting); cc.Saturation, cc.Contrast = 0.15, 0.05
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect", Lighting); rays.Intensity, rays.Spread = 0.15, 0.8

	-- ===== Ocean (filled FIRST, so the islands are carved on top of it) =====
	local T = workspace.Terrain
	T:Clear() -- start from an empty ocean
	T.WaterColor, T.WaterTransparency, T.WaterWaveSize, T.WaterWaveSpeed, T.WaterReflectance = rgb(40, 120, 170), 0.7, 0.3, 8, 0.4
	if not T:FindFirstChildOfClass("Clouds") then local cl = Instance.new("Clouds", T); cl.Cover, cl.Density = 0.55, 0.6 end
	for mat, col in C.TerrainColors do pcall(function() T:SetMaterialColor(mat, col) end) end
	for x = -2, 1 do for z = -2, 1 do -- sea floor (parts max out at 2048 studs)
		P("SeaFloor", V3(2048, 2, 2048), CF(x * 2048 + 1024, -17, z * 2048 + 1024), rgb(200, 185, 140), Mat.Sand)
	end end
	for x = -4, 3 do for z = -4, 3 do
		T:FillBlock(CF(x * 1000 + 500, -5, z * 1000 + 500), V3(1000, 10, 1000), Mat.Water)
	end end
	task.wait()

	-- ===== Ground height: each island has a height function; everything is placed on it =====
	local curHeight = function() return nil end
	local function groundY(x, z) return curHeight(x, z) end
	local function onGround(p) return V3(p.X, groundY(p.X, p.Z) or 4, p.Z) end

	-- ===== Low-poly building blocks =====
	-- A triangle made of two WedgeParts. "inside" is a point the triangle faces away from (its solid side).
	local nParts = 0
	local function wedge(parent, color, mat)
		local w = Instance.new("WedgePart"); w.Anchored = true; w.Color = color; w.Material = mat
		w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		w.Parent = parent
		nParts += 1; if nParts % 400 == 0 then task.wait() end
		return w
	end
	local function tri(parent, a, b, c, color, mat, thick, inside)
		thick = thick or 1
		local n = (b - a):Cross(c - a); if n.Magnitude < 1e-3 then return end
		n = n.Unit
		local mid = (a + b + c) / 3
		inside = inside or (mid - V3(0, 10, 0))
		if n:Dot(mid - inside) < 0 then n = -n end
		local ab, ac, bc = b - a, c - a, c - b
		local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
		if abd > acd and abd > bcd then c, a = a, c
		elseif acd > bcd and acd > abd then a, b = b, a end
		ab, ac, bc = b - a, c - a, c - b
		local right = ac:Cross(ab).Unit
		local up = bc:Cross(right).Unit
		local back = bc.Unit
		local height = math.abs(ab:Dot(up))
		local shift = -n * (thick / 2) -- so the outside face sits exactly on the triangle
		local d1, d2 = math.abs(ab:Dot(back)), math.abs(ac:Dot(back))
		if height > 0.05 and d1 > 0.05 then
			local w1 = wedge(parent, color, mat); w1.Size = V3(thick, height, d1); w1.CFrame = CFrame.fromMatrix((a + b) / 2 + shift, right, up, back)
		end
		if height > 0.05 and d2 > 0.05 then
			local w2 = wedge(parent, color, mat); w2.Size = V3(thick, height, d2); w2.CFrame = CFrame.fromMatrix((a + c) / 2 + shift, -right, up, -back)
		end
	end
	local function shade(c, k) return c:Lerp(k > 0 and Color3.new(1, 1, 1) or Color3.new(0, 0, 0), math.abs(k)) end
	local function jitterCol(c, amt) return shade(c, rng:NextNumber(-amt, amt)) end
	-- a cone (sides = how many faces), base centre -> tip
	local function cone(parent, base, radius, h, sides, color, mat, rot)
		local tip = base + V3(0, h, 0)
		rot = rot or rng:NextNumber(0, 6.28)
		local ring = {}
		for k = 1, sides do local a = rot + k / sides * math.pi * 2; ring[k] = base + V3(math.cos(a) * radius, 0, math.sin(a) * radius) end
		for k = 1, sides do tri(parent, tip, ring[k], ring[k % sides + 1], jitterCol(color, 0.05), mat, 0.4, base + V3(0, h * 0.3, 0)) end
		return ring
	end
	-- a faceted low-poly rock sitting on the ground (cap = colour of the top, e.g. snow)
	-- ===== Blender models (IslandModels.fbx, imported into Studio) =====
	-- If a Model called "IslandModels" is in ServerStorage (or Workspace), trees, rocks and the volcano use those
	-- smooth meshes. If it isn't there, the old part-built versions are used instead.
	local SS = game:GetService("ServerStorage")
	local pack = SS:FindFirstChild("IslandModels") or workspace:FindFirstChild("IslandModels")
	if pack and pack.Parent == workspace then pack.Parent = SS end -- keep the originals out of the map
	local palette = {
		Stem = {rgb(232, 222, 200)}, Ring = {rgb(225, 214, 190)}, Gills = {rgb(214, 200, 178)}, Spots = {rgb(255, 255, 255)},
		Cap = {rgb(220, 40, 40)}, Trunk = {rgb(110, 80, 55), Mat.Wood}, Leaves = {rgb(48, 112, 72)}, Snow = {rgb(242, 247, 252), Mat.Snow},
		Rock = {rgb(120, 122, 128), Mat.Slate}, Lava = {rgb(255, 110, 25), Mat.Neon}, LavaPool = {rgb(255, 120, 30), Mat.Neon},
		Coconuts = {rgb(90, 62, 40)},
	}
	local noCollide = {Leaves = true, Snow = true, Spots = true, Lava = true, LavaPool = true, Coconuts = true, Gills = true}
	-- clone a model from the pack, colour it, scale it to "height" and stand it on "base". over = {Cap = colour, Rock = {colour, material}, ...}
	local function placeMesh(name, parent, base, height, over)
		local t = pack and pack:FindFirstChild(name, true)
		if not t then return nil end
		local m = t:Clone()
		if m:IsA("BasePart") then local w = Instance.new("Model"); w.Name = name; m.Parent = w; m = w end
		m.Name = name
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				local key = d.Name:match("^%a+") or d.Name
				local pal = palette[key]
				local o = over and over[key]
				if o then pal = typeof(o) == "Color3" and {o, pal and pal[2]} or o end
				if pal then d.Color = pal[1]; if pal[2] then d.Material = pal[2] end end
				if d:FindFirstChildOfClass("SurfaceAppearance") then d:FindFirstChildOfClass("SurfaceAppearance"):Destroy() end
				d.Anchored = true
				d.CanCollide = not noCollide[key]
				pcall(function() d.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition end)
			end
		end
		m.Parent = parent
		local _, size = m:GetBoundingBox()
		if size.Y > 0 then m:ScaleTo(m:GetScale() * height / size.Y) end
		m:PivotTo(CFrame.new(m:GetPivot().Position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
		local cf, sz = m:GetBoundingBox()
		local bottom = cf.Position - V3(0, sz.Y / 2, 0)
		m:PivotTo(m:GetPivot() + (base - V3(0, height * 0.03, 0) - bottom))
		return m
	end

	local function lowRock(parent, base, s, color, mat, cap)
		local mm = placeMesh((cap and "SnowRock" or "Rock") .. rng:NextInteger(1, 3), parent, base, s * 0.7, {Rock = {color, mat}})
		if mm then return mm end
		local m = Instance.new("Model"); m.Name = "Rock"; m.Parent = parent
		local k = rng:NextInteger(6, 8)
		local rot = rng:NextNumber(0, 6.28)
		local h = s * rng:NextNumber(0.55, 0.9)
		local stretch = rng:NextNumber(0.8, 1.3)
		local top = base + V3(rng:NextNumber(-0.12, 0.12) * s, h, rng:NextNumber(-0.12, 0.12) * s)
		local up, low = {}, {}
		for j = 1, k do
			local a = rot + j / k * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
			local r1, r2 = s * 0.5 * rng:NextNumber(0.5, 0.72), s * 0.5 * rng:NextNumber(0.85, 1.1)
			local ux, uz = math.cos(a) * r1 * stretch, math.sin(a) * r1
			local lx, lz = math.cos(a) * r2 * stretch, math.sin(a) * r2
			up[j] = base + V3(ux, h * rng:NextNumber(0.6, 0.78), uz)
			low[j] = V3(base.X + lx, (groundY(base.X + lx, base.Z + lz) or base.Y) - 0.8, base.Z + lz)
		end
		local inside = base + V3(0, h * 0.35, 0)
		for j = 1, k do
			local j2 = j % k + 1
			tri(m, top, up[j], up[j2], cap or jitterCol(shade(color, 0.08), 0.05), cap and Mat.Snow or mat, 0.6, inside)
			tri(m, up[j], low[j], low[j2], jitterCol(color, 0.06), mat, 0.6, inside)
			tri(m, up[j], low[j2], up[j2], jitterCol(color, 0.06), mat, 0.6, inside)
		end
		return m
	end
	-- a floating rock (pointy top and bottom)
	local function floatRock(parent, c, s, color, mat)
		local m = Instance.new("Model"); m.Name = "FloatingRock"; m.Parent = parent
		local k = rng:NextInteger(5, 7)
		local top, bot = c + V3(0, s * 0.45, 0), c - V3(0, s * rng:NextNumber(0.7, 1.1), 0)
		local ring = {}
		for j = 1, k do local a = j / k * math.pi * 2 + rng:NextNumber(-0.2, 0.2); local r = s * 0.5 * rng:NextNumber(0.8, 1.1); ring[j] = c + V3(math.cos(a) * r, rng:NextNumber(-1, 1), math.sin(a) * r) end
		for j = 1, k do
			local j2 = j % k + 1
			tri(m, top, ring[j], ring[j2], jitterCol(shade(color, 0.1), 0.05), mat, 0.6, c)
			tri(m, bot, ring[j], ring[j2], jitterCol(color, 0.06), mat, 0.6, c)
		end
		return m
	end
	-- a flat patch with an uneven outline that follows the ground (grass patches like the reference)
	local function patch(parent, center, s, color, mat)
		local k = rng:NextInteger(6, 9)
		local cy = (groundY(center.X, center.Z) or center.Y) + 0.35
		local c = V3(center.X, cy, center.Z)
		local ring = {}
		for j = 1, k do
			local a = j / k * math.pi * 2 + rng:NextNumber(-0.25, 0.25); local r = s * rng:NextNumber(0.6, 1)
			local x, z = center.X + math.cos(a) * r, center.Z + math.sin(a) * r
			ring[j] = V3(x, (groundY(x, z) or cy) + 0.35, z)
		end
		for j = 1, k do tri(parent, c, ring[j], ring[j % k + 1], color, mat, 0.5) end
	end
	-- a low-poly mountain/volcano: rings of points going up, returns the rings
	local function mountain(parent, at, rings, sides, colorAt, mat, inside)
		local pts = {}
		local rot = rng:NextNumber(0, 6.28)
		for ri, rg in rings do
			pts[ri] = {}
			for k = 1, sides do
				local a = rot + k / sides * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
				local r = rg.r * rng:NextNumber(1 - (rg.jit or 0.12), 1 + (rg.jit or 0.12))
				pts[ri][k] = at + V3(math.cos(a) * r, rg.y + rng:NextNumber(-1, 1) * (rg.yj or 2), math.sin(a) * r)
			end
		end
		for ri = 1, #rings - 1 do
			for k = 1, sides do
				local k2 = k % sides + 1
				local a, b, c, d = pts[ri][k], pts[ri][k2], pts[ri + 1][k2], pts[ri + 1][k]
				tri(parent, a, b, c, colorAt(ri, (a.Y + b.Y + c.Y) / 3), mat, 1.5, inside)
				tri(parent, a, c, d, colorAt(ri, (a.Y + c.Y + d.Y) / 3), mat, 1.5, inside)
			end
		end
		return pts
	end

	-- ===== Scenery pieces =====
	local function palm(parent, base, h)
		if placeMesh("PalmTree", parent, base, h * 1.25) then return end
		local a, lean = rng:NextNumber(0, 6.28), rng:NextNumber(0.08, 0.25)
		local top = base + V3(math.cos(a) * h * lean, h, math.sin(a) * h * lean)
		local len = (top - base).Magnitude
		D("Trunk", V3(len, 1.3, 1.3), CFrame.lookAt((base + top) / 2, top) * CFrame.Angles(0, math.rad(90), 0), rgb(120, 90, 60), Mat.Wood, parent)
		for k = 1, 7 do
			D("Frond", V3(2.4, 0.2, 8.5), CF(top) * CFrame.Angles(0, k * math.pi * 2 / 7, 0) * CFrame.Angles(math.rad(-28), 0, 0) * CF(0, 0, -4.2),
				rgb(70, 140, 60):Lerp(rgb(110, 170, 70), rng:NextNumber()), Mat.Grass, parent)
		end
	end
	local function oak(parent, base, h)
		D("Trunk", V3(1.6, h, 1.6), CF(base + V3(0, h / 2, 0)), rgb(100, 72, 48), Mat.Wood, parent)
		for k = 1, 5 do
			local s = rng:NextNumber(7, 11)
			local b = D("Leaves", V3(s, s * 0.8, s), CF(base + V3(rng:NextNumber(-3, 3), h + rng:NextNumber(-1, 3), rng:NextNumber(-3, 3))), rgb(70, 130, 55):Lerp(rgb(110, 165, 70), rng:NextNumber()), Mat.Grass, parent)
			b.Shape = Enum.PartType.Ball
		end
	end
	local function pine(parent, base, h) -- smooth low-poly snowy pine, like Nihal's Frostpeak picture
		if placeMesh("SnowPine", parent, base, h * rng:NextNumber(1.3, 1.8), {Leaves = rgb(48, 112, 72):Lerp(rgb(70, 140, 80), rng:NextNumber())}) then return end
		D("Trunk", V3(h * 0.4, 1.1, 1.1), CF(base + V3(0, h * 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2), rgb(95, 68, 48), Mat.Wood, parent).Shape = Enum.PartType.Cylinder
		local green, snow = rgb(48, 112, 72):Lerp(rgb(70, 140, 80), rng:NextNumber()), rgb(242, 247, 252)
		local tiers = rng:NextInteger(3, 4)
		local rot = rng:NextNumber(0, 6.28)
		for k = 0, tiers - 1 do
			local f = 1 - k / (tiers + 0.6)
			local y = h * 0.22 + k * h * 0.2
			local r, th = h * 0.36 * f, h * 0.34
			cone(parent, base + V3(0, y, 0), r, th * 0.9, 6, green, Mat.SmoothPlastic, rot + k * 0.4)            -- green rim
			cone(parent, base + V3(0, y + 0.5, 0), r * 0.9, th * 0.92, 6, snow, Mat.SmoothPlastic, rot + k * 0.4) -- snow on top
		end
	end
	local function deadTree(parent, base, h)
		D("Trunk", V3(1.3, h, 1.3), CF(base + V3(0, h / 2, 0)) * CFrame.Angles(rng:NextNumber(-0.1, 0.1), 0, rng:NextNumber(-0.1, 0.1)), rgb(35, 30, 30), Mat.Wood, parent)
		for k = 1, 3 do
			D("Branch", V3(0.6, h * 0.45, 0.6), CF(base + V3(0, h * (0.5 + k * 0.12), 0)) * CFrame.Angles(0, k * 2.1, math.rad(45)) * CF(0, h * 0.2, 0), rgb(35, 30, 30), Mat.Wood, parent)
		end
		local e = D("Ember", V3(0.5, 0.5, 0.5), CF(base + V3(0, h, 0)), rgb(255, 120, 40), Mat.Neon, parent); e.Transparency = 1
		local f = Instance.new("Fire", e); f.Size, f.Heat = 2, 3
	end
	local function spire(parent, base, color)
		for k = 1, 3 do
			local h = rng:NextNumber(6, 13)
			local s = D("Spire", V3(1.3, h, 1.3), CF(base + V3(rng:NextNumber(-2, 2), h / 2 - 1, rng:NextNumber(-2, 2))) * CFrame.Angles(rng:NextNumber(-.3, .3), rng:NextNumber(0, 6), rng:NextNumber(-.3, .3)), color, Mat.Glass, parent)
			s.Transparency = 0.15; if k == 1 then glow(s, color, 14, 1) end
		end
	end
	local function mushroom(parent, base, h) -- like Nihal's picture: spotted dome cap, pale stem with a ring
		local capCol = ({rgb(220, 40, 40), rgb(60, 120, 235), rgb(150, 70, 220), rgb(70, 190, 80), rgb(245, 205, 40)})[rng:NextInteger(1, 5)]
		if placeMesh("MushroomTree", parent, base, h * rng:NextNumber(1.2, 1.7), {Cap = capCol}) then return end
		local stem = rgb(232, 222, 200)
		D("Stem", V3(h * 0.55, 2.2, 2.2), CF(base + V3(0, h * 0.27, 0)) * CFrame.Angles(0, 0, math.pi / 2), stem, Mat.SmoothPlastic, parent).Shape = Enum.PartType.Cylinder
		D("Stem", V3(h * 0.5, 1.7, 1.7), CF(base + V3(0, h * 0.7, 0)) * CFrame.Angles(0, 0, math.pi / 2), stem, Mat.SmoothPlastic, parent).Shape = Enum.PartType.Cylinder
		D("Ring", V3(0.35, 3.6, 3.6), CF(base + V3(0, h * 0.62, 0)) * CFrame.Angles(0, 0, math.pi / 2), shade(stem, -0.05), Mat.SmoothPlastic, parent).Shape = Enum.PartType.Cylinder
		-- dome cap: top point, a middle ring and a wide rim
		local cy, R, k = h * 0.95, h * 0.55, 9
		local top = base + V3(0, cy + h * 0.42, 0)
		local mid, rim = {}, {}
		for j = 1, k do
			local a = j / k * math.pi * 2
			mid[j] = base + V3(math.cos(a) * R * 0.72, cy + h * 0.3, math.sin(a) * R * 0.72)
			rim[j] = base + V3(math.cos(a) * R, cy, math.sin(a) * R)
		end
		local inside = base + V3(0, cy + h * 0.05, 0)
		for j = 1, k do
			local j2 = j % k + 1
			tri(parent, top, mid[j], mid[j2], capCol, Mat.SmoothPlastic, 0.4, inside)
			tri(parent, mid[j], rim[j], rim[j2], shade(capCol, -0.08), Mat.SmoothPlastic, 0.4, inside)
			tri(parent, mid[j], rim[j2], mid[j2], shade(capCol, -0.08), Mat.SmoothPlastic, 0.4, inside)
		end
		D("Gills", V3(0.4, R * 1.95, R * 1.95), CF(base + V3(0, cy - 0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2), stem, Mat.SmoothPlastic, parent).Shape = Enum.PartType.Cylinder
		-- white spots on the cap
		for _ = 1, 7 do
			local a, up = rng:NextNumber(0, 6.28), rng:NextNumber(0.15, 0.85)
			local p = top:Lerp(base + V3(math.cos(a) * R * 0.9, cy + 0.3, math.sin(a) * R * 0.9), up)
			local sp = D("Spot", V3(0.3, rng:NextNumber(1, 1.8), 0), CFrame.lookAt(p, p + (p - inside).Unit) * CFrame.Angles(0, math.pi / 2, 0), rgb(255, 255, 255), Mat.SmoothPlastic, parent)
			sp.Size = V3(0.3, sp.Size.Y, sp.Size.Y); sp.Shape = Enum.PartType.Cylinder
		end
	end
	local function campfire(parent, pos)
		for k = 1, 5 do D("Log", V3(2.6, 0.5, 0.5), CF(pos) * CFrame.Angles(0, k * 1.25, 0.2), rgb(90, 60, 40), Mat.Wood, parent) end
		local f = D("Fire", V3(0.5, 0.5, 0.5), CF(pos + V3(0, 0.6, 0)), rgb(255, 140, 40), Mat.Neon, parent); f.Transparency = 1
		Instance.new("Fire", f).Size = 4; glow(f, rgb(255, 150, 60), 18, 1.5)
	end
	local function flowers(parent, pos)
		for k = 1, 6 do
			local c = ({rgb(255, 120, 150), rgb(255, 230, 90), rgb(255, 255, 255), rgb(170, 120, 255)})[rng:NextInteger(1, 4)]
			D("Flower", V3(0.8, 0.8, 0.8), CF(pos + V3(rng:NextNumber(-4, 4), 0.6, rng:NextNumber(-4, 4))), c, Mat.SmoothPlastic, parent).Shape = Enum.PartType.Ball
		end
	end
	local function coral(parent, pos)
		local c = ({rgb(255, 110, 140), rgb(255, 160, 90), rgb(190, 110, 255), rgb(90, 220, 220)})[rng:NextInteger(1, 4)]
		for k = 1, 4 do
			D("Coral", V3(0.9, rng:NextNumber(3, 6), 0.9), CF(pos + V3(rng:NextNumber(-1.5, 1.5), 1.8, rng:NextNumber(-1.5, 1.5))) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), 0, rng:NextNumber(-0.5, 0.5)), c, Mat.SmoothPlastic, parent)
		end
	end
	local function iceSpike(parent, pos)
		for k = 1, 3 do
			local h = rng:NextNumber(5, 12)
			local s = D("IceSpike", V3(1.6, h, 1.6), CF(pos + V3(rng:NextNumber(-2, 2), h / 2 - 1, rng:NextNumber(-2, 2))) * CFrame.Angles(rng:NextNumber(-.3, .3), rng:NextNumber(0, 6), rng:NextNumber(-.3, .3)), rgb(180, 230, 255), Mat.Ice, parent)
			s.Transparency = 0.2
		end
	end
	local function voidCrack(parent, pos)
		local c = D("VoidCrack", V3(rng:NextNumber(10, 24), 0.3, 0.8), CF(pos + V3(0, 0.1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rgb(200, 120, 255), Mat.Neon, parent)
		glow(c, rgb(200, 120, 255), 10, 0.6)
	end
	local function runeCircle(parent, pos)
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2
			D("Rune", V3(3.2, 0.2, 0.6), CF(pos + V3(math.cos(a) * 6, 0.15, math.sin(a) * 6)) * CFrame.Angles(0, -a, 0), rgb(150, 220, 255), Mat.Neon, parent)
		end
		local orb = D("FloatingOrb", V3(2, 2, 2), CF(pos + V3(0, 5, 0)), rgb(200, 160, 255), Mat.Neon, parent); orb.Shape = Enum.PartType.Ball; glow(orb, rgb(200, 160, 255), 18, 1)
	end

	-- ===== Landmarks (at = ground position under the landmark) =====
	local landmarks = {}
	landmarks[1] = function(f, at) -- lighthouse on a pile of big rocks
		for k = 1, 5 do
			local a = k / 5 * math.pi * 2
			lowRock(f, at + V3(math.cos(a) * 14, 0, math.sin(a) * 14), rng:NextNumber(14, 22), rgb(128, 124, 118), Mat.Slate)
		end
		-- round striped tower that gets thinner, a balcony, a glass lamp room and a red roof
		local b = at + V3(0, 1, 0)
		local lh = Instance.new("Model"); lh.Name = "Lighthouse"; lh.Parent = f
		cyl(lh, "Base", 20, 3, b + V3(0, 1.5, 0), rgb(120, 116, 110), Mat.Cobblestone)
		for k = 0, 5 do cyl(lh, "Stripe", 15 - k * 1.1, 7.2, b + V3(0, 6.6 + k * 7, 0), k % 2 == 0 and rgb(245, 245, 245) or rgb(205, 45, 45), Mat.SmoothPlastic) end
		local top = b + V3(0, 6.6 + 5 * 7 + 3.6, 0)
		cyl(lh, "Balcony", 14, 1, top + V3(0, 0.5, 0), rgb(60, 60, 66), Mat.Metal)
		for k = 0, 11 do local a = k / 12 * math.pi * 2; P("Rail", V3(0.4, 2.6, 0.4), CF(top + V3(math.cos(a) * 6.6, 2.3, math.sin(a) * 6.6)), rgb(60, 60, 66), Mat.Metal, lh) end
		cyl(lh, "RailTop", 13.6, 0.4, top + V3(0, 3.6, 0), rgb(60, 60, 66), Mat.Metal).Transparency = 0
		local glass = cyl(lh, "LampRoom", 8, 6, top + V3(0, 4, 0), rgb(200, 235, 255), Mat.Glass); glass.Transparency = 0.5
		local lamp = P("Lamp", V3(3.5, 3.5, 3.5), CF(top + V3(0, 4, 0)), rgb(255, 235, 160), Mat.Neon, lh); lamp.Shape = Enum.PartType.Ball; glow(lamp, rgb(255, 230, 150), 70, 3)
		cone(lh, top + V3(0, 7, 0), 5.2, 5, 10, rgb(200, 40, 40), Mat.SmoothPlastic, 0)
		local ball = P("Tip", V3(1.2, 1.2, 1.2), CF(top + V3(0, 12.4, 0)), rgb(60, 60, 66), Mat.Metal, lh); ball.Shape = Enum.PartType.Ball
	end
	landmarks[2] = function(f, at) -- giant clam in a lagoon, coral arches
		local water = cyl(f, "Lagoon", 90, 1, at + V3(0, 0.6, 0), rgb(70, 190, 210), Mat.Glass); water.Transparency = 0.35; water.CanCollide = false
		cyl(f, "LagoonSand", 98, 0.6, at + V3(0, 0.2, 0), rgb(242, 224, 178), Mat.Sand)
		P("Clam", V3(30, 8, 26), CF(at + V3(0, 1, 0)), rgb(235, 200, 215), Mat.SmoothPlastic, f)
		P("ClamTop", V3(30, 3, 26), CF(at + V3(0, 10, 8)) * CFrame.Angles(math.rad(-40), 0, 0), rgb(235, 200, 215), Mat.SmoothPlastic, f)
		local pearl = P("Pearl", V3(8, 8, 8), CF(at + V3(0, 8, 0)), rgb(255, 250, 255), Mat.Glass, f); pearl.Shape = Enum.PartType.Ball; glow(pearl, rgb(200, 255, 255), 30, 2)
		for k = 1, 4 do
			local c = onGround(at + V3(math.cos(k * 1.6) * 70, 0, math.sin(k * 1.6) * 70))
			for s = -1, 1, 2 do P("Coral", V3(3, 22, 3), CF(c + V3(s * 7, 10, 0)) * CFrame.Angles(0, 0, s * 0.25), rgb(255, 110, 140):Lerp(rgb(255, 170, 90), k / 4), Mat.SmoothPlastic, f) end
			P("Coral", V3(20, 3, 3), CF(c + V3(0, 21, 0)), rgb(255, 120, 150), Mat.SmoothPlastic, f)
		end
	end
	landmarks[3] = function(f, at) -- low-poly snowy mountain + frozen lake
		local rock, snow = rgb(110, 116, 128), rgb(240, 246, 252)
		mountain(f, at, {
			{r = 105, y = -4, jit = 0.18}, {r = 80, y = 30, jit = 0.2, yj = 6}, {r = 50, y = 62, jit = 0.22, yj = 6},
			{r = 22, y = 92, jit = 0.25, yj = 5}, {r = 1, y = 112, jit = 0, yj = 0},
		}, 9, function(ri, y) return y > 58 and jitterCol(snow, 0.03) or jitterCol(rock, 0.07) end, Mat.Slate, at + V3(0, 30, 0))
		local lake = onGround(at + V3(150, 0, -40))
		local ice = cyl(f, "FrozenLake", 80, 0.8, lake + V3(0, 0.3, 0), rgb(175, 220, 245), Mat.Ice); ice.Transparency = 0.15
	end
	landmarks[4] = function(f, at) -- low-poly volcano with glowing lava rivers (like the reference)
		local h = 118
		local vm = placeMesh("Volcano", f, at - V3(0, 3, 0), h)
		if vm then -- the Blender volcano: add the glow, smoke and sparks at the crater
			local cf, sz = vm:GetBoundingBox()
			local top = cf.Position + V3(0, sz.Y / 2 - 10, 0)
			local fx = P("CraterGlow", V3(20, 1, 20), CF(top), rgb(255, 100, 25), Mat.Neon, f); fx.Transparency = 1; fx.CanCollide = false
			glow(fx, rgb(255, 110, 30), 70, 3)
			local smoke = Instance.new("Smoke", fx); smoke.Size, smoke.RiseVelocity, smoke.Color, smoke.Opacity = 30, 14, rgb(60, 55, 55), 0.25
			local sparks = Instance.new("ParticleEmitter"); sparks.Rate, sparks.Lifetime, sparks.Speed, sparks.SpreadAngle = 40, NumberRange.new(1.5, 3), NumberRange.new(25, 45), Vector2.new(25, 25)
			sparks.Acceleration, sparks.LightEmission, sparks.Color = V3(0, -25, 0), 1, ColorSequence.new(rgb(255, 200, 80), rgb(255, 80, 20))
			sparks.Size = NumberSequence.new(0.6, 0); sparks.Parent = fx
			for _, d in vm:GetDescendants() do if d:IsA("BasePart") and d.Name:match("^Lava") then glow(d, rgb(255, 120, 40), 40, 1.5) end end
			return
		end
		local pts = mountain(f, at, {
			{r = 120, y = -4, jit = 0.15}, {r = 78, y = h * 0.42, jit = 0.15, yj = 6}, {r = 42, y = h * 0.8, jit = 0.15, yj = 5},
			{r = 24, y = h, jit = 0.1, yj = 3}, {r = 14, y = h - 12, jit = 0.1, yj = 1},
		}, 10, function(ri, y) return ri == 4 and rgb(60, 30, 25) or jitterCol(rgb(78, 66, 64), 0.1) end, Mat.Basalt, at + V3(0, h * 0.4, 0))
		local lava = cyl(f, "Lava", 30, 1, at + V3(0, h - 9, 0), rgb(255, 100, 25), Mat.Neon); glow(lava, rgb(255, 110, 30), 70, 3)
		for k = 1, 10, 2 do floatRock(f, pts[4][k] + V3(0, 1.2, 0), rng:NextNumber(5, 8), rgb(55, 45, 42), Mat.Basalt) end -- jagged crater rim
		local smoke = Instance.new("Smoke", lava); smoke.Size, smoke.RiseVelocity, smoke.Color, smoke.Opacity = 30, 14, rgb(60, 55, 55), 0.25
		local sparks = Instance.new("ParticleEmitter"); sparks.Rate, sparks.Lifetime, sparks.Speed, sparks.SpreadAngle = 40, NumberRange.new(1.5, 3), NumberRange.new(25, 45), Vector2.new(25, 25)
		sparks.Acceleration, sparks.LightEmission, sparks.Color = V3(0, -25, 0), 1, ColorSequence.new(rgb(255, 200, 80), rgb(255, 80, 20))
		sparks.Size = NumberSequence.new(0.6, 0); sparks.Parent = lava
		-- lava rivers running down a few faces, from the rim to the bottom, getting wider
		for _, k in {1, 4, 6, 9} do
			local k2 = k % 10 + 1
			local prev
			for ri = 4, 1, -1 do
				local m = (pts[ri][k] + pts[ri][k2]) / 2
				local out = V3(m.X - at.X, 0, m.Z - at.Z).Unit
				local p = m + out * 1.2
				if prev then
					local len = (p - prev).Magnitude
					local w = 3 + (4 - ri) * 2.5
					local seg = P("LavaFlow", V3(w, 1, len + 2), CFrame.lookAt((p + prev) / 2, p), rgb(255, 120, 30), Mat.Neon, f)
					seg.CanCollide = false
					if ri == 1 then glow(seg, rgb(255, 120, 40), 30, 1.5) end
				end
				prev = p
			end
		end
	end
	landmarks[5] = function(f, at) -- void portal ring + floating rocks
		for k = 0, 23 do
			local a = k / 24 * math.pi * 2
			P("Portal", V3(4, 4, 6), CF(at + V3(math.cos(a) * 20, 24 + math.sin(a) * 20, 0)) * CFrame.Angles(0, 0, a), rgb(110, 60, 190), Mat.Slate, f)
		end
		local core = D("PortalCore", V3(1, 36, 36), CF(at + V3(0, 24, 0)) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(200, 120, 255), Mat.Neon, f)
		core.Shape = Enum.PartType.Cylinder; core.Transparency = 0.4; glow(core, rgb(200, 120, 255), 60, 3)
		for _ = 1, 12 do
			floatRock(f, at + V3(rng:NextNumber(-160, 160), rng:NextNumber(30, 90), rng:NextNumber(-160, 160)), rng:NextNumber(10, 26), rgb(70, 50, 105), Mat.Slate)
		end
	end
	landmarks[6] = function(f, at) -- wizard tower
		for k = 0, 5 do cyl(f, "Tower", 26 - k * 2, 10, at + V3(0, 5 + k * 10, 0), rgb(110, 95, 140), Mat.Cobblestone) end
		local roof = P("Roof", V3(26, 18, 26), CF(at + V3(0, 68, 0)), rgb(90, 50, 160), Mat.Slate, f); roof.Shape = Enum.PartType.Ball
		local orb = P("Orb", V3(6, 6, 6), CF(at + V3(0, 82, 0)), rgb(200, 140, 255), Mat.Neon, f); orb.Shape = Enum.PartType.Ball; glow(orb, rgb(200, 140, 255), 50, 3)
	end

	-- ===== Islands =====
	-- ===== Ember Atoll pieces (volcanic island details) =====
	local basalt, basaltDark, lavaC = rgb(62, 54, 52), rgb(40, 35, 34), rgb(255, 110, 30)
	-- a glowing crack in the ground: a few thin glowing pieces in a zig-zag
	local function lavaCrack(parent, at, len)
		local p = at
		local ang = rng:NextNumber(0, math.pi * 2)
		for k = 1, rng:NextInteger(3, 5) do
			ang += rng:NextNumber(-0.7, 0.7)
			local seg = rng:NextNumber(len * 0.2, len * 0.35)
			local q = p + V3(math.cos(ang), 0, math.sin(ang)) * seg
			local a, b = onGround(p) + V3(0, 0.12, 0), onGround(q) + V3(0, 0.12, 0)
			local c = D("LavaCrack", V3(rng:NextNumber(0.5, 1.1), 0.25, (b - a).Magnitude + 0.6), CFrame.lookAt((a + b) / 2, b), lavaC, Mat.Neon, parent)
			if k == 1 then glow(c, lavaC, 14, 0.8) end
			p = q
		end
	end
	-- glowing crystals sticking out of the ground
	local function crystalCluster(parent, at, size, onTop)
		size = size or 1
		local cols = {rgb(255, 90, 40), rgb(255, 150, 50), rgb(255, 60, 70)}
		for k = 1, rng:NextInteger(4, 7) do
			local h = rng:NextNumber(3, 8) * size
			local spot = at + V3(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5)) * size
			local base = onTop and spot or onGround(spot)
			local cf = CF(base) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5))
			local c = D("Crystal", V3(1.1 * size, h, 1.1 * size), cf * CF(0, h / 2 - 0.6, 0), cols[rng:NextInteger(1, #cols)], Mat.Neon, parent)
			c.Transparency = 0.1
			if k == 1 then glow(c, rgb(255, 120, 50), 18 * size, 1.2) end
		end
	end
	-- a small volcanic plant: dark spiky leaves with glowing tips
	local function volcPlant(parent, at)
		local g = onGround(at)
		for k = 1, rng:NextInteger(4, 6) do
			local a, h = k / 5 * math.pi * 2 + rng:NextNumber(-0.3, 0.3), rng:NextNumber(1.6, 3)
			local cf = CF(g) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(rng:NextNumber(25, 45)), 0, 0) * CF(0, h / 2, 0)
			D("Leaf", V3(0.25, h, 0.7), cf, rgb(70, 32, 26), Mat.SmoothPlastic, parent)
			D("Tip", V3(0.3, 0.4, 0.3), cf * CF(0, h / 2, 0), rgb(255, 130, 40), Mat.Neon, parent)
		end
	end
	-- a small crater: a ring of stones round a dark, smoking, faintly glowing hole
	local function crater(parent, at, rad)
		for k = 1, 9 do
			local a = k / 9 * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
			lowRock(parent, onGround(at + V3(math.cos(a), 0, math.sin(a)) * rad), rng:NextNumber(rad * 0.35, rad * 0.6), basalt, Mat.Basalt)
		end
		local g = onGround(at)
		cyl(parent, "CraterFloor", rad * 1.7, 0.5, g + V3(0, 0.15, 0), basaltDark, Mat.Basalt)
		local hot = cyl(parent, "CraterGlow", rad * 0.7, 0.4, g + V3(0, 0.3, 0), lavaC, Mat.Neon); glow(hot, lavaC, rad * 2, 1)
		local sm = Instance.new("Smoke", hot); sm.Size, sm.RiseVelocity, sm.Opacity, sm.Color = rad, 6, 0.2, rgb(70, 65, 65)
	end
	-- a natural rock arch: two rock pillars and a rock across the top
	local function rockArch(parent, at, span)
		local a = rng:NextNumber(0, math.pi)
		local side = V3(math.cos(a), 0, math.sin(a)) * span / 2
		local h = span * 0.75
		for s = -1, 1, 2 do
			local b = onGround(at + side * s)
			for k = 0, 2 do floatRock(parent, b + V3(0, k * h / 3 + h / 6, 0), span * 0.38, basalt, Mat.Basalt) end
		end
		local top = (onGround(at + side) + onGround(at - side)) / 2 + V3(0, h, 0)
		for k = -1, 1 do floatRock(parent, top + side * (k * 0.55), span * 0.42, basalt:Lerp(basaltDark, 0.3), Mat.Basalt) end
	end
	-- a small cave: a big rock mound with a dark opening and a red glow inside
	local function cave(parent, at)
		local g = onGround(at)
		local mound = lowRock(parent, g, rng:NextNumber(30, 38), basalt, Mat.Basalt)
		local face = rng:NextNumber(0, math.pi * 2)
		local out = V3(math.cos(face), 0, math.sin(face))
		local mouth = g + out * 13 + V3(0, 4.5, 0)
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = {mound}
		local hit = workspace:Raycast(g + V3(0, 4.5, 0) + out * 40, -out * 40, rp)
		if hit then mouth = hit.Position + out * 0.25 end -- on the outside of the rock
		local hole = D("CaveOpening", V3(9, 9, 0.6), CFrame.lookAt(mouth, mouth + out), rgb(10, 8, 8), Mat.SmoothPlastic, parent)
		local deep = D("CaveGlow", V3(5, 5, 0.3), CFrame.lookAt(mouth - out * 0.4, mouth + out), rgb(160, 40, 20), Mat.Neon, parent)
		deep.Transparency = 0.5; glow(deep, rgb(255, 80, 30), 16, 1)
		for s = -1, 1, 2 do floatRock(parent, mouth + out * 0.8 + out:Cross(V3(0, 1, 0)) * s * 5.5 + V3(0, -1.5, 0), 6, basaltDark, Mat.Basalt) end
		floatRock(parent, mouth + out * 0.8 + V3(0, 5, 0), 8, basaltDark, Mat.Basalt)
	end
	-- a raised rocky platform with a ramp up, a good lookout spot
	local function platform(parent, at)
		local g = onGround(at)
		local h, w = 9, 30
		local top = g + V3(0, h + 1, 0)
		local slab = D("Platform", V3(h + 2, w, w), CF(g + V3(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), basalt, Mat.Basalt, parent)
		slab.Shape = Enum.PartType.Cylinder; slab.CanCollide = true
		for k = 1, 7 do
			local a = k / 7 * math.pi * 2
			lowRock(parent, onGround(g + V3(math.cos(a), 0, math.sin(a)) * (w / 2 + 1)), rng:NextNumber(7, 12), basalt:Lerp(basaltDark, 0.4), Mat.Basalt)
		end
		local dir = V3(1, 0, 0)
		local rampLen = 22
		local foot = onGround(g + dir * (w / 2 + rampLen))
		local r = Instance.new("WedgePart"); r.Anchored = true; r.Name = "Ramp"; r.Material = Mat.Basalt; r.Color = basaltDark
		r.Size = V3(8, math.max(1, top.Y - foot.Y), rampLen)
		r.CFrame = CF(V3((g + dir * (w / 2 + rampLen / 2)).X, (top.Y + foot.Y) / 2, (g + dir * (w / 2 + rampLen / 2)).Z)) * CFrame.Angles(0, -math.pi / 2, 0)
		r.Parent = parent
		crystalCluster(parent, top + V3(-6, 0, 4), 0.8, true)
		return top
	end

	local decorate = { -- per island: tree builder, how many, and extra scattered details
		{tree = oak,      trees = 30, extra = function(f, p) if rng:NextNumber() < 0.5 then flowers(f, p) else campfire(f, p + V3(0, 0.3, 0)) end end, extras = 14},
		{tree = palm,     trees = 30, extra = coral,      extras = 26},
		{tree = pine,     trees = 30, extra = function(f, p) -- little groups of snow-capped rocks
			for _ = 1, rng:NextInteger(2, 4) do lowRock(f, onGround(p + V3(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6))), rng:NextNumber(3, 6), rgb(110, 114, 124), Mat.Slate, rgb(244, 248, 252)) end
			if rng:NextNumber() < 0.3 then iceSpike(f, p) end
		end, extras = 16},
		{tree = deadTree, trees = 18, extra = function(f, p) -- smoking vents, volcanic plants, glowing crystals, cracks
			local roll = rng:NextNumber()
			if roll < 0.25 then local v = D("Vent", V3(3, 1, 3), CF(p + V3(0, 0.3, 0)), rgb(40, 35, 35), Mat.Basalt, f); local s = Instance.new("Smoke", v); s.Size, s.RiseVelocity, s.Opacity, s.Color = 6, 8, 0.3, rgb(80, 75, 75)
			elseif roll < 0.6 then volcPlant(f, p)
			elseif roll < 0.8 then crystalCluster(f, p, rng:NextNumber(0.6, 1))
			else lavaCrack(f, p, rng:NextNumber(14, 26)) end
		end, extras = 30},
		{tree = function(f, b) spire(f, b, rgb(170, 90, 255)) end, trees = 26, extra = voidCrack, extras = 30},
		{tree = mushroom, trees = 18, extra = runeCircle, extras = 6},
	}

	for i, isl in C.Islands do
		local pos, r, look = isl.Pos, isl.Radius, isl.Look
		local f = Instance.new("Folder"); f.Name = isl.Name; f.Parent = world

		-- ground: an irregular coastline and natural, uneven hills, made of low-poly triangles (parts, no terrain)
		local seed = i * 17.31
		local function edgeR(ang) -- how far the coast is in this direction (bumpy, different for every island)
			local n1 = math.noise(math.cos(ang) * 1.4 + seed, math.sin(ang) * 1.4 - seed, 0.37)
			local n2 = math.noise(math.cos(ang) * 3.3 - seed, math.sin(ang) * 3.3 + seed, 2.71)
			return r * (0.86 + n1 * 0.55 + n2 * 0.2)
		end
		local maxH = look.MaxH
		local plazaH
		local function smooth(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
		local function heightAt(x, z)
			local dx, dz = x - pos.X, z - pos.Z
			local d = math.sqrt(dx * dx + dz * dz)
			local t = d / edgeR(math.atan2(dz, dx))
			if t >= 1 then return math.max(-14, 1.5 - (t - 1) * (i == 4 and 30 or 70)) end -- beach sloping under the sea
			local hill = maxH * (1 - t) ^ 0.9 * (0.5 + 1.0 * (math.noise(x / 120 + seed, z / 120 - seed, 0.5) + 0.5))
			hill += 7 * math.noise(x / 45, z / 45, seed) + 3 * math.noise(x / 17, z / 17, seed + 3)
			if i == 4 then -- Ember Atoll: rocky ridges and small valleys, with flat shelves left for mining
				local ridge = 1 - math.abs(math.noise(x / 90 + seed, z / 90 - seed, 1.7)) * 2.2
				hill += 16 * math.max(0, ridge) ^ 3 * (1 - t) ^ 0.5
				hill -= 6 * math.max(0, math.noise(x / 70, z / 70, seed + 5)) -- valleys
				if math.noise(x / 140, z / 140, seed + 9) > 0.12 then hill = hill * 0.35 + math.floor(hill / 7 + 0.5) * 7 * 0.65 end -- flat shelves
			end
			local land = 3 + math.max(0, hill)
			if t > 0.8 then land = land + (1.5 - land) * smooth((t - 0.8) / 0.2) end -- sandy beach band
			if plazaH then
				if d < 70 then land = plazaH elseif d < 115 then land = plazaH + (land - plazaH) * smooth((d - 70) / 45) end -- flat plaza
			end
			return land
		end
		plazaH = math.max(3, heightAt(pos.X + 0.01, pos.Z))
		curHeight = function(x, z)
			local dx, dz = x - pos.X, z - pos.Z
			if dx * dx + dz * dz > (r * 2) ^ 2 then return nil end
			return heightAt(x, z)
		end
		local groundF = Instance.new("Folder"); groundF.Name = "Ground"; groundF.Parent = f
		CS:AddTag(groundF, "IslandGround")
		local pl = look.Parts
		local G = i == 4 and 26 or 34 -- Ember Atoll gets finer ground for smoother hills and coast
		local n = math.ceil(r * 1.45 / G)
		local verts = {}
		for ix = -n, n do
			verts[ix] = {}
			for iz = -n, n do
				local jamt = i == 4 and 0.3 or 0.45 -- less jitter = less spiky, triangular coastline
				local jx = math.noise(ix * 0.73 + seed, iz * 0.61, 7.7) * G * jamt
				local jz = math.noise(ix * 0.57, iz * 0.69 - seed, 3.3) * G * jamt
				local x, z = pos.X + ix * G + jx, pos.Z + iz * G + jz
				if math.abs(ix * G) < 70 and math.abs(iz * G) < 70 then x, z = pos.X + ix * G, pos.Z + iz * G end
				verts[ix][iz] = V3(x, heightAt(x, z), z)
			end
		end
		local function face(a, b, c)
			local avg = (a.Y + b.Y + c.Y) / 3
			local nrm = (b - a):Cross(c - a).Unit; if nrm.Y < 0 then nrm = -nrm end
			local kind = avg < 2.4 and pl.Beach or (nrm.Y < 0.82 and pl.Cliff or pl.Ground)
			tri(groundF, a, b, c, jitterCol(kind[2], 0.035), kind[1], 2)
		end
		for ix = -n, n - 1 do
			for iz = -n, n - 1 do
				local a, b, c, d = verts[ix][iz], verts[ix + 1][iz], verts[ix + 1][iz + 1], verts[ix][iz + 1]
				if math.max(a.Y, b.Y, c.Y, d.Y) > -1.5 then
					if (ix + iz) % 2 == 0 then face(a, b, c); face(a, c, d) else face(a, b, d); face(b, c, d) end
				end
			end
		end

		local dir = i == 1 and V3(0, 0, 1) or V3(-pos.X, 0, -pos.Z).Unit
		local right = dir:Cross(V3(0, 1, 0))
		local landmarkAt = pos - dir * (r * 0.42)

		local function islandPoint(minD, maxD)
			local ang = rng:NextNumber(0, math.pi * 2)
			local d = edgeR(ang) * rng:NextNumber(minD, maxD)
			return pos + V3(math.cos(ang) * d, 0, math.sin(ang) * d)
		end
		local function freeSpot(minD, maxD)
			for _ = 1, 25 do
				local p = islandPoint(minD, maxD)
				if (p - pos).Magnitude > 80 and (p - landmarkAt).Magnitude > 135 then return p end
			end
			return islandPoint(minD, maxD)
		end
		local function waterDisc(name, at, size, color, mat, transp)
			local g = onGround(at)
			local p = cyl(f, name, size, 0.6, g + V3(0, 0.45, 0), color, mat); p.Transparency = transp or 0; p.CanCollide = false
			return p
		end
		if i == 1 then waterDisc("Pond", freeSpot(0.3, 0.6), 44, rgb(70, 160, 200), Mat.Glass, 0.3) end
		if i == 2 then for _ = 1, 4 do waterDisc("Lagoon", freeSpot(0.25, 0.7), rng:NextNumber(36, 64), rgb(70, 200, 210), Mat.Glass, 0.3) end end
		if i == 4 then for _ = 1, 4 do glow(waterDisc("LavaPool", freeSpot(0.2, 0.8), rng:NextNumber(12, 22), rgb(255, 110, 30), Mat.Neon), rgb(255, 110, 30), 20, 1) end end
		if i == 3 then for _ = 1, 4 do waterDisc("IcePatch", freeSpot(0.2, 0.8), rng:NextNumber(24, 50), rgb(180, 220, 245), Mat.Ice, 0.1) end end

		local function group(name, parent) local m = Instance.new("Model"); m.Name = name; m.Parent = parent; return m end
		local function folder(name) local x = Instance.new("Folder"); x.Name = name; x.Parent = f; return x end
		local lg = onGround(landmarkAt)
		landmarks[i](group("Landmark", f), lg)

		-- trees, boulders, island details
		local deco = decorate[i]
		local function onLand(p) local y = groundY(p.X, p.Z); return y and y > 1.5 and V3(p.X, y, p.Z) or nil end
		local rocksF, treesF, detailsF = folder("Rocks"), folder("Trees"), folder("Details")
		local formations = {} -- big rock spots; some ores are placed next to these
		-- rocks of all sizes: small ones, boulders and a few huge outcrops (snow on top at Frostpeak)
		local rockCol, rockMat = pl.Cliff[2]:Lerp(rgb(128, 124, 118), 0.4), pl.Cliff[1]
		local snowCap = i == 3 and rgb(244, 248, 252) or nil
		for k = 1, 26 do
			local g = onLand(freeSpot(0.1, 0.88))
			if g then
				local s = k <= 5 and rng:NextNumber(20, 36) or (k <= 14 and rng:NextNumber(8, 16) or rng:NextNumber(3, 7))
				lowRock(rocksF, g, s, rockCol, rockMat, snowCap)
				if k <= 5 then table.insert(formations, g) end
			end
		end
		-- flat grass patches with uneven edges, like the reference
		if pl.Patch then
			local pf = folder("Patches")
			for _ = 1, 18 do local g = onLand(freeSpot(0.12, 0.85)); if g then patch(pf, g, rng:NextNumber(8, 20), jitterCol(pl.Patch, 0.06), Mat.Grass) end end
		end
		if i == 4 then -- Ember Atoll: places to explore + rocky coast + lava details round the volcano
			local ex = folder("Exploration")
			local function spot() for _ = 1, 20 do local q = onLand(freeSpot(0.3, 0.75)); if q then return q end end end
			local q = spot(); if q then cave(group("Cave", ex), q); table.insert(formations, q) end
			q = spot(); if q then rockArch(group("RockArch", ex), q, rng:NextNumber(20, 26)); table.insert(formations, q) end
			q = spot(); if q then rockArch(group("RockArch", ex), q, rng:NextNumber(16, 20)) end
			q = spot(); if q then platform(group("RaisedPlatform", ex), q); table.insert(formations, q) end
			q = spot(); if q then crystalCluster(group("CrystalFormation", ex), q, 2.2); table.insert(formations, q) end
			q = spot(); if q then crater(group("Crater", ex), q, rng:NextNumber(9, 13)); table.insert(formations, q) end
			for _ = 1, 3 do q = spot(); if q then crater(group("SmallCrater", ex), q, rng:NextNumber(5, 7)) end end
			q = spot(); if q then -- a bigger lava pool ringed by rocks
				local lp = group("LavaPool", ex)
				local d = cyl(lp, "Lava", 34, 0.6, q + V3(0, 0.35, 0), lavaC, Mat.Neon); glow(d, lavaC, 40, 1.5)
				for k = 1, 10 do local a = k / 10 * math.pi * 2; lowRock(lp, onGround(q + V3(math.cos(a), 0, math.sin(a)) * 18), rng:NextNumber(5, 9), basalt, Mat.Basalt) end
			end
			-- rocky coastline: rocks half in the water all round the edge
			local coast = folder("CoastRocks")
			for k = 1, 26 do
				local a = k / 26 * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
				local d = edgeR(a) * rng:NextNumber(0.95, 1.04)
				local c = pos + V3(math.cos(a) * d, 0, math.sin(a) * d)
				lowRock(coast, V3(c.X, groundY(c.X, c.Z) or 0, c.Z), rng:NextNumber(6, 15), basalt, Mat.Basalt)
			end
			-- round the volcano: rock outcrops on its lower sides, lava pools at its foot, glowing cracks
			local vf = folder("VolcanoDetails")
			for k = 1, 10 do
				local a = k / 10 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
				lowRock(vf, onGround(landmarkAt + V3(math.cos(a), 0, math.sin(a)) * rng:NextNumber(112, 130)), rng:NextNumber(10, 20), basalt:Lerp(basaltDark, 0.3), Mat.Basalt)
			end
			for k = 1, 4 do
				local a = k / 4 * math.pi * 2 + 0.5
				local c = onGround(landmarkAt + V3(math.cos(a), 0, math.sin(a)) * rng:NextNumber(132, 145))
				local d = cyl(vf, "LavaPool", rng:NextNumber(12, 20), 0.6, c + V3(0, 0.35, 0), lavaC, Mat.Neon); glow(d, lavaC, 22, 1)
			end
			for _ = 1, 6 do
				local a = rng:NextNumber(0, math.pi * 2)
				lavaCrack(vf, landmarkAt + V3(math.cos(a), 0, math.sin(a)) * rng:NextNumber(125, 160), rng:NextNumber(18, 30))
			end
		end
		for _ = 1, deco.trees do local g = onLand(freeSpot(0.1, 0.85)); if g then deco.tree(group("Tree", treesF), g, rng:NextNumber(11, 17)) end end
		for _ = 1, deco.extras do local g = onLand(freeSpot(0.1, 0.85)); if g then deco.extra(group("Detail", detailsF), g) end end

		-- plaza in the middle: spawn pad, spawn keeper, merchant
		local gy = groundY(pos.X, pos.Z) or 4
		local center = V3(pos.X, gy, pos.Z)
		local plaza = group("Plaza", f)
		local pad = P("SpawnPad", V3(12, 1, 12), CF(center + V3(0, 0.5, 0)), rgb(150, 150, 150), Mat.Cobblestone, plaza)
		pad:SetAttribute("Island", i); CS:AddTag(pad, "SpawnPad")
		cyl(plaza, "PlazaRing", 50, 0.4, center + V3(0, 0.1, 0), rgb(200, 180, 140), Mat.Cobblestone)

		local function npcAt(at, faceTo, shirt, hat, title, tag, action)
			at = onGround(at)
			local model, head = Models.NPC(CFrame.lookAt(at, V3(faceTo.X, at.Y, faceTo.Z)), shirt, hat)
			model.Name = title; model.Parent = f
			label(head, title, 2.5, nil, look)
			local pp = prompt(head, action, title); pp.Name = "NPCPrompt"
			head:SetAttribute("Island", i); CS:AddTag(head, tag)
			return model, head
		end
		npcAt(pos - right * 14, pos, rgb(70, 120, 200), rgb(40, 60, 120), "Spawn Keeper", "SpawnMerchant", "Set Spawn Here")

		if not isl.Special then
			local sp = V3(pos.X, gy, pos.Z) + right * 30
			local sf = CFrame.lookAt(sp, center)
			local stall = group("MerchantStall", f)
			local function S(size, off, color, mat) return D("Stall", size, sf * off, color, mat or Mat.Wood, stall) end
			P("Counter", V3(11, 3.5, 3.5), sf * CF(0, 1.75, 0), rgb(150, 105, 65), Mat.WoodPlanks, stall)
			S(V3(11, 7, 0.6), CF(0, 3.5, 3.4), rgb(125, 88, 56))
			S(V3(0.6, 7.6, 0.6), CF(-5.3, 3.8, -2), rgb(90, 62, 42)); S(V3(0.6, 7.6, 0.6), CF(5.3, 3.8, -2), rgb(90, 62, 42))
			for k = 0, 6 do S(V3(1.6, 0.3, 6.5), CF(-5.1 + k * 1.7, 7.7, 0.3) * CFrame.Angles(math.rad(-8), 0, 0), k % 2 == 0 and isl.Crystal or rgb(245, 235, 215), Mat.Fabric) end
			for k, o in isl.Ores do
				if k <= 4 then local g = S(V3(0.7, 1.2, 0.7), CF(-3 + k * 1.4, 4.1, 0) * CFrame.Angles(0, 0, 0.2 * k), o.Color, Mat.Glass); g.Transparency = 0.1 end
			end
			local lamp = S(V3(0.8, 1, 0.8), CF(0, 6.4, -1.2), rgb(255, 210, 120), Mat.Neon); glow(lamp, rgb(255, 200, 120), 25, 1.2)
			local shopkeeper, shead = Models.NPC(sf * CF(0, 0, 2.4), rgb(200, 150, 60), rgb(120, 80, 40))
			shopkeeper.Name = "Merchant"; shopkeeper.Parent = stall
			label(shead, "⛏ " .. isl.Name .. " Merchant", 2.5, rgb(255, 225, 120), look)
			prompt(shead, "Open Shop", "Merchant").Name = "NPCPrompt"
			shead:SetAttribute("Island", i); CS:AddTag(shead, "ShopNPC")
		else
			npcAt(pos + right * 22, pos, rgb(110, 60, 190), rgb(70, 30, 140), "The Wizard", "ShopNPC", "Enchant")
		end

		-- find the coast in the dock direction, then build the dock there
		local coastD = r
		for d = r * 0.5, r * 2, 4 do
			local y = groundY(pos.X + dir.X * d, pos.Z + dir.Z * d)
			if not y or y < 0.5 then coastD = d; break end
		end
		local dockPos = pos + dir * (coastD + 6) + V3(0, 0.8, 0)
		local dcf = CFrame.lookAt(dockPos, dockPos + dir)
		local dockM = group("Dock", f)
		local dock = P("Dock", V3(12, 1, 28), dcf, rgb(150, 110, 72), Mat.WoodPlanks, dockM)
		for _, o in {{-5.4, -13}, {5.4, -13}, {-5.4, 13}, {5.4, 13}} do D("Post", V3(6, 1, 1), dcf * CF(o[1], 1, o[2]) * CFrame.Angles(0, 0, math.pi / 2), rgb(80, 55, 38), Mat.Wood, dockM) end
		local lamp = D("Lantern", V3(0.8, 1, 0.8), dcf * CF(5.4, 4.7, -13), rgb(255, 210, 120), Mat.Neon, dockM); glow(lamp, rgb(255, 200, 120), 22, 1.2)
		local boatCF = CFrame.lookAt(pos + dir * (coastD + 36) + V3(0, 0.7, 0), pos + dir * (coastD + 90) + V3(0, 0.7, 0))
		dock:SetAttribute("Island", i); dock:SetAttribute("BoatCF", boatCF)
		label(dock, "⚓ Spawn Boat", 5, nil, look); prompt(dock, "Spawn Boat", "Dock").Name = "DockPrompt"; CS:AddTag(dock, "Dock")
		npcAt(pos + dir * (coastD - 16) + right * 10, pos, rgb(60, 140, 160), rgb(230, 230, 230), "Boat Seller", "BoatSeller", "Buy Boats")

		-- island sign near the dock (+ unlock prompt for locked islands)
		local sp = onGround(pos + dir * (coastD - 34))
		local scf = CFrame.lookAt(sp, sp + dir)
		local signM = group("IslandSign", f)
		D("SignPost", V3(0.6, 5, 0.6), scf * CF(-2.8, 2.5, 0), rgb(80, 55, 38), Mat.Wood, signM); D("SignPost", V3(0.6, 5, 0.6), scf * CF(2.8, 2.5, 0), rgb(80, 55, 38), Mat.Wood, signM)
		local sign = D("Sign", V3(7, 3, 0.6), scf * CF(0, 4, 0), rgb(150, 105, 65), Mat.WoodPlanks, signM)
		label(sign, isl.Name, 3, isl.Crystal:Lerp(Color3.new(1, 1, 1), 0.5), look)
		if isl.Unlock > 0 then
			sign:SetAttribute("Island", i)
			prompt(sign, "Unlock Island ($" .. C.Fmt(isl.Unlock) .. ")", isl.Name, 0.8).Name = "UnlockPrompt"
			CS:AddTag(sign, "UnlockSign")
		end

		-- ore rock nodes, sitting on the real ground
		if #isl.Ores > 0 then
			local nf = Instance.new("Folder"); nf.Name = "Nodes"; nf.Parent = f
			local made = 0
			for _ = 1, C.NodesPerIsland * 3 do
				if made >= C.NodesPerIsland then break end
				local spot = freeSpot(0.12, 0.88)
				if #formations > 0 and rng:NextNumber() < 0.35 then -- some ores next to rock formations
					local fp = formations[rng:NextInteger(1, #formations)]
					local a = rng:NextNumber(0, math.pi * 2)
					spot = fp + V3(math.cos(a), 0, math.sin(a)) * rng:NextNumber(14, 24)
				end
				local g = onLand(spot)
				if g then
					local s = rng:NextNumber(4.5, 7.5)
					local node = P("OreNode", V3(s, s * 0.75, s), CF(g.X, g.Y + s * 0.375 - 0.6, g.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rgb(120, 120, 120), Mat.Slate, nf)
					local o = C.RollOre(isl, 1, function() return rng:NextNumber() end)
					Models.SeatNode(node, {groundF}) -- bottom on the real ground, tilted with the slope
					Models.DressNode(node, o.Name, rng)
					node:SetAttribute("Island", i)
					local hp = math.floor(isl.NodeHP * o.HPMult)
					node:SetAttribute("HP", hp); node:SetAttribute("MaxHP", hp)
					CS:AddTag(node, "OreNode")
					made += 1
				end
			end
		end
		task.wait() -- let the server breathe between islands
	end

	require(script.Parent:WaitForChild("PickaxeStands")).Build()
	world:SetAttribute("Ready", true)
	world:SetAttribute("Prebuilt", not RunService:IsRunning()) -- built in Studio edit mode = saved with the place
	print("World built")
end

return M
