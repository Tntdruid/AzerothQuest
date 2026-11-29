-- Every quest that can be completed needs a turn-in waypoint: "speak with" quests are complete as
-- soon as they are taken, so without one the tracker and arrow have nowhere to go. The Northrend
-- routes get theirs from Guides/NorthrendWaypoints.lua (tools/guides/build_northrend_waypoints.py).
local root = arg[1] or "."
LibStub = function(library)
	if library == "AceAddon-3.0" then return {NewAddon = function() return {} end} end
	return {}
end
dofile(root .. "/tools/load_addon.lua")(root)
for line in io.lines(root .. "/AzerothQuest.toc") do
	local guideFile = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if guideFile then assert(loadfile(root .. "/" .. guideFile))() end
end

-- Verified: the server has no finisher for these, so there is nothing to point to.
local noFinisher = {[10166] = "Whitebark's Memory has no quest ender on the server"}

local missing = {}
for guideId, guide in pairs(AzerothQuest.guides) do
	for stepIndex, step in ipairs(guide.steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId and not task.turninWaypoint and not noFinisher[task.questId] then
				missing[#missing + 1] = ("%s step %d: %s"):format(guideId, stepIndex, task.text)
			end
		end
	end
end
table.sort(missing)
assert(#missing == 0, "quests without a turn-in waypoint:\n  " .. table.concat(missing, "\n  "))
print("PASS: every guide quest, Northrend included, has a turn-in waypoint")
