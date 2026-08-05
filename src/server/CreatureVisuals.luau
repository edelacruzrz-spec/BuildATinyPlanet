local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureConfig = require(ReplicatedStorage:WaitForChild("CreatureConfig"))

type VisualContext = {
	Model: Model,
	Root: BasePart,
}

local CreatureVisuals = {}

local function addPart(
	context: VisualContext,
	className: string,
	name: string,
	size: Vector3,
	localCFrame: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): BasePart
	local part = Instance.new(className) :: BasePart
	part.Name = name
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Size = size
	part.CFrame = context.Root.CFrame * localCFrame
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth

	if part:IsA("Part") and shape then
		part.Shape = shape
	end

	part.Parent = context.Model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = context.Root
	weld.Part1 = part
	weld.Parent = part

	return part
end

local function ball(
	context: VisualContext,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
): BasePart
	return addPart(
		context,
		"Part",
		name,
		size,
		CFrame.new(position),
		color,
		material or Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
end

local function block(
	context: VisualContext,
	name: string,
	size: Vector3,
	localCFrame: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	return addPart(
		context,
		"Part",
		name,
		size,
		localCFrame,
		color,
		material or Enum.Material.SmoothPlastic,
		Enum.PartType.Block
	)
end

local function wedge(
	context: VisualContext,
	name: string,
	size: Vector3,
	localCFrame: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	return addPart(
		context,
		"WedgePart",
		name,
		size,
		localCFrame,
		color,
		material or Enum.Material.SmoothPlastic,
		nil
	)
end

local function addEyes(
	context: VisualContext,
	y: number,
	z: number,
	spacing: number,
	size: number,
	color: Color3?
)
	local eyeColor = color or Color3.fromRGB(20, 28, 36)
	ball(context, "LeftEye", Vector3.new(size, size, size), Vector3.new(-spacing, y, z), eyeColor)
	ball(context, "RightEye", Vector3.new(size, size, size), Vector3.new(spacing, y, z), eyeColor)
end

local function buildDustling(context: VisualContext)
	ball(context, "Body", Vector3.new(2, 1.55, 1.8), Vector3.new(0, 0.72, 0), Color3.fromRGB(174, 139, 99))
	addEyes(context, 0.95, -0.78, 0.38, 0.26)
	wedge(
		context,
		"DustTail",
		Vector3.new(0.65, 0.65, 1.25),
		CFrame.new(0, 0.65, 1.15) * CFrame.Angles(0, math.rad(180), 0),
		Color3.fromRGB(139, 108, 78),
		Enum.Material.Sand
	)
end

local function buildPebbleHopper(context: VisualContext)
	ball(context, "Body", Vector3.new(2.1, 1.75, 1.9), Vector3.new(0, 0.85, 0), Color3.fromRGB(115, 111, 105), Enum.Material.Rock)
	addEyes(context, 1.1, -0.82, 0.4, 0.25, Color3.fromRGB(117, 235, 221))
	ball(context, "LeftFoot", Vector3.new(0.8, 0.45, 1), Vector3.new(-0.7, 0.22, 0.25), Color3.fromRGB(91, 86, 82), Enum.Material.Rock)
	ball(context, "RightFoot", Vector3.new(0.8, 0.45, 1), Vector3.new(0.7, 0.22, 0.25), Color3.fromRGB(91, 86, 82), Enum.Material.Rock)
end

local function buildDuneBurrower(context: VisualContext)
	ball(context, "Body", Vector3.new(2.6, 1.35, 1.65), Vector3.new(0, 0.65, 0.25), Color3.fromRGB(155, 116, 79), Enum.Material.Sand)
	ball(context, "Head", Vector3.new(1.45, 1.2, 1.25), Vector3.new(0, 0.82, -0.95), Color3.fromRGB(181, 141, 92), Enum.Material.Sand)
	addEyes(context, 1.02, -1.5, 0.29, 0.22)
	wedge(context, "LeftClaw", Vector3.new(0.55, 0.4, 0.8), CFrame.new(-0.78, 0.28, -1.18), Color3.fromRGB(105, 83, 67), Enum.Material.Rock)
	wedge(context, "RightClaw", Vector3.new(0.55, 0.4, 0.8), CFrame.new(0.78, 0.28, -1.18), Color3.fromRGB(105, 83, 67), Enum.Material.Rock)
end

local function buildAncientStonekin(context: VisualContext)
	ball(context, "Body", Vector3.new(2.2, 2.1, 1.8), Vector3.new(0, 1, 0.15), Color3.fromRGB(91, 93, 98), Enum.Material.Slate)
	ball(context, "Head", Vector3.new(1.55, 1.35, 1.4), Vector3.new(0, 1.85, -0.25), Color3.fromRGB(111, 108, 101), Enum.Material.Rock)
	addEyes(context, 2.02, -0.88, 0.3, 0.25, Color3.fromRGB(85, 231, 218))
	ball(context, "LeftShoulder", Vector3.new(0.9, 0.9, 0.9), Vector3.new(-1.15, 1.18, 0.1), Color3.fromRGB(74, 76, 82), Enum.Material.Slate)
	ball(context, "RightShoulder", Vector3.new(0.9, 0.9, 0.9), Vector3.new(1.15, 1.18, 0.1), Color3.fromRGB(74, 76, 82), Enum.Material.Slate)
	wedge(context, "LeftCrown", Vector3.new(0.45, 0.9, 0.45), CFrame.new(-0.4, 2.75, -0.2), Color3.fromRGB(126, 102, 169), Enum.Material.Glass)
	wedge(context, "RightCrown", Vector3.new(0.45, 1.15, 0.45), CFrame.new(0.4, 2.85, -0.2), Color3.fromRGB(69, 190, 199), Enum.Material.Neon)
end

local function buildSproutling(context: VisualContext)
	ball(context, "Body", Vector3.new(1.75, 1.6, 1.55), Vector3.new(0, 0.72, 0), Color3.fromRGB(105, 166, 82))
	ball(context, "Head", Vector3.new(1.25, 1.15, 1.15), Vector3.new(0, 1.42, -0.25), Color3.fromRGB(132, 190, 91))
	addEyes(context, 1.56, -0.78, 0.27, 0.22)
	wedge(context, "LeftLeaf", Vector3.new(0.75, 0.25, 1.1), CFrame.new(-0.42, 2.05, 0) * CFrame.Angles(0, 0, math.rad(-25)), Color3.fromRGB(60, 140, 70), Enum.Material.Grass)
	wedge(context, "RightLeaf", Vector3.new(0.75, 0.25, 1.1), CFrame.new(0.42, 2.05, 0) * CFrame.Angles(0, math.rad(180), math.rad(-25)), Color3.fromRGB(82, 163, 72), Enum.Material.Grass)
end

local function buildMossbackHopper(context: VisualContext)
	ball(context, "Body", Vector3.new(2.2, 1.45, 1.9), Vector3.new(0, 0.72, 0.2), Color3.fromRGB(78, 128, 76))
	ball(context, "Head", Vector3.new(1.35, 1.1, 1.2), Vector3.new(0, 0.9, -0.85), Color3.fromRGB(99, 156, 82))
	addEyes(context, 1.05, -1.4, 0.29, 0.22)
	ball(context, "LeftFoot", Vector3.new(0.85, 0.45, 1.05), Vector3.new(-0.72, 0.22, 0.4), Color3.fromRGB(67, 99, 65))
	ball(context, "RightFoot", Vector3.new(0.85, 0.45, 1.05), Vector3.new(0.72, 0.22, 0.4), Color3.fromRGB(67, 99, 65))
	ball(context, "MossBack", Vector3.new(1.55, 0.65, 1.35), Vector3.new(0, 1.38, 0.35), Color3.fromRGB(102, 171, 73), Enum.Material.Grass)
end

local function buildBloomtail(context: VisualContext)
	ball(context, "Body", Vector3.new(2, 1.55, 1.7), Vector3.new(0, 0.75, 0), Color3.fromRGB(88, 164, 103))
	ball(context, "Head", Vector3.new(1.35, 1.25, 1.2), Vector3.new(0, 1.18, -0.75), Color3.fromRGB(111, 188, 108))
	addEyes(context, 1.34, -1.3, 0.29, 0.22)
	block(context, "TailStem", Vector3.new(0.28, 0.28, 1.55), CFrame.new(0, 0.95, 1.3) * CFrame.Angles(math.rad(-24), 0, 0), Color3.fromRGB(62, 128, 73))
	ball(context, "TailBloom", Vector3.new(1.05, 0.55, 1.05), Vector3.new(0, 1.35, 2), Color3.fromRGB(238, 126, 181))
end

local function buildGroveSpirit(context: VisualContext)
	ball(context, "Body", Vector3.new(1.8, 2.15, 1.55), Vector3.new(0, 1.05, 0), Color3.fromRGB(82, 159, 111), Enum.Material.Glass)
	ball(context, "Head", Vector3.new(1.45, 1.35, 1.3), Vector3.new(0, 2, -0.1), Color3.fromRGB(115, 196, 124), Enum.Material.Glass)
	addEyes(context, 2.12, -0.7, 0.31, 0.23, Color3.fromRGB(218, 255, 166))
	wedge(context, "LeftEar", Vector3.new(0.6, 1.1, 0.5), CFrame.new(-0.65, 2.65, -0.05) * CFrame.Angles(0, 0, math.rad(-18)), Color3.fromRGB(70, 140, 84), Enum.Material.Grass)
	wedge(context, "RightEar", Vector3.new(0.6, 1.1, 0.5), CFrame.new(0.65, 2.65, -0.05) * CFrame.Angles(0, math.rad(180), math.rad(-18)), Color3.fromRGB(86, 160, 82), Enum.Material.Grass)
	wedge(context, "LeftOrbitLeaf", Vector3.new(0.5, 0.2, 0.9), CFrame.new(-1.2, 1.25, 0.25) * CFrame.Angles(0, 0, math.rad(-35)), Color3.fromRGB(119, 211, 101), Enum.Material.Neon)
	wedge(context, "RightOrbitLeaf", Vector3.new(0.5, 0.2, 0.9), CFrame.new(1.2, 1.55, 0.2) * CFrame.Angles(0, math.rad(180), math.rad(-35)), Color3.fromRGB(77, 219, 175), Enum.Material.Neon)
end

local function buildShardling(context: VisualContext)
	ball(context, "Body", Vector3.new(1.8, 1.65, 1.6), Vector3.new(0, 0.78, 0), Color3.fromRGB(76, 112, 155), Enum.Material.Glass)
	addEyes(context, 0.98, -0.72, 0.35, 0.23, Color3.fromRGB(210, 245, 255))
	wedge(context, "CenterShard", Vector3.new(0.55, 1.8, 0.55), CFrame.new(0, 2.05, 0), Color3.fromRGB(90, 221, 239), Enum.Material.Neon)
	wedge(context, "LeftShard", Vector3.new(0.45, 1.3, 0.45), CFrame.new(-0.55, 1.75, 0.2) * CFrame.Angles(0, 0, math.rad(-13)), Color3.fromRGB(110, 137, 221), Enum.Material.Glass)
	wedge(context, "RightShard", Vector3.new(0.45, 1.15, 0.45), CFrame.new(0.55, 1.65, 0.2) * CFrame.Angles(0, math.rad(180), math.rad(-13)), Color3.fromRGB(155, 94, 216), Enum.Material.Glass)
end

local function buildPrismHopper(context: VisualContext)
	ball(context, "Body", Vector3.new(2.1, 1.45, 1.8), Vector3.new(0, 0.72, 0.15), Color3.fromRGB(91, 121, 177), Enum.Material.Glass)
	ball(context, "Head", Vector3.new(1.3, 1.1, 1.15), Vector3.new(0, 0.95, -0.85), Color3.fromRGB(110, 164, 205), Enum.Material.Glass)
	addEyes(context, 1.08, -1.38, 0.28, 0.22, Color3.fromRGB(224, 251, 255))
	ball(context, "LeftFoot", Vector3.new(0.75, 0.4, 0.95), Vector3.new(-0.68, 0.2, 0.38), Color3.fromRGB(74, 91, 142), Enum.Material.Slate)
	ball(context, "RightFoot", Vector3.new(0.75, 0.4, 0.95), Vector3.new(0.68, 0.2, 0.38), Color3.fromRGB(74, 91, 142), Enum.Material.Slate)
	wedge(context, "LeftPrism", Vector3.new(0.45, 1.25, 0.45), CFrame.new(-0.45, 1.55, 0.25) * CFrame.Angles(0, 0, math.rad(-11)), Color3.fromRGB(77, 217, 233), Enum.Material.Neon)
	wedge(context, "RightPrism", Vector3.new(0.45, 1.5, 0.45), CFrame.new(0.45, 1.7, 0.2) * CFrame.Angles(0, math.rad(180), math.rad(-11)), Color3.fromRGB(171, 87, 220), Enum.Material.Glass)
end

local function buildLumenWisp(context: VisualContext)
	ball(context, "Body", Vector3.new(1.65, 1.9, 1.65), Vector3.new(0, 1.15, 0), Color3.fromRGB(94, 185, 230), Enum.Material.Glass)
	addEyes(context, 1.38, -0.75, 0.34, 0.23, Color3.fromRGB(235, 253, 255))
	wedge(context, "LeftTail", Vector3.new(0.65, 1.5, 0.65), CFrame.new(-0.38, 0.1, 0.35) * CFrame.Angles(math.rad(180), 0, math.rad(-12)), Color3.fromRGB(88, 139, 218), Enum.Material.Glass)
	wedge(context, "RightTail", Vector3.new(0.65, 1.25, 0.65), CFrame.new(0.38, 0.2, 0.4) * CFrame.Angles(math.rad(180), math.rad(180), math.rad(-12)), Color3.fromRGB(162, 88, 222), Enum.Material.Glass)
	wedge(context, "LeftWispShard", Vector3.new(0.35, 0.9, 0.35), CFrame.new(-1, 1.4, 0), Color3.fromRGB(68, 220, 235), Enum.Material.Neon)
	wedge(context, "RightWispShard", Vector3.new(0.35, 0.9, 0.35), CFrame.new(1, 1.8, 0.1), Color3.fromRGB(181, 84, 225), Enum.Material.Neon)
end

local function buildPrismaticGuardian(context: VisualContext)
	ball(context, "Body", Vector3.new(2.2, 2.1, 1.85), Vector3.new(0, 1, 0.1), Color3.fromRGB(73, 94, 139), Enum.Material.Slate)
	ball(context, "Head", Vector3.new(1.55, 1.35, 1.35), Vector3.new(0, 1.95, -0.2), Color3.fromRGB(101, 139, 182), Enum.Material.Glass)
	addEyes(context, 2.1, -0.82, 0.31, 0.23, Color3.fromRGB(220, 251, 255))
	wedge(context, "LeftShoulderPrism", Vector3.new(0.7, 1.55, 0.7), CFrame.new(-1.15, 1.5, 0.1) * CFrame.Angles(0, 0, math.rad(-14)), Color3.fromRGB(77, 220, 235), Enum.Material.Glass)
	wedge(context, "RightShoulderPrism", Vector3.new(0.7, 1.55, 0.7), CFrame.new(1.15, 1.5, 0.1) * CFrame.Angles(0, math.rad(180), math.rad(-14)), Color3.fromRGB(173, 86, 224), Enum.Material.Glass)
	wedge(context, "CrownPrism", Vector3.new(0.65, 1.65, 0.65), CFrame.new(0, 3.05, -0.05), Color3.fromRGB(101, 205, 238), Enum.Material.Neon)
	wedge(context, "BackPrism", Vector3.new(0.6, 1.4, 0.6), CFrame.new(0, 2, 0.85) * CFrame.Angles(math.rad(-20), 0, 0), Color3.fromRGB(145, 91, 220), Enum.Material.Neon)
end

local function buildSparkbot(context: VisualContext)
	block(context, "Body", Vector3.new(1.8, 1.45, 1.55), CFrame.new(0, 0.8, 0), Color3.fromRGB(79, 89, 100), Enum.Material.Metal)
	ball(context, "Eye", Vector3.new(0.55, 0.55, 0.35), Vector3.new(0, 1, -0.88), Color3.fromRGB(74, 224, 230), Enum.Material.Neon)
	block(context, "LeftFoot", Vector3.new(0.55, 0.45, 0.75), CFrame.new(-0.58, 0.2, 0.1), Color3.fromRGB(54, 62, 72), Enum.Material.Metal)
	block(context, "RightFoot", Vector3.new(0.55, 0.45, 0.75), CFrame.new(0.58, 0.2, 0.1), Color3.fromRGB(54, 62, 72), Enum.Material.Metal)
	block(context, "Antenna", Vector3.new(0.16, 0.85, 0.16), CFrame.new(0, 1.9, 0), Color3.fromRGB(99, 110, 121), Enum.Material.Metal)
	ball(context, "AntennaTip", Vector3.new(0.45, 0.45, 0.45), Vector3.new(0, 2.35, 0), Color3.fromRGB(180, 86, 225), Enum.Material.Neon)
end

local function buildCircuitCrawler(context: VisualContext)
	block(context, "Body", Vector3.new(2.4, 0.9, 1.65), CFrame.new(0, 0.65, 0), Color3.fromRGB(66, 76, 87), Enum.Material.Metal)
	addEyes(context, 0.8, -0.9, 0.42, 0.22, Color3.fromRGB(75, 221, 231))
	for index, offset in {
		Vector3.new(-1.15, 0.3, -0.45),
		Vector3.new(1.15, 0.3, -0.45),
		Vector3.new(-1.15, 0.3, 0.45),
		Vector3.new(1.15, 0.3, 0.45),
	} do
		block(
			context,
			"Leg" .. index,
			Vector3.new(0.75, 0.25, 0.28),
			CFrame.new(offset) * CFrame.Angles(0, 0, math.rad(if offset.X < 0 then -18 else 18)),
			Color3.fromRGB(91, 101, 111),
			Enum.Material.Metal
		)
	end
	block(context, "CircuitFin", Vector3.new(0.22, 0.85, 1), CFrame.new(0, 1.45, 0.25), Color3.fromRGB(157, 87, 219), Enum.Material.Neon)
end

local function buildPlasmaDrone(context: VisualContext)
	ball(context, "Body", Vector3.new(1.85, 1.25, 1.65), Vector3.new(0, 1.05, 0), Color3.fromRGB(76, 91, 111), Enum.Material.Metal)
	ball(context, "Eye", Vector3.new(0.6, 0.45, 0.3), Vector3.new(0, 1.15, -0.83), Color3.fromRGB(78, 226, 234), Enum.Material.Neon)
	wedge(context, "LeftWing", Vector3.new(1.15, 0.3, 1.4), CFrame.new(-1.15, 1.05, 0.1) * CFrame.Angles(0, 0, math.rad(-8)), Color3.fromRGB(88, 105, 126), Enum.Material.Metal)
	wedge(context, "RightWing", Vector3.new(1.15, 0.3, 1.4), CFrame.new(1.15, 1.05, 0.1) * CFrame.Angles(0, math.rad(180), math.rad(-8)), Color3.fromRGB(88, 105, 126), Enum.Material.Metal)
	ball(context, "LeftThruster", Vector3.new(0.5, 0.65, 0.5), Vector3.new(-0.55, 0.35, 0.35), Color3.fromRGB(167, 82, 223), Enum.Material.Neon)
	ball(context, "RightThruster", Vector3.new(0.5, 0.65, 0.5), Vector3.new(0.55, 0.35, 0.35), Color3.fromRGB(66, 211, 229), Enum.Material.Neon)
end

local function buildQuantumEntity(context: VisualContext)
	ball(context, "OuterField", Vector3.new(2.15, 2.15, 2.15), Vector3.new(0, 1.25, 0), Color3.fromRGB(102, 149, 211), Enum.Material.Glass).Transparency = 0.35
	ball(context, "InnerCore", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.25, 0), Color3.fromRGB(182, 74, 224), Enum.Material.Neon)
	addEyes(context, 1.42, -0.72, 0.28, 0.2, Color3.fromRGB(231, 251, 255))
	for index, position in {
		Vector3.new(-1.3, 1.3, 0),
		Vector3.new(1.3, 1.3, 0),
		Vector3.new(0, 2.55, 0),
		Vector3.new(0, 0.05, 0),
	} do
		ball(
			context,
			"OrbitNode" .. index,
			Vector3.new(0.45, 0.45, 0.45),
			position,
			if index % 2 == 0 then Color3.fromRGB(67, 219, 232) else Color3.fromRGB(183, 82, 224),
			Enum.Material.Neon
		)
	end
end

local visualBuilders = {
	Dustling = buildDustling,
	PebbleHopper = buildPebbleHopper,
	DuneBurrower = buildDuneBurrower,
	AncientStonekin = buildAncientStonekin,
	Sproutling = buildSproutling,
	MossbackHopper = buildMossbackHopper,
	Bloomtail = buildBloomtail,
	GroveSpirit = buildGroveSpirit,
	Shardling = buildShardling,
	PrismHopper = buildPrismHopper,
	LumenWisp = buildLumenWisp,
	PrismaticGuardian = buildPrismaticGuardian,
	Sparkbot = buildSparkbot,
	CircuitCrawler = buildCircuitCrawler,
	PlasmaDrone = buildPlasmaDrone,
	QuantumEntity = buildQuantumEntity,
}

function CreatureVisuals.Create(creature, parent: Instance, spawnCFrame: CFrame): Model?
	local builder = visualBuilders[creature.VisualId]
	if not builder then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = creature.VisualId

	local root = Instance.new("Part")
	root.Name = "CreatureRoot"
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Transparency = 1
	root.Size = Vector3.new(0.8, 0.8, 0.8)
	root.CFrame = spawnCFrame
	root.Parent = model

	model.PrimaryPart = root
	model.Parent = parent

	local context: VisualContext = {
		Model = model,
		Root = root,
	}
	builder(context)

	if CreatureConfig.GetRarityRank(creature.Rarity) >= 3 then
		local particles = Instance.new("ParticleEmitter")
		particles.Name = "RaritySparkles"
		particles.Color = ColorSequence.new(CreatureConfig.GetRarityColor(creature.Rarity))
		particles.LightEmission = 0.65
		particles.Lifetime = NumberRange.new(0.6, 0.95)
		particles.Rate = if creature.Rarity == "Legendary" then 0.7 else 0.3
		particles.Speed = NumberRange.new(0.15, 0.4)
		particles.SpreadAngle = Vector2.new(180, 180)
		particles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(1, 0),
		})
		particles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		particles.Parent = root
	end

	return model
end

return CreatureVisuals
