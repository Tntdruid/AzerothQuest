local scriptPath = debug.getinfo(1, "S").source:sub(2)
local scriptDirectory = scriptPath:match("^(.*)[/\\]") or "."
local root = arg[1] or scriptDirectory .. "/../.."

dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local state = addon.state
local noticeForZone = addon.Steps.findOpposingFactionZoneNotice

local playerRace = "Orc"
UnitRace = function() return playerRace, playerRace end
local function configure(race, steps)
	playerRace = race
	state.activeGuide = {steps = steps}
end
local function step(races, zones)
	local tasks = {}
	for _, zone in ipairs(zones) do
		tasks[#tasks + 1] = {questId = #tasks + 1, pickupWaypoint = {mapZone = zone, x = 50, y = 50}}
	end
	return {races = races, tasks = tasks}
end

local allianceRaces = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}
local hordeRaces = {"Orc", "Scourge", "Tauren", "Troll", "BloodElf"}
local testSteps = {
	step(allianceRaces, {"Westfall", "Redridge Mountains"}),
	step(hordeRaces, {"Durotar"}),
	step({"Human", "Orc"}, {"Stranglethorn Vale"}),
}

configure("Orc", testSteps)
local westfallNotice = noticeForZone("Westfall")
assert(westfallNotice and westfallNotice.factionNotice, "Horde character needs a generated notice in Westfall")
assert(westfallNotice.text:find("Westfall is Alliance territory. Horde characters", 1, true),
	"notice must identify the zone and opposing faction")
assert(noticeForZone("Redridge Mountains"), "the same Alliance route data must generate a notice in another zone")
assert(not noticeForZone("Durotar"), "Horde characters must not receive a warning in Horde territory")
assert(not noticeForZone("Stranglethorn Vale"), "mixed-faction steps must not be classified as enemy territory")

configure("Orc", {step(allianceRaces, {"Contested Zone"}), step(hordeRaces, {"Contested Zone"})})
assert(not noticeForZone("Contested Zone"),
	"a zone with a route for the player's faction must not show an opposing-faction notice")

configure("Human", testSteps)
local hordeTerritoryNotice = noticeForZone("Durotar")
assert(hordeTerritoryNotice and hordeTerritoryNotice.text:find("Durotar is Horde territory. Alliance characters", 1, true),
	"faction guidance must work in the opposite direction too")

-- The step selector must offer the zone notice before falling back to unrelated saved steps.
local file = assert(io.open(root .. "/Steps.lua", "rb"))
local source = file:read("*a")
file:close()
local zoneScanStart = assert(source:find("local factionNotice = findOpposingFactionZoneNotice(currentZone)", 1, true))
local fallbackStart = assert(source:find("for index = state.currentStep, stepCount do", zoneScanStart, true))
assert(zoneScanStart < fallbackStart, "zone guidance must take precedence over unrelated saved route steps")

print("PASS: faction zone notices are generated from route data")
