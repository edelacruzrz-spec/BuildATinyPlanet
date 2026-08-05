local biomes = {
	table.freeze({
		Id = "Barren",
		Name = "BARREN PLANET",
		Number = 1,
		MinimumLevel = 0,
		ProgressTarget = 5,
	}),
	table.freeze({
		Id = "Verdant",
		Name = "VERDANT PLANET",
		Number = 2,
		MinimumLevel = 5,
		ProgressTarget = 10,
	}),
	table.freeze({
		Id = "Crystal",
		Name = "CRYSTAL PLANET",
		Number = 3,
		MinimumLevel = 10,
		ProgressTarget = 15,
	}),
	table.freeze({
		Id = "Tech",
		Name = "TECH PLANET",
		Number = 4,
		MinimumLevel = 15,
		ProgressTarget = 20,
	}),
}

local upgrades = {
	table.freeze({
		Level = 1,
		Name = "Tiny Generator",
		Cost = 25,
		EnergyPerSecond = 1,
		EnergyPerInteraction = 1,
		Biome = "Barren",
		VisualId = "TinyGenerator",
		Description = "A small generator gives the empty world its first pulse.",
	}),
	table.freeze({
		Level = 2,
		Name = "Energy Tree",
		Cost = 100,
		EnergyPerSecond = 2,
		EnergyPerInteraction = 2,
		Biome = "Barren",
		VisualId = "EnergyTree",
		Description = "A hardy luminous sapling takes root.",
	}),
	table.freeze({
		Level = 3,
		Name = "Crystal Field",
		Cost = 300,
		EnergyPerSecond = 4,
		EnergyPerInteraction = 3,
		Biome = "Barren",
		VisualId = "CrystalField",
		Description = "Dormant mineral shards emerge from the rock.",
	}),
	table.freeze({
		Level = 4,
		Name = "Energy Reactor",
		Cost = 1_000,
		EnergyPerSecond = 10,
		EnergyPerInteraction = 5,
		Biome = "Barren",
		VisualId = "EnergyReactor",
		Description = "A compact reactor prepares the planet for life.",
	}),
	table.freeze({
		Level = 5,
		Name = "Planet Core",
		Cost = 3_000,
		EnergyPerSecond = 25,
		EnergyPerInteraction = 10,
		Biome = "Barren",
		VisualId = "VerdantTransition",
		UnlocksBiome = "Verdant",
		Description = "The awakened core transforms the surface into a living world.",
	}),
	table.freeze({
		Level = 6,
		Name = "Moss Gardens",
		Cost = 8_000,
		EnergyPerSecond = 45,
		EnergyPerInteraction = 12,
		Biome = "Verdant",
		VisualId = "MossGardens",
		Description = "Soft gardens spread across the renewed ground.",
	}),
	table.freeze({
		Level = 7,
		Name = "Bloom Groves",
		Cost = 20_000,
		EnergyPerSecond = 80,
		EnergyPerInteraction = 15,
		Biome = "Verdant",
		VisualId = "BloomGroves",
		Description = "Colorful groves make the planet feel alive.",
	}),
	table.freeze({
		Level = 8,
		Name = "Living Canopy",
		Cost = 50_000,
		EnergyPerSecond = 140,
		EnergyPerInteraction = 20,
		Biome = "Verdant",
		VisualId = "LivingCanopy",
		Description = "A varied canopy captures and channels energy.",
	}),
	table.freeze({
		Level = 9,
		Name = "Vitality Springs",
		Cost = 120_000,
		EnergyPerSecond = 240,
		EnergyPerInteraction = 28,
		Biome = "Verdant",
		VisualId = "VitalitySprings",
		Description = "Glowing springs circulate life through the surface.",
	}),
	table.freeze({
		Level = 10,
		Name = "Worldroot Nexus",
		Cost = 300_000,
		EnergyPerSecond = 400,
		EnergyPerInteraction = 40,
		Biome = "Verdant",
		VisualId = "CrystalTransition",
		UnlocksBiome = "Crystal",
		Description = "The worldroot reaches deep mineral layers and awakens them.",
	}),
	table.freeze({
		Level = 11,
		Name = "Prism Deposits",
		Cost = 750_000,
		EnergyPerSecond = 650,
		EnergyPerInteraction = 55,
		Biome = "Crystal",
		VisualId = "PrismDeposits",
		Description = "Dense prism deposits amplify the core.",
	}),
	table.freeze({
		Level = 12,
		Name = "Resonant Spires",
		Cost = 1_800_000,
		EnergyPerSecond = 1_000,
		EnergyPerInteraction = 75,
		Biome = "Crystal",
		VisualId = "ResonantSpires",
		Description = "Tall mineral spires resonate with stored energy.",
	}),
	table.freeze({
		Level = 13,
		Name = "Mineral Conduits",
		Cost = 4_000_000,
		EnergyPerSecond = 1_600,
		EnergyPerInteraction = 100,
		Biome = "Crystal",
		VisualId = "MineralConduits",
		Description = "Crystal veins connect the deposits to the core.",
	}),
	table.freeze({
		Level = 14,
		Name = "Luminous Caverns",
		Cost = 9_000_000,
		EnergyPerSecond = 2_500,
		EnergyPerInteraction = 140,
		Biome = "Crystal",
		VisualId = "LuminousCaverns",
		Description = "Subsurface light spills through newly opened vents.",
	}),
	table.freeze({
		Level = 15,
		Name = "Crystal Heart",
		Cost = 20_000_000,
		EnergyPerSecond = 4_000,
		EnergyPerInteraction = 190,
		Biome = "Crystal",
		VisualId = "TechTransition",
		UnlocksBiome = "Tech",
		Description = "The mineral network becomes a foundation for advanced technology.",
	}),
	table.freeze({
		Level = 16,
		Name = "Circuit Foundations",
		Cost = 45_000_000,
		EnergyPerSecond = 6_500,
		EnergyPerInteraction = 260,
		Biome = "Tech",
		VisualId = "CircuitFoundations",
		Description = "Metal platforms establish a technological district.",
	}),
	table.freeze({
		Level = 17,
		Name = "Plasma Conduits",
		Cost = 100_000_000,
		EnergyPerSecond = 10_000,
		EnergyPerInteraction = 350,
		Biome = "Tech",
		VisualId = "PlasmaConduits",
		Description = "Bright conduits carry power around the planet.",
	}),
	table.freeze({
		Level = 18,
		Name = "Quantum Forge",
		Cost = 220_000_000,
		EnergyPerSecond = 16_000,
		EnergyPerInteraction = 475,
		Biome = "Tech",
		VisualId = "QuantumForge",
		Description = "A precision forge converts crystal energy into advanced components.",
	}),
	table.freeze({
		Level = 19,
		Name = "Orbital Relays",
		Cost = 500_000_000,
		EnergyPerSecond = 25_000,
		EnergyPerInteraction = 650,
		Biome = "Tech",
		VisualId = "OrbitalRelays",
		Description = "Relay towers synchronize the planet-wide grid.",
	}),
	table.freeze({
		Level = 20,
		Name = "Singularity Reactor",
		Cost = 1_200_000_000,
		EnergyPerSecond = 40_000,
		EnergyPerInteraction = 900,
		Biome = "Tech",
		VisualId = "SingularityReactor",
		Description = "The ultimate reactor marks the current edge of planetary progress.",
	}),
}

