local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConstants = require(ReplicatedStorage:WaitForChild("GameConstants"))
local QuestConfig = require(ReplicatedStorage:WaitForChild("QuestConfig"))
local UpgradeConfig = require(ReplicatedStorage:WaitForChild("UpgradeConfig"))
local CreatureService = require(script.Parent:WaitForChild("CreatureService"))
local DataPersistenceService = require(script.Parent:WaitForChild("DataPersistenceService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local PlanetService = require(script.Parent:WaitForChild("PlanetService"))
local RateLimiter = require(script.Parent:WaitForChild("RateLimiter"))

local function getOrCreateRemote(className: string, name: string): Instance
	local folder = ReplicatedStorage:FindFirstChild(GameConstants.RemotesFolderName)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = GameConstants.RemotesFolderName
		folder.Parent = ReplicatedStorage
	end

	local existing = folder:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end

	if existing then
		existing:Destroy()
	end

	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = folder
	return remote
end

local getState = getOrCreateRemote("RemoteFunction", "GetState") :: RemoteFunction
local purchaseUpgrade = getOrCreateRemote("RemoteEvent", "PurchaseUpgrade") :: RemoteEvent
local ascend = getOrCreateRemote("RemoteEvent", "Ascend") :: RemoteEvent
local buyPermanentUpgrade =
	getOrCreateRemote("RemoteEvent", "BuyPermanentUpgrade") :: RemoteEvent
local claimDailyQuest =
	getOrCreateRemote("RemoteEvent", "ClaimDailyQuest") :: RemoteEvent
local claimGoal = getOrCreateRemote("RemoteEvent", "ClaimGoal") :: RemoteEvent
local stateUpdate = getOrCreateRemote("RemoteEvent", "StateUpdate") :: RemoteEvent
local feedback = getOrCreateRemote("RemoteEvent", "Feedback") :: RemoteEvent

local characterConnections: { [Player]: RBXScriptConnection } = {}
local initializingPlayers: { [Player]: boolean } = {}
local leavingPlayers: { [Player]: boolean } = {}
local resettingPlayers: { [Player]: boolean } = {}
local criticalOperations: { [Player]: boolean } = {}
local shuttingDown = false

local function publishState(player: Player, snapshot)
	if not snapshot or player.Parent ~= Players then
		return
	end

	PlanetService.UpdateUpgradeTerminal(player, snapshot)
	stateUpdate:FireClient(player, snapshot)
end

local function publishProgressFeedback(player: Player, progressChanges)
	if not progressChanges or player.Parent ~= Players then
		return
	end
	if progressChanges.DailyCompleted then
		task.delay(0.3, function()
			if player.Parent == Players then
				feedback:FireClient(player, {
					Kind = "QuestComplete",
				})
			end
		end)
	end
	if progressChanges.GoalCompleted then
		task.delay(if progressChanges.DailyCompleted then 0.85 else 0.3, function()
			if player.Parent == Players then
				feedback:FireClient(player, {
					Kind = "GoalComplete",
				})
			end
		end)
	end
end

local function collectEnergy(player: Player)
	if
		shuttingDown
		or resettingPlayers[player]
		or criticalOperations[player]
		or not PlayerDataService.IsLoaded(player)
	then
		return
	end

	if not RateLimiter.Allow(player.UserId, "CollectEnergy", GameConstants.CoreInteractionCooldown) then
		return
	end

	if not PlanetService.IsNearCore(player, 15) then
		return
	end

	local stats = PlayerDataService.GetStats(player)
	if not stats then
		return
	end

	local reward = stats.EnergyPerInteraction
	local snapshot, progressChanges =
		PlayerDataService.AddEnergy(player, reward)
	publishState(player, snapshot)
	publishProgressFeedback(player, progressChanges)
	feedback:FireClient(player, {
		Kind = "Energy",
		Amount = reward,
	})
end

local function tryPurchase(player: Player, requireTerminalDistance: boolean)
	if
		shuttingDown
		or resettingPlayers[player]
		or criticalOperations[player]
		or not PlayerDataService.IsLoaded(player)
	then
		return
	end

	if not RateLimiter.Allow(player.UserId, "PurchaseUpgrade", GameConstants.PurchaseCooldown) then
		return
	end

	if requireTerminalDistance and not PlanetService.IsNearUpgradeTerminal(player, 15) then
		return
	end

	local success, reason, upgrade, snapshot, progressChanges =
		PlayerDataService.TryPurchaseNext(player)
	if not success then
		publishState(player, snapshot)

		if reason == "NotEnoughEnergy" then
			feedback:FireClient(player, {
				Kind = "Notice",
				Message = "Not enough Energy yet",
			})
		end
		return
	end

	local visualSuccess, visualError = pcall(function()
		PlanetService.ApplyUpgradeVisual(player, upgrade)
	end)
	if not visualSuccess then
		warn(string.format("Failed to apply upgrade visual for %s: %s", player.Name, tostring(visualError)))
	end

	publishState(player, snapshot)
	publishProgressFeedback(player, progressChanges)
	local unlockedBiome = UpgradeConfig.GetBiomeUnlockedAtLevel(upgrade.Level)
	feedback:FireClient(player, {
		Kind = "Upgrade",
		Name = upgrade.Name,
		Level = upgrade.Level,
		BiomeUnlocked = if unlockedBiome then unlockedBiome.Name else nil,
	})
end

local function startAutosave(player: Player)
	task.spawn(function()
		local initialJitter = math.abs(player.UserId) % 30
		task.wait(GameConstants.AutosaveInterval + initialJitter)

		while player.Parent == Players and not shuttingDown and PlayerDataService.IsLoaded(player) do
			local success, saveError = DataPersistenceService.SavePlayer(player, false, "Autosave")
			if not success and saveError == "SessionLost" and player.Parent == Players then
				player:Kick("Your data session changed. Please rejoin to protect your progress.")
				return
			end

			task.wait(GameConstants.AutosaveInterval)
		end
	end)
end

local function buildPlayerPlanet(player: Player)
	PlanetService.Create(player, {
		OnCoreTriggered = collectEnergy,
		OnUpgradeTriggered = function(triggeringPlayer)
			tryPurchase(triggeringPlayer, true)
		end,
	})

	local snapshot = PlayerDataService.GetSnapshot(player)
	if not snapshot then
		return nil
	end

	PlanetService.RestoreUpgradeVisuals(player, snapshot.UpgradeLevel)
	publishState(player, snapshot)

	if player.Character then
		task.defer(PlanetService.TeleportCharacter, player, player.Character)
	end

	return snapshot
end

local function startPlayerCreatures(player: Player)
	CreatureService.StartPlayer(player, function(
		discoveringPlayer,
		creature,
		isNew,
		progressChanges
	)
		if discoveringPlayer ~= player or not PlayerDataService.IsLoaded(player) then
			return
		end

		if isNew then
			publishState(player, PlayerDataService.GetSnapshot(player))
			publishProgressFeedback(player, progressChanges)
			task.spawn(function()
				local saved, saveError =
					DataPersistenceService.SaveDiscoveredCreatures(player)
				if
					not saved
					and saveError ~= "SessionNotOwned"
					and player.Parent == Players
				then
					warn(
						string.format(
							"[DataPersistence] Creature discovery save failed for UserId %d: %s",
							player.UserId,
							tostring(saveError)
						)
					)
				end
			end)
		end

		feedback:FireClient(player, {
			Kind = "Creature",
			IsNew = isNew,
			Name = creature.Name,
			Rarity = creature.Rarity,
			Biome = creature.Biome,
		})
	end)
end

local function initializePlayer(player: Player)
	if PlayerDataService.GetLoadStatus(player) ~= nil then
		return
	end

	initializingPlayers[player] = true
	PlayerDataService.BeginLoading(player)

	local loaded, loadError = DataPersistenceService.LoadPlayer(player)
	initializingPlayers[player] = nil

	if not loaded then
		if player.Parent == Players then
			player:Kick(
				"We couldn't load your data safely. Your progress was not changed. Please rejoin and try again."
			)
		end
		warn(string.format("[DataPersistence] Player %s was not initialized: %s", player.Name, tostring(loadError)))
		return
	end

	if player.Parent ~= Players or leavingPlayers[player] or shuttingDown then
		return
	end

	buildPlayerPlanet(player)

	characterConnections[player] = player.CharacterAdded:Connect(function(character)
		PlanetService.TeleportCharacter(player, character)
	end)

	startPlayerCreatures(player)
	startAutosave(player)
end

-- TEMPORARY STUDIO-ONLY PROFILE RESET COORDINATOR.
local function resetPlayerProfileForStudio(player: Player): (boolean, string?)
	if
		not RunService:IsStudio()
		or shuttingDown
		or leavingPlayers[player]
		or resettingPlayers[player]
		or criticalOperations[player]
		or player.Parent ~= Players
		or not PlayerDataService.IsLoaded(player)
	then
		return false, "ResetUnavailable"
	end

	resettingPlayers[player] = true
	CreatureService.StopPlayer(player)
	PlanetService.Destroy(player)

	local resetSuccess, resetError =
		DataPersistenceService.ResetPlayerProfileForStudio(player)
	if not resetSuccess then
		if player.Parent ~= Players or leavingPlayers[player] or shuttingDown then
			resettingPlayers[player] = nil
			return false, resetError
		end

		local restoreSuccess, restoreError = pcall(function()
			buildPlayerPlanet(player)
			startPlayerCreatures(player)
		end)
		resettingPlayers[player] = nil

		if not restoreSuccess then
			warn(
				string.format(
					"[STUDIO TEST] Failed to rebuild %s after reset error: %s",
					player.Name,
					tostring(restoreError)
				)
			)
		end
		return false, resetError
	end

	if player.Parent ~= Players or leavingPlayers[player] or shuttingDown then
		resettingPlayers[player] = nil
		return false, "PlayerLeft"
	end

	local rebuildSuccess, rebuildError = pcall(function()
		buildPlayerPlanet(player)
		startPlayerCreatures(player)
	end)
	resettingPlayers[player] = nil

	if not rebuildSuccess then
		warn(
			string.format(
				"[STUDIO TEST] Profile reset saved but planet rebuild failed for %s: %s",
				player.Name,
				tostring(rebuildError)
			)
		)
		return false, "PlanetRebuildFailed"
	end

	return true, nil
end

if RunService:IsStudio() then
	local resetProfile = Instance.new("BindableFunction")
	resetProfile.Name = "TEMP_StudioResetProfile"
	resetProfile.OnInvoke = resetPlayerProfileForStudio
	resetProfile.Parent = script
end

local function restorePlanetAfterCriticalFailure(player: Player)
	if player.Parent ~= Players or leavingPlayers[player] or shuttingDown then
		return
	end

	local restoreSuccess, restoreError = pcall(function()
		buildPlayerPlanet(player)
		startPlayerCreatures(player)
	end)
	if not restoreSuccess then
		warn(
			string.format(
				"[Ascension] Failed to restore planet for %s: %s",
				player.Name,
				tostring(restoreError)
			)
		)
	end
end

local function tryAscend(player: Player)
	if
		shuttingDown
		or leavingPlayers[player]
		or resettingPlayers[player]
		or criticalOperations[player]
		or not PlayerDataService.IsLoaded(player)
	then
		return
	end
	if not RateLimiter.Allow(player.UserId, "Ascend", 1) then
		return
	end

	local preview = PlayerDataService.GetSnapshot(player)
	if not preview or not preview.CanAscend then
		feedback:FireClient(player, {
			Kind = "Notice",
			Message = "Reach upgrade 20 before Ascending",
		})
		return
	end

	criticalOperations[player] = true
	CreatureService.StopPlayer(player)
	PlanetService.Destroy(player)

	local prepared, prepareError, reward, transaction, progressChanges =
		PlayerDataService.BeginAscension(player)
	if not prepared or not transaction then
		criticalOperations[player] = nil
		restorePlanetAfterCriticalFailure(player)
		warn(string.format("[Ascension] Preparation failed for %s: %s", player.Name, tostring(prepareError)))
		return
	end

	local saved, saveError =
		DataPersistenceService.SavePlayer(player, false, "Ascension", true)
	if not saved then
		PlayerDataService.RollbackCriticalOperation(player, transaction)
		criticalOperations[player] = nil
		restorePlanetAfterCriticalFailure(player)
		if player.Parent == Players then
			feedback:FireClient(player, {
				Kind = "Notice",
				Message = "Ascension was not saved. Nothing changed.",
			})
		end
		warn(string.format("[Ascension] Save failed for %s: %s", player.Name, tostring(saveError)))
		return
	end

	PlayerDataService.CompleteCriticalOperation(player)
	criticalOperations[player] = nil
	if player.Parent ~= Players or leavingPlayers[player] or shuttingDown then
		return
	end

	local rebuildSuccess, rebuildError = pcall(function()
		buildPlayerPlanet(player)
		startPlayerCreatures(player)
	end)
	if not rebuildSuccess then
		warn(string.format("[Ascension] Planet rebuild failed for %s: %s", player.Name, tostring(rebuildError)))
	end

	feedback:FireClient(player, {
		Kind = "Ascension",
		Reward = reward,
	})
	publishProgressFeedback(player, progressChanges)
end

local function tryBuyPermanentUpgrade(player: Player, upgradeId: any)
	if
		shuttingDown
		or leavingPlayers[player]
		or resettingPlayers[player]
		or criticalOperations[player]
		or not PlayerDataService.IsLoaded(player)
		or type(upgradeId) ~= "string"
	then
		return
	end
	if not RateLimiter.Allow(player.UserId, "BuyPermanentUpgrade", 0.5) then
		return
	end

	criticalOperations[player] = true
	local prepared, reason, upgrade, cost, transaction, progressChanges =
		PlayerDataService.BeginPermanentUpgradePurchase(player, upgradeId)
	if not prepared or not transaction then
		criticalOperations[player] = nil
		local message = if reason == "NotEnoughStardust"
			then "Not enough Stardust"
			elseif reason == "MaxLevel"
			then "Permanent upgrade is already MAX"
			else "Permanent upgrade unavailable"
		feedback:FireClient(player, {
			Kind = "Notice",
			Message = message,
		})
		return
	end

	local saved, saveError =
		DataPersistenceService.SavePlayer(player, false, "PermanentUpgrade", true)
	if not saved then
		PlayerDataService.RollbackCriticalOperation(player, transaction)
		criticalOperations[player] = nil
		if player.Parent == Players then
			feedback:FireClient(player, {
				Kind = "Notice",
				Message = "Purchase was not saved. Stardust was restored.",
			})
		end
		warn(
			string.format(
				"[Ascension] Permanent upgrade save failed for %s: %s",
				player.Name,
				tostring(saveError)
			)
		)
		return
	end

	PlayerDataService.CompleteCriticalOperation(player)
	criticalOperations[player] = nil
	if player.Parent ~= Players or leavingPlayers[player] or shuttingDown then
		return
	end
	local snapshot = PlayerDataService.GetSnapshot(player)
	publishState(player, snapshot)
	feedback:FireClient(player, {
		Kind = "PermanentUpgrade",
		Name = upgrade.Name,
		Level = snapshot.PermanentUpgrades[upgrade.Id],
		Cost = cost,
	})
	publishProgressFeedback(player, progressChanges)
end

local function refreshDailyQuests(player: Player, showFeedback: boolean): boolean
	if
		shuttingDown
		or leavingPlayers[player]
		or resettingPlayers[player]
		or criticalOperations[player]
		or not PlayerDataService.IsLoaded(player)
	then
		return false
	end

	criticalOperations[player] = true
	local prepared, reason, transaction =
		PlayerDataService.BeginDailyQuestRefresh(
			player,
			QuestConfig.GetCurrentUtcDay()
		)
	if not prepared or not transaction then
		criticalOperations[player] = nil
		return reason == "NoChange"
	end

	local saved, saveError =
		DataPersistenceService.SavePlayer(player, false, "DailyQuestReset", true)
	if not saved then
		PlayerDataService.RollbackCriticalOperation(player, transaction)
		criticalOperations[player] = nil
		warn(
			string.format(
				"[Quests] Daily reset save failed for %s: %s",
				player.Name,
				tostring(saveError)
			)
		)
		return false
	end

	PlayerDataService.CompleteCriticalOperation(player)
	criticalOperations[player] = nil
	if player.Parent ~= Players or leavingPlayers[player] or shuttingDown then
		return true
	end

	publishState(player, PlayerDataService.GetSnapshot(player))
	if showFeedback then
		feedback:FireClient(player, {
			Kind = "Notice",
			Message = "DAILY MISSIONS REFRESHED",
		})
	end
	return true
end

local function tryClaimDailyQuest(player: Player, slot: any)
	if
		shuttingDown
		or leavingPlayers[player]
		or resettingPlayers[player]
		or criticalOperations[player]
		or not PlayerDataService.IsLoaded(player)
		or type(slot) ~= "number"
	then
		return
	end
	if not RateLimiter.Allow(player.UserId, "ClaimDailyQuest", 0.5) then
		return
	end

	criticalOperations[player] = true
	local prepared, reason, quest, transaction =
		PlayerDataService.BeginDailyQuestClaim(
			player,
			slot,
			QuestConfig.GetCurrentUtcDay()
		)
	if not prepared or not transaction then
		criticalOperations[player] = nil
		if reason == "DailyExpired" then
			refreshDailyQuests(player, true)
		elseif player.Parent == Players then
			local message = if reason == "AlreadyClaimed"
				then "Mission already claimed"
				elseif reason == "NotComplete"
				then "Mission is not complete yet"
				else "Mission claim unavailable"
			feedback:FireClient(player, {
				Kind = "Notice",
				Message = message,
			})
		end
		return
	end

	local saved, saveError =
		DataPersistenceService.SavePlayer(player, false, "DailyQuestClaim", true)
	if not saved then
		PlayerDataService.RollbackCriticalOperation(player, transaction)
		criticalOperations[player] = nil
		if player.Parent == Players then
			feedback:FireClient(player, {
				Kind = "Notice",
				Message = "Claim was not saved. Reward was not granted.",
			})
		end
		warn(
			string.format(
				"[Quests] Daily claim save failed for %s: %s",
				player.Name,
				tostring(saveError)
			)
		)
		return
	end

	PlayerDataService.CompleteCriticalOperation(player)
	criticalOperations[player] = nil
	if player.Parent ~= Players or leavingPlayers[player] or shuttingDown then
		return
	end

	publishState(player, PlayerDataService.GetSnapshot(player))
	feedback:FireClient(player, {
		Kind = "QuestClaimed",
		RewardType = quest.Reward.Type,
		Amount = quest.Reward.Amount,
	})
end

local function tryClaimGoal(player: Player, goalId: any)
	if
		shuttingDown
		or leavingPlayers[player]
		or resettingPlayers[player]
		or criticalOperations[player]
		or not PlayerDataService.IsLoaded(player)
		or type(goalId) ~= "string"
	then
		return
	end
	if not RateLimiter.Allow(player.UserId, "ClaimGoal", 0.5) then
		return
	end

	criticalOperations[player] = true
	local prepared, reason, goal, transaction =
		PlayerDataService.BeginGoalClaim(player, goalId)
	if not prepared or not transaction then
		criticalOperations[player] = nil
		if player.Parent == Players then
			local message = if reason == "AlreadyClaimed"
				then "Goal already claimed"
				elseif reason == "NotComplete"
				then "Goal is not complete yet"
				else "Goal claim unavailable"
			feedback:FireClient(player, {
				Kind = "Notice",
				Message = message,
			})
		end
		return
	end

	local saved, saveError =
		DataPersistenceService.SavePlayer(player, false, "GoalClaim", true)
	if not saved then
		PlayerDataService.RollbackCriticalOperation(player, transaction)
		criticalOperations[player] = nil
		if player.Parent == Players then
			feedback:FireClient(player, {
				Kind = "Notice",
				Message = "Claim was not saved. Reward was not granted.",
			})
		end
		warn(
			string.format(
				"[Quests] Goal claim save failed for %s: %s",
				player.Name,
				tostring(saveError)
			)
		)
		return
	end

	PlayerDataService.CompleteCriticalOperation(player)
	criticalOperations[player] = nil
	if player.Parent ~= Players or leavingPlayers[player] or shuttingDown then
		return
	end

	publishState(player, PlayerDataService.GetSnapshot(player))
	feedback:FireClient(player, {
		Kind = "QuestClaimed",
		RewardType = goal.Reward.Type,
		Amount = goal.Reward.Amount,
	})
end

local function removePlayer(player: Player)
	leavingPlayers[player] = true
	resettingPlayers[player] = nil
	criticalOperations[player] = nil

	while initializingPlayers[player] do
		task.wait(0.1)
	end

	local connection = characterConnections[player]
	if connection then
		connection:Disconnect()
		characterConnections[player] = nil
	end

	CreatureService.StopPlayer(player)
	PlanetService.Destroy(player)

	if PlayerDataService.IsLoaded(player) then
		local success, saveError = DataPersistenceService.SavePlayer(player, true, "PlayerRemoving")
		if not success and saveError ~= "SessionNotOwned" then
			warn(
				string.format(
					"[DataPersistence] Final PlayerRemoving save failed for UserId %d: %s",
					player.UserId,
					tostring(saveError)
				)
			)
		end
	end

	DataPersistenceService.ForgetPlayer(player)
	PlayerDataService.Destroy(player)
	RateLimiter.Clear(player.UserId)
	leavingPlayers[player] = nil
end

getState.OnServerInvoke = function(player)
	if not RateLimiter.Allow(player.UserId, "GetState", GameConstants.StateRequestCooldown) then
		return nil
	end

	return PlayerDataService.GetSnapshot(player)
end

purchaseUpgrade.OnServerEvent:Connect(function(player)
	tryPurchase(player, false)
end)

ascend.OnServerEvent:Connect(tryAscend)
buyPermanentUpgrade.OnServerEvent:Connect(tryBuyPermanentUpgrade)
claimDailyQuest.OnServerEvent:Connect(tryClaimDailyQuest)
claimGoal.OnServerEvent:Connect(tryClaimGoal)

Players.PlayerAdded:Connect(initializePlayer)
Players.PlayerRemoving:Connect(removePlayer)

for _, player in Players:GetPlayers() do
	task.spawn(initializePlayer, player)
end

task.spawn(function()
	while not shuttingDown do
		task.wait(1)

		for _, player in Players:GetPlayers() do
			local stats = PlayerDataService.GetStats(player)
			if
				not resettingPlayers[player]
				and not criticalOperations[player]
				and stats
				and stats.EnergyPerSecond > 0
			then
				local snapshot, progressChanges =
					PlayerDataService.AddEnergy(player, stats.EnergyPerSecond)
				publishState(player, snapshot)
				publishProgressFeedback(player, progressChanges)
			end
		end
	end
end)

-- One server-wide UTC scheduler; no 24-hour timer is created per player.
task.spawn(function()
	while not shuttingDown do
		local now = os.time()
		local currentDay = QuestConfig.GetCurrentUtcDay(now)
		local nextUtcDayTimestamp = (currentDay + 1) * 86_400
		task.wait(math.max(1, nextUtcDayTimestamp - now + 1))

		if shuttingDown then
			break
		end
		for _, player in Players:GetPlayers() do
			task.spawn(function()
				for attempt = 1, 5 do
					if refreshDailyQuests(player, true) then
						return
					end
					if attempt < 5 then
						task.wait(2)
					end
				end
			end)
		end
	end
end)

game:BindToClose(function()
	shuttingDown = true

	local playersToSave = Players:GetPlayers()
	local remaining = #playersToSave
	if remaining == 0 then
		return
	end

	for _, player in playersToSave do
		CreatureService.StopPlayer(player)
		task.spawn(function()
			while initializingPlayers[player] do
				task.wait(0.1)
			end

			if PlayerDataService.IsLoaded(player) then
				local success, saveError = DataPersistenceService.SavePlayer(player, true, "BindToClose")
				if not success and saveError ~= "SessionNotOwned" then
					warn(
						string.format(
							"[DataPersistence] BindToClose save failed for UserId %d: %s",
							player.UserId,
							tostring(saveError)
						)
					)
				end
			end

			remaining -= 1
		end)
	end

	local deadline = os.clock() + 25
	while remaining > 0 and os.clock() < deadline do
		task.wait(0.1)
	end

	if remaining > 0 then
		warn(string.format("[DataPersistence] BindToClose timed out with %d save(s) unfinished", remaining))
	end
end)
