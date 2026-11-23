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
for i = 1, 150 do log:error("unique %d", i) end
check("capped at 100", #list == 100, #list)
EL:Clear()
check("clear empties it", #EL:GetEntries() == 0)
SLASH_ERRORS("")
check("/aatlas errors runs on an empty log", true)
log:error("x")
SLASH_ERRORS("")
print(("%d passed, %d failed"):format(pass, fail))
