-- LocalScript (StarterPlayerScripts.Client.Mining)
-- One click = one swing. Swing animation, rock shake, chips, sparks, flash, damage numbers,
-- HP bar, camera shake, sounds, rock-break burst, meteor impacts and level-up sparkles.
local Players, RS, CS, TS, Debris = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("CollectionService"), game:GetService("TweenService"), game:GetService("Debris")
local plr = Players.LocalPlayer
local U = require(script.Parent:WaitForChild("UIKit"))
local C, R, new, corner = U.C, U.R, U.new, U.corner
local Fx = R:WaitForChild("Fx")
local fxFolder = Instance.new("Folder"); fxFolder.Name = "MiningFx"; fxFolder.Parent = workspace

local function sfx(id, pos, vol, speed)
	if not id or id == "" then return end
	local a = Instance.new("Attachment"); a.Parent = workspace.Terrain; a.WorldPosition = pos
	local s = Instance.new("Sound"); s.SoundId = id; s.Volume = vol; s.PlaybackSpeed = (speed or 1) * (0.92 + math.random() * 0.16)
	s.RollOffMinDistance, s.RollOffMaxDistance = 8, 140; s.Parent = a; s:Play()
	Debris:AddItem(a, 4)
end

-- the mining hit sound, at a slightly different pitch every time (0.98 - 1.02)
local function mineSound(pos, vol)
	local id = C.Sounds.Mine ~= "" and C.Sounds.Mine or C.Sounds.Click
	if not id or id == "" then return end
	local a = Instance.new("Attachment"); a.Parent = workspace.Terrain; a.WorldPosition = pos
	local lo, hi = C.Sounds.MinePitch[1], C.Sounds.MinePitch[2]
	local s = Instance.new("Sound"); s.SoundId = id; s.Volume = vol
	s.PlaybackSpeed = (lo + math.random() * (hi - lo)) * (C.Sounds.Mine ~= "" and 1 or 0.6)
	s.RollOffMinDistance, s.RollOffMaxDistance = 8, 140; s.Parent = a; s:Play()
	Debris:AddItem(a, 5)
end

local function crystalColor(node)
	local o = C.OreInfo[node:GetAttribute("Ore") or ""]
	return o and o.Color or node.Color
end

-- particle burst: rock chips + sparks (+ dust and a light flash for big moments)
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

local function flash(node)
	local h = Instance.new("Highlight"); h.Adornee = node; h.FillColor = Color3.new(1, 1, 1); h.FillTransparency = 0.35
	h.OutlineTransparency = 1; h.DepthMode = Enum.HighlightDepthMode.Occluded; h.Parent = fxFolder
	TS:Create(h, TweenInfo.new(0.18), {FillTransparency = 1}):Play(); Debris:AddItem(h, 0.25)
end

