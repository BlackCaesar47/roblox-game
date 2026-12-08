-- LocalScript (StarterPlayerScripts.Client.Menus)
-- Bag (3D ores + favorites), Pickaxes, Collection book, Merchant shop, Boat seller, Admin panel.
-- Clean look: one dark background, lighter cards, one gold accent.
local Players, RS = game:GetService("Players"), game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer
local U = require(script.Parent:WaitForChild("UIKit"))
local Models = require(RS:WaitForChild("Shared"):WaitForChild("Models"))
local C, R, Th, new, corner = U.C, U.R, U.Theme, U.new, U.corner
local Act = R:WaitForChild("Act")

-- ===== The window =====
local win = new("Frame", {Size = UDim2.fromOffset(780, 520), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Th.Bg, Visible = false}, U.Gui)
corner(win, 18); U.stroke(win, Th.Line, 0.9)
new("UISizeConstraint", {MaxSize = Vector2.new(9999, 9999)}, win)
local title = new("TextLabel", {Size = UDim2.new(1, -200, 0, 40), Position = UDim2.fromOffset(24, 14), BackgroundTransparency = 1, Text = "", TextColor3 = Th.Text,
	Font = Enum.Font.GothamBold, TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left}, win)
local coins = new("TextLabel", {Size = UDim2.fromOffset(160, 40), Position = UDim2.new(1, -220, 0, 14), BackgroundTransparency = 1, Text = "", TextColor3 = Th.Accent,
	Font = Enum.Font.GothamBold, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right}, win)
local close = new("TextButton", {Size = UDim2.fromOffset(36, 36), Position = UDim2.new(1, -52, 0, 16), Text = "✕", BackgroundColor3 = Th.Card, TextColor3 = Th.Dim,
	Font = Enum.Font.GothamBold, TextSize = 16, AutoButtonColor = true}, win)
corner(close, 18)
local tabsBar = new("Frame", {Size = UDim2.new(1, -48, 0, 36), Position = UDim2.fromOffset(24, 60), BackgroundTransparency = 1}, win)
new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 22), SortOrder = Enum.SortOrder.LayoutOrder}, tabsBar)
new("Frame", {Size = UDim2.new(1, -48, 0, 1), Position = UDim2.fromOffset(24, 97), BackgroundColor3 = Th.Line, BackgroundTransparency = 0.92, BorderSizePixel = 0}, win)
local footer = new("Frame", {Size = UDim2.new(1, -48, 0, 40), Position = UDim2.new(0, 24, 1, -56), BackgroundTransparency = 1}, win)
new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center}, footer)
local body = new("ScrollingFrame", {Size = UDim2.new(1, -40, 1, -170), Position = UDim2.fromOffset(24, 110), BackgroundTransparency = 1, ScrollBarThickness = 4,
	ScrollBarImageColor3 = Th.Dim, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), BorderSizePixel = 0}, win)

local current, currentArg, currentTab = nil, nil, nil
local renderers = {}
local function clear(f) for _, c in f:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end end

