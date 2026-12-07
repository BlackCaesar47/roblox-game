-- ModuleScript (StarterPlayerScripts.Client.UIKit)
-- Shared helpers for all the player-side scripts: the screen, toasts, 3D item pictures, the player's data.
local Players, RS, TS, SoundService = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("TweenService"), game:GetService("SoundService")
local plr = Players.LocalPlayer
local Shared = RS:WaitForChild("Shared")
local C = require(Shared:WaitForChild("MiningConfig"))
local R = RS:WaitForChild("MiningRemotes")

local U = {}
U.C = C
U.R = R
-- One clean look everywhere: a single dark background, slightly lighter cards, ONE warm accent color.
U.Theme = {
	Bg = Color3.fromRGB(18, 20, 26), Panel = Color3.fromRGB(18, 20, 26), Card = Color3.fromRGB(28, 31, 39), CardHi = Color3.fromRGB(38, 42, 52),
	Accent = Color3.fromRGB(255, 204, 102), OnAccent = Color3.fromRGB(32, 26, 14),
	Good = Color3.fromRGB(255, 204, 102), Bad = Color3.fromRGB(235, 110, 110), Gold = Color3.fromRGB(255, 214, 120),
	Text = Color3.fromRGB(242, 244, 248), Dim = Color3.fromRGB(150, 156, 172), Line = Color3.fromRGB(255, 255, 255),
}

function U.new(class, props, parent)
	local i = Instance.new(class)
	for k, v in props do i[k] = v end
	i.Parent = parent
	return i
end
function U.corner(p, r) return U.new("UICorner", {CornerRadius = UDim.new(0, r or 8)}, p) end
function U.stroke(p, color, t) return U.new("UIStroke", {Color = color or Color3.fromRGB(255, 255, 255), Transparency = t or 0.92, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, p) end
function U.pad(p, n) return U.new("UIPadding", {PaddingTop = UDim.new(0, n), PaddingBottom = UDim.new(0, n), PaddingLeft = UDim.new(0, n), PaddingRight = UDim.new(0, n)}, p) end

U.Gui = plr:WaitForChild("PlayerGui"):FindFirstChild("MinerHUD") or U.new("ScreenGui", {Name = "MinerHUD", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, plr.PlayerGui)

-- ===== Sounds =====
local cache = {}
function U.sound(id, vol)
	if not id or id == "" then return end
	local s = cache[id]
	if not s then s = U.new("Sound", {SoundId = id, Volume = vol or 0.5}, SoundService); cache[id] = s end
	s.PlaybackSpeed = 0.95 + math.random() * 0.1
	s:Play()
end
function U.click() U.sound(C.Sounds.Click, 0.35) end

-- ===== Toasts (small messages at the top) =====
local toasts = U.new("Frame", {Size = UDim2.fromOffset(420, 260), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), BackgroundTransparency = 1}, U.Gui)
U.new("UIListLayout", {HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 4)}, toasts)
function U.toast(text, color)
	local t = U.new("TextLabel", {Size = UDim2.fromOffset(400, 30), BackgroundColor3 = U.Theme.Bg, BackgroundTransparency = 0.1, Text = text, TextColor3 = color or U.Theme.Text,
		Font = Enum.Font.GothamMedium, TextSize = 15, TextWrapped = true}, toasts); U.corner(t, 15)
	task.delay(3, function()
		TS:Create(t, TweenInfo.new(0.5), {BackgroundTransparency = 1, TextTransparency = 1}):Play()
		task.wait(0.5); t:Destroy()
	end)
	local kids = {}
	for _, c in toasts:GetChildren() do if c:IsA("TextLabel") then table.insert(kids, c) end end
	if #kids > 7 then kids[1]:Destroy() end
end

-- ===== 3D picture of a model inside a UI frame =====
function U.viewport(parent, model, spin)
	local vp = U.new("ViewportFrame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(200, 200, 210), LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -1, -1)}, parent)
	local cam = U.new("Camera", {FieldOfView = 40}, vp); vp.CurrentCamera = cam
	model.Parent = vp
	local cf, size = model:GetBoundingBox()
	local dist = size.Magnitude * 1.25 + 0.5
	local function aim(a) cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(math.sin(a) * dist, size.Y * 0.25, math.cos(a) * dist), cf.Position) end
	aim(0.7)
	if spin then
		task.spawn(function()
			local a = 0.7
			while vp.Parent do a += 0.03; aim(a); task.wait(1 / 30) end
		end)
	end
	return vp
end

-- ===== The player's data (kept fresh from the server) =====
U.Data = nil
U.DataChanged = Instance.new("BindableEvent")
R:WaitForChild("Sync").OnClientEvent:Connect(function(d) U.Data = d; U.DataChanged:Fire(d) end)
task.spawn(function() -- in case the first update arrived before this script was ready
	while not U.Data do
		local ok, d = R:WaitForChild("Act"):InvokeServer("GetData")
		if ok and type(d) == "table" and not U.Data then U.Data = d; U.DataChanged:Fire(d) end
		task.wait(1)
	end
end)

-- ===== Menus open/close by name =====
U.MenuEvent = Instance.new("BindableEvent") -- :Fire(name, arg)
function U.open(name, arg) U.MenuEvent:Fire(name, arg) end

return U