-- the rock wobbles a little when hit (only on your screen, it doesn't really move)
local shaking = setmetatable({}, {__mode = "k"})
local function shakeNode(node)
	if shaking[node] then return end
	shaking[node] = true
	local parts = {node}
	for _, p in node:GetChildren() do if p:IsA("BasePart") then table.insert(parts, p) end end
	local orig = {}
	for i, p in parts do orig[i] = p.CFrame end
	task.spawn(function()
		for k = 1, 4 do
			local amt = 0.18 * (1 - k / 5)
			local off = CFrame.new((math.random() - 0.5) * amt * 2, 0, (math.random() - 0.5) * amt * 2) * CFrame.Angles(0, 0, (math.random() - 0.5) * amt * 0.3)
			for i, p in parts do if p.Parent then p.CFrame = orig[i] * off end end
			task.wait(0.03)
		end
		for i, p in parts do if p.Parent then p.CFrame = orig[i] end end
		shaking[node] = nil
	end)
end

local function popNumber(pos, text, color)
	local a = Instance.new("Attachment"); a.Parent = workspace.Terrain; a.WorldPosition = pos
	local b = Instance.new("BillboardGui"); b.Size = UDim2.fromOffset(90, 34); b.AlwaysOnTop = true; b.Adornee = a; b.Parent = a
	local t = new("TextLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = text, TextColor3 = color, TextScaled = true,
		Font = Enum.Font.GothamBlack, TextStrokeTransparency = 0.2}, b)
	TS:Create(b, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {StudsOffset = Vector3.new(math.random(-10, 10) / 10, 3, 0)}):Play()
	TS:Create(t, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
	Debris:AddItem(a, 0.8)
end

local bars = {}
local function showBar(node)
	local b = bars[node]
	if not b then
		local gui = Instance.new("BillboardGui"); gui.Size = UDim2.fromOffset(110, 26); gui.StudsOffset = Vector3.new(0, node.Size.Y / 2 + 3.5, 0)
		gui.AlwaysOnTop = true; gui.Adornee = node; gui.Parent = fxFolder
		local o = C.OreInfo[node:GetAttribute("Ore") or ""]
		local name = new("TextLabel", {Size = UDim2.new(1, 0, 0, 14), BackgroundTransparency = 1, Text = "", TextColor3 = Color3.new(1, 1, 1),
			Font = Enum.Font.GothamBold, TextSize = 12, TextStrokeTransparency = 0.3}, gui)
		local bg = new("Frame", {Size = UDim2.new(1, 0, 0, 10), Position = UDim2.fromOffset(0, 15), BackgroundColor3 = Color3.fromRGB(20, 22, 30), BackgroundTransparency = 0.2}, gui); corner(bg, 5)
		local fill = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(110, 230, 140)}, bg); corner(fill, 5)
		b = {gui = gui, fill = fill, name = name, t = 0}; bars[node] = b
	end
	local o = C.OreInfo[node:GetAttribute("Ore") or ""]
	b.name.Text = o and (o.Name .. " · " .. o.Rarity) or ""
	b.name.TextColor3 = o and o.RarityColor or Color3.new(1, 1, 1)
	local frac = math.clamp((node:GetAttribute("HP") or 0) / math.max(node:GetAttribute("MaxHP") or 1, 1), 0, 1)
	TS:Create(b.fill, TweenInfo.new(0.15), {Size = UDim2.fromScale(frac, 1)}):Play()
	b.gui.Enabled = true; b.t = os.clock()
	task.delay(3, function() if bars[node] == b and os.clock() - b.t >= 2.9 then b.gui.Enabled = false end end)
end

local function camShake(power)
	local char = plr.Character; local hum = char and char:FindFirstChildOfClass("Humanoid"); if not hum then return end
	hum.CameraOffset = Vector3.new((math.random() - 0.5) * power, (math.random() - 0.5) * power, 0)
	TS:Create(hum, TweenInfo.new(0.12), {CameraOffset = Vector3.zero}):Play()
end

-- swing animation: raise the arm, chop down, come back up (R6 Right Shoulder)
local baseC0 = setmetatable({}, {__mode = "k"})
-- ===== Pickaxe swing: wind-up, a powerful diagonal swing, smooth recovery, with a purple energy slash =====
local fxFolder = Instance.new("Folder"); fxFolder.Name = "SwingFX"; fxFolder.Parent = workspace
local RunService = game:GetService("RunService")
local PURPLE, VIOLET, LAVENDER, WHITEP = Color3.fromRGB(165, 70, 255), Color3.fromRGB(120, 50, 230), Color3.fromRGB(225, 190, 255), Color3.fromRGB(245, 225, 255)
local function seq(a, b) return ColorSequence.new(a, b) end
local function nseq(...) local k = {...}; local pts = {}; for i2 = 1, #k, 2 do table.insert(pts, NumberSequenceKeypoint.new(k[i2], k[i2 + 1])) end; return NumberSequence.new(pts) end
-- the trail rig lives on the pickaxe handle (made once per pickaxe, on this screen only)
local function swingRig(tool)
	local h = tool and tool:FindFirstChild("Handle"); if not h then return end
	local rig = h:FindFirstChild("SlashRig")
	if rig then return rig end
	rig = Instance.new("Folder"); rig.Name = "SlashRig"; rig.Parent = h
	local top = h.Size.Y / 2
	local function att(y) local a = Instance.new("Attachment"); a.Position = Vector3.new(0, y, 0); a.Parent = h; return a end
	local function trail(a0, a1, col, t0, life, w0, w1)
		local t = Instance.new("Trail"); t.Attachment0, t.Attachment1 = a0, a1
		t.Color, t.Transparency, t.Lifetime, t.LightEmission, t.LightInfluence = col, t0, life, 1, 0
		t.WidthScale = nseq(0, w0, 1, w1); t.FaceCamera = false; t.MinLength = 0.05; t.Enabled = false; t.Parent = rig
		return t
	end
	local tip = att(top + 0.15)
	-- 1 main bright slash, 2 wider see-through violet, 3 thin glowing lavender streak
	trail(att(top * 0.15), att(top + 0.2), seq(PURPLE, VIOLET), nseq(0, 0.05, 0.6, 0.35, 1, 1), 0.3, 1, 0.4)
	trail(att(-top * 0.35), att(top + 0.55), seq(VIOLET, Color3.fromRGB(80, 30, 170)), nseq(0, 0.55, 1, 1), 0.34, 1, 0.6)
	trail(att(top - 0.1), att(top + 0.12), seq(WHITEP, LAVENDER), nseq(0, 0, 0.5, 0.3, 1, 1), 0.26, 1, 0.2)
	-- 4 purple sparks trailing behind
	local sp = Instance.new("ParticleEmitter"); sp.Rate, sp.Lifetime, sp.Speed, sp.SpreadAngle = 0, NumberRange.new(0.2, 0.4), NumberRange.new(2, 6), Vector2.new(180, 180)
	sp.Color, sp.LightEmission, sp.Size, sp.Transparency = seq(LAVENDER, PURPLE), 1, nseq(0, 0.22, 1, 0), nseq(0, 0, 1, 1); sp.Name = "Sparks"; sp.Parent = tip
	rig:SetAttribute("Tip", true)
	local tipRef = Instance.new("ObjectValue"); tipRef.Name = "TipRef"; tipRef.Value = tip; tipRef.Parent = rig
	return rig
