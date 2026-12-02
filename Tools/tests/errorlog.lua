-- Core/ErrorLog.lua: warnings / errors kept in the saved variables.
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end
local EL, Logger = AzerothAtlas.Core.ErrorLog, AzerothAtlas.Core.Logger
local log = Logger:Get("Map")
log:error("quest overlay failed: %s", "boom")
log:warn("odd: %d", 3)
log:info("not kept")
check("kept before the saved variables load", #EL:GetEntries() == 2, #EL:GetEntries())
AzerothAtlas.db = { global = {} }
log:error("quest overlay failed: %s", "boom")
local list = EL:GetEntries()
check("flushed into db.global.ErrorLog", AzerothAtlas.db.global.ErrorLog == list and #list == 2, #list)
check("repeat counted, not duplicated", list[1].n == 2 and list[1].msg == "quest overlay failed: boom", list[1].n)
check("tag and version kept", list[1].tag == "Map" and list[1].v == AzerothAtlas.VERSION_STRING)
check("warn kind", list[2].kind == "warn")
-- Lua errors: ours kept, others passed through untouched.
local passed = {}
local handler = CURRENT_HANDLER
handler("Interface/AddOns/AzerothAtlas/Map/DungeonPins.lua:12: attempt to index nil")
handler("Interface/AddOns/OtherAddon/x.lua:1: oops")
check("own Lua error kept", #list == 3 and list[3].kind == "lua", #list)
check("both handed on to the previous handler", #PREV_CALLS == 2, #PREV_CALLS)
-- 2026-12-02: a real stack starts with the handler itself (this addon's
-- Core/ErrorLog.lua); that line alone must not make an error ours.
local realStack = debugstack
local HANDLER_LINE = "[Interface/AddOns/AzerothAtlas/Core/ErrorLog.lua]:104: in function <Interface/AddOns/AzerothAtlas/Core/ErrorLog.lua:101>\n"
function debugstack()
    return HANDLER_LINE .. "[C]: ?\n[Interface/AddOns/Quartz/modules/Range.lua]:124: in function '?'\n"
end
handler("Interface/AddOns/Quartz/modules/Range.lua:124: attempt to compare a secret string value")
check("another addon's error with only our handler on the stack: not kept", #list == 3, #list)
function debugstack()
    return HANDLER_LINE .. "[Interface/AddOns/Blizzard_Minimap/Minimap.lua]:520: in function 'OnEvent'\n"
        .. "[Interface/AddOns/AzerothAtlas/Map/MinimapDock.lua]:529: in function 'Layout'\n"
end
handler("Interface/AddOns/Blizzard_Minimap/Minimap.lua:520: attempt to call a nil value")
check("Blizzard error with our code on the stack: kept", #list == 4 and list[4].kind == "lua", #list)
check("the handler's own line is dropped from the kept stack",
    list[4].stack and not list[4].stack:find("ErrorLog%.lua") and list[4].stack:find("MinimapDock%.lua") ~= nil,
    list[4].stack)
debugstack = realStack
for i = 1, 150 do log:error("unique %d", i) end
check("capped at 100", #list == 100, #list)
EL:Clear()
check("clear empties it", #EL:GetEntries() == 0)
SLASH_ERRORS("")
check("/aatlas errors runs on an empty log", true)
log:error("x")
SLASH_ERRORS("")
print(("%d passed, %d failed"):format(pass, fail))
