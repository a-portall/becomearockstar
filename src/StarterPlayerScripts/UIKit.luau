-- Location: Starter Player > StarterPlayerScripts > UIKit (ModuleScript)
-- The game's UI style, built in code: chunky white text with a thick dark outline and a
-- drop shadow (so it looks 3D), bright gradient panels with a light rim, glass shine and studs.
-- Text is always white. Passing TextColor3 to a label colors its outline instead.

local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("GameConfig"))

local UIKit = {}

-- UI sounds --------------------------------------------------------------------------
local soundCache = {}
local HOVER_GAP = 0.06 -- don't machine-gun hover ticks when sweeping across a row of buttons
local lastHover = 0

-- Plays a named sound from GameConfig.UISounds (click, hover, open, close, swoosh, tick, slam...).
function UIKit.playSound(name: string)
	local info = GameConfig.UISounds and GameConfig.UISounds[name]
	if not info or not info.id or info.id <= 0 then
		return
	end
	local sound = soundCache[name]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = "UI_" .. name
		sound.SoundId = "rbxassetid://" .. info.id
		sound.Volume = info.volume or 0.5
		sound.Parent = SoundService
		soundCache[name] = sound
	end
	SoundService:PlayLocalSound(sound)
end

-- Click on press, soft tick on mouse hover. Every UIKit.button gets this; call it for custom buttons.
function UIKit.addSounds(button: GuiButton)
	button.Activated:Connect(function()
		UIKit.playSound("click")
	end)
	button.MouseEnter:Connect(function()
		if UserInputService.MouseEnabled and os.clock() - lastHover > HOVER_GAP then
			lastHover = os.clock()
			UIKit.playSound("hover")
		end
	end)
end

UIKit.FONT = Enum.Font.FredokaOne
UIKit.INK = Color3.fromRGB(28, 18, 56) -- outline + shadow color
UIKit.WHITE = Color3.new(1, 1, 1)

local STROKE_RATIO = 0.085 -- outline thickness as a share of the text box height
local SHADOW_RATIO = 0.075
local MIN_STROKE, MAX_STROKE = 1.5, 6
local MIN_SHADOW, MAX_SHADOW = 2, 7
local STUD_SIZE = 10
local PRESS_SCALE = 0.92

function UIKit.create(className: string, props, children)
	local instance = Instance.new(className)
	for key, value in pairs(props or {}) do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = instance
	end
	if props and props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end
local create = UIKit.create

local function merge(defaults, overrides)
	local result = table.clone(defaults)
	for key, value in pairs(overrides or {}) do
		result[key] = value
	end
	return result
end

function UIKit.lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

function UIKit.darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

function UIKit.corner(scale: number?)
	return create("UICorner", { CornerRadius = UDim.new(scale or 0.2, 0) })
end

function UIKit.border(color: Color3, thickness: number?)
	return create("UIStroke", {
		Color = color,
		Thickness = thickness or 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- Shades whatever BackgroundColor3 is: full color at the top, darker at the bottom
-- (the "glossy candy" look). It multiplies, so flashing the background white still works.
local SHADE_BOTTOM = Color3.fromRGB(170, 170, 190)
function UIKit.gradient()
	return create("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), SHADE_BOTTOM),
	})
end

-- Text ------------------------------------------------------------------------------
local function outlineFor(accent: Color3?): Color3
	if not accent or accent == UIKit.WHITE then
		return UIKit.INK
	end
	return UIKit.darken(accent, 0.45)
end

local function textChild(name: string, color: Color3, zIndex: number, strokeColor: Color3)
	return create("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = UIKit.FONT,
		TextScaled = true,
		TextColor3 = color,
		ZIndex = zIndex,
	}, {
		create("UIStroke", { Color = strokeColor, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Round }),
		create("UITextSizeConstraint", { MaxTextSize = 96 }),
	})
end

local SYNCED = { "Text", "TextXAlignment", "TextYAlignment", "RichText", "Font" }