end
local function setSlash(rig, on)
	if not rig then return end
	for _, t in rig:GetChildren() do if t:IsA("Trail") then t.Enabled = on end end
	local tip = rig:FindFirstChild("TipRef") and rig.TipRef.Value
	local sp = tip and tip:FindFirstChild("Sparks"); if sp then sp.Rate = on and 70 or 0 end
end
-- small flickering lightning bolts that run along the slash (inside the trail)
local function bolt(points)
	for k = 1, #points - 1 do
		local a, b = points[k], points[k + 1]
		local len = (b - a).Magnitude; if len < 0.05 then continue end
		local p = Instance.new("Part"); p.Anchored, p.CanCollide, p.CanQuery, p.CastShadow = true, false, false, false
		p.Material = Enum.Material.Neon; p.Color = math.random() < 0.3 and WHITEP or PURPLE
		p.Size = Vector3.new(math.random(8, 18) / 100, math.random(8, 18) / 100, len); p.CFrame = CFrame.lookAt((a + b) / 2, b); p.Parent = fxFolder
		Debris:AddItem(p, math.random(5, 11) / 100)
	end
end
local function lightningAlong(samples)
	if #samples < 2 then return end
	local pts = {}
	local n = #samples
	for k = math.max(1, n - 4), n do
		local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.9
		table.insert(pts, samples[k] + jitter)
	end
	bolt(pts)
end
local swinging = {}
local function swingArm(char)
	local torso = char and char:FindFirstChild("Torso")
	local m = torso and torso:FindFirstChild("Right Shoulder")
	if not m then local ua = char and char:FindFirstChild("RightUpperArm"); m = ua and ua:FindFirstChild("RightShoulder") end -- R15
	if not m then return end
	if swinging[m] then return end -- one swing at a time; the next click starts a fresh one
	swinging[m] = true
	baseC0[m] = baseC0[m] or m.C0
	local base = baseC0[m]
	local tool = char:FindFirstChildOfClass("Tool")
	local rig = tool and tool.Name == "Pickaxe" and swingRig(tool)
	local tip = rig and rig:FindFirstChild("TipRef") and rig.TipRef.Value
	-- 1 wind-up (0.12s): pull the pickaxe up and back over the shoulder
	local wind = TS:Create(m, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {C0 = base * CFrame.Angles(-0.35, 0.15, 1.35)})
	wind:Play(); wind.Completed:Wait()
	-- 2 main swing (0.20s): a heavy diagonal arc down and across
	setSlash(rig, true)
	local swing = TS:Create(m, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.In), {C0 = base * CFrame.Angles(0.45, -0.2, -0.85)})
	swing:Play()
	local samples, t0 = {}, os.clock()
	while os.clock() - t0 < 0.2 do
		if tip and tip.Parent then
			table.insert(samples, tip.WorldPosition)
			if #samples >= 2 and math.random() < 0.7 then lightningAlong(samples) end
		end
		RunService.RenderStepped:Wait()
	end
	-- 3 recovery: trail fades (0.3s) while the arm eases back to idle
	setSlash(rig, false)
	local back = TS:Create(m, TweenInfo.new(0.22, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {C0 = base})
	back:Play(); back.Completed:Wait()
	swinging[m] = nil
end
-- purple energy burst where the pickaxe hits
local function purpleImpact(pos)
	local ball = Instance.new("Part"); ball.Shape = Enum.PartType.Ball; ball.Anchored, ball.CanCollide, ball.CanQuery, ball.CastShadow = true, false, false, false
	ball.Material = Enum.Material.Neon; ball.Color = PURPLE; ball.Size = Vector3.new(1, 1, 1); ball.CFrame = CFrame.new(pos); ball.Transparency = 0.1; ball.Parent = fxFolder
	TS:Create(ball, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = Vector3.new(6, 6, 6), Transparency = 1}):Play()
	local l = Instance.new("PointLight"); l.Color, l.Range, l.Brightness = PURPLE, 14, 3; l.Parent = ball
	local a = Instance.new("Attachment"); a.Parent = ball
	local e = Instance.new("ParticleEmitter"); e.Rate, e.Lifetime, e.Speed, e.SpreadAngle = 0, NumberRange.new(0.25, 0.5), NumberRange.new(10, 20), Vector2.new(180, 180)
	e.Color, e.LightEmission, e.Size, e.Transparency, e.Drag = seq(LAVENDER, PURPLE), 1, nseq(0, 0.35, 1, 0), nseq(0, 0, 1, 1), 4; e.Parent = a
	e:Emit(18)
	for _ = 1, 3 do -- a few sparks of lightning from the hit
		local dir = Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5).Unit
		bolt({pos, pos + dir * 1.2 + Vector3.new(0, 0.3, 0), pos + dir * 2.4})
	end
	Debris:AddItem(ball, 0.6)
