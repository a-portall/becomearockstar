-- Location: ServerScriptService > Podium (ModuleScript)
-- The winners' podium under the lobby leaderboard: this week's top 3 (by XP earned) stand on
-- gold/silver/bronze steps as their real avatars, frozen mid-move in big rock-star poses.

local Players = game:GetService("Players")

local AvatarCrowd = require(script.Parent:WaitForChild("AvatarCrowd"))

local Podium = {}

local INK = Color3.fromRGB(28, 18, 56)
local STEPS = {
	{ x = 0, height = 3.2, color = Color3.fromRGB(255, 200, 0), label = "1" },
	{ x = -6.5, height = 2.2, color = Color3.fromRGB(200, 210, 230), label = "2" },
	{ x = 6.5, height = 1.4, color = Color3.fromRGB(225, 135, 60), label = "3" },
}
local STEP_SIZE = Vector3.new(6, 0, 5)

-- Joint name -> extra rotation (radians, applied to the joint's C0). +X lifts limbs forward/up,
-- leans the torso back and tilts the head up; -X on knees bends them.
local POSES = {
	sticksUp = { -- arms thrown up in a V, rocker kick
		drop = 0,
		joints = {
			Waist = { 0.22, 0.15, 0 }, Neck = { 0.4, 0, 0 },
			RightShoulder = { 2.7, 0, 0.45 }, LeftShoulder = { 2.7, 0, -0.45 },
			RightElbow = { 0.35, 0, 0 }, LeftElbow = { 0.35, 0, 0 },
			RightHip = { 1.0, 0, 0.1 }, RightKnee = { -1.3, 0, 0 }, LeftHip = { -0.15, 0, -0.1 },
		},
	},
	crossedSticks = { -- sticks crossed overhead, wide stance, head turned with attitude
		drop = 0.3,
		joints = {
			Waist = { 0.05, -0.35, 0 }, Neck = { -0.1, 0.45, 0.1 },
			RightShoulder = { 2.35, 0, -0.6 }, LeftShoulder = { 2.35, 0, 0.6 },
			RightElbow = { 0.7, 0, 0 }, LeftElbow = { 0.7, 0, 0 },
			RightHip = { 0.15, 0, 0.35 }, LeftHip = { -0.1, 0, -0.35 },
			RightKnee = { -0.35, 0, 0 }, LeftKnee = { -0.35, 0, 0 },
		},
	},
	kneeSlide = { -- on the knees, leaning way back, one arm up, one out
		drop = 1.7,
		joints = {
			Waist = { 0.6, 0.2, 0 }, Neck = { 0.55, -0.2, 0 },
			RightShoulder = { 3.0, 0, 0.5 }, LeftShoulder = { 1.4, 0, -1.2 },
			RightElbow = { 0.15, 0, 0 }, LeftElbow = { 0.5, 0, 0 },
			RightHip = { 0.25, 0, 0.15 }, LeftHip = { 0.25, 0, -0.15 },
			RightKnee = { -1.75, 0, 0 }, LeftKnee = { -1.75, 0, 0 },
		},
	},
}
local POSE_ORDER = { "sticksUp", "crossedSticks", "kneeSlide" }

local folder: Model? = nil
local origin: CFrame = CFrame.new()
local shownKey = ""

local function newPart(props): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	for key, value in pairs(props) do
		if key ~= "Parent" then
			part[key] = value
		end
	end
	part.Parent = props.Parent
	return part
end

local function textLabel(parent: Instance, text: string, y: number, height: number, color: Color3?)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.Text = text
	label.Position = UDim2.fromScale(0, y)
	label.Size = UDim2.fromScale(1, height)
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 4
	stroke.Parent = label
	label.Parent = parent
	return label
end

function Podium.build(podiumOrigin: CFrame, parent: Instance)
	origin = podiumOrigin
	local model = Instance.new("Model")
	model.Name = "Podium"
	for _, step in ipairs(STEPS) do
		local block = newPart({ Name = "Step" .. step.label, Size = STEP_SIZE + Vector3.new(0, step.height, 0), CFrame = origin * CFrame.new(step.x, step.height / 2, 0), Color = step.color, Parent = model })
		newPart({ Name = "Trim", Size = Vector3.new(STEP_SIZE.X + 0.2, 0.3, STEP_SIZE.Z + 0.2), CFrame = block.CFrame * CFrame.new(0, step.height / 2, 0), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, Parent = model })
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.LightInfluence = 0
		gui.Parent = block
		textLabel(gui, step.label, 0.05, 0.9)
	end
	model.Parent = parent
	folder = model
end

local function holdStick(hand: BasePart?, model: Model)
	if not hand then
		return
	end
	local stick = Instance.new("Part")
	stick.Name = "Stick"
	stick.Size = Vector3.new(0.22, 2.2, 0.22)
	stick.Color = Color3.fromRGB(255, 214, 0)
	stick.Material = Enum.Material.Neon
	stick.CanCollide = false
	stick.CanQuery = false
	stick.Massless = true
	stick.CFrame = hand.CFrame * CFrame.new(0, -1, 0)
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = stick
	weld.C0 = CFrame.new(0, -1, 0) -- continues the line of the arm past the fist
	weld.Parent = stick
	stick.Parent = model
end

local function strikePose(model: Model, poseName: string)
	local pose = POSES[poseName]
	for _, joint in ipairs(model:GetDescendants()) do
		local angles = joint:IsA("Motor6D") and pose.joints[joint.Name]
		if angles then
			joint.C0 = joint.C0 * CFrame.Angles(angles[1], angles[2], angles[3])
		end
	end
	holdStick(model:FindFirstChild("RightHand"), model)
	holdStick(model:FindFirstChild("LeftHand"), model)
end

local function nameTag(model: Model, entry, rank: number)
	local head = model:FindFirstChild("Head")
	if not head then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromScale(7, 2.6)
	billboard.StudsOffset = Vector3.new(0, 3.4, 0)
	billboard.LightInfluence = 0
	billboard.MaxDistance = 160
	billboard.Parent = head
	textLabel(billboard, "#" .. rank .. " " .. entry.name, 0, 0.55, STEPS[rank].color)
	textLabel(billboard, string.format("LV %d • %d XP this week", entry.level or 1, entry.value), 0.58, 0.4)
end

-- top = up to 3 { userId, name, level, value } (value = XP earned this week).
function Podium.show(top)
	if not folder then
		return
	end
	local key = ""
	for _, entry in ipairs(top) do
		key ..= entry.userId .. ":" .. entry.value .. ","
	end
	if key == shownKey then
		return
	end
	shownKey = key
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") then
			child:Destroy()
		end
	end
	for rank = 1, math.min(3, #top) do
		local entry, step = top[rank], STEPS[rank]
		local ok, description = pcall(Players.GetHumanoidDescriptionFromUserId, Players, entry.userId)
		if ok then
			local feet = origin * CFrame.new(step.x, step.height + 0.3 - POSES[POSE_ORDER[rank]].drop, 0)
			local model = AvatarCrowd.spawn(description, feet, folder, "Winner" .. rank)
			if model then
				strikePose(model, POSE_ORDER[rank])
				nameTag(model, entry, rank)
			end
		else
			warn("[Podium] Couldn't load avatar for " .. entry.name .. ": " .. tostring(description))
		end
	end
end

return Podium
