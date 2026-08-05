local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AscensionConfig = require(ReplicatedStorage:WaitForChild("AscensionConfig"))

local AscensionController = {}
AscensionController.__index = AscensionController

local COLORS = {
	Background = Color3.fromRGB(12, 20, 34),
	Panel = Color3.fromRGB(24, 34, 54),
	Card = Color3.fromRGB(31, 43, 66),
	Text = Color3.fromRGB(245, 249, 255),
	Secondary = Color3.fromRGB(178, 191, 214),
	Stardust = Color3.fromRGB(225, 126, 255),
	Accent = Color3.fromRGB(103, 221, 239),
	Ready = Color3.fromRGB(161, 91, 226),
}

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, transparency: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 1.4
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
	parent: Instance?,
	text: string,
	position: UDim2,
	size: UDim2,
	font: Enum.Font,
	color: Color3,
	alignment: Enum.TextXAlignment
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = font
	label.Position = position
	label.Size = size
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.TextWrapped = true
	label.TextXAlignment = alignment
	label.ZIndex = 52
	if parent then
		label.Parent = parent
	end
	addTextConstraint(label, 9, 18)
	return label
end

local function makeButton(parent: Instance, text: string, position: UDim2, size: UDim2): TextButton
	local button = Instance.new("TextButton")
	button.AutoButtonColor = true
	button.BackgroundColor3 = COLORS.Ready
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBlack
	button.Position = position
	button.Size = size
	button.Text = text
	button.TextColor3 = COLORS.Text
	button.TextScaled = true
	button.ZIndex = 53
	button.Parent = parent
	addCorner(button, 9)
	addTextConstraint(button, 10, 14)
	return button
end

local function makeWindow(screenGui: ScreenGui, name: string, titleText: string): Frame
	local window = Instance.new("Frame")
	window.Name = name
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.BackgroundColor3 = COLORS.Background
	window.BackgroundTransparency = 0.02
	window.BorderSizePixel = 0
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromScale(0.84, 0.82)
	window.Visible = false
	window.ZIndex = 50
	window.Parent = screenGui
	addCorner(window, 14)
	addStroke(window, COLORS.Stardust, 0.18)

	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = Vector2.new(300, 300)
	constraint.MaxSize = Vector2.new(520, 500)
	constraint.Parent = window

	makeLabel(
		window,
		titleText,
		UDim2.fromOffset(14, 10),
		UDim2.new(1, -70, 0, 28),
		Enum.Font.GothamBlack,
		COLORS.Text,
		Enum.TextXAlignment.Left
	)

	local close = makeButton(
		window,
		"×",
		UDim2.new(1, -48, 0, 9),
		UDim2.fromOffset(38, 38)
	)
	close.BackgroundColor3 = Color3.fromRGB(50, 59, 78)
	close.Activated:Connect(function()
		window.Visible = false
	end)
	return window
end

