-- Script (ServerScriptService.Server.GameServer)
-- Player data, R6 characters, pickaxes, mining, levels, weather mutations, selling, favorites,
-- collection relics, boats, spawn points, island events and admin commands.
local Players, RS, CS, DSS, RunService, TS, Debris = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("CollectionService"),
	game:GetService("DataStoreService"), game:GetService("RunService"), game:GetService("TweenService"), game:GetService("Debris")
local Shared = RS:WaitForChild("Shared")
local C = require(Shared:WaitForChild("MiningConfig"))
local Models = require(Shared:WaitForChild("Models"))
local store = DSS:GetDataStore("ChillMinerV2")
local rgb = C.rgb

-- ===== Remotes =====
local remotes = RS:FindFirstChild("MiningRemotes") or Instance.new("Folder"); remotes.Name = "MiningRemotes"; remotes.Parent = RS
local function mk(class, name) local r = remotes:FindFirstChild(name) or Instance.new(class); r.Name = name; r.Parent = remotes; return r end
local Swing, Notify, Sync, Fx, OpenUI, Banner = mk("RemoteEvent", "Swing"), mk("RemoteEvent", "Notify"), mk("RemoteEvent", "Sync"), mk("RemoteEvent", "Fx"), mk("RemoteEvent", "OpenUI"), mk("RemoteEvent", "Banner")
local Act, AdminR = mk("RemoteFunction", "Act"), mk("RemoteFunction", "Admin")

-- ===== Data =====
local Data, Stamina, LastSwing, Boats = {}, {}, {}, {}
local function newData()
	return {Coins = C.WelcomeCoins, XP = 0, Level = 1, Items = {}, Favs = {}, Pickaxes = {["1"] = true}, Pickaxe = 1,
		Ench = {Speed = 0, Power = 0, Frag = 0}, Islands = {["1"] = true, ["6"] = true}, Boats = {["1"] = true}, Boat = 1,
		Spawn = 1, Found = {}, Relics = {}, Weights = {}} -- Weights[itemKey] = average kg of one ore in that stack
end
local function notify(plr, text, color, sfx) Notify:FireClient(plr, text, color or Color3.new(1, 1, 1), sfx) end
local syncTools -- defined below (ores + fragments as tools in the hotbar)
local function sync(plr)
	if not Data[plr] then return end
	Sync:FireClient(plr, Data[plr])
	if syncTools then syncTools(plr) end
end
local function isAdmin(plr)
	if RunService:IsStudio() or table.find(C.Admins, plr.UserId) then return true end
	if game.CreatorType == Enum.CreatorType.User then return plr.UserId == game.CreatorId end
	local ok, rank = pcall(function() return plr:GetRankInGroup(game.CreatorId) end)
	return ok and rank == 255
end
local function relicLuck(d) local n = 0; for _ in d.Relics do n += 1 end; return 1 + n * C.RelicLuck end

-- ===== Pickaxe tool + the copy on the back =====
local function giveTool(plr)
	local d = Data[plr]; local char = plr.Character
	if not d or not char then return end
	for _, c in {plr.Backpack, char} do local o = c:FindFirstChild("Pickaxe"); if o then o:Destroy() end end
	local oldBack = char:FindFirstChild("BackPickaxe"); if oldBack then oldBack:Destroy() end
	local pick = C.Pickaxes[d.Pickaxe]
	local tool = Instance.new("Tool"); tool.Name = "Pickaxe"; tool.CanBeDropped = false; tool.ToolTip = pick.Name
	local m = Models.Pickaxe(pick)
	local handle = m.PrimaryPart
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p ~= handle then local w = Instance.new("WeldConstraint"); w.Part0, w.Part1 = handle, p; w.Parent = p end
		p.Parent = tool
	end
	m:Destroy()
	-- hand grips the lower handle; turned so the sharp points (not the flat side) hit the rock
	tool.Grip = CFrame.new(0, -1.3, 0) * CFrame.Angles(0, math.rad(90), 0)
	tool.Parent = plr.Backpack

	local torso = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso") -- R6 or R15
	if torso then
		local back = Models.Pickaxe(pick); back.Name = "BackPickaxe"
		-- Put it exactly on the upper back first (diagonal, head up over the shoulder), THEN weld every part to the torso.
		-- (The old version used one Weld that could slip, leaving the pickaxe under the player and through the floor.)
		back:PivotTo(torso.CFrame * CFrame.new(0, 0.35, 0.78) * CFrame.Angles(0, 0, math.rad(-40)))
		for _, p in back:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
				p:SetAttribute("T0", p.Transparency)
				for _, old in p:GetChildren() do if old:IsA("WeldConstraint") then old:Destroy() end end
				local w = Instance.new("WeldConstraint"); w.Part0, w.Part1 = torso, p; w.Parent = p
			end
		end
		back.Parent = char
		local function show(on)
			for _, p in back:GetDescendants() do
				if p:IsA("BasePart") then p.Transparency = on and (p:GetAttribute("T0") or 0) or 1
				elseif p:IsA("Light") or p:IsA("ParticleEmitter") then p.Enabled = on end
			end
		end
		tool.Equipped:Connect(function() show(false) end)
		tool.Unequipped:Connect(function() show(true) end)
	end
	local hum = char:FindFirstChildOfClass("Humanoid"); if hum then hum:EquipTool(tool) end
	-- keep the pickaxe in hotbar slot 1: move the ore tools back behind it
	for _, t in plr.Backpack:GetChildren() do if t:IsA("Tool") and t:GetAttribute("ItemKey") then t.Parent = nil; t.Parent = plr.Backpack end end
	if syncTools then syncTools(plr) end
