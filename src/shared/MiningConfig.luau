-- ModuleScript (ReplicatedStorage.Shared.MiningConfig)
-- All the numbers for the game live here. Change them freely.
local C = {}
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
C.rgb = rgb

-- ===== Mining / stamina =====
C.SwingCost, C.MaxStamina, C.StaminaRegen, C.StaminaDelay = 5, 100, 18, 1
C.BaseSwingCooldown, C.NodeRespawn = 0.75, 10
C.NodesPerIsland = 42
C.FragmentFraction = 0.10   -- fragments sell for 10% of the ore's value
C.FragmentChance = 0.25     -- 1 in 4 swings gives a fragment (needs the Fragment Finder enchant)
C.LuckyFindChance = 0.02    -- per rock broken, x pickaxe luck: a bonus ore from a luck-boosted roll

-- ADMINS: put Roblox UserIds here, e.g. {123456789}. The game owner is always admin. In Studio everyone is.
C.Admins = {1598121412} -- 1598121412 = mathew_5120 (approved by Nish)

-- ===== Rarity (replaces the old "1 in X" odds) =====
C.Rarities = {
	{Name = "Common",    Weight = 600, Color = rgb(185, 185, 195), HP = 1.0},
	{Name = "Uncommon",  Weight = 250, Color = rgb(90, 215, 120),  HP = 1.2},
	{Name = "Rare",      Weight = 100, Color = rgb(70, 150, 255),  HP = 1.5},
	{Name = "Epic",      Weight = 35,  Color = rgb(180, 90, 255),  HP = 2.0},
	{Name = "Legendary", Weight = 10,  Color = rgb(255, 190, 60),  HP = 3.0},
	{Name = "Mythical",  Weight = 2,   Color = rgb(255, 80, 140),  HP = 5.0},
}
C.RarityIndex = {}
for i, r in C.Rarities do C.RarityIndex[r.Name] = i end

-- ===== Levels (each level needs more XP than the last) =====
function C.XPNeeded(level) return math.floor(30 * level ^ 1.55) end
function C.XPForOre(value) return math.max(1, math.floor(2 + value ^ 0.55)) end

-- ===== Day / night + weather =====
C.DayLength = 12 * 60            -- real seconds for one full in-game day
C.ClearDuration = {180, 300}     -- seconds of clear sky between weather
C.Weather = {
	Clear    = {Name = "Clear",     Icon = "☀️", NightIcon = "🌙"},
	Rain     = {Name = "Rain",      Icon = "🌧️", Weight = 70, Duration = {150, 240}, Mutation = "Wet",  Chance = 0.35},
	AcidRain = {Name = "Acid Rain", Icon = "☣️", Weight = 30, Duration = {90, 150},  Mutation = "Acid", Chance = 0.25},
}
C.Mutations = {
	Wet  = {Mult = 2, Color = rgb(90, 170, 255), Prefix = "Wet",    MetalPrefix = "Rusted"},
	Acid = {Mult = 4, Color = rgb(150, 255, 80), Prefix = "Acidic", MetalPrefix = "Acidic"},
	-- from pickaxe abilities (see Ability on the pickaxes below)
	Golden  = {Mult = 3,  Color = rgb(255, 205, 70),  Prefix = "Golden",  MetalPrefix = "Golden",  Glow = true},
	Glowing = {Mult = 8,  Color = rgb(255, 80, 200),  Prefix = "Glowing", MetalPrefix = "Glowing", Glow = true, RGB = true},
	Starlit = {Mult = 12, Color = rgb(255, 235, 160), Prefix = "Starlit", MetalPrefix = "Starlit", Glow = true},
}

-- ===== Island events =====
C.EventEvery = {240, 360}   -- seconds between events
C.EventLength = 150
C.Events = {
	{Id = "Meteor",   Name = "Meteor Shower", Icon = "🌠", Desc = "Glowing meteors crashed down. They hold rare ores!"},
	{Id = "Bloom",    Name = "Crystal Bloom", Icon = "💎", Desc = "Every rock regrew. Rocks are softer and lucky finds are doubled!"},
	{Id = "Treasure", Name = "Treasure Hunt", Icon = "🧰", Desc = "A treasure chest washed up. Find it before it sinks!"},
}

-- ===== Welcome chest =====
C.WelcomeCoins = 250

