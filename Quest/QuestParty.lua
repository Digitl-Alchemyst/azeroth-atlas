---------------------------------------------------------------------------------------
-- Azeroth Atlas | Quest/QuestParty.lua
--
-- Which party / raid members have a quest in their log:
--   * the game's C_QuestLog.IsUnitOnQuest(unit, questID): works for
--     everyone in the group, addon or not (Carbonite.Quests uses it too)
--   * and, for anything the game won't say (a secret value, a member out
--     of range), the quest ids other Azeroth Atlas users share over the
--     group channel ("Q" messages).
-- QuestList / QuestTracker put the count after the title ("[2]") and the
-- names in the tooltip (Party:Badge, Party:AddTooltip). Fires
-- QUEST_PARTY_CHANGED when the answer may have changed.
--
-- The game tells no addon another player's objective counts, so Azeroth
-- Atlas users also share their progress ("O" messages); the tooltip shows
-- it beside each name. Members running Questie instead have theirs read
-- from Questie's own messages (Quest/QuestieComms.lua, Party:SetQuestie).
-- Anyone else shows as on the quest, progress unknown.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Party = {}
Q.Party = Party

local PREFIX = "AzerothAtlas1"
local SEND_GAP = 3          -- seconds between two quest-list messages of ours
local CHUNK = 220           -- addon messages carry at most 255 bytes
local SHARED_TTL = 300      -- forget a member's shared list after this long
local BADGE = "|cff80c8ff[%d]|r"

local function readable(v)
    return v ~= nil and not (issecretvalue and issecretvalue(v))
end

local groupChannel = AzerothAtlas.GroupChannel   -- Util/Group.lua

