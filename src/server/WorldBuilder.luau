-- ModuleScript (ServerScriptService.Server.WorldBuilder)
-- Builds the ocean, the islands (terrain), landmarks, rock nodes, merchants, docks and lighting.
--
-- BUILD IT INTO YOUR PLACE (so you can see and edit everything in Studio):
--   1. Rojo connected, NOT playing. View tab -> Command Bar.
--   2. Paste this and press Enter:   require(game.ServerScriptService.Server.WorldBuilder).Build()
--   3. Wait until Output says "World built". Then File -> Save (or Publish).
-- After that the game uses YOUR saved world and never rebuilds it. Edit it freely.
-- Running Build() again throws away the world (and terrain) and makes a fresh one.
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
		return P(name, V3(h, diam, diam), CF(pos) * CFrame.Angles(0, 0, math.pi / 2), color, mat, parent)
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

	-- ===== Ground height (islands are terrain now, so everything is placed on the real ground) =====
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = {T}
	rayParams.IgnoreWater = true
	local function groundY(x, z)
		local hit = workspace:Raycast(V3(x, 400, z), V3(0, -460, 0), rayParams)
		return hit and hit.Position.Y or nil
	end
	local function onGround(p) return V3(p.X, groundY(p.X, p.Z) or 4, p.Z) end

	-- ===== Scenery pieces =====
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
	local function oak(parent, base, h)
		D("Trunk", V3(1.6, h, 1.6), CF(base + V3(0, h / 2, 0)), rgb(100, 72, 48), Mat.Wood, parent)
		for k = 1, 5 do
			local s = rng:NextNumber(7, 11)
			local b = D("Leaves", V3(s, s * 0.8, s), CF(base + V3(rng:NextNumber(-3, 3), h + rng:NextNumber(-1, 3), rng:NextNumber(-3, 3))), rgb(70, 130, 55):Lerp(rgb(110, 165, 70), rng:NextNumber()), Mat.Grass, parent)
			b.Shape = Enum.PartType.Ball
		end
	end
	local function pine(parent, base, h)
		D("Trunk", V3(h, 1.2, 1.2), CF(base + V3(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), rgb(95, 70, 50), Mat.Wood, parent)
		for k = 0, 2 do
			local d = 9 - k * 2.8
			D("Tier", V3(3, d, d), CF(base + V3(0, h * 0.45 + k * 3.2, 0)) * CFrame.Angles(0, 0, math.pi / 2), k == 2 and rgb(235, 245, 255) or rgb(40, 95, 70), Mat.Grass, parent)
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
	local function mushroom(parent, base, h)
		D("Stem", V3(h, 2, 2), CF(base + V3(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), rgb(235, 225, 210), Mat.SmoothPlastic, parent).Shape = Enum.PartType.Cylinder
		local capCol = ({rgb(170, 90, 255), rgb(90, 200, 255), rgb(255, 110, 200)})[rng:NextInteger(1, 3)]
		local cap = D("Cap", V3(h * 0.9, h * 0.45, h * 0.9), CF(base + V3(0, h, 0)), capCol, Mat.SmoothPlastic, parent); cap.Shape = Enum.PartType.Ball
		for k = 1, 4 do D("Spot", V3(0.9, 0.9, 0.9), CF(base + V3(math.cos(k * 1.6) * h * 0.28, h + h * 0.16, math.sin(k * 1.6) * h * 0.28)), rgb(255, 255, 255), Mat.Neon, parent).Shape = Enum.PartType.Ball end
		glow(cap, capCol, 16, 0.8)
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
	landmarks[1] = function(f, at) -- lighthouse on a rocky hill
		T:FillBall(at + V3(0, -10, 0), 30, Mat.Rock)
		local top = groundY(at.X, at.Z) or at.Y
		local b = V3(at.X, top, at.Z)
		for k = 0, 5 do cyl(f, "Lighthouse", 14 - k, 8, b + V3(0, 4 + k * 8, 0), k % 2 == 0 and rgb(240, 240, 240) or rgb(210, 60, 60), Mat.SmoothPlastic) end
		local lamp = P("Lamp", V3(6, 6, 6), CF(b + V3(0, 54, 0)), rgb(255, 230, 150), Mat.Neon, f); lamp.Shape = Enum.PartType.Ball; glow(lamp, rgb(255, 230, 150), 60, 3)
	end
	landmarks[2] = function(f, at) -- giant clam in a lagoon, coral arches
		T:FillCylinder(CF(at + V3(0, -1, 0)), 8, 45, Mat.Water)
		T:FillCylinder(CF(at + V3(0, -6, 0)), 2, 45, Mat.Sand)
		P("Clam", V3(30, 8, 26), CF(at + V3(0, 1, 0)), rgb(235, 200, 215), Mat.SmoothPlastic, f)
		P("ClamTop", V3(30, 3, 26), CF(at + V3(0, 10, 8)) * CFrame.Angles(math.rad(-40), 0, 0), rgb(235, 200, 215), Mat.SmoothPlastic, f)
		local pearl = P("Pearl", V3(8, 8, 8), CF(at + V3(0, 8, 0)), rgb(255, 250, 255), Mat.Glass, f); pearl.Shape = Enum.PartType.Ball; glow(pearl, rgb(200, 255, 255), 30, 2)
		for k = 1, 4 do
			local c = onGround(at + V3(math.cos(k * 1.6) * 70, 0, math.sin(k * 1.6) * 70))
			for s = -1, 1, 2 do P("Coral", V3(3, 22, 3), CF(c + V3(s * 7, 10, 0)) * CFrame.Angles(0, 0, s * 0.25), rgb(255, 110, 140):Lerp(rgb(255, 170, 90), k / 4), Mat.SmoothPlastic, f) end
			P("Coral", V3(20, 3, 3), CF(c + V3(0, 21, 0)), rgb(255, 120, 150), Mat.SmoothPlastic, f)
		end
	end
	landmarks[3] = function(f, at) -- snowy mountain (terrain) + frozen lake
		for k = 0, 8 do T:FillCylinder(CF(at + V3(0, 6 + k * 11, 0)), 12, 80 - k * 8.5, k >= 5 and Mat.Snow or Mat.Rock) end
		T:FillBall(at + V3(0, 100, 0), 14, Mat.Snow)
		local lake = at + V3(130, 0, -50)
		T:FillCylinder(CF(lake + V3(0, 0.5, 0)), 3, 45, Mat.Ice)
	end
	landmarks[4] = function(f, at) -- volcano (terrain) with a lava crater and lava rivers
		for k = 0, 8 do T:FillCylinder(CF(at + V3(0, 6 + k * 12, 0)), 13, 85 - k * 8.5, Mat.Basalt) end
		T:FillCylinder(CF(at + V3(0, 104, 0)), 14, 16, Mat.Air)
		T:FillCylinder(CF(at + V3(0, 96, 0)), 2, 16, Mat.CrackedLava)
		local lava = cyl(f, "Lava", 30, 1, at + V3(0, 98, 0), rgb(255, 90, 20), Mat.Neon); glow(lava, rgb(255, 100, 30), 60, 3)
		local smoke = Instance.new("Smoke", lava); smoke.Size, smoke.RiseVelocity, smoke.Color, smoke.Opacity = 25, 12, rgb(60, 55, 55), 0.25
		for k = 1, 5 do
			local a = k * 1.25
			T:FillBlock(CF(at + V3(math.cos(a) * 120, 3.5, math.sin(a) * 120)) * CFrame.Angles(0, -a, 0), V3(70, 2, 8), Mat.CrackedLava)
		end
	end
	landmarks[5] = function(f, at) -- void portal ring + floating terrain rocks
		for k = 0, 23 do
			local a = k / 24 * math.pi * 2
			P("Portal", V3(4, 4, 6), CF(at + V3(math.cos(a) * 20, 24 + math.sin(a) * 20, 0)) * CFrame.Angles(0, 0, a), rgb(110, 60, 190), Mat.Slate, f)
		end
		local core = D("PortalCore", V3(1, 36, 36), CF(at + V3(0, 24, 0)) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(200, 120, 255), Mat.Neon, f)
		core.Shape = Enum.PartType.Cylinder; core.Transparency = 0.4; glow(core, rgb(200, 120, 255), 60, 3)
		for _ = 1, 12 do
			T:FillBall(at + V3(rng:NextNumber(-160, 160), rng:NextNumber(30, 90), rng:NextNumber(-160, 160)), rng:NextNumber(6, 16), Mat.Slate)
		end
	end
	landmarks[6] = function(f, at) -- wizard tower
		for k = 0, 5 do cyl(f, "Tower", 26 - k * 2, 10, at + V3(0, 5 + k * 10, 0), rgb(110, 95, 140), Mat.Cobblestone) end
		local roof = P("Roof", V3(26, 18, 26), CF(at + V3(0, 68, 0)), rgb(90, 50, 160), Mat.Slate, f); roof.Shape = Enum.PartType.Ball
		local orb = P("Orb", V3(6, 6, 6), CF(at + V3(0, 82, 0)), rgb(200, 140, 255), Mat.Neon, f); orb.Shape = Enum.PartType.Ball; glow(orb, rgb(200, 140, 255), 50, 3)
	end

	-- ===== Islands =====
	local decorate = { -- per island: tree builder, how many, and extra scattered details
		{tree = oak,      trees = 30, extra = function(f, p) if rng:NextNumber() < 0.5 then flowers(f, p) else campfire(f, p + V3(0, 0.3, 0)) end end, extras = 14},
		{tree = palm,     trees = 30, extra = coral,      extras = 26},
		{tree = pine,     trees = 40, extra = iceSpike,   extras = 22},
		{tree = deadTree, trees = 22, extra = function(f, p) local v = D("Vent", V3(3, 1, 3), CF(p + V3(0, 0.3, 0)), rgb(40, 35, 35), Mat.Basalt, f); local s = Instance.new("Smoke", v); s.Size, s.RiseVelocity, s.Opacity, s.Color = 6, 8, 0.3, rgb(80, 75, 75) end, extras = 14},
		{tree = function(f, b) spire(f, b, rgb(170, 90, 255)) end, trees = 26, extra = voidCrack, extras = 30},
		{tree = mushroom, trees = 18, extra = runeCircle, extras = 6},
	}

	for i, isl in C.Islands do
		local pos, r, look = isl.Pos, isl.Radius, isl.Look
		local f = Instance.new("Folder"); f.Name = isl.Name; f.Parent = world

		-- terrain: an irregular, realistic coastline and terraced hills with rock cliffs and grass on top
		local seed = i * 17.31
		local function edgeR(ang) -- how far the coast is in this direction (bumpy, different for every island)
			local n1 = math.noise(math.cos(ang) * 1.4 + seed, math.sin(ang) * 1.4 - seed, 0.37)
			local n2 = math.noise(math.cos(ang) * 3.3 - seed, math.sin(ang) * 3.3 + seed, 2.71)
			return r * (0.86 + n1 * 0.55 + n2 * 0.2)
		end
		local CELL, step, maxH = 12, look.Step, look.MaxH
		local plazaH -- ground height of the flat plaza in the middle
		local function heightAt(x, z)
			local dx, dz = x - pos.X, z - pos.Z
			local d = math.sqrt(dx * dx + dz * dz)
			local e = edgeR(math.atan2(dz, dx))
			local t = d / e
			if t >= 1.2 then return nil end
			if t >= 1 then return 2 - (t - 1) * 55 end -- beach sloping under the sea
			local hill = maxH * (1 - t) ^ 0.85 * (0.7 + 0.6 * (math.noise(x / 110 + seed, z / 110 - seed, 0.5) + 0.5))
			hill += 5 * math.noise(x / 37, z / 37, seed)
			local land = 4 + math.max(0, hill)
			land = 4 + math.floor((land - 4) / step) * step -- terraces
			if t > 0.86 then land = math.min(land, 2 + (1 - t) * 30) end -- sandy beach band
			return land
		end
		plazaH = heightAt(pos.X + 0.01, pos.Z)
		local count = 0
		for x = pos.X - r * 1.45, pos.X + r * 1.45, CELL do
			for z = pos.Z - r * 1.45, pos.Z + r * 1.45, CELL do
				local h = heightAt(x, z)
				if h then
					local dc = math.sqrt((x - pos.X) ^ 2 + (z - pos.Z) ^ 2)
					if dc < 75 then h = plazaH end -- flat plaza
					local top = h
					local beach = top < 4.5
					local bottom = -24
					if beach then
						T:FillBlock(CF(x, (bottom + top) / 2, z), V3(CELL, top - bottom, CELL), look.Beach)
					else
						T:FillBlock(CF(x, (bottom + top - 4) / 2, z), V3(CELL, top - 4 - bottom, CELL), look.Cliff) -- rock walls
						T:FillBlock(CF(x, top - 2, z), V3(CELL, 4, CELL), look.Ground)                          -- grass (etc.) on top
					end
					count += 1
					if count % 300 == 0 then task.wait() end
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
				if (p - pos).Magnitude > 80 and (p - landmarkAt).Magnitude > 110 then return p end
			end
			return islandPoint(minD, maxD)
		end
		if i == 1 then T:FillCylinder(CF(onGround(freeSpot(0.3, 0.6)) + V3(0, -3, 0)), 6, 22, Mat.Water) end -- a pond
		if i == 2 then for _ = 1, 4 do T:FillCylinder(CF(onGround(freeSpot(0.25, 0.7)) + V3(0, -3, 0)), 6, rng:NextNumber(18, 32), Mat.Water) end end -- lagoons
		if i == 4 then for _ = 1, 8 do T:FillCylinder(CF(onGround(freeSpot(0.2, 0.8)) + V3(0, -0.5, 0)), 2, rng:NextNumber(10, 22), Mat.CrackedLava) end end -- lava cracks
		if i == 3 then for _ = 1, 4 do T:FillCylinder(CF(onGround(freeSpot(0.2, 0.8)) + V3(0, -0.5, 0)), 2, rng:NextNumber(12, 26), Mat.Glacier) end end -- ice patches

		local function group(name, parent) local m = Instance.new("Model"); m.Name = name; m.Parent = parent; return m end
		local function folder(name) local x = Instance.new("Folder"); x.Name = name; x.Parent = f; return x end
		local lg = onGround(landmarkAt)
		landmarks[i](group("Landmark", f), lg)

		-- trees, boulders, island details
		local deco = decorate[i]
		local function onLand(p) local y = groundY(p.X, p.Z); return y and y > 1.5 and V3(p.X, y, p.Z) or nil end
		local rocksF, treesF, detailsF = folder("Rocks"), folder("Trees"), folder("Details")
		for _ = 1, 16 do
			local g = onLand(freeSpot(0.1, 0.85))
			if g then
				local s = rng:NextNumber(4, 10)
				local b = P("Boulder", V3(s, s * 0.8, s * 1.1), CF(g + V3(0, s * 0.1, 0)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 6), 0), rgb(120, 118, 115):Lerp(isl.Crystal, 0.15), Mat.Rock, rocksF)
				b.Shape = Enum.PartType.Ball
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
				local g = onLand(freeSpot(0.15, 0.82))
				if g then
					local s = rng:NextNumber(4.5, 7.5)
					local node = P("OreNode", V3(s, s * 0.75, s), CF(g.X, g.Y + s * 0.375 - 0.6, g.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rgb(120, 120, 120), Mat.Slate, nf)
					local o = C.RollOre(isl, 1, function() return rng:NextNumber() end)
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
