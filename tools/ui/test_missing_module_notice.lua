-- When the client has not loaded a module (new files need a full restart, not /reload), the addon
-- must explain that in chat and stay quiet instead of failing with Lua errors.
local root = arg[1] or "."

LibStub = function(library)
	if library == "AceAddon-3.0" then
		return {NewAddon = function() return {} end}
	end
	return {}
end

-- Load Core and QuestItems only, as an old client file list would.
assert(loadfile(root .. "/Core.lua"))("AzerothQuest")
assert(loadfile(root .. "/QuestItems.lua"))("AzerothQuest")
local addon = AzerothQuest
assert(addon.QuestItems == nil, "QuestItems must not load without QuestState")

local printed = {}
print = function(message) printed[#printed + 1] = message end
UnitRace = function() return "Human", "Human" end
local registeredEvents = 0
addon.RegisterEvent = function() registeredEvents = registeredEvents + 1 end
addon.RegisterChatCommand = function() error("must not register commands without its modules") end

addon:OnInitialize()
addon:OnEnable()
assert(addon.loadFailed and registeredEvents == 0, "a partial load must not enable the addon")
assert(printed[1] and printed[1]:find("QuestState", 1, true) and printed[1]:find("/reload", 1, true),
	"the chat notice must name the missing modules and the restart")

io.write("PASS: a partial load explains the client restart instead of erroring\n")