table.freeze(biomes)
table.freeze(upgrades)

local UpgradeConfig = {}

function UpgradeConfig.GetUpgrade(level: number)
	return upgrades[level]
end

function UpgradeConfig.GetNextUpgrade(currentLevel: number)
	return upgrades[currentLevel + 1]
end

function UpgradeConfig.GetStatsForLevel(level: number)
	if level <= 0 then
		return {
			EnergyPerSecond = 0,
			EnergyPerInteraction = 1,
		}
	end

	local upgrade = upgrades[math.clamp(math.floor(level), 1, #upgrades)]
	return {
		EnergyPerSecond = upgrade.EnergyPerSecond,
		EnergyPerInteraction = upgrade.EnergyPerInteraction,
	}
end

function UpgradeConfig.GetBiomeForLevel(level: number)
	local safeLevel = math.clamp(math.floor(level), 0, #upgrades)

	for index = #biomes, 1, -1 do
		local biome = biomes[index]
		if safeLevel >= biome.MinimumLevel then
			return biome
		end
	end

	return biomes[1]
end

function UpgradeConfig.GetBiomeById(biomeId: string)
	for _, biome in biomes do
		if biome.Id == biomeId then
			return biome
		end
	end

	return nil
end

function UpgradeConfig.GetBiomeUnlockedAtLevel(level: number)
	local upgrade = upgrades[level]
	if not upgrade or not upgrade.UnlocksBiome then
		return nil
	end

	return UpgradeConfig.GetBiomeById(upgrade.UnlocksBiome)
end

function UpgradeConfig.GetCount(): number
	return #upgrades
end

function UpgradeConfig.GetBiomeCount(): number
	return #biomes
end

return table.freeze(UpgradeConfig)
