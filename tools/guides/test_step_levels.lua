-- A step must be reachable at the levels of its own quests: expiresAtLevel hides it from that level on,
-- so it must lie above the step's minLevel and above every required quest's minLevel. All Duskwood
-- steps once expired at 25 while their quests ran to level 30, and two of them could never be chosen.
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

local problems = {}
for guideId, guide in pairs(AzerothQuest.guides) do
	for index, step in ipairs(guide.steps) do
		local name = ("%s step %d (%s)"):format(guideId, index, step.zone or "?")
		if step.minLevel and step.maxLevel and step.minLevel > step.maxLevel then
			problems[#problems + 1] = name .. ": minLevel above maxLevel"
		end
		if step.expiresAtLevel then
			if step.minLevel and step.minLevel >= step.expiresAtLevel then
				problems[#problems + 1] = name .. ": expires before it can start"
			end
			for _, task in ipairs(step.tasks or {}) do
				if type(task) == "table" and not task.optional and task.minLevel and task.minLevel >= step.expiresAtLevel then
					problems[#problems + 1] = ("%s: expires before %s can be taken"):format(name, task.text)
				end
			end
		end
	end
end
table.sort(problems)
assert(#problems == 0, "unreachable guide steps:\n  " .. table.concat(problems, "\n  "))
print("PASS: every guide step is reachable at the levels of its quests")
