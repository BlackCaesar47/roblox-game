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
local sRare, sClick = snd(C.Sounds.Rare, 0.6), snd(C.Sounds.Click or "", 0.4)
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
			b.Activated:Connect(function() play(sClick); local ok, msg = R.Shop:InvokeServer(action, arg); toast(msg, ok and Color3.fromRGB(150,255,170) or Color3.fromRGB(255,130,130)) end)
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

-- ===== Mining: one swing per click, effects, sounds =====
local Debris = game:GetService("Debris")
local Fx = R:WaitForChild("Fx")
local fxFolder = Instance.new("Folder"); fxFolder.Name = "MiningFx"; fxFolder.Parent = workspace

local function sfx(id, pos, vol, speed)
	if not id or id == "" then return end
	local a = Instance.new("Attachment"); a.Parent = workspace.Terrain; a.WorldPosition = pos
	local s = Instance.new("Sound"); s.SoundId = id; s.Volume = vol; s.PlaybackSpeed = (speed or 1) * (0.92 + math.random() * 0.16)
	s.RollOffMinDistance, s.RollOffMaxDistance = 8, 140; s.Parent = a; s:Play()
	Debris:AddItem(a, 4)
end

local function crystalColor(node)
	for _, d in node:GetChildren() do if d:IsA("BasePart") and d.Material == Enum.Material.Glass then return d.Color end end
	return node.Color
end

-- Particle burst: rock chips + bright sparks (+ dust for a full break)
local function burst(pos, color, chips, speed, size, dust)
	local holder = Instance.new("Part"); holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.Transparency, holder.Size, holder.Position = 1, Vector3.one * 0.2, pos; holder.Parent = fxFolder
	local c = Instance.new("ParticleEmitter")
	c.Color = ColorSequence.new(color); c.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0)})
	c.Lifetime = NumberRange.new(0.45, 0.9); c.Speed = NumberRange.new(speed * 0.5, speed); c.SpreadAngle = Vector2.new(75, 75)
	c.Acceleration = Vector3.new(0, -80, 0); c.Drag = 1.5; c.Rotation = NumberRange.new(0, 360); c.RotSpeed = NumberRange.new(-400, 400)
	c.LightEmission = 0.2; c.Enabled = false; c.Parent = holder; c:Emit(chips)
	local sp = Instance.new("ParticleEmitter")
	sp.Color = ColorSequence.new(Color3.fromRGB(255, 240, 190), color); sp.LightEmission = 1
	sp.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, size * 0.45), NumberSequenceKeypoint.new(1, 0)})
	sp.Lifetime = NumberRange.new(0.12, 0.3); sp.Speed = NumberRange.new(speed * 0.8, speed * 1.5); sp.SpreadAngle = Vector2.new(90, 90)
	sp.Enabled = false; sp.Parent = holder; sp:Emit(math.ceil(chips * 0.7))
	if dust then
		local d = Instance.new("ParticleEmitter")
		d.Color = ColorSequence.new(Color3.fromRGB(190, 180, 165)); d.Transparency = NumberSequence.new(0.35, 1)
		d.Size = NumberSequence.new(2, 5); d.Lifetime = NumberRange.new(0.8, 1.3); d.Speed = NumberRange.new(3, 8); d.SpreadAngle = Vector2.new(180, 180)
		d.Drag = 3; d.Enabled = false; d.Parent = holder; d:Emit(14)
		local l = Instance.new("PointLight"); l.Color, l.Range, l.Brightness = color, 22, 5; l.Parent = holder
		TS:Create(l, TweenInfo.new(0.5), {Brightness = 0}):Play()
	end
	Debris:AddItem(holder, 2)
end

-- White flash on the rock
local function flash(node)
	local h = Instance.new("Highlight"); h.Adornee = node; h.FillColor = Color3.new(1, 1, 1); h.FillTransparency = 0.35
	h.OutlineTransparency = 1; h.DepthMode = Enum.HighlightDepthMode.Occluded; h.Parent = fxFolder
	TS:Create(h, TweenInfo.new(0.18), {FillTransparency = 1}):Play(); Debris:AddItem(h, 0.25)
end

-- Floating damage number
local function popNumber(pos, text, color)
	local a = Instance.new("Attachment"); a.Parent = workspace.Terrain; a.WorldPosition = pos
	local b = Instance.new("BillboardGui"); b.Size = UDim2.fromOffset(90, 34); b.AlwaysOnTop = true; b.Adornee = a; b.Parent = a
	local t = new("TextLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = text, TextColor3 = color, TextScaled = true,
		Font = Enum.Font.GothamBlack, TextStrokeTransparency = 0.2}, b)
	TS:Create(b, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {StudsOffset = Vector3.new(math.random(-10, 10) / 10, 3, 0)}):Play()
	TS:Create(t, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
	Debris:AddItem(a, 0.8)
end

-- HP bar over a rock, shown for a few seconds after each hit
local bars = {}
local function showBar(node)
	local b = bars[node]
	if not b then
		local gui = Instance.new("BillboardGui"); gui.Size = UDim2.fromOffset(90, 10); gui.StudsOffset = Vector3.new(0, node.Size.Y / 2 + 3, 0)
		gui.AlwaysOnTop = true; gui.Adornee = node; gui.Parent = fxFolder
		local bg = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(20, 22, 30), BackgroundTransparency = 0.2}, gui); corner(bg, 5)
		local fill = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(110, 230, 140)}, bg); corner(fill, 5)
		b = {gui = gui, fill = fill, t = 0}; bars[node] = b
	end
	local frac = math.clamp((node:GetAttribute("HP") or 0) / math.max(node:GetAttribute("MaxHP") or 1, 1), 0, 1)
	TS:Create(b.fill, TweenInfo.new(0.15), {Size = UDim2.fromScale(frac, 1)}):Play()
	b.gui.Enabled = true; b.t = os.clock()
	task.delay(3, function() if bars[node] == b and os.clock() - b.t >= 2.9 then b.gui.Enabled = false end end)
