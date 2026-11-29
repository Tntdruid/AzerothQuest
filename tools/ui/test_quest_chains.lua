-- /aq chain and the tracker's chain line: Gather Rot Blossoms is 7 of the 15 quests from The Hermit to Bride of the
-- Embalmer (as Wowhead lists the series), and Juice Delivery after it goes back to Abercrombie.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
assert(addon.QuestChains, "QuestChains.lua is in the TOC")
addon.state.db = {questLevelLead = 2, completedQuests = {[165] = true, [148] = true}, completedOnceQuests = {},
	skippedQuests = {}, guideRaces = {}}
addon:FinalizeGuides()
addon.state.activeGuide = addon.guides.eastern_kingdoms
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Hunter", "HUNTER" end
UnitLevel = function() return 23 end
GetNumQuestLogEntries = function() return 0 end

-- A previous quest in a negative exclusive group counts only with its whole group rewarded: Lucien gave no Liquid
-- Stone (715) after Gyro... What? (714) alone, as group -734 also holds Study of the Elements: Rock (712).
local function liquidStone()
	for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId == 715 then return task end
		end
	end
end
local needs = {}
for _, questId in ipairs(liquidStone().prerequisiteQuestIds) do needs[questId] = true end
assert(needs[712] and needs[714], "Liquid Stone waits for both quests of the group")
addon.state.db.completedQuests[714] = true
assert(not addon.QuestState.areTaskPrerequisitesMet(liquidStone()), "714 alone is not enough")
addon.state.db.completedQuests[712] = true
assert(addon.QuestState.areTaskPrerequisitesMet(liquidStone()), "with both it opens")
addon.state.db.completedQuests[712], addon.state.db.completedQuests[714] = nil, nil

local chain, position = addon.QuestChains.getChain(156)
local expected = {165, 148, 149, 154, 157, 158, 156, 159, 133, 134, 160, 251, 401, 252, 253}
assert(#chain == #expected, "fifteen quests, got " .. #chain)
for index, questId in ipairs(expected) do
	assert(chain[index].questId == questId, ("link %d is %d, got %d"):format(index, questId, chain[index].questId))
end
assert(position == 7, "Gather Rot Blossoms is the seventh")
assert(addon.QuestChains.describeNext(156) == "Chain 7/15, next: Juice Delivery > Abercrombie (Duskwood)",
	addon.QuestChains.describeNext(156))
assert(addon.QuestChains.describeNext(253) == "Chain 15/15: the last quest.")

local printed = {}
addon.Print = function(_, message) printed[#printed + 1] = message end
addon.QuestChains.print(156)
assert(#printed == 16 and printed[1]:find("The Hermit to Bride of the Embalmer, 15 quests", 1, true), printed[1])
assert(printed[2]:find("done", 1, true) and printed[8]:find(">", 1, true), "states and the current quest marked")
-- The window: one clickable line per quest, the click sets the waypoint for what is left to do.
local widgets, waypointSet = {}, nil
local function widget(kind)
	local w = {kind = kind, children = {}}
	setmetatable(w, {__index = function(_, method)
		return function(self, value, extra)
			if method == "SetText" then self.text = value
			elseif method == "SetCallback" then
				local callbacks = rawget(self, "callbacks") or {}
				callbacks[value] = extra
				rawset(self, "callbacks", callbacks)
			elseif method == "AddChild" then table.insert(self.children, value)
			elseif method == "ReleaseChildren" then self.children = {}
			end
		end
	end})
	widgets[#widgets + 1] = w
	return w
end
local libStub = LibStub
LibStub = function(name) if name == "AceGUI-3.0" then return {Create = function(_, kind) return widget(kind) end} end
	return libStub(name) end
GameFontHighlight = {}
addon.SetWaypoint = function(_, waypoint) waypointSet = waypoint end
addon.state.db.completedQuests[149] = nil
addon.QuestChains.show(156)
LibStub = libStub
local scroll
for _, w in ipairs(widgets) do if w.kind == "ScrollFrame" then scroll = w end end
local lines = {}
for _, child in ipairs(scroll.children) do if child.kind == "InteractiveLabel" then lines[#lines + 1] = child end end
assert(#lines == 15, "a line per quest")
assert(lines[7].text:find("Gather Rot Blossoms", 1, true) and lines[7].text:find("> ", 1, true), lines[7].text)
assert(not (rawget(lines[1], "callbacks") and lines[1].callbacks.OnClick), "nothing to click for a quest that is done")
lines[3].callbacks.OnClick()
assert(waypointSet and waypointSet.text == "Madame Eva", "Ghost Hair Thread: its giver, " .. tostring(waypointSet and waypointSet.text))
print("PASS: quest chains are read from the guide in order, with the next link's destination")
