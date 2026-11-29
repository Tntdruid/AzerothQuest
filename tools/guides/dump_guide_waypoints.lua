-- Prints every guide quest's pickup and turn-in waypoint as tab-separated lines for
-- tools/guides/check_server_waypoints.py.
-- Usage (from the AzerothQuest root): lua tools/guides/dump_guide_waypoints.lua
LibStub = function(library)
	if library == "AceAddon-3.0" then return {NewAddon = function() return {} end} end
	return {}
end
dofile("tools/load_addon.lua")(".")
local addon = AzerothQuest
for line in io.lines("AzerothQuest.toc") do
	local guideFile = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if guideFile then assert(loadfile(guideFile))() end
end

local guideIds = {}
for guideId in pairs(addon.guides) do guideIds[#guideIds + 1] = guideId end
table.sort(guideIds)
local seen = {}
for _, guideId in ipairs(guideIds) do
	for stepIndex, step in ipairs(addon.guides[guideId].steps) do
		for _, task in ipairs(step.tasks or {}) do
			if type(task) == "table" and task.questId and not seen[task] then
				seen[task] = true
				local itemStart = (task.startItemId or task.pickupHint) and "item" or ""
				for _, entry in ipairs({{"pickup", task.pickupWaypoint}, {"turnin", task.turninWaypoint}}) do
					local waypoint = entry[2]
					if waypoint and waypoint.x and waypoint.mapZone then
						print(table.concat({guideId, stepIndex, step.zone or "?", task.questId, task.text, entry[1],
							waypoint.mapZone, waypoint.x, waypoint.y, waypoint.text or "", itemStart}, "\t"))
					end
				end
			end
		end
	end
end
