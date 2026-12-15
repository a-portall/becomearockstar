-- Location: StarterPlayer > StarterPlayerScripts > Cinematics (ModuleScript)
-- Movie-style moments: black letterbox bars, smooth camera moves between shots, camera shake,
-- FOV punches and big 3D captions. play() yields until the cutscene ends (or is skipped).

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local Cinematics = {}
Cinematics.__index = Cinematics

local BAR_HEIGHT = 0.15 -- how far each bar's inner edge reaches into the screen
local ASKEW_BAR_HEIGHT = 0.2 -- the anime cut-in bars are chunkier
local BAR_TIME = 0.25 -- bars snap in quickly
local BAR_OUT_TIME = 0.35
local ASKEW_DEGREES = -5 -- anime cut-in: bars tilt
-- Each bar is a huge slab whose INNER edge sits at BAR_HEIGHT; the rest runs off-screen, so even
-- tilted there is never a gap above the top bar or below the bottom one.
local BAR_WIDTH = 2.5
local BAR_SLAB = 1.5 -- slab height as a share of the screen (most of it off-screen)
local BAR_HIDDEN_EDGE = -0.12 -- inner edge position when retracted (just past the screen edge)
local SLIDE_FROM = 1.4 -- askew bars slide in from this far off to the side
-- Dramatic cut-in zoom: slam in, hold, then ease back out.
local ZOOM_FOV = 32
local ZOOM_IN_TIME = 0.22
local ZOOM_OUT_TIME = 0.55
local KEEP_VISIBLE = { Cinematics = true, BeatLane = true } -- ScreenGuis that stay on while the bars are up
local BASE_FOV = 70
local SHAKE_DECAY = 3

local function ease(alpha: number): number
	return alpha * alpha * (3 - 2 * alpha) -- smoothstep
end

function Cinematics.new(playerGui: PlayerGui)
	local self = setmetatable({ active = false, skipToken = 0, shake = 0 }, Cinematics)
	self.gui = UIKit.create("ScreenGui", { Name = "Cinematics", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 20, Parent = playerGui })
	self.playerGui = playerGui
	self.hidden = {}
	-- isTop: anchored on its bottom (inner) edge; the bottom bar on its top edge.
	local function bar(name: string, isTop: boolean)
		return UIKit.create("Frame", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, isTop and 1 or 0),
			Position = UDim2.fromScale(0.5, isTop and BAR_HIDDEN_EDGE or 1 - BAR_HIDDEN_EDGE),
			Size = UDim2.fromScale(BAR_WIDTH, BAR_SLAB),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			Parent = self.gui,
		})
	end
	self.topBar = bar("TopBar", true)
	self.bottomBar = bar("BottomBar", false)
	self.title = UIKit.label({ Name = "Title", Text = "", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.83), Size = UDim2.fromScale(0.8, 0.09), Visible = false, Parent = self.gui })
	self.subtitle = UIKit.label({ Name = "Subtitle", Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.835), Size = UDim2.fromScale(0.75, 0.05), Visible = false, Parent = self.gui })
	self.skip = UIKit.button({ Text = "SKIP ⏭", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 12), Size = UDim2.fromOffset(120, 44), Visible = false, ZIndex = 5, Parent = self.gui }, Color3.fromRGB(90, 90, 120))
	self.skip.Activated:Connect(function()
		self.skipToken += 1
	end)
	return self
end

-- Hides every other ScreenGui while the bars are up (beat lane excepted), restores exactly those after.
function Cinematics:setHudHidden(isHidden: boolean)
	if isHidden then
		for _, gui in ipairs(self.playerGui:GetChildren()) do
			if gui:IsA("ScreenGui") and gui.Enabled and not KEEP_VISIBLE[gui.Name] then
				gui.Enabled = false
				table.insert(self.hidden, gui)
			end
		end
	else
		for _, gui in ipairs(self.hidden) do
			if gui.Parent then
				gui.Enabled = true
			end
		end
		table.clear(self.hidden)
	end
end

-- askew = anime-style tilted bars that slide in from the sides.
function Cinematics:setBars(isOn: boolean, askew: boolean?)
	local info = TweenInfo.new(isOn and BAR_TIME or BAR_OUT_TIME, Enum.EasingStyle.Quad, isOn and Enum.EasingDirection.Out or Enum.EasingDirection.In)
	local height = askew and ASKEW_BAR_HEIGHT or BAR_HEIGHT
	for index, bar in ipairs({ self.topBar, self.bottomBar }) do
		local isTop = index == 1
		local shownEdge = isTop and height or 1 - height
		local hiddenEdge = isTop and BAR_HIDDEN_EDGE or 1 - BAR_HIDDEN_EDGE
		if isOn then
			bar.Rotation = askew and ASKEW_DEGREES or 0
			if askew then -- slide in sideways from opposite sides, already at full depth
				bar.Position = UDim2.fromScale(isTop and 0.5 - SLIDE_FROM or 0.5 + SLIDE_FROM, shownEdge)
			end
		end
		local target = UDim2.fromScale(0.5, isOn and shownEdge or hiddenEdge)
		TweenService:Create(bar, info, { Position = target }):Play()
	end
	self:setHudHidden(isOn)
