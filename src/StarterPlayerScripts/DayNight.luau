-- Location: StarterPlayer > StarterPlayerScripts > DayNight (ModuleScript)
-- A ☀️/🌙 slider at the top of the screen. Lighting set from a LocalScript only changes
-- YOUR screen, so every player picks their own sky. Day = bright blue sky + clouds;
-- night = dark sky lit by the stadium lights, lamps and stage rigs.

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local TOGGLE_WIDTH, TOGGLE_HEIGHT = 66, 34 -- matches Roblox's own top-bar buttons
local DayNight = {}
DayNight.__index = DayNight

local FADE = TweenInfo.new(1.2, Enum.EasingStyle.Sine)
local PRESETS = {
	day = {
		lighting = { ClockTime = 14, Brightness = 2.6, Ambient = Color3.fromRGB(110, 110, 125), OutdoorAmbient = Color3.fromRGB(150, 150, 165), ExposureCompensation = 0.1 },
		atmosphere = { Density = 0.28, Haze = 1, Color = Color3.fromRGB(200, 220, 255), Glare = 0.2 },
		clouds = { Cover = 0.62, Density = 0.6, Color = Color3.fromRGB(255, 255, 255) },
	},
	night = {
		lighting = { ClockTime = 0.3, Brightness = 1.2, Ambient = Color3.fromRGB(55, 50, 85), OutdoorAmbient = Color3.fromRGB(70, 70, 110), ExposureCompensation = 0.25 },
		atmosphere = { Density = 0.33, Haze = 1.8, Color = Color3.fromRGB(70, 60, 120), Glare = 0 },
		clouds = { Cover = 0.4, Density = 0.4, Color = Color3.fromRGB(70, 70, 110) },
	},
}
local KNOB_X = { day = 0.04, night = 0.54 }
local TRACK_COLOR = { day = Color3.fromRGB(70, 170, 255), night = Color3.fromRGB(60, 40, 140) }

local function ensure(className: string, parent: Instance): Instance
	local existing = parent:FindFirstChildOfClass(className)
	if existing then
		return existing
	end
	local created = Instance.new(className)
	created.Parent = parent
	return created
end

function DayNight.new(playerGui: PlayerGui)
	local self = setmetatable({ mode = "day" }, DayNight)
	self.atmosphere = ensure("Atmosphere", Lighting)
	self.clouds = ensure("Clouds", workspace.Terrain)
	-- Compact sun/moon slider in Roblox's top bar, right beside the chat button.
	self.gui = UIKit.create("ScreenGui", { Name = "DayNight", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 5, Parent = playerGui })
	self.track = UIKit.button({ Text = "", Size = UDim2.fromOffset(TOGGLE_WIDTH, TOGGLE_HEIGHT), Parent = self.gui }, TRACK_COLOR.day)
	UIKit.placeInTopbar(self.track, 0)
	for index, icon in ipairs({ "☀️", "🌙" }) do
		UIKit.label({ Text = icon, Position = UDim2.fromScale(index == 1 and 0.06 or 0.56, 0.12), Size = UDim2.fromScale(0.38, 0.76), ZIndex = self.track.ZIndex + 1, Parent = self.track })
	end
	self.knob = UIKit.create("Frame", {
		Name = "Knob",
		Position = UDim2.fromScale(KNOB_X.day, 0.1),
		Size = UDim2.fromScale(0.42, 0.8),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.25,
		ZIndex = self.track.ZIndex + 3,
		Parent = self.track,
	}, { UIKit.corner(1), UIKit.border(UIKit.INK, 2) })
	self.track.Activated:Connect(function()
		self:set(self.mode == "day" and "night" or "day", false)
	end)
	self:set("day", true)
	return self
end

function DayNight:set(mode: string, instant: boolean)
	local preset = PRESETS[mode]
	if not preset then
		return
	end
	self.mode = mode
	local function apply(target: Instance, goals)
		if instant then
			for key, value in pairs(goals) do
				target[key] = value
			end
		else
			TweenService:Create(target, FADE, goals):Play()
		end
	end
	apply(Lighting, preset.lighting)
	apply(self.atmosphere, preset.atmosphere)
	apply(self.clouds, preset.clouds)
	TweenService:Create(self.knob, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Position = UDim2.fromScale(KNOB_X[mode], 0.1) }):Play()
	self.track.BackgroundColor3 = TRACK_COLOR[mode]
end

function DayNight:setVisible(isVisible: boolean)
	self.gui.Enabled = isVisible
end

return DayNight
