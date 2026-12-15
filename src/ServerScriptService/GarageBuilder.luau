-- Location: ServerScriptService > GarageBuilder (ModuleScript)
-- Builds one Bedroom Garage venue out of parts for a player.
-- Layout (local studs): drummer at z = -8 facing +z, open garage door at z = +15,
-- street + crowd outside at z > 15. Camera sits behind the drummer's right shoulder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local AvatarCrowd = require(script.Parent:WaitForChild("AvatarCrowd"))
local Neighborhood = require(script.Parent:WaitForChild("Neighborhood"))

local GarageBuilder = {}

local Colors = GameConfig.Colors
local HALF_WIDTH = 18
local HALF_DEPTH = 15
local WALL_HEIGHT = 16
local STOOL_SETBACK = 1.2 -- room for the drummer's arms to reach the kit
local DRUMMER_POSITION = Vector3.new(0, 0, -8)
local TIER2_ROWS = 3
local TIER2_PER_ROW = 9
-- Play camera (garage-local). Fans never stand in a cone in front of it, or they block the view.
local CAMERA_EYE = Vector3.new(-8, 11, -15)
local CAMERA_TARGET = Vector3.new(1.5, 2, 0)
local CAMERA_CLEAR_ANGLE = math.rad(28)
local CAMERA_CLEAR_DISTANCE = 32
local FAN_HEAD_HEIGHT = 5

local WALL_COLOR = Color3.fromRGB(150, 120, 105)
local SHIRT_COLORS = { Colors.Gold, Colors.Blue, Colors.Red, Colors.Green, Colors.Purple, Colors.Orange, Colors.White }
local BAND_POSTERS = {
	{ band = "THE RIMSHOTS", line = "WORLD TOUR" },
	{ band = "BASS FACE", line = "LIVE!" },
	{ band = "STICK RIOT", line = "SOLD OUT" },
	{ band = "SNARE WARS", line = "TONIGHT" },
}

local function newPart(props)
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