end

-- ===== Ores + fragments as tools in the hotbar (toolbox) =====
local function itemOrder(a, b)
	local ka, na = C.ParseKey(a); local kb, nb = C.ParseKey(b)
	if ka ~= kb then return ka == "ore" end
	local oa, ob = C.OreInfo[na], C.OreInfo[nb]
	local ra, rb = oa and C.RarityIndex[oa.Rarity] or 0, ob and C.RarityIndex[ob.Rarity] or 0
	if ra ~= rb then return ra > rb end
	return C.ItemValue(a) > C.ItemValue(b)
end
local function makeItemTool(key, avgKg) -- avgKg = average weight of one ore in the stack (heavier = bigger)
	local kind, name, mut = C.ParseKey(key)
	local tool = Instance.new("Tool"); tool.CanBeDropped = false; tool:SetAttribute("ItemKey", key)
	local lo, hi = C.OreWeightRange(name)
	local avg = avgKg or (lo + hi) / 2
	local m = Models.Ore(name, kind, mut, kind == "ore" and math.clamp(0.75 + (avg - lo) / math.max(hi - lo, 0.01) * 0.6, 0.75, 1.35) or 1)
	local handle = m.PrimaryPart; handle.Name = "Handle"
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p ~= handle then local w = Instance.new("WeldConstraint"); w.Part0, w.Part1 = handle, p; w.Parent = p end
		p.Parent = tool
	end
	m:Destroy()
	tool.Grip = CFrame.new(0, -0.35, 0.15) -- held out in front of the hand
	return tool
end
syncTools = function(plr)
	local d = Data[plr]; local bp = plr:FindFirstChildOfClass("Backpack")
	if not d or not bp then return end
	local have = {}
	for _, c in {bp, plr.Character} do
		if c then for _, t in c:GetChildren() do
			local key = t:IsA("Tool") and t:GetAttribute("ItemKey")
			if key then if have[key] then t:Destroy() else have[key] = t end end
		end end
	end
	for key, t in have do if (d.Items[key] or 0) <= 0 then t:Destroy(); have[key] = nil end end
	local keys = {}
	for key, n in d.Items do if n > 0 then table.insert(keys, key) end end
	table.sort(keys, itemOrder)
	for _, key in keys do
		local t = have[key]
		if not t then t = makeItemTool(key, d.Weights[key]); t.Parent = bp end
		local _, name = C.ParseKey(key); local o = C.OreInfo[name]
		t.Name = C.ItemName(key) .. " x" .. C.Short(d.Items[key])
		local w = d.Weights[key]
		t:SetAttribute("Weight", w and w * d.Items[key] or nil) -- total kg of the stack (shown in the toolbar)
		t.ToolTip = (o and o.Rarity or "") .. " · $" .. C.Short(C.ItemValue(key)) .. " each" .. (w and (" · " .. C.FmtKg(w) .. " each") or "") .. (d.Favs[key] and " · ⭐" or "")
	end
end

-- ===== Characters: Roblox's normal character loading, then moved to the player's chosen island =====
-- (R6/R15 is chosen in Game Settings > Avatar. The old custom code that built every player as R6 by hand was
-- removed: it skipped Roblox's normal character setup, which is what stopped animations from playing.)
local function padPos(i)
	for _, pad in CS:GetTagged("SpawnPad") do
		if pad:GetAttribute("Island") == i then return pad.Position end
	end
end
local function spawnPos(plr)
	local d = Data[plr]
	return padPos(d and d.Spawn or 1) or padPos(1) or Vector3.new(0, 6, 0)
end
local function placeAtSpawn(plr, char)
	local root = char:WaitForChild("HumanoidRootPart", 10); if not root then return end
	local world = workspace:WaitForChild("MiningWorld")
	if not world:GetAttribute("Ready") then
		root.Anchored = true -- hold still (not falling into the sea) until the islands are ready
		while not world:GetAttribute("Ready") do task.wait(0.2) end
	end
	while not Data[plr] and plr.Parent do task.wait(0.2) end -- need the saved spawn island
	if not char.Parent then return end
	char:PivotTo(CFrame.new(spawnPos(plr) + Vector3.new(math.random(-3, 3), 4, math.random(-3, 3))))
	root.Anchored = false
end
local function onCharacter(plr, char)
	task.spawn(placeAtSpawn, plr, char)
	while not Data[plr] and plr.Parent do task.wait(0.2) end
	task.wait(0.5); giveTool(plr)
end

-- ===== Join / leave / save =====
local function save(plr)
	if Data[plr] then pcall(function() store:SetAsync("p" .. plr.UserId, Data[plr]) end) end
end
local function onPlayer(plr)
	plr.CharacterAdded:Connect(function(char) onCharacter(plr, char) end)
	if plr.Character then task.spawn(onCharacter, plr, plr.Character) end
	local d = newData()
	local ok, res = pcall(function() return store:GetAsync("p" .. plr.UserId) end)
	local returning = ok and res
	if returning then for k, v in res do d[k] = v end end
	for k, v in newData() do if d[k] == nil then d[k] = v end end
	for k, v in newData().Ench do d.Ench[k] = d.Ench[k] or v end
	Data[plr] = d; Stamina[plr] = {v = C.MaxStamina, last = 0}
	plr:SetAttribute("MaxStamina", C.MaxStamina); plr:SetAttribute("IsAdmin", isAdmin(plr))
	local world = workspace:WaitForChild("MiningWorld")
	while not world:GetAttribute("Ready") do task.wait(0.2) end
	sync(plr)
	if not returning then task.delay(4, function() notify(plr, "🎁 Welcome! Here's $" .. C.WelcomeCoins .. " to start. Go mine some rocks!", rgb(255, 225, 120), "rare") end) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
Players.PlayerRemoving:Connect(function(plr)
	save(plr)
	if Boats[plr] then Boats[plr].model:Destroy() end
	Data[plr], Stamina[plr], LastSwing[plr], Boats[plr] = nil, nil, nil, nil
end)
task.spawn(function() while task.wait(60) do for _, p in Players:GetPlayers() do save(p) end end end)
game:BindToClose(function() for _, p in Players:GetPlayers() do save(p) end end)

-- ===== Stamina regen =====
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt; if acc < 0.1 then return end
	local now = os.clock()
	for plr, s in Stamina do
		if now - s.last > C.StaminaDelay then s.v = math.min(C.MaxStamina, s.v + C.StaminaRegen * acc) end
		plr:SetAttribute("Stamina", s.v)
	end
	acc = 0
end)

