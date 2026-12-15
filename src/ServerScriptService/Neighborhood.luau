-- Location: ServerScriptService > Neighborhood (ModuleScript)
-- The suburban street around a player's garage (Garage venue, Lv1), so it feels like a real
-- neighbourhood and not a floating garage: lawns, driveway, sidewalks, a street, houses on both
-- sides and across the road, picket fences, trees, parked cars, streetlights, and a tree line
-- around the edge that hides the void.
-- Layout (garage-local studs; the garage door faces +Z, camera looks down the driveway):
--   x -18..18, z -15..15  garage        z 15..50  driveway + lawns (the crowd stands here)
--   z 50..55 sidewalk     z 55..79  street       z 79..84 far sidewalk     z 90+  houses across

local Neighborhood = {}

local GROUND_SIZE = 340
local STREET_Z, STREET_WIDTH = 67, 24
local SIDEWALK_WIDTH = 5
local DRIVEWAY_HALF = 17
local LAMP_SPACING = 48
local TREE_RING_RADIUS = 150

local GRASS = Color3.fromRGB(86, 160, 70)
local GRASS_DARK = Color3.fromRGB(64, 130, 56)
local CONCRETE = Color3.fromRGB(190, 188, 182)
local ASPHALT = Color3.fromRGB(52, 54, 60)
local STRIPE = Color3.fromRGB(255, 214, 0)
local FENCE_WHITE = Color3.fromRGB(245, 245, 240)
local HOUSE_COLORS = {
	Color3.fromRGB(240, 200, 150), Color3.fromRGB(170, 205, 230), Color3.fromRGB(235, 160, 150),
	Color3.fromRGB(200, 225, 170), Color3.fromRGB(245, 235, 200), Color3.fromRGB(205, 180, 225),
}
local ROOF_COLORS = { Color3.fromRGB(110, 60, 50), Color3.fromRGB(60, 70, 90), Color3.fromRGB(90, 90, 95) }
local CAR_COLORS = {
	Color3.fromRGB(220, 40, 40), Color3.fromRGB(40, 110, 220), Color3.fromRGB(250, 250, 250),
	Color3.fromRGB(30, 30, 35), Color3.fromRGB(255, 190, 0), Color3.fromRGB(60, 180, 120),
}
local WINDOW_GLOW = Color3.fromRGB(255, 225, 160)

local function part(props): BasePart
	local newPart = Instance.new(props.ClassName or "Part")
	props.ClassName = nil
	newPart.Anchored = true
	newPart.TopSurface = Enum.SurfaceType.Smooth
	newPart.BottomSurface = Enum.SurfaceType.Smooth
	newPart.Material = Enum.Material.SmoothPlastic
	for key, value in pairs(props) do
		if key ~= "Parent" then
			newPart[key] = value
		end
	end
	newPart.Parent = props.Parent
	return newPart
end

local function decor(props): BasePart
	if props.CanCollide == nil then
		props.CanCollide = false
	end
	props.CanQuery = false
	props.CastShadow = props.CastShadow or false
	return part(props)
end

local function folder(name: string, parent: Instance): Folder
	local newFolder = Instance.new("Folder")
	newFolder.Name = name
	newFolder.Parent = parent
	return newFolder
end

