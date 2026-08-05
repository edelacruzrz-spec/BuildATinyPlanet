local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer

local UIController = {}
UIController.__index = UIController

local COLORS = {
	Background = Color3.fromRGB(12, 20, 34),
	Panel = Color3.fromRGB(21, 32, 51),
	Energy = Color3.fromRGB(91, 255, 224),
	Secondary = Color3.fromRGB(189, 198, 216),
	White = Color3.fromRGB(245, 249, 255),
	Ready = Color3.fromRGB(69, 220, 139),
	Waiting = Color3.fromRGB(76, 91, 116),
	Complete = Color3.fromRGB(162, 116, 255),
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

local function makeText(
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
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextXAlignment = alignment
	label.Parent = parent
	return label
end

local function makePanel(name: string, parent: Instance): Frame
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.BackgroundColor3 = COLORS.Background
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.Parent = parent
	addCorner(panel, 11)
	addStroke(panel, COLORS.Energy, 0.72)
	return panel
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

function UIController.new()
	local self = setmetatable({}, UIController)
	self.CanPurchase = false
	self.CanAscend = false
	self.PurchaseHandler = nil
	self.AscendHandler = nil

	local playerGui = player:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("TinyPlanetUI")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "TinyPlanetUI"
	screenGui.DisplayOrder = 10
	screenGui.IgnoreGuiInset = false
	screenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screenGui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	screenGui.ClipToDeviceSafeArea = true
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	local energyPanel = makePanel("EnergyPanel", screenGui)
	energyPanel.Position = UDim2.fromOffset(12, 12)
	energyPanel.Size = UDim2.new(0.24, 0, 0, 84)

	local energyConstraint = Instance.new("UISizeConstraint")
	energyConstraint.MinSize = Vector2.new(174, 84)
	energyConstraint.MaxSize = Vector2.new(224, 84)
	energyConstraint.Parent = energyPanel

	local energyTitle = makeText(
		"Title",
		energyPanel,
		"ENERGY",
		Enum.Font.GothamBold,
		COLORS.Secondary,
		Enum.TextXAlignment.Left
	)
	energyTitle.Position = UDim2.fromOffset(10, 6)
	energyTitle.Size = UDim2.new(1, -20, 0, 14)
	addTextConstraint(energyTitle, 9, 11)

	local energyValue = makeText(
		"Value",
		energyPanel,
		"—",
		Enum.Font.GothamBlack,
		COLORS.Energy,
		Enum.TextXAlignment.Left
	)
	energyValue.Position = UDim2.fromOffset(10, 18)
	energyValue.Size = UDim2.new(1, -20, 0, 36)
	addTextConstraint(energyValue, 21, 30)

	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.BackgroundColor3 = COLORS.Secondary
	divider.BackgroundTransparency = 0.8
	divider.BorderSizePixel = 0
	divider.Position = UDim2.new(0, 10, 0, 57)
	divider.Size = UDim2.new(1, -20, 0, 1)
	divider.Parent = energyPanel

	local perSecondTitle = makeText(
		"PerSecondTitle",
		energyPanel,
		"ENERGY / SEC",
		Enum.Font.GothamMedium,
		COLORS.Secondary,
		Enum.TextXAlignment.Left
	)
	perSecondTitle.Position = UDim2.fromOffset(10, 62)
	perSecondTitle.Size = UDim2.new(0.67, -10, 0, 15)
	addTextConstraint(perSecondTitle, 9, 11)

	local perSecondValue = makeText(
		"PerSecondValue",
		energyPanel,
		"—",
		Enum.Font.GothamBold,
		Color3.fromRGB(181, 142, 255),
		Enum.TextXAlignment.Right
	)
	perSecondValue.AnchorPoint = Vector2.new(1, 0)
	perSecondValue.Position = UDim2.new(1, -10, 0, 61)
	perSecondValue.Size = UDim2.new(0.33, 0, 0, 17)
	addTextConstraint(perSecondValue, 11, 14)

	local upgradePanel = makePanel("UpgradePanel", screenGui)
	upgradePanel.AnchorPoint = Vector2.new(1, 0)
	upgradePanel.Position = UDim2.new(1, -12, 0, 12)
	upgradePanel.Size = UDim2.new(0.3, 0, 0, 132)
	local upgradeStroke = upgradePanel:FindFirstChildOfClass("UIStroke")
	if upgradeStroke then
		upgradeStroke.Color = Color3.fromRGB(255, 220, 115)
	end

	local upgradeConstraint = Instance.new("UISizeConstraint")
	upgradeConstraint.MinSize = Vector2.new(210, 132)
	upgradeConstraint.MaxSize = Vector2.new(300, 132)
	upgradeConstraint.Parent = upgradePanel

	local biomeName = makeText(
		"BiomeName",
		upgradePanel,
		"LOADING PLANET...",
		Enum.Font.GothamBold,
		COLORS.Energy,
		Enum.TextXAlignment.Left
	)
	biomeName.Position = UDim2.fromOffset(10, 6)
	biomeName.Size = UDim2.new(0.62, -10, 0, 15)
	addTextConstraint(biomeName, 9, 11)

	local biomeProgress = makeText(
		"BiomeProgress",
		upgradePanel,
		"— / — UPGRADES",
		Enum.Font.GothamBold,
		COLORS.Secondary,
		Enum.TextXAlignment.Right
	)
	biomeProgress.AnchorPoint = Vector2.new(1, 0)
	biomeProgress.Position = UDim2.new(1, -10, 0, 6)
	biomeProgress.Size = UDim2.new(0.38, 0, 0, 15)
	addTextConstraint(biomeProgress, 8, 10)

	local nextTitle = makeText(
		"Title",
		upgradePanel,
		"NEXT UPGRADE",
		Enum.Font.GothamBold,
		COLORS.Secondary,
		Enum.TextXAlignment.Left
	)
	nextTitle.Position = UDim2.fromOffset(10, 27)
	nextTitle.Size = UDim2.new(1, -20, 0, 12)
	addTextConstraint(nextTitle, 9, 11)

	local nextName = makeText(
		"Name",
		upgradePanel,
		"Loading Planet...",
		Enum.Font.GothamBold,
		COLORS.White,
		Enum.TextXAlignment.Left
	)
	nextName.Position = UDim2.fromOffset(10, 40)
	nextName.Size = UDim2.new(0.65, -10, 0, 25)
	addTextConstraint(nextName, 12, 16)

	local nextCost = makeText(
		"Cost",
		upgradePanel,
		"",
		Enum.Font.GothamBlack,
		Color3.fromRGB(255, 220, 115),
		Enum.TextXAlignment.Right
	)
	nextCost.AnchorPoint = Vector2.new(1, 0)
	nextCost.Position = UDim2.new(1, -10, 0, 40)
	nextCost.Size = UDim2.new(0.35, 0, 0, 25)
	addTextConstraint(nextCost, 11, 15)

	local purchaseButton = Instance.new("TextButton")
	purchaseButton.Name = "PurchaseButton"
	purchaseButton.AutoButtonColor = false
	purchaseButton.BackgroundColor3 = COLORS.Waiting
	purchaseButton.BorderSizePixel = 0
	purchaseButton.Font = Enum.Font.GothamBlack
	purchaseButton.Position = UDim2.new(0, 10, 1, -48)
	purchaseButton.Size = UDim2.new(1, -20, 0, 38)
	purchaseButton.Text = "LOADING..."
	purchaseButton.TextColor3 = COLORS.White
	purchaseButton.TextScaled = true
	purchaseButton.Parent = upgradePanel
	addCorner(purchaseButton, 9)
	addTextConstraint(purchaseButton, 11, 15)

	purchaseButton.Activated:Connect(function()
		if self.CanAscend and self.AscendHandler then
			self.AscendHandler()
		elseif self.CanPurchase and self.PurchaseHandler then
			self.PurchaseHandler()
		end
	end)

	local energyScale = Instance.new("UIScale")
	energyScale.Scale = 1
	energyScale.Parent = energyValue

	local viewportConnection: RBXScriptConnection?
	local function applyResponsiveLayout()
		local camera = Workspace.CurrentCamera
		local viewportWidth = if camera then camera.ViewportSize.X else 1024
		local narrowScreen = viewportWidth < 720

		if narrowScreen then
			energyPanel.AnchorPoint = Vector2.new(0, 0)
			energyPanel.Position = UDim2.fromOffset(8, 8)
			energyPanel.Size = UDim2.new(0.52, 0, 0, 84)

			upgradePanel.AnchorPoint = Vector2.new(0, 0)
			upgradePanel.Position = UDim2.fromOffset(8, 100)
			upgradePanel.Size = UDim2.new(0.72, 0, 0, 132)
		else
			energyPanel.AnchorPoint = Vector2.new(0, 0)
			energyPanel.Position = UDim2.fromOffset(12, 12)
			energyPanel.Size = UDim2.new(0.24, 0, 0, 84)

			upgradePanel.AnchorPoint = Vector2.new(1, 0)
			upgradePanel.Position = UDim2.new(1, -12, 0, 12)
			upgradePanel.Size = UDim2.new(0.3, 0, 0, 132)
		end
	end

	local function watchCurrentCamera()
		if viewportConnection then
			viewportConnection:Disconnect()
			viewportConnection = nil
		end

		local camera = Workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(applyResponsiveLayout)
		end

		applyResponsiveLayout()
	end

	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCurrentCamera)
	watchCurrentCamera()

	self.ScreenGui = screenGui
	self.EnergyPanel = energyPanel
	self.UpgradePanel = upgradePanel
	self.EnergyValue = energyValue
	self.EnergyScale = energyScale
	self.PerSecondValue = perSecondValue
	self.BiomeName = biomeName
	self.BiomeProgress = biomeProgress
	self.NextName = nextName
	self.NextCost = nextCost
	self.PurchaseButton = purchaseButton

	return self
end

function UIController:SetPurchaseHandler(handler)
	self.PurchaseHandler = handler
end

function UIController:SetAscendHandler(handler)
	self.AscendHandler = handler
end

function UIController:Update(snapshot)
	self.EnergyValue.Text = formatEnergy(snapshot.Energy)
	self.PerSecondValue.Text = formatEnergy(snapshot.EnergyPerSecond)

	local currentBiome = snapshot.CurrentBiome
	self.BiomeName.Text = currentBiome.Name
	self.BiomeProgress.Text = string.format(
		"%d / %d UPGRADES",
		currentBiome.Progress,
		currentBiome.ProgressTarget
	)

	if snapshot.IsComplete then
		self.CanPurchase = false
		self.CanAscend = snapshot.CanAscend == true
		self.NextName.Text = "Ascension Ready"
		self.NextCost.Text = string.format("+%d ✦", snapshot.AscensionReward or 1)
		self.NextCost.TextColor3 = Color3.fromRGB(225, 126, 255)
		self.PurchaseButton.Active = self.CanAscend
		self.PurchaseButton.BackgroundColor3 = COLORS.Complete
		self.PurchaseButton.Text = "ASCEND"
		return
	end

	self.CanAscend = false
	local nextUpgrade = snapshot.NextUpgrade
	self.NextName.Text = nextUpgrade.Name
	self.NextCost.Text = string.format("%s E", formatEnergy(nextUpgrade.Cost))
	self.NextCost.TextColor3 = Color3.fromRGB(255, 220, 115)
	self.CanPurchase = snapshot.CanAffordNextUpgrade
	self.PurchaseButton.Active = self.CanPurchase

	if self.CanPurchase then
		self.PurchaseButton.BackgroundColor3 = COLORS.Ready
		self.PurchaseButton.Text = "BUY UPGRADE"
	else
		local missingEnergy = math.max(0, nextUpgrade.Cost - snapshot.Energy)
		self.PurchaseButton.BackgroundColor3 = COLORS.Waiting
		self.PurchaseButton.Text = string.format("NEED %s ENERGY", formatEnergy(missingEnergy))
	end
end

function UIController:PulseEnergy()
	self.EnergyScale.Scale = 1.1
	TweenService:Create(
		self.EnergyScale,
		TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end

return UIController
