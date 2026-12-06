-- Script | Put in: ServerScriptService | Name: GameServer
-- Data saving, mining, stamina, fragments, shop, enchants, island unlocks.
local Players, RS, CS, DSS, RunService = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("CollectionService"),
	game:GetService("DataStoreService"), game:GetService("RunService")
local C = require(RS:WaitForChild("Shared"):WaitForChild("MiningConfig"))
local store = DSS:GetDataStore("ChillMinerV1")

local remotes = Instance.new("Folder"); remotes.Name = "MiningRemotes"; remotes.Parent = RS
local function mk(class, name) local r = Instance.new(class); r.Name = name; r.Parent = remotes; return r end
local Swing, Notify, Sync, OpenShop, Shop = mk("RemoteEvent","Swing"), mk("RemoteEvent","Notify"), mk("RemoteEvent","Sync"), mk("RemoteEvent","OpenShop"), mk("RemoteFunction","Shop")
local AdminR = mk("RemoteFunction","Admin")
local Fx = mk("RemoteEvent","Fx") -- tells every player to play swing / hit / break effects
local Debris = game:GetService("Debris")

local oreInfo = {}
for _, isl in C.Islands do for _, o in isl.Ores or {} do oreInfo[o.Name] = o end end

local Data, Stamina, LastSwing = {}, {}, {}
local function newData() return {Coins=0, Ores={}, Frags={}, Pickaxe=1, Ench={Speed=0,Power=0,Frag=0}, Islands={["1"]=true}} end
local function fmt(n) return tostring(math.floor(n)):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","") end
local function notify(plr, text, color, sfx) Notify:FireClient(plr, text, color or Color3.new(1,1,1), sfx) end
local function isAdmin(plr)
	if RunService:IsStudio() or table.find(C.Admins, plr.UserId) then return true end
	if game.CreatorType == Enum.CreatorType.User then return plr.UserId == game.CreatorId end
	local ok, rank = pcall(function() return plr:GetRankInGroup(game.CreatorId) end)
	return ok and rank == 255
end
local function sync(plr) if Data[plr] then Sync:FireClient(plr, Data[plr]) end end

local function giveTool(plr)
	local d = Data[plr]; local char = plr.Character
	if not d or not char then return end
	for _, c in {plr.Backpack, char} do local old = c:FindFirstChild("Pickaxe"); if old then old:Destroy() end end
	local oldBack = char:FindFirstChild("BackPickaxe"); if oldBack then oldBack:Destroy() end
	local pick = C.Pickaxes[d.Pickaxe]
	local tool = Instance.new("Tool"); tool.Name = "Pickaxe"; tool.CanBeDropped = false; tool.ToolTip = pick.Name
	local m = C.BuildPickaxe(pick)
	for _, p in m:GetChildren() do p.Parent = tool end
	m:Destroy()
	-- Hand grips the lower handle; turned 90 degrees so the sharp points (not the flat side) hit the rock
	tool.Grip = CFrame.new(0, -1.3, 0) * CFrame.Angles(0, math.rad(90), 0)
	tool.Parent = plr.Backpack

	-- A copy strapped diagonally on the back, shown only while the pickaxe is NOT in hand
	local torso = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	if torso then
		local back = C.BuildPickaxe(pick); back.Name = "BackPickaxe"
		for _, p in back:GetDescendants() do
			if p:IsA("BasePart") then p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true; p:SetAttribute("T0", p.Transparency) end
		end
		local w = Instance.new("Weld"); w.Part0, w.Part1 = torso, back.PrimaryPart
		w.C0 = CFrame.new(0, 0, 0.85) * CFrame.Angles(0, 0, math.rad(-35)); w.Parent = back.PrimaryPart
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
end

-- ===== Force R6 characters =====
Players.CharacterAutoLoads = false
local function spawnChar(plr)
	if not plr.Parent then return end
	local desc
	if plr.UserId > 0 then
		local ok, res = pcall(function() return Players:GetHumanoidDescriptionFromUserId(plr.UserId) end)
		if ok then desc = res end
	end
	local char = Players:CreateHumanoidModelFromDescription(desc or Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6)
	char.Name = plr.Name
	local world = workspace:FindFirstChild("MiningWorld")
	local sp = world and world:FindFirstChild("Spawn")
	local pos = sp and sp.Position or Vector3.new(0, 5, 0)
	char:PivotTo(CFrame.new(pos + Vector3.new(math.random(-3, 3), 4, math.random(-3, 3))))
	local oldChar = plr.Character
	plr.Character = char
	char.Parent = workspace
	if oldChar and oldChar ~= char then oldChar:Destroy() end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then hum.Died:Connect(function() task.wait(Players.RespawnTime); spawnChar(plr) end) end
