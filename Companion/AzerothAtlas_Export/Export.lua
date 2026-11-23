-- Azeroth Atlas (export) | Export.lua
-- A load-on-demand companion with nothing in it but a SavedVariables
-- table: Azeroth Atlas (Quest/QuestExport.lua) loads it when you export
-- your recorded quest data, fills AzerothAtlasExport, and the game writes
-- it to SavedVariables\AzerothAtlas_Export.lua at the next reload or
-- logout - a file holding only the export, without your settings.
AzerothAtlasExportLoaded = true
