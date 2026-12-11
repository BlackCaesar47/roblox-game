-- LocalScript (StarterPlayerScripts.Client.HUD)
-- Bottom-left: weather icon, money, in-game time. Bottom-middle: level + stamina bars.
-- Left side: Inventory / Pickaxes / Collection buttons. Top: toasts, event banner. Music.
local Players, Lighting, RS, TS, SoundService = game:GetService("Players"), game:GetService("Lighting"), game:GetService("ReplicatedStorage"), game:GetService("TweenService"), game:GetService("SoundService")
local UIS = game:GetService("UserInputService")
local plr = Players.LocalPlayer
local U = require(script.Parent:WaitForChild("UIKit"))
local C, R, Th, new, corner = U.C, U.R, U.Theme, U.new, U.corner
local gui = U.Gui

-- ===== Bottom-left info card =====
local card = new("Frame", {Size = UDim2.fromOffset(250, 96), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -16), BackgroundColor3 = Th.Bg, BackgroundTransparency = 0.2}, gui)
corner(card, 12); U.stroke(card)
local icon = new("TextLabel", {Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(10, 16), BackgroundTransparency = 1, Text = "☀️", TextScaled = true, Font = Enum.Font.GothamBold}, card)
local money = new("TextLabel", {Size = UDim2.new(1, -86, 0, 34), Position = UDim2.fromOffset(80, 10), BackgroundTransparency = 1, Text = "$0", TextColor3 = Th.Gold,
	Font = Enum.Font.GothamBlack, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Left}, card)
local clock = new("TextLabel", {Size = UDim2.new(1, -86, 0, 22), Position = UDim2.fromOffset(80, 44), BackgroundTransparency = 1, Text = "9:00 AM", TextColor3 = Th.Text,
	Font = Enum.Font.GothamBold, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left}, card)
local wname = new("TextLabel", {Size = UDim2.new(1, -86, 0, 18), Position = UDim2.fromOffset(80, 68), BackgroundTransparency = 1, Text = "Clear", TextColor3 = Th.Dim,
	Font = Enum.Font.Gotham, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left}, card)