local function pick(list, rng: Random)
	return list[rng:NextInteger(1, #list)]
end

-- Ground ------------------------------------------------------------------------------
local function buildGround(parent: Instance, at)
	part({ Name = "Ground", Size = Vector3.new(GROUND_SIZE, 1, GROUND_SIZE), CFrame = at(0, -0.55, 40), Color = GRASS, Material = Enum.Material.Grass, Parent = parent })
	part({ Name = "Driveway", Size = Vector3.new(DRIVEWAY_HALF * 2 + 2, 0.2, 36), CFrame = at(0, 0, 33), Color = CONCRETE, Material = Enum.Material.Concrete, Parent = parent })
	part({ Name = "Apron", Size = Vector3.new(DRIVEWAY_HALF * 2 + 2, 0.2, 4), CFrame = at(0, -0.05, 15.5), Color = CONCRETE, Material = Enum.Material.Concrete, Parent = parent })
	for _, z in ipairs({ STREET_Z - STREET_WIDTH / 2 - SIDEWALK_WIDTH / 2, STREET_Z + STREET_WIDTH / 2 + SIDEWALK_WIDTH / 2 }) do
		part({ Name = "Sidewalk", Size = Vector3.new(GROUND_SIZE, 0.4, SIDEWALK_WIDTH), CFrame = at(0, 0.1, z), Color = CONCRETE, Material = Enum.Material.Concrete, Parent = parent })
	end
	part({ Name = "Street", Size = Vector3.new(GROUND_SIZE, 0.2, STREET_WIDTH), CFrame = at(0, -0.1, STREET_Z), Color = ASPHALT, Material = Enum.Material.Asphalt, Parent = parent })
	for x = -GROUND_SIZE / 2 + 6, GROUND_SIZE / 2 - 6, 14 do
		decor({ Name = "LaneDash", Size = Vector3.new(7, 0.05, 0.7), CFrame = at(x, 0.02, STREET_Z), Color = STRIPE, Parent = parent })
	end
	-- crosswalk in front of the house
	for index = 0, 6 do
		decor({ Name = "Crosswalk", Size = Vector3.new(1.6, 0.05, STREET_WIDTH - 4), CFrame = at(-28 + index * 3, 0.02, STREET_Z), Color = FENCE_WHITE, Parent = parent })
	end
	-- darker mown stripes on the lawns
	for _, side in ipairs({ -1, 1 }) do
		for index = 0, 3 do
			decor({ Name = "LawnStripe", Size = Vector3.new(6, 0.05, 32), CFrame = at(side * (24 + index * 12), -0.03, 33), Color = GRASS_DARK, Material = Enum.Material.Grass, Parent = parent })
		end
	end
end

-- Houses ------------------------------------------------------------------------------
-- facing = direction the front door looks (+1 = toward +Z, -1 = toward -Z)
local function buildHouse(parent: Instance, at, x: number, z: number, facing: number, rng: Random)
	local house = Instance.new("Model")
	house.Name = "House"
	local width, depth, height = rng:NextInteger(26, 34), rng:NextInteger(22, 26), rng:NextInteger(13, 16)
	local wallColor = pick(HOUSE_COLORS, rng)
	part({ Name = "Walls", Size = Vector3.new(width, height, depth), CFrame = at(x, height / 2, z), Color = wallColor, Material = Enum.Material.WoodPlanks, Parent = house })
	-- roof = a cube turned 45° on its ridge; its top half pokes out as a triangular roof
	local side = (depth + 3) / math.sqrt(2)
	part({ Name = "Roof", Size = Vector3.new(width + 3, side, side), CFrame = at(x, height, z) * CFrame.Angles(math.rad(45), 0, 0), Color = pick(ROOF_COLORS, rng), Material = Enum.Material.Slate, Parent = house })
	part({ Name = "Chimney", Size = Vector3.new(3, 9, 3), CFrame = at(x + width / 3, height + 5, z - facing * 3), Color = Color3.fromRGB(150, 80, 60), Material = Enum.Material.Brick, Parent = house })
	local front = z + facing * (depth / 2 + 0.1)
	part({ Name = "Door", Size = Vector3.new(4, 7.5, 0.4), CFrame = at(x, 3.75, front), Color = pick(ROOF_COLORS, rng), Material = Enum.Material.Wood, Parent = house })
	decor({ Name = "Knob", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5), CFrame = at(x + 1.3, 3.6, front + facing * 0.3), Color = STRIPE, Material = Enum.Material.Metal, Parent = house })
	part({ Name = "Step", Size = Vector3.new(7, 0.8, 3), CFrame = at(x, 0.4, front + facing * 1.6), Color = CONCRETE, Material = Enum.Material.Concrete, Parent = house })
	for _, offset in ipairs({ -width / 2 + 5, width / 2 - 5 }) do
		for _, y in ipairs({ 4.5, height - 4 }) do
			local window = decor({ Name = "Window", Size = Vector3.new(5, 3.6, 0.3), CFrame = at(x + offset, y, front), Color = WINDOW_GLOW, Material = Enum.Material.Neon, Transparency = 0.25, Parent = house })
			decor({ Name = "Frame", Size = Vector3.new(5.8, 4.4, 0.2), CFrame = window.CFrame * CFrame.new(0, 0, -facing * 0.1), Color = FENCE_WHITE, Parent = house })
			decor({ Name = "Mullion", Size = Vector3.new(0.3, 3.6, 0.35), CFrame = window.CFrame, Color = FENCE_WHITE, Parent = house })
		end
	end
	-- path to the sidewalk + a mailbox
	local walkLength = math.abs((facing > 0 and (STREET_Z - STREET_WIDTH / 2 - SIDEWALK_WIDTH) or (STREET_Z + STREET_WIDTH / 2 + SIDEWALK_WIDTH)) - (front + facing * 3))
	if walkLength > 2 and walkLength < 60 then
		part({ Name = "Path", Size = Vector3.new(4, 0.15, walkLength), CFrame = at(x, 0, front + facing * (3 + walkLength / 2)), Color = CONCRETE, Material = Enum.Material.Concrete, Parent = house })
		local mailZ = front + facing * (3 + walkLength - 1.5)
		part({ Name = "MailPost", Size = Vector3.new(0.4, 3.5, 0.4), CFrame = at(x + 4, 1.75, mailZ), Color = Color3.fromRGB(90, 70, 50), Material = Enum.Material.Wood, Parent = house })
		part({ Name = "Mailbox", Size = Vector3.new(1.2, 1.2, 2), CFrame = at(x + 4, 3.9, mailZ), Color = Color3.fromRGB(40, 60, 120), Material = Enum.Material.Metal, Parent = house })
	end
	house.Parent = parent
	return house
end

-- Props -------------------------------------------------------------------------------
local function buildTree(parent: Instance, position: Vector3, rng: Random, scale: number?)
	local size = (scale or 1) * rng:NextNumber(0.8, 1.25)
	local trunkHeight = 8 * size
	decor({ Name = "Trunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(trunkHeight, 1.6 * size, 1.6 * size), CFrame = CFrame.new(position + Vector3.new(0, trunkHeight / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(110, 75, 50), Material = Enum.Material.Wood, CanCollide = true, Parent = parent })
	local leafColor = Color3.fromRGB(rng:NextInteger(50, 80), rng:NextInteger(130, 170), rng:NextInteger(50, 70))
	for index = 0, 2 do
		local offset = Vector3.new(rng:NextNumber(-1.5, 1.5), trunkHeight + index * 2.4 * size, rng:NextNumber(-1.5, 1.5))
		local radius = (8 - index * 2) * size
		decor({ Name = "Leaves", Shape = Enum.PartType.Ball, Size = Vector3.new(radius, radius, radius), CFrame = CFrame.new(position + offset), Color = leafColor, Material = Enum.Material.Grass, CastShadow = true, Parent = parent })
	end
end

local function buildCar(parent: Instance, cframe: CFrame, rng: Random)
	local car = Instance.new("Model")
	car.Name = "ParkedCar"
	local color = pick(CAR_COLORS, rng)
	part({ Name = "Body", Size = Vector3.new(13, 2.6, 6), CFrame = cframe * CFrame.new(0, 2.1, 0), Color = color, Material = Enum.Material.SmoothPlastic, Parent = car })
	part({ Name = "Cabin", Size = Vector3.new(7, 2.4, 5.4), CFrame = cframe * CFrame.new(-0.5, 4.5, 0), Color = color, Parent = car })
	decor({ Name = "Glass", Size = Vector3.new(7.1, 1.8, 5.5), CFrame = cframe * CFrame.new(-0.5, 4.6, 0), Color = Color3.fromRGB(150, 200, 230), Material = Enum.Material.Glass, Transparency = 0.3, Parent = car })
	for _, x in ipairs({ -4.2, 4.2 }) do
		for _, z in ipairs({ -3, 3 }) do
			decor({ Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 2.6, 2.6), CFrame = cframe * CFrame.new(x, 1.3, z) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(25, 25, 28), Parent = car })
		end
	end
	decor({ Name = "Headlight", Size = Vector3.new(0.2, 0.7, 4.6), CFrame = cframe * CFrame.new(6.55, 2.4, 0), Color = WINDOW_GLOW, Material = Enum.Material.Neon, Parent = car })
	decor({ Name = "Taillight", Size = Vector3.new(0.2, 0.7, 4.6), CFrame = cframe * CFrame.new(-6.55, 2.4, 0), Color = Color3.fromRGB(255, 40, 40), Material = Enum.Material.Neon, Parent = car })
	car.Parent = parent
end

local function buildStreetLight(parent: Instance, at, x: number, z: number, armDirection: number)
	part({ Name = "LightPole", Size = Vector3.new(0.7, 16, 0.7), CFrame = at(x, 8, z), Color = Color3.fromRGB(40, 40, 45), Material = Enum.Material.Metal, Parent = parent })
	decor({ Name = "LightArm", Size = Vector3.new(0.4, 0.4, 5), CFrame = at(x, 15.8, z + armDirection * 2.5), Color = Color3.fromRGB(40, 40, 45), Parent = parent })
	local head = decor({ Name = "LightHead", Size = Vector3.new(1.6, 0.5, 2.4), CFrame = at(x, 15.5, z + armDirection * 5), Color = WINDOW_GLOW, Material = Enum.Material.Neon, Parent = parent })
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 110
	light.Range = 32
	light.Brightness = 2
	light.Color = Color3.fromRGB(255, 215, 160)
	light.Parent = head
end

local function buildFence(parent: Instance, at, fromX: number, toX: number, z: number)
	local length = math.abs(toX - fromX)
	local midX = (fromX + toX) / 2
	for _, y in ipairs({ 1.2, 2.6 }) do
		decor({ Name = "Rail", Size = Vector3.new(length, 0.35, 0.25), CFrame = at(midX, y, z), Color = FENCE_WHITE, CanCollide = true, Parent = parent })
	end
	for x = math.min(fromX, toX), math.max(fromX, toX), 1.6 do
		decor({ Name = "Picket", Size = Vector3.new(0.5, 3.6, 0.2), CFrame = at(x, 1.8, z + 0.2), Color = FENCE_WHITE, Parent = parent })
	end
end

-- A sideways fence (runs along Z).
local function buildSideFence(parent: Instance, at, x: number, fromZ: number, toZ: number)
	local length = math.abs(toZ - fromZ)
	local midZ = (fromZ + toZ) / 2
	for _, y in ipairs({ 1.2, 2.6 }) do
		decor({ Name = "Rail", Size = Vector3.new(0.25, 0.35, length), CFrame = at(x, y, midZ), Color = FENCE_WHITE, CanCollide = true, Parent = parent })
	end
	for z = math.min(fromZ, toZ), math.max(fromZ, toZ), 1.6 do
		decor({ Name = "Picket", Size = Vector3.new(0.2, 3.6, 0.5), CFrame = at(x + 0.2, 1.8, z), Color = FENCE_WHITE, Parent = parent })
	end
end

local function buildYardProps(parent: Instance, at)
	-- basketball hoop beside the driveway
	part({ Name = "HoopPole", Size = Vector3.new(0.6, 12, 0.6), CFrame = at(DRIVEWAY_HALF + 3, 6, 40), Color = Color3.fromRGB(40, 40, 45), Material = Enum.Material.Metal, Parent = parent })
	decor({ Name = "Backboard", Size = Vector3.new(6, 4, 0.3), CFrame = at(DRIVEWAY_HALF + 1, 12, 40) * CFrame.Angles(0, math.rad(90), 0), Color = FENCE_WHITE, Parent = parent })
	decor({ Name = "Rim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 2.6, 2.6), CFrame = at(DRIVEWAY_HALF - 0.6, 10.6, 40) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 100, 30), Material = Enum.Material.Metal, Parent = parent })
	-- fire hydrant + trash bins at the curb
	local curbZ = STREET_Z - STREET_WIDTH / 2 - SIDEWALK_WIDTH / 2
	part({ Name = "Hydrant", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.6, 1.2, 1.2), CFrame = at(-DRIVEWAY_HALF - 6, 1.6, curbZ) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(220, 40, 40), Material = Enum.Material.Metal, Parent = parent })
	for index, color in ipairs({ Color3.fromRGB(40, 120, 60), Color3.fromRGB(40, 80, 160) }) do
		part({ Name = "Bin", Size = Vector3.new(2.2, 3.4, 2.2), CFrame = at(DRIVEWAY_HALF + 4 + index * 2.6, 1.9, curbZ), Color = color, Parent = parent })
	end
end

-- Builds everything around the garage. `at(x, y, z)` returns a CFrame relative to the garage.
function Neighborhood.build(garage: Model, at, rng: Random)
	local root = folder("Neighborhood", garage)
	buildGround(folder("Ground", root), at)

	local houses = folder("Houses", root)
	buildHouse(houses, at, -46, 0, 1, rng) -- your house, the garage is its side wing
	buildHouse(houses, at, 52, 2, 1, rng)
	buildHouse(houses, at, 100, 0, 1, rng)
	buildHouse(houses, at, -100, 2, 1, rng)
	for index, x in ipairs({ -105, -55, 0, 52, 104 }) do
		buildHouse(houses, at, x, 112 + (index % 2) * 4, -1, rng)
	end

	local props = folder("Props", root)
	buildFence(props, at, -DRIVEWAY_HALF - 2, -76, 48)
	buildFence(props, at, DRIVEWAY_HALF + 2, 76, 48)
	buildSideFence(props, at, -76, -14, 48)
	buildSideFence(props, at, 76, -14, 48)
	buildYardProps(props, at)

	local farCurb = STREET_Z + STREET_WIDTH / 2 + SIDEWALK_WIDTH + 3
	for x = -150, 150, LAMP_SPACING do
		buildStreetLight(props, at, x, STREET_Z - STREET_WIDTH / 2 - SIDEWALK_WIDTH - 1, 1)
		buildStreetLight(props, at, x + LAMP_SPACING / 2, STREET_Z + STREET_WIDTH / 2 + SIDEWALK_WIDTH + 1, -1)
	end
	-- parked cars on both kerbs (none in front of your driveway: the crowd walks there)
	for _, x in ipairs({ -95, -60, 45, 85, 130 }) do
		buildCar(props, at(x, 0, STREET_Z - STREET_WIDTH / 2 + 4), rng)
	end
	for _, x in ipairs({ -120, -30, 20, 70 }) do
		buildCar(props, at(x, 0, STREET_Z + STREET_WIDTH / 2 - 4) * CFrame.Angles(0, math.pi, 0), rng)
	end

	local trees = folder("Trees", root)
	for _, x in ipairs({ -70, -28, 30, 70, -125, 125 }) do
		buildTree(trees, at(x, 0, 46).Position, rng)
		buildTree(trees, at(x + 10, 0, farCurb).Position, rng)
	end
	-- a dense tree line all the way round hides the edge of the world
	for angle = 0, 359, 7 do
		local radians = math.rad(angle)
		local position = at(math.cos(radians) * TREE_RING_RADIUS, 0, 40 + math.sin(radians) * TREE_RING_RADIUS).Position
		buildTree(trees, position, rng, 1.8)
	end
	return root
end

return Neighborhood
