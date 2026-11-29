-- In Coldridge Valley the arrow sent the player on with Senir's Observations (out of the valley to
-- Mountaineer Thalos) while Bring Back the Mug and A Refugee's Quandary were still in the log. A quest that
-- leads out of its step (task.leavesStep) now waits until the step's other quests in the log are handed in.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides()

local coldridge
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	if step.zone == "Dun Morogh: Coldridge Valley" then
		coldridge = step
	end
end
assert(coldridge, "the Coldridge Valley step exists")
local tasks = {}
for _, task in ipairs(coldridge.tasks) do
	if type(task) == "table" then tasks[task.questId] = task end
end
assert(tasks[282].leavesStep and tasks[420].leavesStep, "Senir's Observations leads out of Coldridge Valley")
for _, guide in pairs(addon.guides) do
	for _, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.leavesStep then
				assert(task.turninWaypoint, task.text .. " leads somewhere")
				local named = task.leavesStep == true
				for _, other in ipairs(guide.steps) do
					named = named or other.zone == task.leavesStep
				end
				assert(named, task.text .. " leaves a step of its guide: " .. tostring(task.leavesStep))
			end
		end
	end
end

UnitLevel = function() return 5 end
UnitRace = function() return "Dwarf", "Dwarf" end
UnitClass = function() return "Warrior", "WARRIOR" end
addon.state.db = {completedQuests = {[179] = true, [170] = true, [183] = true, [182] = true, [218] = true,
	[233] = true, [234] = true, [3364] = true}, completedOnceQuests = {}, skippedQuests = {}, guideRaces = {}}
GetRealZoneText = function() return "Dun Morogh" end
local log
GetNumQuestLogEntries = function() return #log end
-- 3.3.5 order: title, level, tag, suggested group, header, collapsed, complete, daily, quest ID.
GetQuestLogTitle = function(i) return log[i][1], 5, nil, 0, nil, nil, log[i][3], nil, log[i][2] end
GetNumQuestLeaderBoards = function() return 0 end
GetQuestLogLeaderBoard = function() return nil end
local time = 0
GetTime = function() time = time + 1 return time end

local function destinations()
	local found = {}
	for _, candidate in ipairs(addon.Waypoints.collectActionableWaypoints(coldridge)) do
		found[candidate.waypoint.text] = true
	end
	return found
end

log = {{"Senir's Observations", 282, 1}, {"Bring Back the Mug", 3365, 1}, {"A Refugee's Quandary", 3361}}
local found = destinations()
assert(not found["Mountaineer Thalos"], "Senir's Observations waits while the valley's quests are in the log")
assert(found["Nori Pridedrift"], "the arrow can still go to Nori Pridedrift with the mug")

log = {{"Senir's Observations", 282, 1}}
assert(destinations()["Mountaineer Thalos"], "with the valley done, Senir's Observations leads on")

-- Supplies to Tannok belongs to the next step (Kharanos) but is taken at the Coldridge tunnel.
local kharanos
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	for _, task in ipairs(step.tasks or {}) do
		if type(task) == "table" and task.questId == 2160 then kharanos = step end
	end
end
assert(kharanos and kharanos ~= coldridge, "Supplies to Tannok is in a later step")
addon.state.activeGuide = addon.guides.eastern_kingdoms
log = {{"Supplies to Tannok", 2160, 1}, {"A Refugee's Quandary", 3361}}
assert(not destinations()["Tannok Frosthammer"], "Supplies to Tannok waits for the valley's quests")
log = {{"Supplies to Tannok", 2160, 1}}
assert(destinations()["Tannok Frosthammer"], "with the valley done, the supplies go to Tannok")
log = {{"Supplies to Tannok", 2160, 1}, {"Stocking Jetsteam", 317}}
local inKharanos = {}
for _, candidate in ipairs(addon.Waypoints.collectActionableWaypoints(kharanos)) do
	inKharanos[candidate.waypoint.text] = true
end
assert(inKharanos["Tannok Frosthammer"], "in Kharanos the step's own quests do not hold the supplies back")

print("PASS: a quest out of a step waits until the step's quests in the log are handed in")
