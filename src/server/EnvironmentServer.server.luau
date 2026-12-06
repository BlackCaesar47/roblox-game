-- Script (ServerScriptService.Server.EnvironmentServer)
-- Day/night cycle and weather (Clear -> Rain or Acid Rain -> Clear ...).
-- The current weather is stored on ReplicatedStorage as the attribute "Weather".
local RS, Lighting, TS, RunService = game:GetService("ReplicatedStorage"), game:GetService("Lighting"), game:GetService("TweenService"), game:GetService("RunService")
local C = require(RS:WaitForChild("Shared"):WaitForChild("MiningConfig"))

-- ===== Day / night =====
Lighting.ClockTime = 9
local hoursPerSecond = 24 / C.DayLength
task.spawn(function()
	while true do
		local dt = task.wait(0.25)
		Lighting.ClockTime = (Lighting.ClockTime + dt * hoursPerSecond) % 24
	end
end)

-- ===== Weather =====
local looks = {
	Clear    = {Brightness = 2,   Density = 0.3,  Haze = 1.2, AtmColor = Color3.fromRGB(255, 200, 170), Tint = Color3.fromRGB(255, 240, 230), Cover = 0.55},
	Rain     = {Brightness = 1.2, Density = 0.45, Haze = 2.5, AtmColor = Color3.fromRGB(150, 160, 180), Tint = Color3.fromRGB(210, 220, 235), Cover = 0.9},
	AcidRain = {Brightness = 1.0, Density = 0.5,  Haze = 3,   AtmColor = Color3.fromRGB(150, 200, 110), Tint = Color3.fromRGB(200, 255, 190), Cover = 0.95},
}
local function setWeather(id, seconds)
	RS:SetAttribute("Weather", id)
	RS:SetAttribute("WeatherEnds", os.time() + seconds)
	local look = looks[id]
	local info = TweenInfo.new(8)
	TS:Create(Lighting, info, {Brightness = look.Brightness}):Play()
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then TS:Create(atm, info, {Density = look.Density, Haze = look.Haze, Color = look.AtmColor}):Play() end
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if cc then TS:Create(cc, info, {TintColor = look.Tint}):Play() end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then TS:Create(clouds, info, {Cover = look.Cover}):Play() end
end

task.spawn(function()
	setWeather("Clear", 60)
	task.wait(60)
	while true do
		-- pick rain or acid rain by weight
		local total = C.Weather.Rain.Weight + C.Weather.AcidRain.Weight
		local id = math.random() * total < C.Weather.Rain.Weight and "Rain" or "AcidRain"
		local w = C.Weather[id]
		local dur = math.random(w.Duration[1], w.Duration[2])
		setWeather(id, dur); task.wait(dur)
		local clear = math.random(C.ClearDuration[1], C.ClearDuration[2])
		setWeather("Clear", clear); task.wait(clear)
	end
end)
