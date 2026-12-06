-- Script | Put in: ServerScriptService | Name: WorldServer
-- Builds the ocean, islands, trees, docks, ore nodes, shop stall, lighting and the boat system.
local RS, CS, Lighting, RunService, Players = game:GetService("ReplicatedStorage"), game:GetService("CollectionService"),
	game:GetService("Lighting"), game:GetService("RunService"), game:GetService("Players")
local C = require(RS:WaitForChild("Shared"):WaitForChild("MiningConfig"))
local rng = Random.new(1337)
local M = Enum.Material
local world = Instance.new("Folder"); world.Name = "MiningWorld"; world.Parent = workspace
-- Remove the default Baseplate + spawn from the Studio template (they block the ocean and boats)
for _, n in {"Baseplate", "SpawnLocation"} do local old = workspace:FindFirstChild(n); if old then old:Destroy() end end
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local function P(name, size, cf, color, mat, parent)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame, p.Color = name, true, size, cf, color
	p.Material = mat or M.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent or world
	return p
end
local function D(...) local p = P(...); p.CanCollide = false; return p end -- decoration (no collision)
local function glow(part, color, range, bright)
	local l = Instance.new("PointLight"); l.Color, l.Range, l.Brightness = color, range or 12, bright or 1; l.Parent = part
end
local function label(part, text, offset)
	local b = Instance.new("BillboardGui"); b.Size = UDim2.fromOffset(220, 40); b.StudsOffset = Vector3.new(0, offset or 4, 0); b.AlwaysOnTop = true; b.MaxDistance = 120; b.Parent = part
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1,1); t.BackgroundTransparency = 1; t.Text = text; t.TextScaled = true
	t.Font = Enum.Font.GothamBold; t.TextColor3 = Color3.new(1,1,1); t.TextStrokeTransparency = 0.4; t.Parent = b
end
local function prompt(part, action, object, hold)
	local pp = Instance.new("ProximityPrompt"); pp.ActionText, pp.ObjectText, pp.HoldDuration, pp.MaxActivationDistance = action, object, hold or 0.3, 14; pp.RequiresLineOfSight = false; pp.Parent = part
	return pp
end

-- Per-island look: tree style + crystal color
local styles = {
	{tree = "palm",  crystal = rgb(215,130,80)},
	{tree = "palm",  crystal = rgb(90,230,220)},
	{tree = "pine",  crystal = rgb(140,200,255)},
	{tree = "spire", crystal = rgb(255,110,50)},
	{tree = "spire", crystal = rgb(170,90,255)},
	{tree = "spire", crystal = rgb(200,140,255)}, -- Arcane Isle (no ore nodes)
}

-- Golden-hour lighting
Lighting.ClockTime, Lighting.Brightness, Lighting.OutdoorAmbient = 17.3, 2, rgb(120,110,140)
local atm = Instance.new("Atmosphere", Lighting); atm.Density, atm.Color, atm.Decay, atm.Haze = 0.3, rgb(255,200,170), rgb(255,150,120), 1.2
local bloom = Instance.new("BloomEffect", Lighting); bloom.Intensity, bloom.Size, bloom.Threshold = 0.4, 30, 1.2
local cc = Instance.new("ColorCorrectionEffect", Lighting); cc.Saturation, cc.Contrast, cc.TintColor = 0.15, 0.05, rgb(255,240,230)
local rays = Instance.new("SunRaysEffect", Lighting); rays.Intensity, rays.Spread = 0.15, 0.8

-- Ocean + clouds
local T = workspace.Terrain
T.WaterColor, T.WaterTransparency, T.WaterWaveSize, T.WaterWaveSpeed, T.WaterReflectance = rgb(40,120,170), 0.7, 0.3, 8, 0.4
local clouds = Instance.new("Clouds", T); clouds.Cover, clouds.Density = 0.55, 0.6
P("SeaFloor", Vector3.new(4200, 2, 4200), CFrame.new(0,-17,0), rgb(200,185,140), M.Sand)
task.spawn(function()
	for x = -2, 1 do for z = -2, 1 do
		T:FillBlock(CFrame.new(x*1000+500, -8, z*1000+500), Vector3.new(1000,16,1000), M.Water); task.wait()
	end end
end)

