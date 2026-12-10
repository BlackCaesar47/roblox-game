-- Boat speedometer (like Nihal's reference): ticks 0-180, white numbers, red needle, "SPS" (studs per second).
-- No TCS light. Where the P was there is an R: it lights up only while reverse is selected (holding S / back),
-- not just because the boat is moving.
local Players, RunService = game:GetService("Players"), game:GetService("RunService")
local plr = Players.LocalPlayer
local MAX, SWEEP = 180, 240 -- top speed on the dial, and how many degrees the dial covers

local gui = Instance.new("ScreenGui"); gui.Name = "BoatGauge"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.Enabled = false
gui.Parent = plr:WaitForChild("PlayerGui")

local SIZE = 260
local holder = Instance.new("Frame"); holder.Size = UDim2.fromOffset(SIZE, SIZE); holder.AnchorPoint = Vector2.new(1, 1)
holder.Position = UDim2.new(1, -24, 1, -24); holder.BackgroundTransparency = 1; holder.ClipsDescendants = false; holder.Parent = gui -- the whole round dial, not cut off

local dial = Instance.new("Frame"); dial.Size = UDim2.fromOffset(SIZE, SIZE); dial.BackgroundColor3 = Color3.fromRGB(58, 62, 68)
dial.BorderSizePixel = 0; dial.Parent = holder
Instance.new("UICorner", dial).CornerRadius = UDim.new(1, 0)
local rim = Instance.new("UIStroke", dial); rim.Color = Color3.fromRGB(28, 30, 33); rim.Thickness = 6; rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
local rim2 = Instance.new("Frame"); rim2.AnchorPoint = Vector2.new(0.5, 0.5); rim2.Position = UDim2.fromScale(0.5, 0.5); rim2.Size = UDim2.new(1, 14, 1, 14)
rim2.BackgroundColor3 = Color3.fromRGB(150, 156, 166); rim2.ZIndex = 0; rim2.Parent = holder -- soft silver outer ring
Instance.new("UICorner", rim2).CornerRadius = UDim.new(1, 0)
dial.ZIndex = 1
local grad = Instance.new("UIGradient", dial) -- a little light from the top, like the reference
grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 195, 205)); grad.Rotation = 90

local C0 = Vector2.new(SIZE / 2, SIZE / 2)
local function angleFor(v) return -SWEEP / 2 + SWEEP * math.clamp(v / MAX, 0, 1) end -- degrees from straight up
local function at(radius, deg) local r = math.rad(deg); return UDim2.fromOffset(C0.X + math.sin(r) * radius, C0.Y - math.cos(r) * radius) end

-- ticks: a small one every 2.5, a long one every 20 with a number
for i = 0, MAX / 2.5 do
	local v = i * 2.5
	local major = v % 20 == 0
	local t = Instance.new("Frame"); t.AnchorPoint = Vector2.new(0.5, 0.5); t.BorderSizePixel = 0; t.BackgroundColor3 = Color3.new(1, 1, 1)
	t.Size = UDim2.fromOffset(major and 3 or 2, major and 15 or 9)
	t.Position = at(SIZE / 2 - (major and 14 or 11), angleFor(v)); t.Rotation = angleFor(v); t.Parent = dial
	if major then
		local n = Instance.new("TextLabel"); n.AnchorPoint = Vector2.new(0.5, 0.5); n.Size = UDim2.fromOffset(40, 20); n.BackgroundTransparency = 1
		n.Position = at(SIZE / 2 - 38, angleFor(v)); n.Text = tostring(v); n.Font = Enum.Font.GothamBold; n.TextSize = 17; n.TextColor3 = Color3.new(1, 1, 1)
		n.Parent = dial
	end
end

-- R (reverse) light where the P was
local R = Instance.new("TextLabel"); R.AnchorPoint = Vector2.new(0.5, 0.5); R.Size = UDim2.fromOffset(30, 30); R.BackgroundTransparency = 1
R.Position = at(SIZE * 0.24, 50); R.Text = "R"; R.Font = Enum.Font.GothamBlack; R.TextSize = 28; R.Parent = dial
local rGlow = Instance.new("UIStroke", R); rGlow.Color = Color3.fromRGB(255, 160, 60); rGlow.Thickness = 0
local function setR(on)
	R.TextColor3 = on and Color3.fromRGB(255, 120, 30) or Color3.fromRGB(90, 70, 55)
	R.TextTransparency = on and 0 or 0.35
	rGlow.Thickness = on and 1.5 or 0; rGlow.Transparency = on and 0.4 or 1
end
setR(false)

local label = Instance.new("TextLabel"); label.AnchorPoint = Vector2.new(0.5, 0.5); label.Size = UDim2.fromOffset(80, 26); label.BackgroundTransparency = 1
label.Position = UDim2.fromOffset(C0.X, C0.Y + 34); label.Text = "SPS"; label.Font = Enum.Font.GothamBold; label.TextSize = 22
label.TextColor3 = Color3.new(1, 1, 1); label.Parent = dial

-- needle: a red bar that turns around the centre, with a white cap
local pivot = Instance.new("Frame"); pivot.AnchorPoint = Vector2.new(0.5, 0.5); pivot.Size = UDim2.fromOffset(SIZE * 0.84, SIZE * 0.84)
pivot.Position = UDim2.fromOffset(C0.X, C0.Y); pivot.BackgroundTransparency = 1; pivot.Parent = dial
local needle = Instance.new("Frame"); needle.AnchorPoint = Vector2.new(0.5, 1); needle.Size = UDim2.new(0, 5, 0.5, 0)
needle.Position = UDim2.fromScale(0.5, 0.5); needle.BackgroundColor3 = Color3.fromRGB(220, 20, 20); needle.BorderSizePixel = 0; needle.Parent = pivot
Instance.new("UICorner", needle).CornerRadius = UDim.new(1, 0)
local cap = Instance.new("Frame"); cap.AnchorPoint = Vector2.new(0.5, 0.5); cap.Size = UDim2.fromOffset(24, 24); cap.Position = UDim2.fromOffset(C0.X, C0.Y)
cap.BackgroundColor3 = Color3.fromRGB(235, 235, 235); cap.BorderSizePixel = 0; cap.Parent = dial
Instance.new("UICorner", cap).CornerRadius = UDim.new(1, 0)

local shown = 0
RunService.RenderStepped:Connect(function(dt)
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local boat = seat and seat:IsA("VehicleSeat") and seat.Parent
	local hull = boat and boat.PrimaryPart
	if not hull or hull.Name ~= "Hull" then gui.Enabled = false; shown = 0; return end
	gui.Enabled = true
	local v = hull.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	shown += (speed - shown) * math.min(1, dt * 8)
	pivot.Rotation = angleFor(shown)
	setR(seat.ThrottleFloat < -0.1) -- reverse is selected (S / back), not just moving
end)
