-- Location: StarterPlayer > StarterPlayerScripts > MissionsPanel (ModuleScript)
-- Draws the 📋 DAILY MISSIONS window body: today's 3 missions with progress bars and CLAIM buttons,
-- the 3/3 bonus, the featured song and the time until the next reset (00:00 UTC).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local Missions = require(ReplicatedStorage:WaitForChild("Missions"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local MissionsPanel = {}

local GREEN = Color3.fromRGB(30, 200, 100)
local GREY = Color3.fromRGB(120, 120, 150)
local GOLD = Color3.fromRGB(255, 176, 0)
local ROW_COLORS = { Color3.fromRGB(30, 140, 255), Color3.fromRGB(150, 70, 255), Color3.fromRGB(255, 90, 160) }
local ROW_HEIGHT = 0.19

local function resetText(): string
	local secondsLeft = 86400 - os.time() % 86400
	return string.format("New missions in %dh %02dm", secondsLeft // 3600, secondsLeft % 3600 // 60)
end

local function missionRow(body: Instance, index: number, entry, onClaim)
	local mission = Missions.get(entry.id)
	if not mission then
		return
	end
	local row = UIKit.panel({ Position = UDim2.fromScale(0.02, 0.13 + (index - 1) * (ROW_HEIGHT + 0.02)), Size = UDim2.fromScale(0.96, ROW_HEIGHT), Parent = body }, ROW_COLORS[index])
	UIKit.label({ Text = mission.text, Position = UDim2.fromScale(0.03, 0.08), Size = UDim2.fromScale(0.62, 0.42), TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
	local bar = UIKit.create("Frame", { Position = UDim2.fromScale(0.03, 0.6), Size = UDim2.fromScale(0.5, 0.24), BackgroundColor3 = Color3.fromRGB(20, 20, 40), Parent = row }, { UIKit.corner(0.5), UIKit.border(UIKit.INK, 2) })
	UIKit.create("Frame", { Size = UDim2.fromScale(math.clamp(entry.progress / mission.goal, 0, 1), 1), BackgroundColor3 = GREEN, Parent = bar }, { UIKit.corner(0.5) })
	UIKit.label({ Text = string.format("%d / %d", entry.progress, mission.goal), Position = UDim2.fromScale(0.55, 0.56), Size = UDim2.fromScale(0.14, 0.32), Parent = row })
	local isDone = Missions.isDone(entry)
	local text = entry.claimed and "CLAIMED ✓" or (isDone and ("CLAIM 🎵 " .. mission.notes) or ("🎵 " .. mission.notes))
	local button = UIKit.button({ Text = text, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(0.97, 0.5), Size = UDim2.fromScale(0.26, 0.62), Parent = row }, (isDone and not entry.claimed) and GREEN or GREY)
	if isDone and not entry.claimed then
		UIKit.pop(button, 1.15)
		button.Activated:Connect(function()
			onClaim(index)
		end)
	end
end

-- data = the player's save; onClaim(which) with which = 1..3 or "bonus".
function MissionsPanel.render(body: Instance, data, onClaim)
	for _, child in ipairs(body:GetChildren()) do
		child:Destroy()
	end
	local state = data and data.missions
	local today = Missions.dayIndex(os.time())
	if not state or state.day ~= today or #state.list == 0 then
		UIKit.label({ Text = "Dealing today's missions...", Size = UDim2.fromScale(1, 0.12), Parent = body })
		return
	end
	local featured = GameConfig.getSong(ReplicatedStorage:GetAttribute("FeaturedSongId") or "")
	UIKit.label({ Text = featured and ("⭐ Featured song: " .. featured.name) or "⭐ Daily missions", Position = UDim2.fromScale(0.02, 0.01), Size = UDim2.fromScale(0.6, 0.09), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD, Parent = body })
	UIKit.label({ Text = resetText(), Position = UDim2.fromScale(0.62, 0.02), Size = UDim2.fromScale(0.36, 0.07), TextXAlignment = Enum.TextXAlignment.Right, Parent = body })
	for index, entry in ipairs(state.list) do
		missionRow(body, index, entry, onClaim)
	end
	local allClaimed = true
	for _, entry in ipairs(state.list) do
		allClaimed = allClaimed and entry.claimed
	end
	local bonusText = state.bonusClaimed and "3/3 BONUS CLAIMED ✓" or string.format("3/3 BONUS: 🎵 %d", Missions.BONUS_NOTES)
	local bonus = UIKit.button({ Text = bonusText, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.97), Size = UDim2.fromScale(0.5, 0.13), Parent = body }, (allClaimed and not state.bonusClaimed) and GOLD or GREY)
	if allClaimed and not state.bonusClaimed then
		UIKit.pop(bonus, 1.2)
		bonus.Activated:Connect(function()
			onClaim("bonus")
		end)
	end
end

return MissionsPanel
