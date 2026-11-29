local root = arg[1] or "."
local function read(name)
	local file = assert(io.open(root .. "/" .. name, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end
local source = read("Options.lua")

local panelStart = assert(source:find("local function createOptionsPanel()", 1, true))
local panelEnd = assert(source:find("function addon:SlashCommand(message)", panelStart, true))
local panel = source:sub(panelStart, panelEnd - 1)
for _, setting in ipairs({
	"trackerEnabled",
	"autoWaypoint",
	"autoAcceptQuests",
	"autoTurnInNoItems",
}) do
	assert(panel:find('key = "'..setting..'"', 1, true), "options panel is missing "..setting)
end
assert(panel:find('CreateFrame("CheckButton"', 1, true), "options panel must use checkboxes")
assert(panel:find("UIDropDownMenu_Initialize", 1, true), "options panel must provide a talent-build selector")
assert(panel:find("if not addon.aqTalents or not addon.aqTalents.GetAvailableBuilds then", 1, true),
	"talent-build initializer must guard against a missing talent module")
assert(read("GuideFrame.lua"):find("if #guideRoutes == 0 then", 1, true),
	"guide selector must fall back to the guide itself when no selectable start routes are marked")
assert(panel:find("addon.aqTalents.SetSelectedBuildTitle", 1, true),
	"talent-build choices must be saved through the talent module")
assert(panel:find("refreshOptionsPanel()", 1, true), "options panel must refresh its displayed values")
assert(panel:find('optionsPanel.name = "AzerothQuest"', 1, true), "options panel must have a Blizzard category name")
assert(panel:find("InterfaceOptionsFramePanelContainer", 1, true),
	"options panel must be parented to the Blizzard options container")
assert(panel:find("optionsPanel:Hide()", 1, true), "options panel must not appear over the game world")
assert(panel:find("InterfaceOptions_AddCategory(optionsPanel)", 1, true),
	"options panel must be registered in Blizzard Interface Options")
assert(panel:find("InterfaceOptionsFrame_OpenToCategory(optionsPanel.name)", 1, true),
	"opening /aq options must navigate to the Blizzard category")

local commandStart = assert(source:find("function addon:SlashCommand(message)", 1, true))
local command = source:sub(commandStart)
assert(command:find('command == "options" or command == "settings"', 1, true),
	"options panel must be available from /aq options")

print("Options panel regression passed")