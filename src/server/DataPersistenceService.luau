local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AscensionConfig = require(ReplicatedStorage:WaitForChild("AscensionConfig"))
local CreatureConfig = require(ReplicatedStorage:WaitForChild("CreatureConfig"))
local GameConstants = require(ReplicatedStorage:WaitForChild("GameConstants"))
local QuestConfig = require(ReplicatedStorage:WaitForChild("QuestConfig"))
local UpgradeConfig = require(ReplicatedStorage:WaitForChild("UpgradeConfig"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))

local playerDataStore = DataStoreService:GetDataStore(GameConstants.DataStoreName)

local IS_STUDIO = RunService:IsStudio()
local SESSION_MODE = if IS_STUDIO then "Studio" else "Live"
local STUDIO_SESSION_LOCK_TIMEOUT = 15
local STUDIO_SESSION_HEARTBEAT_INTERVAL = 4
local STUDIO_SESSION_RECOVERY_MAX_WAIT = 20

local sessionId = string.format("%s:%s", game.JobId, HttpService:GenerateGUID(false))

local sessionsOwned: { [Player]: boolean } = {}
local saveInFlight: { [Player]: boolean } = {}

local DataPersistenceService = {}

local function getKey(player: Player): string
	return GameConstants.DataStoreKeyPrefix .. tostring(player.UserId)
end

local function countDiscoveredCreatures(discoveredCreatures: { [string]: boolean }): number
	local count = 0
	for _, isDiscovered in discoveredCreatures do
		if isDiscovered then
			count += 1
		end
	end
	return count
end

local function getDefaultState(userId: number, utcDay: number): PlayerDataService.PlayerState
	local state: PlayerDataService.PlayerState = {
		Energy = GameConstants.InitialState.Energy,
		UpgradeLevel = GameConstants.InitialState.UpgradeLevel,
		TotalEnergyEarned = GameConstants.InitialState.TotalEnergyEarned,
		DiscoveredCreatures = {},
		Stardust = GameConstants.InitialState.Stardust,
		AscensionCount = GameConstants.InitialState.AscensionCount,
		HighestUpgradeLevelReached =
			GameConstants.InitialState.HighestUpgradeLevelReached,
		PermanentUpgrades = AscensionConfig.GetDefaultPermanentUpgrades(),
		DailyQuestDay = utcDay,
		DailyQuests = {},
		DailyQuestProgress = {},
		DailyQuestClaimed = {},
		CompletedGoals = {},
		ClaimedGoals = {},
	}
	state.DailyQuests =
		QuestConfig.GenerateDailyQuestIds(state, userId, utcDay)
	for slot, questId in state.DailyQuests do
		state.DailyQuestProgress[slot] =
			QuestConfig.GetInitialDailyProgress(questId, state)
		state.DailyQuestClaimed[slot] = false
	end
	return state
end

local function sanitizeNonNegativeInteger(value: any, defaultValue: number, maximum: number): (number, boolean)
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return defaultValue, true
	end

	local sanitized = math.clamp(math.floor(value), 0, maximum)
	return sanitized, sanitized ~= value
end