-- The group's units other than the player.
local function groupUnits()
    local list = {}
    if IsInRaid() then
        for i = 1, 40 do
            local u = "raid" .. i
            if UnitExists(u) and not UnitIsUnit(u, "player") then list[#list + 1] = u end
        end
    elseif IsInGroup() then
        for i = 1, 4 do
            local u = "party" .. i
            if UnitExists(u) then list[#list + 1] = u end
        end
    end
    return list
end

local function unitName(unit)
    local first, last = UnitName(unit)
    if not readable(first) or first == "" then return nil end
    if readable(last) and last ~= "" then return first .. " " .. last end
    return first
end

---------------------------------------------------------------------------------------
-- Shared lists (other Azeroth Atlas users)
---------------------------------------------------------------------------------------

-- [first name] = { set = { [questID] = true }, t, pending = { ... },
--   progress = { [questID] = { ready = bool, obj = { { have, need }, ... } } },
--   pt, ppending = { ... } }
local shared = {}

local function senderBase(sender)
    return readable(sender) and sender:match("^([^%-]+)") or nil
end

local lastSent, lastSentAt, sendQueued = nil, 0, false
local queueProgress                -- below
local function sendQuests()
    sendQueued = false
    local channel = groupChannel()
    if not channel or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then
        lastSent = nil
        return
    end
    local State = Q.State
    local ids = {}
    for _, q in ipairs(State and State.Quests or {}) do
        if not q.simulated then ids[#ids + 1] = q.questID end     -- QuestDebug.lua
    end
    table.sort(ids)
    local all = table.concat(ids, ",")
    if all == lastSent and GetTime() - lastSentAt < SHARED_TTL / 2 then return end
    lastSent, lastSentAt = all, GetTime()
    -- "Q|part|of|ids": parts make one list together; part 1 starts a new one.
    local parts, cur = {}, ""
    for _, id in ipairs(ids) do
        local add = (cur == "" and "" or ",") .. id
        if #cur + #add > CHUNK then
            parts[#parts + 1] = cur
            cur = tostring(id)
        else
            cur = cur .. add
        end
    end
    parts[#parts + 1] = cur
    for i, p in ipairs(parts) do
        pcall(C_ChatInfo.SendAddonMessage, PREFIX, ("Q|%d|%d|%s"):format(i, #parts, p), channel)
    end
end

local function queueSend()
    queueProgress()
    if sendQueued then return end
    sendQueued = true
    local wait = math.max(0.5, SEND_GAP - (GetTime() - lastSentAt))
    C_Timer.After(wait, function() pcall(sendQuests) end)
end

-- Our progress on every quest: "id:r" when ready to turn in, else
-- "id:have/need,have/need" in objective order (an objective with no
-- count: 1/1 done, 0/1 not). Quests joined by ";", sent in parts of at
-- most CHUNK bytes as "O|part|of|entries", only when it changed. Not "P":
-- that letter is PlayerBlips' position message on guild and whisper.
local lastProgress, progressQueued, lastProgressAt = nil, false, 0
local function sendProgress()
    progressQueued = false
    local channel = groupChannel()
    if not channel or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then
        lastProgress = nil
        return
    end
    local State = Q.State
    local entries = {}
    for _, q in ipairs(State and State.Quests or {}) do
        if not q.simulated then
            if q.ready then
                entries[#entries + 1] = q.questID .. ":r"
            else
                local counts = {}
                for _, o in ipairs(q.objectives or {}) do
                    local need, have = tonumber(o.numRequired), tonumber(o.numFulfilled)
                    if not need or need <= 0 then
                        need, have = 1, o.finished and 1 or 0
                    end
                    counts[#counts + 1] = (have or 0) .. "/" .. need
                end
                entries[#entries + 1] = q.questID .. ":" .. table.concat(counts, ",")
            end
        end
    end
    table.sort(entries)
    local all = table.concat(entries, ";")
    if all == lastProgress and GetTime() - lastProgressAt < SHARED_TTL / 2 then return end
    lastProgress, lastProgressAt = all, GetTime()
    local parts, cur = {}, ""
    for _, e in ipairs(entries) do
        local add = (cur == "" and "" or ";") .. e
        if #cur + #add > CHUNK then
            parts[#parts + 1] = cur
            cur = e
        else
            cur = cur .. add
        end
    end
    parts[#parts + 1] = cur
    for i, part in ipairs(parts) do
        pcall(C_ChatInfo.SendAddonMessage, PREFIX, ("O|%d|%d|%s"):format(i, #parts, part), channel)
    end
end

function queueProgress()           -- the local declared above sendQuests
    if progressQueued then return end
    progressQueued = true
    C_Timer.After(1, function() pcall(sendProgress) end)
end

local function readProgress(e, part, total, list)
    if part == 1 then e.ppending = {} end
    e.ppending = e.ppending or {}
    for entry in (list or ""):gmatch("[^;]+") do
        local id, rest = entry:match("^(%d+):(.*)$")
        id = tonumber(id)
        if id then
            local rec = { obj = {} }
            if rest == "r" then
                rec.ready = true
            else
                for have, need in rest:gmatch("(%d+)/(%d+)") do
                    rec.obj[#rec.obj + 1] = { tonumber(have), tonumber(need) }
                end
            end
            e.ppending[id] = rec
        end
    end
    if part == total then
        e.progress, e.ppending, e.pt = e.ppending, nil, GetTime()
        Party:Changed()
    end
end

local GROUP_CHANNELS = AzerothAtlas.GROUP_CHANNELS

local function onMessage(prefix, msg, channel, sender)
    if prefix ~= PREFIX or not GROUP_CHANNELS[channel] or not readable(msg) then return end
    local kind, part, total, list = strsplit("|", msg)
    -- "P" on a group channel is progress from a build before 2.0.0, which
    -- used that letter; drop it once nobody runs one.
    if kind == "P" then kind = "O" end
    if kind ~= "Q" and kind ~= "O" then return end
    local base = senderBase(sender)
    if not base or base == UnitName("player") then return end
    part, total = tonumber(part), tonumber(total)
    if not part or not total then return end
    local e = shared[base] or {}
    shared[base] = e
    if kind == "O" then return readProgress(e, part, total, list) end
    if part == 1 then e.pending = {} end
    e.pending = e.pending or {}
    for id in (list or ""):gmatch("%d+") do e.pending[tonumber(id)] = true end
    if part == total then
        e.set, e.pending, e.t = e.pending, nil, GetTime()
        Party:Changed()
    end
end

---------------------------------------------------------------------------------------
-- Who's on a quest
---------------------------------------------------------------------------------------

local cache, cacheSerial = {}, 0

function Party:Changed()
    wipe(cache)
    cacheSerial = cacheSerial + 1
    EventBus:Fire("QUEST_PARTY_CHANGED")
end

---------------------------------------------------------------------------------------
-- Questie users' progress (Quest/QuestieComms.lua decodes their messages)
---------------------------------------------------------------------------------------

-- [UnitName(unit)] = { [questID] = { ready, obj = { { have, need } } } }.
-- No time limit: Questie sends a quest only when it changes. Wiped on
-- leaving the group; a quest is dropped when they say it left their log.
local questie = {}

local changeQueued = false
local function changedLater()
    if changeQueued then return end
    changeQueued = true
    C_Timer.After(0.5, function()
        changeQueued = false
        Party:Changed()
    end)
end

-- The group member who sent a message -> the key both stores use
-- (UnitName's first return), or nil for anyone outside the group and for
-- us. Forever names are "First Last"; senders arrive as that, or with a
-- hyphen, or with a realm after one.
function Party.MemberOf(sender)
    if not readable(sender) or sender == "" then return nil end
    local plainName = sender:gsub("%-", " ")
    local base = senderBase(sender)
    for _, unit in ipairs(groupUnits()) do
        local first = UnitName(unit)
        local full = unitName(unit)
        if readable(first) and (sender == full or plainName == full or base == full
                or sender == first or base == first) then
            return first
        end
    end
    return nil
end

function Party:SetQuestie(key, questID, rec)
    local log = questie[key] or {}
    questie[key] = log
    log[questID] = rec
    changedLater()
end

function Party:DropQuestie(key, questID)
    local log = questie[key]
    if log and log[questID] then
        log[questID] = nil
        changedLater()
    end
end

-- { { name, class }, ... } of group members with this quest, sorted.
function Party:GetMembers(questID)
    if not questID or not IsInGroup() then return nil end
    local hit = cache[questID]
    if hit then return hit end
    local list, seen = {}, {}
    local api = C_QuestLog and C_QuestLog.IsUnitOnQuest
    local now = GetTime()
    for _, unit in ipairs(groupUnits()) do
        local base = UnitName(unit)
        local on
        if api then
            local ok, r = pcall(api, unit, questID)
            if ok and readable(r) then on = r and true or false end
        end
        local fromQuestie = readable(base) and questie[base] and questie[base][questID]
        if on == nil and readable(base) then
            local e = shared[base]
            if e and e.set and now - (e.t or 0) < SHARED_TTL then on = e.set[questID] and true or false end
            if not on and fromQuestie then on = true end
        end
        if on and readable(base) and not seen[base] then
            seen[base] = true
            local _, class = UnitClass(unit)
            local e = shared[base]
            -- Their own Azeroth Atlas "O" first, then what their Questie said.
            local progress = e and e.progress and now - (e.pt or 0) < SHARED_TTL and e.progress[questID] or nil
            progress = progress or fromQuestie or nil
            list[#list + 1] = { name = unitName(unit) or base, class = class, progress = progress }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    cache[questID] = list
    return list
end

-- For the quest list's Party view (Carbonite's Party tab). Every other
-- group member and the quests we know they have: their whole log when
-- they run Azeroth Atlas (their shared list), else only the quests in OUR
-- log the game says they're on.
--   { { name, class, level, unit, full = bool, quests = { id, ... } }, ... }
function Party:GetMemberLogs()
    local out = {}
    if not IsInGroup() then return out end
    local State = Q.State
    local api = C_QuestLog and C_QuestLog.IsUnitOnQuest
    local now = GetTime()
    for _, unit in ipairs(groupUnits()) do
        local base = UnitName(unit)
        if readable(base) then
            local _, class = UnitClass(unit)
            local m = { name = unitName(unit) or base, class = class, level = UnitLevel(unit),
                unit = unit, quests = {} }
            local e = shared[base]
            if e and e.set and now - (e.t or 0) < SHARED_TTL then
                m.full = true
                for id in pairs(e.set) do m.quests[#m.quests + 1] = id end
            elseif questie[base] and next(questie[base]) then
                -- Questie sends its whole log when we join (QuestieComms.lua).
                m.full = true
                for id in pairs(questie[base]) do m.quests[#m.quests + 1] = id end
            elseif api then
                for _, q in ipairs(State and State.Quests or {}) do
                    local ok, r = pcall(api, unit, q.questID)
                    if ok and readable(r) and r then m.quests[#m.quests + 1] = q.questID end
                end
            end
            table.sort(m.quests)
            out[#out + 1] = m
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- " [2]" after a title when anyone else in the group has the quest.
function Party:Badge(questID)
    local list = self:GetMembers(questID)
    if not list or #list == 0 then return "" end
    return " " .. BADGE:format(#list)
end

-- An objective's name without its count: "Troll Temper: 3/20" and
-- "3/20 Troll Temper" -> "Troll Temper".
local function objectiveName(text)
    text = tostring(text or "")
    text = text:gsub("%s*:%s*%d+%s*/%s*%d+%s*$", "")
    text = text:gsub("^%s*%d+%s*/%s*%d+%s+", "")
    return text
end

local function allDone(p)
    if p.ready then return true end
    if #p.obj == 0 then return false end
    for _, o in ipairs(p.obj) do
        if o[1] < o[2] then return false end
    end
    return true
end

-- Each member's progress beside their name: "Ready to turn in", the count
-- for a one-objective quest, else a line per objective (named from our own
-- log: same quest, same order).
function Party:AddTooltip(questID)
    local list = self:GetMembers(questID)
    if not list or #list == 0 then return end
    local mine = Q.State and Q.State.GetQuest and Q.State:GetQuest(questID)
    local objs = mine and mine.objectives or {}
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(("Also on this quest (%d):"):format(#list), 0.5, 0.78, 1)
    for _, m in ipairs(list) do
        local c = m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
        local cr, cg, cb = c and c.r or 1, c and c.g or 1, c and c.b or 1
        local p = m.progress
        if not p then
            GameTooltip:AddDoubleLine("  " .. m.name, "progress unknown", cr, cg, cb, 0.5, 0.5, 0.5)
        elseif allDone(p) then
            GameTooltip:AddDoubleLine("  " .. m.name, "Ready to turn in", cr, cg, cb, 0.4, 1, 0.4)
        elseif #p.obj == 1 then
            local o = p.obj[1]
            GameTooltip:AddDoubleLine("  " .. m.name, o[1] .. "/" .. o[2], cr, cg, cb, 1, 1, 1)
        else
            GameTooltip:AddLine("  " .. m.name, cr, cg, cb)
            for i, o in ipairs(p.obj) do
                local name = objs[i] and objectiveName(objs[i].text) or ("Objective " .. i)
                if o[1] >= o[2] then
                    GameTooltip:AddDoubleLine("      " .. name, o[1] .. "/" .. o[2], 0.5, 0.75, 0.5, 0.4, 1, 0.4)
                else
                    GameTooltip:AddDoubleLine("      " .. name, o[1] .. "/" .. o[2], 0.9, 0.9, 0.9, 1, 1, 1)
                end
            end
        end
    end
end

---------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("UNIT_QUEST_LOG_CHANGED")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
local changePending = false
local function changedSoon()
    if changePending then return end
    changePending = true
    C_Timer.After(1, function()
        changePending = false
        Party:Changed()
    end)
end
frame:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_ADDON" then
        pcall(onMessage, ...)
    elseif event == "GROUP_ROSTER_UPDATE" then
        if not IsInGroup() then
            wipe(shared)
            wipe(questie)
        end
        lastSent, lastProgress = nil, nil      -- someone new may need our list
        queueSend()
        changedSoon()
    elseif event == "UNIT_QUEST_LOG_CHANGED" then
        local unit = ...
        if unit == "player" then queueSend() end
        changedSoon()
    elseif event == "QUEST_LOG_UPDATE" then
        queueSend()
    else
        queueSend()
        changedSoon()
    end
end)
-- Our counts change once the log is read again (QuestState.lua), which is
-- after the game's own event.
EventBus:Subscribe("QUEST_STATE_CHANGED", function() queueProgress() end)

if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end
