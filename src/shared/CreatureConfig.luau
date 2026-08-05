local biomes = table.freeze({
	"Barren",
	"Verdant",
	"Crystal",
	"Tech",
})

local rarityRanks = table.freeze({
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Legendary = 4,
})

local rarityColors = table.freeze({
	Common = Color3.fromRGB(178, 188, 197),
	Uncommon = Color3.fromRGB(91, 218, 139),
	Rare = Color3.fromRGB(91, 170, 255),
	Legendary = Color3.fromRGB(225, 126, 255),
})

local biomeColors = table.freeze({
	Barren = Color3.fromRGB(178, 147, 112),
	Verdant = Color3.fromRGB(102, 196, 106),
	Crystal = Color3.fromRGB(105, 196, 255),
	Tech = Color3.fromRGB(171, 105, 242),
})

local creatures = {
	table.freeze({
		Id = "dustling",
		Name = "Dustling",
		Biome = "Barren",
		Rarity = "Common",
		RequiredUpgradeLevel = 1,
		SpawnWeight = 60,
		VisualId = "Dustling",
	}),
	table.freeze({
		Id = "pebble_hopper",
		Name = "Pebble Hopper",
		Biome = "Barren",
		Rarity = "Uncommon",
		RequiredUpgradeLevel = 2,
		SpawnWeight = 28,
		VisualId = "PebbleHopper",
	}),
	table.freeze({
		Id = "dune_burrower",
		Name = "Dune Burrower",
		Biome = "Barren",
		Rarity = "Rare",
		RequiredUpgradeLevel = 3,
		SpawnWeight = 10,
		VisualId = "DuneBurrower",
	}),
	table.freeze({
		Id = "ancient_stonekin",
		Name = "Ancient Stonekin",
		Biome = "Barren",
		Rarity = "Legendary",
		RequiredUpgradeLevel = 4,
		SpawnWeight = 2,
		VisualId = "AncientStonekin",
	}),
	table.freeze({
		Id = "sproutling",
		Name = "Sproutling",
		Biome = "Verdant",
		Rarity = "Common",
		RequiredUpgradeLevel = 5,
		SpawnWeight = 60,
		VisualId = "Sproutling",
	}),
	table.freeze({
		Id = "mossback_hopper",
		Name = "Mossback Hopper",
		Biome = "Verdant",
		Rarity = "Uncommon",
		RequiredUpgradeLevel = 6,
		SpawnWeight = 28,
		VisualId = "MossbackHopper",
	}),
	table.freeze({
		Id = "bloomtail",
		Name = "Bloomtail",
		Biome = "Verdant",
		Rarity = "Rare",
		RequiredUpgradeLevel = 8,
		SpawnWeight = 10,
		VisualId = "Bloomtail",
	}),
	table.freeze({
		Id = "grove_spirit",
		Name = "Grove Spirit",
		Biome = "Verdant",
		Rarity = "Legendary",
		RequiredUpgradeLevel = 9,
		SpawnWeight = 2,
		VisualId = "GroveSpirit",
	}),
	table.freeze({
		Id = "shardling",
		Name = "Shardling",
		Biome = "Crystal",
		Rarity = "Common",
		RequiredUpgradeLevel = 10,
		SpawnWeight = 60,
		VisualId = "Shardling",
	}),
	table.freeze({
		Id = "prism_hopper",
		Name = "Prism Hopper",
		Biome = "Crystal",
		Rarity = "Uncommon",
		RequiredUpgradeLevel = 11,
		SpawnWeight = 28,
		VisualId = "PrismHopper",
	}),
	table.freeze({
		Id = "lumen_wisp",
		Name = "Lumen Wisp",
		Biome = "Crystal",
		Rarity = "Rare",
		RequiredUpgradeLevel = 13,
		SpawnWeight = 10,
		VisualId = "LumenWisp",
	}),
	table.freeze({
		Id = "prismatic_guardian",
		Name = "Prismatic Guardian",
		Biome = "Crystal",
		Rarity = "Legendary",
		RequiredUpgradeLevel = 14,
		SpawnWeight = 2,
		VisualId = "PrismaticGuardian",
	}),
	table.freeze({
		Id = "sparkbot",
		Name = "Sparkbot",
		Biome = "Tech",
		Rarity = "Common",
		RequiredUpgradeLevel = 15,
		SpawnWeight = 60,
		VisualId = "Sparkbot",
	}),
	table.freeze({
		Id = "circuit_crawler",
		Name = "Circuit Crawler",
		Biome = "Tech",
		Rarity = "Uncommon",
		RequiredUpgradeLevel = 16,
		SpawnWeight = 28,
		VisualId = "CircuitCrawler",
	}),
	table.freeze({
		Id = "plasma_drone",
		Name = "Plasma Drone",
		Biome = "Tech",
		Rarity = "Rare",
		RequiredUpgradeLevel = 18,
		SpawnWeight = 10,
		VisualId = "PlasmaDrone",
	}),
	table.freeze({
		Id = "quantum_entity",
		Name = "Quantum Entity",
		Biome = "Tech",
		Rarity = "Legendary",
		RequiredUpgradeLevel = 20,
		SpawnWeight = 2,
		VisualId = "QuantumEntity",
	}),
}

local creaturesById = {}
for _, creature in creatures do
	creaturesById[creature.Id] = creature
end

table.freeze(creatures)
table.freeze(creaturesById)

local CreatureConfig = {}

function CreatureConfig.GetAll()
	return creatures
end

function CreatureConfig.GetById(creatureId: string)
	return creaturesById[creatureId]
end

function CreatureConfig.IsValidId(creatureId: string): boolean
	return creaturesById[creatureId] ~= nil
end

function CreatureConfig.GetAvailableForLevel(upgradeLevel: number)
	local available = {}
	for _, creature in creatures do
		if creature.RequiredUpgradeLevel <= upgradeLevel then
			table.insert(available, creature)
		end
	end
	return available
end

function CreatureConfig.GetBiomeOrder()
	return biomes
end

function CreatureConfig.GetRarityRank(rarity: string): number
	return rarityRanks[rarity] or 0
end

function CreatureConfig.GetRarityColor(rarity: string): Color3
	return rarityColors[rarity] or Color3.fromRGB(178, 188, 197)
end

function CreatureConfig.GetBiomeColor(biome: string): Color3
	return biomeColors[biome] or Color3.fromRGB(178, 188, 197)
end

function CreatureConfig.GetCount(): number
	return #creatures
end

return table.freeze(CreatureConfig)