-- ===== Items, XP, levels, collection =====
local function addItem(plr, key, n)
	local d = Data[plr]
	local old = d.Items[key] or 0
	d.Items[key] = old + n
	local kind0, name0 = C.ParseKey(key)
	if kind0 == "ore" and n > 0 then -- every mined ore gets its own weight; keep the stack's average
		local total = 0
		for _ = 1, n do total += C.RollWeight(name0) end
		local avg = d.Weights[key] or 0
		d.Weights[key] = math.floor(((avg * math.max(old, 0)) + total) / (math.max(old, 0) + n) * 100 + 0.5) / 100
	end
	local kind, name = C.ParseKey(key)
	local base = C.ItemKey(kind, name)
	if not d.Found[base] then
		d.Found[base] = true
		notify(plr, "📖 New in your collection: " .. C.ItemName(base), rgb(160, 220, 255))
	end
end
local function addXP(plr, xp)
	local d = Data[plr]
	d.XP += xp
	while d.XP >= C.XPNeeded(d.Level) do
		d.XP -= C.XPNeeded(d.Level); d.Level += 1
		notify(plr, "⬆️ Level " .. d.Level .. "!", rgb(255, 230, 120), "levelup")
		Fx:FireAllClients("levelup", plr)
	end
end
local function mutationNow()
	local w = C.Weather[RS:GetAttribute("Weather") or "Clear"]
	if w and w.Mutation and math.random() < w.Chance then return w.Mutation end
	return nil
end

-- ===== Rock nodes =====
local function setNode(node, hidden)
	local function f(o)
		if o:IsA("BasePart") then o.Transparency = hidden and 1 or (o:GetAttribute("T0") or 0)
		elseif o:IsA("Light") or o:IsA("ParticleEmitter") then o.Enabled = not hidden end
	end
	f(node); for _, o in node:GetDescendants() do f(o) end
	node.CanCollide = not hidden
end
local function chunks(node)
	for _ = 1, 7 do
		local p = Instance.new("Part"); p.Size = Vector3.one * math.random(5, 12) / 10; p.Color = node.Color; p.Material = node.Material
		p.Position = node.Position + Vector3.new(0, node.Size.Y / 2, 0); p.CanTouch, p.CanQuery = false, false
		p.AssemblyLinearVelocity = Vector3.new(math.random(-18, 18), math.random(12, 28), math.random(-18, 18)); p.Parent = workspace; Debris:AddItem(p, 2.5)
	end
end
local nodeRng = Random.new()
local function respawnNode(node)
	if not node.Parent then return end
	local isl = C.Islands[node:GetAttribute("Island")]
	local o = C.RollOre(isl, 1)
	Models.DressNode(node, o.Name, nodeRng)
	local hp = math.floor(isl.NodeHP * o.HPMult)
	node:SetAttribute("HP", hp); node:SetAttribute("MaxHP", hp); node:SetAttribute("Broken", false)
	setNode(node, false)
end

local bloomIsland = nil -- island index while a Crystal Bloom event is on

