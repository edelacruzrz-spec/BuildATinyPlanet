local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CreatureConfig = require(ReplicatedStorage:WaitForChild("CreatureConfig"))

local FeedbackController = {}
FeedbackController.__index = FeedbackController

local function addTextConstraint(parent: TextLabel, minimum: number, maximum: number)
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minimum
	constraint.MaxTextSize = maximum
	constraint.Parent = parent
end

function FeedbackController.new(screenGui: ScreenGui, uiController)
	local self = setmetatable({}, FeedbackController)
	self.ScreenGui = screenGui
	self.UIController = uiController

	local layer = Instance.new("Frame")
	layer.Name = "FeedbackLayer"
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = 20
	layer.Parent = screenGui
	self.Layer = layer

	return self
end

function FeedbackController:ShowEnergy(amount: number)
	self.UIController:PulseEnergy()

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(1, 0.5)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.Position = UDim2.new(1, -8, 0, 38 + math.random(-2, 2))
	label.Size = UDim2.fromOffset(100, 25)
	label.Text = string.format("+%d ENERGY", amount)
	label.TextColor3 = Color3.fromRGB(91, 255, 224)
	label.TextScaled = true
	label.TextStrokeColor3 = Color3.fromRGB(5, 15, 27)
	label.TextStrokeTransparency = 0.4
	label.ZIndex = 21
	label.Parent = self.UIController.EnergyPanel
	addTextConstraint(label, 11, 15)

	local tween = TweenService:Create(
		label,
		TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Position = label.Position - UDim2.fromOffset(0, 10),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}
	)
	tween:Play()
	tween.Completed:Once(function()
		label:Destroy()
	end)
end

function FeedbackController:ShowUpgrade(name: string, biomeUnlocked: string?)
	local isBiomeUnlock = biomeUnlocked ~= nil
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0, 0)
	card.BackgroundColor3 = Color3.fromRGB(18, 28, 46)
	card.BackgroundTransparency = 0.08
	card.BorderSizePixel = 0
	card.Position = UDim2.new(0, 0, 1, 7)
	card.Size = UDim2.new(1, 0, 0, if isBiomeUnlock then 72 else 56)
	card.ZIndex = 22
	card.Parent = self.UIController.UpgradePanel

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 222, 111)
	stroke.Thickness = 2
	stroke.Parent = card

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.Position = UDim2.fromOffset(10, 7)
	label.Size = UDim2.new(1, -20, 1, -14)
	label.Text = if biomeUnlocked
		then string.format("UNLOCKED · %s\nNEW BIOME · %s", string.upper(name), biomeUnlocked)
		else string.format("UNLOCKED · %s", string.upper(name))
	label.TextColor3 = Color3.fromRGB(255, 230, 139)
	label.TextScaled = true
	label.TextWrapped = true
	label.ZIndex = 23
	label.Parent = card
	addTextConstraint(label, 11, 16)

	local scale = Instance.new("UIScale")
	scale.Scale = 0.75
	scale.Parent = card

	TweenService:Create(
		scale,
		TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()

	task.delay(if isBiomeUnlock then 1.35 else 0.8, function()
		local fadeInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local fade = TweenService:Create(
			card,
			fadeInfo,
			{
				BackgroundTransparency = 1,
				Position = card.Position - UDim2.fromOffset(0, 8),
			}
		)
		TweenService:Create(label, fadeInfo, { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, fadeInfo, { Transparency = 1 }):Play()
		fade:Play()
		fade.Completed:Once(function()
			card:Destroy()
		end)
	end)
end

function FeedbackController:ShowNotice(message: string)
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0, 0)
	label.BackgroundColor3 = Color3.fromRGB(28, 37, 54)
	label.BackgroundTransparency = 0.12
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Position = UDim2.new(0, 0, 1, 7)
	label.Size = UDim2.new(1, 0, 0, 34)
	label.Text = message
	label.TextColor3 = Color3.fromRGB(255, 209, 111)
	label.TextScaled = true
	label.ZIndex = 22
	label.Parent = self.UIController.UpgradePanel
	addTextConstraint(label, 10, 13)

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label

	task.delay(0.6, function()
		local tween = TweenService:Create(label, TweenInfo.new(0.22), {
			BackgroundTransparency = 1,
			TextTransparency = 1,
		})
		tween:Play()
		tween.Completed:Once(function()
			label:Destroy()
		end)
	end)
end

function FeedbackController:ShowQuestNotice(message: string)
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.BackgroundColor3 = Color3.fromRGB(24, 35, 54)
	label.BackgroundTransparency = 0.05
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBlack
	label.Position = UDim2.new(0.5, 0, 0, 12)
	label.Size = UDim2.new(0.58, 0, 0, 42)
	label.Text = message
	label.TextColor3 = Color3.fromRGB(255, 210, 111)
	label.TextScaled = true
	label.ZIndex = 72
	label.Parent = self.ScreenGui
	addTextConstraint(label, 10, 14)

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(220, 42)
	sizeConstraint.MaxSize = Vector2.new(400, 42)
	sizeConstraint.Parent = label

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 196, 91)
	stroke.Transparency = 0.35
	stroke.Parent = label

	task.delay(0.9, function()
		local tween = TweenService:Create(label, TweenInfo.new(0.22), {
			BackgroundTransparency = 1,
			Position = label.Position - UDim2.fromOffset(0, 7),
			TextTransparency = 1,
		})
		TweenService:Create(stroke, TweenInfo.new(0.22), {
			Transparency = 1,
		}):Play()
		tween:Play()
		tween.Completed:Once(function()
			label:Destroy()
		end)
	end)
end