end

local function save(plr)
	if Data[plr] then pcall(function() store:SetAsync("p"..plr.UserId, Data[plr]) end) end
end
local function onPlayer(plr)
	local d = newData()
	local ok, res = pcall(function() return store:GetAsync("p"..plr.UserId) end)
	if ok and res then
		for k, v in res do d[k] = v end
		for k, v in newData().Ench do d.Ench[k] = d.Ench[k] or v end
	end
	Data[plr] = d; Stamina[plr] = {v = C.MaxStamina, last = 0}
	plr:SetAttribute("MaxStamina", C.MaxStamina); plr:SetAttribute("IsAdmin", isAdmin(plr))
	plr.CharacterAdded:Connect(function() task.wait(0.5); giveTool(plr) end)
	sync(plr)
	spawnChar(plr)
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end -- players who joined before this script started
Players.PlayerRemoving:Connect(function(plr) save(plr); Data[plr], Stamina[plr], LastSwing[plr] = nil, nil, nil end)
task.spawn(function() while task.wait(60) do for _, p in Players:GetPlayers() do save(p) end end end)
game:BindToClose(function() for _, p in Players:GetPlayers() do save(p) end end)

-- Stamina regen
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

-- Ore rolling (luck boosts rare ores far more than common ones)
local function roll(isl, luck)
	local ws, total = {}, 0
	for i, o in isl.Ores do local p = o.Weight / isl.Total; ws[i] = o.Weight * luck ^ (1.5 * (1 - p)); total += ws[i] end
	local r = math.random() * total
	for i, o in isl.Ores do r -= ws[i]; if r <= 0 then return o end end
	return isl.Ores[1]
end
local function add(tbl, k, n) tbl[k] = (tbl[k] or 0) + n end

local function setNode(node, hidden)
	local function f(o)
		if o:IsA("BasePart") then o.Transparency = hidden and 1 or (o:GetAttribute("T0") or 0) elseif o:IsA("Light") then o.Enabled = not hidden end
	end
	f(node); for _, o in node:GetDescendants() do f(o) end
	node.CanCollide = not hidden
end
local function chunks(node)
	for _ = 1, 7 do
		local p = Instance.new("Part"); p.Size = Vector3.one * math.random(5, 12) / 10; p.Color = node.Color; p.Material = node.Material
		p.Position = node.Position + Vector3.new(0, node.Size.Y/2, 0); p.CanTouch = false
		p.AssemblyLinearVelocity = Vector3.new(math.random(-18,18), math.random(12,28), math.random(-18,18)); p.Parent = workspace; Debris:AddItem(p, 2.5)
	end
end

local function breakNode(plr, node, d, isl)
	local pick = C.Pickaxes[d.Pickaxe]
	local n = math.floor(pick.Yield) + (math.random() < pick.Yield % 1 and 1 or 0)
	for _ = 1, n do
		local o = roll(isl, pick.Luck)
		add(d.Ores, o.Name, 1)
		local odds = math.floor(isl.Total / o.Weight)
		if odds >= 20 then notify(plr, ("✨ %s  (1 in %s)"):format(o.Name, fmt(odds)), Color3.fromHSV(math.clamp(odds/2000,0,1)*0.8, 0.5, 1), "rare")
		else notify(plr, "+1 "..o.Name, Color3.fromRGB(220,220,220)) end
	end
	Fx:FireAllClients("break", plr, node)
	node:SetAttribute("Broken", true); setNode(node, true); chunks(node)
	task.delay(C.NodeRespawn, function()
		node:SetAttribute("HP", node:GetAttribute("MaxHP")); node:SetAttribute("Broken", false); setNode(node, false)
	end)
	sync(plr)
end