-- buttons: "primary" (gold), "ghost" (outlined), "muted" (can't use right now)
local function button(parent, text, kind, w, onClick)
	local primary, ghost = kind == "primary", kind == "ghost"
	local b = new("TextButton", {Size = UDim2.fromOffset(w or 150, 36), Text = text, Font = Enum.Font.GothamBold, TextSize = 14, AutoButtonColor = primary or ghost,
		BackgroundColor3 = primary and Th.Accent or Th.CardHi, BackgroundTransparency = ghost and 1 or 0,
		TextColor3 = primary and Th.OnAccent or (ghost and Th.Accent or Th.Dim)}, parent)
	corner(b, 18)
	if ghost then U.stroke(b, Th.Accent, 0.4) end
	b.Activated:Connect(function() U.click(); if onClick then onClick() end end)
	return b
end
local function act(action, arg)
	local ok, msg = Act:InvokeServer(action, arg)
	if msg then U.toast(msg, ok and Th.Accent or Th.Bad) end
	return ok
end
local function text(parent, props)
	local defaults = {BackgroundTransparency = 1, TextColor3 = Th.Text, Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd}
	for k, v in props do defaults[k] = v end
	return new("TextLabel", defaults, parent)
end
local function render()
	if not current or not U.Data then return end
	for _, c in body:GetChildren() do c:Destroy() end
	clear(footer)
	title.Font = Enum.Font.GothamBold
	coins.Text = "$" .. C.Fmt(U.Data.Coins)
	renderers[current](U.Data, currentArg)
end
local function setTabs(list)
	clear(tabsBar)
	if not table.find(list, currentTab) then currentTab = list[1] end
	for i, name in list do
		local on = name == currentTab
		local b = new("TextButton", {Size = UDim2.fromOffset(0, 36), AutomaticSize = Enum.AutomaticSize.X, Text = name, Font = Enum.Font.GothamBold, TextSize = 15,
			TextColor3 = on and Th.Text or Th.Dim, BackgroundTransparency = 1, LayoutOrder = i}, tabsBar)
		if on then new("Frame", {Size = UDim2.new(1, 0, 0, 3), Position = UDim2.new(0, 0, 1, -2), BackgroundColor3 = Th.Accent, BorderSizePixel = 0}, b) end
		b.Activated:Connect(function() U.click(); currentTab = name; body.CanvasPosition = Vector2.zero; setTabs(list); render() end)
	end
end
local function open(name, arg)
	if current == name and arg == currentArg and win.Visible then win.Visible = false; current = nil; return end
	current, currentArg, currentTab = name, arg, nil
	win.Visible = true
	body.CanvasPosition = Vector2.zero
	render()
end
close.Activated:Connect(function() U.click(); win.Visible = false; current = nil end)
U.MenuEvent.Event:Connect(open)
R:WaitForChild("OpenUI").OnClientEvent:Connect(function(name, arg) current = nil; open(name, arg) end)
U.DataChanged.Event:Connect(function() if win.Visible then render() end end)

local function grid(cellW, cellH)
	new("UIGridLayout", {CellSize = UDim2.fromOffset(cellW, cellH), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder}, body)
	U.pad(body, 2)
end
local function list() new("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, body); U.pad(body, 2) end
local function emptyNote(msg) text(body, {Size = UDim2.new(1, 0, 0, 80), Text = msg, TextColor3 = Th.Dim, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true}) end
local function card(order, size)
	local f = new("Frame", {BackgroundColor3 = Th.Card, LayoutOrder = order, Size = size or UDim2.new()}, body); corner(f, 14)
	return f
end
local function rarityText(o) return o and o.Rarity or "", o and o.RarityColor or Th.Dim end

-- ===== ITEM TILE (bag) =====
local function itemTile(key, count, order)
	local kind, name, mut = C.ParseKey(key)
	local o = C.OreInfo[name]
	local fav = U.Data.Favs[key]
	local t = card(order)
	if fav then U.stroke(t, Th.Accent, 0.3) end
	local pic = new("Frame", {Size = UDim2.new(1, 0, 0, 86), BackgroundTransparency = 1}, t)
	U.viewport(pic, Models.Ore(name, kind, mut), false)
	text(t, {Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(10, 88), Text = C.ItemName(key), Font = Enum.Font.GothamBold})
	local r, rc = rarityText(o)
	text(t, {Size = UDim2.new(1, -16, 0, 16), Position = UDim2.fromOffset(10, 108), Text = r .. "  ·  x" .. C.Fmt(count), TextColor3 = rc, TextSize = 12})
	text(t, {Size = UDim2.new(1, -16, 0, 16), Position = UDim2.fromOffset(10, 126), Text = "$" .. C.Short(C.ItemValue(key)) .. " each", TextColor3 = Th.Dim, TextSize = 12})
	if mut then
		new("TextLabel", {Size = UDim2.fromOffset(40, 20), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = C.Mutations[mut].Color, Text = C.Mutations[mut].Mult .. "x",
			TextColor3 = Color3.new(0, 0, 0), Font = Enum.Font.GothamBold, TextSize = 12}, t).Parent = t
	end
	local star = new("TextButton", {Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -34, 0, 6), BackgroundTransparency = 1, Text = fav and "★" or "☆",
		TextColor3 = fav and Th.Accent or Th.Dim, Font = Enum.Font.GothamBold, TextSize = 20}, t)
	star.Activated:Connect(function() U.click(); act("Favorite", key) end)
	t.InputBegan:Connect(function(input) if input.UserInputType == Enum.UserInputType.MouseButton2 then U.click(); act("Favorite", key) end end)
	return t
end
local function sortedKeys(items, kind)
	local keys = {}
	for key in items do if C.ParseKey(key) == kind then table.insert(keys, key) end end
	table.sort(keys, function(a, b)
		local _, na = C.ParseKey(a); local _, nb = C.ParseKey(b)
		local oa, ob = C.OreInfo[na], C.OreInfo[nb]
		local ra, rb = oa and C.RarityIndex[oa.Rarity] or 0, ob and C.RarityIndex[ob.Rarity] or 0
		if ra ~= rb then return ra > rb end
		return C.ItemValue(a) > C.ItemValue(b)
	end)
	return keys
end

-- ===== BAG =====
renderers.Inventory = function(d)
	title.Text = "Bag"
	setTabs({"Ores", "Fragments"})
	local kind = currentTab == "Ores" and "ore" or "frag"
	local keys = sortedKeys(d.Items, kind)
	if #keys == 0 then list(); emptyNote(kind == "ore" and "No ores yet. Go hit some rocks!" or "No fragments yet. Get Fragment Finder at a merchant.") return end
	grid(128, 150)
	local total = 0
	for i, key in keys do itemTile(key, d.Items[key], i); total += C.ItemValue(key) * d.Items[key] end
	text(footer, {Size = UDim2.fromOffset(520, 36), Text = "Right-click or ☆ to favorite · favorites are never sold   ·   worth $" .. C.Fmt(total),
		TextColor3 = Th.Dim, TextXAlignment = Enum.TextXAlignment.Right})
end

-- ===== PICKAXE CARD (used by the Pickaxes menu and the shop) =====
local function pickaxeCard(d, i, p, inShop)
	local owned, equipped = d.Pickaxes[tostring(i)], i == d.Pickaxe
	local t = card(i)
	if equipped then U.stroke(t, Th.Accent, 0) end
	local pic = new("Frame", {Size = UDim2.new(1, 0, 0, 128), BackgroundTransparency = 1}, t)
	U.viewport(pic, Models.Pickaxe(p), equipped)
	text(t, {Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(12, 130), Text = p.Name, Font = Enum.Font.GothamBold, TextSize = 15})
	text(t, {Size = UDim2.new(1, -20, 0, 16), Position = UDim2.fromOffset(12, 152), Text = ("⚔ %d    🍀 x%.1f    ⛏ x%.1f"):format(p.Power, p.Luck, p.Yield), TextColor3 = Th.Dim, TextSize = 12})
	if p.Ability then
		text(t, {Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(12, 188), Text = "✨ " .. p.Ability.Name .. ": " .. p.Ability.Desc, TextColor3 = Th.Accent, TextSize = 11,
			TextWrapped = true, TextTruncate = Enum.TextTruncate.None, TextYAlignment = Enum.TextYAlignment.Top})
	end
	local canLevel = d.Level >= p.Level
	text(t, {Size = UDim2.new(1, -20, 0, 16), Position = UDim2.fromOffset(12, 170),
		Text = owned and "Owned" or (("Level %d  ·  $%s"):format(p.Level, C.Fmt(p.Price))), TextColor3 = owned and Th.Accent or (canLevel and Th.Dim or Th.Bad), TextSize = 12})
	local holder = new("Frame", {Size = UDim2.new(1, -24, 0, 36), Position = UDim2.new(0, 12, 1, -46), BackgroundTransparency = 1}, t)
	local w = 166
	if equipped then button(holder, "Equipped", "ghost", w)
	elseif owned then button(holder, "Equip", "primary", w, function() act("EquipPickaxe", i) end)
	elseif inShop then
		local ok = canLevel and d.Coins >= p.Price
		button(holder, canLevel and ("Buy  $" .. C.Short(p.Price)) or ("Needs Lv " .. p.Level), ok and "primary" or "muted", w, function() act("BuyPickaxe", i) end)
	else button(holder, "Hidden on " .. (p.Island and C.Islands[p.Island].Name or "?"), "muted", w) end
end

-- ===== PICKAXES =====
renderers.Pickaxes = function(d)
	title.Text = "Pickaxes"
	setTabs({"All pickaxes"})
	grid(190, 290)
	for i, p in C.Pickaxes do pickaxeCard(d, i, p, false) end
end

-- ===== COLLECTION =====
renderers.Collection = function(d)
	title.Text = "Collection"
	local names = {}
	for _, isl in C.Islands do if #isl.Ores > 0 then table.insert(names, isl.Name) end end
	setTabs(names)
	local idx; for i, isl in C.Islands do if isl.Name == currentTab then idx = i end end
	local isl = C.Islands[idx]
	grid(236, 112)
	local done, total = 0, 0
	for k, o in isl.Ores do
		local hasOre, hasFrag = d.Found[C.ItemKey("ore", o.Name)], d.Found[C.ItemKey("frag", o.Name)]
		total += 2; done += (hasOre and 1 or 0) + (hasFrag and 1 or 0)
		local t = card(k)
		local pic = new("Frame", {Size = UDim2.fromOffset(92, 92), Position = UDim2.fromOffset(8, 10), BackgroundTransparency = 1}, t)
		if hasOre then U.viewport(pic, Models.Ore(o.Name, "ore"), false)
		else text(pic, {Size = UDim2.fromScale(1, 1), Text = "?", TextColor3 = Th.Dim, Font = Enum.Font.GothamBold, TextSize = 36, TextXAlignment = Enum.TextXAlignment.Center}) end
		text(t, {Size = UDim2.new(1, -112, 0, 20), Position = UDim2.fromOffset(106, 16), Text = hasOre and o.Name or "???", Font = Enum.Font.GothamBold, TextSize = 15})
		text(t, {Size = UDim2.new(1, -112, 0, 16), Position = UDim2.fromOffset(106, 38), Text = o.Rarity, TextColor3 = o.RarityColor, TextSize = 12})
		text(t, {Size = UDim2.new(1, -112, 0, 16), Position = UDim2.fromOffset(106, 62), Text = (hasOre and "●" or "○") .. "  Ore", TextColor3 = hasOre and Th.Accent or Th.Dim, TextSize = 12})
		text(t, {Size = UDim2.new(1, -112, 0, 16), Position = UDim2.fromOffset(106, 80), Text = (hasFrag and "●" or "○") .. "  Fragment", TextColor3 = hasFrag and Th.Accent or Th.Dim, TextSize = 12})
	end
	text(footer, {Size = UDim2.fromOffset(440, 36), Text = ("%d / %d found  ·  reward: %s, +10%% luck, $%s"):format(done, total, isl.Relic, C.Fmt(C.RelicCoins(idx))),
		TextColor3 = Th.Dim, TextXAlignment = Enum.TextXAlignment.Right})
	if d.Relics[tostring(idx)] then button(footer, "Claimed", "ghost", 150)
	else button(footer, "Claim relic", done == total and "primary" or "muted", 150, function() act("ClaimRelic", idx) end) end
end

-- ===== MERCHANT SHOP =====
local function enchantRow(d, k, key)
	local e = C.Enchants[key]; local lvl = d.Ench[key]
	local row = card(k, UDim2.new(1, -8, 0, 78))
	text(row, {Size = UDim2.new(1, -220, 0, 22), Position = UDim2.fromOffset(18, 12), Text = e.Display, Font = Enum.Font.GothamBold, TextSize = 16})
	text(row, {Size = UDim2.new(1, -220, 0, 16), Position = UDim2.fromOffset(18, 34), Text = e.Desc, TextColor3 = Th.Dim, TextSize = 12})
	local pips = new("Frame", {Size = UDim2.fromOffset(e.Max * 14, 10), Position = UDim2.fromOffset(18, 56), BackgroundTransparency = 1}, row)
	new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4)}, pips)
	for n = 1, e.Max do local pip = new("Frame", {Size = UDim2.fromOffset(10, 10), BackgroundColor3 = n <= lvl and Th.Accent or Th.CardHi, BorderSizePixel = 0}, pips); corner(pip, 5) end
	local h = new("Frame", {Size = UDim2.fromOffset(170, 36), Position = UDim2.new(1, -188, 0.5, -18), BackgroundTransparency = 1}, row)
	if lvl >= e.Max then button(h, "Maxed", "ghost", 170)
	else local cost = C.EnchantCost(key, lvl); button(h, "Upgrade  $" .. C.Short(cost), d.Coins >= cost and "primary" or "muted", 170, function() act("Enchant", key) end) end
