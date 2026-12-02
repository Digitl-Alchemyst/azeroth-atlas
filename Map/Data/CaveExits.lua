---------------------------------------------------------------------------------------
-- Azeroth Atlas | Map/Data/CaveExits.lua
--
-- HAND-MAINTAINED. Where caves open to the outside, for the cave maps
-- (Map/MinimapEngine.lua, UpdateCaveMap). 2026-12-01 (user, in the Gaping
-- Chasm: "there is no enterance or exit marked on the map it might be
-- confusing to get out ... mark those for all caves where you can").
-- No source we read places cave mouths (Blizzard's map tables, QuestieDB,
-- Carbonite), so the addon records them in game - where the game's
-- indoors flag flips inside a cave's map (AzerothAtlasDB.global.CaveExits)
-- - and the ones checked are copied here so every player gets them.
--   [zone uiMap] = { { x, y }, ... }   zone percent
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
AzerothAtlas.CaveExits = {
}
