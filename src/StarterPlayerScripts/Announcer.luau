-- Location: StarterPlayer > StarterPlayerScripts > Announcer (ModuleScript)
-- Your equipped announcer shouts the big moments (song start, combo 10/25/50/100, a dropped combo,
-- a great finish): a big callout on screen + a voice line via Roblox text-to-speech
-- (AudioTextToSpeech → Wire → AudioDeviceOutput). If speech can't load, the callout still shows.
-- Kept to a handful of lines per song: TTS is rate-limited per experience.

local SoundService = game:GetService("SoundService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local Announcer = {}
Announcer.__index = Announcer

local CALLOUT_SECONDS = 1.4
local MIN_GAP_SECONDS = 1.2 -- never talk over itself

-- voice = AudioTextToSpeech VoiceId; pitch/speed shape the character.
local STYLES = {
	hype = {
		voice = "3", pitch = 1.1, speed = 1.15,
		lines = { start = "Let's gooo!", combo10 = "Ten in a row!", combo25 = "You're on fire!", combo50 = "Fifty! Unstoppable!", combo100 = "One hundred! Legendary!", ["break"] = "Shake it off!", win = "What a show!" },
	},
	chant = {
		voice = "11", pitch = 1, speed = 1,
		lines = { start = "Here we go, here we go!", combo10 = "Ten! Ten! Ten!", combo25 = "Encore! Encore!", combo50 = "Fifty! Fifty! Fifty!", combo100 = "Hundred! Hundred! Hundred!", ["break"] = "Ohhh!", win = "One more song!" },
	},
	robot = {
		voice = "9", pitch = 0.9, speed = 0.95,
		lines = { start = "Rhythm protocol initiated.", combo10 = "Combo detected. Ten.", combo25 = "Combo level twenty five.", combo50 = "Warning. Excessive awesomeness.", combo100 = "System overload. One hundred.", ["break"] = "Error. Combo lost.", win = "Performance rating: maximum." },
	},
	legend = {
		voice = "1", pitch = 0.85, speed = 0.95,
		lines = { start = "Welcome to the big stage, kid.", combo10 = "That's how it's done.", combo25 = "Now you're cooking.", combo50 = "They'll remember this one.", combo100 = "Ladies and gentlemen... a legend.", ["break"] = "Even legends miss one.", win = "Take a bow, rockstar." },
	},
}

function Announcer.new(playerGui: PlayerGui)
	local self = setmetatable({ style = STYLES.hype, color = Color3.fromRGB(255, 120, 200), lastSpoke = 0 }, Announcer)
	self.gui = UIKit.create("ScreenGui", { Name = "Announcer", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 22, Parent = playerGui })
	self.callout = UIKit.label({ Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.7, 0.09), Rotation = -4, Visible = false, Parent = self.gui })
	self:_buildVoice()
	return self
end

function Announcer:_buildVoice()
	local ok = pcall(function()
		local speech = Instance.new("AudioTextToSpeech")
		speech.Name = "AnnouncerVoice"
		speech.Volume = 1.6
		speech.Parent = SoundService
		local output = Instance.new("AudioDeviceOutput")
		output.Name = "AnnouncerOut"
		output.Parent = SoundService
		local wire = Instance.new("Wire")
		wire.SourceInstance = speech
		wire.TargetInstance = output
		wire.Parent = speech
		self.speech = speech
	end)
	if not ok then
		self.speech = nil -- older client / not allowed here: callouts only
	end
end

-- item = a GameConfig.Announcers entry.
function Announcer:setStyle(item)
	if item then
		self.style = STYLES[item.id] or STYLES.hype
		self.color = item.color
	end
end

function Announcer:_speak(text: string)
	local speech = self.speech
	if not speech then
		return
	end
	task.spawn(function()
		local ok = pcall(function()
			speech:Stop()
			speech.Text = text
			speech.VoiceId = self.style.voice
			speech.Pitch = self.style.pitch
			speech.Speed = self.style.speed
			speech:LoadAsync()
			speech:Play()
		end)
		if not ok then
			self.speech = nil -- don't keep hammering a failing API this session
		end
	end)
end

-- key = "start" | "combo10" | "combo25" | "combo50" | "combo100" | "break" | "win"
function Announcer:say(key: string)
	local text = self.style.lines[key]
	local now = os.clock()
	if not text or now - self.lastSpoke < MIN_GAP_SECONDS then
		return
	end
	self.lastSpoke = now
	local callout = self.callout
	callout.Text = string.upper(text)
	callout.TextColor3 = self.color
	UIKit.setOpaque(callout)
	callout.Visible = true
	UIKit.pop(callout, 1.4)
	self:_speak(text)
	local token = now
	self.calloutToken = token
	task.delay(CALLOUT_SECONDS, function()
		if self.calloutToken == token then
			UIKit.fade(callout, 1, 0.3)
		end
	end)
end

Announcer.COMBO_LINES = { [10] = "combo10", [25] = "combo25", [50] = "combo50", [100] = "combo100" }

return Announcer