local function migrateStoredData(rawData: any): (any, string?, boolean)
	local rawSchemaVersion = rawData.SchemaVersion
	local wasMigrated = false

	if rawSchemaVersion == nil or rawSchemaVersion == 1 then
		rawData = {
			SchemaVersion = 2,
			Energy = rawData.Energy,
			UpgradeLevel = rawData.UpgradeLevel,
			TotalEnergyEarned = rawData.TotalEnergyEarned,
			DiscoveredCreatures = {},
		}
		rawSchemaVersion = 2
		wasMigrated = true
	end

	if
		type(rawSchemaVersion) ~= "number"
		or rawSchemaVersion ~= math.floor(rawSchemaVersion)
		or rawSchemaVersion < 1
	then
		return nil, "Stored schema version is invalid", false
	end

	if rawSchemaVersion > GameConstants.DataSchemaVersion then
		return nil, "Stored schema is newer than this server", false
	end

	if rawSchemaVersion == 2 then
		rawData = {
			SchemaVersion = 3,
			Energy = rawData.Energy,
			UpgradeLevel = rawData.UpgradeLevel,
			TotalEnergyEarned = rawData.TotalEnergyEarned,
			DiscoveredCreatures = rawData.DiscoveredCreatures,
			Stardust = 0,
			AscensionCount = 0,
			PermanentUpgrades = AscensionConfig.GetDefaultPermanentUpgrades(),
		}
		rawSchemaVersion = 3
		wasMigrated = true
	end

	if rawSchemaVersion == 3 then
		local ascensionCount = if type(rawData.AscensionCount) == "number"
			then rawData.AscensionCount
			else 0
		local upgradeLevel = if type(rawData.UpgradeLevel) == "number"
			then rawData.UpgradeLevel
			else 0
		rawData = {
			SchemaVersion = 4,
			Energy = rawData.Energy,
			UpgradeLevel = rawData.UpgradeLevel,
			TotalEnergyEarned = rawData.TotalEnergyEarned,
			DiscoveredCreatures = rawData.DiscoveredCreatures,
			Stardust = rawData.Stardust,
			AscensionCount = rawData.AscensionCount,
			PermanentUpgrades = rawData.PermanentUpgrades,
			HighestUpgradeLevelReached = if ascensionCount > 0
				then UpgradeConfig.GetCount()
				else upgradeLevel,
			DailyQuestDay = 0,
			DailyQuests = {},
			DailyQuestProgress = {},
			DailyQuestClaimed = {},
			CompletedGoals = {},
			ClaimedGoals = {},
		}
		rawSchemaVersion = 4
		wasMigrated = true
	end

	if rawSchemaVersion == 4 then
		return rawData, nil, wasMigrated
	end

	return nil, "Stored schema cannot be migrated by this server", false
end

local function sanitizePermanentUpgrades(rawUpgrades: any): ({ [string]: number }, boolean)
	local sanitized = AscensionConfig.GetDefaultPermanentUpgrades()
	if type(rawUpgrades) ~= "table" then
		return sanitized, true
	end

	local changed = false
	for key in rawUpgrades do
		if type(key) ~= "string" or not AscensionConfig.GetPermanentUpgrade(key) then
			changed = true
		end
	end

	for _, upgrade in AscensionConfig.GetAllPermanentUpgrades() do
		local level, levelChanged =
			sanitizeNonNegativeInteger(rawUpgrades[upgrade.Id], 0, upgrade.MaxLevel)
		sanitized[upgrade.Id] = level
		changed = changed or levelChanged
	end
	return sanitized, changed
end

local function sanitizeDiscoveredCreatures(rawCollection: any): ({ [string]: boolean }, boolean)
	if type(rawCollection) ~= "table" then
		return {}, true
	end

	local sanitized = {}
	local changed = false

	for creatureId, isDiscovered in rawCollection do
		if type(creatureId) == "string" and isDiscovered == true and CreatureConfig.IsValidId(creatureId) then
			sanitized[creatureId] = true
		else
			changed = true
		end
	end

	return sanitized, changed
end

local function sanitizeIdSet(rawSet: any, getDefinition): ({ [string]: boolean }, boolean)
	if type(rawSet) ~= "table" then
		return {}, true
	end

	local sanitized = {}
	local changed = false
	for id, value in rawSet do
		if type(id) == "string" and value == true and getDefinition(id) then
			sanitized[id] = true
		else
			changed = true
		end
	end
	return sanitized, changed
end

local function hasOnlyArraySlots(rawArray: any, maximumSlot: number): boolean
	if type(rawArray) ~= "table" then
		return false
	end
	for key in rawArray do
		if
			type(key) ~= "number"
			or key ~= math.floor(key)
			or key < 1
			or key > maximumSlot
		then
			return false
		end
	end
	return true
