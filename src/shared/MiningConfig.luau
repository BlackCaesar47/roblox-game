-- ModuleScript | Put in: ReplicatedStorage | Name it: MiningConfig
local C = {}

-- Mining / stamina
C.SwingCost, C.MaxStamina, C.StaminaRegen, C.StaminaDelay = 5, 100, 15, 1
C.BaseSwingCooldown, C.NodeRespawn = 0.9, 12
C.FragmentFraction = 0.10  -- fragments sell for 10% of the ore's value
C.FragmentChance = 0.25    -- the 1/4 chance (given by the Fragment Finder enchant)
C.BoatSpeed = 55
C.LuckyCooldown = 600      -- seconds between "lucky spot" rewards (per player, per spot)

-- ADMINS: put your Roblox UserId here, e.g. {123456789}. The game owner is always admin.
-- (In Studio test sessions everyone is admin automatically.)
C.Admins = {}

-- Inventory: every item type stacks to 999; each stack uses 1 slot
C.StackSize, C.StartSlots, C.MaxSlots, C.SlotsPerUpgrade = 999, 24, 144, 4
function C.SlotUpgradeCost(slots) return math.floor(500 * 1.6 ^ ((slots - C.StartSlots) / C.SlotsPerUpgrade)) end

-- Levels (the best pickaxe needs level 250)
function C.XPNeeded(level) return math.floor(25 + 0.2 * level * level) end
function C.XPForOre(value) return math.floor(3 + value ^ 0.6) end

-- Enchant Page Hunt event (runs on the wizard island)
C.Event = {FirstDelay = 60, Duration = 15 * 60, Cooldown = 15 * 60, InitialPages = 8, MaxPages = 14, SpawnEvery = 20}
C.PageWeights = {Speed = 40, Power = 40, Frag = 20}

-- Welcome chest every player gets when they join
C.WelcomeChest = {MinCoins = 400, MaxCoins = 900, FragmentTypes = 4, MinFrag = 3, MaxFrag = 7}

-- AUDIO: Roblox only plays audio you own or that is public. Upload your own chill
-- music / pickaxe sounds (or grab free ones from the Creator Store) and paste IDs here.
C.Sounds = {
	Music = {}, -- e.g. "rbxassetid://123456789"
	-- Built-in Roblox sounds as a start. Swap any of these for rbxassetid://... sounds you like better.
	Ocean = "", Boing = "", Chest = "",
	Swing = "rbxasset://sounds/swordslash.wav",
	Hit = "rbxasset://sounds/collide.wav",
	Break = "rbxasset://sounds/glassbreak.wav",
	Rare = "rbxasset://sounds/electronicpingshort.wav",
	Click = "rbxasset://sounds/button.wav",
}

C.Pickaxes = { -- Level = required player level to BUY. Power = damage, Luck = rarer rolls, Yield = ores per node
	{Name="Wooden Pickaxe",    Price=0,       Level=1,   Power=10, Luck=1,   Yield=1,   Style="wood",      Color=Color3.fromRGB(150,110,70)},
	{Name="Stone Pickaxe",     Price=500,     Level=5,   Power=16, Luck=1.3, Yield=1.4, Style="stone",     Color=Color3.fromRGB(130,130,135)},
	{Name="Iron Pickaxe",      Price=2500,    Level=20,  Power=24, Luck=1.8, Yield=1.9, Style="iron",      Color=Color3.fromRGB(205,208,215)},
	{Name="Golden Pickaxe",    Price=12000,   Level=45,  Power=34, Luck=2.5, Yield=2.4, Style="gold",      Color=Color3.fromRGB(255,205,70)},
	{Name="Diamond Pickaxe",   Price=60000,   Level=90,  Power=48, Luck=4,   Yield=3,   Style="diamond",   Color=Color3.fromRGB(90,230,255)},
	{Name="Mythril Pickaxe",   Price=300000,  Level=160, Power=66, Luck=7,   Yield=4,   Style="mythril",   Color=Color3.fromRGB(160,130,255), Accent=Color3.fromRGB(150,110,255)},
	{Name="Celestial Pickaxe", Price=2000000, Level=250, Power=90, Luck=12,  Yield=5,   Style="celestial", Color=Color3.fromRGB(255,150,225), Accent=Color3.fromRGB(255,215,120)},
}