local function breakNode(plr, node, d, isl)
	local pick = C.Pickaxes[d.Pickaxe]
	local o = C.OreInfo[node:GetAttribute("Ore")]
	local n = math.floor(pick.Yield) + (math.random() < pick.Yield % 1 and 1 or 0)
	local mut = mutationNow()
	-- pickaxe ability: turns the ore into a better mutation (keeps the weather one if that is worth more) and/or doubles it
	local ab = pick.Ability
	if ab and ab.Mutation and math.random() < (ab.Chance or 1) then
		local cur = mut and C.Mutations[mut]
		if not cur or C.Mutations[ab.Mutation].Mult > cur.Mult then mut = ab.Mutation end
		if (ab.Chance or 1) < 1 then notify(plr, "✨ " .. ab.Name .. "!", C.Mutations[ab.Mutation].Color) end
	end
	if ab and ab.Double and math.random() < ab.Double then n *= 2; notify(plr, "⛏ " .. ab.Name .. "! Double ores", rgb(150, 220, 255)) end
	addItem(plr, C.ItemKey("ore", o.Name, mut), n)
	addXP(plr, C.XPForOre(o.Value) * n)
	local label = (n > 1 and (n .. "x ") or "+1 ") .. C.ItemName(C.ItemKey("ore", o.Name, mut))
	local rIdx = C.RarityIndex[o.Rarity]
	notify(plr, label .. "  · " .. o.Rarity, o.RarityColor, rIdx >= 3 and "rare" or nil)
	-- lucky find: a bonus ore rolled with your pickaxe's luck
	local luck = pick.Luck * relicLuck(d) * (bloomIsland == node:GetAttribute("Island") and 2 or 1)
	if math.random() < C.LuckyFindChance * luck then
		local bonus = C.RollOre(isl, luck)
		addItem(plr, C.ItemKey("ore", bonus.Name, mut), 1)
		addXP(plr, C.XPForOre(bonus.Value))
		notify(plr, "🍀 Lucky find! " .. bonus.Name .. "  · " .. bonus.Rarity, bonus.RarityColor, "rare")
		o = (C.RarityIndex[bonus.Rarity] > rIdx) and bonus or o
	end
	if C.RarityIndex[o.Rarity] >= 5 then
		for _, p in Players:GetPlayers() do notify(p, "✨ " .. plr.Name .. " found a " .. o.Rarity .. " " .. o.Name .. "!", o.RarityColor, p == plr and nil or "rare") end
	end
	Fx:FireAllClients("break", plr, node)
	node:SetAttribute("Broken", true); setNode(node, true); chunks(node)
	if node:GetAttribute("Meteor") then
		task.delay(1, function() node:Destroy() end)
	else
		task.delay(C.NodeRespawn, function() respawnNode(node) end)
	end
	sync(plr)
end

Swing.OnServerEvent:Connect(function(plr, node)
	local d = Data[plr]
	if not d or typeof(node) ~= "Instance" or not CS:HasTag(node, "OreNode") or node:GetAttribute("Broken") then return end
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart"); if not root then return end
	if (root.Position - node.Position).Magnitude > node.Size.Magnitude / 2 + 16 then return end
	local now = os.clock()
	if now - (LastSwing[plr] or 0) < C.Cooldown(d.Ench.Speed) * 0.85 then return end
	local idx = node:GetAttribute("Island"); local isl = C.Islands[idx]
	if not d.Islands[tostring(idx)] then notify(plr, "🔒 Unlock " .. isl.Name .. " at its sign first!", rgb(255, 120, 120)); return end
	local st = Stamina[plr]
	if st.v < C.SwingCost then notify(plr, "Out of stamina — take a breather 🌊", rgb(255, 200, 120)); return end
	LastSwing[plr] = now; st.v -= C.SwingCost; st.last = now

	local o = C.OreInfo[node:GetAttribute("Ore")]
	if d.Ench.Frag > 0 and math.random() < C.FragmentChance then
		local mut = mutationNow()
		addItem(plr, C.ItemKey("frag", o.Name, mut), 1)
		notify(plr, "🔹 " .. C.ItemName(C.ItemKey("frag", o.Name, mut)), rgb(150, 220, 255)); sync(plr)
	end
	local dmg = C.Damage(C.Pickaxes[d.Pickaxe], d.Ench.Power) * (bloomIsland == idx and 2 or 1)
	local hp = node:GetAttribute("HP") - dmg
	Fx:FireAllClients("hit", plr, node, math.floor(dmg))
	if hp <= 0 then breakNode(plr, node, d, isl) else node:SetAttribute("HP", hp) end
end)

-- ===== Boats =====
local function spawnBoat(plr, cf)
	local d = Data[plr]; if not d then return end
	if Boats[plr] then Boats[plr].model:Destroy(); Boats[plr] = nil end
	local b = C.Boats[d.Boat] or C.Boats[1]
	local m = Models.Boat(b.Style, cf); m.Name = plr.Name .. "'s " .. b.Name
	local hull, seat, motor = m.PrimaryPart, m:FindFirstChild("Seat"), m:FindFirstChild("Motor")
	local bv = Instance.new("BodyVelocity"); bv.MaxForce = Vector3.new(1e6, 0, 1e6); bv.Velocity = Vector3.zero; bv.Parent = hull
	local bp = Instance.new("BodyPosition"); bp.MaxForce = Vector3.new(0, 1e6, 0); bp.Position = Vector3.new(0, b.Style == "hover" and 2.5 or 0.2, 0); bp.D = 800; bp.Parent = hull
	local bg = Instance.new("BodyGyro"); bg.MaxTorque = Vector3.new(1e6, 1e6, 1e6); bg.P, bg.D = 4000, 600; bg.CFrame = cf.Rotation; bg.Parent = hull
	local _, yaw = cf:ToOrientation()
	m.Parent = workspace
	pcall(function() hull:SetNetworkOwner(nil) end)
	Boats[plr] = {model = m, seat = seat, bv = bv, bg = bg, wake = motor and motor:FindFirstChild("Wake"), heading = yaw, speed = b.Speed}
	notify(plr, "⛵ Your " .. b.Name .. " is at the dock. Sit on the seat, then drive with W A S D.", rgb(150, 220, 255))