function FeedbackController:ShowCreature(name: string, rarity: string, biome: string, isNew: boolean)
	if not isNew then
		self:ShowNotice(string.format("Already discovered · %s", name))
		return
	end

	local rarityRank = CreatureConfig.GetRarityRank(rarity)
	local rarityColor = CreatureConfig.GetRarityColor(rarity)
	local card = Instance.new("Frame")
	card.Name = "CreatureDiscovery"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.BackgroundColor3 = Color3.fromRGB(16, 26, 43)
	card.BackgroundTransparency = 0.04
	card.BorderSizePixel = 0
	card.Position = UDim2.new(0.5, 0, 0, 12)
	card.Size = UDim2.new(0.42, 0, 0, if rarityRank >= 4 then 84 else 72)
	card.ZIndex = 32
	card.Parent = self.ScreenGui

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(250, if rarityRank >= 4 then 84 else 72)
	sizeConstraint.MaxSize = Vector2.new(390, if rarityRank >= 4 then 84 else 72)
	sizeConstraint.Parent = card

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = rarityColor
	stroke.Thickness = 1.5 + rarityRank * 0.35
	stroke.Transparency = 0.08
	stroke.Parent = card

	local heading = Instance.new("TextLabel")
	heading.BackgroundTransparency = 1
	heading.Font = Enum.Font.GothamBold
	heading.Position = UDim2.fromOffset(10, 6)
	heading.Size = UDim2.new(1, -20, 0, 16)
	heading.Text = "NEW CREATURE DISCOVERED"
	heading.TextColor3 = Color3.fromRGB(196, 207, 224)
	heading.TextScaled = true
	heading.ZIndex = 33
	heading.Parent = card
	addTextConstraint(heading, 9, 11)

	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBlack
	nameLabel.Position = UDim2.fromOffset(10, 23)
	nameLabel.Size = UDim2.new(1, -20, 0, 27)
	nameLabel.Text = name
	nameLabel.TextColor3 = Color3.fromRGB(245, 249, 255)
	nameLabel.TextScaled = true
	nameLabel.ZIndex = 33
	nameLabel.Parent = card
	addTextConstraint(nameLabel, 14, 20)

	local details = Instance.new("TextLabel")
	details.BackgroundTransparency = 1
	details.Font = Enum.Font.GothamBold
	details.Position = UDim2.new(0, 10, 1, -22)
	details.Size = UDim2.new(1, -20, 0, 16)
	details.Text = string.format("%s · %s", rarity:upper(), biome:upper())
	details.TextColor3 = rarityColor
	details.TextScaled = true
	details.ZIndex = 33
	details.Parent = card
	addTextConstraint(details, 9, 12)

	local scale = Instance.new("UIScale")
	scale.Scale = if rarityRank >= 4 then 0.72 else 0.84
	scale.Parent = card

	TweenService:Create(
		scale,
		TweenInfo.new(
			if rarityRank >= 3 then 0.42 else 0.3,
			Enum.EasingStyle.Back,
			Enum.EasingDirection.Out
		),
		{ Scale = 1 }
	):Play()

	local displayDuration = 0.85 + rarityRank * 0.25
	task.delay(displayDuration, function()
		local fadeInfo = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local fade = TweenService:Create(card, fadeInfo, {
			BackgroundTransparency = 1,
			Position = card.Position - UDim2.fromOffset(0, 8),
		})
		TweenService:Create(heading, fadeInfo, { TextTransparency = 1 }):Play()
		TweenService:Create(nameLabel, fadeInfo, { TextTransparency = 1 }):Play()
		TweenService:Create(details, fadeInfo, { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, fadeInfo, { Transparency = 1 }):Play()
		fade:Play()
		fade.Completed:Once(function()
			card:Destroy()
		end)
	end)
end

function FeedbackController:Show(payload)
	if type(payload) ~= "table" then
		return
	end

	if payload.Kind == "Energy" and type(payload.Amount) == "number" then
		self:ShowEnergy(payload.Amount)
	elseif payload.Kind == "Upgrade" and type(payload.Name) == "string" then
		local biomeUnlocked = if type(payload.BiomeUnlocked) == "string" then payload.BiomeUnlocked else nil
		self:ShowUpgrade(payload.Name, biomeUnlocked)
	elseif
		payload.Kind == "Creature"
		and type(payload.Name) == "string"
		and type(payload.Rarity) == "string"
		and type(payload.Biome) == "string"
	then
		self:ShowCreature(payload.Name, payload.Rarity, payload.Biome, payload.IsNew == true)
	elseif payload.Kind == "Notice" and type(payload.Message) == "string" then
		self:ShowNotice(payload.Message)
	elseif payload.Kind == "Ascension" and type(payload.Reward) == "number" then
		self:ShowNotice(string.format("ASCENDED · +%d STARDUST", payload.Reward))
	elseif
		payload.Kind == "PermanentUpgrade"
		and type(payload.Name) == "string"
		and type(payload.Level) == "number"
	then
		self:ShowNotice(string.format("%s · LEVEL %d", payload.Name:upper(), payload.Level))
	elseif payload.Kind == "QuestComplete" then
		self:ShowQuestNotice("QUEST COMPLETE · READY TO CLAIM")
	elseif payload.Kind == "GoalComplete" then
		self:ShowQuestNotice("GOAL COMPLETE · READY TO CLAIM")
	elseif
		payload.Kind == "QuestClaimed"
		and type(payload.RewardType) == "string"
		and type(payload.Amount) == "number"
	then
		local rewardName = if payload.RewardType == "Stardust"
			then "STARDUST"
			else "ENERGY"
		self:ShowQuestNotice(
			string.format("CLAIMED · +%d %s", payload.Amount, rewardName)
		)
	end
end

return FeedbackController
