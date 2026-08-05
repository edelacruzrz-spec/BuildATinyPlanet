local GameConstants = {
	RemotesFolderName = "TinyPlanetRemotes",
	PlanetFolderName = "PlayerPlanets",

	CoreInteractionCooldown = 0.2,
	PurchaseCooldown = 0.35,
	StateRequestCooldown = 0.15,
	CreatureDiscoverCooldown = 0.5,

	DataStoreName = "BuildATinyPlanet_PlayerData_v1",
	DataSchemaVersion = 4,
	DataStoreKeyPrefix = "Player_",
	AutosaveInterval = 90,
	DataStoreMaxAttempts = 3,
	DataStoreRetryBaseDelay = 1,
	SessionLockTimeout = 300,
	MaxPersistentInteger = 9_000_000_000_000_000,

	CreatureMaxActive = 3,
	CreatureSpawnMinInterval = 20,
	CreatureSpawnMaxInterval = 35,
	CreatureMoveMinInterval = 5,
	CreatureMoveMaxInterval = 9,
	CreatureMoveMinDuration = 2.5,
	CreatureMoveMaxDuration = 4.5,
	CreatureMinimumSeparation = 5.5,
	CreatureDiscoverDistance = 10,

	PlanetSpacing = 120,
	PlanetColumns = 4,
	PlanetHeight = 60,

	InitialState = table.freeze({
		Energy = 0,
		UpgradeLevel = 0,
		TotalEnergyEarned = 0,
		DiscoveredCreatures = table.freeze({}),
		Stardust = 0,
		AscensionCount = 0,
		HighestUpgradeLevelReached = 0,
		PermanentUpgrades = table.freeze({
			CosmicEfficiency = 0,
			CoreResonance = 0,
			CreatureMagnetism = 0,
			RareSignal = 0,
		}),
		DailyQuestDay = 0,
		DailyQuests = table.freeze({}),
		DailyQuestProgress = table.freeze({}),
		DailyQuestClaimed = table.freeze({}),
		CompletedGoals = table.freeze({}),
		ClaimedGoals = table.freeze({}),
	}),
}

return table.freeze(GameConstants)