local function updateClock()
	local t = Lighting.ClockTime
	local h, m = math.floor(t), math.floor((t % 1) * 60)
	local ampm = h >= 12 and "PM" or "AM"
	local h12 = h % 12; if h12 == 0 then h12 = 12 end
	clock.Text = ("%d:%02d %s"):format(h12, m, ampm)
	local id = RS:GetAttribute("Weather") or "Clear"
	local w = C.Weather[id] or C.Weather.Clear
	local night = t < 6 or t >= 18.5
	icon.Text = (id == "Clear" and night) and w.NightIcon or w.Icon
	local left = (RS:GetAttribute("WeatherEnds") or 0) - os.time()
	wname.Text = w.Name .. (id ~= "Clear" and w.Mutation and (" · ores can be worth " .. C.Mutations[w.Mutation].Mult .. "x") or "") .. (night and " · Night" or "")
	wname.TextColor3 = id == "Clear" and Th.Dim or C.Mutations[w.Mutation].Color
	if id ~= "Clear" and left > 0 then wname.Text ..= (" · %d:%02d"):format(left // 60, left % 60) end
end
task.spawn(function() while true do updateClock(); task.wait(0.5) end end)

-- ===== Level + stamina bars (bottom middle) =====
local bars = new("Frame", {Size = UDim2.fromOffset(360, 56), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), BackgroundTransparency = 1}, gui)
local function bar(y, h, color, title)
	local bg = new("Frame", {Size = UDim2.new(1, 0, 0, h), Position = UDim2.fromOffset(0, y), BackgroundColor3 = Th.Bg, BackgroundTransparency = 0.15}, bars); corner(bg, h // 2)
	local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = color}, bg); corner(fill, h // 2)
	local txt = new("TextLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = title, TextColor3 = Th.Text, Font = Enum.Font.GothamBold, TextSize = 12, TextStrokeTransparency = 0.5, ZIndex = 2}, bg)
	return fill, txt
end
local lvlFill, lvlText = bar(0, 20, Color3.fromRGB(255, 200, 80), "Level 1")
local stFill, stText = bar(28, 16, Color3.fromRGB(90, 220, 150), "STAMINA")
local function updateStamina()
	local s = (plr:GetAttribute("Stamina") or 100) / (plr:GetAttribute("MaxStamina") or 100)
	stFill.Size = UDim2.fromScale(math.clamp(s, 0, 1), 1)
	stFill.BackgroundColor3 = Color3.fromRGB(255, 110, 90):Lerp(Color3.fromRGB(90, 220, 150), s)
end
plr:GetAttributeChangedSignal("Stamina"):Connect(updateStamina); updateStamina()

local function onData(d)
	money.Text = "$" .. C.Fmt(d.Coins)
	local need = C.XPNeeded(d.Level)
	TS:Create(lvlFill, TweenInfo.new(0.3), {Size = UDim2.fromScale(math.clamp(d.XP / need, 0, 1), 1)}):Play()
	lvlText.Text = ("Level %d  ·  %s / %s XP"):format(d.Level, C.Short(d.XP), C.Short(need))
end
U.DataChanged.Event:Connect(onData)
if U.Data then onData(U.Data) end

-- ===== Left menu buttons =====
local side = new("Frame", {Size = UDim2.fromOffset(64, 230), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), BackgroundTransparency = 1}, gui)
new("UIListLayout", {Padding = UDim.new(0, 8)}, side)
local function sideButton(emoji, label, key, menu)
	local b = new("TextButton", {Size = UDim2.fromOffset(64, 64), BackgroundColor3 = Th.Bg, BackgroundTransparency = 0.15, Text = "", AutoButtonColor = true}, side)
	corner(b, 12); U.stroke(b)
	new("TextLabel", {Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 4), BackgroundTransparency = 1, Text = emoji, TextScaled = true, Font = Enum.Font.GothamBold}, b)
	new("TextLabel", {Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 42), BackgroundTransparency = 1, Text = label .. " [" .. key .. "]", TextColor3 = Th.Dim, Font = Enum.Font.GothamBold, TextSize = 10}, b)
	b.Activated:Connect(function() U.click(); U.open(menu) end)
	return b
end
sideButton("🎒", "Bag", "G", "Inventory")
sideButton("⛏", "Picks", "P", "Pickaxes")
sideButton("📖", "Book", "B", "Collection")
UIS.InputBegan:Connect(function(input, typing)
	if typing then return end
	if input.KeyCode == Enum.KeyCode.G then U.open("Inventory")
	elseif input.KeyCode == Enum.KeyCode.P then U.open("Pickaxes")
	elseif input.KeyCode == Enum.KeyCode.B then U.open("Collection") end
end)

-- ===== Toasts from the server =====
R:WaitForChild("Notify").OnClientEvent:Connect(function(text, color, sfx)
	U.toast(text, color)
	if sfx == "rare" then U.sound(C.Sounds.Rare, 0.6) elseif sfx == "levelup" then U.sound(C.Sounds.LevelUp, 0.8) end
end)

-- ===== Event banner (top) =====
local banner = new("TextLabel", {Size = UDim2.fromOffset(640, 54), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -70), BackgroundColor3 = Th.Bg,
	BackgroundTransparency = 0.1, Text = "", TextColor3 = Th.Gold, Font = Enum.Font.GothamBlack, TextSize = 18, TextWrapped = true}, gui)
corner(banner, 12); U.stroke(banner, Th.Gold, 0.5); U.pad(banner, 8)
R:WaitForChild("Banner").OnClientEvent:Connect(function(text, color, seconds)
	banner.Text = text; banner.TextColor3 = color or Th.Gold
	TS:Create(banner, TweenInfo.new(0.4, Enum.EasingStyle.Back), {Position = UDim2.new(0.5, 0, 0, 14)}):Play()
	U.sound(C.Sounds.Rare, 0.5)
	task.delay(seconds or 6, function() TS:Create(banner, TweenInfo.new(0.4), {Position = UDim2.new(0.5, 0, 0, -70)}):Play() end)
end)
-- small live event timer under the money card
local evLabel = new("TextLabel", {Size = UDim2.fromOffset(250, 24), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -118), BackgroundColor3 = Th.Bg,
	BackgroundTransparency = 0.2, Text = "", TextColor3 = Th.Gold, Font = Enum.Font.GothamBold, TextSize = 13, Visible = false}, gui)