end

-- Slams the camera FOV in (the "zoomed in" anime cut-in), then eases it back out later.
function Cinematics:zoomIn()
	local camera = workspace.CurrentCamera
	TweenService:Create(camera, TweenInfo.new(ZOOM_IN_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { FieldOfView = ZOOM_FOV }):Play()
end

function Cinematics:zoomOut()
	local camera = workspace.CurrentCamera
	TweenService:Create(camera, TweenInfo.new(ZOOM_OUT_TIME, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = BASE_FOV }):Play()
end

function Cinematics:caption(title: string?, subtitle: string?, color: Color3?)
	self.title.Visible = title ~= nil
	self.subtitle.Visible = subtitle ~= nil
	if title then
		self.title.Text = title
		self.title.TextColor3 = color or Color3.fromRGB(255, 200, 0)
		UIKit.pop(self.title, 1.25)
	end
	if subtitle then
		self.subtitle.Text = subtitle
	end
end

function Cinematics:addShake(amount: number)
	self.shake = math.max(self.shake, amount)
end

-- Applies shake to a camera CFrame (call from any camera loop).
function Cinematics:shaken(cframe: CFrame, deltaTime: number): CFrame
	self.shake = math.max(0, self.shake - deltaTime * SHAKE_DECAY)
	local amount = self.shake
	if amount <= 0 then
		return cframe
	end
	return cframe * CFrame.new((math.random() - 0.5) * amount, (math.random() - 0.5) * amount, 0) * CFrame.Angles(0, 0, (math.random() - 0.5) * amount * 0.05)
end

-- Quick FOV punch-in, e.g. on a crowd level-up.
function Cinematics:punch(fovDrop: number?, seconds: number?)
	local camera = workspace.CurrentCamera
	camera.FieldOfView = BASE_FOV - (fovDrop or 12)
	TweenService:Create(camera, TweenInfo.new(seconds or 0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = BASE_FOV }):Play()
end

-- A short bars + punch + shake flourish that doesn't take the camera (keeps gameplay running).
-- Used for the anime combo cut-ins: askew bars, gameplay keeps running, beat lane stays visible.
function Cinematics:flourish(title: string?, subtitle: string?, seconds: number?)
	self.flourishToken = (self.flourishToken or 0) + 1
	local token = self.flourishToken
	self:setBars(true, true)
	self:zoomIn()
	self:addShake(1.4)
	self:caption(title, subtitle)
	UIKit.playSound("swoosh")
	task.delay(seconds or 1.6, function()
		if self.active or self.flourishToken ~= token then
			return -- a cutscene took over, or a newer cut-in is still running
		end
		self:setBars(false)
		self:zoomOut()
		self:caption(nil, nil)
	end)
end

-- shots = { { from = CFrame, to = CFrame?, time = seconds, title = string?, subtitle = string?, shake = number?, fov = number? } }
-- Yields until done. Returns false if skipped.
function Cinematics:play(shots, canSkip: boolean?)
	local camera = workspace.CurrentCamera
	self.active = true
	local token = self.skipToken
	self.skip.Visible = canSkip ~= false
	self:setBars(true)
	camera.CameraType = Enum.CameraType.Scriptable
	local completed = true
	for _, shot in ipairs(shots) do
		self:caption(shot.title, shot.subtitle, shot.color)
		if shot.shake then
			self:addShake(shot.shake)
		end
		local started = os.clock()
		local finish = shot.to or shot.from
		repeat
			local deltaTime = RunService.RenderStepped:Wait()
			local alpha = math.clamp((os.clock() - started) / shot.time, 0, 1)
			camera.FieldOfView = shot.fov or BASE_FOV
			camera.CFrame = self:shaken(shot.from:Lerp(finish, ease(alpha)), deltaTime)
			if shot.onFrame then
				shot.onFrame(alpha)
			end
		until alpha >= 1 or self.skipToken ~= token
		if self.skipToken ~= token then
			completed = false
			break
		end
	end
	self:caption(nil, nil)
	self.skip.Visible = false
	self:setBars(false)
	camera.FieldOfView = BASE_FOV
	self.active = false
	return completed
end

return Cinematics