-- ===== Boats =====
local boats = {}
local function spawnBoat(plr, cf)
	if boats[plr] then boats[plr].model:Destroy() end
	local m = Instance.new("Model"); m.Name = plr.Name.."'s Boat"
	local hull = P("Hull", Vector3.new(7,1.2,13), cf, rgb(105,70,45), M.Wood, m); hull.Anchored = false
	local function add(size, off, color, mat, class)
		local p = Instance.new(class or "Part"); p.Size = size; p.CFrame = cf * off; p.Color = color; p.Material = mat or M.Wood; p.Anchored = false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth; p.Parent = m
		local w = Instance.new("WeldConstraint"); w.Part0, w.Part1 = hull, p; w.Parent = p
		return p
	end
	local side, deck, dark = rgb(140,95,60), rgb(185,145,100), rgb(70,45,30)
	add(Vector3.new(0.7,2.6,13), CFrame.new(3.65,1.3,0), side); add(Vector3.new(0.7,2.6,13), CFrame.new(-3.65,1.3,0), side)  -- sides
	add(Vector3.new(7.4,2.6,0.7), CFrame.new(0,1.3,6.5), side)                                                              -- stern
	add(Vector3.new(0.7,2.6,6.2), CFrame.new(1.8,1.3,-9) * CFrame.Angles(0,math.rad(36),0), side)                           -- bow planks
	add(Vector3.new(0.7,2.6,6.2), CFrame.new(-1.8,1.3,-9) * CFrame.Angles(0,math.rad(-36),0), side)
	add(Vector3.new(3.4,1.2,5), CFrame.new(0,0,-9), rgb(105,70,45))                                                         -- bow floor
	add(Vector3.new(6.4,0.2,12.5), CFrame.new(0,0.7,0), deck, M.WoodPlanks)                                                  -- deck
	add(Vector3.new(2.6,0.2,4.5), CFrame.new(0,0.7,-8.5), deck, M.WoodPlanks)
	local seat = add(Vector3.new(3,0.8,2), CFrame.new(0,1.3,2.5), dark, M.Wood, "VehicleSeat")
	seat.MaxSpeed, seat.Torque, seat.TurnSpeed = 0, 0, 0 -- we drive it ourselves
	add(Vector3.new(10,0.7,0.7), CFrame.new(0,5.8,-3) * CFrame.Angles(0,0,math.pi/2), dark)                                  -- mast
	add(Vector3.new(5,5.5,0.15), CFrame.new(0,6.8,-3.4), rgb(245,235,215), M.Fabric)                                         -- sail
	add(Vector3.new(1.6,0.8,0.1), CFrame.new(0.9,10.2,-3), rgb(200,60,50), M.Fabric)                                         -- flag
	add(Vector3.new(1.8,1.5,1.5), CFrame.new(-2.3,1.75,4.8) * CFrame.Angles(0,0,math.pi/2), rgb(120,80,50))                  -- barrel
	add(Vector3.new(1.7,1.7,1.7), CFrame.new(2.2,1.65,4.8), rgb(160,115,70))                                                 -- crate
	local lamp = add(Vector3.new(0.7,0.9,0.7), CFrame.new(2.9,3.4,6), rgb(255,210,120), M.Neon); glow(lamp, rgb(255,200,120), 20, 1.2)
	local motor = add(Vector3.new(0.9,2.2,0.9), CFrame.new(0,0.3,7.2), rgb(50,50,55), M.Metal)
	local wake = Instance.new("ParticleEmitter"); wake.Rate, wake.Lifetime, wake.Speed = 25, NumberRange.new(1,1.6), NumberRange.new(2,4)
	wake.Size = NumberSequence.new(1.4, 3); wake.Transparency = NumberSequence.new(0.35, 1); wake.SpreadAngle = Vector2.new(25,25)
	wake.Acceleration = Vector3.new(0,-3,0); wake.Enabled = false; wake.Parent = motor
	m.PrimaryPart = hull
	local bv = Instance.new("BodyVelocity"); bv.MaxForce = Vector3.new(1e6,0,1e6); bv.Velocity = Vector3.zero; bv.Parent = hull
	local bp = Instance.new("BodyPosition"); bp.MaxForce = Vector3.new(0,1e6,0); bp.Position = Vector3.new(0,0.2,0); bp.D = 800; bp.Parent = hull
	local bg = Instance.new("BodyGyro"); bg.MaxTorque = Vector3.new(1e6,1e6,1e6); bg.P, bg.D = 4000, 600; bg.CFrame = cf.Rotation; bg.Parent = hull
	local _, yaw = cf:ToOrientation()
	m.Parent = world
	boats[plr] = {model = m, seat = seat, bv = bv, bg = bg, wake = wake, heading = yaw}