end
renderers.Shop = function(d, islandIdx)
	local isl = C.Islands[islandIdx or 1]
	local wizard = isl and isl.Special == "wizard"
	title.Text = wizard and "The Wizard" or ((isl and isl.Name or "") .. " Merchant")
	if isl and isl.Look then title.Font = isl.Look.Font end -- each island's shop uses that island's font
	setTabs(wizard and {"Enchants"} or {"Sell", "Enchants"}) -- pickaxes are bought at their stands on the islands
	if currentTab == "Sell" then
		list()
		local ov, fv = 0, 0
		for key, n in d.Items do
			if not d.Favs[key] then
				if C.ParseKey(key) == "ore" then ov += C.ItemValue(key) * n else fv += C.ItemValue(key) * n end
			end
		end
		local top = new("Frame", {Size = UDim2.new(1, -8, 0, 92), BackgroundTransparency = 1, LayoutOrder = 0}, body)
		new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12)}, top)
		local function bigSell(label, value, what)
			local f = new("Frame", {Size = UDim2.new(0.5, -6, 1, 0), BackgroundColor3 = Th.Card}, top); corner(f, 14)
			text(f, {Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(16, 12), Text = label, TextColor3 = Th.Dim})
			text(f, {Size = UDim2.new(1, -24, 0, 28), Position = UDim2.fromOffset(16, 32), Text = "$" .. C.Fmt(value), Font = Enum.Font.GothamBold, TextSize = 22})
			local h = new("Frame", {Size = UDim2.fromOffset(120, 36), Position = UDim2.new(1, -136, 0.5, -18), BackgroundTransparency = 1}, f)
			button(h, "Sell all", value > 0 and "primary" or "muted", 120, function() act("SellAll", what) end)
		end
		bigSell("All ores (favorites kept)", ov, "ore")
		bigSell("All fragments (favorites kept)", fv, "frag")
		local order = 1
		for _, kind in {"ore", "frag"} do
			for _, key in sortedKeys(d.Items, kind) do
				local n = d.Items[key]
				local _, name, mut = C.ParseKey(key); local o = C.OreInfo[name]
				local row = card(order, UDim2.new(1, -8, 0, 56))
				local pic = new("Frame", {Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(6, 2), BackgroundTransparency = 1}, row)
				U.viewport(pic, Models.Ore(name, kind, mut), false)
				text(row, {Size = UDim2.new(1, -260, 0, 20), Position = UDim2.fromOffset(66, 8), Text = (d.Favs[key] and "★ " or "") .. C.ItemName(key) .. "  x" .. C.Fmt(n), Font = Enum.Font.GothamBold, TextSize = 14})
				local r, rc = rarityText(o)
				text(row, {Size = UDim2.new(1, -260, 0, 16), Position = UDim2.fromOffset(66, 30), Text = r .. "  ·  $" .. C.Fmt(C.ItemValue(key)) .. " each", TextColor3 = rc, TextSize = 12})
				local h = new("Frame", {Size = UDim2.fromOffset(150, 36), Position = UDim2.new(1, -164, 0.5, -18), BackgroundTransparency = 1}, row)
				button(h, "Sell  $" .. C.Short(C.ItemValue(key) * n), "ghost", 150, function() act("SellItem", key) end)
				order += 1
			end
		end
	else
		list()
		for k, key in C.EnchantOrder do enchantRow(d, k, key) end
	end
