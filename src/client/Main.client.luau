local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConstants = require(ReplicatedStorage:WaitForChild("GameConstants"))
local AscensionController = require(script.Parent:WaitForChild("AscensionController"))
local CollectionController = require(script.Parent:WaitForChild("CollectionController"))
local QuestController = require(script.Parent:WaitForChild("QuestController"))
local UIController = require(script.Parent:WaitForChild("UIController"))
local FeedbackController = require(script.Parent:WaitForChild("FeedbackController"))

local remotes = ReplicatedStorage:WaitForChild(GameConstants.RemotesFolderName)
local getState = remotes:WaitForChild("GetState") :: RemoteFunction
local purchaseUpgrade = remotes:WaitForChild("PurchaseUpgrade") :: RemoteEvent
local ascend = remotes:WaitForChild("Ascend") :: RemoteEvent
local buyPermanentUpgrade = remotes:WaitForChild("BuyPermanentUpgrade") :: RemoteEvent
local claimDailyQuest = remotes:WaitForChild("ClaimDailyQuest") :: RemoteEvent
local claimGoal = remotes:WaitForChild("ClaimGoal") :: RemoteEvent
local stateUpdate = remotes:WaitForChild("StateUpdate") :: RemoteEvent
local feedbackRemote = remotes:WaitForChild("Feedback") :: RemoteEvent

local ui = UIController.new()
local feedback = FeedbackController.new(ui.ScreenGui, ui)
local collection = CollectionController.new(ui.ScreenGui)
local ascension = AscensionController.new(
	ui.ScreenGui,
	function()
		ascend:FireServer()
	end,
	function(upgradeId)
		buyPermanentUpgrade:FireServer(upgradeId)
	end
)
local quests = QuestController.new(
	ui.ScreenGui,
	function(slot)
		claimDailyQuest:FireServer(slot)
	end,
	function(goalId)
		claimGoal:FireServer(goalId)
	end,
	function()
		collection.Window.Visible = false
		ascension.AscensionWindow.Visible = false
		ascension.CosmicWindow.Visible = false
	end
)

local purchaseDebounce = false

ui:SetPurchaseHandler(function()
	if purchaseDebounce then
		return
	end

	purchaseDebounce = true
	purchaseUpgrade:FireServer()

	task.delay(0.3, function()
		purchaseDebounce = false
	end)
end)

ui:SetAscendHandler(function()
	quests:Close()
	collection.Window.Visible = false
	ascension:OpenAscension()
end)

collection.Button.Activated:Connect(function()
	if collection.Window.Visible then
		quests:Close()
		ascension.AscensionWindow.Visible = false
		ascension.CosmicWindow.Visible = false
	end
end)

ascension.CosmicButton.Activated:Connect(function()
	quests:Close()
	collection.Window.Visible = false
end)

stateUpdate.OnClientEvent:Connect(function(snapshot)
	if type(snapshot) == "table" then
		ui:Update(snapshot)
		collection:Update(snapshot)
		ascension:Update(snapshot)
		quests:Update(snapshot)
	end
end)

feedbackRemote.OnClientEvent:Connect(function(payload)
	feedback:Show(payload)
end)

task.spawn(function()
	for _ = 1, 12 do
		local success, snapshot = pcall(function()
			return getState:InvokeServer()
		end)

		if success and type(snapshot) == "table" then
			ui:Update(snapshot)
			collection:Update(snapshot)
			ascension:Update(snapshot)
			quests:Update(snapshot)
			return
		end

		task.wait(0.25)
	end

	feedback:Show({
		Kind = "Notice",
		Message = "Waiting for server state...",
	})
end)