corner(evLabel, 8)
task.spawn(function()
	while true do
		local ev, ends = RS:GetAttribute("Event"), RS:GetAttribute("EventEnds")
		if ev and ends then
			local left = math.max(0, ends - os.time())
			evLabel.Text = ("%s · %d:%02d"):format(ev, left // 60, left % 60); evLabel.Visible = true
		else evLabel.Visible = false end
		task.wait(1)
	end
end)

-- ===== Music (add IDs in MiningConfig > Sounds > Music) =====
task.spawn(function()
	local list = C.Sounds.Music; if #list == 0 then return end
	local s, i = new("Sound", {Volume = 0.3}, SoundService), math.random(#list)
	while true do s.SoundId = list[i]; s:Play(); s.Ended:Wait(); i = i % #list + 1 end
end)

-- ===== Island arrival title (each island has its own font and size) =====
local arrive = new("TextLabel", {Size = UDim2.fromOffset(700, 90), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.16), BackgroundTransparency = 1,
	Text = "", TextColor3 = Th.Text, TextScaled = true, TextStrokeTransparency = 0.4, TextTransparency = 1, TextStrokeColor3 = Color3.new(0, 0, 0)}, gui)
local tagline = new("TextLabel", {Size = UDim2.fromOffset(700, 30), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.16), BackgroundTransparency = 1,
	Text = "", TextColor3 = Th.Text, TextScaled = true, TextStrokeTransparency = 0.5, TextTransparency = 1}, gui)
local currentIsland
-- ===== Island music: each island has its own soft looping track (IDs in MiningConfig > Sounds > IslandMusic) =====
-- ===== Island look: a light colour touch per island (Frostpeak less washed out, Void Reef less dark, Coral brighter) =====
local tone = Instance.new("ColorCorrectionEffect"); tone.Name = "IslandTone"; tone.Parent = game:GetService("Lighting")
local tones = { -- {brightness, contrast, saturation}
	{0, 0.04, 0.06}, {0.02, 0.05, 0.16}, {-0.03, 0.16, 0.12}, {0, 0.06, 0.06}, {0.09, 0.06, 0.04}, {0.03, 0.05, 0.1},
}
local function setIslandTone(i)
	local t = i and tones[i] or {0, 0, 0}
	TS:Create(tone, TweenInfo.new(2.5), {Brightness = t[1], Contrast = t[2], Saturation = t[3]}):Play()
end
local tracks, playing = {}, nil
local function setIslandMusic(i)
	if i == playing then return end
	if playing and tracks[playing] then
		local old = tracks[playing]
		TS:Create(old, TweenInfo.new(2), {Volume = 0}):Play()
		task.delay(2.1, function() if old.Volume < 0.01 then old:Pause() end end)
	end
	playing = i
	local id = i and C.Sounds.IslandMusic and C.Sounds.IslandMusic[i]
	if id and id ~= "" then
		local snd = tracks[i]
		if not snd then
			snd = new("Sound", {SoundId = id, Looped = true, Volume = 0, Name = "IslandMusic" .. i}, SoundService); tracks[i] = snd
			-- tell us if Roblox refuses to load this track (wrong ID, not approved yet, or no permission for this game)
			task.spawn(function()
				local name = C.Islands[i].Name
				game:GetService("ContentProvider"):PreloadAsync({snd}, function(_, status)
					if status ~= Enum.AssetFetchStatus.Success then
						warn("Island music for " .. name .. " did not load: " .. id .. " (" .. tostring(status) .. ")")
						U.toast("🎵 Music for " .. name .. " didn't load (ID " .. id:gsub("rbxassetid://", "") .. ")", Th.Bad)
					end
				end)
			end)
		end
		if not snd.IsPlaying then snd:Resume() end
		if not snd.IsPlaying then snd:Play() end
		TS:Create(snd, TweenInfo.new(2), {Volume = C.Sounds.IslandMusicVolume or 0.35}):Play()
	end
