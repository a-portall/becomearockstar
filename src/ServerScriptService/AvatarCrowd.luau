-- Location: ServerScriptService > AvatarCrowd (ModuleScript)
-- Builds real R15 Roblox avatars for crowds and the podium: random outfits from free
-- Roblox catalog items, mixed with the player's friends' actual avatars.

local Players = game:GetService("Players")

local AvatarCrowd = {}

local MAX_FRIENDS = 12
-- Free Roblox-made catalog items (asset IDs).
local SHIRTS = { 144076358, 607785314, 398633584, 144076436, 3670737444, 398634295, 382538059, 398635081, 382537702, 382537085, 382538295, 4047884939, 4047884046, 4047886060 }
local PANTS = { 144076760, 398634487, 398633812, 398635338, 382537806, 382538503, 382537569, 382537950 }
local HAIR = { 63690008, 2956239660, 451221329, 1103003368, 376526888, 376524487, 376548738, 62234425, 9244148336, 7193455510, 7193454569, 9244150641 }
local HATS = { 1772336109, 607702162, 417457461, 48474313, 3403874988 }
local HAT_CHANCE = 0.3
local SKIN_TONES = {
	Color3.fromRGB(255, 220, 180),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 134, 66),
	Color3.fromRGB(141, 85, 36),
	Color3.fromRGB(92, 58, 33),
}

local function pick(list, rng: Random)
	return list[rng:NextInteger(1, #list)]
end

function AvatarCrowd.randomDescription(rng: Random): HumanoidDescription
	local description = Instance.new("HumanoidDescription")
	description.Shirt = pick(SHIRTS, rng)
	description.Pants = pick(PANTS, rng)
	description.HairAccessory = tostring(pick(HAIR, rng))
	if rng:NextNumber() < HAT_CHANCE then
		description.HatAccessory = tostring(pick(HATS, rng))
	end
	local skin = pick(SKIN_TONES, rng)
	for _, field in ipairs({ "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }) do
		description[field] = skin
	end
	description.HeightScale = rng:NextNumber(0.9, 1.05)
	description.WidthScale = rng:NextNumber(0.85, 1)
	return description
end

-- Up to MAX_FRIENDS friend avatars (empty when the player has none or the web call fails).
function AvatarCrowd.friendDescriptions(player: Player): { HumanoidDescription }
	local ids = {}
	local ok, pages = pcall(Players.GetFriendsAsync, Players, player.UserId)
	if ok then
		for _, friend in ipairs(pages:GetCurrentPage()) do
			table.insert(ids, friend.Id)
			if #ids >= MAX_FRIENDS then
				break
			end
		end
	else
		warn("[AvatarCrowd] Couldn't load friends for " .. player.Name .. ": " .. tostring(pages))
	end
	local descriptions = {}
	for _, userId in ipairs(ids) do
		local found, description = pcall(Players.GetHumanoidDescriptionFromUserId, Players, userId)
		if found then
			table.insert(descriptions, description)
		end
	end
	return descriptions
end

-- Spawns an anchored, non-colliding avatar standing at feet (a CFrame facing where it looks).
function AvatarCrowd.spawn(description: HumanoidDescription, feet: CFrame, parent: Instance, name: string?): Model?
	local ok, model = pcall(Players.CreateHumanoidModelFromDescription, Players, description, Enum.HumanoidRigType.R15)
	if not ok then
		warn("[AvatarCrowd] Avatar build failed: " .. tostring(model))
		return nil
	end
	model.Name = name or "Fan"
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.EvaluateStateMachine = false
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	root.Anchored = true
	model.PrimaryPart = root
	model:PivotTo(feet * CFrame.new(0, humanoid.HipHeight + root.Size.Y / 2, 0))
	model.Parent = parent
	return model
end

return AvatarCrowd