-- ===== Audio =====
-- Built-in Roblox sounds to start. Paste rbxassetid://... IDs for better ones.
C.Sounds = {
	Music = {}, -- e.g. {"rbxassetid://123456789", "rbxassetid://987654321"}
	-- Nihal's island music: loops softly while you are on that island (same order as C.Islands)
	IslandMusic = {
		"rbxassetid://123975733084187", -- Starter Cove
		"rbxassetid://128075094623080", -- Coral Isle
		"rbxassetid://113088564791149",  -- Frostpeak
		"rbxassetid://126941686704490", -- Ember Atoll
		"rbxassetid://73939818281100",  -- Void Reef
		"rbxassetid://71749642715748",  -- Arcane Isle
	},
	IslandMusicVolume = 0.35,
	-- Nihal's mining sound: upload "Mining sound effect SFX" to Roblox, then paste its ID here, e.g. "rbxassetid://1234567890"
	Mine = "rbxassetid://85272312588806", -- Nihal's swing sound: plays on every MINE click / pickaxe hit
	MinePitch = {0.98, 1.02}, -- every hit picks a random pitch between these
	Swing = "rbxasset://sounds/swordslash.wav",
	Hit = "rbxasset://sounds/collide.wav",
	Break = "rbxassetid://138583937336667", -- Nihal's sound for when the ore finally breaks
	Rare = "rbxasset://sounds/electronicpingshort.wav",
	Click = "rbxasset://sounds/button.wav",
	LevelUp = "rbxasset://sounds/electronicpingshort.wav",
}

-- ===== Pickaxes (Level = player level needed to buy; Island = which island it is hidden on) =====
C.Pickaxes = {
	{Name = "Wooden Pickaxe",    Price = 0,        Level = 1,  Power = 10, Luck = 1,   Yield = 1,   Style = "wood",      Color = rgb(150, 110, 70)},
	{Name = "Stone Pickaxe",     Price = 600,      Level = 4,  Power = 16, Luck = 1.3, Yield = 1.4, Style = "stone",     Color = rgb(130, 130, 135), Island = 1},
	{Name = "Iron Pickaxe",      Price = 4000,     Level = 10, Power = 24, Luck = 1.8, Yield = 1.9, Style = "iron",      Color = rgb(205, 208, 215), Island = 2},
	{Name = "Golden Pickaxe",    Price = 25000,    Level = 18, Power = 34, Luck = 2.5, Yield = 2.4, Style = "gold",      Color = rgb(255, 205, 70), Island = 3,
	 Ability = {Name = "Midas Touch", Desc = "20% chance an ore turns Golden (3x worth)", Mutation = "Golden", Chance = 0.2}},
	{Name = "Diamond Pickaxe",   Price = 150000,   Level = 30, Power = 48, Luck = 4,   Yield = 3,   Style = "diamond",   Color = rgb(170, 215, 238), Island = 4,
	 Ability = {Name = "Double Dig", Desc = "25% chance to get double ores", Double = 0.25}},
	{Name = "Mythical Pickaxe",  Price = 900000,   Level = 45, Power = 66, Luck = 7,   Yield = 4,   Style = "mythril",   Color = rgb(255, 60, 200), Accent = rgb(255, 60, 200), Island = 5, RGB = true,
	 Ability = {Name = "Mythic Glow", Desc = "Every ore you mine turns Glowing (8x worth)", Mutation = "Glowing", Chance = 1}},
	{Name = "Celestial Pickaxe", Price = 6000000,  Level = 65, Power = 90, Luck = 12,  Yield = 5,   Style = "celestial", Color = rgb(255, 150, 225), Accent = rgb(255, 215, 120), Island = 6,
	 Ability = {Name = "Starfall", Desc = "Every ore turns Starlit (12x worth), 25% chance of double", Mutation = "Starlit", Chance = 1, Double = 0.25}},
}

-- ===== Enchants (bought with coins at any merchant) =====
C.Enchants = {
	Speed = {Display = "Swift Swing",     Max = 10, Color = rgb(110, 230, 255), Desc = "-7% swing cooldown per level"},
	Power = {Display = "Mighty Swing",    Max = 10, Color = rgb(255, 120, 100), Desc = "+12% swing damage per level"},
	Frag  = {Display = "Fragment Finder", Max = 1,  Color = rgb(160, 255, 160), Desc = "1 in 4 swings also gives an ore fragment"},
}
C.EnchantOrder = {"Speed", "Power", "Frag"}
function C.EnchantCost(name, level) if name == "Frag" then return 1500 end return math.floor(400 * 1.8 ^ level) end
function C.Cooldown(speedLvl) return C.BaseSwingCooldown * 0.93 ^ speedLvl end
function C.Damage(pick, powerLvl) return pick.Power * (1 + 0.12 * powerLvl) end

