-- On a client in another language than English the guides cannot match zone names: the player is told once at
-- login instead of seeing a guide that never finds their zone. English clients see nothing.
local root = arg[1] or "."
dofile(root .. "/tools/load_addon.lua")(root)
local addon = AzerothQuest

GetLocale = function() return "enUS" end
assert(addon:GetLocaleNotice() == nil, "no notice on an American client")
GetLocale = function() return "enGB" end
assert(addon:GetLocaleNotice() == nil, "no notice on a British client")
GetLocale = function() return "deDE" end
local notice = addon:GetLocaleNotice()
assert(notice and notice:find("deDE", 1, true) and notice:find("English", 1, true), "a German client is told")
print("PASS: a client in another language is told the guides need English zone names")
