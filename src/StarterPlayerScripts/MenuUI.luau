-- Location: StarterPlayer > StarterPlayerScripts > MenuUI (ModuleScript)
-- Pop-up windows: SET LIST (pick a song), SHOP (buy), CUSTOMIZE (equip), LEADERBOARD, RESULTS, plus toasts.
-- Every window = colored glass body + gradient header bar + studs + red X, with chunky white 3D text.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SongData = require(ReplicatedStorage:WaitForChild("SongData"))
local MissionsPanel = require(script.Parent:WaitForChild("MissionsPanel"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local create = UIKit.create

local GOLD = Color3.fromRGB(255, 176, 0)
local BLUE = Color3.fromRGB(30, 140, 255)
local PURPLE = Color3.fromRGB(150, 70, 255)
local GREEN = Color3.fromRGB(30, 200, 100)
local PINK = Color3.fromRGB(255, 80, 180)
local ORANGE = Color3.fromRGB(255, 120, 30)
local RED = Color3.fromRGB(240, 50, 60)
local GREY = Color3.fromRGB(120, 120, 150)
local BODY_COLOR = Color3.fromRGB(64, 100, 240) -- bright glass blue behind every window
local CRATES_TAB = { id = "crates", label = "CRATES", icon = "🎁" }
local CARD_COLORS = { BLUE, PURPLE, PINK, ORANGE, GREEN }
local RANK_COLORS = { S = GOLD, A = GREEN, B = BLUE, C = PURPLE, D = RED }
local TOAST_SECONDS = 2.2

local MenuUI = {}
MenuUI.__index = MenuUI

function MenuUI.new(playerGui: PlayerGui, callbacks)
	local self = setmetatable({
		callbacks = callbacks,
		data = nil,
		windows = {},
		open = nil,
		tabs = { shop = "kits", customize = "kits" },
		toastToken = 0,
	}, MenuUI)
	self.gui = create("ScreenGui", {
		Name = "DrumMenu",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = playerGui,
	})
	self:_buildWindow("songs", "🎶 SET LIST", GOLD, callbacks.onLobby)
	self:_buildWindow("shop", "🛒 SHOP", BLUE)
	self:_buildWindow("customize", "🎨 CUSTOMIZE", PURPLE)
	self:_buildWindow("leaderboard", "🏆 WEEKLY TOP DRUMMERS", GREEN)
	self:_buildWindow("results", "⭐ RESULTS", GOLD, callbacks.onLobby)
	self:_buildWindow("missions", "📋 DAILY MISSIONS", PURPLE)
	self:_buildToast()
	return self
end

-- Window shell ------------------------------------------------------------------
function MenuUI:_buildWindow(id: string, title: string, color: Color3, onClose)
	local window = UIKit.panel({
		Name = id,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.54),
		Size = UDim2.fromScale(0.62, 0.72),
		Visible = false,
		Parent = self.gui,
	}, BODY_COLOR:Lerp(color, 0.15), true)
	create("UISizeConstraint", { MaxSize = Vector2.new(900, 640), Parent = window })
	local header = UIKit.panel({
		Name = "Header",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.62, 0.14),
		Parent = window,
	}, color, true)
	UIKit.label({ Text = title, Position = UDim2.fromScale(0.08, 0.12), Size = UDim2.fromScale(0.84, 0.76), Parent = header })
	local close = UIKit.button({
		Text = "X",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromScale(0.08, 0.11),
		ZIndex = 10, -- above the corner stud it sits on
		Parent = window,
	}, RED)
	create("UIAspectRatioConstraint", { AspectRatio = 1, Parent = close })
	close.Activated:Connect(function()
		if onClose then
			onClose()
		else
			self:close()
		end
	end)
	local body = create("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.04, 0.12),
		Size = UDim2.fromScale(0.92, 0.84),
		Parent = window,
	})
	self.windows[id] = { frame = window, body = body, color = color }
	return body
end

function MenuUI:_clear(body: Instance)
	for _, child in ipairs(body:GetChildren()) do
		child:Destroy()
	end
end

local function grid(body: Instance, top: number, cellHeight: number, columns: number): ScrollingFrame
	local scroller = create("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0, top),
		Size = UDim2.fromScale(1, 1 - top),
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Color3.new(1, 1, 1),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = body,
	})
	create("UIGridLayout", {
		CellSize = UDim2.new(1 / columns, -12, 0, cellHeight),
		CellPadding = UDim2.fromOffset(12, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = scroller,
	})
	create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = scroller })
	return scroller
end