-- Enchants are upgraded at the Wizard's altar using pages found during the Page Hunt event
C.Enchants = {
	Speed = {Display="Swift Swing",     Max=10, Color=Color3.fromRGB(110,230,255), Desc="-7% swing cooldown per level"},
	Power = {Display="Mighty Swing",    Max=10, Color=Color3.fromRGB(255,120,100), Desc="+12% swing damage per level"},
	Frag  = {Display="Fragment Finder", Max=1,  Color=Color3.fromRGB(160,255,160), Desc="25% chance to find an ore fragment each swing"},
}
function C.PageCost(name, level) return name == "Frag" and 3 or level + 1 end
-- Enchants are bought with coins at the Miner's Market (the Wizard page hunt is not built yet)
function C.EnchantCost(name, level) if name == "Frag" then return 1500 end return math.floor(400 * 1.8 ^ level) end
function C.Cooldown(speedLvl) return C.BaseSwingCooldown * 0.93 ^ speedLvl end
function C.Damage(pick, powerLvl) return pick.Power * (1 + 0.12 * powerLvl) end

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
-- Islands (Weight = rarity: lower = rarer). Special="wizard" has no ore nodes.
C.Islands = {
	{Name="Starter Cove", Tagline="Lighthouse, campfires & calm waters", Unlock=0, Pos=Vector3.new(0,0,0), Radius=190, NodeHP=60, Color=rgb(110,170,90), NodeColor=rgb(120,120,125),
	 Ores={{Name="Stone",Weight=600,Value=2,Color=rgb(150,150,155)},{Name="Coal",Weight=250,Value=5,Color=rgb(50,50,56)},{Name="Copper",Weight=100,Value=12,Color=rgb(205,125,75)},{Name="Tin",Weight=40,Value=20,Color=rgb(190,195,208)},{Name="Iron",Weight=10,Value=50,Color=rgb(185,150,135)}}},
	{Name="Coral Isle", Tagline="Reefs, jellyfish & giant clams", Unlock=2000, Pos=Vector3.new(900,0,-350), Radius=210, NodeHP=90, Color=rgb(240,190,150), NodeColor=rgb(230,130,140),
	 Ores={{Name="Quartz",Weight=500,Value=40,Color=rgb(240,235,242)},{Name="Silver",Weight=250,Value=90,Color=rgb(210,215,228)},{Name="Pearlstone",Weight=120,Value=200,Color=rgb(250,225,232)},{Name="Aquamarine",Weight=50,Value=600,Color=rgb(100,230,215)},{Name="Coral Gem",Weight=12,Value=2500,Color=rgb(255,120,150)}}},
	{Name="Frostpeak", Tagline="Snowy summit & frozen lake", Unlock=15000, Pos=Vector3.new(-1100,0,-800), Radius=230, NodeHP=130, Color=rgb(225,240,255), NodeColor=rgb(150,200,240),
	 Ores={{Name="Ice Shard",Weight=500,Value=150,Color=rgb(190,225,255)},{Name="Cobalt",Weight=250,Value=300,Color=rgb(60,100,200)},{Name="Sapphire",Weight=100,Value=900,Color=rgb(50,90,235)},{Name="Frostite",Weight=40,Value=3500,Color=rgb(150,235,255)},{Name="Glacial Heart",Weight=8,Value=18000,Color=rgb(120,190,255)}}},
	{Name="Ember Atoll", Tagline="An active volcano. Mind the lava.", Unlock=75000, Pos=Vector3.new(350,0,1300), Radius=240, NodeHP=190, Color=rgb(80,60,55), NodeColor=rgb(190,70,40),
	 Ores={{Name="Basalt",Weight=500,Value=600,Color=rgb(70,65,72)},{Name="Sulfur",Weight=250,Value=1200,Color=rgb(235,220,70)},{Name="Ruby",Weight=100,Value=4000,Color=rgb(220,40,60)},{Name="Magmite",Weight=40,Value=15000,Color=rgb(255,120,40)},{Name="Dragon Ember",Weight=6,Value=90000,Color=rgb(255,70,20)}}},
	{Name="Void Reef", Tagline="Portals & floating rocks", Unlock=400000, Pos=Vector3.new(-1350,0,1000), Radius=230, NodeHP=260, Color=rgb(70,50,110), NodeColor=rgb(110,60,190),
	 Ores={{Name="Obsidian",Weight=500,Value=3000,Color=rgb(40,30,58)},{Name="Amethyst",Weight=250,Value=7000,Color=rgb(170,90,240)},{Name="Starlite",Weight=100,Value=25000,Color=rgb(255,240,150)},{Name="Voidstone",Weight=30,Value=120000,Color=rgb(110,50,200)},{Name="Cosmic Core",Weight=4,Value=800000,Color=rgb(255,100,255)}}},
	{Name="Arcane Isle", Tagline="Home of the Wizard · Enchant Page Hunt", Special="wizard", Unlock=0, Pos=Vector3.new(1300,0,1250), Radius=200, NodeHP=0, Color=rgb(90,70,140), NodeColor=rgb(120,100,170)},
}

-- Precompute ore lookups + odds
C.OreInfo = {}
for i, isl in C.Islands do
	isl.Total = 0
	for _, o in isl.Ores or {} do isl.Total += o.Weight end
	for _, o in isl.Ores or {} do o.Odds = math.floor(isl.Total / o.Weight); o.Island = i; C.OreInfo[o.Name] = o end
