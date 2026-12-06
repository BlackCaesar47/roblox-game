-- Test block: a glowing spinning cube with a sign showing the code version.
-- If you see it when you press Play, Claude's code reached the laptop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Version = require(ReplicatedStorage.Shared.Version)

local cube = Instance.new("Part")
cube.Name = "ClaudeTestCube"
cube.Size = Vector3.new(6, 6, 6)
cube.Anchored = true
cube.CanCollide = false
cube.Material = Enum.Material.Neon
cube.Color = Color3.fromRGB(0, 200, 255)
cube.CFrame = CFrame.new(0, 10, -20)
cube.Parent = workspace

local sign = Instance.new("BillboardGui")
sign.Size = UDim2.fromOffset(400, 80)
sign.StudsOffset = Vector3.new(0, 6, 0)
sign.AlwaysOnTop = true
sign.Parent = cube

local label = Instance.new("TextLabel")
label.Size = UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.TextScaled = true
label.Font = Enum.Font.GothamBold
label.TextColor3 = Color3.new(1, 1, 1)
label.TextStrokeTransparency = 0
label.Text = ("Version %d\n%s"):format(Version.number, Version.note)
label.Parent = sign

local base = cube.CFrame
local angle = 0
RunService.Heartbeat:Connect(function(dt)
	angle += dt
	cube.CFrame = base * CFrame.Angles(0, angle, angle * 0.5)
end)

print(("[Claude] version %d loaded"):format(Version.number))
