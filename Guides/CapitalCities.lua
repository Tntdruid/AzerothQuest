local addon = AzerothQuest
if not addon then return end

local allianceRaces = {"Human", "Dwarf", "Gnome", "NightElf", "Draenei"}

addon:RegisterGuideSection("eastern_kingdoms", {
	[1] = {
		races = allianceRaces,
		maxLevel = 12,
		minLevel = 10,
		tasks = {
			[1] = "Train your level 10 class abilities.",
			[2] = "Set your hearthstone at the inn in Stormwind or Ironforge before leaving your capital.",
			[3] = "Learn First Aid and keep a stack of food and bandages.",
		},
		text = "Train your level 10 class abilities and prepare for the next zone.",
		zone = "Stormwind / Ironforge",
	},
})
