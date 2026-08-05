local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local QuestConfig = require(ReplicatedStorage:WaitForChild("QuestConfig"))

local QuestController = {}
QuestController.__index = QuestController

local COLORS = {
	Background = Color3.fromRGB(12, 20, 34),
	Panel = Color3.fromRGB(24, 35, 54),
	Card = Color3.fromRGB(31, 44, 66),
	Text = Color3.fromRGB(245, 249, 255),
	Secondary = Color3.fromRGB(178, 191, 214),
	Accent = Color3.fromRGB(255, 196, 91),
	Ready = Color3.fromRGB(69, 220, 139),
	Waiting = Color3.fromRGB(69, 82, 105),
	Claimed = Color3.fromRGB(83, 93, 112),
	Stardust = Color3.fromRGB(225, 126, 255),
}

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, transparency: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 1.3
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
	parent: Instance,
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
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextWrapped = true
	label.TextXAlignment = alignment
	label.ZIndex = 62
	label.Parent = parent
	addTextConstraint(label, 9, 16)
	return label
end

local function makeButton(parent: Instance, text: string): TextButton
	local button = Instance.new("TextButton")
	button.AutoButtonColor = true
	button.BackgroundColor3 = COLORS.Waiting
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBlack
	button.Size = UDim2.fromOffset(108, 36)
	button.Text = text
	button.TextColor3 = COLORS.Text
	button.TextScaled = true
	button.ZIndex = 63
	button.Parent = parent
	addCorner(button, 8)
	addTextConstraint(button, 9, 13)
	return button
end

local function formatNumber(value: number): string
	if value >= 1_000_000_000 then
		return string.format("%.1fB", value / 1_000_000_000)
	elseif value >= 1_000_000 then
		return string.format("%.1fM", value / 1_000_000)
	elseif value >= 10_000 then
		return string.format("%.1fK", value / 1_000)
	end
	return tostring(math.floor(value))
end

local function formatReward(reward): string
	if not reward then
		return "—"
	end
	local suffix = if reward.Type == "Stardust" then " ✦" else " E"
	return "+" .. formatNumber(reward.Amount or 0) .. suffix
end

local function createQuestCard(parent: Instance, layoutOrder: number)
	local card = Instance.new("Frame")
	card.BackgroundColor3 = COLORS.Card
	card.BorderSizePixel = 0
	card.LayoutOrder = layoutOrder
	card.Size = UDim2.new(1, -5, 0, 94)
	card.ZIndex = 61
	card.Parent = parent
	addCorner(card, 10)

	local name = makeLabel(
		card,
		"Quest",
		UDim2.fromOffset(10, 7),
		UDim2.new(1, -132, 0, 20),
		Enum.Font.GothamBold,
		COLORS.Text,
		Enum.TextXAlignment.Left
	)
	local description = makeLabel(
		card,
		"Description",
		UDim2.fromOffset(10, 29),
		UDim2.new(1, -132, 0, 28),
		Enum.Font.GothamMedium,
		COLORS.Secondary,
		Enum.TextXAlignment.Left
	)
	local progress = makeLabel(
		card,
		"0 / 1",
		UDim2.fromOffset(10, 65),
		UDim2.new(1, -132, 0, 18),
		Enum.Font.GothamBold,
		COLORS.Accent,
		Enum.TextXAlignment.Left
	)
	local reward = makeLabel(
		card,
		"+0 E",
		UDim2.new(1, -118, 0, 51),
		UDim2.fromOffset(108, 25),
		Enum.Font.GothamBold,
		COLORS.Accent,
		Enum.TextXAlignment.Center
	)
	local claim = makeButton(card, "IN PROGRESS")
	claim.Position = UDim2.new(1, -118, 0, 10)

	return {
		Frame = card,
		Name = name,
		Description = description,
		Progress = progress,
		Reward = reward,
		Claim = claim,
	}
end

