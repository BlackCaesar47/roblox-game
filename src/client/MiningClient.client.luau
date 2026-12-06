-- LocalScript | Put in: StarterPlayer > StarterPlayerScripts | Name: MiningClient
-- HUD, stamina bar, shop UI, music + mining sounds, swinging.
local Players, RS, CS, TS, SoundService = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("CollectionService"),
	game:GetService("TweenService"), game:GetService("SoundService")
local plr = Players.LocalPlayer
local C = require(RS:WaitForChild("Shared"):WaitForChild("MiningConfig"))
local R = RS:WaitForChild("MiningRemotes")
local oreInfo = {}
for _, isl in C.Islands do for _, o in isl.Ores or {} do oreInfo[o.Name] = o end end
local data

local function fmt(n) return tostring(math.floor(n)):reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","") end
local function new(class, props, parent) local i = Instance.new(class); for k, v in props do i[k] = v end; i.Parent = parent; return i end
local function corner(p, r) new("UICorner", {CornerRadius = UDim.new(0, r or 8)}, p) end

-- Audio
local function snd(id, vol, loop)
	if id == "" then return nil end
	return new("Sound", {SoundId = id, Volume = vol, Looped = loop}, SoundService)
end
local sSwing, sHit, sBreak, sRare = snd(C.Sounds.Swing, 0.5), snd(C.Sounds.Hit, 0.6), snd(C.Sounds.Break, 0.7), snd(C.Sounds.Rare, 0.6)
local ocean = snd(C.Sounds.Ocean, 0.25, true); if ocean then ocean:Play() end
local function play(s) if s then s.PlaybackSpeed = 0.9 + math.random()*0.25; s:Play() end end
task.spawn(function()
	local list = C.Sounds.Music; if #list == 0 then return end
	local s, i = new("Sound", {Volume = 0.3}, SoundService), math.random(#list)
	while true do s.SoundId = list[i]; s:Play(); s.Ended:Wait(); i = i % #list + 1 end
end)

-- HUD
local gui = new("ScreenGui", {Name = "MinerHUD", ResetOnSpawn = false, IgnoreGuiInset = true}, plr:WaitForChild("PlayerGui"))
local coins = new("TextLabel", {Size = UDim2.fromOffset(220,40), Position = UDim2.new(0,16,0,60), BackgroundColor3 = Color3.fromRGB(25,30,40), BackgroundTransparency = 0.25,
	TextColor3 = Color3.fromRGB(255,220,100), Font = Enum.Font.GothamBold, TextSize = 22, Text = "$0"}, gui); corner(coins)
local info = new("TextLabel", {Size = UDim2.fromOffset(220,26), Position = UDim2.new(0,16,0,104), BackgroundTransparency = 1, TextColor3 = Color3.new(1,1,1),
	Font = Enum.Font.Gotham, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextStrokeTransparency = 0.5, Text = ""}, gui)
local barBg = new("Frame", {Size = UDim2.fromOffset(320,18), AnchorPoint = Vector2.new(0.5,1), Position = UDim2.new(0.5,0,1,-28), BackgroundColor3 = Color3.fromRGB(25,30,40), BackgroundTransparency = 0.2}, gui); corner(barBg, 9)
local bar = new("Frame", {Size = UDim2.fromScale(1,1), BackgroundColor3 = Color3.fromRGB(90,220,150)}, barBg); corner(bar, 9)
new("TextLabel", {Size = UDim2.new(1,0,0,16), Position = UDim2.new(0,0,0,-18), BackgroundTransparency = 1, Text = "STAMINA", TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 12, TextStrokeTransparency = 0.5}, barBg)
local function updateBar()
	local s = (plr:GetAttribute("Stamina") or 100) / (plr:GetAttribute("MaxStamina") or 100)
	bar.Size = UDim2.fromScale(math.clamp(s,0,1), 1); bar.BackgroundColor3 = Color3.fromRGB(255,110,90):Lerp(Color3.fromRGB(90,220,150), s)
end
plr:GetAttributeChangedSignal("Stamina"):Connect(updateBar)

-- Toasts
local toasts = new("Frame", {Size = UDim2.fromOffset(340,200), AnchorPoint = Vector2.new(0.5,0), Position = UDim2.new(0.5,0,0,70), BackgroundTransparency = 1}, gui)
new("UIListLayout", {HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0,4)}, toasts)
local function toast(text, color)
	local t = new("TextLabel", {Size = UDim2.fromOffset(320,26), BackgroundColor3 = Color3.fromRGB(25,30,40), BackgroundTransparency = 0.3, Text = text, TextColor3 = color or Color3.new(1,1,1),
		Font = Enum.Font.GothamMedium, TextSize = 16}, toasts); corner(t, 6)
	task.delay(2.5, function() TS:Create(t, TweenInfo.new(0.5), {BackgroundTransparency = 1, TextTransparency = 1}):Play(); task.wait(0.5); t:Destroy() end)