Swing.OnServerEvent:Connect(function(plr, node)
	local d = Data[plr]
	if not d or typeof(node) ~= "Instance" or not CS:HasTag(node, "OreNode") or node:GetAttribute("Broken") then return end
	local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart"); if not root then return end
	if (root.Position - node.Position).Magnitude > node.Size.Magnitude/2 + 16 then return end
	local now = os.clock()
	if now - (LastSwing[plr] or 0) < C.Cooldown(d.Ench.Speed) * 0.85 then return end
	local idx = node:GetAttribute("Island"); local isl = C.Islands[idx]
	if not d.Islands[tostring(idx)] then notify(plr, "🔒 Unlock "..isl.Name.." at its sign first!", Color3.fromRGB(255,120,120)); return end
	local st = Stamina[plr]
	if st.v < C.SwingCost then notify(plr, "Out of stamina — take a breather 🌊", Color3.fromRGB(255,200,120)); return end
	LastSwing[plr] = now; st.v -= C.SwingCost; st.last = now

	if d.Ench.Frag > 0 and math.random() < C.FragmentChance then
		local o = roll(isl, C.Pickaxes[d.Pickaxe].Luck)
		add(d.Frags, o.Name, 1); notify(plr, "🔹 "..o.Name.." Fragment", Color3.fromRGB(150,220,255)); sync(plr)
	end
	local dmg = C.Damage(C.Pickaxes[d.Pickaxe], d.Ench.Power)
	local hp = node:GetAttribute("HP") - dmg
	Fx:FireAllClients("hit", plr, node, math.floor(dmg))
	if hp <= 0 then breakNode(plr, node, d, isl) else node:SetAttribute("HP", hp) end
end)

-- Shop
local function nearShop(plr)
	local root, shop = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart"), CS:GetTagged("ShopStand")[1]
	return root and shop and (root.Position - shop.Position).Magnitude < 40
end
Shop.OnServerInvoke = function(plr, action, arg)
	local d = Data[plr]
	if not d then return false, "Loading..." end
	if not nearShop(plr) then return false, "Get closer to the shop" end
	local msg
	if action == "SellOres" or action == "SellFrags" then
		local tbl, mult = action == "SellOres" and d.Ores or d.Frags, action == "SellOres" and 1 or C.FragmentFraction
		local total = 0
		for name, n in tbl do total += (oreInfo[name] and oreInfo[name].Value or 0) * n * mult end
		total = math.floor(total)
		if total <= 0 then return false, "Nothing to sell" end
		table.clear(tbl); d.Coins += total; msg = "Sold for $"..fmt(total)
	elseif action == "BuyPickaxe" then
		local nxt = C.Pickaxes[d.Pickaxe + 1]
		if not nxt then return false, "Max pickaxe!" end
		if d.Coins < nxt.Price then return false, "Not enough coins" end
		d.Coins -= nxt.Price; d.Pickaxe += 1; giveTool(plr); msg = "Bought "..nxt.Name
	elseif action == "Enchant" and C.Enchants[arg] then
		local lvl, e = d.Ench[arg], C.Enchants[arg]
		if lvl >= e.Max then return false, "Already maxed" end
		local cost = C.EnchantCost(arg, lvl)
		if d.Coins < cost then return false, "Not enough coins" end
		d.Coins -= cost; d.Ench[arg] = lvl + 1; msg = e.Display.." → Lv "..(lvl+1)
	else return false, "?" end
	sync(plr); return true, msg
end

-- Hook up world objects (works whether the world loads before or after this script)
local function bind(tag, fn) for _, i in CS:GetTagged(tag) do fn(i) end; CS:GetInstanceAddedSignal(tag):Connect(fn) end
bind("ShopStand", function(part)
	local pp = part:WaitForChild("ShopPrompt"); pp.Triggered:Connect(function(plr) OpenShop:FireClient(plr) end)
end)
bind("UnlockSign", function(sign)
	local pp = sign:WaitForChild("ProximityPrompt")
	pp.Triggered:Connect(function(plr)
		local d, idx = Data[plr], sign:GetAttribute("Island"); local isl = C.Islands[idx]
		if not d or d.Islands[tostring(idx)] then return notify(plr, "Already unlocked!") end
		if d.Coins < isl.Unlock then return notify(plr, "Need $"..fmt(isl.Unlock).." to unlock "..isl.Name, Color3.fromRGB(255,120,120)) end
		d.Coins -= isl.Unlock; d.Islands[tostring(idx)] = true; sync(plr)
		notify(plr, "🏝 Unlocked "..isl.Name.."!", Color3.fromRGB(120,255,160), "rare")
	end)
end)