end

local function initializeDailyState(
	state: PlayerDataService.PlayerState,
	userId: number,
	utcDay: number
)
	state.DailyQuestDay = utcDay
	state.DailyQuests =
		QuestConfig.GenerateDailyQuestIds(state, userId, utcDay)
	state.DailyQuestProgress = {}
	state.DailyQuestClaimed = {}
	for slot, questId in state.DailyQuests do
		state.DailyQuestProgress[slot] =
			QuestConfig.GetInitialDailyProgress(questId, state)
		state.DailyQuestClaimed[slot] = false
	end
end

local function sanitizeStoredData(
	rawData: any,
	userId: number,
	currentUtcDay: number
): (PlayerDataService.PlayerState?, string?, boolean)
	if rawData == nil then
		return getDefaultState(userId, currentUtcDay), nil, false
	end

	if type(rawData) ~= "table" then
		return nil, "Stored value is not a table", false
	end

	local migratedData, migrationError, wasMigrated = migrateStoredData(rawData)
	if not migratedData then
		return nil, migrationError, false
	end

	local energy, energyChanged = sanitizeNonNegativeInteger(
		migratedData.Energy,
		GameConstants.InitialState.Energy,
		GameConstants.MaxPersistentInteger
	)
	local upgradeLevel, levelChanged = sanitizeNonNegativeInteger(
		migratedData.UpgradeLevel,
		GameConstants.InitialState.UpgradeLevel,
		UpgradeConfig.GetCount()
	)
	local totalEnergyEarned, totalChanged = sanitizeNonNegativeInteger(
		migratedData.TotalEnergyEarned,
		GameConstants.InitialState.TotalEnergyEarned,
		GameConstants.MaxPersistentInteger
	)
	local discoveredCreatures, collectionChanged =
		sanitizeDiscoveredCreatures(migratedData.DiscoveredCreatures)
	local stardust, stardustChanged = sanitizeNonNegativeInteger(
		migratedData.Stardust,
		GameConstants.InitialState.Stardust,
		GameConstants.MaxPersistentInteger
	)
	local ascensionCount, ascensionChanged = sanitizeNonNegativeInteger(
		migratedData.AscensionCount,
		GameConstants.InitialState.AscensionCount,
		GameConstants.MaxPersistentInteger
	)
	local permanentUpgrades, permanentChanged =
		sanitizePermanentUpgrades(migratedData.PermanentUpgrades)
	local highestUpgradeLevel, highestChanged = sanitizeNonNegativeInteger(
		migratedData.HighestUpgradeLevelReached,
		upgradeLevel,
		UpgradeConfig.GetCount()
	)
	local inferredHighest = if ascensionCount > 0
		then UpgradeConfig.GetCount()
		else upgradeLevel
	if highestUpgradeLevel < inferredHighest then
		highestUpgradeLevel = inferredHighest
		highestChanged = true
	end

	if totalEnergyEarned < energy then
		totalEnergyEarned = energy
		totalChanged = true
	end

	local completedGoals, completedChanged =
		sanitizeIdSet(migratedData.CompletedGoals, QuestConfig.GetGoal)
	local claimedGoals, claimedChanged =
		sanitizeIdSet(migratedData.ClaimedGoals, QuestConfig.GetGoal)

	local state: PlayerDataService.PlayerState = {
		Energy = energy,
		UpgradeLevel = upgradeLevel,
		TotalEnergyEarned = totalEnergyEarned,
		DiscoveredCreatures = discoveredCreatures,
		Stardust = stardust,
		AscensionCount = ascensionCount,
		HighestUpgradeLevelReached = highestUpgradeLevel,
		PermanentUpgrades = permanentUpgrades,
		DailyQuestDay = 0,
		DailyQuests = {},
		DailyQuestProgress = {},
		DailyQuestClaimed = {},
		CompletedGoals = completedGoals,
		ClaimedGoals = claimedGoals,
	}

	for _, goal in QuestConfig.GetGoals() do
		if claimedGoals[goal.Id] and not completedGoals[goal.Id] then
			completedGoals[goal.Id] = true
			completedChanged = true
		end
		if
			QuestConfig.GetGoalProgress(goal, state) >= goal.Target
			and not completedGoals[goal.Id]
		then
			completedGoals[goal.Id] = true
			completedChanged = true
		end
	end

	local dailyQuestDay, dayChanged = sanitizeNonNegativeInteger(
		migratedData.DailyQuestDay,
		0,
		GameConstants.MaxPersistentInteger
	)
	local dailyChanged = dayChanged
	local validDailyState = dailyQuestDay == currentUtcDay
		and hasOnlyArraySlots(
			migratedData.DailyQuests,
			QuestConfig.DailyQuestCount
		)
		and hasOnlyArraySlots(
			migratedData.DailyQuestProgress,
			QuestConfig.DailyQuestCount
		)
		and hasOnlyArraySlots(
			migratedData.DailyQuestClaimed,
			QuestConfig.DailyQuestCount
		)

	local seenQuestIds = {}
	if validDailyState then
		for slot = 1, QuestConfig.DailyQuestCount do
			local questId = migratedData.DailyQuests[slot]
			local quest = if type(questId) == "string"
				then QuestConfig.GetDailyQuest(questId)
				else nil
			if not quest or seenQuestIds[questId] then
				validDailyState = false
				break
			end
			seenQuestIds[questId] = true
		end
	end

	if validDailyState then
		state.DailyQuestDay = dailyQuestDay
		for slot = 1, QuestConfig.DailyQuestCount do
			local questId = migratedData.DailyQuests[slot]
			local quest = QuestConfig.GetDailyQuest(questId)
			local progress, progressChanged = sanitizeNonNegativeInteger(
				migratedData.DailyQuestProgress[slot],
				0,
				quest.Target
			)
			local claimed = migratedData.DailyQuestClaimed[slot] == true
			if type(migratedData.DailyQuestClaimed[slot]) ~= "boolean" then
				dailyChanged = true
			end
			if claimed and progress < quest.Target then
				progress = quest.Target
				progressChanged = true
			end

			state.DailyQuests[slot] = questId
			state.DailyQuestProgress[slot] = progress
			state.DailyQuestClaimed[slot] = claimed
			dailyChanged = dailyChanged or progressChanged
		end
	else
		initializeDailyState(state, userId, currentUtcDay)
		dailyChanged = true
	end

	return state,
		nil,
		energyChanged
			or levelChanged
			or totalChanged
			or collectionChanged
			or stardustChanged
			or ascensionChanged
			or permanentChanged
			or highestChanged
			or completedChanged
			or claimedChanged
			or dailyChanged
			or wasMigrated
