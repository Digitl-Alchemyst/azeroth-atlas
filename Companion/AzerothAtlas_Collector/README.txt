Azeroth Atlas Collector
=======================

A small addon that records quest data while you play, to improve
Azeroth Atlas's quest locations. It has no window and no map - it just
notes:

  - where quest givers and turn-ins stand
  - where objectives get done (and, in dungeons, which room)
  - what each quest item dropped from, and how often

No character names are stored.

It comes with Azeroth Atlas (both folders are in the same download) and
records while you use it; Azeroth Atlas puts what it records on its map
straight away. It also runs on its own, without Azeroth Atlas.

Install
-------
Put the "AzerothAtlas_Collector" folder in:
  World of Warcraft\_forever_\Interface\AddOns\
(Azeroth Atlas's download already holds it - copy both folders.) Make
sure it's ticked in the AddOns list at character select. On its own,
chat says "Azeroth Atlas Collector: recording quest data" when you log
in; with Azeroth Atlas, type /aatlas collect to see what it has.

Then just quest as normal. Everything is saved on its own as you play.

Sending the data
----------------
1. Log out (or type /reload) - that's when the game writes the file.
2. Send this file:
     World of Warcraft\_forever_\WTF\Account\<YOUR ACCOUNT>\SavedVariables\AzerothAtlas_Collector.lua

You can keep playing and send it again later - newer files replace the
older ones, nothing gets counted twice.

Commands
--------
  /aacollect            what's been recorded so far
  /aacollect off | on   pause or resume recording
  /aacollect clear yes  forget everything recorded

With Azeroth Atlas, /aatlas collect and Settings > Debug do the same.