end
function C.Rarity(odds)
	if odds >= 300 then return "Legendary", rgb(255,190,60)
	elseif odds >= 100 then return "Epic", rgb(180,90,255)
	elseif odds >= 30 then return "Rare", rgb(70,150,255)
	elseif odds >= 8 then return "Uncommon", rgb(90,210,120) end
	return "Common", rgb(170,170,182)
end

-- Builds a pickaxe model (used for the real tool AND the inventory previews)
function C.BuildPickaxe(pick)
	local V3, CF = Vector3.new, CFrame.new
	local m = Instance.new("Model"); m.Name = "PickaxeModel"
	local function mk(size, cf, color, mat, shape)
		local p = Instance.new("Part"); p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat
		p.CanCollide, p.Massless = false, true; p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		p.Parent = m; return p
	end
	local h = mk(V3(0.5,4.4,0.5), CF(), rgb(125,90,55), Enum.Material.Wood); h.Name = "Handle"; m.PrimaryPart = h
	local function piece(size, cf, color, mat, shape)
		local p = mk(size, cf, color, mat, shape)
		local w = Instance.new("WeldConstraint"); w.Part0, w.Part1 = h, p; w.Parent = p
		return p
	end
	local st, col = pick.Style, pick.Color
	local acc = pick.Accent or col
	local metal = st == "wood" and Enum.Material.Wood or st == "stone" and Enum.Material.Slate or Enum.Material.Metal
	local glowy = st == "diamond" or st == "celestial"
	local leather, steel = rgb(80,55,40), rgb(70,70,76)
	piece(V3(0.6,0.45,0.6), CF(0,-1.5,0), leather, Enum.Material.Fabric); piece(V3(0.6,0.45,0.6), CF(0,-0.9,0), leather, Enum.Material.Fabric)
	piece(V3(0.8,0.4,0.8), CF(0,-2.3,0), (st == "gold" or st == "celestial") and rgb(255,205,70) or steel, Enum.Material.Metal)
	if st == "wood" or st == "stone" then
		piece(V3(0.75,0.2,0.75), CF(0,2.0,0), rgb(190,165,120), Enum.Material.Fabric); piece(V3(0.75,0.2,0.75), CF(0,2.3,0), rgb(190,165,120), Enum.Material.Fabric)
	else piece(V3(0.8,0.7,0.8), CF(0,1.95,0), steel, Enum.Material.Metal) end
	local head = piece(V3(1.0,0.8,0.8), CF(0,2.45,0), col, glowy and Enum.Material.Neon or metal)
	local segs = ({wood=2, stone=2, iron=3, gold=3, diamond=3, mythril=4, celestial=3})[st] or 3
	local len = st == "mythril" and 1.15 or 1.0
	for side = -1, 1, 2 do -- curved pick tips, each segment bends further down
		local p0, thick = V3(side * 0.5, 2.45, 0), 0.7
		for s = 1, segs do
			local ang = math.rad(14 + s * 13)
			local dir = V3(side * math.cos(ang), -math.sin(ang), 0)
			thick *= 0.8
			piece(V3(len + 0.1, thick, 0.6), CF(p0 + dir * (len / 2)) * CFrame.Angles(0, 0, -ang * side), col, glowy and Enum.Material.Neon or metal)
			p0 += dir * len
		end
	end
	local function light(color, range) local l = Instance.new("PointLight"); l.Color, l.Range, l.Brightness = color, range, 1; l.Parent = head end
	if st == "gold" then piece(V3(0.55,0.55,0.55), CF(0,3.0,0), rgb(230,40,60), Enum.Material.Neon, Enum.PartType.Ball)
	elseif st == "diamond" then
		for k = -1, 1 do local c = piece(V3(0.45, k == 0 and 1.7 or 1.3, 0.45), CF(k * 0.45, 3.35, 0) * CFrame.Angles(0, 0, -k * 0.35), col, Enum.Material.Glass); c.Transparency = 0.1 end
		light(col, 9)
	elseif st == "mythril" then
		piece(V3(0.1,2.4,0.54), CF(0,0.3,0), acc, Enum.Material.Neon); light(acc, 9)
	elseif st == "celestial" then
		for side = -1, 1, 2 do piece(V3(2.4,0.15,0.9), CF(side * 1.5, 2.95, 0) * CFrame.Angles(0, 0, side * 0.6), acc, Enum.Material.Neon) end
		local halo = piece(V3(0.15,2.6,2.6), CF(0,3.7,0) * CFrame.Angles(0, 0, math.pi / 2), acc, Enum.Material.Neon, Enum.PartType.Cylinder); halo.Transparency = 0.3
		local e = Instance.new("ParticleEmitter"); e.Rate, e.Lifetime, e.Speed, e.LightEmission, e.Color = 14, NumberRange.new(1.2), NumberRange.new(1), 1, ColorSequence.new(col)
		e.Size, e.Transparency = NumberSequence.new(0.3), NumberSequence.new(0, 1); e.Parent = halo
		light(col, 12)
	end
	return m
end

return C
