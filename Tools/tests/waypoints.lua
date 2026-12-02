-- Map/Waypoints.lua: waypoints TomTom users send ("TOMTOM4"), taken when
-- the real TomTom isn't enabled.
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end
local W = AzerothAtlas.Modules.Map.Waypoints
local SAID = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) SAID[#SAID + 1] = m end }
local function hear(msg, channel, sender)
    W:OnTomTomMessage("TOMTOM4", msg, channel or "PARTY", sender or "Varok Saurfang")
end
local function last() return W.List[#W.List] end

hear("1429:0.500000:0.400000:Rare here")
local w = last()
check("a party member's waypoint added", w and w[1] == 1429 and math.abs(w[2] - 0.5) < 1e-6
    and w.title == "Rare here" and w.from == "TomTom/Varok Saurfang", #W.List)
check("and said in chat", SAID[#SAID] and SAID[#SAID]:find("Varok Saurfang sent a waypoint", 1, true))
local n = #W.List
NOW = NOW + 5
hear("1429:0.200000:0.300000:From the guild", "GUILD")
check("from the guild too", #W.List == n + 1)
n = #W.List
NOW = NOW + 5
hear("1429:0.210000:0.300000:Whisper", "WHISPER")
check("a whisper ignored", #W.List == n)
hear("1429:1.5:0.3:Off the map", "PARTY", "Other Player")
check("off the map ignored", #W.List == n)
hear("abc:0.1:0.1:bad", "PARTY", "Third Player")
check("rubbish ignored", #W.List == n)
NOW = NOW + 5
hear("1429:0.300000:0.300000:|cffff0000Red|r |Hitem:1|hlink|h", "PARTY")
check("escape codes taken out of the title", last().title == "cffff0000Redr Hitem:1hlinkh", last().title)
NOW = NOW + 5
hear("1429:0.310000:0.300000:", "PARTY")
check("no title: who sent it", last().title == "Waypoint from Varok Saurfang", last().title)
n = #W.List
hear("1429:0.320000:0.300000:Too soon", "PARTY")
check("one a second per sender", #W.List == n)
NOW = NOW + 5
AzerothAtlas.db.profile.ReadTomTomWaypoints = false
hear("1429:0.330000:0.300000:Switched off", "PARTY")
check("switched off: ignored", #W.List == n)
AzerothAtlas.db.profile.ReadTomTomWaypoints = nil
C_AddOns = { GetAddOnEnableState = function() return 2 end }
NOW = NOW + 5
hear("1429:0.340000:0.300000:TomTom takes it", "PARTY")
check("real TomTom enabled: left to it", #W.List == n)
C_AddOns = nil
print(("%d passed, %d failed"):format(pass, fail))