end
RunService.Heartbeat:Connect(function(dt)
	for plr, b in Boats do
		if not b.model.Parent then Boats[plr] = nil; continue end
		local th, st = b.seat.ThrottleFloat, b.seat.SteerFloat
		b.heading -= st * dt * 1.1 * math.clamp(math.abs(th) + 0.3, 0, 1)
		b.bg.CFrame = CFrame.Angles(0, b.heading, 0)
		b.bv.Velocity = b.bg.CFrame.LookVector * th * b.speed
		if b.wake then b.wake.Enabled = th ~= 0 end
	end
end)

-- ===== Shops / actions =====
local function near(plr, tag, dist)
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart"); if not root then return false end
	for _, h in CS:GetTagged(tag) do if (h.Position - root.Position).Magnitude < (dist or 22) then return true end end
	return false
end
local function sellKeys(d, keys)
	local total = 0
	for _, key in keys do
		local n = d.Items[key] or 0
		total += C.ItemValue(key) * n
		d.Items[key] = nil
	end
	total = math.floor(total)
	d.Coins += total
	return total
end

Act.OnServerInvoke = function(plr, action, arg)
	local d = Data[plr]
	if not d then return false, "Loading..." end
	if action == "GetData" then return true, d end
	local msg
	if action == "Favorite" then
		if type(arg) ~= "string" then return false, "?" end
		d.Favs[arg] = (not d.Favs[arg]) or nil
		msg = d.Favs[arg] and ("⭐ Favorited " .. C.ItemName(arg)) or ("Unfavorited " .. C.ItemName(arg))
	elseif action == "SellAll" or action == "SellItem" then
		if not near(plr, "ShopNPC") then return false, "Talk to a merchant to sell" end
		local keys = {}
		if action == "SellItem" then
			if type(arg) == "string" and d.Items[arg] then keys = {arg} end
		else
			for key in d.Items do
				local kind = C.ParseKey(key)
				if not d.Favs[key] and (arg == "all" or arg == kind) then table.insert(keys, key) end
			end
		end
		if #keys == 0 then return false, "Nothing to sell (favorites are kept)" end
		msg = "💰 Sold for $" .. C.Fmt(sellKeys(d, keys))
	elseif action == "BuyPickaxe" then
		local i = tonumber(arg); local p = i and C.Pickaxes[i]
		if not p then return false, "?" end
		return false, "Buy it at its stand on " .. (p.Island and C.Islands[p.Island].Name or "the map")
	elseif action == "EquipPickaxe" then
		local i = tonumber(arg)
		if not i or not d.Pickaxes[tostring(i)] then return false, "You don't own that" end
		d.Pickaxe = i; giveTool(plr); msg = "Equipped " .. C.Pickaxes[i].Name
	elseif action == "Enchant" then
		local e = C.Enchants[arg]; if not e then return false, "?" end
		if not near(plr, "ShopNPC") then return false, "Talk to a merchant or the Wizard" end
		local lvl = d.Ench[arg]
		if lvl >= e.Max then return false, "Already maxed" end
		local cost = C.EnchantCost(arg, lvl)
		if d.Coins < cost then return false, "Insufficient funds" end
		d.Coins -= cost; d.Ench[arg] = lvl + 1; msg = "✨ " .. e.Display .. " → Lv " .. (lvl + 1)
	elseif action == "BuyBoat" then
		local i = tonumber(arg); local b = i and C.Boats[i]
		if not b then return false, "?" end
		if not near(plr, "BoatSeller") then return false, "Talk to a boat seller" end
		if d.Boats[tostring(i)] then return false, "You already own it" end
		if d.Coins < b.Price then return false, "Insufficient funds" end
		d.Coins -= b.Price; d.Boats[tostring(i)] = true; d.Boat = i; msg = "⛵ Bought the " .. b.Name .. "! Spawn it at any dock."
	elseif action == "EquipBoat" then
		local i = tonumber(arg)
		if not i or not d.Boats[tostring(i)] then return false, "You don't own that" end
		d.Boat = i; msg = "Selected the " .. C.Boats[i].Name
	elseif action == "ClaimRelic" then
		local i = tonumber(arg); local isl = i and C.Islands[i]
		if not isl or #isl.Ores == 0 then return false, "?" end
		if d.Relics[tostring(i)] then return false, "Already claimed" end
		for _, o in isl.Ores do
			if not d.Found[C.ItemKey("ore", o.Name)] or not d.Found[C.ItemKey("frag", o.Name)] then return false, "Collect every ore and fragment first" end
		end
		d.Relics[tostring(i)] = true; d.Coins += C.RelicCoins(i)
		msg = "🏆 You got the " .. isl.Relic .. "! +$" .. C.Fmt(C.RelicCoins(i)) .. " and +10% luck forever"
		Fx:FireAllClients("levelup", plr)
	else
		return false, "?"
	end
	sync(plr)
	return true, msg
end