end

-- ===== BOAT SELLER =====
renderers.Boats = function(d)
	title.Text = "Boat Seller"
	setTabs({"Boats"})
	grid(236, 250)
	for i, b in C.Boats do
		local owned, sel = d.Boats[tostring(i)], i == d.Boat
		local t = card(i)
		if sel then U.stroke(t, Th.Accent, 0) end
		local pic = new("Frame", {Size = UDim2.new(1, 0, 0, 120), BackgroundTransparency = 1}, t)
		U.viewport(pic, Models.Boat(b.Style, CFrame.new()), sel)
		text(t, {Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(14, 124), Text = b.Name, Font = Enum.Font.GothamBold, TextSize = 15})
		text(t, {Size = UDim2.new(1, -24, 0, 16), Position = UDim2.fromOffset(14, 146), Text = b.Desc, TextColor3 = Th.Dim, TextSize = 12})
		text(t, {Size = UDim2.new(1, -24, 0, 16), Position = UDim2.fromOffset(14, 164), Text = "Speed " .. b.Speed .. (owned and "  ·  Owned" or ("  ·  $" .. C.Fmt(b.Price))), TextColor3 = owned and Th.Accent or Th.Dim, TextSize = 12})
		local h = new("Frame", {Size = UDim2.new(1, -28, 0, 36), Position = UDim2.new(0, 14, 1, -48), BackgroundTransparency = 1}, t)
		if sel then button(h, "Selected", "ghost", 208)
		elseif owned then button(h, "Select", "primary", 208, function() act("EquipBoat", i) end)
		else button(h, "Buy  $" .. C.Short(b.Price), d.Coins >= b.Price and "primary" or "muted", 208, function() act("BuyBoat", i) end) end
	end
	text(footer, {Size = UDim2.fromOffset(500, 36), Text = "Spawn your selected boat at any dock (⚓)", TextColor3 = Th.Dim, TextXAlignment = Enum.TextXAlignment.Right})