-- A 3D white label. Returns the outer TextLabel: set .Text / .TextColor3 / .Visible on it as usual.
function UIKit.label(props)
	local accent = props.TextColor3
	local cleaned = table.clone(props)
	cleaned.TextColor3 = nil
	local outer = create("TextLabel", merge({
		BackgroundTransparency = 1,
		Font = UIKit.FONT,
		TextScaled = true,
		Text = "",
		TextTransparency = 1,
	}, cleaned))
	local z = outer.ZIndex
	local shadow = textChild("Shadow", UIKit.INK, z, UIKit.INK)
	local face = textChild("Face", UIKit.WHITE, z + 1, outlineFor(accent))
	create("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(226, 232, 255)),
		Parent = face,
	})
	shadow.Parent = outer
	face.Parent = outer

	local function sync()
		for _, property in ipairs(SYNCED) do
			shadow[property] = outer[property]
			face[property] = outer[property]
		end
	end
	local function resize()
		local height = outer.AbsoluteSize.Y
		local stroke = math.clamp(height * STROKE_RATIO, MIN_STROKE, MAX_STROKE)
		shadow.UIStroke.Thickness = stroke
		face.UIStroke.Thickness = stroke
		shadow.Position = UDim2.fromOffset(0, math.clamp(height * SHADOW_RATIO, MIN_SHADOW, MAX_SHADOW))
	end
	sync()
	resize()
	outer.Changed:Connect(function(property: string)
		if table.find(SYNCED, property) then
			sync()
		elseif property == "TextColor3" then
			face.UIStroke.Color = outlineFor(outer.TextColor3)
		elseif property == "AbsoluteSize" then
			resize()
		elseif property == "TextTransparency" and outer.TextTransparency ~= 1 then
			outer.TextTransparency = 1 -- the outer label only carries the text; the children draw it
		end
	end)
	if accent then
		outer.TextColor3 = accent
		face.UIStroke.Color = outlineFor(accent)
	end
	return outer
end

-- Fade a 3D label in or out (0 = solid, 1 = gone).
function UIKit.fade(label: TextLabel, transparency: number, seconds: number)
	local info = TweenInfo.new(seconds)
	for _, child in ipairs(label:GetChildren()) do
		if child:IsA("TextLabel") then
			TweenService:Create(child, info, { TextTransparency = transparency }):Play()
			TweenService:Create(child.UIStroke, info, { Transparency = transparency }):Play()
		end
	end
end

function UIKit.setOpaque(label: TextLabel)
	for _, child in ipairs(label:GetChildren()) do
		if child:IsA("TextLabel") then
			child.TextTransparency = 0
			child.UIStroke.Transparency = 0
		end
	end
end

-- Panels -----------------------------------------------------------------------------
local function addStuds(frame: GuiObject, z: number)
	for _, corner in ipairs({ Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) }) do
		create("Frame", {
			Name = "Stud",
			AnchorPoint = corner,
			Position = UDim2.new(corner.X, corner.X == 0 and 7 or -7, corner.Y, corner.Y == 0 and 7 or -7),
			Size = UDim2.fromOffset(STUD_SIZE, STUD_SIZE),
			BackgroundColor3 = UIKit.WHITE,
			BackgroundTransparency = 0.15,
			ZIndex = z + 1,
			Parent = frame,
		}, { UIKit.corner(1), UIKit.border(UIKit.INK, 1.5) })
	end
end

-- A glossy colored panel. withStuds adds the little rivets in the corners.
function UIKit.panel(props, color: Color3, withStuds: boolean?)
	local frame = create("Frame", merge({ BackgroundColor3 = color, BorderSizePixel = 0 }, props), {
		UIKit.corner(0.08),
		UIKit.gradient(),
	})
	local z = frame.ZIndex
	create("UIStroke", {
		Color = UIKit.lighten(color, 0.6),
		Thickness = 4,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = frame,
	})
	create("Frame", {
		Name = "Shine",
		BackgroundColor3 = UIKit.WHITE,
		BackgroundTransparency = 0.86,
		Position = UDim2.fromScale(0.02, 0.02),
		Size = UDim2.fromScale(0.96, 0.4),
		ZIndex = z,
		Parent = frame,
	}, { UIKit.corner(0.2) })
	if withStuds then
		addStuds(frame, z)
	end
	return frame
