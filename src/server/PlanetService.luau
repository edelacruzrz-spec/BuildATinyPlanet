local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConstants = require(ReplicatedStorage:WaitForChild("GameConstants"))
local UpgradeConfig = require(ReplicatedStorage:WaitForChild("UpgradeConfig"))

type PlanetRecord = {
	Model: Model,
	Slot: number,
	Spawn: SpawnLocation,
	Core: BasePart,
	UpgradeTerminal: BasePart,
	UpgradeLabel: TextLabel,
	Surface: BasePart,
	Body: BasePart,
	Unlocks: Folder,
	Creatures: Folder,
	Connections: { RBXScriptConnection },
}

type TreeSpec = {
	Position: Vector3,
	Height: number,
	TrunkWidth: number,
	CrownSize: number,
	CrownCount: number,
	Yaw: number,
}

local records: { [Player]: PlanetRecord } = {}
local freeSlots: { number } = {}
local nextSlot = 1

local planetFolder = Workspace:FindFirstChild(GameConstants.PlanetFolderName)
if not planetFolder then
	planetFolder = Instance.new("Folder")
	planetFolder.Name = GameConstants.PlanetFolderName
	planetFolder.Parent = Workspace
end

local PlanetService = {}

local creatureLocalPoints = {
	Barren = {
		Vector3.new(-7, 12.45, 8),
		Vector3.new(7, 12.45, 10),
		Vector3.new(-8, 12.45, -10),
		Vector3.new(8, 12.45, -8),
		Vector3.new(-12, 12.45, 5),
		Vector3.new(12, 12.45, 14),
	},
	Verdant = {
		Vector3.new(-9, 12.45, 8),
		Vector3.new(-8, 12.45, 14),
		Vector3.new(-12, 12.45, 1),
		Vector3.new(-7, 12.45, -7),
		Vector3.new(-13, 12.45, -12),
		Vector3.new(-4, 12.45, 10),
	},
	Crystal = {
		Vector3.new(7, 12.45, 8),
		Vector3.new(11, 12.45, -1),
		Vector3.new(7, 12.45, -9),
		Vector3.new(18, 12.45, -2),
		Vector3.new(12, 12.45, 14),
		Vector3.new(5, 12.45, -14),
	},
	Tech = {
		Vector3.new(-8, 12.95, -12),
		Vector3.new(8, 12.95, -12),
		Vector3.new(0, 12.95, -10),
		Vector3.new(-6, 12.45, 9),
		Vector3.new(8, 12.45, 14),
		Vector3.new(-14, 12.45, 3),
	},
}

local function makePart(
	className: string,
	name: string,
	parent: Instance,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): BasePart
	local part = Instance.new(className) :: BasePart
	part.Name = name
	part.Anchored = true
	part.CanCollide = true
	part.CanQuery = true
	part.CanTouch = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function makeCylinder(
	name: string,
	parent: Instance,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = makePart("Part", name, parent, size, cframe, color, material) :: Part
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function makeBall(
	name: string,
	parent: Instance,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = makePart("Part", name, parent, size, cframe, color, material) :: Part
	part.Shape = Enum.PartType.Ball
	return part
end

local function acquireSlot(): number
	local recycled = table.remove(freeSlots)
	if recycled then
		return recycled
	end

	local slot = nextSlot
	nextSlot += 1
	return slot
end

local function getSlotCFrame(slot: number): CFrame
	local zeroBased = slot - 1
	local column = zeroBased % GameConstants.PlanetColumns
	local row = math.floor(zeroBased / GameConstants.PlanetColumns)

	return CFrame.new(
		column * GameConstants.PlanetSpacing,
		GameConstants.PlanetHeight,
		row * GameConstants.PlanetSpacing
	)
end

local function worldCFrame(record: PlanetRecord, localCFrame: CFrame): CFrame
	return record.Model:GetPivot() * localCFrame
end

local function formatEnergy(value: number): string
	if value >= 1_000_000_000_000 then
		return string.format("%.1fT", value / 1_000_000_000_000)
	elseif value >= 1_000_000_000 then
		return string.format("%.1fB", value / 1_000_000_000)
	elseif value >= 1_000_000 then
		return string.format("%.1fM", value / 1_000_000)
	elseif value >= 10_000 then
		return string.format("%.1fK", value / 1_000)
	end

	return tostring(math.floor(value))
end

local function createBillboard(parent: BasePart, text: string, color: Color3): TextLabel
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Label"
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = 90
	billboard.Size = UDim2.fromOffset(220, 58)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 3.5, 0)
	billboard.Parent = parent

	local label = Instance.new("TextLabel")
	label.BackgroundColor3 = Color3.fromRGB(10, 18, 30)
	label.BackgroundTransparency = 0.15
	label.BorderSizePixel = 0
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label

	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 1.5
	stroke.Transparency = 0.35
	stroke.Parent = label

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = label

	return label
end

local function createCore(model: Model): (BasePart, ProximityPrompt)
	local coreModel = Instance.new("Model")
	coreModel.Name = "EnergyCore"
	coreModel.Parent = model

	makeCylinder(
		"CoreFoundation",
		coreModel,
		Vector3.new(1.1, 9, 9),
		CFrame.new(0, 12.35, -2) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(48, 53, 60),
		Enum.Material.Metal
	)

	makeCylinder(
		"CoreCollar",
		coreModel,
		Vector3.new(1.5, 6.2, 6.2),
		CFrame.new(0, 13.3, -2) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(63, 68, 74),
		Enum.Material.Slate
	)

	local ring = makeCylinder(
		"CoreAccent",
		coreModel,
		Vector3.new(0.25, 7.1, 7.1),
		CFrame.new(0, 14.15, -2) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(68, 226, 216),
		Enum.Material.Neon
	)
	ring.CanCollide = false

	for index, degrees in { 0, 120, 240 } do
		local angle = math.rad(degrees)
		makePart(
			"Part",
			"CoreBrace" .. index,
			coreModel,
			Vector3.new(0.7, 2.5, 0.7),
			CFrame.new(math.cos(angle) * 3.2, 14.5, -2 + math.sin(angle) * 3.2)
				* CFrame.Angles(math.rad(12), -angle, 0),
			Color3.fromRGB(79, 84, 91),
			Enum.Material.Metal
		)
	end

	local orb = makeBall(
		"CoreOrb",
		coreModel,
		Vector3.new(5.2, 5.2, 5.2),
		CFrame.new(0, 17.2, -2),
		Color3.fromRGB(77, 237, 255),
		Enum.Material.Neon
	)
	orb.CanCollide = false

	local light = Instance.new("PointLight")
	light.Color = orb.Color
	light.Brightness = 2.2
	light.Range = 17
	light.Shadows = false
	light.Parent = orb

	local particles = Instance.new("ParticleEmitter")
	particles.Name = "EnergyParticles"
	particles.Color = ColorSequence.new(orb.Color, Color3.fromRGB(180, 116, 255))
	particles.LightEmission = 0.8
	particles.Lifetime = NumberRange.new(0.65, 1.05)
	particles.Rate = 2
	particles.Speed = NumberRange.new(0.7, 1.4)
	particles.SpreadAngle = Vector2.new(150, 150)
	particles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(1, 0),
	})
	particles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(1, 1),
	})
	particles.Parent = orb

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CollectEnergy"
	prompt.ActionText = "Collect Energy"
	prompt.ObjectText = "Energy Core"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.ClickablePrompt = true
	prompt.Parent = orb

	createBillboard(orb, "ENERGY CORE\nINTERACT", Color3.fromRGB(104, 255, 237))

	return orb, prompt
