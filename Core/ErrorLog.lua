-- Azeroth Atlas | Core / ErrorLog
-- 2026-11-20 (user: "do you have any logging? Can you resolve any errors
-- in logs that are outstanding?"). The Logger only ever wrote to chat and
-- the game keeps no Lua error log, so an error seen in play was gone at
-- the next /reload. This keeps them, in the saved variables
-- (AzerothAtlasDB.global.ErrorLog), so they can be read back later -
-- in game with /aatlas errors, or straight from
-- WTF\Account\<account>\SavedVariables\AzerothAtlas.lua.
--
-- What is kept:
--   * every Logger warn / error line (all the pcall-guarded draw steps:
--     quest pins, quest overlay, dungeon pins, big map, ... log there);
--   * Lua errors raised in this addon's own files, through the game's
--     error handler: ours records the error, then hands it to the one
--     that was there before (the default popup, or BugSack's), unchanged.
-- The same message is kept once, with a count and its first / last time.
-- At most MAX entries; the oldest go first.

local AzerothAtlas = _G.AzerothAtlas

local ErrorLog = {}
AzerothAtlas.Core.ErrorLog = ErrorLog

local MAX = 100
local MSG_MAX, STACK_MAX = 600, 1200
local pending = {}          -- entries logged before the saved variables are loaded

local function now()
    return (date and date("%Y-%m-%d %H:%M:%S")) or "?"
end

local function store()
    local db = AzerothAtlas.db
    local global = db and db.global
    if type(global) ~= "table" then return nil end
    global.ErrorLog = global.ErrorLog or {}
    return global.ErrorLog
end

local function add(list, e)
    for _, old in ipairs(list) do
        if old.msg == e.msg and old.kind == e.kind then
            old.n = (old.n or 1) + (e.n or 1)
            old.last = e.last
            old.v = e.v
            if e.stack and not old.stack then old.stack = e.stack end
            return
        end
    end
    list[#list + 1] = e
    while #list > MAX do table.remove(list, 1) end
end

local function flush()
    local list = store()
    if not list then return end
    for _, e in ipairs(pending) do add(list, e) end
    for i = #pending, 1, -1 do pending[i] = nil end
end

-- kind: "error", "warn" or "lua"; tag: the logger's tag (or nil).
function ErrorLog:Add(kind, tag, msg, stack)
    msg = tostring(msg or "?")
    if #msg > MSG_MAX then msg = msg:sub(1, MSG_MAX) .. "..." end
    if stack and #stack > STACK_MAX then stack = stack:sub(1, STACK_MAX) .. "..." end
    local t = now()
    local e = {
        kind = kind, tag = tag, msg = msg, stack = stack, n = 1,
        first = t, last = t, v = AzerothAtlas.VERSION_STRING,
    }
    local list = store()
    if list then
        flush()
        add(list, e)
    else
        add(pending, e)
    end
end

function ErrorLog:GetEntries()
    flush()
    return store() or pending
end

function ErrorLog:Clear()
    local list = store()
    if list then for i = #list, 1, -1 do list[i] = nil end end
    for i = #pending, 1, -1 do pending[i] = nil end
end

---------------------------------------------------------------------------------------
-- Lua errors from our own files
---------------------------------------------------------------------------------------

local OWN_PATH = "AddOns[\\/]AzerothAtlas[\\/]"
-- 2026-12-02: the stack seen from the handler starts with the handler
-- itself (this file), so every addon's error used to look like ours
-- (13 of 20 saved entries were Quartz, Details, Titan and the like).
-- These lines are dropped before the stack is checked.
local OWN_FRAMES = "[^\n]*AzerothAtlas[\\/]Core[\\/]ErrorLog%.lua[^\n]*\n?"
local inHandler = false

local function install()
    if not (geterrorhandler and seterrorhandler) then return end
    local previous = geterrorhandler()
    seterrorhandler(function(msg, ...)
        if not inHandler then
            inHandler = true
            pcall(function()
                local text = tostring(msg)
                local stack = debugstack and debugstack(3) or nil
                if stack then stack = (stack:gsub(OWN_FRAMES, "")) end
                if text:find(OWN_PATH) or (stack and stack:find(OWN_PATH)) then
                    ErrorLog:Add("lua", nil, text, stack)
                end
            end)
            inHandler = false
        end
        if previous then return previous(msg, ...) end
    end)
end
install()

AzerothAtlas.Core.EventBus:Subscribe("AZEROTHATLAS_ENABLE", flush)

---------------------------------------------------------------------------------------
-- /aatlas errors [clear]
---------------------------------------------------------------------------------------

local function say(line)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(line) else print(line) end
end

AzerothAtlas.Core.SlashCommands:Register("errors", function(rest)
    rest = (rest or ""):lower()
    if rest == "clear" then
        ErrorLog:Clear()
        say("|cffc0c0ff[AzerothAtlas]|r error log cleared")
        return
    end
    local list = ErrorLog:GetEntries()
    if #list == 0 then
        say("|cffc0c0ff[AzerothAtlas]|r no errors logged")
        return
    end
    say(("|cffc0c0ff[AzerothAtlas]|r %d logged (newest last; /aatlas errors clear to empty):"):format(#list))
    for i = math.max(1, #list - 19), #list do
        local e = list[i]
        local color = (e.kind == "warn") and "|cffffd200" or "|cffff4040"
        say(("%s%s|r %s x%d  %s%s"):format(color, e.kind, tostring(e.last), e.n or 1,
            e.tag and ("[" .. e.tag .. "] ") or "", e.msg))
    end
end, "list the errors logged (and saved) since the log was last cleared; 'clear' empties it")
