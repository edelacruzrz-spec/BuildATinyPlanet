local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CreatureConfig = require(ReplicatedStorage:WaitForChild("CreatureConfig"))

local CollectionController = {}
CollectionController.__index = CollectionController

local COLORS = {
	Background = Color3.fromRGB(12, 20, 34),
	Panel = Color3.fromRGB(21, 32, 51),
	Card = Color3.fromRGB(29, 42, 63),
	CardUnknown = Color3.fromRGB(39, 47, 60),
	Text = Color3.fromRGB(245, 249, 255),
	Secondary = Color3.fromRGB(174, 188, 211),
	Accent = Color3.fromRGB(91, 255, 224),
}

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, transparency: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 1.25
	stroke.Transparency = transparency
	stroke.Parent = parent
end

local function addTextConstraint(parent: TextLabel | TextButton, minimum: number, maximum: number)
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minimum
	constraint.MaxTextSize = maximum
	constraint.Parent = parent
end

local function makeLabel(
	name: string,
	parent: Instance,
	text: string,
	font: Enum.Font,
	color: Color3,
	alignment: Enum.TextXAlignment
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = font
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.TextXAlignment = alignment
	label.Parent = parent
	return label
end

local function createCreatureCard(parent: Instance, creature)
	local card = Instance.new("Frame")
	card.Name = creature.Id
	card.BackgroundColor3 = COLORS.CardUnknown
	card.BorderSizePixel = 0
	card.Size = UDim2.new(1, 0, 0, 52)
	card.Parent = parent
	addCorner(card, 10)

	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.BackgroundColor3 = Color3.fromRGB(65, 72, 84)
	icon.BorderSizePixel = 0
	icon.Position = UDim2.fromOffset(7, 6)
	icon.Size = UDim2.fromOffset(40, 40)
	icon.Parent = card
	addCorner(icon, 20)

	local unknown = makeLabel(
		"Unknown",
		icon,
		"?",
		Enum.Font.GothamBlack,
		Color3.fromRGB(145, 154, 169),
		Enum.TextXAlignment.Center
	)
	unknown.Size = UDim2.fromScale(1, 1)
	unknown.ZIndex = 44
	addTextConstraint(unknown, 17, 24)

	for eyeIndex, xScale in { 0.35, 0.65 } do
		local eye = Instance.new("Frame")
		eye.Name = "Eye" .. eyeIndex
		eye.AnchorPoint = Vector2.new(0.5, 0.5)
		eye.BackgroundColor3 = Color3.fromRGB(19, 28, 38)
		eye.BorderSizePixel = 0
		eye.Position = UDim2.fromScale(xScale, 0.47)
		eye.Size = UDim2.fromOffset(5, 7)
		eye.Visible = false
		eye.ZIndex = 44
		eye.Parent = icon
		addCorner(eye, 4)
	end

	local nameLabel = makeLabel(
		"CreatureName",
		card,
		"???",
		Enum.Font.GothamBold,
		COLORS.Text,
		Enum.TextXAlignment.Left
	)
	nameLabel.Position = UDim2.fromOffset(55, 6)
	nameLabel.Size = UDim2.new(1, -150, 0, 22)
	nameLabel.ZIndex = 43
	addTextConstraint(nameLabel, 11, 15)

	local details = makeLabel(
		"Details",
		card,
		creature.Biome:upper(),
		Enum.Font.GothamMedium,
		COLORS.Secondary,
		Enum.TextXAlignment.Left
	)
	details.Position = UDim2.fromOffset(55, 28)
	details.Size = UDim2.new(1, -150, 0, 17)
	details.ZIndex = 43
	addTextConstraint(details, 9, 11)

	local rarity = makeLabel(
		"Rarity",
		card,
		creature.Rarity:upper(),
		Enum.Font.GothamBold,
		CreatureConfig.GetRarityColor(creature.Rarity),
		Enum.TextXAlignment.Right
	)
	rarity.AnchorPoint = Vector2.new(1, 0.5)
	rarity.Position = UDim2.new(1, -9, 0.5, 0)
	rarity.Size = UDim2.fromOffset(86, 22)
	rarity.ZIndex = 43
	addTextConstraint(rarity, 9, 11)

	return {
		Frame = card,
		Icon = icon,
		Unknown = unknown,
		Name = nameLabel,
		Details = details,
		Eyes = {
			icon:FindFirstChild("Eye1"),
			icon:FindFirstChild("Eye2"),
		},
		Creature = creature,
	}
end

function CollectionController.new(screenGui: ScreenGui)
	local self = setmetatable({}, CollectionController)
	self.DiscoveredCreatures = {}
	self.Cards = {}

	local button = Instance.new("TextButton")
	button.Name = "CollectionButton"
	button.AnchorPoint = Vector2.new(0, 1)
	button.AutoButtonColor = true
	button.BackgroundColor3 = COLORS.Panel
	button.BackgroundTransparency = 0.05
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.Position = UDim2.new(0, 12, 1, -12)
	button.Size = UDim2.new(0.18, 0, 0, 38)
	button.Text = "COLLECTION · 0 / 16"
	button.TextColor3 = COLORS.Text
	button.TextScaled = true
	button.ZIndex = 25
	button.Parent = screenGui
	addCorner(button, 10)
	addStroke(button, COLORS.Accent, 0.55)
	addTextConstraint(button, 10, 13)

	local buttonSize = Instance.new("UISizeConstraint")
	buttonSize.MinSize = Vector2.new(142, 38)
	buttonSize.MaxSize = Vector2.new(190, 38)
	buttonSize.Parent = button

	local window = Instance.new("Frame")
	window.Name = "CollectionWindow"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.BackgroundColor3 = COLORS.Background
	window.BackgroundTransparency = 0.02
	window.BorderSizePixel = 0
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromScale(0.88, 0.78)
	window.Visible = false
	window.ZIndex = 40
	window.Parent = screenGui
	addCorner(window, 14)
	addStroke(window, COLORS.Accent, 0.25)

	local windowSize = Instance.new("UISizeConstraint")
	windowSize.MaxSize = Vector2.new(650, 560)
	windowSize.MinSize = Vector2.new(285, 300)
	windowSize.Parent = window

	local title = makeLabel(
		"Title",
		window,
		"CREATURE COLLECTION",
		Enum.Font.GothamBlack,
		COLORS.Text,
		Enum.TextXAlignment.Left
	)
	title.Position = UDim2.fromOffset(14, 10)
	title.Size = UDim2.new(1, -110, 0, 25)
	title.ZIndex = 41
	addTextConstraint(title, 14, 20)

	local progress = makeLabel(
		"Progress",
		window,
		"0 / 16 DISCOVERED",
		Enum.Font.GothamBold,
		COLORS.Accent,
		Enum.TextXAlignment.Left
	)
	progress.Position = UDim2.fromOffset(14, 36)
	progress.Size = UDim2.new(1, -75, 0, 18)
	progress.ZIndex = 41
	addTextConstraint(progress, 10, 13)

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "Close"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.AutoButtonColor = true
	closeButton.BackgroundColor3 = Color3.fromRGB(45, 57, 76)
	closeButton.BorderSizePixel = 0
	closeButton.Font = Enum.Font.GothamBlack
	closeButton.Position = UDim2.new(1, -10, 0, 10)
	closeButton.Size = UDim2.fromOffset(38, 38)
	closeButton.Text = "×"
	closeButton.TextColor3 = COLORS.Text
	closeButton.TextScaled = true
	closeButton.ZIndex = 42
	closeButton.Parent = window
	addCorner(closeButton, 9)
	addTextConstraint(closeButton, 18, 24)

	local content = Instance.new("ScrollingFrame")
	content.Name = "CreatureList"
	content.Active = true
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.CanvasSize = UDim2.new()
	content.Position = UDim2.fromOffset(10, 62)
	content.ScrollBarImageColor3 = COLORS.Accent
	content.ScrollBarThickness = 5
	content.Size = UDim2.new(1, -20, 1, -72)
	content.ZIndex = 41
	content.Parent = window

	local padding = Instance.new("UIPadding")
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 4)
	padding.Parent = content

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = content

	local layoutOrder = 0
	for _, biome in CreatureConfig.GetBiomeOrder() do
		layoutOrder += 1
		local biomeHeader = makeLabel(
			biome .. "Header",
			content,
			biome:upper(),
			Enum.Font.GothamBlack,
			CreatureConfig.GetBiomeColor(biome),
			Enum.TextXAlignment.Left
		)
		biomeHeader.LayoutOrder = layoutOrder
		biomeHeader.Size = UDim2.new(1, 0, 0, 25)
		biomeHeader.ZIndex = 42
		addTextConstraint(biomeHeader, 11, 14)

		for _, creature in CreatureConfig.GetAll() do
			if creature.Biome == biome then
				layoutOrder += 1
				local card = createCreatureCard(content, creature)
				card.Frame.LayoutOrder = layoutOrder
				card.Frame.ZIndex = 42
				card.Icon.ZIndex = 43
				self.Cards[creature.Id] = card
			end
		end
	end

	local viewportConnection: RBXScriptConnection?
	local function applyResponsiveButtonPosition()
		local camera = Workspace.CurrentCamera
		local viewportWidth = if camera then camera.ViewportSize.X else 1024

		if viewportWidth < 720 then
			button.AnchorPoint = Vector2.new(0, 0)
			button.Position = UDim2.fromOffset(8, 240)
		else
			button.AnchorPoint = Vector2.new(0, 1)
			button.Position = UDim2.new(0, 12, 1, -12)
		end
	end

	local function watchCurrentCamera()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end

		local camera = Workspace.CurrentCamera
		if camera then
			viewportConnection =
				camera:GetPropertyChangedSignal("ViewportSize"):Connect(applyResponsiveButtonPosition)
		end

		applyResponsiveButtonPosition()
	end

	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCurrentCamera)
	watchCurrentCamera()

	button.Activated:Connect(function()
		window.Visible = not window.Visible
	end)

	closeButton.Activated:Connect(function()
		window.Visible = false
	end)

	self.Button = button
	self.Window = window
	self.Progress = progress
	return self