end

local function getForeignSessionLockInfo(
	rawData: any,
	now: number
): (boolean, boolean, boolean, number, number)
	if type(rawData) ~= "table" then
		return false, false, false, 0, 0
	end

	local storedSessionId = rawData.SessionId
	if type(storedSessionId) ~= "string" or storedSessionId == "" or storedSessionId == sessionId then
		return false, false, false, 0, 0
	end

	local storedTimestamp = rawData.SessionUpdatedAt
	if type(storedTimestamp) ~= "number" or storedTimestamp ~= storedTimestamp then
		return false, false, false, 0, 0
	end

	-- New records identify their environment explicitly. Existing Stage 4 Studio
	-- locks are also recognizable because DataModel.JobId is empty in Studio,
	-- making their generated SessionId start with ":".
	local storedSessionMode = rawData.SessionMode
	local isStudioSession = storedSessionMode == "Studio"
		or (storedSessionMode == nil and string.sub(storedSessionId, 1, 1) == ":")
	local timeout = if isStudioSession
		then STUDIO_SESSION_LOCK_TIMEOUT
		else GameConstants.SessionLockTimeout
	local age = now - storedTimestamp
	return true, age < timeout, isStudioSession, age, timeout
end

local function makeStoredRecord(
	state: PlayerDataService.PlayerState,
	keepSessionLock: boolean,
	now: number
)
	local discoveredCreatures = {}
	for creatureId, isDiscovered in state.DiscoveredCreatures do
		if isDiscovered then
			discoveredCreatures[creatureId] = true
		end
	end

	local record = {
		SchemaVersion = GameConstants.DataSchemaVersion,
		Energy = state.Energy,
		UpgradeLevel = state.UpgradeLevel,
		TotalEnergyEarned = state.TotalEnergyEarned,
		DiscoveredCreatures = discoveredCreatures,
		Stardust = state.Stardust,
		AscensionCount = state.AscensionCount,
		HighestUpgradeLevelReached = state.HighestUpgradeLevelReached,
		PermanentUpgrades = table.clone(state.PermanentUpgrades),
		DailyQuestDay = state.DailyQuestDay,
		DailyQuests = table.clone(state.DailyQuests),
		DailyQuestProgress = table.clone(state.DailyQuestProgress),
		DailyQuestClaimed = table.clone(state.DailyQuestClaimed),
		CompletedGoals = table.clone(state.CompletedGoals),
		ClaimedGoals = table.clone(state.ClaimedGoals),
		UpdatedAt = now,
	}

	if keepSessionLock then
		record.SessionId = sessionId
		record.SessionUpdatedAt = now
		record.SessionMode = SESSION_MODE
	end

	return record