-- ===== World prompts =====
local function bind(tag, fn) for _, i in CS:GetTagged(tag) do task.spawn(fn, i) end; CS:GetInstanceAddedSignal(tag):Connect(fn) end
bind("ShopNPC", function(head)
	head:WaitForChild("NPCPrompt").Triggered:Connect(function(plr) OpenUI:FireClient(plr, "Shop", head:GetAttribute("Island")) end)
end)
bind("BoatSeller", function(head)
	head:WaitForChild("NPCPrompt").Triggered:Connect(function(plr) OpenUI:FireClient(plr, "Boats") end)
end)
bind("SpawnMerchant", function(head)
	head:WaitForChild("NPCPrompt").Triggered:Connect(function(plr)
		local d, i = Data[plr], head:GetAttribute("Island"); if not d then return end
		if not d.Islands[tostring(i)] then return notify(plr, "🔒 Unlock " .. C.Islands[i].Name .. " first!", rgb(255, 120, 120)) end
		d.Spawn = i; sync(plr)
		notify(plr, "🏠 You will now spawn on " .. C.Islands[i].Name, rgb(150, 255, 170), "rare")
	end)
end)
bind("PickaxeStand", function(top)
	top:WaitForChild("StandPrompt").Triggered:Connect(function(plr)
		local d, i = Data[plr], top:GetAttribute("Pickaxe"); local p = i and C.Pickaxes[i]
		if not d or not p then return end
		if d.Pickaxes[tostring(i)] then
			if d.Pickaxe == i then return notify(plr, "You already have the " .. p.Name .. " equipped") end
			d.Pickaxe = i; giveTool(plr); sync(plr); return notify(plr, "Equipped " .. p.Name, rgb(150, 255, 170))
		end
		if d.Level < p.Level then return notify(plr, "🔒 You need level " .. p.Level .. " for the " .. p.Name, rgb(255, 120, 120)) end
		if d.Coins < p.Price then return notify(plr, "Insufficient funds! You need $" .. C.Fmt(p.Price - d.Coins) .. " more", rgb(255, 120, 120)) end
		d.Coins -= p.Price; d.Pickaxes[tostring(i)] = true; d.Pickaxe = i; giveTool(plr); sync(plr)
		notify(plr, "⛏ Bought the " .. p.Name .. "!", rgb(150, 255, 170), "rare")
		Fx:FireAllClients("levelup", plr)
	end)
end)
bind("Dock", function(dock)
	dock:WaitForChild("DockPrompt").Triggered:Connect(function(plr) spawnBoat(plr, dock:GetAttribute("BoatCF")) end)
end)
bind("UnlockSign", function(sign)
	sign:WaitForChild("UnlockPrompt").Triggered:Connect(function(plr)
		local d, idx = Data[plr], sign:GetAttribute("Island"); local isl = C.Islands[idx]
		if not d or d.Islands[tostring(idx)] then return notify(plr, "Already unlocked!") end
		if d.Coins < isl.Unlock then return notify(plr, "Insufficient funds! Need $" .. C.Fmt(isl.Unlock - d.Coins) .. " more to unlock " .. isl.Name, rgb(255, 120, 120)) end
		d.Coins -= isl.Unlock; d.Islands[tostring(idx)] = true; sync(plr)
		notify(plr, "🏝 Unlocked " .. isl.Name .. "!", rgb(120, 255, 160), "rare")
	end)
end)

-- ===== Island events =====
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = {} -- set to the island ground parts each time (islands are parts now)
groundParams.IgnoreWater = true
-- a random spot on dry land of the island, returned at ground height
local function islandSpot(isl, minF, maxF)
	groundParams.FilterDescendantsInstances = CS:GetTagged("IslandGround")
	for _ = 1, 30 do
		local a, r = math.random() * math.pi * 2, isl.Radius * (minF + math.random() * (maxF - minF))
		local p = isl.Pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local hit = workspace:Raycast(p + Vector3.new(0, 400, 0), Vector3.new(0, -460, 0), groundParams)
		if hit and hit.Position.Y > 1.5 then return hit.Position end
	end
	return isl.Pos + Vector3.new(0, 4, 0)
end
local function announce(text, color, seconds) Banner:FireAllClients(text, color, seconds) end
local eventStuff = {}

local runners = {}
runners.Meteor = function(i, isl)
	local folder = workspace.MiningWorld[isl.Name]:FindFirstChild("Nodes")
	for k = 1, 4 do
		task.delay(k * 1.5, function()
			local ground = islandSpot(isl, 0.25, 0.75)
			local s = 7
			local node = Instance.new("Part"); node.Name = "Meteor"; node.Anchored = true; node.Size = Vector3.new(s, s * 0.75, s)
			node.Material = Enum.Material.Basalt; node.Color = rgb(60, 45, 40)
			local landCF = CFrame.new(ground + Vector3.new(0, s * 0.3, 0)) * CFrame.Angles(0, math.random() * 6, 0)
			node.CFrame = landCF + Vector3.new(60, 260, 40); node.Parent = folder
			local fire = Instance.new("Fire"); fire.Size = 12; fire.Heat = 20; fire.Parent = node
			local t = TS:Create(node, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {CFrame = landCF}); t:Play(); t.Completed:Wait()
			fire:Destroy()
			Fx:FireAllClients("impact", nil, node)
			-- only Rare or better ores in meteors
			local pool = {}
			for _, o in isl.Ores do if C.RarityIndex[o.Rarity] >= 3 then table.insert(pool, o) end end
			local o = C.RollOre({Ores = pool}, 3)
			local ground = CS:GetTagged("IslandGround"); table.insert(ground, workspace.Terrain)
			Models.SeatNode(node, ground)
			Models.DressNode(node, o.Name, nodeRng)
			local hp = math.floor(isl.NodeHP * o.HPMult * 2)
			node:SetAttribute("Island", i); node:SetAttribute("HP", hp); node:SetAttribute("MaxHP", hp); node:SetAttribute("Meteor", true)
			CS:AddTag(node, "OreNode")
			table.insert(eventStuff, node)
		end)
	end
