local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CreatureConfig = require(ReplicatedStorage:WaitForChild("CreatureConfig"))
local GameConstants = require(ReplicatedStorage:WaitForChild("GameConstants"))
local UpgradeConfig = require(ReplicatedStorage:WaitForChild("UpgradeConfig"))

export type LoadStatus = "Loading" | "Loaded" | "LoadFailed"

export type PlayerState = {
	Energy: number,
	UpgradeLevel: number,
	TotalEnergyEarned: number,
	DiscoveredCreatures: { [string]: boolean },
}

type PlayerEntry = {
	Status: LoadStatus,
	Data: PlayerState?,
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
		}
		return
	end

	entry.Status = "LoadFailed"
	entry.Data = nil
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

	return {
		Energy = state.Energy,
		UpgradeLevel = state.UpgradeLevel,
		TotalEnergyEarned = state.TotalEnergyEarned,
		DiscoveredCreatures = copyDiscoveredCreatures(state.DiscoveredCreatures),
	}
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

	return UpgradeConfig.GetStatsForLevel(state.UpgradeLevel)
end

function PlayerDataService.GetSnapshot(player: Player)
	local state = getLoadedState(player)
	if not state then
		return nil
	end

	local stats = UpgradeConfig.GetStatsForLevel(state.UpgradeLevel)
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

	state.Energy = GameConstants.InitialState.Energy
	state.UpgradeLevel = GameConstants.InitialState.UpgradeLevel
	state.TotalEnergyEarned = GameConstants.InitialState.TotalEnergyEarned
	state.DiscoveredCreatures = {}

	return PlayerDataService.GetSnapshot(player)
end

function PlayerDataService.AddEnergy(player: Player, amount: number)
	local state = getLoadedState(player)
	if not state then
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

return PlayerDataService