end
R.Notify.OnClientEvent:Connect(function(text, color, sfx) toast(text, color); if sfx == "rare" then play(sRare) end end)

-- Shop UI
local shop = new("Frame", {Size = UDim2.fromOffset(520,400), AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0.5,0.5), BackgroundColor3 = Color3.fromRGB(30,35,48), Visible = false}, gui); corner(shop, 12)
new("TextLabel", {Size = UDim2.new(1,0,0,36), BackgroundTransparency = 1, Text = "⛏ Miner's Market", TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 20}, shop)
local close = new("TextButton", {Size = UDim2.fromOffset(30,30), Position = UDim2.new(1,-36,0,4), Text = "X", BackgroundColor3 = Color3.fromRGB(200,70,70), TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold}, shop); corner(close, 6)
close.Activated:Connect(function() shop.Visible = false end)
local list = new("ScrollingFrame", {Size = UDim2.new(1,-20,1,-90), Position = UDim2.fromOffset(10,80), BackgroundTransparency = 1, ScrollBarThickness = 5, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()}, shop)
new("UIListLayout", {Padding = UDim.new(0,6)}, list)
local tab = "Sell"
local function render()
	if not data or not shop.Visible then return end
	for _, c in list:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
	local function row(text, btn, action, arg, canDo)
		local f = new("Frame", {Size = UDim2.new(1,-8,0,42), BackgroundColor3 = Color3.fromRGB(42,48,64)}, list); corner(f, 8)
		new("TextLabel", {Size = UDim2.new(1,-150,1,0), Position = UDim2.fromOffset(10,0), BackgroundTransparency = 1, Text = text, TextColor3 = Color3.new(1,1,1), Font = Enum.Font.Gotham,
			TextSize = 14, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left}, f)
		if btn then
			local b = new("TextButton", {Size = UDim2.fromOffset(130,30), Position = UDim2.new(1,-138,0.5,-15), Text = btn, TextSize = 13, Font = Enum.Font.GothamBold, TextColor3 = Color3.new(1,1,1),
				BackgroundColor3 = canDo and Color3.fromRGB(70,170,110) or Color3.fromRGB(90,90,100)}, f); corner(b, 6)
			b.Activated:Connect(function() local ok, msg = R.Shop:InvokeServer(action, arg); toast(msg, ok and Color3.fromRGB(150,255,170) or Color3.fromRGB(255,130,130)) end)
		end
	end
	if tab == "Sell" then
		local ov, fv, any = 0, 0, false
		for n, c in data.Ores do ov += (oreInfo[n] and oreInfo[n].Value or 0) * c; row(("%s x%d  ($%s each)"):format(n, c, fmt(oreInfo[n].Value))); any = true end
		for n, c in data.Frags do fv += (oreInfo[n] and oreInfo[n].Value or 0) * c * C.FragmentFraction; row(("%s Fragment x%d"):format(n, c)); any = true end
		if not any then row("Your bag is empty — go mine some rocks!") end
		row("Sell all ores", "Sell $"..fmt(ov), "SellOres", nil, ov > 0)
		row(("Sell all fragments (%d%% value)"):format(C.FragmentFraction*100), "Sell $"..fmt(fv), "SellFrags", nil, fv > 0)
	elseif tab == "Pickaxes" then
		for i, p in C.Pickaxes do
			local own = i <= data.Pickaxe
			row(("%s — Dmg %d · Luck x%.1f · Ores/node %.1f"):format(p.Name, p.Power, p.Luck, p.Yield), own and (i == data.Pickaxe and "Equipped" or "Owned") or "$"..fmt(p.Price),
				"BuyPickaxe", nil, i == data.Pickaxe + 1 and data.Coins >= p.Price)
		end
	else
		for key, e in C.Enchants do
			local lvl = data.Ench[key]
			row(("%s (Lv %d/%d)\n%s"):format(e.Display, lvl, e.Max, e.Desc), lvl >= e.Max and "MAX" or "$"..fmt(C.EnchantCost(key, lvl)), "Enchant", key, lvl < e.Max and data.Coins >= C.EnchantCost(key, lvl))
		end
	end
end
local tabs = new("Frame", {Size = UDim2.new(1,-20,0,32), Position = UDim2.fromOffset(10,40), BackgroundTransparency = 1}, shop)
new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0,6)}, tabs)
for _, name in {"Sell","Pickaxes","Enchants"} do
	local b = new("TextButton", {Size = UDim2.fromOffset(110,30), Text = name, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.new(1,1,1), BackgroundColor3 = Color3.fromRGB(60,70,100)}, tabs); corner(b, 6)
	b.Activated:Connect(function() tab = name; render() end)
end
R.OpenShop.OnClientEvent:Connect(function() shop.Visible = true; render() end)

R.Sync.OnClientEvent:Connect(function(d)
	data = d
	coins.Text = "$"..fmt(d.Coins)
	local ores, frags = 0, 0
	for _, n in d.Ores do ores += n end; for _, n in d.Frags do frags += n end
	local p = C.Pickaxes[d.Pickaxe]
	info.Text = ("%s  ·  Ores: %d  ·  Fragments: %d"):format(p.Name, ores, frags)
	render()
end)