end

local function createUpgradeTerminal(model: Model): (BasePart, ProximityPrompt, TextLabel)
	local terminal = makeCylinder(
		"UpgradeTerminal",
		model,
		Vector3.new(1.1, 8, 8),
		CFrame.new(14, 12.55, 5) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(196, 150, 58),
		Enum.Material.Metal
	)

	local inset = makeCylinder(
		"TerminalInset",
		model,
		Vector3.new(0.18, 6.2, 6.2),
		CFrame.new(14, 13.18, 5) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(255, 196, 69),
		Enum.Material.Neon
	)
	inset.CanCollide = false

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuyNextUpgrade"
	prompt.ActionText = "Buy Next Upgrade"
	prompt.ObjectText = "Upgrade Terminal"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0.15
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.ClickablePrompt = true
	prompt.Parent = terminal

	local label = createBillboard(terminal, "NEXT UPGRADE\nLoading...", Color3.fromRGB(255, 221, 121))
	return terminal, prompt, label
end

local function beginVisual(record: PlanetRecord, visualId: string): Model?
	if record.Unlocks:FindFirstChild(visualId) then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = visualId
	model.Parent = record.Unlocks
	return model
end

local function setCoreTheme(record: PlanetRecord, color: Color3, accentColor: Color3)
	record.Core.Color = color

	local light = record.Core:FindFirstChildOfClass("PointLight")
	if light then
		light.Color = color
	end

	local particles = record.Core:FindFirstChild("EnergyParticles")
	if particles and particles:IsA("ParticleEmitter") then
		particles.Color = ColorSequence.new(color, accentColor)
	end

	local energyCore = record.Core.Parent
	local coreAccent = energyCore and energyCore:FindFirstChild("CoreAccent")
	if coreAccent and coreAccent:IsA("BasePart") then
		coreAccent.Color = accentColor
	end
end

local function addRock(
	record: PlanetRecord,
	parent: Instance,
	name: string,
	position: Vector3,
	size: Vector3,
	yaw: number,
	color: Color3
): BasePart
	local rock = makeBall(
		name,
		parent,
		size,
		worldCFrame(record, CFrame.new(position) * CFrame.Angles(math.rad(8), math.rad(yaw), math.rad(-5))),
		color,
		Enum.Material.Rock
	)
	return rock
end

local function addPathPart(
	record: PlanetRecord,
	parent: Instance,
	name: string,
	fromPosition: Vector3,
	toPosition: Vector3,
	width: number,
	height: number,
	color: Color3,
	material: Enum.Material
): BasePart
	local midpoint = (fromPosition + toPosition) * 0.5
	local length = (toPosition - fromPosition).Magnitude
	local path = makePart(
		"Part",
		name,
		parent,
		Vector3.new(width, height, length),
		worldCFrame(record, CFrame.lookAt(midpoint, toPosition)),
		color,
		material
	)
	path.CanCollide = false
	return path
end

local function addBeam(
	record: PlanetRecord,
	parent: Instance,
	name: string,
	fromPosition: Vector3,
	toPosition: Vector3,
	width: number,
	color: Color3,
	material: Enum.Material
): BasePart
	local midpoint = (fromPosition + toPosition) * 0.5
	local length = (toPosition - fromPosition).Magnitude
	local beam = makePart(
		"Part",
		name,
		parent,
		Vector3.new(width, width, length),
		worldCFrame(record, CFrame.lookAt(midpoint, toPosition)),
		color,
		material
	)
	beam.CanCollide = false
	return beam
end

local function addGroundPatch(
	record: PlanetRecord,
	parent: Instance,
	name: string,
	position: Vector3,
	size: Vector3,
	color: Color3,
	material: Enum.Material
)
	local patch = makeBall(
		name,
		parent,
		size,
		worldCFrame(record, CFrame.new(position)),
		color,
		material
	)
	patch.CanCollide = false
end

