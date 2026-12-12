-- LocalScript (StarterPlayerScripts.Client.Hotbar)
-- Our own toolbar (replaces Roblox's): 3D pictures of the pickaxe, ores and fragments.
-- Left click or 1-9 / 0 = hold it. RIGHT CLICK an ore = favorite it (favorites are never sold by Sell All).
local Players, RS, StarterGui, UIS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("StarterGui"), game:GetService("UserInputService")
local plr = Players.LocalPlayer
local U = require(script.Parent:WaitForChild("UIKit"))
local Models = require(RS:WaitForChild("Shared"):WaitForChild("Models"))
local C, R, Th, new, corner = U.C, U.R, U.Theme, U.new, U.corner
local Act = R:WaitForChild("Act")

-- hide Roblox's own toolbar (retry: it can fail if called too early)
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) end) then break end
		task.wait(0.5)
	end
end)

local SLOT, GAP = 66, 6
local bar = new("ScrollingFrame", {Size = UDim2.fromOffset(SLOT + 8, SLOT + 12), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -88),
	BackgroundColor3 = Th.Bg, BackgroundTransparency = 0.35, ScrollBarThickness = 4, ScrollingDirection = Enum.ScrollingDirection.X,
	AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), BorderSizePixel = 0}, U.Gui)
corner(bar, 12); U.pad(bar, 4)
new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center}, bar)
local hint = new("TextLabel", {Size = UDim2.fromOffset(420, 16), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -88 - SLOT - 16), BackgroundTransparency = 1,
	Text = "Right-click an ore to ⭐ favorite it (favorites are never sold)", TextColor3 = Th.Dim, Font = Enum.Font.GothamBold, TextSize = 12, TextStrokeTransparency = 0.6}, U.Gui)

local slots = {}   -- tool -> {btn, count, star, stroke, key}
local order = {}   -- tools in slot order

local function hum() local c = plr.Character; return c and c:FindFirstChildOfClass("Humanoid") end
local function rarityOf(key)
	local _, name = C.ParseKey(key); local o = C.OreInfo[name]
	return o and C.RarityIndex[o.Rarity] or 0
end
local function sortTools(a, b)
	local ka, kb = a:GetAttribute("ItemKey"), b:GetAttribute("ItemKey")
	if not ka and not kb then return a.Name < b.Name end
	if not ka then return true end -- pickaxe first
	if not kb then return false end
	local ta, tb = C.ParseKey(ka), C.ParseKey(kb)
	if ta ~= tb then return ta == "ore" end
	local ra, rb = rarityOf(ka), rarityOf(kb)
	if ra ~= rb then return ra > rb end
	return C.ItemValue(ka) > C.ItemValue(kb)
end

local function toggle(tool)
	local h = hum(); if not h then return end
	U.click()
	if tool.Parent == plr.Character then h:UnequipTools() else h:EquipTool(tool) end
end

