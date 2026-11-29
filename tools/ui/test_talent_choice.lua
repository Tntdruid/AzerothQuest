-- At level 10, with the first talent point, a popup offers the class's three leveling builds, one per tree. The
-- choice is kept per character; before it, the first build stands. It is offered once a session until chosen.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local function mockFrame()
	local frame = {shown = false, scripts = {}}
	return setmetatable(frame, {__index = function(_, key)
		if key == "Show" then return function(self) self.shown = true end end
		if key == "Hide" then return function(self) self.shown = false end end
		if key == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
		if key == "SetText" then return function(self, text) self.text = text end end
		if key == "CreateFontString" or key == "CreateTexture" then return function() return mockFrame() end end
		return function() end
	end})
end
CreateFrame = function() return mockFrame() end
UIParent = mockFrame()
addon.db = {char = {}}
UnitClass = function() return "Hunter", "HUNTER" end
local level = 9
UnitLevel = function() return level end
local printed
addon.Print = function(_, text) printed = text end
addon.Tracker = {update = function() end}
local talents = addon.aqTalents
assert(#talents.GetAvailableBuilds() == 3, "three builds for a hunter")
assert(not talents.OfferChoice(), "not before level 10")
assert(talents.OfferChoice(10), "PLAYER_LEVEL_UP's level 10 opens the choice, while UnitLevel still says 9")
-- Pick the second build (Marksmanship) by its button.
local chosen
for _, build in ipairs(talents.GetAvailableBuilds()) do
	if build.title == "Marksmanship Leveling" then chosen = build end
end
assert(chosen, "Marksmanship is offered")
talents.SetSelectedBuildTitle(chosen.title)
assert(addon.db.char.talentBuild == "Marksmanship Leveling", "the choice is kept for the character")
level = 12
assert(not talents.OfferChoice(), "once chosen, not asked again")
-- Not chosen, but already asked this session: not again until the next login.
addon.db.char.talentBuild = nil
assert(not talents.OfferChoice(), "asked once a session")
print("PASS: a leveling build is chosen at level 10 from one for each talent tree")