end
task.spawn(function()
	while true do
		task.wait(1)
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local here
			for i, isl in C.Islands do
				local flat = Vector3.new(root.Position.X - isl.Pos.X, 0, root.Position.Z - isl.Pos.Z)
				if flat.Magnitude < isl.Radius * 1.15 then here = i end
			end
			if here and here ~= currentIsland then
				local isl = C.Islands[here]
				local look = isl.Look
				arrive.Font, tagline.Font = look.Font, look.Font
				arrive.Size = UDim2.fromOffset(700, 90 * look.FontScale)
				tagline.Position = UDim2.new(0.5, 0, 0.16, 90 * look.FontScale + 4)
				arrive.Text, tagline.Text = isl.Name, isl.Tagline
				arrive.TextColor3 = isl.Crystal:Lerp(Color3.new(1, 1, 1), 0.45)
				for _, l in {arrive, tagline} do
					TS:Create(l, TweenInfo.new(0.6), {TextTransparency = 0, TextStrokeTransparency = 0.4}):Play()
				end
				task.delay(3.5, function()
					for _, l in {arrive, tagline} do TS:Create(l, TweenInfo.new(1), {TextTransparency = 1, TextStrokeTransparency = 1}):Play() end
				end)
			end
			currentIsland = here or currentIsland
			setIslandMusic(here)
			setIslandTone(here)
		end
	end
end)

-- ===== Island names floating in the sky (seen from the sea once you leave an island) =====
local nameFolder = Instance.new("Folder"); nameFolder.Name = "IslandNames"; nameFolder.Parent = workspace
local skyNames = {}
for i, isl in C.Islands do
	local anchor = Instance.new("Part")
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.Transparency = true, false, false, false, 1
	anchor.Size = Vector3.one; anchor.Position = isl.Pos + Vector3.new(0, 150 + isl.Radius * 0.15, 0); anchor.Parent = nameFolder
	local look = isl.Look
	local bb = new("BillboardGui", {Size = UDim2.new(isl.Radius * 0.9 * look.FontScale, 0, isl.Radius * 0.24 * look.FontScale, 0), LightInfluence = 0,
		MaxDistance = 9000, AlwaysOnTop = false, Enabled = false}, anchor)
	new("TextLabel", {Size = UDim2.fromScale(1, 0.72), BackgroundTransparency = 1, Text = isl.Name, Font = look.Font, TextScaled = true,
		TextColor3 = isl.Crystal:Lerp(Color3.new(1, 1, 1), 0.45), TextStrokeTransparency = 0.3}, bb)
	new("TextLabel", {Size = UDim2.fromScale(1, 0.26), Position = UDim2.fromScale(0, 0.74), BackgroundTransparency = 1, Text = isl.Tagline, Font = look.Font, TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.5}, bb)
	skyNames[i] = bb
end
task.spawn(function()
	while true do
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		for i, isl in C.Islands do
			local show = true
			if root then
				local flat = Vector3.new(root.Position.X - isl.Pos.X, 0, root.Position.Z - isl.Pos.Z)
				show = flat.Magnitude > isl.Radius * 1.1 -- hide the name while you are standing on that island
			end
			skyNames[i].Enabled = show
		end
		task.wait(0.5)
	end
end)

-- ===== RGB glow: the Mythical pickaxe and Glowing ores cycle through the rainbow =====
local CS, RunService = game:GetService("CollectionService"), game:GetService("RunService")
RunService.RenderStepped:Connect(function()
	local c = Color3.fromHSV((os.clock() * 0.25) % 1, 0.8, 1)
	for _, p in CS:GetTagged("RGB") do if p:IsA("BasePart") then p.Color = c end end
	for _, p in CS:GetTagged("RGBLight") do local l = p:FindFirstChildOfClass("PointLight"); if l then l.Color = c end end
end)
