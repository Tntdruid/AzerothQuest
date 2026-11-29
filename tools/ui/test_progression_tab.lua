-- The spellbook's Progression tab reads mod-individual-progression's stage from its hidden marker quests
-- (66000 + stage) in the server's completed-quest list, and shows what is open and what comes next.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest
local ProgressionTab = assert(addon.ProgressionTab, "ProgressionTab loads with the addon modules")

wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
local completed = {}
GetQuestsCompleted = function(target)
	for questId in pairs(completed) do target[questId] = true end
end
local queried = 0
QueryQuestsCompleted = function() queried = queried + 1 end
local function serverList(stage)
	completed = {}
	for index = 1, stage do completed[66000 + index] = true end
	addon.QuestState.refreshCompletedCache()
end

serverList(0)
assert(ProgressionTab.getStage() == 0 and ProgressionTab.nextStage(0) == 1, "no markers: stage 0, next Molten Core")
serverList(8)
assert(ProgressionTab.getStage() == 8, "markers 66001-66008: the Dark Portal is open")
assert(ProgressionTab.nextStage(10) == 12, "stage 11 is unused by the module")
local text = table.concat(ProgressionTab.statusLines(8), "\n")
assert(text:find("Stage 8: The Dark Portal", 1, true) and text:find("Outland, Karazhan", 1, true)
	and text:find("Next (stage 9):|r Kill Prince Malchezaar", 1, true), "the panel names the stage and the next step:\n" .. text)
-- A remembered turn-in must not count: the server can lower the stage (.ip set) and take a marker back.
addon.state.db = {completedQuests = {[66009] = true}, completedOnceQuests = {}}
assert(ProgressionTab.getStage() == 8, "only the server's own list counts for the markers")

-- The tab: a side button on the spellbook that opens a panel over the spell pages.
local function frame()
	local f = {scripts = {}, hooks = {}, shown = false}
	return setmetatable(f, {__index = function(_, key)
		if not key:match("^%u") then return nil end
		return function(self, a, b)
			if key == "Show" then self.shown = true
			elseif key == "Hide" then self.shown = false
			elseif key == "IsShown" then return self.shown
			elseif key == "SetScript" then self.scripts[a] = b
			elseif key == "HookScript" then self.hooks[a] = b
			elseif key == "SetChecked" then self.checked = a
			elseif key == "GetChecked" then return self.checked
			elseif key == "GetFrameLevel" then return 1
			elseif key == "SetText" then self.value = a
			elseif key == "CreateTexture" or key == "CreateFontString" then return frame()
			end
		end
	end})
end
SpellBookFrame = frame()
GetNumSpellTabs = function() return 3 end
SpellBookSkillLineTab1, SpellBookSkillLineTab2, SpellBookSkillLineTab3 = frame(), frame(), frame()
SpellBookSkillLineTab1.checked = true  -- the selected spell tab
ShowAllSpellRanksCheckBox, SpellBookPrevPageButton = frame(), frame()
ShowAllSpellRanksCheckBox.shown, SpellBookPrevPageButton.shown = true, true
local created = {}
CreateFrame = function(kind, name)
	local f = frame()
	created[#created + 1] = {kind = kind, name = name, frame = f}
	if name then _G[name] = f end
	return f
end
GameTooltip = frame()
local hooked
hooksecurefunc = function(name, func) if name == "SpellBookSkillLineTab_OnClick" then hooked = func end end
SpellBookSkillLineTab_OnClick = function() end

ProgressionTab.attach()
local tab = assert(AzerothQuestProgressionTab, "the tab button is created on the spellbook")
assert(SpellBookFrame.hooks.OnShow and SpellBookFrame.hooks.OnHide and hooked, "the tab follows the spellbook and its tabs")
ProgressionTab.attach()
assert(#created == 1, "attaching twice creates one tab")

queried = 0
tab.scripts.OnClick(tab)
local panel = assert(AzerothQuestProgressionPanel, "clicking the tab builds the panel")
assert(panel.shown and tab.checked and queried == 1, "the panel opens, the tab is checked, the stage is refreshed")
assert(panel.text.value:find("Stage 8: The Dark Portal", 1, true), "the panel shows the stage")
assert(not SpellBookSkillLineTab1.checked, "only the Progression tab is highlighted while its panel shows")
assert(not ShowAllSpellRanksCheckBox.shown and not SpellBookPrevPageButton.shown,
	"the spell rank checkbox and page buttons are hidden behind the panel")
tab.scripts.OnClick(tab)
assert(not panel.shown and SpellBookSkillLineTab1.checked, "closing the panel highlights the spell tab again")
assert(ShowAllSpellRanksCheckBox.shown and SpellBookPrevPageButton.shown, "closing the panel shows them again")
tab.scripts.OnClick(tab)
SpellBookSkillLineTab2.checked = true  -- Blizzard checks the clicked tab before the hook runs
hooked()
assert(not panel.shown and not tab.checked, "another spellbook tab hides the panel")
assert(SpellBookSkillLineTab2.checked and not SpellBookSkillLineTab1.checked,
	"after clicking another spell tab only that tab is highlighted")
tab.scripts.OnClick(tab)
SpellBookFrame.hooks.OnHide()
assert(not panel.shown, "closing the spellbook hides the panel")
print("PASS: the spellbook Progression tab shows mod-individual-progression's stage")
