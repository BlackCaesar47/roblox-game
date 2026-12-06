-- LocalScript (StarterPlayerScripts.Client.Weather)
-- Rain (blue) and acid rain (green) falling around the camera.
local RS, RunService = game:GetService("ReplicatedStorage"), game:GetService("RunService")
local cam = workspace.CurrentCamera

local cloud = Instance.new("Part")
cloud.Name = "RainCloud"; cloud.Anchored, cloud.CanCollide, cloud.CanQuery, cloud.CanTouch = true, false, false, false
cloud.Transparency = 1; cloud.Size = Vector3.new(140, 1, 140); cloud.Parent = workspace

local rain = Instance.new("ParticleEmitter")
rain.EmissionDirection = Enum.NormalId.Bottom
rain.Orientation = Enum.ParticleOrientation.VelocityParallel
rain.Speed = NumberRange.new(90, 110)
rain.Lifetime = NumberRange.new(0.8, 1)
rain.Size = NumberSequence.new(0.12)
rain.Squash = NumberSequence.new(3)
rain.Transparency = NumberSequence.new(0.35)
rain.LightInfluence = 0.6
rain.Rate = 0
rain.Parent = cloud

local splash = Instance.new("ParticleEmitter") -- faint mist near the ground
splash.Speed = NumberRange.new(1, 3); splash.Lifetime = NumberRange.new(1.5, 2.5)
splash.Size = NumberSequence.new(6, 12); splash.Transparency = NumberSequence.new(0.85, 1)
splash.Rate = 0; splash.Parent = cloud

local function apply()
	local id = RS:GetAttribute("Weather") or "Clear"
	if id == "Rain" then
		rain.Color = ColorSequence.new(Color3.fromRGB(190, 215, 255)); rain.Rate = 700
		splash.Color = ColorSequence.new(Color3.fromRGB(200, 210, 230)); splash.Rate = 8
	elseif id == "AcidRain" then
		rain.Color = ColorSequence.new(Color3.fromRGB(160, 255, 90)); rain.Rate = 600
		splash.Color = ColorSequence.new(Color3.fromRGB(170, 255, 120)); splash.Rate = 10
	else
		rain.Rate = 0; splash.Rate = 0
	end
end
RS:GetAttributeChangedSignal("Weather"):Connect(apply); apply()

RunService.RenderStepped:Connect(function()
	local p = cam.CFrame.Position
	cloud.CFrame = CFrame.new(p.X, p.Y + 45, p.Z)
end)