-- ===== Boats (bought from the boat seller at any dock) =====
C.Boats = {
	{Name = "Rowboat",        Price = 0,       Speed = 45,  Style = "row",     Desc = "Slow and steady."},
	{Name = "Fishing Sloop",  Price = 3000,    Speed = 60,  Style = "sloop",   Desc = "A sail and a little cabin."},
	{Name = "Speedboat",      Price = 30000,   Speed = 85,  Style = "speed",   Desc = "Zoom."},
	{Name = "Pirate Galleon", Price = 200000,  Speed = 75,  Style = "galleon", Desc = "Big, loud, and very wooden."},
	{Name = "Hover Raft",     Price = 1500000, Speed = 115, Style = "hover",   Desc = "Floats on glowing crystals."},
}

-- ===== Islands =====
-- Every island has 6 ores, one per rarity. Metal ores get "Rusted" in the rain.
local function ore(name, rarity, value, color, extra)
	local o = {Name = name, Rarity = rarity, Value = value, Color = color}
	if extra then for k, v in extra do o[k] = v end end
	return o
end
C.Islands = {
	{Name = "Starter Cove", Tagline = "Lighthouse, campfires & calm waters", Unlock = 0, Pos = Vector3.new(0, 0, 0), Radius = 420, NodeHP = 60,
	 Color = rgb(110, 170, 90), Tree = "palm", Crystal = rgb(215, 130, 80), Relic = "Lighthouse Lantern",
	 Ores = {ore("Stone", "Common", 2, rgb(150, 150, 155)), ore("Coal", "Uncommon", 6, rgb(50, 50, 56)), ore("Copper", "Rare", 15, rgb(205, 125, 75), {Metal = true}),
	         ore("Tin", "Epic", 35, rgb(190, 195, 208), {Metal = true}), ore("Iron", "Legendary", 90, rgb(185, 150, 135), {Metal = true}), ore("Moonstone", "Mythical", 600, rgb(210, 225, 255))}},
	{Name = "Coral Isle", Tagline = "Reefs, jellyfish & giant clams", Unlock = 2500, Pos = Vector3.new(2300, 0, -900), Radius = 400, NodeHP = 110,
	 Color = rgb(240, 190, 150), Tree = "palm", Crystal = rgb(90, 230, 220), Relic = "Coral Crown",
	 Ores = {ore("Quartz", "Common", 40, rgb(240, 235, 242)), ore("Silver", "Uncommon", 90, rgb(210, 215, 228), {Metal = true}), ore("Pearlstone", "Rare", 220, rgb(250, 225, 232)),
	         ore("Aquamarine", "Epic", 650, rgb(100, 230, 215)), ore("Coral Gem", "Legendary", 2600, rgb(255, 120, 150)), ore("Leviathan Pearl", "Mythical", 20000, rgb(120, 255, 240))}},
	{Name = "Frostpeak", Tagline = "Snowy summit & frozen lake", Unlock = 20000, Pos = Vector3.new(-2400, 0, -2000), Radius = 430, NodeHP = 180,
	 Color = rgb(225, 240, 255), Tree = "pine", Crystal = rgb(140, 200, 255), Relic = "Frost Sigil",
	 Ores = {ore("Ice Shard", "Common", 150, rgb(190, 225, 255)), ore("Cobalt", "Uncommon", 320, rgb(60, 100, 200), {Metal = true}), ore("Sapphire", "Rare", 950, rgb(50, 90, 235)),
	         ore("Frostite", "Epic", 3600, rgb(150, 235, 255)), ore("Glacial Heart", "Legendary", 18000, rgb(120, 190, 255)), ore("Aurora Crystal", "Mythical", 150000, rgb(140, 255, 190))}},
	{Name = "Ember Atoll", Tagline = "An active volcano. Mind the lava.", Unlock = 100000, Pos = Vector3.new(900, 0, 3000), Radius = 440, NodeHP = 280,
	 Color = rgb(80, 60, 55), Tree = "spire", Crystal = rgb(255, 110, 50), Relic = "Ember Heart",
	 Ores = {ore("Basalt", "Common", 600, rgb(70, 65, 72)), ore("Sulfur", "Uncommon", 1300, rgb(235, 220, 70)), ore("Ruby", "Rare", 4200, rgb(220, 40, 60)),
	         ore("Magmite", "Epic", 15000, rgb(255, 120, 40)), ore("Dragon Ember", "Legendary", 90000, rgb(255, 70, 20)), ore("Phoenix Core", "Mythical", 700000, rgb(255, 200, 60))}},
	{Name = "Void Reef", Tagline = "Portals & floating rocks", Unlock = 500000, Pos = Vector3.new(-3100, 0, 2200), Radius = 420, NodeHP = 420,
	 Color = rgb(70, 50, 110), Tree = "spire", Crystal = rgb(170, 90, 255), Relic = "Void Eye",
	 Ores = {ore("Obsidian", "Common", 3000, rgb(40, 30, 58)), ore("Amethyst", "Uncommon", 7200, rgb(170, 90, 240)), ore("Starlite", "Rare", 26000, rgb(255, 240, 150)),
	         ore("Voidstone", "Epic", 120000, rgb(110, 50, 200)), ore("Cosmic Core", "Legendary", 800000, rgb(255, 100, 255)), ore("Singularity", "Mythical", 6000000, rgb(20, 10, 40), {Glow = rgb(200, 120, 255)})}},
	{Name = "Arcane Isle", Tagline = "Home of the Wizard", Special = "wizard", Unlock = 0, Pos = Vector3.new(3000, 0, 2500), Radius = 260, NodeHP = 0,
	 Color = rgb(90, 70, 140), Tree = "spire", Crystal = rgb(200, 140, 255), Ores = {}},
}

