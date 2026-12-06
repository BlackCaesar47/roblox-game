-- LocalScript (StarterPlayerScripts.Client.Menus)
-- Inventory (with 3D ore/fragment models + favorites), Pickaxes, Collection book,
-- Merchant shop, Boat seller, Admin panel.
local Players, RS = game:GetService("Players"), game:GetService("ReplicatedStorage")
local plr = Players.LocalPlayer
local U = require(script.Parent:WaitForChild("UIKit"))
local Models = require(RS:WaitForChild("Shared"):WaitForChild("Models"))
local C, R, Th, new, corner = U.C, U.R, U.Theme, U.new, U.corner
local Act = R:WaitForChild("Act")

-- ===== The window =====
local win = new("Frame", {Size = UDim2.fromOffset(700, 470), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Th.Panel, Visible = false}, U.Gui)
corner(win, 14); U.stroke(win, Th.Accent, 0.6)
new("UISizeConstraint", {MaxSize = Vector2.new(9999, 9999)}, win)
local title = new("TextLabel", {Size = UDim2.new(1, -60, 0, 44), Position = UDim2.fromOffset(16, 4), BackgroundTransparency = 1, Text = "", TextColor3 = Th.Text,
	Font = Enum.Font.GothamBlack, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left}, win)
local close = new("TextButton", {Size = UDim2.fromOffset(34, 34), Position = UDim2.new(1, -42, 0, 8), Text = "✕", BackgroundColor3 = Th.Bad, TextColor3 = Th.Text, Font = Enum.Font.GothamBold, TextSize = 18}, win)
corner(close, 8)
local tabsBar = new("Frame", {Size = UDim2.new(1, -32, 0, 34), Position = UDim2.fromOffset(16, 50), BackgroundTransparency = 1}, win)
new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6)}, tabsBar)
local footer = new("Frame", {Size = UDim2.new(1, -32, 0, 40), Position = UDim2.new(0, 16, 1, -50), BackgroundTransparency = 1}, win)
new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Right}, footer)
local body = new("ScrollingFrame", {Size = UDim2.new(1, -32, 1, -150), Position = UDim2.fromOffset(16, 92), BackgroundTransparency = 1, ScrollBarThickness = 6,
	AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), BorderSizePixel = 0}, win)

local current, currentArg, currentTab = nil, nil, nil
local renderers = {}
local function clear(f) for _, c in f:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end end
local function button(parent, text, color, w, onClick)
	local b = new("TextButton", {Size = UDim2.fromOffset(w or 150, 34), BackgroundColor3 = color or Th.Good, Text = text, TextColor3 = Th.Text, Font = Enum.Font.GothamBold, TextSize = 14, AutoButtonColor = true}, parent)
	corner(b, 8)
	b.Activated:Connect(function() U.click(); onClick() end)
	return b
end
local function act(action, arg)
	local ok, msg = Act:InvokeServer(action, arg)
	if msg then U.toast(msg, ok and Color3.fromRGB(150, 255, 170) or Color3.fromRGB(255, 130, 130)) end
	return ok
end
local function render()
	if not current or not U.Data then return end
	for _, c in body:GetChildren() do c:Destroy() end -- also removes the old grid/list layout
	clear(footer)
	title.Font = Enum.Font.GothamBlack
	renderers[current](U.Data, currentArg)
end
local function setTabs(list)
	clear(tabsBar)
	if not table.find(list, currentTab) then currentTab = list[1] end
	for _, name in list do
		local b = new("TextButton", {Size = UDim2.fromOffset(130, 32), Text = name, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Th.Text,
			BackgroundColor3 = name == currentTab and Th.Accent or Th.Card}, tabsBar); corner(b, 8)
		b.Activated:Connect(function() U.click(); currentTab = name; setTabs(list); render() end)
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

local function grid(parent, cell)
	new("UIGridLayout", {CellSize = cell or UDim2.fromOffset(120, 140), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder}, parent)