end
RunService.Heartbeat:Connect(function(dt)
	for _, b in boats do
		local th, st = b.seat.ThrottleFloat, b.seat.SteerFloat
		b.heading -= st * dt * 1.1 * math.clamp(math.abs(th) + 0.3, 0, 1)
		b.bg.CFrame = CFrame.Angles(0, b.heading, 0)
		b.bv.Velocity = b.bg.CFrame.LookVector * th * C.BoatSpeed
		b.wake.Enabled = th ~= 0
	end
end)
Players.PlayerRemoving:Connect(function(plr) if boats[plr] then boats[plr].model:Destroy(); boats[plr] = nil end end)

-- ===== Scenery builders =====
local function palm(parent, base, h)
	local a, lean = rng:NextNumber(0, 6.28), rng:NextNumber(0.08, 0.25)
	local top = base + Vector3.new(math.cos(a) * h * lean, h, math.sin(a) * h * lean)
	local len = (top - base).Magnitude
	D("Trunk", Vector3.new(len, 1.3, 1.3), CFrame.lookAt((base + top)/2, top) * CFrame.Angles(0, math.rad(90), 0), rgb(120,90,60), M.Wood, parent)
	for k = 1, 7 do
		local ang = k * math.pi * 2 / 7
		D("Frond", Vector3.new(2.4, 0.2, 8.5), CFrame.new(top) * CFrame.Angles(0, ang, 0) * CFrame.Angles(math.rad(-28), 0, 0) * CFrame.new(0,0,-4.2),
			rgb(70,140,60):Lerp(rgb(110,170,70), rng:NextNumber()), M.Grass, parent)
	end
	for _ = 1, 2 do local c = D("Coconut", Vector3.new(0.9,0.9,0.9), CFrame.new(top + Vector3.new(rng:NextNumber(-.6,.6), -0.8, rng:NextNumber(-.6,.6))), rgb(90,60,35), M.Wood, parent); c.Shape = Enum.PartType.Ball end
end
local function pine(parent, base, h)
	D("Trunk", Vector3.new(h, 1.2, 1.2), CFrame.new(base + Vector3.new(0,h/2,0)) * CFrame.Angles(0,0,math.pi/2), rgb(95,70,50), M.Wood, parent)
	for k = 0, 2 do
		local d = 9 - k * 2.8
		D("Tier", Vector3.new(3, d, d), CFrame.new(base + Vector3.new(0, h*0.45 + k*3.2, 0)) * CFrame.Angles(0,0,math.pi/2), k == 2 and rgb(235,245,255) or rgb(40,95,70), M.Grass, parent)
	end
end
local function spire(parent, base, color)
	for k = 1, 3 do
		local h = rng:NextNumber(6, 13)
		local s = D("Spire", Vector3.new(1.3, h, 1.3), CFrame.new(base + Vector3.new(rng:NextNumber(-2,2), h/2 - 1, rng:NextNumber(-2,2))) * CFrame.Angles(rng:NextNumber(-.3,.3), rng:NextNumber(0,6), rng:NextNumber(-.3,.3)),
			color, M.Glass, parent)
		s.Transparency = 0.15; if k == 1 then glow(s, color, 14, 1) end
	end
end