local function addTree(
	record: PlanetRecord,
	parent: Instance,
	name: string,
	spec: TreeSpec,
	trunkColor: Color3,
	leafColors: { Color3 }
)
	local baseY = spec.Position.Y
	local trunk = makeCylinder(
		name .. "Trunk",
		parent,
		Vector3.new(spec.Height, spec.TrunkWidth, spec.TrunkWidth),
		worldCFrame(
			record,
			CFrame.new(spec.Position.X, baseY + spec.Height * 0.5, spec.Position.Z)
				* CFrame.Angles(0, math.rad(spec.Yaw), math.rad(90))
		),
		trunkColor,
		Enum.Material.Wood
	)
	trunk.CanCollide = true

	for crownIndex = 1, spec.CrownCount do
		local angle = math.rad(spec.Yaw + crownIndex * 137)
		local spread = if crownIndex == 1 then 0 else spec.CrownSize * 0.28
		local crownPosition = Vector3.new(
			spec.Position.X + math.cos(angle) * spread,
			baseY + spec.Height - 0.25 + (crownIndex - 1) * spec.CrownSize * 0.18,
			spec.Position.Z + math.sin(angle) * spread
		)
		local crownScale = spec.CrownSize * (1 - (crownIndex - 1) * 0.1)
		local crown = makeBall(
			name .. "Crown" .. crownIndex,
			parent,
			Vector3.new(crownScale, crownScale * 0.82, crownScale),
			worldCFrame(record, CFrame.new(crownPosition)),
			leafColors[((crownIndex - 1) % #leafColors) + 1],
			Enum.Material.Grass
		)
		crown.CanCollide = false
	end
end

local function addCrystalCluster(
	record: PlanetRecord,
	parent: Instance,
	name: string,
	center: Vector3,
	heights: { number },
	yaw: number,
	colors: { Color3 },
	addLocalLight: boolean
)
	local base = addRock(
		record,
		parent,
		name .. "Base",
		center + Vector3.new(0, 0.25, 0),
		Vector3.new(4.8, 1.25, 4.2),
		yaw,
		Color3.fromRGB(54, 58, 78)
	)
	base.CanCollide = false

	for index, height in heights do
		local sideOffset = (index - (#heights + 1) * 0.5) * 0.95
		local forwardOffset = if index % 2 == 0 then 0.45 else -0.35
		local localOffset = CFrame.Angles(0, math.rad(yaw), 0)
			:VectorToWorldSpace(Vector3.new(sideOffset, 0, forwardOffset))
		local shard = makePart(
			"WedgePart",
			name .. "Shard" .. index,
			parent,
			Vector3.new(1.25 + (index % 2) * 0.25, height, 1.35),
			worldCFrame(
				record,
				CFrame.new(center + localOffset + Vector3.new(0, height * 0.5, 0))
					* CFrame.Angles(
						math.rad((index % 2 == 0 and 1 or -1) * (6 + index * 2)),
						math.rad(yaw + index * 9),
						math.rad((index - 2) * 4)
					)
			),
			colors[((index - 1) % #colors) + 1],
			if index == 1 then Enum.Material.Neon else Enum.Material.Glass
		)
		shard.CanCollide = false
		if shard.Material == Enum.Material.Glass then
			shard.Transparency = 0.08
		end

		if index == 1 and addLocalLight then
			local light = Instance.new("PointLight")
			light.Color = shard.Color
			light.Brightness = 1
			light.Range = 10
			light.Shadows = false
			light.Parent = shard
		end
	end
end

local function addSegmentedRing(
	record: PlanetRecord,
	parent: Instance,
	name: string,
	center: Vector3,
	radius: number,
	segments: number,
	tilt: CFrame,
	color: Color3
)
	local segmentLength = 2 * radius * math.sin(math.pi / segments) * 0.94
	local ringFrame = CFrame.new(center) * tilt

	for index = 0, segments - 1 do
		local angle = (index / segments) * math.pi * 2
		local localSegment = CFrame.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			* CFrame.Angles(0, -angle, 0)
		local segment = makePart(
			"Part",
			name .. tostring(index + 1),
			parent,
			Vector3.new(0.34, 0.34, segmentLength),
			worldCFrame(record, ringFrame * localSegment),
			color,
			Enum.Material.Neon
		)
		segment.CanCollide = false
	end
end

local function addBarrenFoundation(record: PlanetRecord)
	local model = beginVisual(record, "BarrenFoundation")
	if not model then
		return
	end

	local rocks = {
		{ Vector3.new(-20, 12.6, -13), Vector3.new(4.8, 2.2, 3.6), 18 },
		{ Vector3.new(-16, 12.45, -17), Vector3.new(3.1, 1.6, 2.5), 71 },
		{ Vector3.new(19, 12.55, 13), Vector3.new(4, 1.9, 3.2), 32 },
		{ Vector3.new(21, 12.4, -7), Vector3.new(3, 1.4, 2.2), 98 },
	}

	for index, rockData in rocks do
		local rock = addRock(
			record,
			model,
			"Rock" .. index,
			rockData[1],
			rockData[2],
			rockData[3],
			if index % 2 == 0 then Color3.fromRGB(83, 78, 73) else Color3.fromRGB(98, 87, 76)
		)
		rock.CanCollide = index <= 3
	end
end

local function addTinyGenerator(record: PlanetRecord)
	local model = beginVisual(record, "TinyGenerator")
	if not model then
		return
	end

	local root = Vector3.new(-10, 12.5, 5)
	makeCylinder(
		"ScrapBase",
		model,
		Vector3.new(0.7, 6.2, 6.2),
		worldCFrame(record, CFrame.new(root) * CFrame.Angles(0, 0, math.rad(90))),
		Color3.fromRGB(75, 76, 75),
		Enum.Material.CorrodedMetal
	)

	makePart(
		"Part",
		"GeneratorHousing",
		model,
		Vector3.new(3.4, 2.8, 2.8),
		worldCFrame(record, CFrame.new(root + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, math.rad(18), 0)),
		Color3.fromRGB(90, 87, 78),
		Enum.Material.Metal
	)

	local coil = makeCylinder(
		"EnergyCoil",
		model,
		Vector3.new(3.8, 1.4, 1.4),
		worldCFrame(record, CFrame.new(root + Vector3.new(0, 3.1, 0))),
		Color3.fromRGB(79, 225, 218),
		Enum.Material.Neon
	)
	coil.CanCollide = false

	for index, offset in { Vector3.new(-2.2, 1, 0) } do
		makePart(
			"Part",
			"Brace" .. index,
			model,
			Vector3.new(0.55, 2.2, 0.55),
			worldCFrame(record, CFrame.new(root + offset)),
			Color3.fromRGB(62, 62, 61),
			Enum.Material.CorrodedMetal
		)
	end
end

local function addEnergyTree(record: PlanetRecord)
	local model = beginVisual(record, "EnergyTree")
	if not model then
		return
	end

	addTree(
		record,
		model,
		"HardyTree",
		{
			Position = Vector3.new(-17, 12.5, -2),
			Height = 5.2,
			TrunkWidth = 1.25,
			CrownSize = 3.5,
			CrownCount = 1,
			Yaw = 24,
		},
		Color3.fromRGB(74, 57, 47),
		{ Color3.fromRGB(83, 96, 83), Color3.fromRGB(90, 79, 111) }
	)

	local fruit = makeBall(
		"EnergyFruit",
		model,
		Vector3.new(1.25, 1.25, 1.25),
		worldCFrame(record, CFrame.new(-16.4, 17.4, -1.7)),
		Color3.fromRGB(86, 235, 218),
		Enum.Material.Neon
	)
	fruit.CanCollide = false
end

local function addCrystalField(record: PlanetRecord)
	local model = beginVisual(record, "CrystalField")
	if not model then
		return
	end

	addCrystalCluster(
		record,
		model,
		"DormantCluster",
		Vector3.new(15, 12.35, -3),
		{ 3.1, 2.2, 1.7 },
		-18,
		{ Color3.fromRGB(78, 182, 193), Color3.fromRGB(92, 105, 143), Color3.fromRGB(113, 89, 145) },
		false
	)
end

local function addEnergyReactor(record: PlanetRecord)
	local model = beginVisual(record, "EnergyReactor")
	if not model then
		return
	end

	local root = Vector3.new(12.5, 12.5, -13)
	makeCylinder(
		"ReactorFooting",
		model,
		Vector3.new(0.8, 7.5, 7.5),
		worldCFrame(record, CFrame.new(root) * CFrame.Angles(0, 0, math.rad(90))),
		Color3.fromRGB(58, 62, 68),
		Enum.Material.Metal
	)

	for index, degrees in { 45, 165, 285 } do
		local angle = math.rad(degrees)
		makePart(
			"Part",
			"ReactorPost" .. index,
			model,
			Vector3.new(0.75, 3.8, 0.75),
			worldCFrame(
				record,
				CFrame.new(root + Vector3.new(math.cos(angle) * 2.5, 1.9, math.sin(angle) * 2.5))
			),
			Color3.fromRGB(73, 77, 82),
			Enum.Material.CorrodedMetal
		)
	end

	local chamber = makeBall(
		"ReactorChamber",
		model,
		Vector3.new(3.6, 3.6, 3.6),
		worldCFrame(record, CFrame.new(root + Vector3.new(0, 3.3, 0))),
		Color3.fromRGB(204, 91, 173),
		Enum.Material.Neon
	)
	chamber.CanCollide = false
end

local function applyVerdantTransition(record: PlanetRecord)
	local model = beginVisual(record, "VerdantTransition")
	if not model then
		return
	end

	record.Body.Color = Color3.fromRGB(65, 56, 47)
	record.Body.Material = Enum.Material.Ground
	record.Surface.Color = Color3.fromRGB(72, 151, 80)
	record.Surface.Material = Enum.Material.Grass
	setCoreTheme(record, Color3.fromRGB(86, 245, 190), Color3.fromRGB(162, 240, 105))

	for index, patchData in {
		{ Vector3.new(-5.2, 12.28, -5.2), Vector3.new(3.2, 0.34, 2.3) },
		{ Vector3.new(5.1, 12.28, -5), Vector3.new(2.8, 0.3, 2.1) },
	} do
		addGroundPatch(
			record,
			model,
			"CoreMoss" .. index,
			patchData[1],
			patchData[2],
			if index % 2 == 0 then Color3.fromRGB(83, 176, 91) else Color3.fromRGB(96, 164, 73),
			Enum.Material.Grass
		)
	end
end

local function addMossGardens(record: PlanetRecord)
	local model = beginVisual(record, "MossGardens")
	if not model then
		return
	end

	local patches = {
		{ Vector3.new(-19, 12.25, 9), Vector3.new(6.2, 0.38, 4.1), Color3.fromRGB(62, 132, 70) },
		{ Vector3.new(-14, 12.25, 13), Vector3.new(5.1, 0.34, 3.4), Color3.fromRGB(89, 157, 72) },
		{ Vector3.new(-18, 12.25, -10), Vector3.new(5.5, 0.36, 3.8), Color3.fromRGB(53, 123, 68) },
	}

	for index, patchData in patches do
		addGroundPatch(
			record,
			model,
			"MossPatch" .. index,
			patchData[1],
			patchData[2],
			patchData[3],
			Enum.Material.Grass
		)
	end

	for index, position in {
		Vector3.new(-20, 13.1, 7),
		Vector3.new(-16, 13, 11),
	} do
		local bush = makeBall(
			"MossBush" .. index,
			model,
			Vector3.new(2.3 + index * 0.2, 1.5 + index * 0.15, 2.1),
			worldCFrame(record, CFrame.new(position)),
			if index == 2 then Color3.fromRGB(76, 151, 79) else Color3.fromRGB(91, 169, 80),
			Enum.Material.Grass
		)
		bush.CanCollide = false
	end
end

local function addBloomGroves(record: PlanetRecord)
	local model = beginVisual(record, "BloomGroves")
	if not model then
		return
	end

	local flowerPositions = {
		Vector3.new(-18.8, 12.45, 10.4),
		Vector3.new(-17.2, 12.45, 11.3),
		Vector3.new(-19.1, 12.45, -8.8),
	}

	for index, position in flowerPositions do
		local stemHeight = 0.75 + (index % 3) * 0.15
		local stem = makeCylinder(
			"FlowerStem" .. index,
			model,
			Vector3.new(stemHeight, 0.16, 0.16),
			worldCFrame(
				record,
				CFrame.new(position + Vector3.new(0, stemHeight * 0.5, 0))
					* CFrame.Angles(0, 0, math.rad(90))
			),
			Color3.fromRGB(64, 132, 68),
			Enum.Material.SmoothPlastic
		)
		stem.CanCollide = false

		local bloom = makeBall(
			"Bloom" .. index,
			model,
			Vector3.new(0.65, 0.35, 0.65),
			worldCFrame(record, CFrame.new(position + Vector3.new(0, stemHeight, 0))),
			if index % 2 == 0 then Color3.fromRGB(244, 143, 184) else Color3.fromRGB(244, 201, 104),
			Enum.Material.SmoothPlastic
		)
		bloom.CanCollide = false
	end
end

local function addLivingCanopy(record: PlanetRecord)
	local model = beginVisual(record, "LivingCanopy")
	if not model then
		return
	end

	local trees: { TreeSpec } = {
		{
			Position = Vector3.new(-18, 12.5, -8),
			Height = 7.2,
			TrunkWidth = 1.45,
			CrownSize = 4.8,
			CrownCount = 2,
			Yaw = 18,
		},
		{
			Position = Vector3.new(-14, 12.5, 10),
			Height = 5.8,
			TrunkWidth = 1.1,
			CrownSize = 4,
			CrownCount = 1,
			Yaw = 143,
		},
		{
			Position = Vector3.new(-9, 12.5, -16),
			Height = 8.1,
			TrunkWidth = 1.65,
			CrownSize = 5.2,
			CrownCount = 2,
			Yaw = 267,
		},
	}

	for index, spec in trees do
		addTree(
			record,
			model,
			"CanopyTree" .. index,
			spec,
			if index == 2 then Color3.fromRGB(83, 61, 40) else Color3.fromRGB(71, 54, 38),
			{
				Color3.fromRGB(48, 127, 67),
				Color3.fromRGB(75, 159, 75),
				Color3.fromRGB(101, 176, 78),
			}
		)
	end
end

local function addVitalitySprings(record: PlanetRecord)
	local model = beginVisual(record, "VitalitySprings")
	if not model then
		return
	end

	for index, position in {
		Vector3.new(-20, 12.3, 3),
		Vector3.new(-11, 12.3, 15),
	} do
		local stoneBasin = makeCylinder(
			"SpringBasin" .. index,
			model,
			Vector3.new(0.35, 5.6 - index * 0.5, 5.6 - index * 0.5),
			worldCFrame(record, CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))),
			Color3.fromRGB(76, 91, 79),
			Enum.Material.Rock
		)
		stoneBasin.CanCollide = false

		local water = makeCylinder(
			"SpringWater" .. index,
			model,
			Vector3.new(0.12, 4.4 - index * 0.45, 4.4 - index * 0.45),
			worldCFrame(record, CFrame.new(position + Vector3.new(0, 0.23, 0)) * CFrame.Angles(0, 0, math.rad(90))),
			if index == 1 then Color3.fromRGB(76, 204, 177) else Color3.fromRGB(89, 191, 221),
			Enum.Material.Glass
		)
		water.Transparency = 0.22
		water.CanCollide = false
	end
end

local function applyCrystalTransition(record: PlanetRecord)
	local model = beginVisual(record, "CrystalTransition")
	if not model then
		return
	end

	record.Body.Color = Color3.fromRGB(42, 44, 61)
	record.Body.Material = Enum.Material.Slate
	record.Surface.Color = Color3.fromRGB(68, 69, 88)
	record.Surface.Material = Enum.Material.Rock
	setCoreTheme(record, Color3.fromRGB(103, 176, 246), Color3.fromRGB(155, 101, 235))

	addCrystalCluster(
		record,
		model,
		"CoreCrystalWest",
		Vector3.new(-5.5, 12.25, -4.5),
		{ 2.4 },
		18,
		{ Color3.fromRGB(86, 219, 235), Color3.fromRGB(128, 105, 200) },
		false
	)
	addCrystalCluster(
		record,
		model,
		"CoreCrystalEast",
		Vector3.new(5.6, 12.25, -4.2),
		{ 2 },
		-22,
		{ Color3.fromRGB(123, 103, 226), Color3.fromRGB(76, 187, 221) },
		false
	)
end

local function addPrismDeposits(record: PlanetRecord)
	local model = beginVisual(record, "PrismDeposits")
	if not model then
		return
	end

	local palette = {
		Color3.fromRGB(78, 220, 237),
		Color3.fromRGB(95, 148, 225),
		Color3.fromRGB(142, 97, 218),
	}
	addCrystalCluster(record, model, "NorthDeposit", Vector3.new(17, 12.25, 10), { 4.7, 3.4, 2.4 }, 22, palette, false)
	addCrystalCluster(record, model, "SouthDeposit", Vector3.new(17, 12.25, -11), { 5.2, 3.1 }, -31, palette, false)
end

local function addResonantSpires(record: PlanetRecord)
	local model = beginVisual(record, "ResonantSpires")
	if not model then
		return
	end

	local palette = {
		Color3.fromRGB(74, 214, 237),
		Color3.fromRGB(99, 134, 218),
		Color3.fromRGB(167, 95, 224),
	}
	addCrystalCluster(record, model, "OuterSpire", Vector3.new(20, 12.25, 1), { 7.8, 5.2, 3 }, 11, palette, true)
	addCrystalCluster(record, model, "InnerSpire", Vector3.new(11, 12.25, -17), { 6.4, 4.1 }, -39, palette, false)
end

local function addMineralConduits(record: PlanetRecord)
	local model = beginVisual(record, "MineralConduits")
	if not model then
		return
	end

	local paths = {
		{ Vector3.new(16, 12.38, 8), Vector3.new(11, 12.38, 3) },
		{ Vector3.new(17, 12.38, -9), Vector3.new(11, 12.38, -5) },
	}

	for index, pathData in paths do
		addPathPart(
			record,
			model,
			"MineralBed" .. index,
			pathData[1],
			pathData[2],
			0.85,
			0.16,
			Color3.fromRGB(62, 67, 84),
			Enum.Material.Slate
		)
		local vein = addPathPart(
			record,
			model,
			"MineralVein" .. index,
			pathData[1] + Vector3.new(0, 0.1, 0),
			pathData[2] + Vector3.new(0, 0.1, 0),
			0.24,
			0.08,
			if index == 2 then Color3.fromRGB(132, 93, 224) else Color3.fromRGB(70, 198, 222),
			Enum.Material.Neon
		)
		vein.Transparency = 0.1
	end
end

local function addLuminousCaverns(record: PlanetRecord)
	local model = beginVisual(record, "LuminousCaverns")
	if not model then
		return
	end

	for index, ventData in {
		{ Vector3.new(10, 12.3, 15), 4.6, Color3.fromRGB(67, 197, 219) },
		{ Vector3.new(20, 12.3, -7), 3.8, Color3.fromRGB(145, 90, 218) },
	} do
		local rim = makeCylinder(
			"CavernRim" .. index,
			model,
			Vector3.new(0.34, ventData[2], ventData[2]),
			worldCFrame(record, CFrame.new(ventData[1]) * CFrame.Angles(0, 0, math.rad(90))),
			Color3.fromRGB(48, 51, 67),
			Enum.Material.Rock
		)
		rim.CanCollide = false

		local glow = makeCylinder(
			"CavernGlow" .. index,
			model,
			Vector3.new(0.12, ventData[2] - 1.1, ventData[2] - 1.1),
			worldCFrame(
				record,
				CFrame.new(ventData[1] + Vector3.new(0, 0.22, 0)) * CFrame.Angles(0, 0, math.rad(90))
			),
			ventData[3],
			Enum.Material.Neon
		)
		glow.Transparency = 0.18
		glow.CanCollide = false
	end
end

local function applyTechTransition(record: PlanetRecord)
	local model = beginVisual(record, "TechTransition")
	if not model then
		return
	end

	record.Body.Color = Color3.fromRGB(31, 35, 45)
	record.Body.Material = Enum.Material.Slate
	record.Surface.Color = Color3.fromRGB(52, 59, 70)
	record.Surface.Material = Enum.Material.Slate
	setCoreTheme(record, Color3.fromRGB(76, 224, 235), Color3.fromRGB(157, 93, 226))

	makeCylinder(
		"CoreTechPlatform",
		model,
		Vector3.new(0.55, 11.5, 11.5),
		worldCFrame(record, CFrame.new(0, 12.45, -2) * CFrame.Angles(0, 0, math.rad(90))),
		Color3.fromRGB(59, 67, 78),
		Enum.Material.Metal
	)

	local halo = makeCylinder(
		"CoreTechHalo",
		model,
		Vector3.new(0.12, 8.8, 8.8),
		worldCFrame(record, CFrame.new(0, 12.78, -2) * CFrame.Angles(0, 0, math.rad(90))),
		Color3.fromRGB(68, 207, 221),
		Enum.Material.Neon
	)
	halo.Transparency = 0.28
	halo.CanCollide = false

	for index, degrees in { 90, 270 } do
		local angle = math.rad(degrees)
		makePart(
			"Part",
			"CorePylon" .. index,
			model,
			Vector3.new(0.75, 2.4, 0.75),
			worldCFrame(
				record,
				CFrame.new(math.cos(angle) * 4.7, 13.7, -2 + math.sin(angle) * 4.7)
					* CFrame.Angles(math.rad(-12), -angle, 0)
			),
			Color3.fromRGB(78, 86, 97),
			Enum.Material.Metal
		)
	end
end

local TECH_PLATFORM_POSITIONS = {
	Vector3.new(-13, 12.55, -13),
	Vector3.new(14, 12.55, -12),
	Vector3.new(0, 12.55, -18),
}

local TECH_PATHS = {
	{ Vector3.new(-13, 12.55, -13), Vector3.new(0, 12.55, -18) },
	{ Vector3.new(14, 12.55, -12), Vector3.new(0, 12.55, -18) },
	{ Vector3.new(19, 12.55, 8), Vector3.new(15, 12.55, 1) },
}

local function addCircuitFoundations(record: PlanetRecord)
	local model = beginVisual(record, "CircuitFoundations")
	if not model then
		return
	end

	for index, position in TECH_PLATFORM_POSITIONS do
		makeCylinder(
			"TechPlatform" .. index,
			model,
			Vector3.new(0.65, if index == 3 then 10 else 7, if index == 3 then 10 else 7),
			worldCFrame(record, CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))),
			if index == 3 then Color3.fromRGB(53, 60, 72) else Color3.fromRGB(66, 74, 85),
			Enum.Material.Metal
		)
	end

	for index, pathData in TECH_PATHS do
		addPathPart(
			record,
			model,
			"CircuitHousing" .. index,
			pathData[1],
			pathData[2],
			1.35,
			0.22,
			Color3.fromRGB(60, 68, 78),
			Enum.Material.DiamondPlate
		)
	end
end

local function addPlasmaConduits(record: PlanetRecord)
	local model = beginVisual(record, "PlasmaConduits")
	if not model then
		return
	end

	for index, pathData in TECH_PATHS do
		local line = addPathPart(
			record,
			model,
			"PlasmaLine" .. index,
			pathData[1] + Vector3.new(0, 0.2, 0),
			pathData[2] + Vector3.new(0, 0.2, 0),
			0.26,
			0.08,
			if index % 2 == 0 then Color3.fromRGB(146, 84, 218) else Color3.fromRGB(60, 208, 223),
			Enum.Material.Neon
		)
		line.Transparency = 0.08
	end

	for index, position in TECH_PLATFORM_POSITIONS do
		if index < 3 then
			local node = makeBall(
				"PowerNode" .. index,
				model,
				Vector3.new(1.25, 1.25, 1.25),
				worldCFrame(record, CFrame.new(position + Vector3.new(0, 1.1, 0))),
				if index % 2 == 0 then Color3.fromRGB(155, 91, 223) else Color3.fromRGB(65, 213, 226),
				Enum.Material.Neon
			)
			node.CanCollide = false
		end
	end
end

local function addQuantumForge(record: PlanetRecord)
	local model = beginVisual(record, "QuantumForge")
	if not model then
		return
	end

	local root = Vector3.new(-13, 13, -13)
	makeCylinder(
		"ForgeBase",
		model,
		Vector3.new(1.1, 6.2, 6.2),
		worldCFrame(record, CFrame.new(root) * CFrame.Angles(0, 0, math.rad(90))),
		Color3.fromRGB(42, 48, 59),
		Enum.Material.Metal
	)

	for index, degrees in { 90, 270 } do
		local angle = math.rad(degrees)
		makePart(
			"Part",
			"ForgeSupport" .. index,
			model,
			Vector3.new(0.65, 4.6, 0.65),
			worldCFrame(
				record,
				CFrame.new(root + Vector3.new(math.cos(angle) * 2.1, 2.7, math.sin(angle) * 2.1))
					* CFrame.Angles(math.rad(8), -angle, 0)
			),
			Color3.fromRGB(83, 91, 101),
			Enum.Material.Metal
		)
	end

	local chamber = makeBall(
		"ForgeChamber",
		model,
		Vector3.new(3.1, 3.1, 3.1),
		worldCFrame(record, CFrame.new(root + Vector3.new(0, 3.7, 0))),
		Color3.fromRGB(95, 165, 217),
		Enum.Material.Glass
	)
	chamber.Transparency = 0.14
	chamber.CanCollide = false

	local forgeCore = makeBall(
		"ForgeCore",
		model,
		Vector3.new(1.4, 1.4, 1.4),
		chamber.CFrame,
		Color3.fromRGB(202, 91, 208),
		Enum.Material.Neon
	)
	forgeCore.CanCollide = false
end

local function addOrbitalRelays(record: PlanetRecord)
	local model = beginVisual(record, "OrbitalRelays")
	if not model then
		return
	end

	for relayIndex, relayData in {
		{ Vector3.new(19, 13, 8), 8.2 },
		{ Vector3.new(14, 13, -12), 6.8 },
	} do
		local position = relayData[1]
		local height = relayData[2]

		makeCylinder(
			"RelayBase" .. relayIndex,
			model,
			Vector3.new(0.8, 4.6, 4.6),
			worldCFrame(record, CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))),
			Color3.fromRGB(48, 55, 66),
			Enum.Material.Metal
		)

		makePart(
			"Part",
			"RelayMast" .. relayIndex,
			model,
			Vector3.new(0.75, height, 0.75),
			worldCFrame(record, CFrame.new(position + Vector3.new(0, height * 0.5, 0))),
			Color3.fromRGB(93, 102, 112),
			Enum.Material.Metal
		)

		local beacon = makeBall(
			"RelayBeacon" .. relayIndex,
			model,
			Vector3.new(1.25, 1.25, 1.25),
			worldCFrame(record, CFrame.new(position + Vector3.new(0, height + 0.2, 0))),
			if relayIndex == 1 then Color3.fromRGB(68, 213, 227) else Color3.fromRGB(157, 88, 222),
			Enum.Material.Neon
		)
		beacon.CanCollide = false
	end