end
local function list(parent) new("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, parent) end
local function emptyNote(text) new("TextLabel", {Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, Text = text, TextColor3 = Th.Dim, Font = Enum.Font.Gotham, TextSize = 16, TextWrapped = true}, body) end

-- An item tile: 3D model, name, count, rarity color, favorite star
local function itemTile(parent, key, count, order)
	local kind, name, mut = C.ParseKey(key)
	local o = C.OreInfo[name]
	local fav = U.Data.Favs[key]
	local t = new("Frame", {BackgroundColor3 = Th.Card, LayoutOrder = order}, parent); corner(t, 10)
	U.stroke(t, o and o.RarityColor or Th.Dim, 0.2)
	local pic = new("Frame", {Size = UDim2.new(1, 0, 0, 74), BackgroundTransparency = 1}, t)
	U.viewport(pic, Models.Ore(name, kind, mut), false)
	new("TextLabel", {Size = UDim2.new(1, -8, 0, 30), Position = UDim2.fromOffset(4, 74), BackgroundTransparency = 1, Text = C.ItemName(key), TextColor3 = Th.Text,
		Font = Enum.Font.GothamBold, TextSize = 12, TextWrapped = true}, t)
	new("TextLabel", {Size = UDim2.new(1, -8, 0, 16), Position = UDim2.fromOffset(4, 104), BackgroundTransparency = 1, Text = (o and o.Rarity or "") .. "  x" .. C.Fmt(count),
		TextColor3 = o and o.RarityColor or Th.Dim, Font = Enum.Font.GothamBold, TextSize = 12}, t)
	new("TextLabel", {Size = UDim2.new(1, -8, 0, 14), Position = UDim2.fromOffset(4, 120), BackgroundTransparency = 1, Text = "$" .. C.Short(C.ItemValue(key)) .. " each",
		TextColor3 = Th.Gold, Font = Enum.Font.Gotham, TextSize = 11}, t)
	if mut then
		new("TextLabel", {Size = UDim2.fromOffset(46, 18), Position = UDim2.fromOffset(4, 4), BackgroundColor3 = C.Mutations[mut].Color, Text = C.Mutations[mut].Mult .. "x",
			TextColor3 = Color3.new(0, 0, 0), Font = Enum.Font.GothamBlack, TextSize = 12}, t)
	end
	local star = new("TextButton", {Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -32, 0, 4), BackgroundColor3 = fav and Th.Gold or Th.Bg, BackgroundTransparency = fav and 0 or 0.3,
		Text = fav and "★" or "☆", TextColor3 = fav and Color3.new(0, 0, 0) or Th.Text, Font = Enum.Font.GothamBold, TextSize = 18}, t)
	corner(star, 14)
	star.Activated:Connect(function() U.click(); act("Favorite", key) end)
	t.InputBegan:Connect(function(input) -- right-click the tile to favorite too
		if input.UserInputType == Enum.UserInputType.MouseButton2 then U.click(); act("Favorite", key) end
	end)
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

-- ===== INVENTORY =====
renderers.Inventory = function(d)
	title.Text = "🎒 Inventory  ·  right-click to ⭐"
	setTabs({"Ores", "Fragments"})
	local kind = currentTab == "Ores" and "ore" or "frag"
	local keys = sortedKeys(d.Items, kind)
	grid(body)
	local total = 0
	for i, key in keys do itemTile(body, key, d.Items[key], i); total += C.ItemValue(key) * d.Items[key] end
	if #keys == 0 then body:FindFirstChildOfClass("UIGridLayout"):Destroy(); emptyNote(kind == "ore" and "No ores yet. Go hit some rocks!" or "No fragments yet. Get the Fragment Finder enchant at a merchant.") end
	new("TextLabel", {Size = UDim2.fromOffset(420, 34), BackgroundTransparency = 1, Text = "⭐ = kept when you Sell All   ·   Worth: $" .. C.Fmt(total), TextColor3 = Th.Dim,
		Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right}, footer)