end

-- ===== ADMIN (only shows for admins; the server checks again) =====
local Admin = R:WaitForChild("Admin")
local adminAmount, adminWho = "1000000", ""
renderers.Admin = function()
	title.Text = "🛠 Admin"
	setTabs({"Commands"})
	list()
	local order = 0
	local function nextOrder() order += 1; return order end
	local function box(placeholder, value, onChange)
		local b = new("TextBox", {Size = UDim2.new(1, -10, 0, 36), Text = value, PlaceholderText = placeholder, Font = Enum.Font.Gotham, TextSize = 16, TextColor3 = Th.Text,
			PlaceholderColor3 = Th.Dim, BackgroundColor3 = Th.Card, ClearTextOnFocus = false, LayoutOrder = nextOrder()}, body); corner(b, 8)
		b:GetPropertyChangedSignal("Text"):Connect(function() onChange(b.Text) end)
		return b
	end
	local function heading(t) text(body, {Size = UDim2.new(1, -10, 0, 22), Text = t, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Th.Accent, LayoutOrder = nextOrder()}) end
	local function cmd(label, c, a, b, toWho)
		local btn = button(body, label, "ghost", 320, function()
			local ok, msg = Admin:InvokeServer(c, a, type(b) == "function" and b() or b, toWho and adminWho or nil)
			U.toast(msg or "?", ok and Color3.fromRGB(150, 255, 170) or Color3.fromRGB(255, 130, 130))
		end)
		btn.LayoutOrder = nextOrder()
	end
	-- who gets it (giveaways)
	heading("🎁 Give to (empty = you)")
	local whoBox = box("Player name (empty = you)", adminWho, function(t) adminWho = t end)
	local chips = new("Frame", {Size = UDim2.new(1, -10, 0, 34), BackgroundTransparency = 1, LayoutOrder = nextOrder()}, body)
	new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6)}, chips)
	for _, p in game:GetService("Players"):GetPlayers() do
		local chip = button(chips, p.DisplayName, p.Name == adminWho and "primary" or "muted", 110, function() whoBox.Text = p.Name end)
		chip.TextSize = 12
	end
	heading("Amount (or pickaxe number 1-" .. #C.Pickaxes .. ")")
	box("Amount", adminAmount, function(t) adminAmount = t end)
	local amt = function() return adminAmount end
	local function give(label, c, a, b)
		local btn = button(body, label, "ghost", 320, function()
			local bb = type(b) == "function" and b() or b
			local aa = type(a) == "function" and a() or a
			local ok, msg = Admin:InvokeServer(c, aa, bb, adminWho)
			U.toast(msg or "?", ok and Color3.fromRGB(150, 255, 170) or Color3.fromRGB(255, 130, 130))
		end)
		btn.LayoutOrder = nextOrder()
	end
	give("Give $ (amount)", "money", amt)
	give("Give every ore x amount", "ore", "all", amt); give("Give every fragment x amount", "frag", "all", amt)
	give("Give pickaxe number (amount box)", "pickaxe", amt)
	give("Set level (amount)", "level", amt)
	give("Max all enchants", "enchant"); give("Unlock all islands", "unlock")
	give("⭐ MAX OUT EVERYTHING", "maxout")
	heading("World + me")
	cmd("Weather: Rain", "weather", "rain"); cmd("Weather: Acid Rain", "weather", "acid"); cmd("Weather: Clear", "weather", "clear")
	for i, isl in C.Islands do cmd("Teleport me: " .. isl.Name, "tp", i) end
	cmd("Reset MY data", "reset")
end
local function adminButton()
	if not plr:GetAttribute("IsAdmin") or U.Gui:FindFirstChild("AdminButton") then return end
	local b = new("TextButton", {Name = "AdminButton", Size = UDim2.fromOffset(64, 30), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, -140), Text = "🛠 Admin",
		BackgroundColor3 = Th.Bg, TextColor3 = Th.Dim, Font = Enum.Font.GothamBold, TextSize = 11}, U.Gui)
	corner(b, 8)
	b.Activated:Connect(function() U.click(); open("Admin") end)
end
plr:GetAttributeChangedSignal("IsAdmin"):Connect(adminButton); adminButton()
