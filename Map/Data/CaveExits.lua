---------------------------------------------------------------------------------------
-- Azeroth Atlas | Map/Data/CaveExits.lua
--
-- HAND-MAINTAINED. Where caves open to the outside, marked on the cave maps
-- (Map/MinimapEngine.lua, UpdateCaveMap). No source we read places cave
-- mouths (Blizzard's map tables, QuestieDB, Carbonite), so the addon
-- records them in game, where the game's indoors flag flips inside a
-- cave's map (AzerothAtlasDB.global.CaveExits); checked ones are copied
-- here so every player gets them.
--   [zone uiMap] = { { x, y }, ... }   zone percent
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
AzerothAtlas.CaveExits = {
}