end

-- ===== PICKAXES (separate from the normal inventory) =====
renderers.Pickaxes = function(d)
	title.Text = "⛏ Pickaxes"
	setTabs({"My Pickaxes"})
	list(body)
	for i, p in C.Pickaxes do
		local owned = d.Pickaxes[tostring(i)]
		local row = new("Frame", {Size = UDim2.new(1, -10, 0, 96), BackgroundColor3 = Th.Card, LayoutOrder = i}, body); corner(row, 10)
		if i == d.Pickaxe then U.stroke(row, Th.Gold, 0) end
		local pic = new("Frame", {Size = UDim2.fromOffset(96, 96), BackgroundTransparency = 1}, row)
		U.viewport(pic, Models.Pickaxe(p), i == d.Pickaxe)
		new("TextLabel", {Size = UDim2.new(1, -280, 0, 28), Position = UDim2.fromOffset(104, 8), BackgroundTransparency = 1, Text = p.Name, TextColor3 = owned and Th.Text or Th.Dim,
			Font = Enum.Font.GothamBlack, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left}, row)
		new("TextLabel", {Size = UDim2.new(1, -280, 0, 44), Position = UDim2.fromOffset(104, 38), BackgroundTransparency = 1, TextWrapped = true,
			Text = ("Damage %d  ·  Luck x%.1f  ·  %.1f ores per rock\nNeeds level %d  ·  $%s"):format(p.Power, p.Luck, p.Yield, p.Level, C.Fmt(p.Price)),
			TextColor3 = Th.Dim, Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top}, row)
		local holder = new("Frame", {Size = UDim2.fromOffset(150, 34), Position = UDim2.new(1, -162, 0.5, -17), BackgroundTransparency = 1}, row)
		if i == d.Pickaxe then
			button(holder, "Equipped", Th.Gold, 150, function() end).TextColor3 = Color3.new(0, 0, 0)
		elseif owned then
			button(holder, "Equip", Th.Good, 150, function() act("EquipPickaxe", i) end)
		else
			new("TextLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "Buy at a merchant", TextColor3 = Th.Dim, Font = Enum.Font.GothamBold, TextSize = 13}, holder)
		end
	end
end

-- ===== COLLECTION BOOK =====
renderers.Collection = function(d)
	title.Text = "📖 Collection"
	local names = {}
	for _, isl in C.Islands do if #isl.Ores > 0 then table.insert(names, isl.Name) end end
	setTabs(names)
	local idx; for i, isl in C.Islands do if isl.Name == currentTab then idx = i end end
	local isl = C.Islands[idx]
	grid(body, UDim2.fromOffset(200, 120))
	local done, total = 0, 0
	for k, o in isl.Ores do
		local hasOre, hasFrag = d.Found[C.ItemKey("ore", o.Name)], d.Found[C.ItemKey("frag", o.Name)]
		total += 2; done += (hasOre and 1 or 0) + (hasFrag and 1 or 0)
		local t = new("Frame", {BackgroundColor3 = Th.Card, LayoutOrder = k}, body); corner(t, 10); U.stroke(t, o.RarityColor, 0.3)
		local pic = new("Frame", {Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(4, 18), BackgroundTransparency = 1}, t)
		if hasOre then U.viewport(pic, Models.Ore(o.Name, "ore"), false)
		else new("TextLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "?", TextColor3 = Th.Dim, Font = Enum.Font.GothamBlack, TextSize = 40}, pic) end
		new("TextLabel", {Size = UDim2.new(1, -96, 0, 22), Position = UDim2.fromOffset(92, 14), BackgroundTransparency = 1, Text = hasOre and o.Name or "???", TextColor3 = Th.Text,
			Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left}, t)
		new("TextLabel", {Size = UDim2.new(1, -96, 0, 18), Position = UDim2.fromOffset(92, 38), BackgroundTransparency = 1, Text = o.Rarity, TextColor3 = o.RarityColor,
			Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left}, t)
		new("TextLabel", {Size = UDim2.new(1, -96, 0, 40), Position = UDim2.fromOffset(92, 60), BackgroundTransparency = 1, TextWrapped = true,
			Text = (hasOre and "✅" or "⬜") .. " Ore\n" .. (hasFrag and "✅" or "⬜") .. " Fragment", TextColor3 = Th.Dim, Font = Enum.Font.Gotham, TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top}, t)
	end
	local claimed = d.Relics[tostring(idx)]
	new("TextLabel", {Size = UDim2.fromOffset(380, 34), BackgroundTransparency = 1, Text = ("%d / %d found  ·  Reward: %s (+10%% luck, $%s)"):format(done, total, isl.Relic, C.Fmt(C.RelicCoins(idx))),
		TextColor3 = Th.Dim, Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = true}, footer)
	if claimed then button(footer, "🏆 Claimed", Th.Gold, 150, function() end).TextColor3 = Color3.new(0, 0, 0)
	else button(footer, "Claim Relic", done == total and Th.Good or Th.Card, 150, function() act("ClaimRelic", idx) end) end
end

-- ===== MERCHANT SHOP =====
renderers.Shop = function(d, islandIdx)
	local isl = C.Islands[islandIdx or 1]
	local wizard = isl and isl.Special == "wizard"
	title.Text = wizard and "🔮 The Wizard" or ("⛏ " .. (isl and isl.Name or "") .. " Merchant")
	if isl and isl.Look then title.Font = isl.Look.Font end -- each island's shop uses that island's font
	setTabs(wizard and {"Enchants"} or {"Sell", "Pickaxes", "Enchants"})
	list(body)
	if currentTab == "Sell" then
		local ov, fv = 0, 0
		for key, n in d.Items do
			if not d.Favs[key] then
				if C.ParseKey(key) == "ore" then ov += C.ItemValue(key) * n else fv += C.ItemValue(key) * n end
			end
		end
		local function row(text, sub, order)
			local f = new("Frame", {Size = UDim2.new(1, -10, 0, 56), BackgroundColor3 = Th.Card, LayoutOrder = order}, body); corner(f, 10)
			new("TextLabel", {Size = UDim2.new(1, -190, 0, 24), Position = UDim2.fromOffset(12, 6), BackgroundTransparency = 1, Text = text, TextColor3 = Th.Text, Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left}, f)
			new("TextLabel", {Size = UDim2.new(1, -190, 0, 18), Position = UDim2.fromOffset(12, 30), BackgroundTransparency = 1, Text = sub, TextColor3 = Th.Dim, Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left}, f)
			return new("Frame", {Size = UDim2.fromOffset(160, 34), Position = UDim2.new(1, -170, 0.5, -17), BackgroundTransparency = 1}, f)
		end
		button(row("Sell all ores", "Your ⭐ favorites are kept", 1), "$" .. C.Fmt(ov), ov > 0 and Th.Good or Th.Card, 160, function() act("SellAll", "ore") end)
		button(row("Sell all fragments", "Fragments are worth 10% of the ore", 2), "$" .. C.Fmt(fv), fv > 0 and Th.Good or Th.Card, 160, function() act("SellAll", "frag") end)
		local order = 3
		for _, kind in {"ore", "frag"} do
			for _, key in sortedKeys(d.Items, kind) do
				local n = d.Items[key]
				local _, name = C.ParseKey(key); local o = C.OreInfo[name]
				local h = row((d.Favs[key] and "⭐ " or "") .. C.ItemName(key) .. "  x" .. C.Fmt(n), (o and o.Rarity or "") .. " · $" .. C.Fmt(C.ItemValue(key)) .. " each", order)
				button(h, "Sell $" .. C.Short(C.ItemValue(key) * n), Th.Accent, 160, function() act("SellItem", key) end)
				order += 1
			end
		end
	elseif currentTab == "Pickaxes" then
		for i, p in C.Pickaxes do
			local owned = d.Pickaxes[tostring(i)]
			local row = new("Frame", {Size = UDim2.new(1, -10, 0, 86), BackgroundColor3 = Th.Card, LayoutOrder = i}, body); corner(row, 10)
			local pic = new("Frame", {Size = UDim2.fromOffset(86, 86), BackgroundTransparency = 1}, row)
			U.viewport(pic, Models.Pickaxe(p), false)
			new("TextLabel", {Size = UDim2.new(1, -280, 0, 26), Position = UDim2.fromOffset(94, 8), BackgroundTransparency = 1, Text = p.Name, TextColor3 = Th.Text, Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left}, row)
			new("TextLabel", {Size = UDim2.new(1, -280, 0, 40), Position = UDim2.fromOffset(94, 36), BackgroundTransparency = 1, TextWrapped = true,
				Text = ("Damage %d · Luck x%.1f · %.1f ores/rock\nNeeds level %d"):format(p.Power, p.Luck, p.Yield, p.Level), TextColor3 = d.Level >= p.Level and Th.Dim or Th.Bad,
				Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top}, row)
			local h = new("Frame", {Size = UDim2.fromOffset(160, 34), Position = UDim2.new(1, -170, 0.5, -17), BackgroundTransparency = 1}, row)
			if owned then button(h, "Owned", Th.Card, 160, function() act("EquipPickaxe", i) end)
			else button(h, "$" .. C.Fmt(p.Price), (d.Coins >= p.Price and d.Level >= p.Level) and Th.Good or Th.Card, 160, function() act("BuyPickaxe", i) end) end
		end
	else
		for k, key in C.EnchantOrder do
			local e = C.Enchants[key]; local lvl = d.Ench[key]
			local row = new("Frame", {Size = UDim2.new(1, -10, 0, 70), BackgroundColor3 = Th.Card, LayoutOrder = k}, body); corner(row, 10); U.stroke(row, e.Color, 0.4)
			new("TextLabel", {Size = UDim2.new(1, -190, 0, 26), Position = UDim2.fromOffset(12, 8), BackgroundTransparency = 1, Text = ("%s  (Lv %d / %d)"):format(e.Display, lvl, e.Max),
				TextColor3 = e.Color, Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left}, row)
			new("TextLabel", {Size = UDim2.new(1, -190, 0, 20), Position = UDim2.fromOffset(12, 38), BackgroundTransparency = 1, Text = e.Desc, TextColor3 = Th.Dim, Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left}, row)
			local h = new("Frame", {Size = UDim2.fromOffset(160, 34), Position = UDim2.new(1, -170, 0.5, -17), BackgroundTransparency = 1}, row)
			if lvl >= e.Max then button(h, "MAX", Th.Gold, 160, function() end).TextColor3 = Color3.new(0, 0, 0)
			else local cost = C.EnchantCost(key, lvl); button(h, "$" .. C.Fmt(cost), d.Coins >= cost and Th.Good or Th.Card, 160, function() act("Enchant", key) end) end
		end
	end
end

-- ===== BOAT SELLER =====
renderers.Boats = function(d)
	title.Text = "⛵ Boat Seller"
	setTabs({"Boats"})
	list(body)
	for i, b in C.Boats do
		local owned = d.Boats[tostring(i)]
		local row = new("Frame", {Size = UDim2.new(1, -10, 0, 100), BackgroundColor3 = Th.Card, LayoutOrder = i}, body); corner(row, 10)
		if i == d.Boat then U.stroke(row, Th.Gold, 0) end
		local pic = new("Frame", {Size = UDim2.fromOffset(140, 100), BackgroundTransparency = 1}, row)
		U.viewport(pic, Models.Boat(b.Style, CFrame.new()), i == d.Boat)
		new("TextLabel", {Size = UDim2.new(1, -330, 0, 26), Position = UDim2.fromOffset(148, 10), BackgroundTransparency = 1, Text = b.Name, TextColor3 = Th.Text, Font = Enum.Font.GothamBlack, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left}, row)
		new("TextLabel", {Size = UDim2.new(1, -330, 0, 44), Position = UDim2.fromOffset(148, 40), BackgroundTransparency = 1, TextWrapped = true, Text = b.Desc .. "\nSpeed " .. b.Speed,
			TextColor3 = Th.Dim, Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top}, row)
		local h = new("Frame", {Size = UDim2.fromOffset(160, 34), Position = UDim2.new(1, -170, 0.5, -17), BackgroundTransparency = 1}, row)
		if i == d.Boat then button(h, "Selected", Th.Gold, 160, function() end).TextColor3 = Color3.new(0, 0, 0)
		elseif owned then button(h, "Select", Th.Good, 160, function() act("EquipBoat", i) end)
		else button(h, "$" .. C.Fmt(b.Price), d.Coins >= b.Price and Th.Good or Th.Card, 160, function() act("BuyBoat", i) end) end
	end
	new("TextLabel", {Size = UDim2.fromOffset(500, 34), BackgroundTransparency = 1, Text = "Spawn your selected boat at any dock (⚓ sign)", TextColor3 = Th.Dim,
		Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right}, footer)
end

-- ===== ADMIN (only shows for admins; the server checks again) =====
local Admin = R:WaitForChild("Admin")
renderers.Admin = function()
	title.Text = "🛠 Admin"
	setTabs({"Commands"})
	list(body)
	local box = new("TextBox", {Size = UDim2.new(1, -10, 0, 36), Text = "1000000", PlaceholderText = "Amount", Font = Enum.Font.Gotham, TextSize = 16, TextColor3 = Th.Text,
		BackgroundColor3 = Th.Card, ClearTextOnFocus = false, LayoutOrder = 0}, body); corner(box, 8)
	local order = 1
	local function cmd(text, c, a, b)
		local btn = button(body, text, Th.Accent, 300, function()
			local ok, msg = Admin:InvokeServer(c, type(a) == "function" and a() or a, type(b) == "function" and b() or b)
			U.toast(msg or "?", ok and Color3.fromRGB(150, 255, 170) or Color3.fromRGB(255, 130, 130))
		end)
		btn.LayoutOrder = order; order += 1
	end
	local amt = function() return box.Text end
	cmd("Give $ (amount box)", "money", amt)
	cmd("Every ore + amount box", "ore", "all", amt); cmd("Every fragment + amount box", "frag", "all", amt)
	cmd("Set level (amount box)", "level", amt)
	cmd("⭐ MAX OUT EVERYTHING", "maxout")
	cmd("Weather: Rain", "weather", "rain"); cmd("Weather: Acid Rain", "weather", "acid"); cmd("Weather: Clear", "weather", "clear")
	for i, isl in C.Islands do cmd("Teleport: " .. isl.Name, "tp", i) end
	cmd("Reset my data", "reset")
end
local function adminButton()
	if not plr:GetAttribute("IsAdmin") or U.Gui:FindFirstChild("AdminButton") then return end
	local b = new("TextButton", {Name = "AdminButton", Size = UDim2.fromOffset(64, 30), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, -140), Text = "🛠 Admin",
		BackgroundColor3 = Color3.fromRGB(150, 60, 60), TextColor3 = Th.Text, Font = Enum.Font.GothamBold, TextSize = 11}, U.Gui)
	corner(b, 8)
	b.Activated:Connect(function() U.click(); open("Admin") end)
end
plr:GetAttributeChangedSignal("IsAdmin"):Connect(adminButton); adminButton()
