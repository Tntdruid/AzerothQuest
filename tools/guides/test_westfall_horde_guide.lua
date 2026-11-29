local scriptPath = debug.getinfo(1, "S").source:sub(2)
local scriptDirectory = scriptPath:match("^(.*)[/\\]") or "."
local projectRoot = scriptDirectory .. "/../.."
local root = arg[1] or projectRoot
if not io.open(root .. "/Guides/Westfall.lua", "r") then
	root = projectRoot
end
local registeredGuideId
local registeredSteps

AzerothQuest = {
	RegisterGuideSection = function(_, guideId, steps)
		registeredGuideId = guideId
		registeredSteps = steps
	end,
}

assert(loadfile(root .. "/Guides/Westfall.lua"))()
assert(registeredGuideId == "eastern_kingdoms", "Westfall must remain in the Eastern Kingdoms guide")
assert(#registeredSteps == 5, "expected four Alliance steps and one Horde notice")

local allianceRaces = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}
local hordeRaces = {"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}
for index = 1, 4 do
	local expectedRaces = index == 2 and {"Human"} or allianceRaces
	local step = registeredSteps[index]
	assert(#step.races == #expectedRaces, "unexpected race gate on Westfall step " .. index)
	for raceIndex, race in ipairs(expectedRaces) do
		assert(step.races[raceIndex] == race, "unexpected race on Westfall step " .. index)
	end
end

local hordeStep = registeredSteps[5]
assert(hordeStep.factionNotice, "the legacy notice slot must be marked as a non-route template")
assert(not hordeStep.zone, "the notice template must not be tied to one zone")
assert(not hordeStep.questIds and not hordeStep.tasks, "Horde notice must not expose Alliance quests")
assert(hordeStep.text:find("template", 1, true), "missing faction notice template")
assert(#hordeStep.races == #hordeRaces, "Horde notice must include all Horde races")
for index, race in ipairs(hordeRaces) do
	assert(hordeStep.races[index] == race, "unexpected race on Horde notice")
end

print("PASS: Westfall guide is faction-appropriate")