-- Swinging: hold click / tap with the pickaxe near a rock
local function nearestNode(root)
	local best, bd
	for _, n in CS:GetTagged("OreNode") do
		if not n:GetAttribute("Broken") then
			local d = (n.Position - root.Position).Magnitude
			if d < n.Size.Magnitude/2 + 12 and (not bd or d < bd) then best, bd = n, d end
		end
	end
	return best
end
local function hookTool(tool)
	local active = false
	tool.Activated:Connect(function()
		active = true
		while active and tool.Parent == plr.Character do
			local root = plr.Character:FindFirstChild("HumanoidRootPart")
			local node = root and nearestNode(root)
			if node and data then
				R.Swing:FireServer(node)
				local anim = Instance.new("StringValue"); anim.Name, anim.Value = "toolanim", "Slash"; anim.Parent = tool -- triggers default swing animation
				play(sSwing); task.delay(0.25, function() play(sHit) end)
			end
			task.wait(C.Cooldown(data and data.Ench.Speed or 0))
		end
	end)
	tool.Deactivated:Connect(function() active = false end)
	tool.Unequipped:Connect(function() active = false end)
end
local function onChar(char) char.ChildAdded:Connect(function(c) if c:IsA("Tool") and c.Name == "Pickaxe" then hookTool(c) end end) end
plr.CharacterAdded:Connect(onChar); if plr.Character then onChar(plr.Character) end

-- Rock-break sound
local function watch(n) n:GetAttributeChangedSignal("Broken"):Connect(function() if n:GetAttribute("Broken") then play(sBreak) end end) end
for _, n in CS:GetTagged("OreNode") do watch(n) end
CS:GetInstanceAddedSignal("OreNode"):Connect(watch)

-- Admin panel (only appears for admins; the server re-checks every request)
local adminBuilt = false
local function buildAdmin()
	local open = new("TextButton", {Size = UDim2.fromOffset(220,30), Position = UDim2.new(0,16,0,134), Text = "🛠 Admin", Font = Enum.Font.GothamBold, TextSize = 15,
		TextColor3 = Color3.new(1,1,1), BackgroundColor3 = Color3.fromRGB(150,60,60)}, gui); corner(open, 8)
	local panel = new("Frame", {Size = UDim2.fromOffset(300,420), Position = UDim2.new(0,16,0,170), BackgroundColor3 = Color3.fromRGB(30,35,48), Visible = false}, gui); corner(panel, 10)
	open.Activated:Connect(function() panel.Visible = not panel.Visible end)
	local box = new("TextBox", {Size = UDim2.new(1,-20,0,32), Position = UDim2.fromOffset(10,10), Text = "1000000", PlaceholderText = "Amount", Font = Enum.Font.Gotham, TextSize = 16,
		TextColor3 = Color3.new(1,1,1), BackgroundColor3 = Color3.fromRGB(50,56,74), ClearTextOnFocus = false}, panel); corner(box, 6)
	local scroll = new("ScrollingFrame", {Size = UDim2.new(1,-20,1,-58), Position = UDim2.fromOffset(10,50), BackgroundTransparency = 1, ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()}, panel)
	new("UIListLayout", {Padding = UDim.new(0,5)}, scroll)
	local function btn(text, cmd, a, b)
		local x = new("TextButton", {Size = UDim2.new(1,-6,0,30), Text = text, Font = Enum.Font.GothamMedium, TextSize = 14, TextColor3 = Color3.new(1,1,1), BackgroundColor3 = Color3.fromRGB(70,110,170)}, scroll); corner(x, 6)
		x.Activated:Connect(function()
			local ok, msg = R.Admin:InvokeServer(cmd, type(a) == "function" and a() or a, type(b) == "function" and b() or b)
			toast(msg or "?", ok and Color3.fromRGB(150,255,170) or Color3.fromRGB(255,130,130))
		end)
	end
	local amt = function() return box.Text end
	btn("Give $ (amount box)", "money", amt)
	btn("+ $1,000,000", "money", "1000000"); btn("+ $1,000,000,000", "money", "1000000000")
	btn("Every ore + amount box", "ore", "all", amt); btn("Every fragment + amount box", "frag", "all", amt)
	btn("Max pickaxe", "pickaxe", "max"); btn("Max all enchants", "enchant", "all"); btn("Unlock all islands", "unlock", "all")
	btn("⭐ MAX OUT EVERYTHING", "maxout")
	for i, isl in C.Islands do btn("Teleport: "..isl.Name, "tp", i) end
	btn("Reset my data", "reset")
end
local function checkAdmin() if plr:GetAttribute("IsAdmin") and not adminBuilt then adminBuilt = true; buildAdmin() end end
plr:GetAttributeChangedSignal("IsAdmin"):Connect(checkAdmin); checkAdmin()
