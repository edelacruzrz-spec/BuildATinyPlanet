local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AscensionConfig = require(ReplicatedStorage:WaitForChild("AscensionConfig"))
local CreatureConfig = require(ReplicatedStorage:WaitForChild("CreatureConfig"))
local GameConstants = require(ReplicatedStorage:WaitForChild("GameConstants"))
local QuestConfig = require(ReplicatedStorage:WaitForChild("QuestConfig"))
local UpgradeConfig = require(ReplicatedStorage:WaitForChild("UpgradeConfig"))

export type LoadStatus = "Loading" | "Loaded" | "LoadFailed"

export type PlayerState = {
	Energy: number,
	UpgradeLevel: number,
	TotalEnergyEarned: number,
	DiscoveredCreatures: { [string]: boolean },
	Stardust: number,
	AscensionCount: number,
	HighestUpgradeLevelReached: number,
	PermanentUpgrades: { [string]: number },
	DailyQuestDay: number,
	DailyQuests: { string },
	DailyQuestProgress: { number },
	DailyQuestClaimed: { boolean },
	CompletedGoals: { [string]: boolean },
	ClaimedGoals: { [string]: boolean },
}

type PlayerEntry = {
	Status: LoadStatus,
	Data: PlayerState?,
	CriticalOperationInProgress: boolean,
}

export type CriticalTransaction = {
	PreviousState: PlayerState,
}

local entries: { [Player]: PlayerEntry } = {}

local PlayerDataService = {}

local function copyDiscoveredCreatures(discoveredCreatures: { [string]: boolean }): { [string]: boolean }
	local copy = {}
	for creatureId, isDiscovered in discoveredCreatures do
		if isDiscovered then
			copy[creatureId] = true
		end
	end
	return copy
end

local function copyPermanentUpgrades(permanentUpgrades: { [string]: number }): { [string]: number }
	local copy = {}
	for _, upgrade in AscensionConfig.GetAllPermanentUpgrades() do
		copy[upgrade.Id] = permanentUpgrades[upgrade.Id] or 0
	end
	return copy
end

local function copyStringArray(values: { string }): { string }
	local copy = {}
	for index, value in values do
		copy[index] = value
	end
	return copy
end

local function copyNumberArray(values: { number }): { number }
	local copy = {}
	for index, value in values do
		copy[index] = value
	end
	return copy
end

local function copyBooleanArray(values: { boolean }): { boolean }
	local copy = {}
	for index, value in values do
		copy[index] = value
	end
	return copy
end

local function copyIdSet(values: { [string]: boolean }): { [string]: boolean }
	local copy = {}
	for id, value in values do
		if value then
			copy[id] = true
		end
	end
	return copy
end

local function copyPlayerState(state: PlayerState): PlayerState
	return {
		Energy = state.Energy,
		UpgradeLevel = state.UpgradeLevel,
		TotalEnergyEarned = state.TotalEnergyEarned,
		DiscoveredCreatures = copyDiscoveredCreatures(state.DiscoveredCreatures),
		Stardust = state.Stardust,
		AscensionCount = state.AscensionCount,
		HighestUpgradeLevelReached = state.HighestUpgradeLevelReached,
		PermanentUpgrades = copyPermanentUpgrades(state.PermanentUpgrades),
		DailyQuestDay = state.DailyQuestDay,
		DailyQuests = copyStringArray(state.DailyQuests),
		DailyQuestProgress = copyNumberArray(state.DailyQuestProgress),
		DailyQuestClaimed = copyBooleanArray(state.DailyQuestClaimed),
		CompletedGoals = copyIdSet(state.CompletedGoals),
		ClaimedGoals = copyIdSet(state.ClaimedGoals),
	}
end

local function initializeDailyQuests(state: PlayerState, userId: number, utcDay: number)
	state.DailyQuestDay = utcDay
	state.DailyQuests = QuestConfig.GenerateDailyQuestIds(state, userId, utcDay)
	state.DailyQuestProgress = {}
	state.DailyQuestClaimed = {}

	for slot, questId in state.DailyQuests do
		state.DailyQuestProgress[slot] =
			QuestConfig.GetInitialDailyProgress(questId, state)
		state.DailyQuestClaimed[slot] = false
	end
