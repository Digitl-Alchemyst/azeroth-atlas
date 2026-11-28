Azeroth Atlas Collector
=======================

A small addon that records quest data while you play, to help improve
Azeroth Atlas's quest map. It has no window and no map - it just notes:

  - where quest givers and turn-ins stand
  - where objectives get done (and, in dungeons, which room)
  - what each quest item dropped from, and how often

No character names are stored.

Install
-------
Put the "AzerothAtlas_Collector" folder in:
  World of Warcraft\_forever_\Interface\AddOns\
Turn it on in the AddOns list at character select. When you log in, chat
says "Azeroth Atlas Collector: recording quest data".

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

If you also have the full Azeroth Atlas addon turned on, the collector
stays off by itself (Azeroth Atlas records the same data already).