function AscensionController.new(screenGui: ScreenGui, onAscend, onBuyPermanentUpgrade)
	local self = setmetatable({}, AscensionController)
	self.OnAscend = onAscend
	self.OnBuyPermanentUpgrade = onBuyPermanentUpgrade
	self.Snapshot = nil
	self.ConfirmArmed = false
	self.PermanentCards = {}

	local cosmicButton = makeButton(
		screenGui,
		"COSMIC UPGRADES",
		UDim2.new(0, 210, 1, -50),
		UDim2.fromOffset(170, 38)
	)
	cosmicButton.Name = "CosmicUpgradesButton"
	cosmicButton.AnchorPoint = Vector2.new(0, 1)
	cosmicButton.BackgroundColor3 = COLORS.Panel
	cosmicButton.Visible = false
	cosmicButton.ZIndex = 25
	addStroke(cosmicButton, COLORS.Stardust, 0.4)

	local ascensionWindow = makeWindow(screenGui, "AscensionWindow", "ASCENSION")
	local ascensionStats = makeLabel(
		ascensionWindow,
		"Ascensions: 0     Stardust: 0",
		UDim2.fromOffset(14, 48),
		UDim2.new(1, -28, 0, 24),
		Enum.Font.GothamBold,
		COLORS.Stardust,
		Enum.TextXAlignment.Left
	)
	local reward = makeLabel(
		nil,
		"REWARD\n+1 STARDUST",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, -4, 0, 58),
		Enum.Font.GothamBlack,
		COLORS.Stardust,
		Enum.TextXAlignment.Center
	)
	local reset = makeLabel(
		nil,
		"RESET\nEnergy · Upgrades · Planet",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, -4, 0, 62),
		Enum.Font.GothamBold,
		Color3.fromRGB(255, 164, 132),
		Enum.TextXAlignment.Center
	)
	reset.BackgroundColor3 = COLORS.Card
	reset.BackgroundTransparency = 0.05
	addCorner(reset, 10)
	local keep = makeLabel(
		nil,
		"KEEP\nCreatures · Lifetime Energy\nStardust · Permanent Upgrades",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, -4, 0, 70),
		Enum.Font.GothamBold,
		Color3.fromRGB(111, 232, 180),
		Enum.TextXAlignment.Center
	)
	keep.BackgroundColor3 = COLORS.Card
	keep.BackgroundTransparency = 0.05
	addCorner(keep, 10)
	reward.LayoutOrder = 1
	reset.LayoutOrder = 2
	keep.LayoutOrder = 3

	local ascensionBody = Instance.new("ScrollingFrame")
	ascensionBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
	ascensionBody.BackgroundTransparency = 1
	ascensionBody.BorderSizePixel = 0
	ascensionBody.CanvasSize = UDim2.fromOffset(0, 0)
	ascensionBody.Position = UDim2.fromOffset(14, 78)
	ascensionBody.ScrollBarImageColor3 = COLORS.Stardust
	ascensionBody.ScrollBarThickness = 4
	ascensionBody.ScrollingDirection = Enum.ScrollingDirection.Y
	ascensionBody.Size = UDim2.new(1, -28, 1, -146)
	ascensionBody.ZIndex = 51
	ascensionBody.Parent = ascensionWindow

	local ascensionLayout = Instance.new("UIListLayout")
	ascensionLayout.Padding = UDim.new(0, 8)
	ascensionLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ascensionLayout.Parent = ascensionBody
	reward.Parent = ascensionBody
	reset.Parent = ascensionBody
	keep.Parent = ascensionBody

	local ascendButton = makeButton(
		ascensionWindow,
		"ASCEND",
		UDim2.new(0, 14, 1, -58),
		UDim2.new(1, -28, 0, 44)
	)

	local cosmicWindow = makeWindow(screenGui, "CosmicUpgradesWindow", "COSMIC UPGRADES")
	local cosmicStats = makeLabel(
		cosmicWindow,
		"STARDUST: 0",
		UDim2.fromOffset(14, 47),
		UDim2.new(1, -28, 0, 24),
		Enum.Font.GothamBold,
		COLORS.Stardust,
		Enum.TextXAlignment.Left
	)

	local cosmicList = Instance.new("ScrollingFrame")
	cosmicList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	cosmicList.BackgroundTransparency = 1
	cosmicList.BorderSizePixel = 0
	cosmicList.CanvasSize = UDim2.fromOffset(0, 0)
	cosmicList.Position = UDim2.fromOffset(12, 78)
	cosmicList.ScrollBarImageColor3 = COLORS.Stardust
	cosmicList.ScrollBarThickness = 4
	cosmicList.ScrollingDirection = Enum.ScrollingDirection.Y
	cosmicList.Size = UDim2.new(1, -24, 1, -90)
	cosmicList.ZIndex = 51
	cosmicList.Parent = cosmicWindow

	local cosmicLayout = Instance.new("UIListLayout")
	cosmicLayout.Padding = UDim.new(0, 8)
	cosmicLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cosmicLayout.Parent = cosmicList

	for index, upgrade in AscensionConfig.GetAllPermanentUpgrades() do
		local card = Instance.new("Frame")
		card.BackgroundColor3 = COLORS.Card
		card.BorderSizePixel = 0
		card.LayoutOrder = index
		card.Size = UDim2.new(1, -4, 0, 74)
		card.ZIndex = 51
		card.Parent = cosmicList
		addCorner(card, 10)

		local name = makeLabel(
			card,
			upgrade.Name,
			UDim2.fromOffset(10, 6),
			UDim2.new(1, -130, 0, 22),
			Enum.Font.GothamBold,
			COLORS.Text,
			Enum.TextXAlignment.Left
		)
		local effect = makeLabel(
			card,
			upgrade.Description,
			UDim2.fromOffset(10, 31),
			UDim2.new(1, -130, 0, 33),
			Enum.Font.GothamMedium,
			COLORS.Secondary,
			Enum.TextXAlignment.Left
		)
		effect.TextWrapped = true
		local buy = makeButton(
			card,
			"LEVEL 0 · 1 ✦",
			UDim2.new(1, -118, 0.5, -19),
			UDim2.fromOffset(108, 38)
		)
		buy.Activated:Connect(function()
			if self.OnBuyPermanentUpgrade then
				self.OnBuyPermanentUpgrade(upgrade.Id)
			end
		end)
		self.PermanentCards[upgrade.Id] = {
			Upgrade = upgrade,
			Button = buy,
			Name = name,
		}
	end

	cosmicButton.Activated:Connect(function()
		ascensionWindow.Visible = false
		cosmicWindow.Visible = not cosmicWindow.Visible
	end)

	ascendButton.Activated:Connect(function()
		if not self.Snapshot or not self.Snapshot.CanAscend then
			return
		end
		if not self.ConfirmArmed then
			self.ConfirmArmed = true
			ascendButton.Text = "ARE YOU SURE?"
			task.delay(3, function()
				if self.ConfirmArmed then
					self.ConfirmArmed = false
					ascendButton.Text = "ASCEND"
				end
			end)
			return
		end

		self.ConfirmArmed = false
		ascendButton.Active = false
		ascendButton.Text = "ASCENDING..."
		if self.OnAscend then
			self.OnAscend()
		end
		task.delay(5, function()
			if ascendButton.Parent and not ascendButton.Active then
				ascendButton.Active = true
				ascendButton.Text = "ASCEND"
			end
		end)
	end)

	local viewportConnection: RBXScriptConnection?
	local function positionCosmicButton()
		local camera = Workspace.CurrentCamera
		local narrow = camera and camera.ViewportSize.X < 720
		cosmicButton.AnchorPoint = Vector2.new(0, if narrow then 0 else 1)
		cosmicButton.Position = if narrow
			then UDim2.fromOffset(8, 286)
			else UDim2.new(0, 210, 1, -12)
	end
	local function watchCamera()
		if viewportConnection then
			viewportConnection:Disconnect()
		end
		local camera = Workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(positionCosmicButton)
		end
		positionCosmicButton()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()

	self.CosmicButton = cosmicButton
	self.AscensionWindow = ascensionWindow
	self.CosmicWindow = cosmicWindow
	self.AscensionStats = ascensionStats
	self.Reward = reward
	self.AscendButton = ascendButton
	self.CosmicStats = cosmicStats
	return self