end

local function updateDailyProgress(
	state: PlayerState,
	questType: string,
	amountOrValue: number
): boolean
	local newlyCompleted = false
	for slot, questId in state.DailyQuests do
		local quest = QuestConfig.GetDailyQuest(questId)
		if quest and quest.Type == questType and not state.DailyQuestClaimed[slot] then
			local previous = state.DailyQuestProgress[slot] or 0
			local updated = if questType == "ReachUpgradeLevel"
				then math.max(previous, amountOrValue)
				else previous + amountOrValue
			updated = math.min(updated, quest.Target)
			state.DailyQuestProgress[slot] = updated
			if previous < quest.Target and updated >= quest.Target then
				newlyCompleted = true
			end
		end
	end
	return newlyCompleted
end

local function reconcileGoals(state: PlayerState): boolean
	local newlyCompleted = false
	for _, goal in QuestConfig.GetGoals() do
		if
			not state.CompletedGoals[goal.Id]
			and QuestConfig.GetGoalProgress(goal, state) >= goal.Target
		then
			state.CompletedGoals[goal.Id] = true
			newlyCompleted = true
		end
	end
	return newlyCompleted
end

local function makeProgressChanges(dailyCompleted: boolean, goalCompleted: boolean)
	return {
		DailyCompleted = dailyCompleted,
		GoalCompleted = goalCompleted,
	}
end

local function addEnergyToState(state: PlayerState, amount: number)
	state.Energy = math.min(
		state.Energy + amount,
		GameConstants.MaxPersistentInteger
	)
	state.TotalEnergyEarned = math.min(
		state.TotalEnergyEarned + amount,
		GameConstants.MaxPersistentInteger
	)
end

local function applyQuestReward(state: PlayerState, reward)
	if reward.Type == "Energy" then
		addEnergyToState(state, reward.Amount)
	elseif reward.Type == "Stardust" then
		state.Stardust = math.min(
			state.Stardust + reward.Amount,
			GameConstants.MaxPersistentInteger
		)
	end
end

local function getLoadedState(player: Player): PlayerState?
	local entry = entries[player]
	if not entry or entry.Status ~= "Loaded" then
		return nil
	end

	return entry.Data
end

function PlayerDataService.BeginLoading(player: Player): boolean
	if entries[player] then
		return false
	end

	entries[player] = {
		Status = "Loading",
		Data = nil,
		CriticalOperationInProgress = false,
	}
	return true
end

function PlayerDataService.ApplyLoaded(player: Player, loadedState: PlayerState): boolean
	local entry = entries[player]
	if not entry or entry.Status ~= "Loading" then
		return false
	end

	entry.Data = {
		Energy = loadedState.Energy,
		UpgradeLevel = loadedState.UpgradeLevel,
		TotalEnergyEarned = loadedState.TotalEnergyEarned,
		DiscoveredCreatures = copyDiscoveredCreatures(loadedState.DiscoveredCreatures),
		Stardust = loadedState.Stardust,
		AscensionCount = loadedState.AscensionCount,
		HighestUpgradeLevelReached = loadedState.HighestUpgradeLevelReached,
		PermanentUpgrades = copyPermanentUpgrades(loadedState.PermanentUpgrades),
		DailyQuestDay = loadedState.DailyQuestDay,
		DailyQuests = copyStringArray(loadedState.DailyQuests),
		DailyQuestProgress = copyNumberArray(loadedState.DailyQuestProgress),
		DailyQuestClaimed = copyBooleanArray(loadedState.DailyQuestClaimed),
		CompletedGoals = copyIdSet(loadedState.CompletedGoals),
		ClaimedGoals = copyIdSet(loadedState.ClaimedGoals),
	}
	reconcileGoals(entry.Data :: PlayerState)
	entry.Status = "Loaded"
	return true
end

function PlayerDataService.MarkLoadFailed(player: Player)
	local entry = entries[player]
	if not entry then
		entries[player] = {
			Status = "LoadFailed",
			Data = nil,
			CriticalOperationInProgress = false,
		}
		return
	end

	entry.Status = "LoadFailed"
	entry.Data = nil
	entry.CriticalOperationInProgress = false