end

function CollectionController:Update(snapshot)
	local discoveredCreatures = if type(snapshot.DiscoveredCreatures) == "table"
		then snapshot.DiscoveredCreatures
		else {}
	local discoveredCount = if type(snapshot.DiscoveredCreatureCount) == "number"
		then snapshot.DiscoveredCreatureCount
		else 0
	local creatureCount = if type(snapshot.CreatureCount) == "number"
		then snapshot.CreatureCount
		else CreatureConfig.GetCount()

	self.DiscoveredCreatures = discoveredCreatures
	self.Button.Text = string.format("COLLECTION · %d / %d", discoveredCount, creatureCount)
	self.Progress.Text = string.format("%d / %d DISCOVERED", discoveredCount, creatureCount)

	for creatureId, card in self.Cards do
		local discovered = discoveredCreatures[creatureId] == true
		card.Frame.BackgroundColor3 = if discovered then COLORS.Card else COLORS.CardUnknown
		card.Icon.BackgroundColor3 = if discovered
			then CreatureConfig.GetBiomeColor(card.Creature.Biome)
			else Color3.fromRGB(65, 72, 84)
		card.Unknown.Visible = not discovered
		card.Name.Text = if discovered then card.Creature.Name else "???"
		card.Details.Text = if discovered
			then string.format("%s · DISCOVERED", card.Creature.Biome:upper())
			else card.Creature.Biome:upper()

		for _, eye in card.Eyes do
			if eye and eye:IsA("GuiObject") then
				eye.Visible = discovered
			end
		end
	end
end

return CollectionController
