local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Version = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Version"))

print(("[Claude] player side running, version %d"):format(Version.number))