end

function PlayerDataService.Destroy(player: Player)
	entries[player] = nil
end

function PlayerDataService.GetLoadStatus(player: Player): LoadStatus?
	local entry = entries[player]
	return if entry then entry.Status else nil
end

function PlayerDataService.IsLoaded(player: Player): boolean
	return getLoadedState(player) ~= nil
end

function PlayerDataService.Has(player: Player): boolean
	return PlayerDataService.IsLoaded(player)
end

function PlayerDataService.ExportPersistentState(player: Player): PlayerState?
	local state = getLoadedState(player)
	if not state then
		return nil
	end

	return copyPlayerState(state)
end

function PlayerDataService.IsCreatureDiscovered(player: Player, creatureId: string): boolean
	local state = getLoadedState(player)
	if not state or not CreatureConfig.IsValidId(creatureId) then
		return false
	end

	return state.DiscoveredCreatures[creatureId] == true
end

function PlayerDataService.DiscoverCreature(player: Player, creatureId: string)
	local state = getLoadedState(player)
	if not state then
		return false, "NoData"
	end
	local entry = entries[player]
	if entry and entry.CriticalOperationInProgress then
		return false, "DataBusy"
	end

	if not CreatureConfig.IsValidId(creatureId) then
		return false, "InvalidCreature"
	end

	if state.DiscoveredCreatures[creatureId] then
		return false, "AlreadyDiscovered"
	end

	state.DiscoveredCreatures[creatureId] = true
	local dailyCompleted = updateDailyProgress(state, "DiscoverCreatures", 1)
	local goalCompleted = reconcileGoals(state)
	return true, nil, makeProgressChanges(dailyCompleted, goalCompleted)
end

function PlayerDataService.GetCollectionSnapshot(player: Player)
	local state = getLoadedState(player)
	if not state then
		return nil
	end

	local discoveredCount = 0
	for _, isDiscovered in state.DiscoveredCreatures do
		if isDiscovered then
			discoveredCount += 1
		end
	end

	return {
		DiscoveredCreatures = copyDiscoveredCreatures(state.DiscoveredCreatures),
		DiscoveredCreatureCount = discoveredCount,
		CreatureCount = CreatureConfig.GetCount(),
	}
end

function PlayerDataService.GetStats(player: Player)
	local state = getLoadedState(player)
	if not state then
		return nil
	end

	local baseStats = UpgradeConfig.GetStatsForLevel(state.UpgradeLevel)
	return {
		EnergyPerSecond = math.floor(
			baseStats.EnergyPerSecond
				* AscensionConfig.GetEnergyPerSecondMultiplier(state.PermanentUpgrades)
		),
		EnergyPerInteraction = math.floor(
			baseStats.EnergyPerInteraction
				* AscensionConfig.GetInteractionMultiplier(state.PermanentUpgrades)
		),
	}
end