end

local function addSingularityReactor(record: PlanetRecord)
	local model = beginVisual(record, "SingularityReactor")
	if not model then
		return
	end

	local root = Vector3.new(0, 12.9, -18)
	makeCylinder(
		"ReactorPedestal",
		model,
		Vector3.new(1.4, 8.5, 8.5),
		worldCFrame(record, CFrame.new(root) * CFrame.Angles(0, 0, math.rad(90))),
		Color3.fromRGB(35, 42, 54),
		Enum.Material.Metal
	)

	makeCylinder(
		"ReactorCollar",
		model,
		Vector3.new(2.8, 5.8, 5.8),
		worldCFrame(record, CFrame.new(root + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90))),
		Color3.fromRGB(72, 80, 93),
		Enum.Material.Metal
	)

	local singularityCenter = Vector3.new(0, 19.3, -18)
	local outerCore = makeBall(
		"ContainmentField",
		model,
		Vector3.new(5.8, 5.8, 5.8),
		worldCFrame(record, CFrame.new(singularityCenter)),
		Color3.fromRGB(81, 150, 210),
		Enum.Material.Glass
	)
	outerCore.Transparency = 0.38
	outerCore.CanCollide = false

	local singularity = makeBall(
		"Singularity",
		model,
		Vector3.new(3.4, 3.4, 3.4),
		outerCore.CFrame,
		Color3.fromRGB(184, 76, 225),
		Enum.Material.Neon
	)
	singularity.CanCollide = false

	for index, degrees in { 90, 270 } do
		local angle = math.rad(degrees)
		local foot = Vector3.new(math.cos(angle) * 3.6, 13.6, -18 + math.sin(angle) * 3.6)
		local shoulder = Vector3.new(math.cos(angle) * 2.7, 17.7, -18 + math.sin(angle) * 2.7)
		addBeam(
			record,
			model,
			"ContainmentSupport" .. index,
			foot,
			shoulder,
			0.65,
			Color3.fromRGB(82, 91, 104),
			Enum.Material.Metal
		)
	end

	addSegmentedRing(
		record,
		model,
		"EquatorialRing",
		singularityCenter,
		4.5,
		6,
		CFrame.new(),
		Color3.fromRGB(61, 211, 226)
	)
	addSegmentedRing(
		record,
		model,
		"PolarRing",
		singularityCenter,
		4.8,
		6,
		CFrame.Angles(math.rad(68), math.rad(18), 0),
		Color3.fromRGB(153, 86, 224)
	)

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(172, 91, 230)
	light.Brightness = 2.2
	light.Range = 19
	light.Shadows = false
	light.Parent = singularity

	local particles = Instance.new("ParticleEmitter")
	particles.Name = "SingularityParticles"
	particles.Color = ColorSequence.new(
		Color3.fromRGB(76, 214, 228),
		Color3.fromRGB(183, 83, 225)
	)
	particles.LightEmission = 0.75
	particles.Lifetime = NumberRange.new(0.75, 1.2)
	particles.Rate = 1.5
	particles.Speed = NumberRange.new(0.45, 0.9)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	particles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	particles.Parent = singularity
