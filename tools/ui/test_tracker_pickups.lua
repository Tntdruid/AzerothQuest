-- In Kharanos with nothing in the quest log the tracker only said "No guide quests in your quest log." and never
-- told the player to pick up Frostmane Hold or Operation Recombobulation. The nearest quests of the step to pick
-- up in the player's zone are now listed, three at most, with a waypoint to click.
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
GetPlayerMapPosition = function() return 0.4673, 0.5383 end
GetCurrentMapContinent = function() return 2 end
GetCurrentMapZone = function() return 1 end
GetMapZones = function() return "Dun Morogh" end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitLevel = function() return 7 end
GetRealZoneText = function() return "Dun Morogh" end
GetNumQuestLogEntries = function() return 0 end
state.db = {completedQuests = {}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}, guideSteps = {},
	knownFlightPaths = {}, trackerFull = false}
local function place(text, x, y, zone)
	return {continent = 2, mapZone = zone or "Dun Morogh", text = text, x = x, y = y}
end
local function task(questId, title, giver, x, y, extra)
	local result = {questId = questId, text = ("%s (%d)"):format(title, questId), minLevel = 5,
		pickupWaypoint = place(giver, x, y), turninWaypoint = place(giver, x, y)}
	for key, value in pairs(extra or {}) do result[key] = value end
	return result
end
local tasks = {
	task(287, "Frostmane Hold", "Senir Whitebeard", 46.73, 53.83),
	task(412, "Operation Recombobulation", "Razzle Sprysprocket", 45.85, 49.37),
	task(400, "Tools for Steelgrill", "Tharek Blackstone", 46.02, 51.68),
	task(317, "Stocking Jetsteam", "Pilot Bellowfiz", 49.43, 48.41),
	task(9999, "A Far Away Errand", "Someone", 80, 80, {optional = true}),
	task(9998, "In Ironforge", "Somebody", 50, 50, {pickupWaypoint = place("Somebody", 50, 50, "Ironforge")}),
}
local questIds = {}
for index, entry in ipairs(tasks) do questIds[index] = entry.questId end
state.activeGuideId, state.activeGuide = "test", {steps = {{zone = "Dun Morogh", questIds = questIds, tasks = tasks}}}
state.currentStep = 1

addon.Tracker.update()
local texts = {}
for _, row in ipairs(addon.Tracker.createTracker().rows) do
	if row.shown then texts[#texts + 1] = row.text.value or "" end
end
local all = table.concat(texts, "\n")
local function position(title)
	for index, text in ipairs(texts) do
		if text:find(title, 1, true) then return index end
	end
end
assert(position("Pick up:|r Frostmane Hold"), "Frostmane Hold is offered to pick up:\n" .. all)
assert(position("Operation Recombobulation") and position("Tools for Steelgrill"), "the nearest three are listed:\n" .. all)
assert(position("Frostmane Hold") < position("Tools for Steelgrill") and position("Tools for Steelgrill") < position("Operation Recombobulation"),
	"nearest first:\n" .. all)
assert(not position("Stocking Jetsteam"), "no more than three:\n" .. all)
assert(not position("A Far Away Errand") and not position("In Ironforge"), "optional and other-zone quests are left out:\n" .. all)

-- A quest starter in the bags for a quest of another step: A Mangled Journal (Williden's Journal, Un'Goro Crater)
-- looted while the guide stood elsewhere got no button. It is listed first, with the guide's title.
local journal = {questId = 3884, text = "Williden's Journal (3884)", minLevel = 5, startItem = "A Mangled Journal",
	startItemId = 11116, randomDrop = true, pickupWaypoint = place("A Mangled Journal", 57, 51, "Un'Goro Crater")}
table.insert(state.activeGuide.steps, {zone = "Un'Goro Crater", questIds = {3884}, tasks = {journal}})
addon.QuestItems.GetLootedQuestStarterItems = function()
	return {{itemId = 11116, itemName = "A Mangled Journal"}, {itemId = 4444, itemName = "Old Letter", questId = 777,
		questName = "An Old Letter"}, {itemId = 5555, itemName = "Done Letter", questId = 287}}
end
state.db.completedQuests[287] = nil
addon.QuestState.isQuestSatisfied = (function(original)
	return function(questId) return questId == 287 or original(questId) end
end)(addon.QuestState.isQuestSatisfied)
addon.Tracker.update()
texts = {}
for _, row in ipairs(addon.Tracker.createTracker().rows) do
	if row.shown then texts[#texts + 1] = row.text.value or "" end
end
all = table.concat(texts, "\n")
assert(position("Use:|r A Mangled Journal  |cff8b9299to start Williden's Journal"), "the journal gets a button:\n" .. all)
assert(position("Use:|r Old Letter  |cff8b9299to start An Old Letter"), "a starter outside the guide too:\n" .. all)
assert(not position("Done Letter"), "not for a quest already done:\n" .. all)
print("PASS: the tracker lists the nearest quests to pick up")