function PlayerDataService.GetSnapshot(player: Player)
	local state = getLoadedState(player)
	if not state then
		return nil
	end

	local stats = PlayerDataService.GetStats(player)
	local nextUpgrade = UpgradeConfig.GetNextUpgrade(state.UpgradeLevel)
	local currentBiome = UpgradeConfig.GetBiomeForLevel(state.UpgradeLevel)
	local collection = PlayerDataService.GetCollectionSnapshot(player)
	local dailyQuests = {}
	for slot, questId in state.DailyQuests do
		local quest = QuestConfig.GetDailyQuest(questId)
		if quest then
			local progress = math.min(
				state.DailyQuestProgress[slot] or 0,
				quest.Target
			)
			table.insert(dailyQuests, {
				Slot = slot,
				Id = quest.Id,
				Name = quest.Name,
				Description = quest.Description,
				Type = quest.Type,
				Target = quest.Target,
				Progress = progress,
				IsComplete = progress >= quest.Target,
				Claimed = state.DailyQuestClaimed[slot] == true,
				Reward = {
					Type = quest.Reward.Type,
					Amount = quest.Reward.Amount,
				},
			})
		end
	end

	local goals = {}
	for _, goal in QuestConfig.GetGoals() do
		local progress = math.min(
			QuestConfig.GetGoalProgress(goal, state),
			goal.Target
		)
		table.insert(goals, {
			Id = goal.Id,
			Name = goal.Name,
			Description = goal.Description,
			Target = goal.Target,
			Progress = progress,
			IsComplete = state.CompletedGoals[goal.Id] == true,
			Claimed = state.ClaimedGoals[goal.Id] == true,
			Reward = {
				Type = goal.Reward.Type,
				Amount = goal.Reward.Amount,
			},
		})
	end

	return {
		Energy = state.Energy,
		UpgradeLevel = state.UpgradeLevel,
		TotalEnergyEarned = state.TotalEnergyEarned,
		EnergyPerSecond = stats.EnergyPerSecond,
		EnergyPerInteraction = stats.EnergyPerInteraction,
		NextUpgrade = if nextUpgrade
			then {
				Level = nextUpgrade.Level,
				Name = nextUpgrade.Name,
				Cost = nextUpgrade.Cost,
				Description = nextUpgrade.Description,
				Biome = nextUpgrade.Biome,
			}
			else nil,
		CurrentBiome = {
			Id = currentBiome.Id,
			Name = currentBiome.Name,
			Number = currentBiome.Number,
			Progress = state.UpgradeLevel,
			ProgressTarget = currentBiome.ProgressTarget,
		},
		DiscoveredCreatures = collection.DiscoveredCreatures,
		DiscoveredCreatureCount = collection.DiscoveredCreatureCount,
		CreatureCount = collection.CreatureCount,
		Stardust = state.Stardust,
		AscensionCount = state.AscensionCount,
		HighestUpgradeLevelReached = state.HighestUpgradeLevelReached,
		PermanentUpgrades = copyPermanentUpgrades(state.PermanentUpgrades),
		DailyQuestDay = state.DailyQuestDay,
		DailyQuests = dailyQuests,
		Goals = goals,
		AscensionReward = AscensionConfig.GetStardustReward(state.AscensionCount),
		CanAscend = state.UpgradeLevel == UpgradeConfig.GetCount(),
		CanAffordNextUpgrade = nextUpgrade ~= nil and state.Energy >= nextUpgrade.Cost,
		IsComplete = nextUpgrade == nil,
	}
end

-- TEMPORARY STUDIO-ONLY PROFILE RESET SUPPORT.
function PlayerDataService.ResetProfileForStudio(player: Player, utcDay: number?)
	if not RunService:IsStudio() then
		return nil
	end

	local state = getLoadedState(player)
	if not state then
		return nil
	end
	local entry = entries[player]
	if entry and entry.CriticalOperationInProgress then
		return nil
	end

	state.Energy = GameConstants.InitialState.Energy
	state.UpgradeLevel = GameConstants.InitialState.UpgradeLevel
	state.TotalEnergyEarned = GameConstants.InitialState.TotalEnergyEarned
	state.DiscoveredCreatures = {}
	state.Stardust = GameConstants.InitialState.Stardust
	state.AscensionCount = GameConstants.InitialState.AscensionCount
	state.HighestUpgradeLevelReached =
		GameConstants.InitialState.HighestUpgradeLevelReached
	state.PermanentUpgrades =
		copyPermanentUpgrades(GameConstants.InitialState.PermanentUpgrades)
	state.CompletedGoals = {}
	state.ClaimedGoals = {}
	initializeDailyQuests(
		state,
		player.UserId,
		utcDay or QuestConfig.GetCurrentUtcDay()
	)

	return PlayerDataService.GetSnapshot(player)
end

function PlayerDataService.AddEnergy(player: Player, amount: number)
	local state = getLoadedState(player)
	if not state then
		return nil
	end

	local entry = entries[player]
	if entry and entry.CriticalOperationInProgress then
		return nil
	end

	if amount <= 0 or amount ~= amount or amount == math.huge then
		return nil
	end

	local wholeAmount = math.floor(amount)
	addEnergyToState(state, wholeAmount)

	local dailyCompleted = updateDailyProgress(state, "EarnEnergy", wholeAmount)
	return PlayerDataService.GetSnapshot(player),
		makeProgressChanges(dailyCompleted, false)
