-- Searing Gorge and Blasted Lands coverage for both factions, from the live server's quests in both zones.
-- Every startable quest is in one step per faction; the excluded ones are listed with their reason.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local searing = {4449, 4450, 4451, 3441, 3442, 3443, 3452, 3453, 3454, 3462, 3463, 3481, 7728, 7729, 7702, 7723, 7724,
	7727, 7701, 7704, 7722}
local blasted = {2581, 2582, 2583, 2584, 2585, 2586, 2601, 2602, 2603, 2604, 2521, 2522, 3501, 3502, 2801, 2681, 2702,
	2701, 2721, 2743, 2744, 3627, 3628, 10259}
local expected = {alliance = {3181, 3182, 3367, 3368, 3372, 3566, 2783, 1395}, horde = {2784, 2621}}
for _, list in ipairs({searing, blasted}) do
	for _, questId in ipairs(list) do
		table.insert(expected.alliance, questId)
		table.insert(expected.horde, questId)
	end
end
local excluded = {
	[7736] = "repeatable Thorium Brotherhood reputation turn-in", [8241] = "repeatable reputation turn-in",
	[8242] = "repeatable reputation turn-in", [7737] = "repeatable reputation turn-in", [13662] = "repeatable reputation turn-in",
	[3377] = "Prayer to Elune: a short talk among level 50 elites for 675 XP; its follow-up goes to Darnassus",
	[3378] = "Prayer to Elune: turned in at Darnassus, in Kalimdor",
}

local found = {}
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	local zone = step.zone or ""
	if zone:find("^Searing Gorge") or zone:find("^Blasted Lands") then
		local faction = step.races and step.races[1] == "Human" and "alliance" or "horde"
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				assert(not found[faction .. task.questId], "quest in two steps: " .. task.questId)
				found[faction .. task.questId] = task
			end
		end
	end
end
for faction, list in pairs(expected) do
	for _, questId in ipairs(list) do
		assert(found[faction .. questId], ("%s route lacks quest %d"):format(faction, questId))
	end
end
for questId, reason in pairs(excluded) do
	assert(not found["alliance" .. questId] and not found["horde" .. questId], ("quest %d should stay out (%s)"):format(questId, reason))
end
-- Escort and summoned-spirit quests point to the NPC, since their objects have no spawn of their own.
assert(found.alliance3367.objectiveWaypoint and found.alliance3367.turninWaypoint, "Suntara Stones needs its escort waypoints")
assert(found.horde2721.turninWaypoint.mapZone == "Blasted Lands", "the Spirit of Kirith rises in the Blasted Lands")
-- mod-individual-progression opens the Dark Portal with Into the Breach; Proudwell is phased, so it is optional.
assert(found.alliance10259.optional and found.alliance10259.notice:find("Dark Portal", 1, true),
	"Into the Breach explains that it opens the Dark Portal on this server")
print("PASS: Searing Gorge and Blasted Lands cover every startable quest for both factions")
