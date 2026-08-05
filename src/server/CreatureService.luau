local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AscensionConfig = require(ReplicatedStorage:WaitForChild("AscensionConfig"))
local CreatureConfig = require(ReplicatedStorage:WaitForChild("CreatureConfig"))
local GameConstants = require(ReplicatedStorage:WaitForChild("GameConstants"))
local CreatureVisuals = require(script.Parent:WaitForChild("CreatureVisuals"))
local PlanetService = require(script.Parent:WaitForChild("PlanetService"))
local PlayerDataService = require(script.Parent:WaitForChild("PlayerDataService"))
local RateLimiter = require(script.Parent:WaitForChild("RateLimiter"))

type ActiveCreature = {
	Model: Model,
	Root: BasePart,
	Prompt: ProximityPrompt,
	PromptConnection: RBXScriptConnection,
	Creature: any,
	Alive: boolean,
	TargetPosition: Vector3,
	MovementTween: Tween?,
}

type PlayerCreatureState = {
	Active: { [Model]: ActiveCreature },
	OnDiscovered: (Player, any, boolean, any?) -> (),
}

local states: { [Player]: PlayerCreatureState } = {}
local randomGenerator = Random.new()

local CreatureService = {}

local function getActiveCount(state: PlayerCreatureState): number
	local count = 0
	for _ in state.Active do
		count += 1
	end
	return count
end

local function isFarEnoughFromActive(
	state: PlayerCreatureState,
	position: Vector3,
	ignoredCreature: ActiveCreature?
): boolean
	for _, activeCreature in state.Active do
		if activeCreature ~= ignoredCreature and activeCreature.Alive then
			if
				(activeCreature.TargetPosition - position).Magnitude
					< GameConstants.CreatureMinimumSeparation
				or (activeCreature.Root.Position - position).Magnitude
					< GameConstants.CreatureMinimumSeparation
			then
				return false
			end
		end
	end
	return true
end

