-- In Westfall the tracker showed Stormpike's Delivery, a Loch Modan step's quest to hand in in Loch Modan, in full
-- at the top as the one to do next. Another step's quest for another zone now comes after the step's own, and
-- is never shown as the next thing to do.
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
GetPlayerMapPosition = function() return 0.56, 0.47 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Westfall" end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitLevel = function() return 11 end
GetRealZoneText = function() return "Westfall" end
local log = {{"Stormpike's Delivery", 353, 1}}
GetNumQuestLogEntries = function() return #log end
GetQuestLogTitle = function(index) return log[index][1], 11, nil, 0, nil, nil, log[index][3], nil, log[index][2] end
GetNumQuestLeaderBoards = function() return 0 end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}, trackerFull = false}
local function place(zone, text) return {continent = 2, mapZone = zone, text = text, x = 50, y = 50} end
local delivery = {questId = 353, text = "Stormpike's Delivery (353)", minLevel = 10,
	pickupWaypoint = place("Stormwind City", "Grimand Elmore"), turninWaypoint = place("Loch Modan", "Mountaineer Stormpike")}
state.activeGuideId, state.activeGuide = "test", {steps = {
	{zone = "Westfall", questIds = {9}, tasks = {{questId = 9, text = "The Killing Fields (9)", minLevel = 8,
		pickupWaypoint = place("Westfall", "Farmer Furlbrow"), turninWaypoint = place("Westfall", "Farmer Furlbrow")}}},
	{zone = "Loch Modan", questIds = {353}, tasks = {delivery}},
}}
state.currentStep = 1

addon.Tracker.update()
local first
for _, row in ipairs(addon.Tracker.createTracker().rows) do
	if row.shown and (row.text.value or ""):find("Stormpike's Delivery", 1, true) then first = row end
end
assert(first, "Stormpike's Delivery is listed")
assert(not first.text.value:find("Turn in to", 1, true), "but not in full as the next thing to do: " .. first.text.value)
print("PASS: another step's quest for another zone is not the tracker's next thing to do")
