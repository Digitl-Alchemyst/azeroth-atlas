# 11. Addon messages between players

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02.

The game won't tell an addon where your guildmates are, what quests your party has, or which room of a dungeon they're in. So every copy of Azeroth Atlas tells the others itself, through **addon messages**: chat lines the game delivers to addons only, never shown in anyone's chat window. Our own messages are only sent and read by Azeroth Atlas. We also read some other addons' messages (Questie, RareScanner, TomTom, Forever Dungeon Routes), and can answer Questie in its own format, so a player running one of those still shows up without running both addons ([Other addons' messages](#other-addons-messages)).

> For a JS developer: think `postMessage` between tabs, or a tiny pub/sub over a socket. There's no server: the game's chat system is the transport, a message is one short string, and every receiver must check where it came from before believing it.

## The rules of the channel

These come from the game, not from us:

- **One prefix per addon.** Every message carries a prefix the receiving addon registered (`C_ChatInfo.RegisterAddonMessagePrefix`). Ours is `AzerothAtlas1`. All five of our messages use it; the first letter of the text says which message it is.
- **255 bytes at most.** Anything longer has to be cut into parts (see [Long lists](#long-lists-sent-in-parts)).
- **The channel picks who hears it.** `GUILD` reaches everyone online in the guild, `PARTY`, `RAID` and `INSTANCE_CHAT` the group, `WHISPER` one named player.
- **You hear your own guild and group messages back.** Every receiver drops its own (by GUID or by name).
- **Anyone can send anything.** A message's text is whatever the sender typed. Only the channel and the sender's name are vouched for by the game, which is why each receiver checks the channel first.
- **Too many too fast gets throttled.** The game queues and then drops addon messages past a rate. Every sender here waits between messages (the timings below).

## Every message

| Letter | Message | Channel | Sent by | Read by | Switch |
| --- | --- | --- | --- | --- | --- |
| `P` | Your position | `GUILD`; `WHISPER` to online friends | `Map/PlayerBlips.lua` | `Map/PlayerBlips.lua` | Settings > Map > Layers & icons: share with guild (`ShareGuildPosition`), with friends (`ShareFriendPosition`); both on by default |
| `Q` | Your quest ids | Group | `Quest/QuestParty.lua` | `Quest/QuestParty.lua` | Always on in a group |
| `O` | Your objective counts | Group | `Quest/QuestParty.lua` | `Quest/QuestParty.lua` | Always on in a group |
| `R` | Your dungeon room | Group | `Map/DungeonRooms.lua` | `Map/DungeonRooms.lua` | Always on in a group |
| `K` | A boss kill | Group | `Quest/DungeonRun.lua` | `Quest/DungeonRun.lua` | Settings > Dungeons > Dungeon mode > The group (`DungeonShareKills`, on by default) |

"Group" means the first that applies of `INSTANCE_CHAT` (an instance group), `RAID`, `PARTY`. Every sender asks `AzerothAtlas.GroupChannel()` (`Util/Group.lua`), and every group receiver checks against `AzerothAtlas.GROUP_CHANNELS` from the same file, so they can't disagree.

Fields are joined with `|`. Text fields that could hold a `|` (names) have it removed before sending.

### `P`: your position

```
P|mapId|x|y|class|level|guid|full name
P|1446|52.31|27.80|WARRIOR|44|Player-5826-0A1B2C3D|Grommash Hellscream
```

- `x`, `y` are percent (0-100) on the zone map `mapId`, two decimals.
- **Never sent from inside an instance**, or when you're nowhere on a map.
- Guild: every 5 seconds (`GUILD_SEND_INTERVAL`). Friends: every 2 seconds the two friends waiting longest are whispered, each friend at most every 10 seconds (`FRIEND_TICK`, `FRIEND_PER_TICK`, `FRIEND_EVERY`), so a long friends list doesn't flood.
- **Read** only from `GUILD`, or from a `WHISPER` whose sender is on *your* friends list, so a stranger can't put a dot on your map. A message without a GUID is ignored (the very first build of this sent none, and it couldn't be told apart from your own).
- A dot is dropped 20 seconds after its last message (guild, `GUILD_TTL`) or 60 (friend-only, `FRIEND_TTL`).
- Drawn as green (guild) or yellow (friend) dots: [page 9](09-Map-Content.md#players).

### `Q`: your quest ids

```
Q|part|of|id,id,id,...
Q|1|1|93404,94734,96222
```

- Every quest in your log, sorted, except debug-mode fake ones (`q.simulated`).
- Sent when your log changes or the group changes, at least 3 seconds apart (`SEND_GAP`), and not again while unchanged unless 2.5 minutes have passed.
- Used by the quest list's Party view and the `[2]` count after a title. A member's list is forgotten 5 minutes after it was last sent (`SHARED_TTL`), and all lists when you leave the group.

### `O`: your objective counts

```
O|part|of|id:have/need,have/need;id:r;...
O|1|1|93404:0/1,1/1;94734:r
```

- One entry per quest, objectives in order. An objective with no count is `1/1` done or `0/1` not; `r` means ready to turn in.
- Sent a second after your counts change, and not again while unchanged unless 2.5 minutes have passed.
- Shown beside each member's name in quest tooltips ("4/10").
- **Old builds sent this as `P`.** A `P` on a group channel is still read as progress (`onMessage` in `Quest/QuestParty.lua`), so a member on 1.1.1 keeps showing their counts. Remove that line once nobody runs a build before 2.0.0. An old build can't read `O`, so it won't show *your* counts until it updates.

### `R`: your dungeon room

```
R|instanceId|room name|guid|full name
R|2994|Maximum Security|Player-5826-0A1B2C3D|Grommash Hellscream
```

- Inside a dungeon the game gives no position, only the room name over the minimap. See [page 8](08-Dungeon-Journal.md#the-map-side).
- Sent when the room changes (at least 2 seconds apart, `SEND_GAP`) and repeated every 10 seconds while inside (`RESEND`).
- **Taking it back:** on leaving a named room, one message with instance `0` tells the others to drop your glow. Nothing is sent when there was nothing to take back.
- A room is only believed when the instance's room data knows that name. A member not heard from for 35 seconds is dropped (`MEMBER_TTL`).

### `K`: a boss kill

```
K|instanceId|npcId|boss name
K|70|2748|Archaedas
```

- Sent when *you* record a boss kill, so a member who was dead, out of range or zoned out still sees the boss down in their run.
- A kill heard from the group is never sent on again (`how == "group"`), so messages can't bounce round the party.
- Only read while you're inside that same instance with a run going.

## Other addons' messages

The point is fewer addons doing the same job: a group member running Questie, RareScanner or TomTom instead of Azeroth Atlas still shows up, and you don't need to run those addons too. Each is read with the same checks as our own messages (below), inside `pcall`, and each has its own switch.

| Addon | Prefix | Read by | What we take | We send | Switch |
| --- | --- | --- | --- | --- | --- |
| Questie | `questie` | `Quest/QuestieComms.lua` | Group members' quest progress | Our progress, **only when you turn it on** | Settings > Quests > Progress & group: "Show Questie users' quest progress" (`QuestieRead`, on), "Send my quest progress to Questie users" (`QuestieShare`, **off**) |
| RareScanner | `RSTelemetry2` | `Quest/DungeonRares.lua` | When a world rare respawned, and how long that took | Nothing | Settings > Dungeons > Loot & rares (`RareScanRead`, on) |
| TomTom | `TOMTOM4` | `Map/Waypoints.lua` | Waypoints sent to the group or guild | Nothing | Settings > Map, beside "Act as TomTom" (`ReadTomTomWaypoints`, on) |
| Forever Dungeon Routes | `FDRGroup` | `Map/DungeonRooms.lua` | A group member's dungeon room | Nothing | Always on in a group |

### Questie

Questie's own group protocol (Questie 12.17, `Modules/Network/QuestieComms.lua`). A packet is a Lua table, written in Questie's binary format and cut into parts by AceComm when it's over 255 bytes:

```
{ ver = "0.0.0", msgVer = 5, msgId = 1,
  quest = { id = 93404, objectives = { { id = 258296, typ = "i", fin = true, ful = 8, req = 8 },
                                       { id = 254674, typ = "m", ful = 3, req = 10 } } } }
```

| `msgId` | Means | We read it | We send it |
| --- | --- | --- | --- |
| 1 | A quest's counts changed | Yes | When your counts change (2 s later, so a burst of kills is one message) |
| 2 | A quest left the log | Yes | When a quest leaves your log |
| 11 | "Send me your quest log" | Yes: we whisper our log back | Once when you join a group, and on login or `/reload` while in one |
| 12 | Part of a quest log, whispered to whoever asked | Yes | In answer to an 11, and to the group when you join or switch sharing on |

- **The format.** `QuestieComms.lua` has its own small reader and writer for Questie's format, written from the format, not copied from Questie. Questie doesn't need to be installed. The tests hold bytes that Questie's own writer produced, and check that we read them and write the same.
- **Objective ids.** Questie files a member's objective under the mob, item or object it's about (`m_1234`), and shows it when that thing is hovered. We send those ids from `Quest/Data/QuestieObjectiveIds.lua`, made from QuestieDB by `Tools/one_off_imports/gen_questie_objective_ids.py` with Questie's own objective order. Without an id, a Questie user still gets our counts on their party map pins, but not on their tooltips.
- **Courtesy.** Sending is off until the player turns it on. Our version goes out as `0.0.0`, which is lower than every Questie, so no Questie user is ever told to update. Nothing goes to the group in a raid over 15 or a battleground (Questie's own rule). At most one message a second leaves our queue, and at most one answer to the same player every 30 s. A debug-mode fake quest (`q.simulated`) is never sent.
- **Where it ends up.** Questie progress goes into `Party` beside our own `O` (`Party:SetQuestie`). If a member runs both addons, our fresh `O` wins. It isn't timed out (Questie only sends a quest when it changes); it's cleared when you leave the group, and a quest is dropped on a 2.
- **Its version.** We read only `msgVer` 5. If Questie changes its format it will raise that number. We'd then ignore its messages, and it would ignore ours, until `QuestieComms.lua` is updated.

### RareScanner

RareScanner users tell their guild and group when they see a world rare alive again after seeing it die. The message is items joined by `|`; we read the sightings:

```
S,npcID,spawnTime,respawnSeconds,shard[,gap][,offlineSeconds][,L]
S,61,1764700000,900,0-0-0,,,L
```

- `spawnTime` is server time. A sighting less than half an hour old makes the rare's map pin glow as "seen". Its tooltip says "A guild / group member saw it spawn n min ago", with a note that it may be another layer.
- `respawnSeconds` is how long it was down. It's an upper limit, because the rare may have been up a while before they saw it. A clean time (no `gap`, not offline in between) is kept: the last 5 per rare, per character. The tooltip shows the middle one: "Respawn: about n min", or "Respawns in about n min" after you saw it die.
- Read from `GUILD` and the group only. RareScanner's whispers are its history sync (old samples), and its `Q`, `C` and `K` items are ignored. Only rares we know (our data, or learned) count.

### TomTom

TomTom's "Send waypoint to" party, raid or guild sends `mapId:x:y:title`, with x and y from 0 to 1.

- When the real TomTom is enabled it takes them itself, so we don't.
- Otherwise the waypoint is added to our list without moving the arrow off your current goto, and you get a chat line: "(name) sent a waypoint: ...".
- Read from `GUILD` and the group only. TomTom itself also takes whispers from anyone; we don't.
- At most one a second from each player. Escape codes (`|c`, `|H`, `|T`) are removed from the title, which is cut to 80 characters.

### Forever Dungeon Routes

`Map/DungeonRooms.lua` also registers **Forever Dungeon Routes'** prefix, `FDRGroup`, and reads its room message: `P<tab>dungeon key<tab>room`. The dungeon key goes through `FDRKeys` in `Map/Data/DungeonRoomData.lua` to our instance id. So a party member running FDR but not Azeroth Atlas still glows in their room. If someone runs both, our own `R` wins and they show once.

That `P` belongs to FDR's prefix. It has nothing to do with our `P`.

### Adding another addon

1. **Read its sending code**, not just its documentation: what it sends, on which channels, how often, and what its receiver checks. Note the version you read.
2. **Read; don't send** unless the user wants that addon's users to see us. If we do send: off by default, its own rules on group size and rate, and never anything that makes the other addon nag its users.
3. **Its channel rules or stricter.** Never trust a whisper or a guild message the other addon wouldn't.
4. **Capture real bytes** from the other addon's own writer for the tests, so a change that still passes still talks to it.
5. **Add it** to the table above, with its switch.

## Long lists sent in parts

`Q` and `O` can be longer than one message. They're cut into parts of at most 220 bytes (`CHUNK`, leaving room for the header), cut only between entries, and numbered `part|of`. The receiver starts a fresh list on part 1, adds each part, and swaps the finished list in on the last. A list missing a part is never shown half-built: the old one stays until a complete one arrives.

## Checks every receiver makes

The order varies a little by file; the set doesn't:

1. **The prefix is ours** (`AzerothAtlas1`).
2. **The channel is the one this message belongs on.** Group messages from `PARTY`, `RAID` or `INSTANCE_CHAT` only; positions from `GUILD` or a friend's `WHISPER` only.
3. **The text is readable.** In instances and combat the game can hand addons "secret" values that can't be compared; `readable()` / `plain()` skip them instead of erroring.
4. **The letter is the one this file handles.** Anything else is left for the other files.
5. **It isn't from you** (GUID or name).
6. **The numbers parse** (`tonumber`), and the place it names exists in our data.

Every receiver runs inside `pcall`, so a malformed message can't throw an error into the game.

## Adding a message

1. **Pick an unused letter.** Taken: `P`, `Q`, `O`, `R`, `K`. Don't reuse one, even on a different channel: that's how `P` ended up meaning two things.
2. **Keep it under 255 bytes**, or cut it into parts the way `Q` and `O` do.
3. **Throttle it.** A minimum gap between sends, and don't resend what hasn't changed.
4. **Check the channel first** on receipt (`AzerothAtlas.GROUP_CHANNELS` for group messages), then the letter, then the rest (the list above), all inside a `pcall`. Send with `AzerothAtlas.GroupChannel()`.
5. **Plan for older builds.** Old copies ignore a letter they don't know, which is fine. Changing what an existing letter carries is not: give the new shape a new letter, and keep reading the old one for a while.
6. **Add it** to the table on this page and to a test (`Tools/tests/party.lua` shows how to fake a party and read what's sent).

## Visible chat (not addon messages)

Some features post ordinary chat lines that everyone in the group sees, with or without the addon:

| What | Where | Sent by | Switch |
| --- | --- | --- | --- |
| Objective counts, finished objectives, ready to turn in | Group chat, about 1.5 s apart | `Quest/QuestNotify.lua` | Settings > Quests > Progress & group, three switches, all off by default |
| Share info, loot-table links, right-click menus' share | Group chat, split into lines under 255 characters | `Quest/QuestMenu.lua` (`ShareText`) | Only when you click it; out of a group the first line goes to your chat box instead |
| `Rolling Need on [item]` | Group chat | `Quest/DungeonWishlist.lua` | Settings > Dungeons > Loot & rares (`DungeonWishAnnounce`) |
| "All my <dungeon> quests are done!", once per visit | Group chat | `Quest/DungeonFocus.lua` (`CheckQuestsDone`), through `ShareText` | Settings > Dungeons > Dungeon mode > The group (`DungeonQuestsDoneAnnounce`, on by default) |

## Sharp edges

- **The `P` fallback in `QuestParty`.** Temporary, for builds before 2.0.0 (see [`O`](#o-your-objective-counts)).
- **No version in the messages.** A receiver can't tell which build sent something. So far a new letter has been enough; if a message ever needs to change shape in place, add a version field to the new letter rather than guessing.
- **Your position goes to the whole guild by default.** It stops inside instances, and both switches are in Settings > Map > Layers & icons.
- **Other addons' formats are theirs.** Questie, RareScanner and TomTom can change their messages in any update. Each reader drops what it doesn't understand, so a change makes the feature go quiet rather than break, and the tests' captured bytes show which version we were written against (Questie 12.17, RareScanner's `RSTelemetry2`, TomTom's `TOMTOM4`).