-- How each island looks: its own ground, beach, hills, coastline, font and text size.
local Mat = Enum.Material
local looks = {
	{Ground = Mat.Grass,      Beach = Mat.Sand,    Cliff = Mat.Rock,      MaxH = 36, Step = 6, Hill = Mat.Grass,      Hills = 12, HillSize = {18, 42}, Lobes = 3, Font = Enum.Font.FredokaOne,  FontScale = 1.0},
	{Ground = Mat.Sand,       Beach = Mat.Sand,    Cliff = Mat.Sandstone, MaxH = 18, Step = 4, Hill = Mat.Sand,       Hills = 9,  HillSize = {14, 30}, Lobes = 5, Font = Enum.Font.LuckiestGuy, FontScale = 1.1},
	{Ground = Mat.Snow,       Beach = Mat.Glacier, Cliff = Mat.Rock,      MaxH = 44, Step = 6, Hill = Mat.Snow,       Hills = 16, HillSize = {25, 60}, Lobes = 2, Font = Enum.Font.Michroma,    FontScale = 0.85},
	{Ground = Mat.Basalt,     Beach = Mat.Rock,    Cliff = Mat.Basalt,    MaxH = 28, Step = 6, Hill = Mat.Basalt,     Hills = 10, HillSize = {20, 50}, Lobes = 4, Font = Enum.Font.Bangers,     FontScale = 1.25},
	{Ground = Mat.Slate,      Beach = Mat.Asphalt, Cliff = Mat.Asphalt,   MaxH = 30, Step = 6, Hill = Mat.Slate,      Hills = 7,  HillSize = {15, 35}, Lobes = 6, Font = Enum.Font.SciFi,       FontScale = 1.0},
	{Ground = Mat.LeafyGrass, Beach = Mat.Sand,    Cliff = Mat.Rock,      MaxH = 24, Step = 6, Hill = Mat.LeafyGrass, Hills = 6,  HillSize = {15, 30}, Lobes = 2, Font = Enum.Font.Fondamento,  FontScale = 1.15},
}
-- Islands are built from parts (no Roblox terrain): material + colour for the top, the beach and the rock sides
local partLooks = {
	{Ground = {Mat.SmoothPlastic, rgb(104, 164, 76)},  Beach = {Mat.Sand, rgb(228, 206, 150)}, Cliff = {Mat.Slate, rgb(128, 124, 118)}, Patch = rgb(78, 130, 58)},
	{Ground = {Mat.Grass, rgb(104, 178, 92)},          Beach = {Mat.Sand, rgb(244, 226, 180)}, Cliff = {Mat.Sandstone, rgb(205, 170, 122)}, Patch = rgb(78, 160, 80)}, -- tropical, not desert
	{Ground = {Mat.Snow, rgb(238, 245, 252)},          Beach = {Mat.Snow, rgb(214, 230, 244)}, Cliff = {Mat.Slate, rgb(118, 124, 136)}},
	{Ground = {Mat.Basalt, rgb(66, 56, 52)},           Beach = {Mat.Sand, rgb(92, 82, 78)},    Cliff = {Mat.Basalt, rgb(46, 40, 38)}, Patch = rgb(40, 34, 32)},
	{Ground = {Mat.Slate, rgb(108, 84, 152)},          Beach = {Mat.Asphalt, rgb(76, 64, 104)}, Cliff = {Mat.Slate, rgb(76, 60, 108)}}, -- a bit brighter
	{Ground = {Mat.SmoothPlastic, rgb(118, 100, 176)}, Beach = {Mat.Sand, rgb(226, 212, 192)}, Cliff = {Mat.Slate, rgb(108, 98, 130)}, Patch = rgb(90, 72, 150)},
}
for i, isl in C.Islands do isl.Look = looks[i]; isl.Look.Parts = partLooks[i] end
-- Terrain colors (each material is only used as ground on one island, so recoloring is safe)
C.TerrainColors = {
	[Mat.Slate] = rgb(85, 60, 120), [Mat.Asphalt] = rgb(45, 35, 65), [Mat.LeafyGrass] = rgb(110, 95, 170),
	[Mat.Basalt] = rgb(55, 45, 45), [Mat.Grass] = rgb(105, 165, 80), [Mat.Glacier] = rgb(170, 215, 240),
}

