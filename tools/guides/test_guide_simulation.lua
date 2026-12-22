-- Plays the Kalimdor guide as a Night Elf and the Eastern Kingdoms guide as a Dwarf from level 1 to 60
-- (tools/guides/simulate_guide.lua): the addon's own step and arrow choices on the real zone sizes. A change may not
-- make it worse: no Lua errors, loops or unknown zones, as many quests done, level 60 reached, and no more trips
-- across the sea or long walks past nearby work than now. Lower a baseline when a fix improves it.
local root = arg[1] or "."
-- Each guide in a freshly loaded addon: the guides share steps, and quests one play handed in "this session" would
-- count as done in the next.
local function loadAddon()
	dofile(root .. "/tools/load_addon.lua")(root)
	for line in io.lines(root .. "/AzerothQuest.toc") do
		local file = line:gsub("\\", "/"):match("^(Guides/.+%.lua)%s*$")
		if file then assert(loadfile(root .. "/" .. file))() end
	end
	AzerothQuest.state.db = {questLevelLead = 3}
	AzerothQuest:FinalizeGuides()
	return dofile(root .. "/tools/guides/simulate_guide.lua")
end

local BASELINES = {
	{guide = "kalimdor", race = "NightElf", class = "HUNTER", quests = 799, sea = 0, far = 0},
	{guide = "eastern_kingdoms", race = "Dwarf", class = "HUNTER", quests = 686, sea = 0, far = 3},
}

for _, baseline in ipairs(BASELINES) do
	local report = loadAddon()(root, baseline.guide, baseline.race, baseline.class)
	local counts, firsts = {}, {}
	for _, finding in ipairs(report.findings) do
		counts[finding.kind] = (counts[finding.kind] or 0) + 1
		firsts[finding.kind] = firsts[finding.kind] or finding.text
	end
	local name = ("%s as %s"):format(baseline.guide, baseline.race)
	for _, kind in ipairs({"error", "loop", "zone"}) do
		assert(not counts[kind], ("%s: %s: %s"):format(name, kind, tostring(firsts[kind])))
	end
	assert(report.level == 60, ("%s ended at level %d"):format(name, report.level))
	assert(report.quests >= baseline.quests, ("%s: %d quests done, %d before"):format(name, report.quests, baseline.quests))
	for _, kind in ipairs({"sea", "far"}) do
		assert((counts[kind] or 0) <= baseline[kind], ("%s: %d %s findings, %d before; first: %s"):format(name,
			counts[kind] or 0, kind, baseline[kind], tostring(firsts[kind])))
	end
end
print("PASS: the Kalimdor and Eastern Kingdoms guides play from 1 to 60 without new detours")