end
runners.Bloom = function(i, isl)
	bloomIsland = i
	for _, node in CS:GetTagged("OreNode") do
		if node:GetAttribute("Island") == i and node:GetAttribute("Broken") then respawnNode(node) end
	end
end
runners.Treasure = function(i, isl)
	local spot = islandSpot(isl, 0.3, 0.8) + Vector3.new(0, 1.2, 0)
	local chest = Instance.new("Model"); chest.Name = "TreasureChest"
	local base = Instance.new("Part"); base.Anchored = true; base.Size = Vector3.new(4, 2.4, 2.6); base.CFrame = CFrame.new(spot); base.Color = rgb(130, 85, 45); base.Material = Enum.Material.WoodPlanks; base.Parent = chest
	local lid = Instance.new("Part"); lid.Anchored = true; lid.Size = Vector3.new(4.1, 0.9, 2.7); lid.CFrame = CFrame.new(spot + Vector3.new(0, 1.65, 0)); lid.Color = rgb(150, 100, 55); lid.Material = Enum.Material.WoodPlanks; lid.Parent = chest
	local band = Instance.new("Part"); band.Anchored = true; band.Size = Vector3.new(0.5, 3.4, 2.8); band.CFrame = CFrame.new(spot + Vector3.new(0, 0.5, 0)); band.Color = rgb(255, 205, 70); band.Material = Enum.Material.Metal; band.CanCollide = false; band.Parent = chest
	local l = Instance.new("PointLight"); l.Color, l.Range, l.Brightness = rgb(255, 210, 90), 18, 2; l.Parent = lid
	local beam = Instance.new("Part"); beam.Anchored, beam.CanCollide = true, false; beam.Size = Vector3.new(1.5, 200, 1.5); beam.CFrame = CFrame.new(spot + Vector3.new(0, 100, 0))
	beam.Color = rgb(255, 220, 120); beam.Material = Enum.Material.Neon; beam.Transparency = 0.6; beam.Parent = chest
	chest.Parent = workspace
	table.insert(eventStuff, chest)
	local opened = {}
	local pp = Instance.new("ProximityPrompt"); pp.ActionText = "Open Treasure"; pp.HoldDuration = 1; pp.RequiresLineOfSight = false; pp.Parent = base
	pp.Triggered:Connect(function(plr)
		local d = Data[plr]; if not d or opened[plr] then return end
		opened[plr] = true
		local coins = math.floor(math.max(500, isl.Unlock * 0.4) * (0.8 + math.random() * 0.6))
		d.Coins += coins
		local got = {}
		for _ = 1, 3 do local o = C.RollOre(isl, 2); addItem(plr, C.ItemKey("frag", o.Name), 2); table.insert(got, o.Name) end
		notify(plr, "🧰 Treasure! +$" .. C.Fmt(coins) .. " and fragments: " .. table.concat(got, ", "), rgb(255, 220, 120), "rare")
		Fx:FireAllClients("levelup", plr)
		sync(plr)
	end)
end