end

local function hitEffects(node, dmg, mine)
	if not node or not node.Parent then return end
	local col = crystalColor(node)
	local top = node.Position + Vector3.new(0, node.Size.Y * 0.35, 0)
	burst(top, col, 12, 22, 0.35, false)
	purpleImpact(node.Position + Vector3.new(0, node.Size.Y * 0.2, 0))
	flash(node); shakeNode(node)
	if not mine then mineSound(top, 0.8) end -- your own clicks already played it
	if dmg then popNumber(top + Vector3.new(0, 1.5, 0), "-" .. dmg, Color3.fromRGB(255, 230, 140)) end
	showBar(node)
	if mine then camShake(0.25) end
end

local function breakEffects(node, mine)
	if not node or not node.Parent then return end
	local col = crystalColor(node)
	burst(node.Position + Vector3.new(0, node.Size.Y * 0.3, 0), col, 45, 38, 0.6, true)
	sfx(C.Sounds.Break, node.Position, 1, 1) -- Nihal's ore-break sound
	if bars[node] then bars[node].gui.Enabled = false end
	if mine then camShake(0.7) end
end

local function levelEffects(who)
	local char = who and who.Character
	local root = char and char:FindFirstChild("HumanoidRootPart"); if not root then return end
	local a = Instance.new("Attachment"); a.Parent = root
	local e = Instance.new("ParticleEmitter"); e.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), Color3.fromRGB(255, 255, 255)); e.LightEmission = 1
	e.Size = NumberSequence.new(0.5, 0); e.Lifetime = NumberRange.new(0.8, 1.4); e.Speed = NumberRange.new(6, 14); e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 8, 0); e.Enabled = false; e.Parent = a; e:Emit(60)
	Debris:AddItem(a, 2)
end

local function nearestNode(root)
	local best, bd
	for _, n in CS:GetTagged("OreNode") do
		if not n:GetAttribute("Broken") then
			local d = (n.Position - root.Position).Magnitude
			if d < n.Size.Magnitude / 2 + 12 and (not bd or d < bd) then best, bd = n, d end
		end
	end
	return best
end

