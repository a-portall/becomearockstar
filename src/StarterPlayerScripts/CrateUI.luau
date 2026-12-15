-- Location: StarterPlayer > StarterPlayerScripts > CrateUI (ModuleScript)
-- Crate opening (welcome crate + shop crates): it drops in and wobbles, you press OPEN, then a reel
-- of items in rarity colors scrolls past a pointer, slows down and lands on your prize.
-- The server picks the prize (claim callback); this only animates it.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local CrateUI = {}

local CARD_WIDTH = 150
local CARD_GAP = 12
local REEL_CARDS = 48
local WIN_INDEX = 40 -- the reel lands on this card
local SPIN_SECONDS = 5.5
local GOLD = Color3.fromRGB(255, 200, 0)

local function card(parent: Instance, item, index: number)
	local rarity = GameConfig.getRarity(item.rarity)
	local frame = UIKit.create("Frame", {
		Name = "Card" .. index,
		Position = UDim2.new(0, (index - 1) * (CARD_WIDTH + CARD_GAP), 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.new(0, CARD_WIDTH, 0.86, 0),
		BackgroundColor3 = rarity.color,
		Parent = parent,
	}, { UIKit.corner(0.12), UIKit.gradient(), UIKit.border(UIKit.INK, 3) })
	local isStick = item.material ~= nil and item.shellColor == nil
	UIKit.create("Frame", {
		Name = "Swatch",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = isStick and UDim2.fromScale(0.12, 0.5) or UDim2.fromScale(0.42, 0.42),
		Rotation = isStick and 25 or 0,
		BackgroundColor3 = item.shellColor or item.color or rarity.color,
		Parent = frame,
	}, { UIKit.corner(isStick and 1 or 0.5), UIKit.border(UIKit.INK, 2), not isStick and UIKit.create("UIAspectRatioConstraint", { AspectRatio = 1 }) or nil })
	UIKit.label({ Text = item.name, Position = UDim2.fromScale(0.05, 0.66), Size = UDim2.fromScale(0.9, 0.14), Parent = frame })
	UIKit.label({ Text = rarity.label, Position = UDim2.fromScale(0.1, 0.81), Size = UDim2.fromScale(0.8, 0.1), Parent = frame })
	return frame
end

-- Reel filler: every item a crate could give, weighted roughly by its odds so rares feel rare.
local function crateFiller(crate)
	local pool = {}
	for _, rarity in ipairs(GameConfig.Rarities) do
		local chance = crate and crate.odds[rarity.id] or (rarity.id == "common" and 0 or 30)
		local copies = chance > 0 and math.max(1, math.floor(chance / 5)) or 0
		for _, category in ipairs(GameConfig.ShopCategories) do
			for _, item in ipairs(category.list) do
				if item.rarity == rarity.id and (crate or category.id == "sticks") then
					for _ = 1, copies do
						table.insert(pool, item)
					end
				end
			end
		end
	end
	return pool
end

local function reelItems(winner, crate)
	local pool = crateFiller(crate)
	local items = {}
	for index = 1, REEL_CARDS do
		items[index] = index == WIN_INDEX and winner or pool[math.random(1, #pool)]
	end
	return items
end

-- Shows the crate and blocks until the player closes it. Returns the item won (or nil).
-- claim() -> server result: welcome { ok, stickId, notes, isDuplicate }
--                           shop    { ok, categoryId, itemId, rarity, isDuplicate, refund }
-- crate = a GameConfig.Crates entry for shop crates; nil = the welcome crate.
function CrateUI.show(playerGui: PlayerGui, claim, crate)
	local gui = UIKit.create("ScreenGui", { Name = "CrateOpening", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30, Parent = playerGui })
	local dim = UIKit.create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(30, 10, 70), BackgroundTransparency = 1, Parent = gui })
	TweenService:Create(dim, TweenInfo.new(0.4), { BackgroundTransparency = 0.35 }):Play()

	local titleText = crate and (crate.icon .. " " .. string.upper(crate.name) .. "!") or "🎁 WELCOME CRATE!"
	local subtitleText = crate and "Odds are on the shop card. Good luck!" or "A gift for your first show. Guaranteed RARE or better!"
	local crateColor = crate and crate.color or Color3.fromRGB(150, 70, 255)
	local title = UIKit.label({ Text = titleText, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.08), Size = UDim2.fromScale(0.7, 0.11), TextColor3 = GOLD, Parent = gui })
	local subtitle = UIKit.label({ Text = subtitleText, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.6, 0.05), Parent = gui })

	-- the crate drops in from above and wobbles
	local box = UIKit.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, -0.3), Size = UDim2.fromOffset(220, 200), Parent = gui }, crateColor, true)
	UIKit.label({ Text = crate and crate.icon or "🥁", Position = UDim2.fromScale(0.15, 0.12), Size = UDim2.fromScale(0.7, 0.6), Parent = box })
	UIKit.label({ Text = "x1", Position = UDim2.fromScale(0.3, 0.72), Size = UDim2.fromScale(0.4, 0.2), Parent = box })
	TweenService:Create(box, TweenInfo.new(0.7, Enum.EasingStyle.Bounce), { Position = UDim2.fromScale(0.5, 0.48) }):Play()
	task.wait(0.7)
	local wobbling = true
	task.spawn(function()
		while wobbling do
			box.Rotation = math.sin(os.clock() * 18) * 6
			RunService.RenderStepped:Wait()
		end
		box.Rotation = 0
	end)

	local open = UIKit.button({ Text = "OPEN!", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromOffset(240, 64), Parent = gui }, Color3.fromRGB(60, 200, 90))
	UIKit.pop(open, 1.3)
	open.Activated:Wait()
	open:Destroy()
	wobbling = false

	local ok, result = pcall(claim)
	if not ok or type(result) ~= "table" or not result.ok then
		subtitle.Text = (type(result) == "table" and result.message) or "Couldn't open the crate - try again later."
		task.wait(2.5)
		gui:Destroy()
		return nil
	end
	local winner = crate and GameConfig.getItem(result.categoryId, result.itemId) or GameConfig.getItem("sticks", result.stickId)
	if not winner then
		gui:Destroy()
		return nil
	end
	UIKit.playSound("open")

	-- burst the crate open
	TweenService:Create(box, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = UDim2.fromOffset(0, 0), Rotation = 180 }):Play()
	task.wait(0.35)
	box:Destroy()
	subtitle.Text = "Spinning..."

	-- the reel
	local window = UIKit.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.86, 0, 0, 240), ClipsDescendants = true, Parent = gui }, Color3.fromRGB(40, 60, 170), true)
	local strip = UIKit.create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, REEL_CARDS * (CARD_WIDTH + CARD_GAP), 1, 0), Parent = window })
	for index, item in ipairs(reelItems(winner, crate)) do
		card(strip, item, index)
	end
	local pointer = UIKit.create("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.new(0, 6, 1, 8), BackgroundColor3 = GOLD, ZIndex = 10, Parent = window }, { UIKit.border(UIKit.INK, 2) })
	UIKit.label({ Text = "▼", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, -130), Size = UDim2.fromOffset(60, 50), TextColor3 = GOLD, Parent = gui })
	task.wait() -- let the window size resolve

	-- Land a little off-center on the winning card so it feels like it barely made it.
	-- Measured in the strip's own (unscaled) pixels from where the pointer actually is, so
	-- panel padding or a pop-in UIScale can't shift the reel onto the wrong card.
	local pixelScale = strip.AbsoluteSize.X / strip.Size.X.Offset
	local pointerCenter = (pointer.AbsolutePosition.X + pointer.AbsoluteSize.X / 2 - strip.AbsolutePosition.X) / pixelScale
	local jitter = (math.random() * 2 - 1) * CARD_WIDTH * 0.35
	local winCenter = (WIN_INDEX - 1) * (CARD_WIDTH + CARD_GAP) + CARD_WIDTH / 2 + jitter
	local target = pointerCenter - winCenter
	local started = os.clock()
	local lastCard = -1
	while true do
		local alpha = math.clamp((os.clock() - started) / SPIN_SECONDS, 0, 1)
		local eased = 1 - (1 - alpha) ^ 4 -- fast start, long slow finish
		strip.Position = UDim2.fromOffset(target * eased, 0)
		local passing = math.floor((pointerCenter - strip.Position.X.Offset) / (CARD_WIDTH + CARD_GAP))
		if passing ~= lastCard then
			lastCard = passing
			pointer.Size = UDim2.new(0, 10, 1, 8) -- tick!
			UIKit.playSound("tick")
		else
			pointer.Size = UDim2.new(0, 6, 1, 8)
		end
		if alpha >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end

	-- reveal
	local rarity = GameConfig.getRarity(winner.rarity)
	local prize = strip:FindFirstChild("Card" .. WIN_INDEX)
	if prize then
		UIKit.pop(prize, 1.3)
	end
	title.Text = rarity.label .. "!"
	title.TextColor3 = rarity.color
	UIKit.pop(title, 1.5)
	if rarity.id == "legendary" or rarity.id == "epic" then
		UIKit.playSound("youWin")
	end
	if crate then
		subtitle.Text = result.isDuplicate and string.format("%s again - duplicate! +🎵 %d Notes back", winner.name, result.refund)
			or string.format("You got %s! Equip it in STYLE.", winner.name)
	else
		subtitle.Text = string.format("You got %s + 🎵 %d Notes%s", winner.name, result.notes, result.isDuplicate and " (duplicate bonus!)" or "")
	end
	local done = UIKit.button({ Text = "AWESOME!", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.78), Size = UDim2.fromOffset(260, 64), Parent = gui }, rarity.color)
	UIKit.pop(done, 1.3)
	done.Activated:Wait()
	gui:Destroy()
	return winner
end

return CrateUI
