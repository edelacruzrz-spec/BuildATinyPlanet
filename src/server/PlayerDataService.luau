local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AscensionConfig = require(ReplicatedStorage:WaitForChild("AscensionConfig"))
local CreatureConfig = require(ReplicatedStorage:WaitForChild("CreatureConfig"))
local GameConstants = require(ReplicatedStorage:WaitForChild("GameConstants"))
local UpgradeConfig = require(ReplicatedStorage:WaitForChild("UpgradeConfig"))

export type LoadStatus = "Loading" | "Loaded" | "LoadFailed"

export type PlayerState = {
	Energy: number,
	UpgradeLevel: number,
	TotalEnergyEarned: number,
	DiscoveredCreatures: { [string]: boolean },
	Stardust: number,
	AscensionCount: number,
	PermanentUpgrades: { [string]: number },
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

local function copyPlayerState(state: PlayerState): PlayerState
	return {
		Energy = state.Energy,
		UpgradeLevel = state.UpgradeLevel,
		TotalEnergyEarned = state.TotalEnergyEarned,
		DiscoveredCreatures = copyDiscoveredCreatures(state.DiscoveredCreatures),
		Stardust = state.Stardust,
		AscensionCount = state.AscensionCount,
		PermanentUpgrades = copyPermanentUpgrades(state.PermanentUpgrades),
	}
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
		PermanentUpgrades = copyPermanentUpgrades(loadedState.PermanentUpgrades),
	}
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

function PlayerDataService.DiscoverCreature(player: Player, creatureId: string): (boolean, string?)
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
	return true, nil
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
		PermanentUpgrades = copyPermanentUpgrades(state.PermanentUpgrades),
		AscensionReward = AscensionConfig.GetStardustReward(state.AscensionCount),
		CanAscend = state.UpgradeLevel == UpgradeConfig.GetCount(),
		CanAffordNextUpgrade = nextUpgrade ~= nil and state.Energy >= nextUpgrade.Cost,
		IsComplete = nextUpgrade == nil,
	}
end

-- TEMPORARY STUDIO-ONLY PROFILE RESET SUPPORT.
function PlayerDataService.ResetProfileForStudio(player: Player)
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
	state.PermanentUpgrades =
		copyPermanentUpgrades(GameConstants.InitialState.PermanentUpgrades)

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
	state.Energy = math.min(state.Energy + wholeAmount, GameConstants.MaxPersistentInteger)
	state.TotalEnergyEarned = math.min(
		state.TotalEnergyEarned + wholeAmount,
		GameConstants.MaxPersistentInteger
	)

	return PlayerDataService.GetSnapshot(player)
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

	return true, nil, nextUpgrade, PlayerDataService.GetSnapshot(player)
end

function PlayerDataService.BeginAscension(
	player: Player
): (boolean, string?, number?, CriticalTransaction?)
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

	return true, nil, reward, transaction
end

function PlayerDataService.BeginPermanentUpgradePurchase(
	player: Player,
	upgradeId: string
): (boolean, string?, any?, number?, CriticalTransaction?)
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

	return true, nil, upgrade, cost, transaction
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
