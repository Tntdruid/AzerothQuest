-- A quest the guide does not list (Fire Brigade Practice, a Hallow's End quest) did not show in the tracker.
-- Quests in the log that no guide task covers are now listed below the guide quests, with their objectives
-- and kill button but no waypoint.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state

local inCombat = false
InCombatLockdown = function() return inCombat end
local blocked = {}
local function isProtected(frame)
	if frame.secure then return true end
	for _, child in ipairs(frame.children) do
		if isProtected(child) then return true end
	end
	return false
end
local PROTECTED = {Show = true, Hide = true, SetPoint = true, ClearAllPoints = true, SetHeight = true}
local function newFrame(parent, secure)
	local frame = {children = {}, secure = secure, height = 12, shown = false}
	if parent and parent.children then table.insert(parent.children, frame) end
	return setmetatable(frame, {__index = function(_, method)
		if not method:match("^%u") then
			return nil
		end
		return function(self, value)
			if PROTECTED[method] and inCombat and isProtected(self) then
				blocked[#blocked + 1] = method
				return
			end
			if method == "Show" then self.shown = true
			elseif method == "Hide" then self.shown = false
			elseif method == "IsShown" then return self.shown
			elseif method == "SetHeight" then self.height = value
			elseif method == "GetHeight" or method == "GetStringHeight" then return self.height
			elseif method == "SetText" then self.value = value
			elseif method == "GetText" then return self.value
			elseif method == "CreateFontString" or method == "CreateTexture" then return newFrame(self)
			end
		end
	end})
end
CreateFrame = function(_, name, parent, template)
	local frame = newFrame(parent, template and template:find("Secure", 1, true) ~= nil)
	if name then _G[name] = frame end
	return frame
end
UIParent = newFrame()
GameTooltip = newFrame()

SetMapToCurrentZone = function() end
GetPlayerMapPosition = function() return 0, 0 end
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitLevel = function() return 10 end
GetRealZoneText = function() return "Elwynn Forest" end
local log = {
	{title = "Fire Brigade Practice", id = 11360, objective = "Fires extinguished: 2/5", kind = "event"},
	{title = "The Fargodeep Mine", id = 62, objective = "Scout through the Fargodeep Mine", kind = "event"},
	{title = "Wanted: Kurzen", id = 99901, objective = "Kurzen Mercenary slain: 1/6", kind = "monster"},
}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(i) return log[i].title, 10, nil, 0, nil, nil, nil, nil, log[i].id end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function(_, i) return log[i].objective, log[i].kind, false end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}, trackerFull = false}
local fargodeep = {questId = 62, text = "The Fargodeep Mine (62)",
	objectiveWaypoint = {continent = 2, mapZone = "Elwynn Forest", text = "Fargodeep Mine", x = 40, y = 82}}
state.activeGuideId, state.activeGuide = "test", {steps = {{zone = "Elwynn Forest", questIds = {62}, tasks = {fargodeep}}}}
state.currentStep = 1

local function rows()
	local found = {}
	for _, row in ipairs(addon.Tracker.createTracker().rows) do
		if row.shown then found[#found + 1] = row end
	end
	return found
end
addon.Tracker.update()
local shown = rows()
local texts = {}
for index, row in ipairs(shown) do texts[index] = row.text.value or "" end
local all = table.concat(texts, "\n")
assert(texts[1]:find("Fargodeep", 1, true), "the guide quest comes first:\n" .. all)
local fire, wanted
for _, row in ipairs(shown) do
	if (row.text.value or ""):find("Fire Brigade Practice", 1, true) then fire = row end
	if (row.text.value or ""):find("Wanted: Kurzen", 1, true) then wanted = row end
end
assert(fire, "Fire Brigade Practice is listed although no guide has it:\n" .. all)
assert(fire.text.value:find("2/5", 1, true), "its progress is shown")
assert(not fire.waypoint, "without guide coordinates it has no waypoint")
assert(wanted and wanted.markButton and wanted.markButton.shown, "a kill objective gets the kill button")

-- The Water Bucket from the barrels gets a button while it is in the bags.
GetItemCount = function(item) return (item == 32971 or item == "item:32971") and 1 or 0 end
GetItemInfo = function(item) if item == 32971 or item == "item:32971" then return "Water Bucket" end end
addon.Tracker.update()
for _, row in ipairs(rows()) do
	if (row.text.value or ""):find("Fire Brigade Practice", 1, true) then fire = row end
end
assert(fire.itemButton and fire.itemButton.shown and fire.itemButton.itemName == "Water Bucket",
	"Fire Brigade Practice gets a Water Bucket button")

state.db.trackerFull = true
addon.Tracker.update()
for _, row in ipairs(rows()) do
	if (row.text.value or ""):find("Fire Brigade Practice", 1, true) then fire = row end
end
assert(fire.text.value:find("Fires extinguished: 2/5", 1, true), "the full view lists its objectives")
print("PASS: quests outside the guide are listed in the tracker, with item buttons, without a waypoint")