end

function PlayerDataService.TryPurchaseNext(player: Player)
	local state = getLoadedState(player)
	if not state then
		return false, "NoData", nil, nil
	end

	local entry = entries[player]
	if entry and entry.CriticalOperationInProgress then
		return false, "DataBusy", nil, PlayerDataService.GetSnapshot(player)
	end

	local nextUpgrade = UpgradeConfig.GetNextUpgrade(state.UpgradeLevel)
	if not nextUpgrade then
		return false, "Complete", nil, PlayerDataService.GetSnapshot(player)
	end

	if nextUpgrade.Level ~= state.UpgradeLevel + 1 then
		return false, "InvalidLevel", nil, PlayerDataService.GetSnapshot(player)
	end

	if state.Energy < nextUpgrade.Cost then
		return false, "NotEnoughEnergy", nil, PlayerDataService.GetSnapshot(player)
	end

	state.Energy -= nextUpgrade.Cost
	state.UpgradeLevel = nextUpgrade.Level
	state.HighestUpgradeLevelReached = math.max(
		state.HighestUpgradeLevelReached,
		state.UpgradeLevel
	)
	local dailyCompleted =
		updateDailyProgress(state, "BuyUpgrades", 1)
	dailyCompleted =
		updateDailyProgress(state, "ReachUpgradeLevel", state.UpgradeLevel)
		or dailyCompleted
	local goalCompleted = reconcileGoals(state)

	return true,
		nil,
		nextUpgrade,
		PlayerDataService.GetSnapshot(player),
		makeProgressChanges(dailyCompleted, goalCompleted)
end

function PlayerDataService.BeginAscension(
	player: Player
): (boolean, string?, number?, CriticalTransaction?, any?)
	local state = getLoadedState(player)
	local entry = entries[player]
	if not state or not entry then
		return false, "NoData", nil, nil
	end
	if entry.CriticalOperationInProgress then
		return false, "DataBusy", nil, nil
	end
	if state.UpgradeLevel ~= UpgradeConfig.GetCount() then
		return false, "NotReady", nil, nil
	end

	entry.CriticalOperationInProgress = true
	local transaction: CriticalTransaction = {
		PreviousState = copyPlayerState(state),
	}
	local reward = AscensionConfig.GetStardustReward(state.AscensionCount)
	state.Energy = 0
	state.UpgradeLevel = 0
	state.Stardust += reward
	state.AscensionCount += 1
	local dailyCompleted = updateDailyProgress(state, "Ascend", 1)
	local goalCompleted = reconcileGoals(state)

	return true,
		nil,
		reward,
		transaction,
		makeProgressChanges(dailyCompleted, goalCompleted)
end

function PlayerDataService.BeginPermanentUpgradePurchase(
	player: Player,
	upgradeId: string
): (boolean, string?, any?, number?, CriticalTransaction?, any?)
	local state = getLoadedState(player)
	local entry = entries[player]
	if not state or not entry then
		return false, "NoData", nil, nil, nil
	end
	if entry.CriticalOperationInProgress then
		return false, "DataBusy", nil, nil, nil
	end

	local upgrade = AscensionConfig.GetPermanentUpgrade(upgradeId)
	if not upgrade then
		return false, "InvalidUpgrade", nil, nil, nil
	end

	local currentLevel = state.PermanentUpgrades[upgradeId] or 0
	local cost = AscensionConfig.GetNextUpgradeCost(upgradeId, currentLevel)
	if not cost then
		return false, "MaxLevel", upgrade, nil, nil
	end
	if state.Stardust < cost then
		return false, "NotEnoughStardust", upgrade, cost, nil
	end

	entry.CriticalOperationInProgress = true
	local transaction: CriticalTransaction = {
		PreviousState = copyPlayerState(state),
	}
	state.Stardust -= cost
	state.PermanentUpgrades[upgradeId] = currentLevel + 1
	local dailyCompleted = updateDailyProgress(state, "SpendStardust", cost)

	return true,
		nil,
		upgrade,
		cost,
		transaction,
		makeProgressChanges(dailyCompleted, false)
