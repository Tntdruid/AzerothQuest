-- Loads the addon's code modules (not the guide files) in AzerothQuest.toc order, for tests
-- and tools: dofile(root .. "/tools/load_addon.lua")(root). GearUpgrades.lua creates frames at
-- load time, so it is left out.
return function(root)
	root = root or "."
	LibStub = LibStub or function(library)
		if library == "AceAddon-3.0" then
			return {NewAddon = function() return {} end}
		end
		return {}
	end
	for line in io.lines(root .. "/AzerothQuest.toc") do
		local file = line:gsub("\\", "/"):match("^([^#][^/]*%.lua)%s*$")
		if file and file ~= "GearUpgrades.lua" then
			assert(loadfile(root .. "/" .. file))("AzerothQuest")
		end
	end
	return AzerothQuest
end
