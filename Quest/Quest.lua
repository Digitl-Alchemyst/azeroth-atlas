-- Azeroth Atlas | Quest / Quest
-- The questing companion's module shell: saved settings, the start-up
-- sequence that brings the other Quest/*.lua pieces online, and the
-- `/aatlas quest` slash command.
--
-- Pieces (each in its own file, each on AzerothAtlas.Modules.Quest):
--   Api          version-tolerant quest-log access        QuestApi.lua
--   Catalog      the bundled quest database               QuestCatalog.lua
--   State        live quest log cache                     QuestState.lua
--   Routing      "where should I go next" resolver        QuestRouting.lua
--   SuperTrack   keeps Blizzard's own tracking in step    SuperTrack.lua
--   TrackerHider hides Blizzard's quest tracker           TrackerHider.lua
--   Pins         quest pins for the map window            QuestPins.lua
--   Rules        who can pick a quest up; drop/patrol data QuestRules.lua
--   Overlay      shaded quest areas and patrol lines       QuestOverlay.lua
--   Items        usable quest item buttons and hotkey      QuestItems.lua
--   Tracker      the on-screen quest list                 QuestTracker.lua
--   List         the full quest list window               QuestList.lua
--   HUD          the routing arrow                        HUDArrow.lua
--
-- Settings live in AzerothAtlas.db.profile.Quest (per profile) and
-- AzerothAtlas.db.char.Quest (per character: which quests are untracked
-- or collapsed). Read them through Core:Opt / Core:Char, never
-- directly: Core/SavedVariables.lua only seeds a module's defaults
-- when its whole table is missing, so an option added in a later
-- version would be nil in an existing profile. Opt() answers from
-- DEFAULTS in that case - the same "missing key means default"
-- convention the map filters use.

local AzerothAtlas = _G.AzerothAtlas
local Module = AzerothAtlas.Core.Module
local EventBus = AzerothAtlas.Core.EventBus

AzerothAtlas.Modules.Quest = AzerothAtlas.Modules.Quest or {}
local Q = AzerothAtlas.Modules.Quest

local DEFAULTS = {
    HideBlizzTracker = true,    -- replace Blizzard's tracker with ours
    TrackerShown = true,
    TrackerLocked = false,
    -- More than a log holds, so only the window's height (always the one the
    -- player set, never changed by the quests) limits the tracker.
    TrackerMaxQuests = 50,      -- rows beyond this fold into "+N more"
    AutoTrack = true,           -- route to the closest tracked quest
    ArrowShown = true,
    ArrowLocked = false,
    ArrowScale = 1,
    -- From Carbonite's HUD options: degrees off course after the distance,
    -- click the arrow to target who you're heading to, hide it in
    -- battlegrounds.
    ArrowDirText = false,
    ArrowTargetButton = true,
    ArrowHideInBG = false,
    RouteTrail = true,          -- ant trail to the routed target on the map
    SuperTrackSync = true,      -- mirror our target into C_SuperTrack
    ShowLowLevel = false,       -- pickup pins for trivial (gray) quests
    ShowEventQuests = false,    -- pickup pins for holiday/event quests
    ShowPvPQuests = false,      -- battleground / PvP quests (always shown inside a battleground)
    ShowTurninQuests = false,   -- repeatable reputation turn-ins (cloth, war effort, signets)
    ShowQuestAreas = true,      -- shade where tracked objectives are found
    ShowPatrolPaths = true,     -- draw the route a wandering quest NPC walks
    TrackerGroupByZone = true,  -- zone / dungeon headings on the tracker
    TrackerCollapsed = false,   -- tracker rolled up to its title bar
    TrackerItemButtons = true,  -- usable quest items beside the tracker
    -- QuestCollector.lua: use quest data recorded as you play on the map
    -- and tracker. (Recording is the Collector addon's own switch.)
    UseCollected = true,
    -- QuestieComms.lua: read Questie users' progress in the group; send
    -- ours to them only once the player turns it on.
    QuestieRead = true,
    QuestieShare = false,
    -- The Dungeon Journal (DungeonFocus / DungeonRun / DungeonJournal.lua).
    ListTab = "quests",         -- the Quest Journal window's tab
    DungeonAutoFocus = true,    -- entering a dungeon puts the tracker in Dungeon mode for it
    DungeonRunSummary = true,   -- a chat line when the last boss dies
    DungeonShareKills = true,   -- tell other Azeroth Atlas users in the group about boss kills
    DungeonRunPanel = true,     -- the Dungeon Run window (time, XP, gold, bosses, rares) inside a dungeon
    DungeonWishSound = true,    -- a sound when wanted loot drops (DungeonWishlist.lua)
    DungeonWishAnnounce = true, -- tell the group "Rolling Need on [item]" when wanted loot comes up
    DungeonRareAlert = true,    -- a chat line and warning when a dungeon rare is nearby (DungeonRares.lua)
    DungeonRareSound = true,    -- ... with a sound
    DungeonRarePopup = true,    -- ... and the click-to-target window
    RareScanWorld = true,       -- rares out in the world too, not only in dungeons
    RareScanRead = true,        -- spawns RareScanner users share with the guild / group (DungeonRares.lua)
    DungeonFastest = false,     -- Dungeon mode: the tracker's Fast - the shortest order to gather in (DungeonRoute.lua)
    DungeonQuestsDoneAnnounce = true, -- inside: tell the group when all your quests for the dungeon are done
    -- The switches the settings window's Dungeons pages show.
    DJCardsFolded = true,       -- Dungeon Journal: quest cards start folded to their name
    DJFindGroupButton = true,   -- Dungeon Journal: the Find group button
    DJLFGForeverButton = true,  -- Dungeon Journal: the LFG Forever button (when it's loaded)
    TrackerNotesDefault = false, -- tracker: turn-in / "where it is" notes start open
    TrackerWantedLoot = true,   -- tracker (Dungeon mode): the wanted loot
    RunWinStats = true,         -- Dungeon Run window: Time, XP, Trash, Gold, Loot value
    RunWinRares = true,         -- Dungeon Run window: the rares
    RunWinWanted = true,        -- Dungeon Run window: the wanted loot
    RunWinPortraitScale = 1,    -- Dungeon Run window: portrait size
    DungeonQuestMarks = true,   -- dungeon maps: numbered quest spots (Sunken Temple's statues)
}

local Core = Module:New("Quest", {
    defaults = {
        profile = {
            Quest = {},
        },
        char = {
            Quest = {},
        },
    },
})
Q.Core = Core
Core.DEFAULTS = DEFAULTS

-- Whether a tracker note is open: the one you opened or shut, else the
-- TrackerNotesDefault option. `key`: a questID, or "p"..questID.
function Core:NoteOpen(key)
    local v = self:Char("TrackerNotesOpen")[key]
    if v == nil then return self:Opt("TrackerNotesDefault") == true end
    return v and true or false
end
function Core:ToggleNote(key)
    self:Char("TrackerNotesOpen")[key] = not self:NoteOpen(key)
end

function Core:Opt(key)
    local v = self:DB().profile[key]
    if v == nil then return DEFAULTS[key] end
    return v
end

function Core:SetOpt(key, value)
    self:DB().profile[key] = value
    EventBus:Fire("QUEST_OPTION_CHANGED", key, value)
end

-- A named sub-table of the profile (window anchors/sizes), created on
-- first use so the Draggable/Resizable mixins have somewhere to write.
function Core:ProfileTable(key)
    local profile = self:DB().profile
    if type(profile[key]) ~= "table" then profile[key] = {} end
    return profile[key]
end

-- Per-character sets: Unwatched[questID], Collapsed[questID], Known[questID],
-- Headers[questID], CollapsedZones[name], ListOpen[questID].
function Core:Char(key)
    local char = self:DB().char
    if type(char[key]) ~= "table" then char[key] = {} end
    return char[key]
end

-- Quest difficulty colour, plus whether the quest is trivial (gray) for
-- this character: r, g, b, trivial.
--
-- This client grades each quest itself
-- (C_PlayerInfo.GetContentDifficultyQuestForPlayer), and that grade -
-- not the generic GetQuestDifficultyColor(level), whose thresholds are
-- different - is what Blizzard's own quest log colours by. So with a
-- quest id whose data the client has loaded, its answer is used as is.
-- Otherwise it is the classic level rule (red +5, orange +3, yellow -2,
-- green down to the client's trivial range, then gray), the same
-- fallback Questie uses here.
local COLORS = {
    Trivial = { 0.5, 0.5, 0.5 },
    Easy = { 0.25, 0.75, 0.25 },
    Fair = { 1, 1, 0 },
    Difficult = { 1, 0.5, 0.25 },
    Impossible = { 1, 0.1, 0.1 },
}
local nativeColors

local function nativeDifficulty(questID)
    local grade = _G.C_PlayerInfo and _G.C_PlayerInfo.GetContentDifficultyQuestForPlayer
    local enum = _G.Enum and _G.Enum.RelativeContentDifficulty
    if not grade or not enum then return nil end
    -- Without the quest's data loaded the client answers "Fair" for anything.
    if type(_G.HaveQuestData) == "function" then
        local ok, have = pcall(_G.HaveQuestData, questID)
        if not ok or not have then return nil end
    end
    if not nativeColors then
        nativeColors = {}
        for name, color in pairs(COLORS) do
            if enum[name] ~= nil then nativeColors[enum[name]] = { color, name == "Trivial" } end
        end
    end
    local ok, value = pcall(grade, questID)
    return ok and nativeColors[value] or nil
end

-- How many levels below the character a quest stays green.
local function greenRange(playerLevel)
    local log = _G.C_QuestLog
    for _, fn in ipairs({ log and log.GetTrivialRange, _G.GetQuestGreenRange }) do
        if type(fn) == "function" then
            local ok, v = pcall(fn)
            if ok and type(v) == "number" then return v end
        end
    end
    -- Classic's gray-level table, expressed as a range below the player.
    if playerLevel <= 5 then return playerLevel end
    if playerLevel <= 39 then return math.floor(playerLevel / 10) + 5 end
    if playerLevel <= 59 then return math.floor(playerLevel / 5) + 1 end
    return 9
end

function Core:Difficulty(level, questID)
    if questID and questID > 0 then
        local native = nativeDifficulty(questID)
        if native then
            local c = native[1]
            return c[1], c[2], c[3], native[2]
        end
    end

    local playerLevel = UnitLevel("player") or 1
    if not level or level <= 0 then level = playerLevel end
    local diff = level - playerLevel
    local c, trivial = COLORS.Trivial, false
    if diff >= 5 then
        c = COLORS.Impossible
    elseif diff >= 3 then
        c = COLORS.Difficult
    elseif diff >= -2 then
        c = COLORS.Fair
    elseif -diff <= greenRange(playerLevel) then
        c = COLORS.Easy
    else
        trivial = true
    end
    return c[1], c[2], c[3], trivial
end

-- Runs fn after `delay` seconds. C_Timer where the client has it,
-- AceTimer otherwise.
function Core:After(delay, fn)
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(delay, fn)
    else
        AzerothAtlas:ScheduleTimer(fn, delay)
    end
end

-- Registers a game event on a frame, tolerating names this client
-- doesn't know (some builds raise an error for those instead of
-- ignoring them).
function Core:SafeRegisterEvent(frame, event)
    return (pcall(frame.RegisterEvent, frame, event))
end

local STARTUP = {
    "Catalog", "Rules", "State", "Collector", "Debug", "Export", "TrackerHider", "Routing", "SuperTrack", "Pins", "Overlay",
    "Items", "DungeonIndex", "DungeonPlan", "DungeonFocus", "DungeonRun", "DungeonPodium", "DungeonWishlist", "DungeonRares", "Tracker", "List", "DungeonJournal",
    "Details", "Notify", "Tooltips", "HUD",
}

function Core:Start()
    if self.Started then return end
    self.Started = true

    -- One piece failing to start must not take the others with it.
    for _, name in ipairs(STARTUP) do
        local piece = Q[name]
        if piece and piece.Start then
            local ok, err = pcall(piece.Start, piece)
            if not ok then
                self.log:error("%s failed to start: %s", name, tostring(err))
            end
        end
    end
end

function Core:OnEnable()
    -- Same timing gap MinimapWindow.lua documents: modules enable
    -- before Core/SavedVariables.lua has bound the real saved table,
    -- and self:DB() hands back a defaults-only stand-in until then.
    -- Starting from that would apply defaults over the user's choices.
    local function startOnceReady()
        if not AzerothAtlas.Core.SavedVariables:GetModuleDB(self:GetName()) then
            AzerothAtlas:ScheduleTimer(startOnceReady, 0.1)
            return
        end
        self:Start()
    end
    startOnceReady()

    AzerothAtlas.Core.SlashCommands:Register("quest", function(rest)
        self:Slash(rest)
    end, "quest tracker / arrow / pins (try /aatlas quest help)")
    -- The Dungeon Journal.
    AzerothAtlas.Core.SlashCommands:Register("dungeon", function(rest)
        self:DungeonSlash(rest)
    end, "Dungeon Journal and the tracker's Dungeon mode (try /aatlas dungeon help)")
end

---------------------------------------------------------------------------------------
-- /aatlas quest
---------------------------------------------------------------------------------------

local function say(fmt, ...)
    local ok, msg = pcall(string.format, fmt, ...)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffc0c0ff[AzerothAtlas]|r " .. (ok and msg or tostring(fmt)))
    end
end
Core.Say = say

local function onOff(v) return v and "on" or "off" end

function Core:PrintStatus()
    local Catalog, State, Routing = Q.Catalog, Q.State, Q.Routing
    say("quest database: %s (%d quests)",
        Catalog and Catalog.Ready and "loaded" or "loading", Catalog and Catalog.Count or 0)
    local inLog = State and #State.Quests or 0
    local watched = State and #State:GetWatchedQuests() or 0
    say("quest log: %d quests, %d tracked", inLog, watched)
    local t = Routing and Routing.Target
    if t then
        say("routing to: %s (%s)", tostring(t.name), tostring(t.source))
    else
        say("routing to: nothing")
    end
    say("tracker %s, arrow %s, auto-track %s, hide Blizzard tracker %s",
        onOff(self:Opt("TrackerShown")), onOff(self:Opt("ArrowShown")),
        onOff(self:Opt("AutoTrack")), onOff(self:Opt("HideBlizzTracker")))
end

-- Dumps what the bundled database and the live client each say about
-- one quest - the comparison to reach for when a pin or the arrow
-- lands somewhere wrong.
local function dungeonList(ids, fmt, none)
    if not ids then return none or "" end
    local names = {}
    for i, id in ipairs(ids) do
        names[i] = ("%s [%d]"):format(tostring((Q.Catalog:GetInstanceEntrance(id))), id)
    end
    return fmt:format(table.concat(names, ", "))
end

function Core:DumpQuest(questID)
    local Catalog, State, Api, Routing = Q.Catalog, Q.State, Q.Api, Q.Routing
    local Map = AzerothAtlas.Map
    local row = Catalog and Catalog.Quests[questID]
    if not row then
        say("quest %d: not in the bundled database", questID)
    else
        local h = Catalog:GetHeader(questID)
        say("quest %d: %s (level %d, min %d, side %d)", questID, h.name, h.level, h.minLevel, h.side)
        for _, key in ipairs({ "Start", "End" }) do
            if row[key] then
                local name, zone, x, y = Catalog:UnpackSE(row[key])
                local wx, wy = Map:GetWorldPos(zone, x, y)
                say("  %s: %s  map %d  %.2f, %.2f  ->  world %s",
                    key, tostring(name), zone, x, y,
                    wx and ("%.1f, %.1f"):format(wx, wy) or "(not on a known continent)")
            end
        end
        local n = Catalog:GetNumObjectives(questID)
        for i = 1, n do
            local geo = Catalog:GetObjectiveGeo(questID, i)
            local clusters = Catalog:GetObjectiveClusters(questID, i)
            say("  objective %d: %s - %d locations, %d pin clusters%s", i,
                tostring(geo and geo.name), geo and geo.n or 0, clusters and #clusters or 0,
                dungeonList(geo and geo.dungeons, " (inside: %s)"))
        end
        if Q.Rules then
            local ok, why = Q.Rules:Check(questID)
            local item = Q.Rules:GetStartItem(questID)
            say("  can be picked up now: %s%s", ok and "yes" or ("no - " .. tostring(why)),
                Api:IsFlaggedCompleted(questID) and " (already turned in)" or "")
            if item then
                say("  started by an item: %s (%d), from %s", tostring(item.name), item.itemId,
                    tostring(item.droppers or "unknown"))
            end
        end
        do
            local r, g, b, trivial = self:Difficulty(h.level, questID)
            say("  difficulty: |cff%02x%02x%02x%s|r, quest level %d, you %d", r * 255, g * 255, b * 255,
                trivial and "trivial" or "colour", h.level, UnitLevel("player") or 0)
        end
        say("  picked up%s, turned in%s",
            dungeonList(Catalog:GetEndpointDungeons(questID, false), " inside %s", " outdoors or unknown"),
            dungeonList(Catalog:GetEndpointDungeons(questID, true), " inside %s", " outdoors or unknown"))
    end

    if Q.Collector then Q.Collector:DumpQuest(questID, say) end

    local q = State and State:GetQuest(questID)
    if q then
        say("  in log: complete=%s ready=%s objectives=%d", tostring(q.isComplete), tostring(q.ready), #q.objectives)
        local mapID, lx, ly = Api:GetNextWaypoint(questID)
        if mapID then
            say("  live waypoint: map %d  %.2f, %.2f", mapID, lx * 100, ly * 100)
        end
        local info = Routing and Routing.QuestInfo[questID]
        if info and info.res then
            say("  resolved: %s via %s, map %s, %s", tostring(info.res.name), tostring(info.res.source),
                tostring(info.res.mId), info.yards and ("%d yd"):format(info.yards) or "distance unknown")
        else
            say("  resolved: no position")
        end
    else
        say("  not in the quest log")
    end
end

-- /aatlas dungeon [name | off | quests | ready | run | reset | help]
function Core:DungeonSlash(rest)
    rest = strtrim(rest or "")
    local cmd = rest:lower()
    local Focus, Index, Run, DJ = Q.DungeonFocus, Q.DungeonIndex, Q.DungeonRun, Q.DungeonJournal
    if not (Focus and Index) then return end
    if cmd == "help" then
        say("/aatlas dungeon - open the Dungeon Journal")
        say("/aatlas dungeon <name> - focus a dungeon and put the tracker in Dungeon mode")
        say("/aatlas dungeon off - tracker back to all quests")
        say("/aatlas dungeon ready - toggle Ready (done gathering) for the focused dungeon")
        say("/aatlas dungeon run - this run so far, in chat")
        say("/aatlas dungeon why <quest name or id> - where the focused dungeon files a quest, and why")
        return
    end
    -- Why a quest is under the heading it's under, for the focused dungeon:
    -- the tracker's heading, the journal row(s) it's part of, and what
    -- decided it (the user, 2026-12-09: "can you give me a / command to
    -- debugg this").
    local whyArg = rest:match("^[Ww][Hh][Yy]%s+(.+)$")
    if whyArg then
        self:DungeonWhy(whyArg)
        return
    end
    if cmd == "" then
        if DJ then DJ:Open() end
        return
    end
    if cmd == "off" or cmd == "quests" then
        Focus:SetMode("quests")
        say("Tracker: all quests.")
        return
    end
    if cmd == "ready" then
        local e = Focus:Entry()
        if not e then say("No dungeon focused.") return end
        local on = not Focus:IsManualReady(e.id)
        Focus:SetManualReady(e.id, on)
        say("%s: Ready %s.", e.name, on and "on" or "off")
        return
    end
    if cmd == "run" then
        local r = Run and Run:Current()
        if not r then say("No run being recorded.") return end
        local n = 0
        for _ in pairs(r.bosses or {}) do n = n + 1 end
        say("%s: %s, %d bosses, %d trash, %d deaths, %s XP, %s", r.name or "?", Run.FormatTime(Run:Elapsed(r)), n,
            r.trash or 0, r.deaths or 0, tostring(r.xp or 0), Run.FormatMoney(r.money or 0))
        return
    end
    local best
    for _, e in ipairs(Index:List()) do
        local name = e.name:lower()
        if name == cmd then best = e break end
        if not best and name:find(cmd, 1, true) then best = e end
    end
    if not best then say("No dungeon called \"%s\".", rest) return end
    Focus:SetDungeon(best.id, true)
    Focus:SetMode("dungeon")
    Focus:SetJournal(best.id)
    say("Tracker: Dungeon mode for %s.", best.name)
end

-- /aatlas dungeon why <quest>: what the focused dungeon makes of a quest.
function Core:DungeonWhy(arg)
    local Focus, Plan, Catalog, State = Q.DungeonFocus, Q.DungeonPlan, Q.Catalog, Q.State
    local e = Focus and Focus:Entry()
    if not e then say("No dungeon focused: /aatlas dungeon <name> first.") return end
    local plan = Focus:Plan()
    if not plan then say("%s: no plan yet (the quest data is still loading).", e.name) return end
    -- The quest: an id, else the first in the log, then in the dungeon's
    -- rows, whose name holds the text.
    local id = tonumber(arg)
    local text = arg:lower()
    if not id then
        for _, q in ipairs(State and State.Quests or {}) do
            if (q.title or ""):lower():find(text, 1, true) then id = q.questID break end
        end
    end
    if not id then
        for _, r in ipairs(plan.quests or {}) do
            for _, qid in ipairs({ r.id, r.step }) do
                if not id and (Catalog:GetName(qid) or ""):lower():find(text, 1, true) then id = qid end
            end
        end
    end
    if not id then say("No quest \"%s\" in your log or in %s's list.", arg, e.name) return end
    local q = State and State:GetQuest(id)
    say("%s (%d), on %s (key %s, phase %s):", Catalog:GetName(id) or "?", id, e.name, tostring(e.key), tostring(plan.phase))
    if q then
        say("  in your log, %s; tracker heading: %s", q.ready and "complete" or "not complete", tostring(Focus:GroupFor(q, plan)))
        say("  shown in Dungeon mode: %s", tostring(plan.allow and plan.allow[id] == true))
        say("  work outside the dungeon: %s", tostring(Plan.WorkOutside(q)))
        for i, o in ipairs(q.objectives or {}) do
            local geo = Catalog:GetObjectiveGeo(id, i)
            say("    objective %d \"%s\" %s: %d outdoor spot(s), dungeons %s", i, tostring(o.text),
                o.finished and "done" or "to do", geo and geo.n or 0,
                geo and geo.dungeons and table.concat(geo.dungeons, ",") or "none")
        end
    else
        say("  not in your log")
    end
    say("  done in dungeon %s; chain_waits %s; turned in inside: %s", tostring(Catalog:GetQuestDungeon(id)),
        tostring(Catalog:ChainWaits(id)), tostring(Catalog:TurnInInside(id, e.key) and true or false))
    local any = false
    for _, r in ipairs(plan.quests or {}) do
        if r.id == id or r.step == id then
            any = true
            say("  journal row %s (%d): state %s, step %s%s%s%s%s%s", Catalog:GetName(r.id) or "?", r.id, tostring(r.state),
                tostring(r.step), r.workInside and ", work inside" or "", r.turnInInside and ", turn in inside" or "",
                r.waitsIn and (", waits in " .. r.waitsIn) or "", r.outside and ", outside" or "",
                r.dupOf and (", shown as " .. r.dupOf) or "")
        end
    end
    if not any then
        local folded = plan.folded and plan.folded[id]
        say(folded and ("  folded into %d's chain (not a row of its own)"):format(folded) or "  on no journal row of this dungeon")
    end
end

function Core:Slash(rest)
    rest = (rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, arg = rest:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()

    if cmd == "" or cmd == "status" then
        self:PrintStatus()
    elseif cmd == "tracker" then
        self:SetOpt("TrackerShown", not self:Opt("TrackerShown"))
        say("quest tracker %s", onOff(self:Opt("TrackerShown")))
    elseif cmd == "arrow" then
        self:SetOpt("ArrowShown", not self:Opt("ArrowShown"))
        say("routing arrow %s", onOff(self:Opt("ArrowShown")))
    elseif cmd == "auto" then
        self:SetOpt("AutoTrack", not self:Opt("AutoTrack"))
        say("auto-track closest quest %s", onOff(self:Opt("AutoTrack")))
    elseif cmd == "blizz" then
        self:SetOpt("HideBlizzTracker", not self:Opt("HideBlizzTracker"))
        say("Blizzard quest tracker %s", self:Opt("HideBlizzTracker") and "hidden" or "shown")
    elseif cmd == "journal" or cmd == "list" then
        if Q.List then Q.List:Toggle() end
    elseif cmd == "key" then
        if Q.Items then Q.Items:SlashKey(arg) end
    elseif cmd == "areas" then
        self:SetOpt("ShowQuestAreas", not self:Opt("ShowQuestAreas"))
        say("quest areas on the map %s", onOff(self:Opt("ShowQuestAreas")))
    elseif cmd == "patrols" then
        self:SetOpt("ShowPatrolPaths", not self:Opt("ShowPatrolPaths"))
        say("patrol paths on the map %s", onOff(self:Opt("ShowPatrolPaths")))
    elseif cmd == "hide" or cmd == "unhide" then
        local Pins = Q.Pins
        if arg == "all" and cmd == "unhide" then
            Pins:UnhideAll()
            say("every hidden quest is back on the map")
        elseif tonumber(arg) then
            Pins:SetHidden(tonumber(arg), cmd == "hide")
            say("quest %d %s", tonumber(arg), cmd == "hide" and "hidden from the map" or "back on the map")
        else
            local list = {}
            for id in pairs(self:ProfileTable("HiddenQuests")) do
                list[#list + 1] = ("%d %s"):format(id, Q.Catalog:GetName(id) or "?")
            end
            table.sort(list)
            say("hidden quests: %s", #list > 0 and table.concat(list, ", ") or "none")
            say("/aatlas quest hide <questID> | unhide <questID> | unhide all")
        end
    elseif cmd == "trackall" then
        if Q.State then Q.State:WatchAll() end
        say("tracking every quest in the log")
    elseif cmd == "route" then
        local id = tonumber(arg)
        if Q.Routing then
            if id then
                Q.Routing:SetManualQuest(id)
                say("routing to quest %d", id)
            else
                Q.Routing:ClearManual()
                say("manual route cleared")
            end
        end
    elseif cmd == "debug" then
        if Q.Debug then
            say("quest debug mode %s", onOff(Q.Debug:Toggle()))
        end
    elseif cmd == "dump" then
        local id = tonumber(arg)
        if not id and Q.Routing and Q.Routing.Target then id = Q.Routing.Target.questID end
        if id then
            self:DumpQuest(id)
        else
            say("usage: /aatlas quest dump <questID>")
        end
    else
        say("/aatlas quest - status")
        say("/aatlas quest tracker | arrow | auto | blizz - toggle that piece")
        say("/aatlas quest journal - the Quest Journal (/aatlas quest list works too)")
        say("/aatlas quest key <KEY> - bind \"use the nearest quest item\" (no key: show it)")
        say("/aatlas quest areas | patrols - toggle shaded quest areas / patrol paths")
        say("/aatlas quest hide <questID> | unhide <questID|all> - quests kept off the map")
        say("/aatlas quest trackall - put every quest back on the tracker")
        say("/aatlas quest route <questID> - route to a quest (no id: clear)")
        say("/aatlas quest dump <questID> - database vs. live data for one quest")
        say("/aatlas quest debug - quest debug mode: browse quests by zone, simulate having them")
    end
end
