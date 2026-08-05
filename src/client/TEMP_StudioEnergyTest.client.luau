-- TEMPORARY STUDIO-ONLY TESTING TOOL
-- Delete this file together with TEMP_StudioEnergyTest.server.luau after Studio testing.

local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GameConstants = require(ReplicatedStorage:WaitForChild("GameConstants"))
local remotes = ReplicatedStorage:WaitForChild(GameConstants.RemotesFolderName)
local grantEnergy = remotes:WaitForChild("TEMP_StudioGrantEnergy") :: RemoteEvent
local spawnCreature = remotes:WaitForChild("TEMP_StudioSpawnCreature") :: RemoteEvent
local resetProfile = remotes:WaitForChild("TEMP_StudioResetProfile") :: RemoteEvent

print(
	"[STUDIO TEST] Press T for 3,000,000,000 Energy; Y to spawn a creature; R to reset profile"
)

UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
	if gameProcessedEvent or UserInputService:GetFocusedTextBox() then
		return
	end

	if input.KeyCode == Enum.KeyCode.T then
		grantEnergy:FireServer()
	elseif input.KeyCode == Enum.KeyCode.Y then
		spawnCreature:FireServer()
	elseif input.KeyCode == Enum.KeyCode.R then
		resetProfile:FireServer()
	end
end)
