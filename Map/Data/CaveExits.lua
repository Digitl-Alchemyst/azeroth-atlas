---------------------------------------------------------------------------------------
-- Azeroth Atlas | Map/Data/CaveExits.lua
--
-- HAND-MAINTAINED. Where caves open to the outside, marked on the cave maps
-- (Map/MinimapEngine.lua, UpdateCaveMap). No source we read places cave
-- mouths (Blizzard's map tables, QuestieDB, Carbonite), so the addon
-- records them in game, where the game's indoors flag flips inside a
-- cave's map (AzerothAtlasDB.global.CaveExits); checked ones are copied
-- here so every player gets them.
--   [zone uiMap] = { { x, y, cave = id }, ... }   zone percent; `cave` (an id in
--   Map/Data/CaveMaps*.lua) when it belongs to one cave only, where caves' rectangles
--   overlap. The game's own doorways for every cave are in Map/Data/CaveDoors.lua
--   (Tools/one_off_imports/gen_cave_insides.py); one here wins over them.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
AzerothAtlas.CaveExits = {
    -- Shadow Hold, Felwood: where the user stood in its doorway (screenshot
    -- 2026-12-03); the cave model's own origin is 3 yards off.
    [1448] = { { 35.37, 58.44, cave = "ShadowHold" } },
}