local function newFolder(name: string, parent: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function pick(list, rng: Random)
	return list[rng:NextInteger(1, #list)]
end

local function addPoster(parent: Instance, cframe: CFrame, face: Enum.NormalId, poster, blowDir: Vector3)
	local part = newPart({
		Name = "Poster",
		Size = Vector3.new(0.2, 5, 3.6),
		CFrame = cframe,
		Color = Colors.Black,
		CanCollide = false,
		Parent = parent,
	})
	part:SetAttribute("BlowDir", blowDir)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = pick(SHIRT_COLORS, Random.new(#poster.band))
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Colors.Black
	label.Text = poster.band .. "\n" .. poster.line
	label.Parent = gui
end

-- True if a fan standing at this garage-local spot would sit in the play camera's view.
local function blocksCamera(localPosition: Vector3): boolean
	local toFan = localPosition + Vector3.new(0, FAN_HEAD_HEIGHT / 2, 0) - CAMERA_EYE
	if toFan.Magnitude > CAMERA_CLEAR_DISTANCE then
		return false
	end
	local view = (CAMERA_TARGET - CAMERA_EYE).Unit
	return math.acos(math.clamp(toFan.Unit:Dot(view), -1, 1)) < CAMERA_CLEAR_ANGLE
end

-- Fan spots get real avatars a moment later (building avatars yields), see fillCrowd.
-- origin = the garage origin, so spots in the camera's view can be skipped.
local function makeFan(spots, parent: Instance, position: Vector3, lookAt: Vector3, origin: Vector3?)
	if origin and blocksCamera(position - origin) then
		return
	end
	table.insert(spots, { parent = parent, feet = CFrame.lookAt(position, Vector3.new(lookAt.X, position.Y, lookAt.Z)) })
end

-- Friends first (closest to the stage), then random catalog outfits.
local function fillCrowd(spots, owner: Player, rng: Random)
	local friends = AvatarCrowd.friendDescriptions(owner)
	for index, spot in ipairs(spots) do
		if not spot.parent.Parent then
			return -- garage was removed (player left)
		end
		local description = friends[index] or AvatarCrowd.randomDescription(rng)
		AvatarCrowd.spawn(description, spot.feet, spot.parent)
	end
end

local function buildStructure(garage: Model, at)
	local folder = newFolder("Structure", garage)
	newPart({ Name = "Floor", Size = Vector3.new(HALF_WIDTH * 2, 0.2, HALF_DEPTH * 2), CFrame = at(0, 0.1, 0), Color = Color3.fromRGB(120, 120, 125), Material = Enum.Material.Concrete, Parent = folder })
	newPart({ Name = "BackWall", Size = Vector3.new(HALF_WIDTH * 2 + 1, WALL_HEIGHT, 1), CFrame = at(0, WALL_HEIGHT / 2, -HALF_DEPTH - 0.5), Color = WALL_COLOR, Material = Enum.Material.Brick, Parent = folder })
end

local function buildBreakaway(garage: Model, at)
	local folder = newFolder("Breakaway", garage)
	local function wall(name: string, size: Vector3, cframe: CFrame, blowDir: Vector3, color: Color3?, material: Enum.Material?)
		local part = newPart({ Name = name, Size = size, CFrame = cframe, Color = color or WALL_COLOR, Material = material or Enum.Material.Brick, Parent = folder })
		part:SetAttribute("BlowDir", blowDir)
		return part
	end
	wall("LeftWall", Vector3.new(1, WALL_HEIGHT, HALF_DEPTH * 2 + 2), at(-HALF_WIDTH - 0.5, WALL_HEIGHT / 2, 0), Vector3.new(-1, 0.5, 0))
	wall("RightWall", Vector3.new(1, WALL_HEIGHT, HALF_DEPTH * 2 + 2), at(HALF_WIDTH + 0.5, WALL_HEIGHT / 2, 0), Vector3.new(1, 0.5, 0))
	wall("Roof", Vector3.new(HALF_WIDTH * 2 + 3, 1, HALF_DEPTH * 2 + 3), at(0, WALL_HEIGHT + 0.5, 0), Vector3.new(0, 1, 0), Color3.fromRGB(90, 70, 60), Enum.Material.Slate)
	wall("Header", Vector3.new(HALF_WIDTH * 2 + 1, 3, 1), at(0, WALL_HEIGHT - 1.5, HALF_DEPTH + 0.5), Vector3.new(0, 1, 0.4))
	wall("GarageDoor", Vector3.new(HALF_WIDTH * 2 - 4, 1.4, 1.2), at(0, WALL_HEIGHT - 3.6, HALF_DEPTH - 0.6), Vector3.new(0, 1, 0.6), Color3.fromRGB(200, 200, 210), Enum.Material.DiamondPlate)
	wall("LeftPillar", Vector3.new(3, WALL_HEIGHT - 3, 1), at(-HALF_WIDTH + 1, (WALL_HEIGHT - 3) / 2, HALF_DEPTH + 0.5), Vector3.new(-1, 0.4, 0.3))
	wall("RightPillar", Vector3.new(3, WALL_HEIGHT - 3, 1), at(HALF_WIDTH - 1, (WALL_HEIGHT - 3) / 2, HALF_DEPTH + 0.5), Vector3.new(1, 0.4, 0.3))
	wall("BulbWire", Vector3.new(0.1, 3, 0.1), at(0, WALL_HEIGHT - 1.5, -4), Vector3.new(0, 1, 0), Colors.Black, Enum.Material.SmoothPlastic)

	for index, poster in ipairs(BAND_POSTERS) do
		local isLeft = index <= 2
		local x = isLeft and (-HALF_WIDTH + 0.1) or (HALF_WIDTH - 0.1)
		local z = (index % 2 == 0) and 4 or -6
		addPoster(folder, at(x, 8, z), isLeft and Enum.NormalId.Right or Enum.NormalId.Left, poster, Vector3.new(isLeft and -1 or 1, 0.5, 0))
	end
end

local function buildDecor(garage: Model, at)
	local folder = newFolder("Decor", garage)
	local bulb = newPart({ Name = "Bulb", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9), CFrame = at(0, WALL_HEIGHT - 3.2, -4), Color = Color3.fromRGB(255, 220, 150), Material = Enum.Material.Neon, CanCollide = false, Parent = folder })
	local light = Instance.new("PointLight")
	light.Range = 30
	light.Brightness = 1.6
	light.Color = Color3.fromRGB(255, 200, 140)
	light.Shadows = true
	light.Parent = bulb

	newPart({ Name = "Amp", Size = Vector3.new(4, 4, 2.5), CFrame = at(-12, 2.1, -11), Color = Colors.Black, Parent = folder })
	newPart({ Name = "AmpGrille", Size = Vector3.new(3.4, 2.6, 0.1), CFrame = at(-12, 2.3, -9.7), Color = Color3.fromRGB(60, 60, 60), Material = Enum.Material.Fabric, Parent = folder })
	newPart({ Name = "CrateLeft", Size = Vector3.new(2, 1.5, 2), CFrame = at(-8, 0.85, 3), Color = Colors.Red, Parent = folder })
	newPart({ Name = "CrateRight", Size = Vector3.new(2, 1.5, 2), CFrame = at(8, 0.85, 3), Color = Colors.Blue, Parent = folder })

	for _, x in ipairs({ -24, 24 }) do
		newPart({ Name = "LampPole", Size = Vector3.new(0.6, 14, 0.6), CFrame = at(x, 7, 26), Color = Color3.fromRGB(40, 40, 45), Parent = folder })
		local head = newPart({ Name = "LampHead", Size = Vector3.new(2, 0.6, 2), CFrame = at(x, 14.2, 26), Color = Color3.fromRGB(255, 230, 170), Material = Enum.Material.Neon, CanCollide = false, Parent = folder })
		local lampLight = Instance.new("PointLight")
		lampLight.Range = 45
		lampLight.Brightness = 1.5
		lampLight.Color = Color3.fromRGB(255, 215, 160)
		lampLight.Parent = head
	end
end

local function buildDrumKit(garage: Model, at)
	local kit = Instance.new("Model")
	kit.Name = "DrumKit"
	kit.Parent = garage
	local upright = CFrame.Angles(0, 0, math.pi / 2) -- turns a cylinder's axis to vertical

	local function piece(name: string, role: string?, size: Vector3, cframe: CFrame, shape: Enum.PartType?)
		local part = newPart({ Name = name, Size = size, CFrame = cframe, Shape = shape or Enum.PartType.Cylinder, Color = Color3.fromRGB(45, 45, 50), Material = Enum.Material.Metal, Parent = kit })
		if role then
			part:SetAttribute("KitRole", role)
		end
		return part
	end

	-- Hi-hat + snare on the drummer's left (+X, screen-left from the camera), tom + crash on the right.
	local d = DRUMMER_POSITION
	piece("Kick", "Shell", Vector3.new(2.2, 3.2, 3.2), at(d.X, 1.8, d.Z + 3.4) * CFrame.Angles(0, math.pi / 2, 0))
	piece("Snare", "Shell", Vector3.new(0.9, 1.9, 1.9), at(d.X + 1.5, 2.7, d.Z + 1.7) * upright)
	piece("Tom", "Shell", Vector3.new(1.2, 1.6, 1.6), at(d.X - 1.0, 3.9, d.Z + 2.8) * CFrame.Angles(-0.3, 0, 0) * upright)
	piece("HiHat", "Cymbal", Vector3.new(0.15, 2.1, 2.1), at(d.X + 2.9, 3.9, d.Z + 1.4) * upright)
	piece("Crash", "Cymbal", Vector3.new(0.15, 2.8, 2.8), at(d.X - 2.9, 5.4, d.Z + 3.2) * CFrame.Angles(-0.35, 0, 0) * upright)
	piece("SnareStand", nil, Vector3.new(2.2, 0.2, 0.2), at(d.X + 1.5, 1.1, d.Z + 1.7) * upright)
	piece("HiHatStand", nil, Vector3.new(3.9, 0.2, 0.2), at(d.X + 2.9, 1.95, d.Z + 1.4) * upright)
	piece("CrashStand", nil, Vector3.new(5.4, 0.2, 0.2), at(d.X - 2.9, 2.7, d.Z + 3.2) * upright)
	piece("StoolLeg", nil, Vector3.new(1.3, 0.3, 0.3), at(d.X, 0.65, d.Z - STOOL_SETBACK) * upright)

	-- Rims + heads give each drum a readable outline (even when the kit glows).
	local RIM, HEAD = 0.14, 0.05
	for _, name in ipairs({ "Kick", "Snare", "Tom" }) do
		local shell = kit[name]
		local length, diameter = shell.Size.X, shell.Size.Y
		for _, side in ipairs({ 1, -1 }) do
			local face = shell.CFrame * CFrame.new(side * length / 2, 0, 0)
			piece(name .. "Rim", "Rim", Vector3.new(RIM, diameter + 0.16, diameter + 0.16), face)
			local head = piece(name .. "Head", nil, Vector3.new(HEAD, diameter - 0.08, diameter - 0.08), face * CFrame.new(side * RIM / 2, 0, 0))
			head.Color = Color3.fromRGB(240, 238, 230)
			head.Material = Enum.Material.SmoothPlastic
		end
	end
	for _, name in ipairs({ "HiHat", "Crash" }) do
		local cymbal = kit[name]
		piece(name .. "Bell", "Cymbal", Vector3.new(0.3, 0.6, 0.6), cymbal.CFrame * CFrame.new(0.12, 0, 0))
		piece(name .. "Edge", "Rim", Vector3.new(0.06, cymbal.Size.Y + 0.1, cymbal.Size.Y + 0.1), cymbal.CFrame * CFrame.new(-0.06, 0, 0))
	end

	local seat = Instance.new("Seat")
	seat.Name = "DrumSeat"
	seat.Anchored = true
	seat.Size = Vector3.new(2, 0.5, 2)
	seat.Color = Colors.Red
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.CFrame = at(d.X, 1.5, d.Z - STOOL_SETBACK) * CFrame.Angles(0, math.pi, 0) -- faces the garage door
	seat.Parent = kit
end

local function buildCrowds(garage: Model, at, rng: Random, owner: Player)
	local origin = at(0, 0, 0).Position
	local drummer = origin + DRUMMER_POSITION
	local crowd0 = newFolder("Crowd0", garage)
	local crowd1 = newFolder("Crowd1", garage)
	local crowd2 = newFolder("Crowd2", garage)
	local spots = {}

	-- Tier 0: your 3 friends
	makeFan(spots, crowd0, origin + Vector3.new(-8, 1.6, 3), drummer, origin)
	makeFan(spots, crowd0, origin + Vector3.new(8, 1.6, 3), drummer, origin)
	makeFan(spots, crowd0, origin + Vector3.new(-13, 0.2, -2), drummer, origin)

	-- Tier 1: neighbors in the driveway
	for row = 0, 1 do
		for column = 0, 4 do
			local position = origin + Vector3.new(-12 + column * 6 + row * 3, 0, 19 + row * 4)
			makeFan(spots, crowd1, position, drummer, origin)
		end
	end

	-- Tier 2: the block party
	for row = 0, TIER2_ROWS - 1 do
		for column = 0, TIER2_PER_ROW - 1 do
			local jitter = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
			local position = origin + Vector3.new(-22 + column * 5.5, 0, 29 + row * 5) + jitter
			makeFan(spots, crowd2, position, drummer, origin)
		end
	end
	task.spawn(fillCrowd, spots, owner, rng)
end

-- rigs (optional) = { { position, target } } in venue-local Vector3s, for venues with a different shape.
local function buildShowFx(garage: Model, at, rigsOverride)
	local fx = newFolder("ShowFx", garage)
	local spotlights = newFolder("Spotlights", fx)
	local pyro = newFolder("Pyro", fx)
	local stage = at(0, 3, -6).Position
	local crowdCenter = at(0, 2, 32).Position

	local rigs = {
		{ position = at(-14, 15, -13).Position, target = crowdCenter },
		{ position = at(14, 15, -13).Position, target = crowdCenter },
		{ position = at(-16, 16, 40).Position, target = stage },
		{ position = at(16, 16, 40).Position, target = stage },
	}
	if rigsOverride then
		rigs = {}
		for _, rig in ipairs(rigsOverride) do
			table.insert(rigs, { position = at(rig[1].X, rig[1].Y, rig[1].Z).Position, target = at(rig[2].X, rig[2].Y, rig[2].Z).Position })
		end
	end
	for _, rig in ipairs(rigs) do
		local housing = newPart({ Name = "SpotHousing", Size = Vector3.new(1.6, 1.6, 2.4), CFrame = CFrame.lookAt(rig.position, rig.target), Color = Colors.White, Material = Enum.Material.Neon, Transparency = 1, CanCollide = false, Parent = spotlights })
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Angle = 45
		spot.Range = 60
		spot.Brightness = 8
		spot.Color = Colors.Gold
		spot.Enabled = false
		spot.Parent = housing
	end

	for _, x in ipairs({ -11, 11 }) do
		local base = newPart({ Name = "PyroBase", Size = Vector3.new(2, 1, 2), CFrame = at(x, 0.5, 13), Color = Colors.Black, Transparency = 1, CanCollide = false, Parent = pyro })
		local fire = Instance.new("Fire")
		fire.Size = 10
		fire.Heat = 20
		fire.Color = Colors.Orange
		fire.SecondaryColor = Colors.Gold
		fire.Enabled = false
		fire.Parent = base
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "Sparks"
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Color = ColorSequence.new(Colors.Gold, Colors.Orange)
		sparks.LightEmission = 1
		sparks.Lifetime = NumberRange.new(0.8, 1.4)
		sparks.Speed = NumberRange.new(25, 35)
		sparks.SpreadAngle = Vector2.new(15, 15)
		sparks.EmissionDirection = Enum.NormalId.Top
		sparks.Rate = 60
		sparks.Size = NumberSequence.new(0.6, 0)
		sparks.Enabled = false
		sparks.Parent = base
	end
end

local function buildCamera(garage: Model, at)
	-- High over the drummer's left shoulder: you see your arms + kit, with the crowd beyond.
	local eye = at(CAMERA_EYE.X, CAMERA_EYE.Y, CAMERA_EYE.Z).Position
	local target = at(CAMERA_TARGET.X, CAMERA_TARGET.Y, CAMERA_TARGET.Z).Position
	newPart({ Name = "CameraFocus", Size = Vector3.new(1, 1, 1), CFrame = CFrame.lookAt(eye, target), Transparency = 1, CanCollide = false, CanQuery = false, Parent = garage })
end

function GarageBuilder.build(origin: CFrame, owner: Player): Model
	local garage = Instance.new("Model")
	garage.Name = "Garage_" .. owner.UserId
	garage:SetAttribute("OwnerUserId", owner.UserId)
	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end
	buildStructure(garage, at)
	Neighborhood.build(garage, at, Random.new(owner.UserId + 7))
	buildBreakaway(garage, at)
	buildDecor(garage, at)
	buildDrumKit(garage, at)
	buildCrowds(garage, at, Random.new(owner.UserId), owner)
	buildShowFx(garage, at)
	buildCamera(garage, at)
	garage.PrimaryPart = garage.Structure.Floor
	return garage
end

-- Rarity flair on the kit itself: Epic = particles (shimmer/embers), Legendary = aura light + stars.
local function kitEmitter(parent: Instance, color: Color3, rate: number, speed: number, size: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(1, 2)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Transparency = NumberSequence.new(0.2, 1)
	emitter.Parent = parent
	return emitter
end

local function applyKitFx(drumKit: Instance, kit)
	local old = drumKit:FindFirstChild("KitFx")
	if old then
		old:Destroy()
	end
	if not (kit.shimmer or kit.embers or kit.aura or kit.stars) then
		return
	end
	local seat = drumKit:FindFirstChild("DrumSeat")
	local fx = Instance.new("Part")
	fx.Name = "KitFx"
	fx.Anchored = true
	fx.CanCollide = false
	fx.CanQuery = false
	fx.CanTouch = false
	fx.Transparency = 1
	fx.Size = Vector3.new(8, 3, 6)
	fx.CFrame = seat and seat.CFrame * CFrame.new(0, 1, -3) or drumKit:GetPivot()
	if kit.shimmer then
		kitEmitter(fx, kit.rimColor, 6, 1, 0.25)
	end
	if kit.embers then
		local embers = kitEmitter(fx, kit.cymbalColor, 10, 3, 0.2)
		embers.Acceleration = Vector3.new(0, 4, 0)
	end
	if kit.stars then
		kitEmitter(fx, kit.cymbalColor, 8, 2, 0.35)
	end
	if kit.aura then
		local light = Instance.new("PointLight")
		light.Color = kit.aura
		light.Range = 16
		light.Brightness = 2
		light.Parent = fx
	end
	fx.Parent = drumKit
end

function GarageBuilder.applyKit(garage: Model, kitId: string)
	local kit = GameConfig.getKit(kitId) or GameConfig.Kits[1]
	for _, part in ipairs(garage.DrumKit:GetChildren()) do
		local role = part:GetAttribute("KitRole")
		if role == "Shell" then
			part.Color = kit.shellColor
			part.Material = kit.shellMaterial
		elseif role == "Cymbal" then
			part.Color = kit.cymbalColor
			part.Material = kit.cymbalMaterial
		elseif role == "Rim" then
			part.Color = kit.rimColor
			part.Material = kit.rimMaterial
		end
		if role == "Shell" or role == "Cymbal" then
			part.Transparency = kit.shellTransparency or 0
		end
	end
	applyKitFx(garage.DrumKit, kit)
end

-- A display-only kit (for the lobby stage). origin = where the drummer would sit, facing +Z.
function GarageBuilder.buildShowcaseKit(origin: CFrame, kitId: string, parent: Instance): Model
	local holder = Instance.new("Model")
	holder.Name = "ShowcaseKit"
	buildDrumKit(holder, function(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x - DRUMMER_POSITION.X, y, z - DRUMMER_POSITION.Z)
	end)
	holder.DrumKit.DrumSeat.Disabled = true
	GarageBuilder.applyKit(holder, kitId)
	holder.Parent = parent
	return holder
end

-- Shared building blocks for the other venues (ParkBuilder, BarBuilder): same kit, camera, crowd and
-- show-FX contract, so the client (Escalation, DrummerRig, cameras) works in every venue unchanged.
GarageBuilder.shared = {
	newPart = newPart,
	newFolder = newFolder,
	addPoster = addPoster,
	makeFan = makeFan,
	fillCrowd = fillCrowd,
	buildDrumKit = buildDrumKit,
	buildShowFx = buildShowFx,
	buildCamera = buildCamera,
	DRUMMER_POSITION = DRUMMER_POSITION,
}

return GarageBuilder