end

local function waitBeforeRetry(attempt: number)
	local delaySeconds = GameConstants.DataStoreRetryBaseDelay * (2 ^ (attempt - 1))
	task.wait(delaySeconds)
end

local function refreshStudioSessionLock(player: Player)
	if not IS_STUDIO or not sessionsOwned[player] or saveInFlight[player] then
		return
	end

	local key = getKey(player)
	local lockRefreshed = false
	local lockLost = false
	local now = os.time()

	local success, refreshError = pcall(function()
		return playerDataStore:UpdateAsync(key, function(currentValue)
			lockRefreshed = false
			lockLost = false

			if type(currentValue) ~= "table" or currentValue.SessionId ~= sessionId then
				lockLost = true
				return nil
			end

			local refreshedRecord = table.clone(currentValue)
			refreshedRecord.SessionUpdatedAt = now
			refreshedRecord.SessionMode = "Studio"
			lockRefreshed = true
			return refreshedRecord
		end)
	end)

	if success and lockRefreshed then
		return
	end

	if lockLost then
		sessionsOwned[player] = nil
		warn(
			string.format(
				"[DataPersistence] Studio heartbeat stopped because UserId %d no longer owns the session",
				player.UserId
			)
		)
	elseif not success then
		warn(
			string.format(
				"[DataPersistence] Studio heartbeat failed for UserId %d: %s",
				player.UserId,
				tostring(refreshError)
			)
		)
	end
end

local function startStudioSessionHeartbeat(player: Player)
	if not IS_STUDIO then
		return
	end

	task.spawn(function()
		while sessionsOwned[player] do
			task.wait(STUDIO_SESSION_HEARTBEAT_INTERVAL)
			refreshStudioSessionLock(player)
		end
	end)
end

