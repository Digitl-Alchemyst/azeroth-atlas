-- Azeroth Atlas | Util / Group
-- The chat channel that reaches your whole group: an instance group
-- (dungeon finder, battleground) first, then a raid, then a party; nil
-- outside a group. Every group sender (addon messages and group chat
-- lines alike) uses this one, so they all pick the same channel.
-- Docs/Architecture/11-Addon-Messages.md.

local AzerothAtlas = _G.AzerothAtlas

-- The channels group messages arrive on. A group receiver drops anything
-- else: a guild message or a whisper can come from anyone.
AzerothAtlas.GROUP_CHANNELS = { PARTY = true, RAID = true, INSTANCE_CHAT = true }

function AzerothAtlas.GroupChannel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end