local function updateCard(card, item)
	card.Name.Text = item.Name or "Quest"
	card.Description.Text = item.Description or ""
	card.Progress.Text = string.format(
		"%s / %s",
		formatNumber(item.Progress or 0),
		formatNumber(item.Target or 0)
	)
	card.Reward.Text = formatReward(item.Reward)
	card.Reward.TextColor3 = if item.Reward and item.Reward.Type == "Stardust"
		then COLORS.Stardust
		else COLORS.Accent

	if item.Claimed then
		card.Claim.Active = false
		card.Claim.AutoButtonColor = false
		card.Claim.BackgroundColor3 = COLORS.Claimed
		card.Claim.Text = "CLAIMED"
	elseif item.IsComplete then
		card.Claim.Active = true
		card.Claim.AutoButtonColor = true
		card.Claim.BackgroundColor3 = COLORS.Ready
		card.Claim.Text = "READY TO CLAIM"
	else
		card.Claim.Active = false
		card.Claim.AutoButtonColor = false
		card.Claim.BackgroundColor3 = COLORS.Waiting
		card.Claim.Text = "IN PROGRESS"
	end
end

function QuestController.new(screenGui: ScreenGui, onClaimDaily, onClaimGoal, onOpen)
	local self = setmetatable({}, QuestController)
	self.OnClaimDaily = onClaimDaily
	self.OnClaimGoal = onClaimGoal
	self.OnOpen = onOpen
	self.AscensionCount = 0
	self.DailyCards = {}
	self.GoalCards = {}

	local button = makeButton(screenGui, "QUESTS")
	button.Name = "QuestsButton"
	button.AnchorPoint = Vector2.new(0, 1)
	button.BackgroundColor3 = COLORS.Panel
	button.Position = UDim2.new(0, 390, 1, -12)
	button.Size = UDim2.fromOffset(132, 38)
	button.ZIndex = 25
	addStroke(button, COLORS.Accent, 0.45)

	local window = Instance.new("Frame")
	window.Name = "QuestsWindow"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.BackgroundColor3 = COLORS.Background
	window.BackgroundTransparency = 0.02
	window.BorderSizePixel = 0
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromScale(0.88, 0.82)
	window.Visible = false
	window.ZIndex = 60
	window.Parent = screenGui
	addCorner(window, 14)
	addStroke(window, COLORS.Accent, 0.2)

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(300, 300)
	sizeConstraint.MaxSize = Vector2.new(620, 580)
	sizeConstraint.Parent = window

	makeLabel(
		window,
		"QUESTS",
		UDim2.fromOffset(14, 10),
		UDim2.new(1, -80, 0, 28),
		Enum.Font.GothamBlack,
		COLORS.Text,
		Enum.TextXAlignment.Left
	)
	local dayLabel = makeLabel(
		window,
		"DAILY RESET · UTC",
		UDim2.fromOffset(14, 39),
		UDim2.new(1, -80, 0, 18),
		Enum.Font.GothamBold,
		COLORS.Secondary,
		Enum.TextXAlignment.Left
	)

	local close = makeButton(window, "×")
	close.Position = UDim2.new(1, -48, 0, 10)
	close.Size = UDim2.fromOffset(38, 38)
	close.BackgroundColor3 = Color3.fromRGB(50, 59, 78)

	local content = Instance.new("ScrollingFrame")
	content.Active = true
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.CanvasSize = UDim2.fromOffset(0, 0)
	content.Position = UDim2.fromOffset(10, 64)
	content.ScrollBarImageColor3 = COLORS.Accent
	content.ScrollBarThickness = 5
	content.ScrollingDirection = Enum.ScrollingDirection.Y
	content.Size = UDim2.new(1, -20, 1, -74)
	content.ZIndex = 61
	content.Parent = window

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = content

	local dailyHeader = makeLabel(
		content,
		"DAILY MISSIONS",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, -5, 0, 28),
		Enum.Font.GothamBlack,
		COLORS.Accent,
		Enum.TextXAlignment.Left
	)
	dailyHeader.LayoutOrder = 1

	for slot = 1, QuestConfig.DailyQuestCount do
		local card = createQuestCard(content, 1 + slot)
		card.Claim.Activated:Connect(function()
			if card.Claim.Active and self.OnClaimDaily then
				self.OnClaimDaily(slot)
			end
		end)
		self.DailyCards[slot] = card
	end

	local goalsHeader = makeLabel(
		content,
		"LONG-TERM GOALS",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, -5, 0, 28),
		Enum.Font.GothamBlack,
		COLORS.Stardust,
		Enum.TextXAlignment.Left
	)
	goalsHeader.LayoutOrder = 5

	for index, goal in QuestConfig.GetGoals() do
		local card = createQuestCard(content, 5 + index)
		card.Claim.Activated:Connect(function()
			if card.Claim.Active and self.OnClaimGoal then
				self.OnClaimGoal(goal.Id)
			end
		end)
		self.GoalCards[goal.Id] = card
	end

	local viewportConnection: RBXScriptConnection?
	local function positionButton()
		local camera = Workspace.CurrentCamera
		local narrow = camera and camera.ViewportSize.X < 720
		if narrow then
			button.AnchorPoint = Vector2.new(0, 0)
			button.Position = UDim2.fromOffset(
				8,
				if self.AscensionCount > 0 then 332 else 286
			)
		else
			button.AnchorPoint = Vector2.new(0, 1)
			button.Position = UDim2.new(
				0,
				if self.AscensionCount > 0 then 390 else 210,
				1,
				-12
			)
		end
	end

	local function watchCamera()
		if viewportConnection then
			viewportConnection:Disconnect()
		end
		local camera = Workspace.CurrentCamera
		if camera then
			viewportConnection =
				camera:GetPropertyChangedSignal("ViewportSize"):Connect(positionButton)
		end
		positionButton()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()

	button.Activated:Connect(function()
		local opening = not window.Visible
		if opening and self.OnOpen then
			self.OnOpen()
		end
		window.Visible = opening
	end)
	close.Activated:Connect(function()
		window.Visible = false
	end)

	self.Button = button
	self.Window = window
	self.DayLabel = dayLabel
	self.PositionButton = positionButton
	return self
