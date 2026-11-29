-- Prints every guide task with the factions it is shown to, as tab-separated lines for
-- tools/guides/check_giver_factions.py.
-- Usage (from the AzerothQuest root): lua tools/guides/dump_task_factions.lua > task_factions.tsv
LibStub = function(library)
	if library == "AceAddon-3.0" then return {NewAddon = function() return {} end} end
	return {}
end
dofile("tools/load_addon.lua")(".")
local addon = AzerothQuest
for line in io.lines("AzerothQuest.toc") do
	local f = line:gsub("\\", "/"):match("^(Guides/.+%.lua)$")
	if f then assert(loadfile(f))() end
end
local A = {Human=1, Dwarf=1, NightElf=1, Gnome=1, Draenei=1}
for gid, g in pairs(addon.guides) do
	for si, step in ipairs(g.steps) do
		for _, t in ipairs(step.tasks or {}) do
			if type(t) == "table" and t.questId then
				local races = t.races or step.races or g.races
				local a, h = false, false
				if not races then a, h = true, true else
					for _, r in ipairs(races) do if A[r] then a = true else h = true end end
				end
				print(table.concat({gid, si, t.questId, a and "A" or "", h and "H" or "", t.text}, "\t"))
			end
		end
	end
end
