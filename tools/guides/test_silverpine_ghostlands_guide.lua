-- Silverpine Forest and Ghostlands coverage for the Horde (levels 10-21), from the live server's quests.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
for line in io.lines(root .. "/AzerothQuest.toc") do
	local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if file then assert(loadfile(root .. "/" .. file))() end
end

local expected = {421, 6321, 6322, 6323, 6324, 422, 429, 430, 435, 449, 425, 428, 447, 3221, 423, 437, 477, 478, 481,
	482, 99, 424, 450, 452, 9189, 438, 439, 440, 441, 446, 448, 479, 443, 444, 460, 451, 461, 491, 493, 530, 516, 480,
	442, 9130, 9133, 9134, 9135, 9138, 9144, 9147, 9148, 9327, 9329, 9758, 9139, 9152, 9160, 9315, 9143, 9145, 9146,
	9150, 9157, 9274, 9149, 9174, 9140, 9155, 9158, 9163, 9192, 9207, 9159, 9171, 9173, 9175, 9161, 9162, 9166, 9169,
	9172, 9216, 9217, 9282, 9176, 9193, 9199, 9212, 9214, 9218, 9219, 9276, 9281, 9275, 9277, 9151, 9164, 9170, 9215,
	9220, 9877, 9156, 9167, 9328, 9811}
local excluded = {[11163] = "level 70 Undercover Sister"}

local found, steps = {}, 0
for _, step in ipairs(addon.guides.eastern_kingdoms.steps) do
	local zone = step.zone or ""
	if zone:find("^Silverpine Forest") or zone:find("^Ghostlands") then
		steps = steps + 1
		assert(step.races and step.races[1] == "Orc", zone .. " is a Horde step")
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" then
				assert(not found[task.questId], "quest in two steps: " .. task.questId)
				found[task.questId] = task
			end
		end
	end
end
assert(steps == 2, "Silverpine Forest and Ghostlands each have one Horde step")
for _, questId in ipairs(expected) do
	assert(found[questId], "Horde route lacks quest " .. questId)
end
for questId, reason in pairs(excluded) do
	assert(not found[questId], ("quest %d should stay out (%s)"):format(questId, reason))
end
-- The live loot table drops Crunchy Spider Legs only in Duskwood, so Culinary Crunch gets no objective there.
assert(not found[9171].objectiveWaypoint, "Culinary Crunch must not send Ghostlands players to Duskwood")
print("PASS: Silverpine Forest and Ghostlands cover every startable Horde quest")