end

function QuestController:Close()
	self.Window.Visible = false
end

function QuestController:Update(snapshot)
	self.AscensionCount = if type(snapshot.AscensionCount) == "number"
		then snapshot.AscensionCount
		else 0
	self.PositionButton()

	local dailyQuests = if type(snapshot.DailyQuests) == "table"
		then snapshot.DailyQuests
		else {}
	local readyCount = 0
	for slot = 1, QuestConfig.DailyQuestCount do
		local item = dailyQuests[slot]
		local card = self.DailyCards[slot]
		if item then
			updateCard(card, item)
			card.Frame.Visible = true
			if item.IsComplete and not item.Claimed then
				readyCount += 1
			end
		else
			card.Frame.Visible = false
		end
	end

	local goalsById = {}
	local goalStates = if type(snapshot.Goals) == "table" then snapshot.Goals else {}
	for _, goalState in goalStates do
		goalsById[goalState.Id] = goalState
		if goalState.IsComplete and not goalState.Claimed then
			readyCount += 1
		end
	end
	for _, goal in QuestConfig.GetGoals() do
		local item = goalsById[goal.Id]
		local card = self.GoalCards[goal.Id]
		if item then
			updateCard(card, item)
		end
	end

	self.Button.Text = if readyCount > 0
		then string.format("QUESTS · %d READY", readyCount)
		else "QUESTS"
	self.DayLabel.Text = string.format(
		"DAILY RESET · UTC DAY %d",
		snapshot.DailyQuestDay or 0
	)
end

return QuestController