function DataPersistenceService.LoadPlayer(player: Player): (boolean, string?)
	if PlayerDataService.GetLoadStatus(player) ~= "Loading" then
		return false, "Player is not in Loading state"
	end

	local key = getKey(player)
	local lastError = "Unknown load error"
	local studioRecoveryDeadline = os.clock() + STUDIO_SESSION_RECOVERY_MAX_WAIT

	for attempt = 1, GameConstants.DataStoreMaxAttempts do
		local transformOutcome = "Unknown"
		local loadedState: PlayerDataService.PlayerState? = nil
		local sanitizedData = false
		local lockedSessionIsStudio = false
		local lockedSessionRemaining = 0
		local recoveredStudioSession = false
		local now = os.time()

		local success, result = pcall(function()
			return playerDataStore:UpdateAsync(key, function(currentValue)
				transformOutcome = "Unknown"
				loadedState = nil
				sanitizedData = false
				lockedSessionIsStudio = false
				lockedSessionRemaining = 0
				recoveredStudioSession = false

				local hasForeignSession, isActive, isStudioSession, age, timeout =
					getForeignSessionLockInfo(currentValue, now)
				if hasForeignSession and isActive then
					transformOutcome = "SessionLocked"
					lockedSessionIsStudio = isStudioSession
					lockedSessionRemaining = math.max(0, timeout - age)
					return nil
				end
				recoveredStudioSession = hasForeignSession and isStudioSession

				local state, validationError, wasSanitized = sanitizeStoredData(
					currentValue,
					player.UserId,
					QuestConfig.GetCurrentUtcDay(now)
				)
				if not state then
					transformOutcome = validationError or "InvalidStoredData"
					return nil
				end

				loadedState = state
				sanitizedData = wasSanitized
				transformOutcome = "Accepted"
				return makeStoredRecord(state, true, now)
			end)
		end)

		if success and transformOutcome == "Accepted" and result ~= nil and loadedState then
			sessionsOwned[player] = true

			if not PlayerDataService.ApplyLoaded(player, loadedState) then
				lastError = "Runtime state disappeared after acquiring the session"
				break
			end

			if sanitizedData then
				warn(string.format("[DataPersistence] Sanitized or migrated stored data for %s", player.Name))
			end

			if recoveredStudioSession then
				print(
					string.format(
						"[DataPersistence] Recovered stale Studio session for %s",
						player.Name
					)
				)
			end

			startStudioSessionHeartbeat(player)
			print(
				string.format(
					"[DataPersistence] Loaded %s (Energy=%d, UpgradeLevel=%d, Discoveries=%d)",
					player.Name,
					loadedState.Energy,
					loadedState.UpgradeLevel,
					countDiscoveredCreatures(loadedState.DiscoveredCreatures)
				)
			)
			return true, nil
		end

		if success then
			lastError = transformOutcome
		else
			lastError = tostring(result)
		end

		warn(
			string.format(
				"[DataPersistence] Load attempt %d/%d failed for UserId %d: %s",
				attempt,
				GameConstants.DataStoreMaxAttempts,
				player.UserId,
				lastError
			)
		)

		if transformOutcome ~= "SessionLocked" and success then
			break
		end

		if attempt < GameConstants.DataStoreMaxAttempts then
			if IS_STUDIO and lockedSessionIsStudio then
				local recoveryTimeRemaining = studioRecoveryDeadline - os.clock()
				if recoveryTimeRemaining <= 0 then
					break
				end

				local waitTime = math.min(
					math.max(lockedSessionRemaining + 0.25, 0.5),
					recoveryTimeRemaining
				)
				warn(
					string.format(
						"[DataPersistence] Waiting %.1fs to recover a possible stale Studio session for %s",
						waitTime,
						player.Name
					)
				)
				task.wait(waitTime)
			else
				waitBeforeRetry(attempt)
			end
		end
	end

	PlayerDataService.MarkLoadFailed(player)
	return false, lastError
end

local function acquireSaveSlot(player: Player, waitForExistingSave: boolean): (boolean, string?)
	if saveInFlight[player] then
		if not waitForExistingSave then
			return false, "SaveInFlight"
		end

		while saveInFlight[player] do
			task.wait(0.1)
		end
	end

	if not sessionsOwned[player] then
		return false, "SessionNotOwned"
	end

	saveInFlight[player] = true
	return true, nil
end