-- ===== ADMIN =====
local TCS = game:GetService("TextChatService")
local function findOre(name) name = tostring(name):lower(); for n in oreInfo do if n:lower() == name then return n end end end
local function num(v) return tonumber((tostring(v):gsub(",", ""))) end
local function admin(plr, cmd, a, b)
	if not isAdmin(plr) then return false, "No permission" end
	local d = Data[plr]; if not d then return false, "Loading..." end
	local msg
	if cmd == "money" then
		local n = num(a); if not n then return false, "Usage: /money <amount>" end
		d.Coins = math.clamp(d.Coins + math.floor(n), 0, 1e15); msg = "Coins "..(n >= 0 and "+" or "")..fmt(n)
	elseif cmd == "ore" or cmd == "frag" then
		local tbl, n = cmd == "ore" and d.Ores or d.Frags, math.floor(num(b) or 1)
		if tostring(a):lower() == "all" then for name in oreInfo do add(tbl, name, n) end; msg = ("+%d of every %s"):format(n, cmd)
		else
			local name = findOre(a); if not name then return false, "Unknown ore. Usage: /"..cmd.." <name|all> <amount>" end
			add(tbl, name, n); msg = ("+%d %s"):format(n, name)
		end
	elseif cmd == "pickaxe" then
		local i = a == "max" and #C.Pickaxes or num(a)
		if not i or not C.Pickaxes[i] then return false, "Usage: /pickaxe <1-"..#C.Pickaxes.."|max>" end
		d.Pickaxe = i; giveTool(plr); msg = "Pickaxe: "..C.Pickaxes[i].Name
	elseif cmd == "enchant" then
		if a == "all" or a == "max" then for k, e in C.Enchants do d.Ench[k] = e.Max end; msg = "All enchants maxed"
		else
			local key; for k in C.Enchants do if k:lower() == tostring(a):lower() then key = k end end
			if not key then return false, "Usage: /enchant <speed|power|frag|all> <level>" end
			d.Ench[key] = math.clamp(b == "max" and C.Enchants[key].Max or (num(b) or 1), 0, C.Enchants[key].Max); msg = key.." → Lv "..d.Ench[key]
		end
	elseif cmd == "unlock" then
		if a == "all" or a == nil then for i in C.Islands do d.Islands[tostring(i)] = true end; msg = "All islands unlocked"
		else local i = num(a); if not C.Islands[i] then return false, "Island 1-"..#C.Islands end; d.Islands[tostring(i)] = true; msg = "Unlocked "..C.Islands[i].Name end
	elseif cmd == "tp" then
		local i = num(a); local isl = C.Islands[i or 0]
		if not isl then return false, "Usage: /tp <1-"..#C.Islands..">" end
		if plr.Character then plr.Character:PivotTo(CFrame.new(isl.Pos + Vector3.new(0, 9, 0))) end; msg = "Teleported to "..isl.Name
	elseif cmd == "maxout" then
		d.Coins = math.clamp(d.Coins + 1e9, 0, 1e15); d.Pickaxe = #C.Pickaxes
		for k, e in C.Enchants do d.Ench[k] = e.Max end
		for i in C.Islands do d.Islands[tostring(i)] = true end
		giveTool(plr); msg = "Maxed out everything!"
	elseif cmd == "reset" then
		Data[plr] = newData(); giveTool(plr); msg = "Data reset"
	else return false, "Unknown command" end
	sync(plr); return true, msg
end
AdminR.OnServerInvoke = admin

-- Chat commands: /money /ore /frag /pickaxe /enchant /unlock /tp /maxout /reset
local function runText(plr, text)
	local args = text:split(" "); local cmd = table.remove(args, 1):sub(2):lower()
	local a, b = args[1], args[2]
	if (cmd == "ore" or cmd == "frag") and #args > 1 and num(args[#args]) then b = table.remove(args); a = table.concat(args, " ") end
	local ok, msg = admin(plr, cmd, a, b)
	if msg then notify(plr, msg, ok and Color3.fromRGB(150,255,170) or Color3.fromRGB(255,130,130)) end
end
if TCS.ChatVersion == Enum.ChatVersion.TextChatService then
	for _, name in {"money","ore","frag","pickaxe","enchant","unlock","tp","maxout","reset"} do
		local c = Instance.new("TextChatCommand"); c.Name = "Admin_"..name; c.PrimaryAlias = "/"..name; c.Parent = TCS
		c.Triggered:Connect(function(src, text) local plr = Players:GetPlayerByUserId(src.UserId); if plr then runText(plr, text) end end)
	end
else
	Players.PlayerAdded:Connect(function(plr) plr.Chatted:Connect(function(m) if m:sub(1,1) == "/" then runText(plr, m) end end) end)
end
