local permanentUpgrades = {
	table.freeze({
		Id = "CosmicEfficiency",
		Name = "Cosmic Efficiency",
		Description = "+10% Energy/sec per level",
		MaxLevel = 5,
	}),
	table.freeze({
		Id = "CoreResonance",
		Name = "Core Resonance",
		Description = "+10% interaction Energy per level",
		MaxLevel = 5,
	}),
	table.freeze({
		Id = "CreatureMagnetism",
		Name = "Creature Magnetism",
		Description = "-5% creature spawn interval per level",
		MaxLevel = 5,
	}),
	table.freeze({
		Id = "RareSignal",
		Name = "Rare Signal",
		Description = "+10% Rare/Legendary weight per level",
		MaxLevel = 5,
	}),
}

local upgradesById = {}
for _, upgrade in permanentUpgrades do
	upgradesById[upgrade.Id] = upgrade
end

table.freeze(permanentUpgrades)
table.freeze(upgradesById)

local AscensionConfig = {
	EnergyBonusPerLevel = 0.1,
	InteractionBonusPerLevel = 0.1,
	CreatureIntervalReductionPerLevel = 0.05,
	RareWeightBonusPerLevel = 0.1,
}

function AscensionConfig.GetAllPermanentUpgrades()
	return permanentUpgrades
end

function AscensionConfig.GetPermanentUpgrade(upgradeId: string)
	return upgradesById[upgradeId]
end

function AscensionConfig.GetDefaultPermanentUpgrades(): { [string]: number }
	local defaults = {}
	for _, upgrade in permanentUpgrades do
		defaults[upgrade.Id] = 0
	end
	return defaults
end

function AscensionConfig.GetNextUpgradeCost(upgradeId: string, currentLevel: number): number?
	local upgrade = upgradesById[upgradeId]
	if not upgrade or currentLevel >= upgrade.MaxLevel then
		return nil
	end
	return currentLevel + 1
end

function AscensionConfig.GetStardustReward(ascensionCount: number): number
	return 1 + math.floor(math.max(0, ascensionCount) / 2)
end

function AscensionConfig.GetEnergyPerSecondMultiplier(permanentUpgrades): number
	return 1
		+ (permanentUpgrades.CosmicEfficiency or 0)
			* AscensionConfig.EnergyBonusPerLevel
end

function AscensionConfig.GetInteractionMultiplier(permanentUpgrades): number
	return 1
		+ (permanentUpgrades.CoreResonance or 0)
			* AscensionConfig.InteractionBonusPerLevel
end

function AscensionConfig.GetCreatureIntervalMultiplier(permanentUpgrades): number
	return 1
		- (permanentUpgrades.CreatureMagnetism or 0)
			* AscensionConfig.CreatureIntervalReductionPerLevel
end

function AscensionConfig.GetCreatureSpawnWeight(
	baseWeight: number,
	rarity: string,
	permanentUpgrades
): number
	if rarity ~= "Rare" and rarity ~= "Legendary" then
		return baseWeight
	end

	local rareSignalLevel = permanentUpgrades.RareSignal or 0
	return baseWeight * (1 + rareSignalLevel * AscensionConfig.RareWeightBonusPerLevel)
end

return table.freeze(AscensionConfig)