function DataPersistenceService.SavePlayer(
	player: Player,
	releaseSession: boolean,
	reason: string,
	waitForExistingSave: boolean?
): (boolean, string?)
	local acquired, acquireError =
		acquireSaveSlot(player, releaseSession or waitForExistingSave == true)
	if not acquired then
		return false, acquireError
	end

	local state = PlayerDataService.ExportPersistentState(player)
	if not state then
		saveInFlight[player] = nil
		return false, "PlayerDataNotLoaded"
	end

	local key = getKey(player)
	local lastError = "Unknown save error"

	for attempt = 1, GameConstants.DataStoreMaxAttempts do
		local transformAccepted = false
		local sessionLost = false
		local now = os.time()
		local record = makeStoredRecord(state, not releaseSession, now)

		local success, result = pcall(function()
			return playerDataStore:UpdateAsync(key, function(currentValue)
				transformAccepted = false
				sessionLost = false

				if type(currentValue) ~= "table" or currentValue.SessionId ~= sessionId then
					sessionLost = true
					return nil
				end

				if
					type(currentValue.SchemaVersion) == "number"
					and currentValue.SchemaVersion > GameConstants.DataSchemaVersion
				then
					sessionLost = true
					return nil
				end

				transformAccepted = true
				return record
			end)
		end)

		if success and transformAccepted and result ~= nil then
			if releaseSession then
				sessionsOwned[player] = nil
			end
			saveInFlight[player] = nil

			if reason ~= "Autosave" then
				print(
					string.format(
						"[DataPersistence] Saved %s (%s, Discoveries=%d)",
						player.Name,
						reason,
						countDiscoveredCreatures(state.DiscoveredCreatures)
					)
				)
			end
			return true, nil
		end

		if sessionLost then
			sessionsOwned[player] = nil
			saveInFlight[player] = nil
			warn(
				string.format(
					"[DataPersistence] Refused to save UserId %d because this server no longer owns the session",
					player.UserId
				)
			)
			return false, "SessionLost"
		end

		lastError = if success then "UpdateAsync did not accept the write" else tostring(result)
		warn(
			string.format(
				"[DataPersistence] Save attempt %d/%d failed for UserId %d (%s): %s",
				attempt,
				GameConstants.DataStoreMaxAttempts,
				player.UserId,
				reason,
				lastError
			)
		)

		if attempt < GameConstants.DataStoreMaxAttempts then
			waitBeforeRetry(attempt)
		end
	end

	saveInFlight[player] = nil
	return false, lastError
end

function DataPersistenceService.SaveDiscoveredCreatures(player: Player): (boolean, string?)
	local acquired, acquireError = acquireSaveSlot(player, true)
	if not acquired then
		return false, acquireError
	end

	local state = PlayerDataService.ExportPersistentState(player)
	if not state then
		saveInFlight[player] = nil
		return false, "PlayerDataNotLoaded"
	end

	local discoveredCreatures = {}
	for creatureId, isDiscovered in state.DiscoveredCreatures do
		if isDiscovered then
			discoveredCreatures[creatureId] = true
		end
	end

	local key = getKey(player)
	local lastError = "Unknown creature discovery save error"

	for attempt = 1, GameConstants.DataStoreMaxAttempts do
		local transformAccepted = false
		local sessionLost = false
		local now = os.time()

		local success, result = pcall(function()
			return playerDataStore:UpdateAsync(key, function(currentValue)
				transformAccepted = false
				sessionLost = false

				if
					type(currentValue) ~= "table"
					or currentValue.SessionId ~= sessionId
					or currentValue.SchemaVersion ~= GameConstants.DataSchemaVersion
				then
					sessionLost = true
					return nil
				end

				local updatedRecord = table.clone(currentValue)
				updatedRecord.DiscoveredCreatures = discoveredCreatures
				updatedRecord.UpdatedAt = now
				updatedRecord.SessionUpdatedAt = now
				updatedRecord.SessionMode = SESSION_MODE
				transformAccepted = true
				return updatedRecord
			end)
		end)

		if success and transformAccepted and result ~= nil then
			saveInFlight[player] = nil
			print(
				string.format(
					"[DataPersistence] Saved %s (CreatureDiscovery, Discoveries=%d)",
					player.Name,
					countDiscoveredCreatures(discoveredCreatures)
				)
			)
			return true, nil
		end

		if sessionLost then
			sessionsOwned[player] = nil
			saveInFlight[player] = nil
			return false, "SessionLost"
		end

		lastError = if success
			then "UpdateAsync did not accept the creature discovery write"
			else tostring(result)
		warn(
			string.format(
				"[DataPersistence] Creature discovery save attempt %d/%d failed for UserId %d: %s",
				attempt,
				GameConstants.DataStoreMaxAttempts,
				player.UserId,
				lastError
			)
		)

		if attempt < GameConstants.DataStoreMaxAttempts then
			waitBeforeRetry(attempt)
		end
	end

	saveInFlight[player] = nil
	return false, lastError
