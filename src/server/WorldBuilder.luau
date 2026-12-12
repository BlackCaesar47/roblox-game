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
		nParts += 1; if nParts % 150 == 0 then task.wait() end -- small breaks so Studio doesn't freeze or crash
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
		local k = rng:NextInteger(5, 6) -- fewer faces per rock = lighter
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
	local function crystalCluster(parent, at, size, onTop, cols, mat)
		size = size or 1
		cols = cols or {rgb(255, 90, 40), rgb(255, 150, 50), rgb(255, 60, 70)}
		for k = 1, rng:NextInteger(4, 7) do
			local h = rng:NextNumber(3, 8) * size
			local spot = at + V3(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5)) * size
			local base = onTop and spot or onGround(spot)
			local cf = CF(base) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5))
			local c = D("Crystal", V3(1.1 * size, h, 1.1 * size), cf * CF(0, h / 2 - 0.6, 0), cols[rng:NextInteger(1, #cols)], mat or Mat.Neon, parent)
			c.Transparency = mat and 0.15 or 0.1
			if k == 1 then glow(c, cols[1], 18 * size, 1.2) end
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
	local function rockArch(parent, at, span, col, mat)
		local basalt = col or basalt
		local Mat = {Basalt = mat or Mat.Basalt}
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
	local function cave(parent, at, col, mat, glowCol)
		local basalt, basaltDark = col or basalt, (col or basaltDark):Lerp(Color3.new(0, 0, 0), col and 0.3 or 0)
		mat = mat or Mat.Basalt
		local g = onGround(at)
		local mound = lowRock(parent, g, rng:NextNumber(30, 38), basalt, mat)
		local face = rng:NextNumber(0, math.pi * 2)
		local out = V3(math.cos(face), 0, math.sin(face))
		local mouth = g + out * 13 + V3(0, 4.5, 0)
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = {mound}
		local hit = workspace:Raycast(g + V3(0, 4.5, 0) + out * 40, -out * 40, rp)
		if hit then mouth = hit.Position + out * 0.25 end -- on the outside of the rock
		local hole = D("CaveOpening", V3(9, 9, 0.6), CFrame.lookAt(mouth, mouth + out), rgb(10, 8, 8), Mat.SmoothPlastic, parent)
		local gc = glowCol or rgb(255, 80, 30)
		local deep = D("CaveGlow", V3(5, 5, 0.3), CFrame.lookAt(mouth - out * 0.4, mouth + out), gc:Lerp(Color3.new(0, 0, 0), 0.35), Mat.Neon, parent)
		deep.Transparency = 0.5; glow(deep, gc, 16, 1)
		for s = -1, 1, 2 do floatRock(parent, mouth + out * 0.8 + out:Cross(V3(0, 1, 0)) * s * 5.5 + V3(0, -1.5, 0), 6, basaltDark, mat) end
		floatRock(parent, mouth + out * 0.8 + V3(0, 5, 0), 8, basaltDark, mat)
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

	-- ===== Shared island pieces (used by every island's own set of landmarks) =====
	local water = rgb(70, 190, 215)
	-- a glowing crack / energy line on the ground (zig-zag)
	local function glowCrack(parent, at, len, col, width)
		local p = at
		local ang = rng:NextNumber(0, math.pi * 2)
		for k = 1, rng:NextInteger(3, 5) do
			ang += rng:NextNumber(-0.7, 0.7)
			local q = p + V3(math.cos(ang), 0, math.sin(ang)) * rng:NextNumber(len * 0.2, len * 0.35)
			local a, b = onGround(p) + V3(0, 0.12, 0), onGround(q) + V3(0, 0.12, 0)
			local c = D("GlowCrack", V3(width or rng:NextNumber(0.5, 1.1), 0.25, (b - a).Magnitude + 0.6), CFrame.lookAt((a + b) / 2, b), col, Mat.Neon, parent)
			if k == 1 then glow(c, col, 14, 0.8) end
			p = q
		end
	end
	-- a winding path (or stream) that follows the ground from a to b
	local function windingPath(parent, a, b, width, color, mat, lift, transp)
		local dist = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Magnitude
		local steps = math.max(3, math.floor(dist / 9))
		local dir = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Unit
		local side = dir:Cross(V3(0, 1, 0))
		local seed = rng:NextNumber(0, 100)
		local prevL, prevR
		for s = 0, steps do
			local t = s / steps
			local wob = math.noise(t * 3 + seed, seed) * dist * 0.12 * math.sin(t * math.pi)
			local c = a:Lerp(b, t) + side * wob
			local w = width * (0.85 + 0.3 * math.noise(t * 5, seed + 1))
			local l, r = c + side * w / 2, c - side * w / 2
			l = V3(l.X, (groundY(l.X, l.Z) or 2) + (lift or 0.3), l.Z); r = V3(r.X, (groundY(r.X, r.Z) or 2) + (lift or 0.3), r.Z)
			if prevL then
				local col = jitterCol(color, 0.04)
				tri(parent, prevL, l, r, col, mat, 0.4); tri(parent, prevL, r, prevR, col, mat, 0.4)
			end
			prevL, prevR = l, r
		end
		if transp then for _, d in parent:GetDescendants() do if d:IsA("BasePart") then d.Transparency = transp; d.CanCollide = false end end end
	end
	-- a lagoon / lake with a natural, uneven outline (not a round hole), with a rim around it
	local function lagoon(parent, at, size, waterCol, waterMat, rimCol, rimMat, transp)
		patch(parent, at, size * 1.25, rimCol, rimMat)
		local before = #parent:GetChildren()
		patch(parent, at, size, waterCol, waterMat)
		for k, d in parent:GetChildren() do
			if k > before and d:IsA("BasePart") then d.Transparency = transp or 0.25; d.CanCollide = false; d.Position += V3(0, 0.15, 0) end
		end
	end
	-- a cliff with a waterfall (or a frozen one) and a pool at the bottom
	local function waterfall(parent, at, h, rockCol, rockMat, frozen)
		local back = V3(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit
		local base = onGround(at)
		for k = 0, 3 do -- the cliff: rocks stacked up behind the water
			for s = -1, 1 do floatRock(parent, base + back * 7 + back:Cross(V3(0, 1, 0)) * s * 7 + V3(0, k * h / 4 + 3, 0), rng:NextNumber(10, 14), rockCol, rockMat) end
		end
		local top = base + back * 3 + V3(0, h, 0)
		local fall = D(frozen and "FrozenWaterfall" or "Waterfall", V3(6, h, 1.2), CFrame.lookAt(base + back * 3 + V3(0, h / 2, 0), base + V3(0, h / 2, 0)),
			frozen and rgb(190, 230, 250) or rgb(120, 205, 235), frozen and Mat.Ice or Mat.Glass, parent)
		fall.Transparency = frozen and 0.1 or 0.3
		if not frozen then
			local mist = Instance.new("ParticleEmitter"); mist.Rate, mist.Lifetime, mist.Speed, mist.SpreadAngle = 12, NumberRange.new(1, 2), NumberRange.new(2, 4), Vector2.new(60, 20)
			mist.Size, mist.Transparency, mist.Color = NumberSequence.new(1.5, 4), NumberSequence.new(0.5, 1), ColorSequence.new(rgb(230, 245, 255)); mist.EmissionDirection = Enum.NormalId.Front
			local m = D("Mist", V3(1, 1, 1), CF(base + V3(0, 1, 0)), rgb(255, 255, 255), Mat.SmoothPlastic, parent); m.Transparency = 1; mist.Parent = m
		end
		lagoon(parent, base - back * 4, 12, frozen and rgb(180, 220, 245) or water, frozen and Mat.Ice or Mat.Glass, rockCol, rockMat, frozen and 0.05 or 0.3)
		return top
	end
	-- a wooden (or icy) bridge from a to b, slightly arched, with rails
	local function bridge(parent, a, b, color, mat)
		local dir = (b - a); local len = dir.Magnitude; dir = dir.Unit
		local n = math.max(4, math.floor(len / 2))
		for k = 0, n do
			local t = k / n
			local p = a:Lerp(b, t) + V3(0, math.sin(t * math.pi) * len * 0.08 + 0.4, 0)
			P("Plank", V3(6, 0.4, 1.7), CFrame.lookAt(p, p + dir) , jitterCol(color, 0.06), mat, parent)
		end
		for s = -1, 1, 2 do
			for k = 0, 4 do
				local t = k / 4
				local side = dir:Cross(V3(0, 1, 0)) * s * 2.9
				local p = a:Lerp(b, t) + V3(0, math.sin(t * math.pi) * len * 0.08 + 1.6, 0) + side
				D("Post", V3(0.4, 2.4, 0.4), CF(p), shade(color, -0.2), mat, parent)
			end
			local p0 = a + dir:Cross(V3(0, 1, 0)) * s * 2.9 + V3(0, 2.6, 0)
			local p1 = b + dir:Cross(V3(0, 1, 0)) * s * 2.9 + V3(0, 2.6, 0)
			D("Rail", V3(0.3, 0.3, len), CFrame.lookAt((p0 + p1) / 2 + V3(0, len * 0.08, 0), p1 + V3(0, len * 0.08, 0)), shade(color, -0.1), mat, parent)
		end
	end
	-- an abandoned mining camp: tent, crates, a mine cart on rails, lanterns (snowy = covered in snow)
	local function miningCamp(parent, at, snowy)
		local g = onGround(at)
		local cloth = snowy and rgb(150, 160, 175) or rgb(170, 140, 95)
		local tent = Instance.new("Model"); tent.Name = "Tent"; tent.Parent = parent
		for s = -1, 1, 2 do
			local w = Instance.new("WedgePart"); w.Anchored = true; w.Size = V3(7, 5, 3.4); w.Color = cloth; w.Material = Mat.Fabric
			w.CFrame = CF(g + V3(0, 2.5, s * 1.7)) * CFrame.Angles(0, s > 0 and 0 or math.pi, 0); w.Parent = tent
		end
		if snowy then local sn = D("Snow", V3(7.2, 0.4, 7.2), CF(g + V3(0, 5.1, 0)), rgb(242, 247, 252), Mat.Snow, parent) end
		for k = 1, 4 do
			local c = P("Crate", V3(2.4, 2.4, 2.4), CF(g + V3(rng:NextNumber(5, 9), 1.2 + (k > 3 and 2.4 or 0), rng:NextNumber(-4, 4))) * CFrame.Angles(0, rng:NextNumber(0, 1), 0), rgb(140, 100, 60), Mat.WoodPlanks, parent)
			if snowy then D("Snow", V3(2.5, 0.3, 2.5), c.CFrame * CF(0, 1.3, 0), rgb(242, 247, 252), Mat.Snow, parent) end
		end
		local railStart = g + V3(-6, 0, -8)
		for k = 0, 5 do
			local p = onGround(railStart + V3(-k * 3, 0, 0))
			D("Sleeper", V3(0.8, 0.3, 4), CF(p + V3(0, 0.15, 0)), rgb(90, 65, 45), Mat.Wood, parent)
		end
		for s = -1, 1, 2 do D("Rail", V3(18, 0.3, 0.3), CF(onGround(railStart + V3(-7.5, 0, 0)) + V3(0, 0.45, s * 1.4)), rgb(90, 90, 95), Mat.Metal, parent) end
		local cart = P("MineCart", V3(4, 2.2, 3), CF(onGround(railStart + V3(-4, 0, 0)) + V3(0, 1.8, 0)), rgb(80, 80, 85), Mat.Metal, parent)
		D("Ore", V3(3.4, 0.8, 2.4), cart.CFrame * CF(0, 1.2, 0), rgb(120, 100, 80), Mat.Slate, parent)
		for k = 1, 2 do
			local lp = g + V3(-3 + k * 6, 0, 5)
			D("LanternPost", V3(0.4, 5, 0.4), CF(onGround(lp) + V3(0, 2.5, 0)), rgb(80, 60, 40), Mat.Wood, parent)
			glow(D("Lantern", V3(0.8, 1, 0.8), CF(onGround(lp) + V3(0, 5.2, 0)), rgb(255, 200, 110), Mat.Neon, parent), rgb(255, 190, 110), 14, 1)
		end
		return g
	end
	-- an abandoned research hut in the snow (window glow, antenna, snowy roof)
	local function researchHut(parent, at)
		local g = onGround(at)
		P("Hut", V3(12, 7, 9), CF(g + V3(0, 3.5, 0)), rgb(110, 120, 135), Mat.Metal, parent)
		D("Roof", V3(13, 0.8, 10), CF(g + V3(0, 7.4, 0)), rgb(242, 247, 252), Mat.Snow, parent)
		for s = -1, 1, 2 do glow(D("Window", V3(2.4, 1.8, 0.2), CF(g + V3(s * 3, 4, -4.55)), rgb(255, 220, 140), Mat.Neon, parent), rgb(255, 210, 140), 10, 0.8) end
		D("Door", V3(2.4, 4.5, 0.2), CF(g + V3(0, 2.25, -4.55)), rgb(70, 75, 85), Mat.Metal, parent)
		D("Antenna", V3(0.3, 9, 0.3), CF(g + V3(4.5, 12, 3)), rgb(150, 155, 165), Mat.Metal, parent)
		local blink = D("Beacon", V3(0.7, 0.7, 0.7), CF(g + V3(4.5, 16.8, 3)), rgb(255, 60, 60), Mat.Neon, parent); blink.Shape = Enum.PartType.Ball; glow(blink, rgb(255, 80, 80), 12, 1)
		D("Dish", V3(0.4, 4, 4), CF(g + V3(-4, 9, 3)) * CFrame.Angles(0, 0, math.rad(60)), rgb(200, 205, 215), Mat.Metal, parent).Shape = Enum.PartType.Cylinder
		return g
	end
	-- trees grouped into a small wood instead of spread one by one
	local function treeCluster(parent, at, count, treeFn, radius)
		for _ = 1, count do
			local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, radius) ^ 0.9
			local g = onGround(at + V3(math.cos(a) * d, 0, math.sin(a) * d))
			if g.Y > 2 then local m = Instance.new("Model"); m.Name = "Tree"; m.Parent = parent; treeFn(m, g, rng:NextNumber(11, 19)) end
		end
	end
	local function flowerField(parent, at, radius)
		patch(parent, at, radius, rgb(120, 190, 85), Mat.Grass)
		for _ = 1, 7 do
			local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, radius * 0.8)
			local p = onGround(at + V3(math.cos(a) * d, 0, math.sin(a) * d))
			local c = ({rgb(255, 120, 150), rgb(255, 230, 90), rgb(255, 255, 255), rgb(170, 120, 255), rgb(255, 150, 60)})[rng:NextInteger(1, 5)]
			for _ = 1, 4 do D("Flower", V3(0.9, 0.9, 0.9), CF(p + V3(rng:NextNumber(-2.5, 2.5), 0.7, rng:NextNumber(-2.5, 2.5))), c, Mat.SmoothPlastic, parent).Shape = Enum.PartType.Ball end
		end
	end
	-- coral of different kinds
	local coralCols = {rgb(255, 110, 150), rgb(255, 150, 80), rgb(190, 110, 255), rgb(70, 215, 215), rgb(255, 90, 90), rgb(255, 205, 90)}
	local function branchCoral(parent, at, col, size)
		local g = onGround(at)
		local function branch(p, dir, len, w, depth)
			local q = p + dir * len
			D("Branch", V3(w, w, len + w * 0.5), CFrame.lookAt((p + q) / 2, q), col, Mat.SmoothPlastic, parent)
			if depth > 0 then
				for _ = 1, 2 do
					local nd = (dir + V3(rng:NextNumber(-0.7, 0.7), rng:NextNumber(0.1, 0.5), rng:NextNumber(-0.7, 0.7))).Unit
					branch(q, nd, len * 0.7, w * 0.75, depth - 1)
				end
			else
				D("Tip", V3(w * 1.4, w * 1.4, w * 1.4), CF(q), shade(col, 0.3), Mat.SmoothPlastic, parent).Shape = Enum.PartType.Ball
			end
		end
		for _ = 1, 3 do branch(g, (V3(rng:NextNumber(-0.4, 0.4), 1, rng:NextNumber(-0.4, 0.4))).Unit, 3 * size, 0.9 * size, 2) end
	end
	local function fanCoral(parent, at, col, size)
		local g = onGround(at)
		local f = D("FanCoral", V3(0.25, 6 * size, 6 * size), CF(g + V3(0, 2.2 * size, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), col, Mat.SmoothPlastic, parent)
		f.Shape = Enum.PartType.Cylinder; f.Transparency = 0.1
		D("Stalk", V3(0.6, 2.4 * size, 0.6), CF(g + V3(0, 0.6 * size, 0)), shade(col, -0.2), Mat.SmoothPlastic, parent)
	end
	local function mushroomCoral(parent, at, col, size)
		local g = onGround(at)
		D("Stem", V3(1.4 * size, 3 * size, 1.4 * size), CF(g + V3(0, 1.5 * size, 0)), shade(col, -0.15), Mat.SmoothPlastic, parent)
		for k = 0, 2 do
			local d = D("Plate", V3(0.6 * size, (7 - k * 1.8) * size, (7 - k * 1.8) * size), CF(g + V3(0, (2.6 + k * 1.2) * size, 0)) * CFrame.Angles(0, 0, math.pi / 2), shade(col, k * 0.1), Mat.SmoothPlastic, parent)
			d.Shape = Enum.PartType.Cylinder
		end
	end
	local function brainCoral(parent, at, col, size)
		local b = D("BrainCoral", V3(4, 4, 4) * size, CF(onGround(at) + V3(0, 1.2 * size, 0)), col, Mat.Slate, parent); b.Shape = Enum.PartType.Ball
	end
	local coralKinds = {branchCoral, fanCoral, mushroomCoral, brainCoral}
	local function coralCluster(parent, at, radius, count, size)
		for _ = 1, count do
			local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, radius)
			coralKinds[rng:NextInteger(1, #coralKinds)](parent, at + V3(math.cos(a) * d, 0, math.sin(a) * d), coralCols[rng:NextInteger(1, #coralCols)], (size or 1) * rng:NextNumber(0.7, 1.3))
		end
	end
	-- a giant scallop seashell standing up
	local function seashell(parent, at, size)
		local g = onGround(at)
		local facing = rng:NextNumber(0, math.pi * 2)
		local base = CF(g + V3(0, 1, 0)) * CFrame.Angles(0, facing, 0)
		for k = -4, 4 do
			local ang = math.rad(k * 17)
			D("Rib", V3(2.2 * size, 16 * size, 1.2 * size), base * CFrame.Angles(math.rad(-15), 0, ang) * CF(0, 8 * size, 0), (k % 2 == 0) and rgb(255, 205, 190) or rgb(250, 175, 165), Mat.SmoothPlastic, parent)
		end
		D("Hinge", V3(6 * size, 3 * size, 3 * size), base * CF(0, 0.5 * size, 0), rgb(240, 160, 150), Mat.SmoothPlastic, parent)
		local pearl = D("Pearl", V3(3, 3, 3) * size, base * CF(0, 3 * size, -3 * size), rgb(255, 250, 255), Mat.Glass, parent); pearl.Shape = Enum.PartType.Ball
		glow(pearl, rgb(220, 250, 255), 20, 1)
	end
	-- crystals floating in the air above a spot, with a glow
	local function floatingCrystals(parent, at, cols)
		local g = onGround(at)
		for k = 1, rng:NextInteger(3, 5) do
			local h = rng:NextNumber(4, 8)
			local c = D("FloatingCrystal", V3(1.6, h, 1.6), CF(g + V3(rng:NextNumber(-6, 6), rng:NextNumber(10, 18), rng:NextNumber(-6, 6))) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)), cols[rng:NextInteger(1, #cols)], Mat.Neon, parent)
			c.Transparency = 0.15
			if k == 1 then glow(c, cols[1], 24, 1.4) end
		end
	end
	-- small glowing mushrooms / plants (bioluminescent)
	local function glowPlants(parent, at, col)
		for _ = 1, rng:NextInteger(3, 6) do
			local p = onGround(at + V3(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)))
			local h = rng:NextNumber(1, 2.6)
			D("Stem", V3(0.35, h, 0.35), CF(p + V3(0, h / 2, 0)), rgb(220, 220, 235), Mat.SmoothPlastic, parent)
			local cap = D("Cap", V3(0.5, rng:NextNumber(1.2, 2), rng:NextNumber(1.2, 2)), CF(p + V3(0, h, 0)) * CFrame.Angles(0, 0, math.pi / 2), col, Mat.Neon, parent)
			cap.Shape = Enum.PartType.Cylinder
		end
		glow(D("PlantGlow", V3(0.3, 0.3, 0.3), CF(onGround(at) + V3(0, 1.5, 0)), col, Mat.Neon, parent), col, 12, 0.8).Parent.Transparency = 1
	end
	-- a ring of glowing arcs standing on the ground (magic energy formation)
	local function energyRing(parent, at, rad, col)
		local g = onGround(at)
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2
			local p = g + V3(math.cos(a) * rad, 3 + math.sin(k * 1.3) * 1.5, math.sin(a) * rad)
			D("Energy", V3(0.6, 0.6, rad * 0.62), CFrame.lookAt(p, p + V3(-math.sin(a), 0, math.cos(a))), col, Mat.Neon, parent)
		end
		local core = D("EnergyCore", V3(3, 3, 3), CF(g + V3(0, 6, 0)), col, Mat.Neon, parent); core.Shape = Enum.PartType.Ball; glow(core, col, 30, 1.6)
	end
	local function miniMountain(parent, at, R, H, rockCol, topCol, mat, snowLine)
		mountain(parent, onGround(at) - V3(0, 2, 0), {
			{r = R, y = 0, jit = 0.2}, {r = R * 0.68, y = H * 0.4, jit = 0.22, yj = 4}, {r = R * 0.35, y = H * 0.78, jit = 0.25, yj = 3}, {r = 1, y = H, jit = 0, yj = 0},
		}, 8, function(ri, y) return (topCol and y - at.Y > H * (snowLine or 0.55)) and jitterCol(topCol, 0.03) or jitterCol(rockCol, 0.07) end, mat, onGround(at) + V3(0, H * 0.3, 0))
	end

	local decorate = { -- per island: tree builder, how many, and extra scattered details
		{tree = oak,      trees = 0, extra = function(f, p) flowers(f, p) end, extras = 8}, -- Starter Cove trees come from its own blocky woods
		{tree = palm,     trees = 16, extra = coral,      extras = 12},
		{tree = pine,     trees = 22, extra = function(f, p) -- little groups of snow-capped rocks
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
		{tree = function(f, b) spire(f, b, rgb(170, 90, 255)) end, trees = 14, extra = voidCrack, extras = 30},
		{tree = mushroom, trees = 18, extra = runeCircle, extras = 6},
	}

	for i, isl in C.Islands do
		print(("Building island %d of %d: %s ..."):format(i, #C.Islands, isl.Name))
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
			if t >= 1 then return math.max(-14, 1.5 - (t - 1) * 30) end -- beach sloping gently under the sea
			local hill = maxH * (1 - t) ^ 0.9 * (0.5 + 1.0 * (math.noise(x / 120 + seed, z / 120 - seed, 0.5) + 0.5))
			hill += 7 * math.noise(x / 45, z / 45, seed) + 3 * math.noise(x / 17, z / 17, seed + 3)
			do -- every island: rocky ridges and small valleys, with flat shelves / plateaus left for mining
				local tp = ({{8, 4}, {5, 3}, {16, 5}, {16, 6}, {11, 5}, {9, 4}})[i] -- {ridge height, valley depth}
				local ridge = 1 - math.abs(math.noise(x / 90 + seed, z / 90 - seed, 1.7)) * 2.2
				hill += tp[1] * math.max(0, ridge) ^ 3 * (1 - t) ^ 0.5
				hill -= tp[2] * math.max(0, math.noise(x / 70, z / 70, seed + 5)) -- valleys
				if math.noise(x / 140, z / 140, seed + 9) > 0.12 then hill = hill * 0.35 + math.floor(hill / 7 + 0.5) * 7 * 0.65 end -- flat shelves
			end
			local land = 3 + math.max(0, hill)
			local beachStart = i == 2 and 0.7 or 0.8 -- Coral Isle has wide sandy beaches
			if t > beachStart then land = land + (1.5 - land) * smooth((t - beachStart) / (1 - beachStart)) end -- sandy beach band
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
		if i == 1 then
			-- Starter Cove like Nihal's poster: chunky grass terraces with grey stone cliff sides, sand at the shore.
			-- Each terrace step is 6.5 studs so players can always jump up it.
			local CELL, STEP = 12, 6.5
			local function cellTop(cx, cz)
				local x, z = pos.X + (cx + 0.5) * CELL, pos.Z + (cz + 0.5) * CELL
				local h = heightAt(x, z)
				if h < 0.4 then return nil end
				local level = math.max(0, math.floor((h - 1.5) / STEP + 0.5))
				local dx, dz = x - pos.X, z - pos.Z
				local t = math.sqrt(dx * dx + dz * dz) / edgeR(math.atan2(dz, dx))
				return 2 + level * STEP, (level == 0 or t > 0.86) and "sand" or "grass"
			end
			curHeight = function(x, z)
				local dx, dz = x - pos.X, z - pos.Z
				if dx * dx + dz * dz > (r * 2) ^ 2 then return nil end
				local top = cellTop(math.floor(dx / CELL), math.floor(dz / CELL))
				return top or heightAt(x, z)
			end
			local n = math.ceil(r * 1.5 / CELL)
			local grass, stone, sand = pl.Ground[2], rgb(126, 128, 122), pl.Beach[2]
			for cz = -n, n do
				local cx = -n
				while cx <= n do
					local top, kind = cellTop(cx, cz)
					if not top then cx += 1 else
						local start = cx
						while cx + 1 <= n do
							local t2, k2 = cellTop(cx + 1, cz)
							if t2 ~= top or k2 ~= kind then break end
							cx += 1
						end
						local len = (cx - start + 1) * CELL
						local midX = pos.X + (start + cx + 1) / 2 * CELL
						local midZ = pos.Z + (cz + 0.5) * CELL
						local bodyH = top + 10
						if kind == "sand" then
							P("Sand", V3(len, bodyH, CELL), CF(midX, top - bodyH / 2, midZ), jitterCol(sand, 0.03), Mat.Sand, groundF)
						else
							P("Cliff", V3(len, bodyH - 1.4, CELL), CF(midX, top - 1.4 - (bodyH - 1.4) / 2, midZ), jitterCol(stone, 0.05), Mat.Slate, groundF)
							P("Grass", V3(len, 1.4, CELL), CF(midX, top - 0.7, midZ), jitterCol(grass, 0.04), Mat.Grass, groundF)
						end
						nParts += 2; if nParts % 150 == 0 then task.wait() end
						cx += 1
					end
				end
			end
		else
		local G = i == 4 and 30 or 34 -- ground triangle size (smaller = smoother but heavier)
		local n = math.ceil(r * 1.45 / G)
		local verts = {}
		for ix = -n, n do
			verts[ix] = {}
			for iz = -n, n do
				local jamt = 0.3 -- less jitter = less spiky, triangular coastline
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
		end -- (end of: terraces for Starter Cove / triangles for the other islands)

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
		for k = 1, 12 do -- (fewer loose rocks now that every island has rock groups, coasts and landmarks)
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
		-- ===== each island's own landmarks, clusters and paths =====
		local ex = folder("Landmarks")
		local used = {landmarkAt}
		local function spot(minD, maxD, gap)
			for _ = 1, 40 do
				local q = onLand(freeSpot(minD or 0.3, maxD or 0.75))
				if q then
					local ok = true
					for _, u in used do if (V3(q.X, 0, q.Z) - V3(u.X, 0, u.Z)).Magnitude < (gap or 70) then ok = false; break end end
					if ok then table.insert(used, q); return q end
				end
			end
		end
		local function coastPoint(a, k) local d = edgeR(a) * (k or 1); return V3(pos.X + math.cos(a) * d, 0, pos.Z + math.sin(a) * d) end
		-- rocky stretches of coast (in groups, so there are still open beaches between them)
		local function rockyCoast(count, col, mat, cap)
			local cf = folder("CoastRocks")
			for _ = 1, math.max(1, math.floor(count / 5)) do
				local a0 = rng:NextNumber(0, math.pi * 2)
				for k = 1, 5 do
					local c = coastPoint(a0 + k * 0.045, rng:NextNumber(0.95, 1.05))
					lowRock(cf, V3(c.X, groundY(c.X, c.Z) or 0, c.Z), rng:NextNumber(6, 15), col, mat, cap)
				end
			end
		end
		local plazaEdge = function(toward) local d = V3(toward.X - pos.X, 0, toward.Z - pos.Z).Unit; return onGround(pos + d * 62) end
		local paths = folder("Paths")

		if i == 1 then -- Starter Cove like Nihal's poster: lighthouse, waterfall + stream, cottages, blocky trees, hidden cave, fishing pier, stone paths
			local toCoast = function(p) return V3(p.X - pos.X, 0, p.Z - pos.Z).Unit end
			-- blocky tree: square trunk and 2-3 stacked leaf cubes
			local function blockTree(parent, g, h)
				local m = Instance.new("Model"); m.Name = "Tree"; m.Parent = parent
				D("Trunk", V3(1.8, h * 0.55, 1.8), CF(g + V3(0, h * 0.27, 0)), rgb(110, 78, 50), Mat.Wood, m)
				local greens = {rgb(64, 140, 60), rgb(84, 160, 66), rgb(52, 118, 52)}
				local s0 = rng:NextNumber(7, 10)
				for k = 0, rng:NextInteger(1, 2) do
					local s = s0 * (1 - k * 0.28)
					local c = P("Leaves", V3(s, s * 0.8, s), CF(g + V3(rng:NextNumber(-1, 1), h * 0.55 + k * s0 * 0.55, rng:NextNumber(-1, 1))) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0), greens[rng:NextInteger(1, 3)], Mat.Grass, m)
					c.CanCollide = false
				end
			end
			-- cosy wooden cottage with a sloped roof, warm windows and a lantern
			local function cottage(parent, g, face)
				local m = Instance.new("Model"); m.Name = "Cottage"; m.Parent = parent
				local cf = CFrame.lookAt(g, g + face)
				P("Walls", V3(14, 8, 10), cf * CF(0, 4, 0), rgb(150, 105, 65), Mat.WoodPlanks, m)
				P("Base", V3(15, 1, 11), cf * CF(0, 0.5, 0), rgb(120, 120, 118), Mat.Cobblestone, m)
				for s = -1, 1, 2 do
					local w = Instance.new("WedgePart"); w.Anchored = true; w.Size = V3(15.5, 5, 6); w.Color = rgb(150, 70, 45); w.Material = Mat.WoodPlanks
					w.CFrame = cf * CF(0, 10.5, s * 3) * CFrame.Angles(0, s > 0 and 0 or math.pi, 0); w.Parent = m
				end
				P("Chimney", V3(2, 6, 2), cf * CF(4.5, 12, 1), rgb(120, 110, 105), Mat.Brick, m)
				D("Door", V3(2.6, 5, 0.3), cf * CF(0, 2.5, -5.1), rgb(95, 62, 38), Mat.Wood, m)
				for s = -1, 1, 2 do glow(D("Window", V3(2.2, 2, 0.2), cf * CF(s * 4, 4.5, -5.1), rgb(255, 210, 130), Mat.Neon, m), rgb(255, 200, 120), 12, 0.8) end
				glow(D("Lantern", V3(0.7, 0.9, 0.7), cf * CF(2.2, 5.8, -5.5), rgb(255, 200, 110), Mat.Neon, m), rgb(255, 190, 110), 14, 1)
				return m
			end
			local function lantern(parent, g)
				D("Post", V3(0.5, 5, 0.5), CF(g + V3(0, 2.5, 0)), rgb(80, 60, 40), Mat.Wood, parent)
				glow(D("Lamp", V3(0.9, 1, 0.9), CF(g + V3(0, 5.3, 0)), rgb(255, 205, 120), Mat.Neon, parent), rgb(255, 195, 120), 16, 1)
			end
			-- stone path from a to b: flat tiles, with a step block wherever it climbs a terrace
			local function stonePath(parent, a, b)
				local dist = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Magnitude
				local n2 = math.floor(dist / 5)
				local dir = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Unit
				local prevY
				for s = 0, n2 do
					local p = a + dir * (s * 5)
					local y = (groundY(p.X, p.Z) or 2) + 0.15
					P("PathTile", V3(4.6, 0.3, 4.6), CF(p.X, y, p.Z) * CFrame.Angles(0, rng:NextNumber(-0.15, 0.15), 0), jitterCol(rgb(170, 165, 155), 0.06), Mat.Cobblestone, parent)
					if prevY and math.abs(y - prevY) > 1 then -- a step half way up so it's easy to walk
						local lo, hi = math.min(y, prevY), math.max(y, prevY)
						local q = p - dir * 2.5
						P("Step", V3(4.6, (hi - lo) / 2, 3), CF(q.X, lo + (hi - lo) / 4, q.Z), rgb(150, 145, 138), Mat.Cobblestone, parent)
					end
					if s % 6 == 3 then lantern(parent, V3(p.X, y, p.Z) + dir:Cross(V3(0, 1, 0)) * 3.5) end
					prevY = y
				end
			end
			-- find a spot with a tall drop in front of it (for the waterfall / cave)
			local function cliffSpot(minDrop, minD, maxD)
				local best, bestDrop, bestDir
				for _ = 1, 120 do
					local q = islandPoint(minD, maxD)
					local h0 = groundY(q.X, q.Z)
					if h0 and (q - pos).Magnitude > 85 and (V3(q.X, 0, q.Z) - V3(landmarkAt.X, 0, landmarkAt.Z)).Magnitude > 60 then
						local d = toCoast(q)
						local h1 = groundY(q.X + d.X * 14, q.Z + d.Z * 14)
						if h1 and h1 > 1 and h0 - h1 >= minDrop and h0 - h1 > (bestDrop or 0) then best, bestDrop, bestDir = q, h0 - h1, d end
					end
				end
				return best, bestDir, bestDrop
			end
			-- waterfall from a high terrace into a pool, then a stream down to the sea
			local wq, wd = cliffSpot(6.5 * 1.9, 0.2, 0.55)
			if wq then
				local wf = group("Waterfall", ex)
				local top = groundY(wq.X, wq.Z)
				local foot = wq + wd * 14
				local footY = groundY(foot.X, foot.Z)
				local fall = D("Waterfall", V3(9, top - footY + 1, 1.4), CFrame.lookAt(V3(wq.X + wd.X * 6.5, (top + footY) / 2, wq.Z + wd.Z * 6.5), V3(foot.X, (top + footY) / 2, foot.Z)), rgb(120, 205, 240), Mat.Glass, wf)
				fall.Transparency = 0.25
				local mist = Instance.new("ParticleEmitter"); mist.Rate, mist.Lifetime, mist.Speed, mist.SpreadAngle = 14, NumberRange.new(1, 2), NumberRange.new(2, 4), Vector2.new(60, 20)
				mist.Size, mist.Transparency, mist.Color = NumberSequence.new(1.5, 4), NumberSequence.new(0.5, 1), ColorSequence.new(rgb(235, 248, 255))
				local mp = D("Mist", V3(1, 1, 1), CF(foot.X, footY + 1, foot.Z), rgb(255, 255, 255), Mat.SmoothPlastic, wf); mp.Transparency = 1; mist.Parent = mp
				local pool = D("Pool", V3(18, 0.6, 18), CF(foot.X, footY + 0.35, foot.Z), rgb(90, 195, 230), Mat.Glass, wf); pool.Transparency = 0.2
				for k = 1, 6 do local a = k / 6 * math.pi * 2; P("PoolStone", V3(3, 1.6, 3), CF(foot.X + math.cos(a) * 10, footY + 0.6, foot.Z + math.sin(a) * 10) * CFrame.Angles(0, a, 0), rgb(140, 140, 135), Mat.Slate, wf) end
				-- the stream: flat water steps down to the shore, with small falls at each terrace
				local p, prevY = foot + wd * 12, footY
				for _ = 1, 40 do
					local y = groundY(p.X, p.Z)
					if not y or y < 1.2 then break end
					local wcf = CFrame.lookAt(V3(p.X, y + 0.3, p.Z), V3(p.X + wd.X, y + 0.3, p.Z + wd.Z))
					local seg = D("Stream", V3(7, 0.4, 12.5), wcf, rgb(95, 195, 230), Mat.Glass, wf); seg.Transparency = 0.2
					if prevY - y > 1 then
						local f2 = D("SmallFall", V3(7, prevY - y, 0.8), CFrame.lookAt(V3(p.X - wd.X * 6, (prevY + y) / 2 + 0.3, p.Z - wd.Z * 6), V3(p.X, (prevY + y) / 2 + 0.3, p.Z)), rgb(130, 210, 240), Mat.Glass, wf)
						f2.Transparency = 0.25
					end
					prevY = y
					wd = (wd + V3(rng:NextNumber(-0.25, 0.25), 0, rng:NextNumber(-0.25, 0.25))).Unit
					p = p + wd * 12
				end
				table.insert(formations, wq)
				stonePath(paths, plazaEdge(foot), foot - wd * 6)
			end
			-- hidden cave in a cliff face, with torches either side
			local cq, cd = cliffSpot(6.5 * 0.9, 0.45, 0.8)
			if cq then
				local cv = group("HiddenCave", ex)
				local lowY = groundY(cq.X + cd.X * 14, cq.Z + cd.Z * 14)
				local face = V3(cq.X + cd.X * 6.6, lowY, cq.Z + cd.Z * 6.6)
				local look = CFrame.lookAt(face, face + cd)
				D("CaveMouth", V3(7, math.min(6, groundY(cq.X, cq.Z) - lowY - 0.5), 1.2), look * CF(0, math.min(6, groundY(cq.X, cq.Z) - lowY - 0.5) / 2, 0.2), rgb(18, 15, 14), Mat.SmoothPlastic, cv)
				for s = -1, 1, 2 do
					P("ArchStone", V3(1.6, 6.5, 1.6), look * CF(s * 4.3, 3.25, -0.6), rgb(110, 108, 104), Mat.Cobblestone, cv)
					D("Torch", V3(0.35, 2.2, 0.35), look * CF(s * 5.6, 3.2, -1), rgb(90, 60, 35), Mat.Wood, cv)
					local fl = D("Flame", V3(0.6, 0.8, 0.6), look * CF(s * 5.6, 4.6, -1), rgb(255, 160, 60), Mat.Neon, cv); glow(fl, rgb(255, 160, 70), 14, 1.2)
					Instance.new("Fire", fl).Size = 2
				end
				P("Crate", V3(2.4, 2.4, 2.4), look * CF(-6.5, 1.2, -2.5) * CFrame.Angles(0, 0.4, 0), rgb(140, 100, 60), Mat.WoodPlanks, cv)
				table.insert(formations, face - cd * 8)
				stonePath(paths, plazaEdge(face), face - cd * 4)
			end
			-- two cottages on the terraces
			for k = 1, 2 do
				local q = spot(0.25, 0.55, 55)
				if q then cottage(group("Cottage", ex), q, (pos - q) * V3(1, 0, 1)); stonePath(paths, plazaEdge(q), q + (pos - q).Unit * 8) end
			end
			-- fishing pier off the beach
			local a = rng:NextNumber(0, math.pi * 2)
			local shore = coastPoint(a, 0.97)
			local out = V3(math.cos(a), 0, math.sin(a))
			local pier = group("FishingPier", ex)
			for k = 0, 9 do
				local p = shore + out * (k * 3.2)
				P("Plank", V3(6, 0.4, 3), CFrame.lookAt(V3(p.X, 2.4, p.Z), V3(p.X + out.X, 2.4, p.Z + out.Z)), jitterCol(rgb(140, 100, 62), 0.06), Mat.WoodPlanks, pier)
				if k % 3 == 0 then for s = -1, 1, 2 do D("Post", V3(0.7, 6, 0.7), CF(p + out:Cross(V3(0, 1, 0)) * s * 3 + V3(0, 0.5, 0)), rgb(95, 68, 45), Mat.Wood, pier) end end
			end
			lantern(pier, shore + out * 29 + V3(0, 2.6, 0))
			-- blocky trees in small woods, bushes and flowers
			for _ = 1, 5 do
				local q = spot(0.2, 0.8, 45)
				if q then
					for _ = 1, rng:NextInteger(4, 7) do
						local g = onGround(q + V3(rng:NextNumber(-18, 18), 0, rng:NextNumber(-18, 18)))
						if g.Y > 4 then blockTree(treesF, g, rng:NextNumber(10, 15)) end
					end
				end
			end
			for _ = 1, 14 do
				local g = onLand(freeSpot(0.15, 0.85))
				if g and g.Y > 4 then
					if rng:NextNumber() < 0.5 then D("Bush", V3(4, 3, 4), CF(g + V3(0, 1.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0), rgb(70, 150, 62), Mat.Grass, detailsF)
					else flowers(detailsF, g) end
				end
			end
			stonePath(paths, plazaEdge(landmarkAt), landmarkAt + (pos - landmarkAt).Unit * 16)

		elseif i == 2 then -- Coral Isle: tropical - lagoons, coral everywhere, giant coral, arch, coral cave, waterfall, seashell, coral garden, palm beach
			for _ = 1, 3 do local q = spot(0.25, 0.65, 60); if q then lagoon(group("Lagoon", ex), q, rng:NextNumber(18, 30), rgb(70, 210, 215), Mat.Glass, rgb(242, 224, 178), Mat.Sand, 0.3) end end
			local gc = onLand(pos + V3(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit * 105) or spot(0.2, 0.4)
			if gc then -- giant coral formation near the middle (a landmark you see from the spawn)
				local g = group("GiantCoral", ex)
				for k = 1, 3 do branchCoral(g, gc + V3(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6)), coralCols[k], 2.6) end
				fanCoral(g, gc + V3(8, 0, 2), coralCols[4], 2.2); mushroomCoral(g, gc + V3(-7, 0, -4), coralCols[6], 1.8)
				coralCluster(g, gc, 14, 8, 1.1)
				table.insert(used, gc); table.insert(formations, gc)
				windingPath(paths, plazaEdge(gc), gc, 6, rgb(235, 215, 170), Mat.Sand)
			end
			local q = spot(0.4, 0.75); if q then rockArch(group("RockArch", ex), q, 24, rgb(205, 170, 125), Mat.Sandstone); coralCluster(group("ArchCoral", ex), q, 10, 5); table.insert(formations, q) end
			q = spot(0.45, 0.8); if q then cave(group("CoralCave", ex), q, rgb(200, 165, 120), Mat.Sandstone, rgb(90, 230, 230)); coralCluster(group("CaveCoral", ex), q, 18, 6); table.insert(formations, q) end
			q = spot(0.35, 0.6); if q then waterfall(group("Waterfall", ex), q, 20, rgb(200, 165, 120), Mat.Sandstone); table.insert(formations, q) end
			q = spot(0.3, 0.7); if q then seashell(group("GiantSeashell", ex), q, 1.3); windingPath(paths, plazaEdge(q), q, 6, rgb(235, 215, 170), Mat.Sand) end
			q = spot(0.3, 0.7)
			if q then -- coral garden with gentle bubbles
				local g = group("CoralGarden", ex)
				coralCluster(g, q, 22, 16, 1)
				local b = D("Bubbles", V3(1, 1, 1), CF(q + V3(0, 1, 0)), rgb(255, 255, 255), Mat.SmoothPlastic, g); b.Transparency = 1
				local e = Instance.new("ParticleEmitter"); e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = 6, NumberRange.new(2, 4), NumberRange.new(2, 4), Vector2.new(30, 30)
				e.Size, e.Transparency, e.Color = NumberSequence.new(0.5, 0.2), NumberSequence.new(0.3, 1), ColorSequence.new(rgb(200, 245, 255)); e.Parent = b
				table.insert(formations, q)
			end
			for _ = 1, 2 do -- palm beaches on the shore
				local a = rng:NextNumber(0, math.pi * 2)
				local c = coastPoint(a, 0.86)
				treeCluster(treesF, V3(c.X, 0, c.Z), 6, palm, 18)
			end
			for _ = 1, 6 do local a = rng:NextNumber(0, math.pi * 2); coralCluster(group("ShoreCoral", ex), coastPoint(a, 0.9), 8, 4, 0.8) end
			for _ = 1, 5 do local q2 = spot(0.15, 0.8, 40); if q2 then coralCluster(group("Coral", ex), q2, 9, rng:NextInteger(3, 6), rng:NextNumber(0.8, 1.2)); table.insert(formations, q2) end end
			rockyCoast(10, rgb(200, 165, 120), Mat.Sandstone)

		elseif i == 3 then -- Frostpeak: snowy mountains, frozen lakes, ice cave, frozen waterfall, ice crystals, bridge, research hut, snowy mining camp
			local ice = {rgb(170, 225, 255), rgb(200, 240, 255), rgb(130, 200, 250)}
			for _ = 1, 2 do local q = spot(0.45, 0.78); if q then miniMountain(group("SnowMountain", ex), q, rng:NextNumber(40, 55), rng:NextNumber(48, 64), rgb(110, 116, 128), rgb(242, 247, 252), Mat.Slate, 0.4); table.insert(formations, q + V3(50, 0, 0)) end end
			local lake = spot(0.3, 0.65)
			if lake then
				lagoon(group("FrozenLake", ex), lake, 26, rgb(180, 220, 245), Mat.Ice, rgb(235, 242, 250), Mat.Snow, 0.05)
				local a = rng:NextNumber(0, math.pi * 2); local d = V3(math.cos(a), 0, math.sin(a))
				bridge(group("FrozenBridge", ex), onGround(lake + d * 30), onGround(lake - d * 30), rgb(185, 225, 245), Mat.Ice)
			end
			local q = spot(0.45, 0.8); if q then cave(group("IceCave", ex), q, rgb(160, 200, 225), Mat.Glacier, rgb(140, 210, 255)); crystalCluster(group("CaveIce", ex), q, 1.2, false, ice, Mat.Ice); table.insert(formations, q) end
			q = spot(0.35, 0.65); if q then waterfall(group("FrozenWaterfall", ex), q, 26, rgb(110, 116, 128), Mat.Slate, true); table.insert(formations, q) end
			for _ = 1, 3 do local q2 = spot(0.25, 0.8, 50); if q2 then crystalCluster(group("IceCrystals", ex), q2, rng:NextNumber(1.6, 2.4), false, ice, Mat.Ice); table.insert(formations, q2) end end
			q = spot(0.3, 0.7); if q then local h = researchHut(group("ResearchHut", ex), q); windingPath(paths, plazaEdge(h), h, 6, rgb(215, 225, 235), Mat.Snow) end
			q = spot(0.3, 0.7); if q then local c = miningCamp(group("SnowyMiningCamp", ex), q, true); table.insert(formations, c); windingPath(paths, plazaEdge(c), c, 6, rgb(215, 225, 235), Mat.Snow) end
			rockyCoast(20, rgb(110, 114, 124), Mat.Slate, rgb(244, 248, 252))

		elseif i == 4 then -- Ember Atoll: places to explore + rocky coast + lava details round the volcano
			local q = spot(); if q then cave(group("Cave", ex), q); table.insert(formations, q) end
			q = spot(); if q then rockArch(group("RockArch", ex), q, rng:NextNumber(20, 26)); table.insert(formations, q) end
			q = spot(); if q then rockArch(group("RockArch", ex), q, rng:NextNumber(16, 20)) end
			q = spot(); if q then platform(group("RaisedPlatform", ex), q); table.insert(formations, q) end
			q = spot(); if q then crystalCluster(group("CrystalFormation", ex), q, 2.2); table.insert(formations, q) end
			q = spot(); if q then crater(group("Crater", ex), q, rng:NextNumber(9, 13)); table.insert(formations, q) end
			for _ = 1, 3 do q = spot(0.3, 0.75, 40); if q then crater(group("SmallCrater", ex), q, rng:NextNumber(5, 7)) end end
			q = spot(); if q then -- a bigger lava pool ringed by rocks
				local lp = group("LavaPool", ex)
				local d = cyl(lp, "Lava", 34, 0.6, q + V3(0, 0.35, 0), lavaC, Mat.Neon); glow(d, lavaC, 40, 1.5)
				for k = 1, 10 do local a = k / 10 * math.pi * 2; lowRock(lp, onGround(q + V3(math.cos(a), 0, math.sin(a)) * 18), rng:NextNumber(5, 9), basalt, Mat.Basalt) end
			end
			rockyCoast(26, basalt, Mat.Basalt)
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
			windingPath(paths, plazaEdge(landmarkAt), onGround(landmarkAt + (pos - landmarkAt).Unit * 140), 6, rgb(90, 70, 60), Mat.Basalt)

		elseif i == 5 then -- Void Reef: glowing crystals, glowing plants, floating rocks, energy ring, glowing lake, mysterious cave
			local cyan, violet = rgb(90, 230, 255), rgb(190, 120, 255)
			for _ = 1, 4 do local q = spot(0.25, 0.8, 55); if q then crystalCluster(group("GlowCrystals", ex), q, rng:NextNumber(1.4, 2.2), false, {cyan, violet, rgb(140, 170, 255)}); table.insert(formations, q) end end
			for _ = 1, 8 do local q = spot(0.15, 0.85, 30); if q then glowPlants(group("GlowPlants", ex), q, rng:NextNumber() < 0.5 and cyan or violet) end end
			for _ = 1, 6 do local q = spot(0.2, 0.8, 40); if q then floatRock(group("FloatingRock", ex), q + V3(0, rng:NextNumber(14, 30), 0), rng:NextNumber(8, 16), rgb(80, 62, 115), Mat.Slate) end end
			local q = spot(0.35, 0.7); if q then energyRing(group("EnergyRing", ex), q, 12, violet); windingPath(paths, plazaEdge(q), q, 5, rgb(110, 90, 150), Mat.Slate) end
			q = spot(0.3, 0.65)
			if q then -- glowing lake
				local g = group("GlowingLake", ex)
				lagoon(g, q, 26, rgb(80, 200, 240), Mat.Glass, rgb(70, 56, 100), Mat.Slate, 0.2)
				glow(D("LakeGlow", V3(1, 1, 1), CF(q + V3(0, 2, 0)), cyan, Mat.Neon, g), cyan, 40, 1.2).Parent.Transparency = 1
				for _ = 1, 4 do glowPlants(g, q + V3(rng:NextNumber(-30, 30), 0, rng:NextNumber(-30, 30)), cyan) end
				table.insert(formations, q)
			end
			q = spot(0.45, 0.8); if q then cave(group("MysteriousCave", ex), q, rgb(80, 62, 115), Mat.Slate, violet); table.insert(formations, q) end
			for _ = 1, 4 do local q2 = spot(0.2, 0.8, 30); if q2 then glowCrack(group("EnergyCrack", ex), q2, rng:NextNumber(16, 26), violet) end end
			rockyCoast(16, rgb(80, 62, 115), Mat.Slate)

		elseif i == 6 then -- Arcane Isle: giant purple crystals, crystal cave, energy streams from the tower, rock bridges, floating crystals, glowing cracks
			local purples = {rgb(180, 110, 255), rgb(220, 150, 255), rgb(140, 90, 240)}
			for _ = 1, 3 do local q = spot(0.3, 0.75, 60); if q then crystalCluster(group("GiantCrystal", ex), q, rng:NextNumber(2.6, 3.4), false, purples); table.insert(formations, q) end end
			for _ = 1, 6 do local q = spot(0.15, 0.85, 35); if q then crystalCluster(group("CrystalCluster", ex), q, rng:NextNumber(0.8, 1.3), false, purples) end end
			for k = 1, 8 do local a = k / 8 * math.pi * 2; crystalCluster(group("TowerCrystals", ex), onGround(landmarkAt + V3(math.cos(a), 0, math.sin(a)) * 20), 0.9, false, purples) end
			local q = spot(0.45, 0.8); if q then cave(group("CrystalCave", ex), q, rgb(108, 98, 130), Mat.Slate, rgb(200, 130, 255)); crystalCluster(group("CaveCrystals", ex), q, 1.3, false, purples); table.insert(formations, q) end
			for _ = 1, 2 do local q2 = spot(0.35, 0.75); if q2 then rockArch(group("RockBridge", ex), q2, rng:NextNumber(22, 28), rgb(108, 98, 130), Mat.Slate); table.insert(formations, q2) end end
			for _ = 1, 2 do local q2 = spot(0.3, 0.7); if q2 then floatingCrystals(group("FloatingCrystals", ex), q2, purples) end end
			for k = 1, 3 do -- energy streams running out from the wizard tower
				local a = k / 3 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
				windingPath(group("EnergyStream", ex), onGround(landmarkAt + V3(math.cos(a), 0, math.sin(a)) * 16), onGround(landmarkAt + V3(math.cos(a), 0, math.sin(a)) * 90), 1.4, rgb(200, 130, 255), Mat.Neon, 0.35)
			end
			for _ = 1, 6 do local q2 = spot(0.2, 0.85, 30); if q2 then glowCrack(group("GlowCrack", ex), q2, rng:NextNumber(14, 24), rgb(200, 130, 255)) end end
			windingPath(paths, plazaEdge(landmarkAt), onGround(landmarkAt + (pos - landmarkAt).Unit * 24), 6, rgb(150, 135, 175), Mat.Slate)
			rockyCoast(12, rgb(108, 98, 130), Mat.Slate)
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
