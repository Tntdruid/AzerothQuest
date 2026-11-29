-- Objective spots from the server's spawns (QUEST_OBJECTIVE_SPOTS): a rare at one of several places gets them all,
-- and objectives in different places a spot each where the guide had one for all of them.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end
addon:FinalizeGuides()
local function find(questId)
	for _, guide in pairs(addon.guides) do
		for _, step in ipairs(guide.steps) do
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and task.questId == questId then return task end
			end
		end
	end
end
-- Baron Vardus (Baron's Demise) is at one of four places in Alterac.
local baron = find(523)
local places = 0
for _, destination in ipairs(baron.objectiveWaypoints or {}) do
	if destination.objectiveText == "Head of Baron Vardus" then places = places + 1 end
end
assert(places == 4, "Baron Vardus' four places, got " .. places)
assert(baron.notice and baron.notice:find("found in 4 places", 1, true), "and the quest says so")
-- The Totem of Infliction: ghoul fangs at Raven Hill, spider venom by Sven, skeleton fingers at Tranquil Gardens.
local totem = find(101)
local zones = {}
for _, destination in ipairs(totem.objectiveWaypoints) do zones[destination.objectiveText] = destination.waypoint.x end
assert(zones["Ghoul Fang"] and zones["Skeleton Finger"] and zones["Skeleton Finger"] > 70 and zones["Ghoul Fang"] < 30,
	"a spot for each objective of The Totem of Infliction")
-- A guide's own spots for several objectives stay: The Relics of Wakening's four chests.
local relics = find(483)
assert(#relics.objectiveWaypoints == 4 and relics.objectiveWaypoints[1].objectiveText == "Chest of the Raven Claw",
	"hand-placed objective spots are kept")
-- A quest NPC walking a long route says so: Old Murk-Eye along Westfall's coast. The Forsaken Courier's quest
-- names him in its own notice already, so no second note is added.
local murkEye = find(104)
assert(murkEye.notice and murkEye.notice:find("Old Murk-Eye walks a route", 1, true), tostring(murkEye.notice))
local courier = find(658)
local _, count = courier.notice:gsub("Forsaken Courier", "")
assert(count == 1, "one note on the Forsaken Courier: " .. courier.notice)
-- Creatures spread over several groups get a spot in each, so the arrow takes the nearest: Harvest Watchers stand
-- in four fields of Westfall, and the guide had one.
local watchers = 0
for _, spot in ipairs(AzerothQuest.QUEST_OBJECTIVE_SPOTS[9] or {}) do
	if spot[1] == "Harvest Watcher" then watchers = watchers + 1 end
end
assert(watchers >= 3, "Harvest Watchers in their groups: " .. watchers)
print("PASS: objective spots from the server's spawns are added at load")