local function chooseSpawnPoint(
	player: Player,
	state: PlayerCreatureState,
	biome: string,
	ignoredCreature: ActiveCreature?
): Vector3?
	local candidates = PlanetService.GetCreatureSpawnPoints(player, biome)
	local validCandidates = {}

	for _, candidate in candidates do
		if isFarEnoughFromActive(state, candidate, ignoredCreature) then
			table.insert(validCandidates, candidate)
		end
	end

	if #validCandidates == 0 then
		return nil
	end

	return validCandidates[randomGenerator:NextInteger(1, #validCandidates)]
end

local function chooseWeightedCreature(upgradeLevel: number, permanentUpgrades)
	local available = CreatureConfig.GetAvailableForLevel(upgradeLevel)
	if #available == 0 then
		return nil
	end

	local totalWeight = 0
	for _, creature in available do
		totalWeight += AscensionConfig.GetCreatureSpawnWeight(
			creature.SpawnWeight,
			creature.Rarity,
			permanentUpgrades
		)
	end

	local roll = randomGenerator:NextNumber(0, totalWeight)
	local cumulativeWeight = 0
	for _, creature in available do
		cumulativeWeight += AscensionConfig.GetCreatureSpawnWeight(
			creature.SpawnWeight,
			creature.Rarity,
			permanentUpgrades
		)
		if roll <= cumulativeWeight then
			return creature
		end
	end

	return available[#available]
end

local function emitDiscoveryEffect(activeCreature: ActiveCreature)
	local rarityRank = CreatureConfig.GetRarityRank(activeCreature.Creature.Rarity)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "DiscoveryBurst"
	emitter.Color = ColorSequence.new(CreatureConfig.GetRarityColor(activeCreature.Creature.Rarity))
	emitter.LightEmission = 0.75
	emitter.Lifetime = NumberRange.new(0.45, 0.75)
	emitter.Rate = 0
	emitter.Speed = NumberRange.new(1.5, 3)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18 + rarityRank * 0.025),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = activeCreature.Root
	emitter:Emit(4 + rarityRank * 3)
end

local function removeActiveCreature(
	state: PlayerCreatureState,
	activeCreature: ActiveCreature,
	withEffect: boolean
)
	if not activeCreature.Alive then
		return
	end

	activeCreature.Alive = false
	state.Active[activeCreature.Model] = nil
	activeCreature.Prompt.Enabled = false
	activeCreature.PromptConnection:Disconnect()

	if activeCreature.MovementTween then
		activeCreature.MovementTween:Cancel()
		activeCreature.MovementTween = nil
	end

	if not withEffect or not activeCreature.Model.Parent then
		activeCreature.Model:Destroy()
		return
	end

	emitDiscoveryEffect(activeCreature)
	local fadeInfo = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, descendant in activeCreature.Model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant ~= activeCreature.Root then
			TweenService:Create(descendant, fadeInfo, {
				Transparency = 1,
				Size = descendant.Size * 0.7,
			}):Play()
		end
	end

	task.delay(0.4, function()
		if activeCreature.Model.Parent then
			activeCreature.Model:Destroy()
		end
	end)
end

local function isPlayerCloseEnough(player: Player, position: Vector3): boolean
	local character = player.Character
	if not character then
		return false
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return false
	end

	return (root.Position - position).Magnitude <= GameConstants.CreatureDiscoverDistance
end

local function handleDiscovery(
	owner: Player,
	state: PlayerCreatureState,
	activeCreature: ActiveCreature,
	triggeringPlayer: Player
)
	if triggeringPlayer ~= owner then
		return
	end

	if states[owner] ~= state or not activeCreature.Alive or not activeCreature.Model.Parent then
		return
	end

	if not PlayerDataService.IsLoaded(owner) then
		return
	end

	if not RateLimiter.Allow(owner.UserId, "DiscoverCreature", GameConstants.CreatureDiscoverCooldown) then
		return
	end

	if not isPlayerCloseEnough(owner, activeCreature.Root.Position) then
		return
	end

	local isNew, discoveryError, progressChanges =
		PlayerDataService.DiscoverCreature(owner, activeCreature.Creature.Id)
	if discoveryError ~= nil and discoveryError ~= "AlreadyDiscovered" then
		return
	end

	local callbackSuccess, callbackError = pcall(
		state.OnDiscovered,
		owner,
		activeCreature.Creature,
		isNew,
		progressChanges
	)
	if not callbackSuccess then
		warn(
			string.format(
				"[CreatureService] Discovery callback failed for UserId %d: %s",
				owner.UserId,
				tostring(callbackError)
			)
		)
	end

	removeActiveCreature(state, activeCreature, true)
end

local function startMovement(player: Player, state: PlayerCreatureState, activeCreature: ActiveCreature)
	task.spawn(function()
		while states[player] == state and activeCreature.Alive and player.Parent == Players do
			task.wait(
				randomGenerator:NextNumber(
					GameConstants.CreatureMoveMinInterval,
					GameConstants.CreatureMoveMaxInterval
				)
			)

			if states[player] ~= state or not activeCreature.Alive or not activeCreature.Root.Parent then
				break
			end

			local destination =
				chooseSpawnPoint(player, state, activeCreature.Creature.Biome, activeCreature)
			if not destination or (destination - activeCreature.Root.Position).Magnitude < 2 then
				continue
			end

			activeCreature.TargetPosition = destination
			local direction = destination - activeCreature.Root.Position
			local targetCFrame = CFrame.lookAt(
				destination,
				destination + Vector3.new(direction.X, 0, direction.Z)
			)
			local movementTween = TweenService:Create(
				activeCreature.Root,
				TweenInfo.new(
					randomGenerator:NextNumber(
						GameConstants.CreatureMoveMinDuration,
						GameConstants.CreatureMoveMaxDuration
					),
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut
				),
				{ CFrame = targetCFrame }
			)
			activeCreature.MovementTween = movementTween
			movementTween:Play()
			movementTween.Completed:Wait()
			activeCreature.MovementTween = nil
		end
	end)
end

function CreatureService.TrySpawn(player: Player): (boolean, string?)
	local state = states[player]
	if not state or player.Parent ~= Players then
		return false, "NotActive"
	end

	if not PlayerDataService.IsLoaded(player) then
		return false, "DataNotLoaded"
	end

	if getActiveCount(state) >= GameConstants.CreatureMaxActive then
		return false, "AtCapacity"
	end

	local snapshot = PlayerDataService.GetSnapshot(player)
	if not snapshot then
		return false, "NoSnapshot"
	end

	local creature = chooseWeightedCreature(
		snapshot.UpgradeLevel,
		snapshot.PermanentUpgrades
	)
	if not creature then
		return false, "NoEligibleCreatures"
	end

	local spawnPosition = chooseSpawnPoint(player, state, creature.Biome, nil)
	if not spawnPosition then
		return false, "NoSpawnPoint"
	end

	local container = PlanetService.GetCreatureContainer(player)
	if not container then
		return false, "NoPlanet"
	end

	local spawnCFrame = CFrame.new(spawnPosition)
		* CFrame.Angles(0, math.rad(randomGenerator:NextInteger(0, 359)), 0)
	local model = CreatureVisuals.Create(creature, container, spawnCFrame)
	if not model or not model.PrimaryPart then
		if model then
			model:Destroy()
		end
		return false, "VisualCreationFailed"
	end

	model:SetAttribute("CreatureId", creature.Id)
	model:SetAttribute("OwnerUserId", player.UserId)
	model:SetAttribute("Rarity", creature.Rarity)

	local root = model.PrimaryPart
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DiscoverCreature"
	prompt.ActionText = "DISCOVER"
	prompt.ObjectText = creature.Name
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.ClickablePrompt = true
	prompt.Parent = root

	local activeCreature = {} :: any
	activeCreature.Model = model
	activeCreature.Root = root
	activeCreature.Prompt = prompt
	activeCreature.Creature = creature
	activeCreature.Alive = true
	activeCreature.TargetPosition = spawnPosition
	activeCreature.MovementTween = nil
	activeCreature.PromptConnection = prompt.Triggered:Connect(function(triggeringPlayer)
		handleDiscovery(player, state, activeCreature, triggeringPlayer)
	end)

	state.Active[model] = activeCreature
	startMovement(player, state, activeCreature)

	return true, nil
end

function CreatureService.StartPlayer(
	player: Player,
	onDiscovered: (Player, any, boolean, any?) -> ()
)
	CreatureService.StopPlayer(player)

	local state: PlayerCreatureState = {
		Active = {},
		OnDiscovered = onDiscovered,
	}
	states[player] = state

	task.spawn(function()
		while states[player] == state and player.Parent == Players do
			local bonuses = PlayerDataService.GetCreatureBonuses(player)
			local intervalMultiplier = if bonuses then bonuses.IntervalMultiplier else 1
			task.wait(
				randomGenerator:NextNumber(
					GameConstants.CreatureSpawnMinInterval,
					GameConstants.CreatureSpawnMaxInterval
				) * intervalMultiplier
			)

			if states[player] ~= state or player.Parent ~= Players then
				break
			end

			CreatureService.TrySpawn(player)
		end
	end)
end

function CreatureService.StopPlayer(player: Player)
	local state = states[player]
	if not state then
		return
	end

	states[player] = nil

	local activeCreatures = {}
	for _, activeCreature in state.Active do
		table.insert(activeCreatures, activeCreature)
	end

	for _, activeCreature in activeCreatures do
		removeActiveCreature(state, activeCreature, false)
	end
end

function CreatureService.GetActiveCount(player: Player): number
	local state = states[player]
	return if state then getActiveCount(state) else 0
end

return CreatureService