end

function AscensionController:OpenAscension()
	if not self.Snapshot or not self.Snapshot.CanAscend then
		return
	end
	self.CosmicWindow.Visible = false
	self.AscensionWindow.Visible = true
	self.ConfirmArmed = false
	self.AscendButton.Active = true
	self.AscendButton.Text = "ASCEND"
end

function AscensionController:Update(snapshot)
	self.Snapshot = snapshot
	local stardust = if type(snapshot.Stardust) == "number" then snapshot.Stardust else 0
	local ascensions = if type(snapshot.AscensionCount) == "number" then snapshot.AscensionCount else 0
	local reward = if type(snapshot.AscensionReward) == "number" then snapshot.AscensionReward else 1
	local levels = if type(snapshot.PermanentUpgrades) == "table" then snapshot.PermanentUpgrades else {}

	self.CosmicButton.Visible = ascensions > 0
	self.AscensionStats.Text =
		string.format("Ascensions: %d     Stardust: %d", ascensions, stardust)
	self.Reward.Text = string.format("REWARD\n+%d STARDUST", reward)
	self.CosmicStats.Text = string.format("STARDUST: %d", stardust)

	if not snapshot.CanAscend then
		self.AscensionWindow.Visible = false
	end

	for upgradeId, card in self.PermanentCards do
		local level = levels[upgradeId] or 0
		local cost = AscensionConfig.GetNextUpgradeCost(upgradeId, level)
		card.Button.Text = if cost
			then string.format("LEVEL %d · %d ✦", level, cost)
			else string.format("LEVEL %d · MAX", level)
		card.Button.Active = cost ~= nil
		card.Button.BackgroundColor3 = if cost then COLORS.Ready else Color3.fromRGB(68, 78, 98)
	end
end

return AscensionController
