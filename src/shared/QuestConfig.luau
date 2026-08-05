local DAILY_QUEST_COUNT = 3
local MAX_UPGRADE_LEVEL = 20

local function freezeReward(rewardType: string, amount: number)
	return table.freeze({
		Type = rewardType,
		Amount = amount,
	})
end

local dailyQuests = {
	table.freeze({
		Id = "earn_energy_5k",
		Name = "Powering Up",
		Description = "Earn 5,000 Energy",
		Type = "EarnEnergy",
		Target = 5_000,
		Reward = freezeReward("Energy", 1_000),
	}),
	table.freeze({
		Id = "earn_energy_50k",
		Name = "Energy Surge",
		Description = "Earn 50,000 Energy",
		Type = "EarnEnergy",
		Target = 50_000,
		Reward = freezeReward("Energy", 10_000),
		MinHighestUpgradeLevel = 5,
	}),
	table.freeze({
		Id = "earn_energy_500k",
		Name = "Planetary Power",
		Description = "Earn 500,000 Energy",
		Type = "EarnEnergy",
		Target = 500_000,
		Reward = freezeReward("Energy", 75_000),
		MinHighestUpgradeLevel = 10,
	}),
	table.freeze({
		Id = "buy_2_upgrades",
		Name = "World Builder",
		Description = "Buy 2 upgrades",
		Type = "BuyUpgrades",
		Target = 2,
		Reward = freezeReward("Energy", 1_000),
	}),
	table.freeze({
		Id = "buy_3_upgrades",
		Name = "Rapid Growth",
		Description = "Buy 3 upgrades",
		Type = "BuyUpgrades",
		Target = 3,
		Reward = freezeReward("Energy", 5_000),
		MinHighestUpgradeLevel = 5,
	}),
	table.freeze({
		Id = "discover_1_creature",
		Name = "New Life",
		Description = "Discover 1 new creature",
		Type = "DiscoverCreatures",
		Target = 1,
		Reward = freezeReward("Energy", 1_500),
	}),
	table.freeze({
		Id = "discover_2_creatures",
		Name = "Creature Watch",
		Description = "Discover 2 new creatures",
		Type = "DiscoverCreatures",
		Target = 2,
		Reward = freezeReward("Energy", 7_500),
		MinHighestUpgradeLevel = 5,
	}),
	table.freeze({
		Id = "reach_verdant",
		Name = "Reach Verdant Planet",
		Description = "Reach upgrade level 5",
		Type = "ReachUpgradeLevel",
		Target = 5,
		Reward = freezeReward("Energy", 4_000),
	}),
	table.freeze({
		Id = "reach_crystal",
		Name = "Reach Crystal Planet",
		Description = "Reach upgrade level 10",
		Type = "ReachUpgradeLevel",
		Target = 10,
		Reward = freezeReward("Energy", 40_000),
		MinHighestUpgradeLevel = 5,
	}),
	table.freeze({
		Id = "reach_tech",
		Name = "Reach Tech Planet",
		Description = "Reach upgrade level 15",
		Type = "ReachUpgradeLevel",
		Target = 15,
		Reward = freezeReward("Energy", 250_000),
		MinHighestUpgradeLevel = 10,
	}),
	table.freeze({
		Id = "ascend_once",
		Name = "Beyond the Horizon",
		Description = "Ascend once",
		Type = "Ascend",
		Target = 1,
		Reward = freezeReward("Stardust", 1),
	}),
	table.freeze({
		Id = "spend_1_stardust",
		Name = "Cosmic Investment",
		Description = "Spend 1 Stardust on Cosmic Upgrades",
		Type = "SpendStardust",
		Target = 1,
		Reward = freezeReward("Energy", 250_000),
	}),
}

local goals = {
	table.freeze({
		Id = "first_steps",
		Name = "First Steps",
		Description = "Buy your first upgrade",
		Type = "HighestUpgradeLevel",
		Target = 1,
		Reward = freezeReward("Energy", 500),
	}),
	table.freeze({
		Id = "growing_world",
		Name = "Growing World",
		Description = "Reach Verdant Planet",
		Type = "HighestUpgradeLevel",
		Target = 5,
		Reward = freezeReward("Energy", 5_000),
	}),
	table.freeze({
		Id = "crystal_explorer",
		Name = "Crystal Explorer",
		Description = "Reach Crystal Planet",
		Type = "HighestUpgradeLevel",
		Target = 10,
		Reward = freezeReward("Energy", 50_000),
	}),
	table.freeze({
		Id = "technological_age",
		Name = "Technological Age",
		Description = "Reach Tech Planet",
		Type = "HighestUpgradeLevel",
		Target = 15,
		Reward = freezeReward("Energy", 250_000),
	}),
	table.freeze({
		Id = "creature_finder",
		Name = "Creature Finder",
		Description = "Discover 4 creatures",
		Type = "DiscoveredCreatures",
		Target = 4,
		Reward = freezeReward("Energy", 10_000),
	}),
	table.freeze({
		Id = "collector",
		Name = "Collector",
		Description = "Discover 8 creatures",
		Type = "DiscoveredCreatures",
		Target = 8,
		Reward = freezeReward("Stardust", 1),
	}),
	table.freeze({
		Id = "first_ascension",
		Name = "First Ascension",
		Description = "Complete an Ascension",
		Type = "AscensionCount",
		Target = 1,
		Reward = freezeReward("Stardust", 1),
	}),
	table.freeze({
		Id = "cosmic_traveler",
		Name = "Cosmic Traveler",
		Description = "Complete 5 Ascensions",
		Type = "AscensionCount",
		Target = 5,
		Reward = freezeReward("Stardust", 3),
	}),
}