-- Lookups
C.OreInfo = {}
for i, isl in C.Islands do
	isl.Index = i
	for _, o in isl.Ores do
		o.Island = i
		local r = C.Rarities[C.RarityIndex[o.Rarity]]
		o.Weight, o.RarityColor, o.HPMult = r.Weight, r.Color, r.HP
		C.OreInfo[o.Name] = o
	end
end

-- Picks an ore from an island. luck > 1 makes rare ores much more likely.
function C.RollOre(isl, luck, rnd)
	luck = luck or 1
	local total, ws = 0, {}
	for _, o in isl.Ores do total += o.Weight end
	local sum = 0
	for i, o in isl.Ores do
		local p = o.Weight / total
		ws[i] = o.Weight * luck ^ (1.5 * (1 - p)); sum += ws[i]
	end
	local r = (rnd and rnd() or math.random()) * sum
	for i, o in isl.Ores do r -= ws[i]; if r <= 0 then return o end end
	return isl.Ores[1]
end

-- Relic reward for collecting every ore AND every fragment of an island
function C.RelicCoins(i) return math.max(1000, C.Islands[i].Unlock * 2) end
C.RelicLuck = 0.10 -- each relic: +10% luck, forever

-- ===== Item keys =====
-- "ore|Copper", "ore|Copper|Wet", "frag|Iron|Acid"
function C.ItemKey(kind, oreName, mutation) return kind .. "|" .. oreName .. (mutation and ("|" .. mutation) or "") end
function C.ParseKey(key)
	local parts = string.split(key, "|")
	return parts[1], parts[2], parts[3]
end
-- Ore weights (kg): every ore you mine gets its own random weight in this range. Rarer ores are heavier,
-- metal ores a bit heavier again. Shown in the toolbar.
local WEIGHT_BY_RARITY = {{0.4, 1.2}, {0.6, 1.8}, {1, 2.8}, {1.5, 4}, {2.5, 6}, {4, 9}}
function C.OreWeightRange(name)
	local o = C.OreInfo[name]; if not o then return 0.5, 1 end
	local r = WEIGHT_BY_RARITY[C.RarityIndex[o.Rarity] or 1] or WEIGHT_BY_RARITY[1]
	local h = 0; for k = 1, #name do h = (h * 31 + name:byte(k)) % 1000 end
	local f = (0.85 + (h % 31) / 100) * (o.Metal and 1.35 or 1) -- each ore type slightly different
	return r[1] * f, r[2] * f
end
function C.RollWeight(name)
	local lo, hi = C.OreWeightRange(name)
	return math.floor((lo + (hi - lo) * math.random() ^ 1.6) * 100 + 0.5) / 100 -- heavy ones are rarer
end
function C.FmtKg(kg) return kg >= 100 and ("%d kg"):format(kg) or kg >= 10 and ("%.1f kg"):format(kg) or ("%.2f kg"):format(kg) end

function C.ItemName(key)
	local kind, name, mut = C.ParseKey(key)
	local o, m = C.OreInfo[name], mut and C.Mutations[mut]
	local s = name
	if m then s = ((o and o.Metal) and m.MetalPrefix or m.Prefix) .. " " .. name end
	if kind == "frag" then s = s .. " Fragment" end
	return s
end
function C.ItemValue(key)
	local kind, name, mut = C.ParseKey(key)
	local o = C.OreInfo[name]; if not o then return 0 end
	local v = o.Value * (mut and C.Mutations[mut] and C.Mutations[mut].Mult or 1)
	if kind == "frag" then v *= C.FragmentFraction end
	return v
end

function C.Fmt(n)
	n = math.floor(n)
	local s = tostring(math.abs(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (n < 0 and "-" or "") .. s
end
function C.Short(n)
	if n >= 1e9 then return ("%.1fB"):format(n / 1e9) elseif n >= 1e6 then return ("%.1fM"):format(n / 1e6) elseif n >= 1e4 then return ("%.1fK"):format(n / 1e3) end
	return C.Fmt(n)
end

return C