end

-- Buttons ----------------------------------------------------------------------------
-- isSilent = no click/hover sound (drum pads make their own sound).
function UIKit.button(props, color: Color3, isSilent: boolean?)
	local text = props.Text or ""
	local cleaned = table.clone(props)
	cleaned.Text = ""
	local button = create("TextButton", merge({
		BackgroundColor3 = color,
		AutoButtonColor = false,
		BorderSizePixel = 0,
	}, cleaned), {
		UIKit.corner(0.28),
		UIKit.gradient(),
		UIKit.border(UIKit.INK, 3),
	})
	create("Frame", {
		Name = "Shine",
		BackgroundColor3 = UIKit.WHITE,
		BackgroundTransparency = 0.78,
		Position = UDim2.fromScale(0.06, 0.08),
		Size = UDim2.fromScale(0.88, 0.36),
		ZIndex = button.ZIndex,
		Parent = button,
	}, { UIKit.corner(0.5) })
	UIKit.label({
		Name = "Label",
		Text = text,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.fromScale(0.88, 0.7),
		ZIndex = button.ZIndex + 1,
		Parent = button,
	})
	button.Activated:Connect(function()
		UIKit.pop(button, PRESS_SCALE)
	end)
	if not isSilent then
		UIKit.addSounds(button)
	end
	return button
end

function UIKit.setButtonText(button: GuiButton, text: string)
	local label = button:FindFirstChild("Label")
	if label then
		label.Text = text
	end
end

-- A square icon button with a caption underneath (the left-side menu buttons).
function UIKit.iconButton(props, color: Color3, icon: string, caption: string)
	local button = UIKit.button(merge(props, { Text = "" }), color)
	button.Label.Text = icon
	button.Label.Position = UDim2.fromScale(0.5, 0.4)
	button.Label.Size = UDim2.fromScale(0.7, 0.58)
	UIKit.label({
		Name = "Caption",
		Text = caption,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.97),
		Size = UDim2.fromScale(1.05, 0.28),
		ZIndex = button.ZIndex + 2,
		Parent = button,
	})
	return button
end

-- Top bar ------------------------------------------------------------------------------
-- Puts a GuiObject in Roblox's top bar row, just right of Roblox's own buttons (menu, chat...).
-- GuiService.TopbarInset is the free area Roblox leaves us; the ScreenGui must ignore the inset.
-- xOffset = pixels further right (to line several items up).
function UIKit.placeInTopbar(guiObject: GuiObject, xOffset: number)
	local GuiService = game:GetService("GuiService")
	local function place()
		local inset = GuiService.TopbarInset
		local height = inset.Height > 0 and inset.Height or 58
		guiObject.AnchorPoint = Vector2.new(0, 0.5)
		guiObject.Position = UDim2.fromOffset(inset.Min.X + 6 + xOffset, inset.Min.Y + height / 2)
	end
	place()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(place)
end

-- Centres a GuiObject horizontally on screen, vertically in the top bar row.
function UIKit.centerInTopbar(guiObject: GuiObject)
	local GuiService = game:GetService("GuiService")
	local function place()
		local inset = GuiService.TopbarInset
		local height = inset.Height > 0 and inset.Height or 58
		guiObject.AnchorPoint = Vector2.new(0.5, 0.5)
		guiObject.Position = UDim2.new(0.5, 0, 0, inset.Min.Y + height / 2)
	end
	place()
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(place)
end

-- Motion -----------------------------------------------------------------------------
-- Quick "pop" scale bounce, the core of the juicy UI feel.
function UIKit.pop(guiObject: GuiObject, fromScale: number?)
	local scale = guiObject:FindFirstChildOfClass("UIScale") or create("UIScale", { Parent = guiObject })
	scale.Scale = fromScale or 1.35
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function UIKit.formatNumber(value: number): string
	local text = tostring(math.floor(value))
	local formatted, replaced = text, 0
	repeat
		formatted, replaced = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
	until replaced == 0
	return formatted
end

return UIKit