local function makeNode(folder, i, isl, x, z, s)
	local cf = CFrame.new(x, 4 + s * 0.375 - 0.6, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	local base = isl.NodeColor:Lerp(rgb(110,110,115), 0.55)
	local node = P("OreNode", Vector3.new(s, s*0.75, s), cf, base, M.Slate, folder)
	local function deco(size, off, color, mat, t)
		local p = D("Deco", size, cf * off, color, mat, node); p.Transparency = t or 0; p:SetAttribute("T0", t or 0); return p
	end
	for _ = 1, 3 do -- lumpy rock mass
		deco(Vector3.new(s*rng:NextNumber(.35,.55), s*rng:NextNumber(.3,.5), s*rng:NextNumber(.35,.55)),
			CFrame.new(rng:NextNumber(-1,1)*s*.42, rng:NextNumber(-.25,.2)*s, rng:NextNumber(-1,1)*s*.42) * CFrame.Angles(rng:NextNumber(0,1), rng:NextNumber(0,3), rng:NextNumber(0,1)),
			base:Lerp(Color3.new(0,0,0), rng:NextNumber(0,.25)), M.Rock)
	end
	for _ = 1, rng:NextInteger(3, 5) do -- ore crystals
		local h, ang = rng:NextNumber(1.4, 2.6), rng:NextNumber(0, 6.28)
		deco(Vector3.new(0.7, h, 0.7), CFrame.new(math.cos(ang)*s*0.32, s*0.375 + h*0.25, math.sin(ang)*s*0.32) * CFrame.Angles(rng:NextNumber(-.5,.5), 0, rng:NextNumber(-.5,.5)),
			styles[i].crystal, M.Glass, 0.1)
	end
	glow(node, styles[i].crystal, 9, 0.7)
	node:SetAttribute("Island", i); node:SetAttribute("HP", isl.NodeHP); node:SetAttribute("MaxHP", isl.NodeHP)
	CS:AddTag(node, "OreNode")
end

-- ===== Islands =====
for i, isl in C.Islands do
	local pos, r = isl.Pos, isl.Radius
	local folder = Instance.new("Folder"); folder.Name = isl.Name; folder.Parent = world
	local function cyl(name, diam, h, y, color, mat)
		return P(name, Vector3.new(h, diam, diam), CFrame.new(pos.X, y, pos.Z) * CFrame.Angles(0,0,math.pi/2), color, mat, folder)
	end
	local sand = rgb(230,210,160)
	cyl("BeachShelf", r*2 + 34, 6, -4, sand:Lerp(rgb(120,200,200), 0.35), M.Sand)  -- shallow turquoise ring
	cyl("BeachStep", r*2 + 14, 8, -2.5, sand, M.Sand)
	cyl("Sand", r*2, 26, -10, sand, M.Sand)
	cyl("Grass", r*1.7, 2, 3, isl.Color, M.Grass)

	-- decor: boulders + trees
	for _ = 1, 7 do
		local a, d, s = rng:NextNumber(0, 6.28), rng:NextNumber(20, r*0.8), rng:NextNumber(4, 9)
		local b = P("Boulder", Vector3.new(s, s*0.8, s*1.1), CFrame.new(pos.X + math.cos(a)*d, 4 + s*0.1, pos.Z + math.sin(a)*d) * CFrame.Angles(rng:NextNumber(0,1), rng:NextNumber(0,6), 0),
			rgb(120,118,115):Lerp(isl.NodeColor, 0.2), M.Rock, folder); b.Shape = Enum.PartType.Ball
	end
	local st = styles[i]
	for _ = 1, st.tree == "pine" and 12 or (st.tree == "palm" and 9 or 6) do
		local a, d = rng:NextNumber(0, 6.28), rng:NextNumber(22, r*0.82)
		local base = Vector3.new(pos.X + math.cos(a)*d, 4, pos.Z + math.sin(a)*d)
		if st.tree == "palm" then palm(folder, base, rng:NextNumber(11,16)) elseif st.tree == "pine" then pine(folder, base, rng:NextNumber(10,14)) else spire(folder, base, st.crystal) end
	end

	-- dock with posts + lantern
	local dir = i == 1 and Vector3.new(0,0,1) or Vector3.new(-pos.X, 0, -pos.Z).Unit
	local dockPos = pos + dir * (r + 6) + Vector3.new(0, 0.8, 0)
	local dcf = CFrame.lookAt(dockPos, dockPos + dir)
	local dock = P("Dock", Vector3.new(10,1,18), dcf, rgb(150,110,72), M.WoodPlanks, folder)
	for _, o in {{-4.6,-8},{4.6,-8},{-4.6,8},{4.6,8}} do
		D("Post", Vector3.new(6,1,1), dcf * CFrame.new(o[1], 1, o[2]) * CFrame.Angles(0,0,math.pi/2), rgb(80,55,38), M.Wood, folder)
	end
	local lamp = D("Lantern", Vector3.new(0.8,1,0.8), dcf * CFrame.new(4.6, 4.7, -8), rgb(255,210,120), M.Neon, folder); glow(lamp, rgb(255,200,120), 22, 1.2)
	label(dock, "⚓ Get Boat", 5)
	local boatCF = CFrame.lookAt(pos + dir * (r + 28) + Vector3.new(0,0.7,0), pos + dir * (r + 60) + Vector3.new(0,0.7,0))
	prompt(dock, "Spawn Boat", "Dock").Triggered:Connect(function(plr) spawnBoat(plr, boatCF) end)

	-- sign
	local sp = pos + dir * (r*0.8) + Vector3.new(0, 4, 0)
	local scf = CFrame.lookAt(sp, sp + dir)
	D("SignPost", Vector3.new(0.6,5,0.6), scf * CFrame.new(-2.8,2.5,0), rgb(80,55,38), M.Wood, folder); D("SignPost", Vector3.new(0.6,5,0.6), scf * CFrame.new(2.8,2.5,0), rgb(80,55,38), M.Wood, folder)
	local sign = D("Sign", Vector3.new(7,3,0.6), scf * CFrame.new(0,4,0), rgb(150,105,65), M.WoodPlanks, folder)
	label(sign, isl.Name, 3)
	if i > 1 and not isl.Special then
		sign:SetAttribute("Island", i)
		prompt(sign, "Unlock Island ($"..isl.Unlock..")", isl.Name, 0.8)
		CS:AddTag(sign, "UnlockSign")
	end

	-- ore nodes
	for _ = 1, isl.Special and 0 or 14 do
		local a, d = rng:NextNumber(0, math.pi*2), rng:NextNumber(18, r*0.72)
		makeNode(folder, i, isl, pos.X + math.cos(a)*d, pos.Z + math.sin(a)*d, rng:NextNumber(4.5, 7))
	end
end

-- Spawn
local spawn = Instance.new("SpawnLocation"); spawn.Name = "Spawn"; spawn.Anchored = true; spawn.Size = Vector3.new(10,1,10); spawn.Position = Vector3.new(0,4.5,0)
spawn.Neutral = true; spawn.Material = M.Cobblestone; spawn.Color = rgb(150,150,150); spawn.Parent = world

-- Market stall
local sf = CFrame.lookAt(Vector3.new(24,4,0), Vector3.new(0,4,0))
local function S(size, off, color, mat) return D("Stall", size, sf * off, color, mat or M.Wood, world) end
local counter = P("Shop", Vector3.new(11,3.5,3.5), sf * CFrame.new(0,1.75,0), rgb(150,105,65), M.WoodPlanks)
S(Vector3.new(11,7,0.6), CFrame.new(0,3.5,-2.6), rgb(125,88,56))
S(Vector3.new(0.6,7.6,0.6), CFrame.new(-5.3,3.8,2), rgb(90,62,42)); S(Vector3.new(0.6,7.6,0.6), CFrame.new(5.3,3.8,2), rgb(90,62,42))
for k = 0, 6 do S(Vector3.new(1.6,0.3,6.5), CFrame.new(-5.1 + k*1.7, 7.7, -0.3) * CFrame.Angles(math.rad(8),0,0), k % 2 == 0 and rgb(200,60,55) or rgb(245,235,215), M.Fabric) end
S(Vector3.new(2.5,2.5,2.5), CFrame.new(8,1.25,0), rgb(160,115,70)); S(Vector3.new(2,2,2), CFrame.new(8.2,3.5,0.2) * CFrame.Angles(0,0.4,0), rgb(140,100,62))
for k, col in {rgb(215,130,80), rgb(90,230,220), rgb(170,90,255)} do
	local g = S(Vector3.new(0.7,1.2,0.7), CFrame.new(-2.5 + k*1.6, 4.1, 0) * CFrame.Angles(0,0,0.2*k), col, M.Glass); g.Transparency = 0.1
end
local lamp = S(Vector3.new(0.8,1,0.8), CFrame.new(0,6.4,1.2), rgb(255,210,120), M.Neon); glow(lamp, rgb(255,200,120), 25, 1.2)
label(counter, "⛏ Miner's Market", 6)
prompt(counter, "Open Shop", "Miner's Market", 0).Name = "ShopPrompt"
CS:AddTag(counter, "ShopStand")