end

-- Little camera shake for the player who swings
local function shake(power)
	local char = plr.Character; local hum = char and char:FindFirstChildOfClass("Humanoid"); if not hum then return end
	hum.CameraOffset = Vector3.new((math.random() - 0.5) * power, (math.random() - 0.5) * power, 0)
	TS:Create(hum, TweenInfo.new(0.12), {CameraOffset = Vector3.zero}):Play()
end

-- Swing animation: raise the arm, chop down, come back up (R6 Right Shoulder)
local baseC0 = setmetatable({}, {__mode = "k"})
local function swingArm(char)
	local torso = char and char:FindFirstChild("Torso")
	local m = torso and torso:FindFirstChild("Right Shoulder"); if not m then return end
	baseC0[m] = baseC0[m] or m.C0
	local base = baseC0[m]
	local up = TS:Create(m, TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {C0 = base * CFrame.Angles(0, 0, 0.95)})
	local down = TS:Create(m, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {C0 = base * CFrame.Angles(0, 0, -0.75)})
	local back = TS:Create(m, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {C0 = base})
	up:Play(); up.Completed:Wait(); down:Play(); down.Completed:Wait(); back:Play()
end

local function hitEffects(node, dmg, mine)
	if not node or not node.Parent then return end
	local col = crystalColor(node)
	local top = node.Position + Vector3.new(0, node.Size.Y * 0.35, 0)
	burst(top, col, 12, 22, 0.35, false)
	flash(node)
	sfx(C.Sounds.Hit, top, 0.8, 0.95)
	sfx(C.Sounds.Click, top, 0.35, 0.55) -- a sharp "tink" on top of the thud
	if dmg then popNumber(top + Vector3.new(0, 1.5, 0), "-" .. dmg, Color3.fromRGB(255, 230, 140)) end
	showBar(node)
	if mine then shake(0.25) end
end

local function breakEffects(node, mine)
	if not node or not node.Parent then return end
	local col = crystalColor(node)
	burst(node.Position + Vector3.new(0, node.Size.Y * 0.3, 0), col, 45, 38, 0.6, true)
	sfx(C.Sounds.Break, node.Position, 1, 1)
	sfx(C.Sounds.Hit, node.Position, 1, 0.6)
	if bars[node] then bars[node].gui.Enabled = false end
	if mine then shake(0.7) end
end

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

local lastSwing, hooked = 0, setmetatable({}, {__mode = "k"})
local function hookTool(tool)
	if hooked[tool] then return end
	hooked[tool] = true
	tool.Activated:Connect(function() -- one click = one swing
		local char = plr.Character
		if tool.Parent ~= char then return end
		local cd = C.Cooldown(data and data.Ench.Speed or 0)
		if os.clock() - lastSwing < cd then return end
		lastSwing = os.clock()
		local root = char:FindFirstChild("HumanoidRootPart")
		local node = root and data and nearestNode(root)
		if node then -- face the rock
			local look = Vector3.new(node.Position.X, root.Position.Y, node.Position.Z)
			if (look - root.Position).Magnitude > 0.5 then root.CFrame = CFrame.lookAt(root.Position, look) end
		end
		sfx(C.Sounds.Swing, root and root.Position or Vector3.zero, 0.45, 1.1)
		task.spawn(swingArm, char)
		-- the hit counts when the pickaxe lands; the server's "hit" message then plays the impact effects
		if node then task.delay(0.22, function() R.Swing:FireServer(node) end) end
	end)
end
local function onChar(char)
	char.ChildAdded:Connect(function(c) if c:IsA("Tool") and c.Name == "Pickaxe" then hookTool(c) end end)
	for _, c in char:GetChildren() do if c:IsA("Tool") and c.Name == "Pickaxe" then hookTool(c) end end
end
plr.CharacterAdded:Connect(onChar); if plr.Character then onChar(plr.Character) end

Fx.OnClientEvent:Connect(function(kind, who, node, dmg)
	local mine = who == plr
	if kind == "hit" then
		if not mine and who and who.Character then task.spawn(swingArm, who.Character) end -- other players see the swing too
		hitEffects(node, dmg, mine)
	elseif kind == "break" then
		breakEffects(node, mine)
	end
end)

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
