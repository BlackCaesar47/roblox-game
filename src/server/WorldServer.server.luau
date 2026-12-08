-- Script (ServerScriptService.Server.WorldServer)
-- If the world was already built into the place in Studio (see WorldBuilder), use it as it is.
-- Otherwise build it now, when the game starts.
local B = require(script.Parent:WaitForChild("WorldBuilder"))
local world = workspace:FindFirstChild("MiningWorld")
if world and world:GetAttribute("Prebuilt") then
	require(script.Parent:WaitForChild("PickaxeStands")).Build() -- adds new stands to an older saved world
	world:SetAttribute("Ready", true)
else
	B.Build()
end