end

-- TEMPORARY STUDIO-ONLY PROFILE RESET SUPPORT.
function DataPersistenceService.ResetPlayerProfileForStudio(player: Player)
	if not IS_STUDIO then
		return false, "StudioOnly", nil
	end

	if not PlayerDataService.IsLoaded(player) then
		return false, "PlayerDataNotLoaded", nil
	end

	local acquired, acquireError = acquireSaveSlot(player, true)
	if not acquired then
		return false, acquireError, nil
	end

	local key = getKey(player)
	local lastError = "Unknown Studio profile reset error"

	for attempt = 1, GameConstants.DataStoreMaxAttempts do
		local transformAccepted = false
		local sessionLost = false
		local now = os.time()
		local resetRecord = makeStoredRecord(
			getDefaultState(
				player.UserId,
				QuestConfig.GetCurrentUtcDay(now)
			),
			true,
			now
		)

		local success, result = pcall(function()
			return playerDataStore:UpdateAsync(key, function(currentValue)
				transformAccepted = false
				sessionLost = false

				if
					type(currentValue) ~= "table"
					or currentValue.SessionId ~= sessionId
					or currentValue.SchemaVersion ~= GameConstants.DataSchemaVersion
				then
					sessionLost = true
					return nil
				end

				transformAccepted = true
				return resetRecord
			end)
		end)

		if success and transformAccepted and result ~= nil then
			local snapshot = PlayerDataService.ResetProfileForStudio(
				player,
				resetRecord.DailyQuestDay
			)
			saveInFlight[player] = nil

			if not snapshot then
				sessionsOwned[player] = nil
				return false, "RuntimeResetFailed", nil
			end

			print(
				string.format(
					"[DataPersistence] Reset %s (SchemaVersion=%d, Energy=0, UpgradeLevel=0, TotalEnergyEarned=0, Discoveries=0, Stardust=0, Ascensions=0, Goals=0)",
					player.Name,
					GameConstants.DataSchemaVersion
				)
			)
			return true, nil, snapshot
		end

		if sessionLost then
			sessionsOwned[player] = nil
			saveInFlight[player] = nil
			return false, "SessionLost", nil
		end

		lastError = if success
			then "UpdateAsync did not accept the Studio profile reset"
			else tostring(result)
		warn(
			string.format(
				"[DataPersistence] Studio profile reset attempt %d/%d failed for UserId %d: %s",
				attempt,
				GameConstants.DataStoreMaxAttempts,
				player.UserId,
				lastError
			)
		)

		if attempt < GameConstants.DataStoreMaxAttempts then
			waitBeforeRetry(attempt)
		end
	end

	saveInFlight[player] = nil
	return false, lastError, nil
end

function DataPersistenceService.ForgetPlayer(player: Player)
	sessionsOwned[player] = nil
	saveInFlight[player] = nil
end

return DataPersistenceService
