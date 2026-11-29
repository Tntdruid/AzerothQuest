-- A new character starts with its race's starting continent; Death Knights (level 55, Acherus) get
-- Eastern Kingdoms whatever their race, since the Kalimdor route ends around level 40.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest

local cases = {
	{"NightElf", "WARRIOR", "kalimdor"}, {"Draenei", "PRIEST", "kalimdor"}, {"Orc", "HUNTER", "kalimdor"},
	{"Troll", "MAGE", "kalimdor"}, {"Tauren", "DRUID", "kalimdor"},
	{"Human", "PALADIN", "eastern_kingdoms"}, {"Dwarf", "ROGUE", "eastern_kingdoms"},
	{"Gnome", "WARLOCK", "eastern_kingdoms"}, {"Scourge", "PRIEST", "eastern_kingdoms"},
	{"BloodElf", "PALADIN", "eastern_kingdoms"},
	{"NightElf", "DEATHKNIGHT", "eastern_kingdoms"}, {"Draenei", "DEATHKNIGHT", "eastern_kingdoms"},
	{"Tauren", "DEATHKNIGHT", "eastern_kingdoms"}, {"Human", "DEATHKNIGHT", "eastern_kingdoms"},
}
for _, case in ipairs(cases) do
	-- The first return values are localized display names; only the second, stable keys count.
	UnitRace = function() return "Localized race", case[1] end
	UnitClass = function() return "Localized class", case[2] end
	assert(addon:GetDefaultGuideId() == case[3],
		("a new %s %s should start with the %s guide"):format(case[1], case[2], case[3]))
end

local coreFile = assert(io.open(root .. "/Core.lua", "rb"))
local core = coreFile:read("*a")
coreFile:close()
assert(core:find("guideId = defaultGuideId", 1, true) and core:find("self:GetDefaultGuideId()", 1, true),
	"the saved-variable default for a new character should come from GetDefaultGuideId")

print("PASS: new characters start with their race's guide, Death Knights with Eastern Kingdoms")