local function pill(parent: Instance, text: string, color: Color3, position: UDim2, size: UDim2)
	local frame = create("Frame", { BackgroundColor3 = color, Position = position, Size = size, Parent = parent }, {
		UIKit.corner(0.5),
		UIKit.gradient(),
		UIKit.border(UIKit.INK, 2.5),
	})
	UIKit.label({ Text = text, Position = UDim2.fromScale(0.06, 0.12), Size = UDim2.fromScale(0.88, 0.76), Parent = frame })
	return frame
end

-- Songs --------------------------------------------------------------------------
-- Difficulty per song: what you last played it on (saved), or what you just picked here.
function MenuUI:_pickedDifficulty(songId: string): string
	self.picked = self.picked or {}
	local saved = self.data.songDifficulty and self.data.songDifficulty[songId]
	return self.picked[songId] or saved or SongData.DEFAULT_DIFFICULTY
end

-- A button that cycles EASY → NORMAL → HARD → EXPERT (locked tiers are skipped).
function MenuUI:_difficultyPicker(song, card: Instance)
	local difficulty = SongData.getDifficulty(self:_pickedDifficulty(song.id)) or SongData.Difficulties[2]
	local picker = UIKit.button({
		Text = difficulty.label .. " ▸",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(0.71, 0.5),
		Size = UDim2.fromScale(0.2, 0.46),
		Parent = card,
	}, Color3.fromRGB(table.unpack(difficulty.color)))
	picker.Activated:Connect(function()
		local list = SongData.Difficulties
		local index = table.find(list, difficulty) or 1
		for _ = 1, #list do
			index = index % #list + 1
			if self.data.level >= (list[index].unlockLevel or 1) then
				break
			end
		end
		self.picked = self.picked or {}
		self.picked[song.id] = list[index].id
		self:_renderSongs()
	end)
end