local function makeSlot(tool)
	local key = tool:GetAttribute("ItemKey")
	local btn = new("TextButton", {Size = UDim2.fromOffset(SLOT, SLOT), BackgroundColor3 = Th.Card, Text = "", AutoButtonColor = true}, bar)
	corner(btn, 10)
	local stroke = U.stroke(btn, Th.Dim, 0.6)
	local pic = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1}, btn)
	if key then
		local kind, name, mut = C.ParseKey(key)
		U.viewport(pic, Models.Ore(name, kind, mut), false)
		local o = C.OreInfo[name]
		if o then stroke.Color = o.RarityColor; stroke.Transparency = 0.3 end
	else
		local d = U.Data
		U.viewport(pic, Models.Pickaxe(C.Pickaxes[d and d.Pickaxe or 1]), false)
	end
	local num = new("TextLabel", {Size = UDim2.fromOffset(18, 16), Position = UDim2.fromOffset(3, 2), BackgroundTransparency = 1, Text = "", TextColor3 = Th.Text,
		Font = Enum.Font.GothamBlack, TextSize = 12, TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Left}, btn)
	local count = new("TextLabel", {Size = UDim2.new(1, -4, 0, 16), Position = UDim2.new(0, 0, 1, -17), BackgroundTransparency = 1, Text = "", TextColor3 = Th.Text,
		Font = Enum.Font.GothamBlack, TextSize = 13, TextStrokeTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Right}, btn)
	local kg = new("TextLabel", {Size = UDim2.new(1, -4, 0, 13), Position = UDim2.new(0, 3, 1, -30), BackgroundTransparency = 1, Text = "", TextColor3 = Color3.fromRGB(190, 220, 255),
		Font = Enum.Font.GothamBold, TextSize = 10, TextStrokeTransparency = 0.3, TextXAlignment = Enum.TextXAlignment.Left}, btn) -- weight of the stack
	local star = new("TextLabel", {Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -19, 0, 1), BackgroundTransparency = 1, Text = "★", TextColor3 = Th.Gold,
		Font = Enum.Font.GothamBlack, TextSize = 16, TextStrokeTransparency = 0.4, Visible = false}, btn)
	btn.Activated:Connect(function() toggle(tool) end)
	btn.MouseButton2Click:Connect(function()
		if not key then return end
		U.click()
		local ok, msg = Act:InvokeServer("Favorite", key)
		if msg then U.toast(msg, ok and Th.Gold or Color3.fromRGB(255, 130, 130)) end
	end)
	slots[tool] = {btn = btn, count = count, star = star, stroke = stroke, num = num, key = key, kg = kg}
end

local queued = false
local function refresh()
	queued = false
	local tools = {}
	local bp = plr:FindFirstChildOfClass("Backpack")
	for _, c in {bp, plr.Character} do
		if c then for _, t in c:GetChildren() do if t:IsA("Tool") then table.insert(tools, t) end end end
	end
	table.sort(tools, sortTools)
	local alive = {}
	for i, t in tools do
		alive[t] = true
		if not slots[t] then makeSlot(t) end
		local s = slots[t]
		s.btn.LayoutOrder = i
		s.num.Text = i <= 10 and tostring(i % 10) or ""
		local equipped = t.Parent == plr.Character
		s.btn.BackgroundColor3 = equipped and Color3.fromRGB(70, 80, 110) or Th.Card
		local d = U.Data
		if s.key and d then
			s.count.Text = "x" .. C.Short(d.Items[s.key] or 0)
			local w = d.Weights and d.Weights[s.key]
			s.kg.Text = w and C.FmtKg(w * (d.Items[s.key] or 0)) or ""
			s.star.Visible = d.Favs[s.key] and true or false
		end
		if equipped then s.stroke.Color = Th.Gold; s.stroke.Transparency = 0
		elseif s.key then local _, name = C.ParseKey(s.key); local o = C.OreInfo[name]; s.stroke.Color = o and o.RarityColor or Th.Dim; s.stroke.Transparency = 0.3
		else s.stroke.Color = Th.Dim; s.stroke.Transparency = 0.6 end
	end
	for t, s in slots do if not alive[t] then s.btn:Destroy(); slots[t] = nil end end
	order = tools
	local w = math.min(#tools, 10) * (SLOT + GAP) - GAP + 8
	bar.Size = UDim2.fromOffset(math.max(w, SLOT + 8), SLOT + 12)
	bar.Visible = #tools > 0
	hint.Visible = #tools > 1
end
local function queue() if not queued then queued = true; task.defer(refresh) end end

local function watch(container)
	container.ChildAdded:Connect(queue); container.ChildRemoved:Connect(queue)
	queue()
end
plr.ChildAdded:Connect(function(c) if c:IsA("Backpack") then watch(c) end end)
if plr:FindFirstChildOfClass("Backpack") then watch(plr:FindFirstChildOfClass("Backpack")) end
plr.CharacterAdded:Connect(function(char)
	for t, s in slots do s.btn:Destroy(); slots[t] = nil end -- the pickaxe picture may have changed
	watch(char)
end)
if plr.Character then watch(plr.Character) end
U.DataChanged.Event:Connect(queue)

-- number keys 1-9 and 0
local keys = {Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine, Enum.KeyCode.Zero}
UIS.InputBegan:Connect(function(input, typing)
	if typing then return end
	local i = table.find(keys, input.KeyCode)
	if i and order[i] then toggle(order[i]) end
end)
