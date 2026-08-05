-- TEMPORARY STUDIO-ONLY TESTING TOOL
-- Delete this file together with TEMP_StudioEnergyTest.client.luau after Studio testing.

local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local GameConstants = require(ReplicatedStorage:WaitForChild("GameConstants"))
local CreatureService = require(script.Parent:WaitForChild("CreatureService"))
local PlanetService = require(script.Parent:WaitForChild("PlanetService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local TEST_ENERGY_AMOUNT = 3_000_000_000
local REQUEST_COOLDOWN = 0.75

local remotes = ReplicatedStorage:WaitForChild(GameConstants.RemotesFolderName)
local stateUpdate = remotes:WaitForChild("StateUpdate") :: RemoteEvent
local feedback = remotes:WaitForChild("Feedback") :: RemoteEvent

local testRemote = remotes:FindFirstChild("TEMP_StudioGrantEnergy")
if testRemote and not testRemote:IsA("RemoteEvent") then
	testRemote:Destroy()
	testRemote = nil
end

if not testRemote then
	testRemote = Instance.new("RemoteEvent")
	testRemote.Name = "TEMP_StudioGrantEnergy"
	testRemote.Parent = remotes
end

local grantEnergy = testRemote :: RemoteEvent
local lastRequestByPlayer: { [Player]: number } = {}

local creatureTestRemote = remotes:FindFirstChild("TEMP_StudioSpawnCreature")
if creatureTestRemote and not creatureTestRemote:IsA("RemoteEvent") then
	creatureTestRemote:Destroy()
	creatureTestRemote = nil
end

if not creatureTestRemote then
	creatureTestRemote = Instance.new("RemoteEvent")
	creatureTestRemote.Name = "TEMP_StudioSpawnCreature"
	creatureTestRemote.Parent = remotes
end

local spawnCreature = creatureTestRemote :: RemoteEvent
local lastCreatureRequestByPlayer: { [Player]: number } = {}

local resetTestRemote = remotes:FindFirstChild("TEMP_StudioResetProfile")
if resetTestRemote and not resetTestRemote:IsA("RemoteEvent") then
	resetTestRemote:Destroy()
	resetTestRemote = nil
end

if not resetTestRemote then
	resetTestRemote = Instance.new("RemoteEvent")
	resetTestRemote.Name = "TEMP_StudioResetProfile"
	resetTestRemote.Parent = remotes
end

local resetProfileRemote = resetTestRemote :: RemoteEvent
local mainScript = script.Parent:WaitForChild("Main")
local resetProfile = mainScript:WaitForChild("TEMP_StudioResetProfile") :: BindableFunction
local lastResetRequestByPlayer: { [Player]: number } = {}
local resetInProgressByPlayer: { [Player]: boolean } = {}

Players.PlayerRemoving:Connect(function(player)
	lastRequestByPlayer[player] = nil
	lastCreatureRequestByPlayer[player] = nil
	lastResetRequestByPlayer[player] = nil
	resetInProgressByPlayer[player] = nil
end)

grantEnergy.OnServerEvent:Connect(function(player)
	if resetInProgressByPlayer[player] then
		return
	end

	local now = os.clock()
	local lastRequest = lastRequestByPlayer[player]
	if lastRequest and now - lastRequest < REQUEST_COOLDOWN then
		return
	end
	lastRequestByPlayer[player] = now

	if not PlayerDataService.Has(player) then
		return
	end

	local snapshot, progressChanges =
		PlayerDataService.AddEnergy(player, TEST_ENERGY_AMOUNT)
	if not snapshot then
		return
	end

	PlanetService.UpdateUpgradeTerminal(player, snapshot)
	stateUpdate:FireClient(player, snapshot)
	feedback:FireClient(player, {
		Kind = "Notice",
		Message = "STUDIO TEST: +3B Energy",
	})
	if progressChanges and progressChanges.DailyCompleted then
		task.delay(0.3, function()
			if player.Parent == Players then
				feedback:FireClient(player, {
					Kind = "QuestComplete",
				})
			end
		end)
	end

	print(string.format("[STUDIO TEST] Granted 3,000,000,000 Energy to %s", player.Name))
end)

spawnCreature.OnServerEvent:Connect(function(player)
	if resetInProgressByPlayer[player] then
		return
	end

	local now = os.clock()
	local lastRequest = lastCreatureRequestByPlayer[player]
	if lastRequest and now - lastRequest < REQUEST_COOLDOWN then
		return
	end
	lastCreatureRequestByPlayer[player] = now

	local spawned, spawnError = CreatureService.TrySpawn(player)
	if spawned then
		feedback:FireClient(player, {
			Kind = "Notice",
			Message = "STUDIO TEST: Creature spawned",
		})
		print(string.format("[STUDIO TEST] Spawned an eligible creature for %s", player.Name))
		return
	end

	local message = if spawnError == "AtCapacity"
		then "STUDIO TEST: Maximum 3 active creatures"
		elseif spawnError == "NoEligibleCreatures"
		then "STUDIO TEST: Buy an upgrade first"
		else "STUDIO TEST: Creature spawn unavailable"
	feedback:FireClient(player, {
		Kind = "Notice",
		Message = message,
	})
end)

resetProfileRemote.OnServerEvent:Connect(function(player)
	if resetInProgressByPlayer[player] then
		return
	end

	local now = os.clock()
	local lastRequest = lastResetRequestByPlayer[player]
	if lastRequest and now - lastRequest < REQUEST_COOLDOWN then
		return
	end
	lastResetRequestByPlayer[player] = now

	if not PlayerDataService.Has(player) then
		return
	end

	resetInProgressByPlayer[player] = true
	local invokeSuccess, resetSuccess, resetError = pcall(function()
		return resetProfile:Invoke(player)
	end)
	resetInProgressByPlayer[player] = nil
	if not invokeSuccess or not resetSuccess then
		feedback:FireClient(player, {
			Kind = "Notice",
			Message = "STUDIO TEST: Profile reset failed",
		})
		warn(
			string.format(
				"[STUDIO TEST] Profile reset failed for %s: %s",
				player.Name,
				tostring(if invokeSuccess then resetError else resetSuccess)
			)
		)
		return
	end

	feedback:FireClient(player, {
		Kind = "Notice",
		Message = "STUDIO TEST: Profile reset successfully",
	})
	print("[STUDIO TEST] Profile reset successfully")
end)
