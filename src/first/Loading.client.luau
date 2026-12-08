-- LocalScript (ReplicatedFirst.Loading)
-- The loading screen: shows while the islands are built, then fades away.
local Players, RF, TS, RS, CP = game:GetService("Players"), game:GetService("ReplicatedFirst"), game:GetService("TweenService"), game:GetService("ReplicatedStorage"), game:GetService("ContentProvider")
local plr = Players.LocalPlayer
RF:RemoveDefaultLoadingScreen()

local gui = Instance.new("ScreenGui"); gui.Name = "LoadingScreen"; gui.IgnoreGuiInset = true; gui.DisplayOrder = 100; gui.ResetOnSpawn = false
gui.Parent = plr:WaitForChild("PlayerGui")

local bg = Instance.new("Frame"); bg.Size = UDim2.fromScale(1, 1); bg.BackgroundColor3 = Color3.fromRGB(20, 24, 40); bg.Parent = gui
local grad = Instance.new("UIGradient"); grad.Rotation = 90
grad.Color = ColorSequence.new({ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 160, 120)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(120, 90, 170)), ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 40, 80))})
grad.Parent = bg

-- floating glowing crystals in the background
for k = 1, 26 do
	local s = math.random(6, 16)
	local c = Instance.new("Frame"); c.Size = UDim2.fromOffset(s, s); c.Rotation = 45; c.BorderSizePixel = 0
	c.Position = UDim2.fromScale(math.random(), math.random() * 0.4 + 0.6)
	c.BackgroundColor3 = ({Color3.fromRGB(120, 230, 255), Color3.fromRGB(255, 140, 200), Color3.fromRGB(255, 220, 120), Color3.fromRGB(170, 120, 255)})[k % 4 + 1]
	c.BackgroundTransparency = 0.3; c.Parent = bg
	task.spawn(function()
		while c.Parent do
			local t = TS:Create(c, TweenInfo.new(math.random(5, 9), Enum.EasingStyle.Sine), {Position = UDim2.fromScale(c.Position.X.Scale + (math.random() - 0.5) * 0.1, -0.05), Rotation = c.Rotation + 180})
			t:Play(); t.Completed:Wait()
			c.Position = UDim2.fromScale(math.random(), 1.05)
		end
	end)
end

local titleText = Instance.new("TextLabel"); titleText.Size = UDim2.new(1, 0, 0, 90); titleText.Position = UDim2.fromScale(0, 0.28); titleText.BackgroundTransparency = 1
titleText.Text = "CHILL MINER"; titleText.Font = Enum.Font.GothamBlack; titleText.TextSize = 72; titleText.TextColor3 = Color3.new(1, 1, 1); titleText.TextStrokeTransparency = 0.6; titleText.Parent = bg
local sub = Instance.new("TextLabel"); sub.Size = UDim2.new(1, 0, 0, 30); sub.Position = UDim2.fromScale(0, 0.28); sub.AnchorPoint = Vector2.new(0, -3); sub.BackgroundTransparency = 1
sub.Text = "mine · sail · relax"; sub.Font = Enum.Font.GothamBold; sub.TextSize = 22; sub.TextColor3 = Color3.fromRGB(255, 230, 200); sub.Parent = bg

local pick = Instance.new("TextLabel"); pick.Size = UDim2.fromOffset(90, 90); pick.AnchorPoint = Vector2.new(0.5, 0.5); pick.Position = UDim2.fromScale(0.5, 0.58)
pick.BackgroundTransparency = 1; pick.Text = "⛏"; pick.TextScaled = true; pick.Font = Enum.Font.GothamBold; pick.Parent = bg
task.spawn(function()
	while pick.Parent do
		local a = TS:Create(pick, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = -35}); a:Play(); a.Completed:Wait()
		local b = TS:Create(pick, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Rotation = 25}); b:Play(); b.Completed:Wait()
		task.wait(0.35)
	end
end)

local barBg = Instance.new("Frame"); barBg.Size = UDim2.fromOffset(420, 14); barBg.AnchorPoint = Vector2.new(0.5, 0); barBg.Position = UDim2.fromScale(0.5, 0.7)
barBg.BackgroundColor3 = Color3.fromRGB(20, 22, 30); barBg.BackgroundTransparency = 0.3; barBg.Parent = bg
Instance.new("UICorner", barBg).CornerRadius = UDim.new(0, 7)
local fill = Instance.new("Frame"); fill.Size = UDim2.fromScale(0, 1); fill.BackgroundColor3 = Color3.fromRGB(255, 215, 100); fill.Parent = barBg
Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 7)
local status = Instance.new("TextLabel"); status.Size = UDim2.new(1, 0, 0, 24); status.Position = UDim2.fromScale(0, 0.7); status.AnchorPoint = Vector2.new(0, -1); status.BackgroundTransparency = 1
status.Text = "Loading..."; status.Font = Enum.Font.GothamBold; status.TextSize = 16; status.TextColor3 = Color3.fromRGB(230, 230, 240); status.Parent = bg

local tips = {
	"Tip: rain makes Wet ores worth 2x. Acid rain makes them 4x!",
	"Tip: ⭐ favorite an ore so Sell All keeps it.",
	"Tip: talk to the Spawn Keeper to respawn on that island.",
	"Tip: better pickaxes mine more ores and find rarer ones.",
	"Tip: collect every ore and fragment of an island for a Relic.",
	"Tip: watch for island events — meteors, treasure and crystal blooms.",
}
local tip = Instance.new("TextLabel"); tip.Size = UDim2.new(1, 0, 0, 24); tip.Position = UDim2.fromScale(0, 0.86); tip.BackgroundTransparency = 1
tip.Text = tips[math.random(#tips)]; tip.Font = Enum.Font.Gotham; tip.TextSize = 16; tip.TextColor3 = Color3.fromRGB(220, 220, 235); tip.Parent = bg
task.spawn(function() while tip.Parent do task.wait(3.5); tip.Text = tips[math.random(#tips)] end end)

local function setProgress(p, text)
	TS:Create(fill, TweenInfo.new(0.4), {Size = UDim2.fromScale(p, 1)}):Play()
	status.Text = text
end

local start = os.clock()
setProgress(0.15, "Connecting...")
if not game:IsLoaded() then game.Loaded:Wait() end
setProgress(0.4, "Building the islands...")
local world = workspace:WaitForChild("MiningWorld", 60)
while world and not world:GetAttribute("Ready") and os.clock() - start < 150 do task.wait(0.2) end
setProgress(0.7, "Polishing the pickaxes...")
RS:WaitForChild("MiningRemotes", 30)
while not plr.Character and os.clock() - start < 150 do task.wait(0.2) end
setProgress(1, "Ready!")
while os.clock() - start < 3 do task.wait(0.1) end
task.wait(0.4)

for _, d in bg:GetDescendants() do
	if d:IsA("TextLabel") then TS:Create(d, TweenInfo.new(0.6), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
	elseif d:IsA("Frame") then TS:Create(d, TweenInfo.new(0.6), {BackgroundTransparency = 1}):Play() end
end
TS:Create(bg, TweenInfo.new(0.8), {BackgroundTransparency = 1}):Play()
task.wait(0.9)
gui:Destroy()
