-- Location: StarterPlayer > StarterPlayerScripts > StageBar (ModuleScript)
-- Two buttons at a venue (top right, under Roblox's top bar), shown when no song is running:
--   🚶 EXPLORE  stand up from the kit and walk around the venue (turns into 🪑 SIT while exploring)
--   🏠 LOBBY    leave the venue and go back to the stadium lobby

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local StageBar = {}
StageBar.__index = StageBar

local EXPLORE_COLOR = Color3.fromRGB(30, 200, 100)
local SIT_COLOR = Color3.fromRGB(255, 176, 0)
local LOBBY_COLOR = Color3.fromRGB(255, 120, 30)
local BUTTON_SIZE = UDim2.fromOffset(150, 50)

-- callbacks = { onExplore = fn, onSit = fn, onLobby = fn }
function StageBar.new(playerGui: PlayerGui, callbacks)
	local self = setmetatable({ isExploring = false }, StageBar)
	self.gui = UIKit.create("ScreenGui", { Name = "StageBar", ResetOnSpawn = false, Enabled = false, DisplayOrder = 6, Parent = playerGui })
	local column = UIKit.create("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 10),
		Size = UDim2.fromOffset(150, 112),
		Parent = self.gui,
	}, {
		UIKit.create("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	self.exploreButton = UIKit.button({ Text = "🚶 EXPLORE", Size = BUTTON_SIZE, LayoutOrder = 1, Parent = column }, EXPLORE_COLOR)
	self.lobbyButton = UIKit.button({ Text = "🏠 LOBBY", Size = BUTTON_SIZE, LayoutOrder = 2, Parent = column }, LOBBY_COLOR)
	self.exploreButton.Activated:Connect(function()
		if self.isExploring then
			callbacks.onSit()
		else
			callbacks.onExplore()
		end
	end)
	self.lobbyButton.Activated:Connect(callbacks.onLobby)
	return self
end

function StageBar:setVisible(isVisible: boolean)
	self.gui.Enabled = isVisible
end

function StageBar:setExploring(isExploring: boolean)
	self.isExploring = isExploring
	UIKit.setButtonText(self.exploreButton, isExploring and "🪑 SIT DOWN" or "🚶 EXPLORE")
	self.exploreButton.BackgroundColor3 = isExploring and SIT_COLOR or EXPLORE_COLOR
end

return StageBar