task.spawn(function()
	task.wait(90)
	while true do
		local choices = {}
		for i, isl in C.Islands do if #isl.Ores > 0 then table.insert(choices, i) end end
		local i = choices[math.random(#choices)]; local isl = C.Islands[i]
		local ev = C.Events[math.random(#C.Events)]
		RS:SetAttribute("Event", ev.Icon .. " " .. ev.Name .. " on " .. isl.Name)
		RS:SetAttribute("EventEnds", os.time() + C.EventLength)
		announce(ev.Icon .. " " .. ev.Name .. " on " .. isl.Name .. "!  " .. ev.Desc, rgb(255, 225, 140), 8)
		local ok, err = pcall(runners[ev.Id], i, isl)
		if not ok then warn("Event failed:", err) end
		task.wait(C.EventLength)
		bloomIsland = nil
		for _, thing in eventStuff do if thing.Parent then thing:Destroy() end end
		table.clear(eventStuff)
		RS:SetAttribute("Event", nil); RS:SetAttribute("EventEnds", nil)
		announce("The " .. ev.Name .. " on " .. isl.Name .. " is over.", rgb(200, 200, 210), 4)
		task.wait(math.random(C.EventEvery[1], C.EventEvery[2]))
	end
end)

-- ===== Admin =====
local TCS = game:GetService("TextChatService")
local function findOre(name) name = tostring(name):lower(); for n in C.OreInfo do if n:lower() == name then return n end end end
local function num(v) return tonumber((tostring(v):gsub(",", ""))) end
local giveCmds = {money = true, ore = true, frag = true, level = true, pickaxe = true, enchant = true, unlock = true, maxout = true}
local function findPlayer(name)
	name = tostring(name or ""):lower(); if name == "" then return nil end
	for _, p in Players:GetPlayers() do if p.Name:lower() == name or p.DisplayName:lower() == name then return p end end
	for _, p in Players:GetPlayers() do if p.Name:lower():sub(1, #name) == name or p.DisplayName:lower():sub(1, #name) == name then return p end end
end
local function admin(caller, cmd, a, b, who)
	if not isAdmin(caller) then return false, "No permission" end
	-- giveaways: an admin can run give commands on another player (who = their name; empty = yourself)
	local plr = caller
	if who and tostring(who) ~= "" and giveCmds[cmd] then
		plr = findPlayer(who); if not plr then return false, "No player called " .. tostring(who) .. " in this server" end
	end
	local d = Data[plr]; if not d then return false, "Loading..." end
	local msg
	if cmd == "money" then
		local n = num(a); if not n then return false, "Usage: /money <amount>" end
		d.Coins = math.clamp(d.Coins + math.floor(n), 0, 1e15); msg = "Coins " .. (n >= 0 and "+" or "") .. C.Fmt(n)
	elseif cmd == "ore" or cmd == "frag" then
		local n = math.floor(num(b) or 1)
		if tostring(a):lower() == "all" then for name in C.OreInfo do addItem(plr, C.ItemKey(cmd, name), n) end; msg = ("+%d of every %s"):format(n, cmd)
		else
			local name = findOre(a); if not name then return false, "Unknown ore. Usage: /" .. cmd .. " <name|all> <amount>" end
			addItem(plr, C.ItemKey(cmd, name), n); msg = ("+%d %s"):format(n, name)
		end
	elseif cmd == "level" then
		local n = num(a); if not n then return false, "Usage: /level <number>" end
		d.Level = math.max(1, math.floor(n)); d.XP = 0; msg = "Level " .. d.Level
	elseif cmd == "pickaxe" then
		local i = a == "max" and #C.Pickaxes or num(a)
		if not i or not C.Pickaxes[i] then return false, "Usage: /pickaxe <1-" .. #C.Pickaxes .. "|max>" end
		d.Pickaxes[tostring(i)] = true; d.Pickaxe = i; giveTool(plr); msg = "Pickaxe: " .. C.Pickaxes[i].Name
	elseif cmd == "enchant" then
		for k, e in C.Enchants do d.Ench[k] = e.Max end; msg = "All enchants maxed"
	elseif cmd == "unlock" then
		for i in C.Islands do d.Islands[tostring(i)] = true end; msg = "All islands unlocked"
	elseif cmd == "tp" then
		local i = num(a); local isl = C.Islands[i or 0]
		if not isl then return false, "Usage: /tp <1-" .. #C.Islands .. ">" end
		local spot = padPos(i) or islandSpot(isl, 0, 0.1)
		if plr.Character then plr.Character:PivotTo(CFrame.new(spot + Vector3.new(math.random(-3, 3), 5, math.random(-3, 3)))) end
		msg = "Teleported to " .. isl.Name
	elseif cmd == "weather" then
		local id = a == "acid" and "AcidRain" or a == "rain" and "Rain" or "Clear"
		RS:SetAttribute("Weather", id); msg = "Weather: " .. id .. " (until the next change)"
	elseif cmd == "maxout" then
		d.Coins = math.clamp(d.Coins + 1e9, 0, 1e15); d.Level = math.max(d.Level, 70)
		for i in C.Pickaxes do d.Pickaxes[tostring(i)] = true end; d.Pickaxe = #C.Pickaxes
		for i in C.Boats do d.Boats[tostring(i)] = true end
		for k, e in C.Enchants do d.Ench[k] = e.Max end
		for i in C.Islands do d.Islands[tostring(i)] = true end
		giveTool(plr); msg = "Maxed out everything!"
	elseif cmd == "reset" then
		Data[plr] = newData(); giveTool(plr); msg = "Data reset"
	else return false, "Unknown command" end
	sync(plr)
	if plr ~= caller then
		notify(plr, "🎁 " .. caller.DisplayName .. " gave you: " .. msg, rgb(255, 220, 120), "rare")
		msg = "Gave " .. plr.DisplayName .. ": " .. msg
	end
	return true, msg
end
AdminR.OnServerInvoke = admin
local cmds = {"money", "ore", "frag", "level", "pickaxe", "enchant", "unlock", "tp", "weather", "maxout", "reset"}
local function runText(plr, text)
	local args = text:split(" "); local cmd = table.remove(args, 1):sub(2):lower()
	local a, b = args[1], args[2]
	if (cmd == "ore" or cmd == "frag") and #args > 1 and num(args[#args]) then b = table.remove(args); a = table.concat(args, " ") end
	local ok, msg = admin(plr, cmd, a, b)
	if msg then notify(plr, msg, ok and rgb(150, 255, 170) or rgb(255, 130, 130)) end
end
if TCS.ChatVersion == Enum.ChatVersion.TextChatService then
	for _, name in cmds do
		local c = Instance.new("TextChatCommand"); c.Name = "Admin_" .. name; c.PrimaryAlias = "/" .. name; c.Parent = TCS
		c.Triggered:Connect(function(src, text) local plr = Players:GetPlayerByUserId(src.UserId); if plr then runText(plr, text) end end)
	end
else
	Players.PlayerAdded:Connect(function(plr) plr.Chatted:Connect(function(m) if m:sub(1, 1) == "/" then runText(plr, m) end end) end)
end

-- ===== Ore rocks sit properly on the ground (also fixes rocks in a world saved earlier) =====
task.spawn(function()
	local world = workspace:WaitForChild("MiningWorld")
	while not world:GetAttribute("Ready") do task.wait(0.2) end
	local ground = CS:GetTagged("IslandGround")
	table.insert(ground, workspace.Terrain)
	for _, node in CS:GetTagged("OreNode") do
		if node:IsDescendantOf(world) then Models.SeatNode(node, ground) end
	end
end)