-- ===== MINE buttons (like Fisch's "shake"): click a rock, then click the MINE button that pops up around the screen =====
local lastSwing, hooked = 0, setmetatable({}, {__mode = "k"})
local session = nil -- {node, tool, outline}
local mineGui = new("ScreenGui", {Name = "MineButtons", ResetOnSpawn = false, IgnoreGuiInset = true}, plr:WaitForChild("PlayerGui"))
local mineBtn = new("TextButton", {Size = UDim2.fromOffset(96, 96), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false,
	BackgroundColor3 = U.Theme.Accent, Text = "MINE", TextColor3 = U.Theme.OnAccent, Font = Enum.Font.GothamBlack, TextSize = 22, AutoButtonColor = false}, mineGui)
corner(mineBtn, 48)
new("UIStroke", {Color = Color3.new(1, 1, 1), Thickness = 3, Transparency = 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, mineBtn)
local mineScale = new("UIScale", {Scale = 1}, mineBtn)
local hint = new("TextLabel", {Size = UDim2.fromOffset(300, 24), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120), BackgroundTransparency = 1, Visible = false,
	Text = "Click MINE!", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 18, TextStrokeTransparency = 0.4}, mineGui)

local function endSession()
	if session and session.outline then session.outline:Destroy() end
	session = nil
	mineBtn.Visible = false; hint.Visible = false
end
local function showButton()
	if not session then return end
	-- a new random spot in the middle area of the screen
	mineBtn.Position = UDim2.fromScale(0.3 + math.random() * 0.4, 0.3 + math.random() * 0.35)
	mineScale.Scale = 0.2
	mineBtn.Visible = true
	TS:Create(mineScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
end
local function startSession(node, tool)
	endSession()
	local outline = Instance.new("Highlight"); outline.Adornee = node; outline.FillTransparency = 1; outline.OutlineColor = U.Theme.Accent; outline.Parent = fxFolder
	session = {node = node, tool = tool, outline = outline}
	hint.Visible = true
	showButton()
end

mineBtn.Activated:Connect(function()
	local s = session; if not s then return end
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local node = s.node
	if not root or not node.Parent or node:GetAttribute("Broken") or s.tool.Parent ~= char then endSession() return end
	if (node.Position - root.Position).Magnitude > node.Size.Magnitude / 2 + 14 then endSession(); U.toast("Too far from the rock", U.Theme.Bad) return end
	local d = U.Data
	local cd = C.Cooldown(d and d.Ench.Speed or 0)
	if os.clock() - lastSwing < cd then return end
	lastSwing = os.clock()
	hint.Visible = false
	-- press animation, then hide until the swing cooldown is over
	TS:Create(mineScale, TweenInfo.new(0.08), {Scale = 0.8}):Play()
	task.delay(0.08, function() mineBtn.Visible = false end)
	local look = Vector3.new(node.Position.X, root.Position.Y, node.Position.Z)
	if (look - root.Position).Magnitude > 0.5 then root.CFrame = CFrame.lookAt(root.Position, look) end
	mineSound(root.Position, 0.6) -- every click plays the mining sound
	task.spawn(swingArm, char)
	task.delay(0.3, function() R.Swing:FireServer(node) end) -- counts when the pickaxe lands (after wind-up + swing)
	task.delay(math.max(cd, 0.3), function() if session == s then showButton() end end)
end)

local function hookTool(tool)
	if hooked[tool] then return end
	hooked[tool] = true
	tool.Activated:Connect(function() -- clicking a rock starts mining it
		local char = plr.Character
		if tool.Parent ~= char then return end
		local root = char:FindFirstChild("HumanoidRootPart"); if not root then return end
		local node = nearestNode(root)
		if not node then
			if os.clock() - lastSwing > 0.4 then lastSwing = os.clock(); task.spawn(swingArm, char) end -- swing at the air
			return
		end
		if not session or session.node ~= node then startSession(node, tool) end
	end)
	tool.Unequipped:Connect(function() if session and session.tool == tool then endSession() end end)
end
local function onChar(char)
	endSession()
	char.ChildAdded:Connect(function(c) if c:IsA("Tool") and c.Name == "Pickaxe" then hookTool(c) end end)
	for _, c in char:GetChildren() do if c:IsA("Tool") and c.Name == "Pickaxe" then hookTool(c) end end
end
plr.CharacterAdded:Connect(onChar); if plr.Character then onChar(plr.Character) end
-- stop when you walk away or the rock is gone
task.spawn(function()
	while true do
		task.wait(0.3)
		local s = session
		if s then
			local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if not root or not s.node.Parent or s.node:GetAttribute("Broken") or (s.node.Position - root.Position).Magnitude > s.node.Size.Magnitude / 2 + 16 then endSession() end
		end
	end
end)

Fx.OnClientEvent:Connect(function(kind, who, node, dmg)
	local mine = who == plr
	if kind == "hit" then
		if not mine and who and who.Character then task.spawn(swingArm, who.Character) end
		hitEffects(node, dmg, mine)
	elseif kind == "break" then
		breakEffects(node, mine)
		if session and session.node == node then endSession() end
	elseif kind == "impact" then -- meteor landing
		if node then
			burst(node.Position, Color3.fromRGB(255, 140, 50), 70, 60, 0.9, true)
			sfx(C.Sounds.Break, node.Position, 1, 0.5)
			local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - node.Position).Magnitude < 200 then camShake(1.2) end
		end
	elseif kind == "levelup" then
		levelEffects(who)
	end
end)