end

function PlayerDataService.BeginDailyQuestRefresh(
	player: Player,
	utcDay: number
): (boolean, string?, CriticalTransaction?)
	local state = getLoadedState(player)
	local entry = entries[player]
	if not state or not entry then
		return false, "NoData", nil
	end
	if entry.CriticalOperationInProgress then
		return false, "DataBusy", nil
	end
	if state.DailyQuestDay == utcDay then
		return false, "NoChange", nil
	end

	entry.CriticalOperationInProgress = true
	local transaction: CriticalTransaction = {
		PreviousState = copyPlayerState(state),
	}
	initializeDailyQuests(state, player.UserId, utcDay)
	return true, nil, transaction
end

function PlayerDataService.BeginDailyQuestClaim(
	player: Player,
	slot: number,
	utcDay: number
)
	local state = getLoadedState(player)
	local entry = entries[player]
	if not state or not entry then
		return false, "NoData", nil, nil
	end
	if entry.CriticalOperationInProgress then
		return false, "DataBusy", nil, nil
	end
	if state.DailyQuestDay ~= utcDay then
		return false, "DailyExpired", nil, nil
	end
	if slot ~= math.floor(slot) or slot < 1 or slot > QuestConfig.DailyQuestCount then
		return false, "InvalidSlot", nil, nil
	end

	local questId = state.DailyQuests[slot]
	local quest = if questId then QuestConfig.GetDailyQuest(questId) else nil
	if not quest then
		return false, "InvalidQuest", nil, nil
	end
	if state.DailyQuestClaimed[slot] then
		return false, "AlreadyClaimed", quest, nil
	end
	if (state.DailyQuestProgress[slot] or 0) < quest.Target then
		return false, "NotComplete", quest, nil
	end

	entry.CriticalOperationInProgress = true
	local transaction: CriticalTransaction = {
		PreviousState = copyPlayerState(state),
	}
	state.DailyQuestClaimed[slot] = true
	applyQuestReward(state, quest.Reward)
	return true, nil, quest, transaction
end

function PlayerDataService.BeginGoalClaim(player: Player, goalId: string)
	local state = getLoadedState(player)
	local entry = entries[player]
	if not state or not entry then
		return false, "NoData", nil, nil
	end
	if entry.CriticalOperationInProgress then
		return false, "DataBusy", nil, nil
	end

	local goal = QuestConfig.GetGoal(goalId)
	if not goal then
		return false, "InvalidGoal", nil, nil
	end
	if state.ClaimedGoals[goalId] then
		return false, "AlreadyClaimed", goal, nil
	end
	if QuestConfig.GetGoalProgress(goal, state) < goal.Target then
		return false, "NotComplete", goal, nil
	end

	entry.CriticalOperationInProgress = true
	local transaction: CriticalTransaction = {
		PreviousState = copyPlayerState(state),
	}
	state.CompletedGoals[goalId] = true
	state.ClaimedGoals[goalId] = true
	applyQuestReward(state, goal.Reward)
	return true, nil, goal, transaction
end

function PlayerDataService.CompleteCriticalOperation(player: Player): boolean
	local entry = entries[player]
	if not entry or not entry.CriticalOperationInProgress then
		return false
	end
	entry.CriticalOperationInProgress = false
	return true
end

function PlayerDataService.RollbackCriticalOperation(
	player: Player,
	transaction: CriticalTransaction
): boolean
	local entry = entries[player]
	if not entry or not entry.CriticalOperationInProgress then
		return false
	end
	entry.Data = copyPlayerState(transaction.PreviousState)
	entry.CriticalOperationInProgress = false
	return true
end

function PlayerDataService.GetCreatureBonuses(player: Player)
	local state = getLoadedState(player)
	if not state then
		return nil
	end
	return {
		IntervalMultiplier =
			AscensionConfig.GetCreatureIntervalMultiplier(state.PermanentUpgrades),
		PermanentUpgrades = copyPermanentUpgrades(state.PermanentUpgrades),
	}
end

return PlayerDataService