end

local visualBuilders = {
	TinyGenerator = addTinyGenerator,
	EnergyTree = addEnergyTree,
	CrystalField = addCrystalField,
	EnergyReactor = addEnergyReactor,
	VerdantTransition = applyVerdantTransition,
	MossGardens = addMossGardens,
	BloomGroves = addBloomGroves,
	LivingCanopy = addLivingCanopy,
	VitalitySprings = addVitalitySprings,
	CrystalTransition = applyCrystalTransition,
	PrismDeposits = addPrismDeposits,
	ResonantSpires = addResonantSpires,
	MineralConduits = addMineralConduits,
	LuminousCaverns = addLuminousCaverns,
	TechTransition = applyTechTransition,
	CircuitFoundations = addCircuitFoundations,
	PlasmaConduits = addPlasmaConduits,
	QuantumForge = addQuantumForge,
	OrbitalRelays = addOrbitalRelays,
	SingularityReactor = addSingularityReactor,
}

function PlanetService.Create(player: Player, callbacks): PlanetRecord
	PlanetService.Destroy(player)

	local slot = acquireSlot()
	local model = Instance.new("Model")
	model.Name = string.format("Planet_%d_%s", player.UserId, player.Name)
	model:SetAttribute("OwnerUserId", player.UserId)
	model.Parent = planetFolder

	local body = makeBall(
		"PlanetBody",
		model,
		Vector3.new(56, 22, 56),
		CFrame.new(),
		Color3.fromRGB(67, 61, 58),
		Enum.Material.Slate
	)

	makeCylinder(
		"RockRim",
		model,
		Vector3.new(4, 52, 52),
		CFrame.new(0, 8.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(71, 70, 68),
		Enum.Material.Rock
	)

	local surface = makeCylinder(
		"PlanetSurface",
		model,
		Vector3.new(2.2, 48, 48),
		CFrame.new(0, 11, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(111, 91, 72),
		Enum.Material.Ground
	)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlayerSpawn"
	spawn.Anchored = true
	spawn.CanCollide = true
	spawn.Enabled = false
	spawn.Neutral = true
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(0, 12.5, 16)
	spawn.Color = Color3.fromRGB(116, 232, 255)
	spawn.Material = Enum.Material.Neon
	spawn.Transparency = 0.32
	spawn.Parent = model

	local core, corePrompt = createCore(model)
	local terminal, upgradePrompt, upgradeLabel = createUpgradeTerminal(model)

	local unlocks = Instance.new("Folder")
	unlocks.Name = "Unlocks"
	unlocks.Parent = model

	local creatures = Instance.new("Folder")
	creatures.Name = "Creatures"
	creatures.Parent = model

	model.PrimaryPart = body
	model:PivotTo(getSlotCFrame(slot))

	local connections = {
		corePrompt.Triggered:Connect(function(triggeringPlayer)
			if triggeringPlayer == player and callbacks.OnCoreTriggered then
				callbacks.OnCoreTriggered(player)
			end
		end),
		upgradePrompt.Triggered:Connect(function(triggeringPlayer)
			if triggeringPlayer == player and callbacks.OnUpgradeTriggered then
				callbacks.OnUpgradeTriggered(player)
			end
		end),
	}

	local record: PlanetRecord = {
		Model = model,
		Slot = slot,
		Spawn = spawn,
		Core = core,
		UpgradeTerminal = terminal,
		UpgradeLabel = upgradeLabel,
		Surface = surface,
		Body = body,
		Unlocks = unlocks,
		Creatures = creatures,
		Connections = connections,
	}

	addBarrenFoundation(record)
	records[player] = record
	return record
end

function PlanetService.Destroy(player: Player)
	local record = records[player]
	if not record then
		return
	end

	for _, connection in record.Connections do
		connection:Disconnect()
	end

	table.insert(freeSlots, record.Slot)
	record.Model:Destroy()
	records[player] = nil
end

function PlanetService.TeleportCharacter(player: Player, character: Model)
	local record = records[player]
	if not record then
		return
	end

	local root = character:WaitForChild("HumanoidRootPart", 8)
	if root and character.Parent then
		character:PivotTo(record.Spawn.CFrame + Vector3.new(0, 4, 0))
	end
end

local function isPlayerNearPart(player: Player, part: BasePart, maximumDistance: number): boolean
	local character = player.Character
	if not character then
		return false
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") then
		return false
	end

	if not humanoid or humanoid.Health <= 0 then
		return false
	end

	return (root.Position - part.Position).Magnitude <= maximumDistance
end

function PlanetService.IsNearCore(player: Player, maximumDistance: number): boolean
	local record = records[player]
	if not record then
		return false
	end

	return isPlayerNearPart(player, record.Core, maximumDistance)
end

function PlanetService.IsNearUpgradeTerminal(player: Player, maximumDistance: number): boolean
	local record = records[player]
	if not record then
		return false
	end

	return isPlayerNearPart(player, record.UpgradeTerminal, maximumDistance)
end

function PlanetService.GetCreatureContainer(player: Player): Folder?
	local record = records[player]
	return if record then record.Creatures else nil
end

function PlanetService.GetCreatureSpawnPoints(player: Player, biome: string): { Vector3 }
	local record = records[player]
	local localPoints = creatureLocalPoints[biome]
	if not record or not localPoints then
		return {}
	end

	local worldPoints = {}
	local flatCore = Vector3.new(record.Core.Position.X, 0, record.Core.Position.Z)
	local flatTerminal =
		Vector3.new(record.UpgradeTerminal.Position.X, 0, record.UpgradeTerminal.Position.Z)
	local flatSpawn = Vector3.new(record.Spawn.Position.X, 0, record.Spawn.Position.Z)

	for _, localPoint in localPoints do
		local worldPoint = worldCFrame(record, CFrame.new(localPoint)).Position
		local flatPoint = Vector3.new(worldPoint.X, 0, worldPoint.Z)

		if
			(flatPoint - flatCore).Magnitude >= 7
			and (flatPoint - flatTerminal).Magnitude >= 7
			and (flatPoint - flatSpawn).Magnitude >= 7
		then
			table.insert(worldPoints, worldPoint)
		end
	end
	return worldPoints
end

function PlanetService.ApplyUpgradeVisual(player: Player, upgrade)
	local record = records[player]
	if not record then
		return
	end

	local builder = visualBuilders[upgrade.VisualId]
	if builder then
		builder(record)
	end

	local particles = record.Core:FindFirstChild("EnergyParticles")
	if particles and particles:IsA("ParticleEmitter") then
		local unlockedBiome = UpgradeConfig.GetBiomeUnlockedAtLevel(upgrade.Level)
		particles:Emit(if unlockedBiome then 48 else 18)
	end
end

function PlanetService.RestoreUpgradeVisuals(player: Player, upgradeLevel: number)
	local record = records[player]
	if not record then
		return
	end

	local maximumLevel = math.clamp(math.floor(upgradeLevel), 0, UpgradeConfig.GetCount())
	for level = 1, maximumLevel do
		local upgrade = UpgradeConfig.GetUpgrade(level)
		local builder = upgrade and visualBuilders[upgrade.VisualId]
		if builder then
			builder(record)
		end
	end
end

function PlanetService.UpdateUpgradeTerminal(player: Player, snapshot)
	local record = records[player]
	if not record then
		return
	end

	local prompt = record.UpgradeTerminal:FindFirstChild("BuyNextUpgrade")
	local terminalInset = record.Model:FindFirstChild("TerminalInset")
	if snapshot.IsComplete then
		record.UpgradeLabel.Text = "CURRENT FRONTIER REACHED\nMORE WORLDS COMING SOON"
		record.UpgradeLabel.TextColor3 = Color3.fromRGB(128, 255, 212)
		record.UpgradeTerminal.Color = Color3.fromRGB(76, 161, 142)
		if terminalInset and terminalInset:IsA("BasePart") then
			terminalInset.Color = Color3.fromRGB(91, 255, 193)
		end
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = false
		end
		return
	end

	local nextUpgrade = snapshot.NextUpgrade
	record.UpgradeLabel.Text =
		string.format("NEXT: %s\n%s ENERGY", nextUpgrade.Name, formatEnergy(nextUpgrade.Cost))

	if snapshot.CanAffordNextUpgrade then
		record.UpgradeLabel.TextColor3 = Color3.fromRGB(133, 255, 184)
		record.UpgradeTerminal.Color = Color3.fromRGB(73, 145, 116)
		if terminalInset and terminalInset:IsA("BasePart") then
			terminalInset.Color = Color3.fromRGB(84, 255, 166)
		end
	else
		record.UpgradeLabel.TextColor3 = Color3.fromRGB(255, 221, 121)
		record.UpgradeTerminal.Color = Color3.fromRGB(196, 150, 58)
		if terminalInset and terminalInset:IsA("BasePart") then
			terminalInset.Color = Color3.fromRGB(255, 196, 69)
		end
	end

	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = true
		prompt.ObjectText = string.format("%s — %s Energy", nextUpgrade.Name, formatEnergy(nextUpgrade.Cost))
	end
end

return PlanetService
