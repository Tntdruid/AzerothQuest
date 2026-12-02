local addon = AzerothQuest
if not addon then return end

addon:RegisterGuide({
	id = "eastern_kingdoms",
	title = "Eastern Kingdoms 1-60",
	-- After the Plaguelands, Kalimdor's zones from 47: Tanaris, Un'Goro Crater, Felwood, Azshara, Winterspring and
	-- Silithus (Core.lua, FinalizeGuides).
	continuesInto = {guide = "kalimdor", fromLevel = 47},
	steps = {},
})

addon:RegisterGuide({
	id = "kalimdor",
	title = "Kalimdor 1-60",
	-- Eastern Kingdoms' zones from 18, used when Kalimdor's own steps only wait for a level: at 22-24 an Alliance
	-- character had nothing left in Ashenvale and Stonetalon before Thousand Needles (Wetlands, Redridge, Duskwood);
	-- after Silithus and Winterspring the Blasted Lands, the Burning Steppes and the Plaguelands.
	continuesInto = {guide = "eastern_kingdoms", fromLevel = 18},
	steps = {},
})