function MenuUI:_songCard(song, order: number, parent: Instance)
	local data = self.data
	local isLocked = data.level < song.unlockLevel
	local card = UIKit.panel({ LayoutOrder = order, Parent = parent }, isLocked and GREY or CARD_COLORS[(order - 1) % #CARD_COLORS + 1])
	UIKit.label({ Text = song.name, Position = UDim2.fromScale(0.05, 0.08), Size = UDim2.fromScale(0.45, 0.34), TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
	UIKit.label({
		Text = string.format("%s  •  %d BPM", song.genre, song.bpm),
		Position = UDim2.fromScale(0.05, 0.46),
		Size = UDim2.fromScale(0.45, 0.2),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	local best = data.bestScores[song.id]
	UIKit.label({
		Text = best and ("BEST " .. UIKit.formatNumber(best)) or "NEW!",
		Position = UDim2.fromScale(0.05, 0.7),
		Size = UDim2.fromScale(0.55, 0.2),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = GOLD,
		Parent = card,
	})
	if not isLocked then
		self:_difficultyPicker(song, card)
	end
	local button = UIKit.button({
		Text = isLocked and ("🔒 LV " .. song.unlockLevel) or "PLAY",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(0.95, 0.5),
		Size = UDim2.fromScale(0.22, 0.56),
		Parent = card,
	}, isLocked and GREY or GREEN)
	button.Activated:Connect(function()
		if isLocked then
			self:toast(string.format("Reach Level %d to play %s!", song.unlockLevel, song.name), RED)
		else
			self.callbacks.onPlaySong(song.id, self:_pickedDifficulty(song.id))
		end
	end)
end

-- TOUR: one button per venue across the top of the set list.
function MenuUI:_renderVenues(body: Instance)
	local strip = create("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0.13), Parent = body }, {
		create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0.02, 0), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local current = self.data.currentVenue or "garage"
	for order, venue in ipairs(GameConfig.Venues) do
		local isLocked = self.data.level < venue.unlockLevel
		local isHere = venue.id == current
		local text = isLocked and string.format("🔒 %s  LV %d", venue.name, venue.unlockLevel) or (venue.icon .. " " .. venue.name .. (isHere and "  ✓" or ""))
		local button = UIKit.button({ Text = text, LayoutOrder = order, Size = UDim2.fromScale(0.313, isHere and 1 or 0.85), Parent = strip }, isHere and GOLD or (isLocked and GREY or BLUE))
		button.Activated:Connect(function()
			if isLocked then
				self:toast(string.format("Reach Level %d to play %s!", venue.unlockLevel, venue.name), RED)
			elseif not isHere then
				self.callbacks.onVenue(venue.id)
			end
		end)
	end
end

function MenuUI:_renderSongs()
	local body = self.windows.songs.body
	self:_clear(body)
	self:_renderVenues(body)
	local list = grid(body, 0.16, 110, 1)
	for order, song in ipairs(GameConfig.Songs) do
		self:_songCard(song, order, list)
	end
end

-- Shop + customize ----------------------------------------------------------------
local function itemSwatch(item): Color3
	return item.shellColor or item.color or GREY
end

function MenuUI:_renderTabs(windowId: string, body: Instance)
	local bar = create("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0.13), Parent = body }, {
		create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0.02, 0), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local tabs = table.clone(GameConfig.ShopCategories)
	if windowId == "shop" then
		table.insert(tabs, CRATES_TAB)
	end
	for order, category in ipairs(tabs) do
		local isSelected = self.tabs[windowId] == category.id
		local tab = UIKit.button({
			Text = category.icon .. " " .. category.label,
			LayoutOrder = order,
			Size = UDim2.fromScale(0.98 / #tabs - 0.02, isSelected and 1 or 0.85),
			Parent = bar,
		}, isSelected and self.windows[windowId].color or GREY)
		tab.Activated:Connect(function()
			self.tabs[windowId] = category.id
			self:_renderItems(windowId)
		end)
	end
end

function MenuUI:_itemButton(windowId: string, category, item, owned: boolean, equipped: boolean)
	local data = self.data
	if windowId == "customize" then
		if equipped then
			return "EQUIPPED", GREY, nil
		end
		return "EQUIP", GREEN, function()
			self.callbacks.onEquip(category.id, item.id)
		end
	end
	if owned then
		return "OWNED ✓", GREY, nil
	end
	if data.level < item.unlockLevel then
		return "🔒 LV " .. item.unlockLevel, GREY, function()
			self:toast(string.format("Reach Level %d to unlock %s.", item.unlockLevel, item.name), RED)
		end
	end
	if item.price == nil then
		return "🎁 CRATES ONLY", GREY, function()
			self.tabs[windowId] = CRATES_TAB.id
			self:_renderItems(windowId)
		end
	end
	return "🎵 " .. UIKit.formatNumber(item.price), GREEN, function()
		self.callbacks.onBuy(category.id, item.id)
	end
end

function MenuUI:_itemCard(windowId: string, category, item, order: number, parent: Instance)
	local data = self.data
	local owned = data[category.owned][item.id] == true
	local equipped = data[category.equipped] == item.id
	local card = UIKit.panel({ LayoutOrder = order, Parent = parent }, CARD_COLORS[(order - 1) % #CARD_COLORS + 1], true)
	create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = itemSwatch(item),
		Position = UDim2.fromScale(0.5, 0.07),
		Size = UDim2.fromScale(0.3, 0.3),
		Parent = card,
	}, { UIKit.corner(1), UIKit.border(Color3.new(1, 1, 1), 3), create("UIAspectRatioConstraint", { AspectRatio = 1 }) })
	UIKit.label({ Text = item.name, Position = UDim2.fromScale(0.06, 0.4), Size = UDim2.fromScale(0.88, 0.16), Parent = card })
	local rarity = item.rarity and GameConfig.getRarity(item.rarity)
	UIKit.label({ Text = rarity and rarity.label or (item.description or ""), TextColor3 = rarity and rarity.color or nil, Position = UDim2.fromScale(0.06, 0.57), Size = UDim2.fromScale(0.88, 0.11), Parent = card })
	local text, color, onClick = self:_itemButton(windowId, category, item, owned, equipped)
	local button = UIKit.button({
		Text = text,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.94),
		Size = UDim2.fromScale(0.82, 0.2),
		Parent = card,
	}, color)
	if onClick then
		button.Activated:Connect(onClick)
	end
end

-- One shop crate: icon, price, the exact odds the server rolls with, and OPEN.
function MenuUI:_crateCard(crate, order: number, parent: Instance)
	local card = UIKit.panel({ LayoutOrder = order, Parent = parent }, crate.color, true)
	UIKit.label({ Text = crate.icon, Position = UDim2.fromScale(0.3, 0.02), Size = UDim2.fromScale(0.4, 0.2), Parent = card })
	UIKit.label({ Text = crate.name, Position = UDim2.fromScale(0.05, 0.22), Size = UDim2.fromScale(0.9, 0.12), Parent = card })
	local lines = {}
	for _, rarity in ipairs(GameConfig.Rarities) do
		local chance = crate.odds[rarity.id] or 0
		if chance > 0 then
			table.insert(lines, string.format('<font color="#%s">%s %s%%</font>', rarity.color:ToHex(), rarity.label, tostring(chance)))
		end
	end
	UIKit.label({ Text = table.concat(lines, "  "), RichText = true, TextWrapped = true, Position = UDim2.fromScale(0.05, 0.36), Size = UDim2.fromScale(0.9, 0.3), Parent = card })
	local isLocked = self.data.level < crate.unlockLevel
	local button = UIKit.button({
		Text = isLocked and ("🔒 LV " .. crate.unlockLevel) or ("OPEN 🎵 " .. UIKit.formatNumber(crate.price)),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.94),
		Size = UDim2.fromScale(0.86, 0.2),
		Parent = card,
	}, isLocked and GREY or GREEN)
	button.Activated:Connect(function()
		if isLocked then
			self:toast(string.format("Reach Level %d to open the %s.", crate.unlockLevel, crate.name), RED)
		elseif self.data.notes < crate.price then
			self:toast(string.format("You need %d more Notes.", crate.price - self.data.notes), RED)
		else
			self.callbacks.onOpenCrate(crate.id)
		end
	end)
end

function MenuUI:_renderItems(windowId: string)
	if not self.data then
		return
	end
	local body = self.windows[windowId].body
	self:_clear(body)
	self:_renderTabs(windowId, body)
	if self.tabs[windowId] == CRATES_TAB.id then
		local crates = grid(body, 0.16, 230, 3)
		for order, crate in ipairs(GameConfig.Crates) do
			self:_crateCard(crate, order, crates)
		end
		UIKit.label({ Text = "Legendaries only drop from crates. Duplicates give back half the price.", LayoutOrder = 99, Size = UDim2.new(1, 0, 0, 40), Parent = crates })
		return
	end
	local category = GameConfig.getCategory(self.tabs[windowId])
	local list = grid(body, 0.16, 210, 3)
	local order = 0
	for _, item in ipairs(category.list) do
		local owned = self.data[category.owned][item.id] == true
		if windowId == "shop" or owned then
			order += 1
			self:_itemCard(windowId, category, item, order, list)
		end
	end
	if order == 0 then
		UIKit.label({ Text = "Nothing here yet - visit the SHOP!", Size = UDim2.fromScale(1, 0.12), Parent = list })
	end
end

-- Leaderboard --------------------------------------------------------------------
local function boardColumn(body: Instance, title: string, list, suffix: string, x: number)
	UIKit.label({ Text = title, Position = UDim2.fromScale(x, 0.08), Size = UDim2.fromScale(0.48, 0.09), Parent = body })
	local column = create("Frame", { BackgroundTransparency = 1, Position = UDim2.fromScale(x, 0.19), Size = UDim2.fromScale(0.48, 0.81), Parent = body })
	if #list == 0 then
		UIKit.label({ Text = "No scores yet - play a song!", Position = UDim2.fromScale(0, 0.3), Size = UDim2.fromScale(1, 0.1), Parent = column })
		return
	end
	local rows = grid(column, 0, 40, 1)
	for index, entry in ipairs(list) do
		local row = create("Frame", { BackgroundColor3 = index == 1 and GOLD or CARD_COLORS[(index - 1) % #CARD_COLORS + 1], LayoutOrder = index, Parent = rows }, {
			UIKit.corner(0.3),
			UIKit.gradient(),
			UIKit.border(UIKit.INK, 2.5),
		})
		UIKit.label({ Text = "#" .. entry.rank, Position = UDim2.fromScale(0.02, 0.12), Size = UDim2.fromScale(0.14, 0.76), Parent = row })
		UIKit.label({ Text = entry.name, Position = UDim2.fromScale(0.18, 0.12), Size = UDim2.fromScale(0.46, 0.76), TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
		UIKit.label({ Text = UIKit.formatNumber(entry.value) .. suffix, Position = UDim2.fromScale(0.64, 0.12), Size = UDim2.fromScale(0.33, 0.76), TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
	end
end

-- boards = { xp = {...}, score = {...}, resetsIn = seconds }
function MenuUI:showLeaderboard(boards)
	local body = self.windows.leaderboard.body
	self:_clear(body)
	local resetsIn = boards.resetsIn or 0
	UIKit.label({
		Text = string.format("Resets in %dd %dh  •  Top 3 XP get the lobby podium!", resetsIn // 86400, resetsIn % 86400 // 3600),
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 0.07),
		Parent = body,
	})
	boardColumn(body, "⭐ XP EARNED", boards.xp or {}, " XP", 0)
	boardColumn(body, "🔥 TOP SCORE", boards.score or {}, "", 0.52)
end

-- Results ------------------------------------------------------------------------
function MenuUI:showResults(result)
	local body = self.windows.results.body
	self:_clear(body)
	UIKit.label({ Text = result.rank, Position = UDim2.fromScale(0.02, 0.02), Size = UDim2.fromScale(0.3, 0.42), TextColor3 = RANK_COLORS[result.rank] or GOLD, Parent = body })
	UIKit.label({ Text = result.songName .. (result.difficulty and ("  •  " .. result.difficulty) or ""), Position = UDim2.fromScale(0.36, 0.03), Size = UDim2.fromScale(0.62, 0.12), TextXAlignment = Enum.TextXAlignment.Left, Parent = body })
	UIKit.label({ Text = UIKit.formatNumber(result.score), Position = UDim2.fromScale(0.36, 0.16), Size = UDim2.fromScale(0.62, 0.18), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD, Parent = body })
	UIKit.label({
		Text = string.format("%d%% ACCURACY  •  %d MAX COMBO", math.floor(result.accuracy * 100 + 0.5), result.maxCombo),
		Position = UDim2.fromScale(0.36, 0.35),
		Size = UDim2.fromScale(0.62, 0.09),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = body,
	})
	pill(body, "+" .. UIKit.formatNumber(result.xp) .. " XP", BLUE, UDim2.fromScale(0.08, 0.5), UDim2.fromScale(0.38, 0.13))
	pill(body, "+🎵 " .. UIKit.formatNumber(result.notes), GOLD, UDim2.fromScale(0.54, 0.5), UDim2.fromScale(0.38, 0.13))
	if result.isNewBest then
		pill(body, "⭐ NEW RECORD!", PINK, UDim2.fromScale(0.08, 0.66), UDim2.fromScale(0.38, 0.11))
	end
	if result.leveledUp then
		pill(body, "⬆ LEVEL " .. result.level .. "!", PURPLE, UDim2.fromScale(0.54, 0.66), UDim2.fromScale(0.38, 0.11))
	end
	local actions = {
		{ "PLAY AGAIN", GREEN, self.callbacks.onPlayAgain },
		{ "SET LIST", BLUE, self.callbacks.onSetList },
		{ "🏠 LOBBY", ORANGE, self.callbacks.onLobby },
	}
	for index, action in ipairs(actions) do
		local button = UIKit.button({ Text = action[1], Position = UDim2.fromScale(0.02 + (index - 1) * 0.33, 0.83), Size = UDim2.fromScale(0.3, 0.15), Parent = body }, action[2])
		button.Activated:Connect(action[3])
	end
	self:openWindow("results")
end

-- Toast ------------------------------------------------------------------------------
function MenuUI:_buildToast()
	self.toastLabel = UIKit.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.92),
		Size = UDim2.fromScale(0.6, 0.065),
		Visible = false,
		Parent = self.gui,
	})
end

-- color tints the toast's outline; the text stays white.
function MenuUI:toast(text: string, color: Color3?)
	self.toastToken += 1
	local token = self.toastToken
	local label = self.toastLabel
	label.Text = text
	label.TextColor3 = color or GOLD
	UIKit.setOpaque(label)
	label.Visible = true
	UIKit.pop(label, 1.2)
	task.delay(TOAST_SECONDS, function()
		if self.toastToken == token then
			UIKit.fade(label, 1, 0.4)
		end
	end)
end

-- Opening / closing ----------------------------------------------------------------
function MenuUI:openWindow(id: string)
	for windowId, window in pairs(self.windows) do
		window.frame.Visible = windowId == id
	end
	self.open = id
	if id == "songs" then
		self:_renderSongs()
	elseif id == "shop" or id == "customize" then
		self:_renderItems(id)
	elseif id == "missions" then
		MissionsPanel.render(self.windows.missions.body, self.data, self.callbacks.onClaimMission)
	end
	UIKit.pop(self.windows[id].frame, 0.85)
end

function MenuUI:close()
	for _, window in pairs(self.windows) do
		window.frame.Visible = false
	end
	self.open = nil
end

function MenuUI:isOpen(): boolean
	return self.open ~= nil
end

function MenuUI:render(data)
	self.data = data
	if self.open == "songs" then
		self:_renderSongs()
	elseif self.open == "shop" or self.open == "customize" then
		self:_renderItems(self.open)
	elseif self.open == "missions" then
		MissionsPanel.render(self.windows.missions.body, data, self.callbacks.onClaimMission)
	end
end

return MenuUI
