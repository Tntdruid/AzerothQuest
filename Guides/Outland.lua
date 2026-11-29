local addon = AzerothQuest
if not addon then return end

-- Outland zones register their steps into this guide (Guides/HellfirePeninsula.lua and later zones).
addon:RegisterGuide({
	id = "outland",
	title = "Outland 58-70",
	steps = {},
})