local dailyById = {}
for _, quest in dailyQuests do
	dailyById[quest.Id] = quest
end

local goalsById = {}
for _, goal in goals do
	goalsById[goal.Id] = goal
end

table.freeze(dailyQuests)
table.freeze(dailyById)
table.freeze(goals)
table.freeze(goalsById)

local QuestConfig = {
	DailyQuestCount = DAILY_QUEST_COUNT,
}

local function countDiscovered(discoveredCreatures): number
	local count = 0
	local collection = discoveredCreatures or {}
	for _, isDiscovered in collection do
		if isDiscovered then
			count += 1
		end
	end
	return count
end

local function canSpendStardust(state): boolean
	if (state.Stardust or 0) < 1 then
		return false
	end

	local permanentUpgrades = state.PermanentUpgrades or {}
	for _, level in permanentUpgrades do
		if type(level) == "number" and level < 5 then
			return true
		end
	end
	return false
end

function QuestConfig.GetCurrentUtcDay(timestamp: number?): number
	return math.floor((timestamp or os.time()) / 86_400)
end

function QuestConfig.GetDailyCatalog()
	return dailyQuests
end

function QuestConfig.GetDailyQuest(questId: string)
	return dailyById[questId]
end

function QuestConfig.GetGoals()
	return goals
end

function QuestConfig.GetGoal(goalId: string)
	return goalsById[goalId]
end

function QuestConfig.IsDailyEligible(quest, state): boolean
	local highestLevel = state.HighestUpgradeLevelReached or state.UpgradeLevel or 0
	if quest.MinHighestUpgradeLevel and highestLevel < quest.MinHighestUpgradeLevel then
		return false
	end

	if quest.Type == "DiscoverCreatures" then
		return 16 - countDiscovered(state.DiscoveredCreatures) >= quest.Target
	elseif quest.Type == "ReachUpgradeLevel" then
		return (state.UpgradeLevel or 0) < quest.Target
	elseif quest.Type == "Ascend" then
		return (state.UpgradeLevel or 0) >= 15 or (state.AscensionCount or 0) > 0
	elseif quest.Type == "SpendStardust" then
		return canSpendStardust(state)
	elseif quest.Type == "BuyUpgrades" then
		local remainingThisRun = MAX_UPGRADE_LEVEL - (state.UpgradeLevel or 0)
		return remainingThisRun >= quest.Target or (state.AscensionCount or 0) > 0
	end

	return true
end

function QuestConfig.GenerateDailyQuestIds(state, userId: number, utcDay: number): { string }
	local eligible = {}
	for _, quest in dailyQuests do
		if QuestConfig.IsDailyEligible(quest, state) then
			table.insert(eligible, quest)
		end
	end

	local seed = bit32.bxor(
		math.floor(math.abs(userId)) % 2_147_483_647,
		(utcDay * 97_531) % 2_147_483_647
	)
	local random = Random.new(seed)
	for index = #eligible, 2, -1 do
		local swapIndex = random:NextInteger(1, index)
		eligible[index], eligible[swapIndex] = eligible[swapIndex], eligible[index]
	end

	local selected = {}
	local selectedIds = {}
	local usedTypes = {}

	for _, quest in eligible do
		if #selected >= DAILY_QUEST_COUNT then
			break
		end
		if not usedTypes[quest.Type] then
			table.insert(selected, quest.Id)
			selectedIds[quest.Id] = true
			usedTypes[quest.Type] = true
		end
	end

	for _, quest in eligible do
		if #selected >= DAILY_QUEST_COUNT then
			break
		end
		if not selectedIds[quest.Id] then
			table.insert(selected, quest.Id)
			selectedIds[quest.Id] = true
		end
	end

	assert(#selected == DAILY_QUEST_COUNT, "Quest catalog must always provide three eligible missions")
	return selected
end

function QuestConfig.GetInitialDailyProgress(questId: string, state): number
	local quest = dailyById[questId]
	if not quest then
		return 0
	end
	if quest.Type == "ReachUpgradeLevel" then
		return math.min(state.UpgradeLevel or 0, quest.Target)
	end
	return 0
end

function QuestConfig.GetGoalProgress(goal, state): number
	if goal.Type == "HighestUpgradeLevel" then
		return state.HighestUpgradeLevelReached or state.UpgradeLevel or 0
	elseif goal.Type == "DiscoveredCreatures" then
		return countDiscovered(state.DiscoveredCreatures)
	elseif goal.Type == "AscensionCount" then
		return state.AscensionCount or 0
	end
	return 0
end

return table.freeze(QuestConfig)
