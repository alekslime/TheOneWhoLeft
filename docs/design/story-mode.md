# Story mode

Status: **first playable version of every level is built** (`scenes/story/`, in the order below).
Waves stay in the game as their own menu entry (ENDLESS).

Decided by the owner: all four space tricks; enemies placed at points, not waves; the wife is a
scene and a fight at once; the daughter is a dead ghost; the old halls are reworked into levels that
can be edited in the editor. The Forest from the README is left out: the fall through the study floor
is a stronger way into Hell than a walk would be.

## The idea in one line

The halls bend the way memory does. Every impossible space is something he refused to look at,
and the levels only make sense once he stops looking away.

## What really happened (draft)

He did come home from the war. He went up to his study, locked the door and stayed there for four
years. His wife pushed letters under the door and he pushed them back unopened. One winter the two of
them died on the other side of it.

The daughter is still playing house. The house, Hell and Heaven are rooms of the doll's house he
built for her, and he is the doll. Every strange thing follows from that one fact:

| In the game | Why |
|---|---|
| He has no face | She could not remember it |
| Rooms repeat, turn over, drop him | She picks the house up and starts again |
| The eyes, the Wheel, "the god" | Her, looking in |
| The hung ones, the believers | Dolls of him that came out wrong |
| The letters in his own handwriting | He was home. He sent them back himself |
| The Warden | The part of him that kept the door shut |
| Home "four harvests" late | The war was over. The four years were the locked door |

Order of telling: the Cellar and the letters say he was upstairs; The Rooms and the Guest House say he
is a doll; the Stairway and Heaven bring him to the inside of his own door, and he turns the key.

## Story outline

Each beat is one level or set piece. **Fight** marks a placed encounter; **Space** marks the
non-Euclidean trick the level is built around.

### Act I: The House (exists)
Unchanged. It ends in his locked study: "The war was the one thing you never talked about."
The study floor gives way.

### Act II: Hell, what he did by leaving

1. **The Cellar (under the House).** It is his own cellar, but too long. The jars are labelled
   with dates he was away.
   - Space, *impossible loop*: the stairs back up lead into the cellar again. The way out is to
     walk *down* into the dark you avoided.
   - Fight: the first believers, one at a time, in narrow aisles.
2. **The Hall of Hooks.** The cult's offerings: the things the family gave up while he was gone,
   hung like meat.
   - Space, *bigger on the inside*: a small door in a cupboard opens onto a cathedral-sized hall.
   - Fight: set ambushes at three points, with runners dropping from the hooks.
3. **The Long Corridor.** The letters, made into a place. Walking on goes nowhere.
   - Space, *impossible loop + gaze*: the way out is always a few steps behind your back, and it
     stays put only when you turn round.
   - Fight: none. Breather and story.
   - **The Rooms** (its own level, after the Corridor). Nothing to fight; every room is wrong. A pillar you
     walk round into another room, with no door anywhere; a tunnel longer inside than outside beside one
     that is shorter; a cube where you walk on the floor, a wall and the ceiling; a room with a box in
     it that holds the room; a floor that keeps giving way.
4. **The Abattoir.** "Salvation through suffering." The cult's machine.
   - Space, *gravity shift*: the conveyor carries you up the wall and onto the ceiling, and you
     fight upside down over the killing floor.
   - Fight: the biggest placed battle of Hell. Bloated enemies on the line.
5. **The Mansion (from the README).** A beautiful house with rooms prepared for guests, and
   portraits with no faces. Every hallway is a copy of the family house, rearranged.
   - Space, *recursive*: a hall with no ends, where you follow your own back, and two mirrors that go on
     forever. The dollhouse in the nursery shows the live ballroom, with her standing in it. The
     wardrobe leads into the same nursery six times as large, and there you walk into the dollhouse.
   - Scene fight: the wife. She cannot be shot. Look at her and she stands still and becomes real;
     look away too long and she comes for you. Her guests are there to make you look away. After
     three rounds she only wants to be seen.
6. **The Breach / The Warden.** The open-sky hell. The Warden "kept the others in," and he
   is the guard of this place. Boss fight, then the sky opens upward.

### Act III: Heaven, what was watching

7. **The Stairway (from the README).** A spiral staircase covered in eyes, the way up.
   - Space, *impossible loop*: the stair climbs forever until you look down the middle. The
     daughter's ghost stands there, always below you.
   - Fight: none. The quiet before Heaven.
8. **The Plaza (exists, reworked).** Heaven without anyone in it. "Nobody came to meet you."
   - Space: the avenue's far arch is its near arch (*loop + recursion*), and a shrine with room for
     one holds the rotunda (*bigger on the inside*).
   - Fight: two placed groups, one on each walk down the same avenue.
9. **The Wheel (same level).** The god that sees everything. Put out its eyes. When it is blind:
   "Nothing is watching now," and then he has to look at himself.
10. **Ending (exists).** "You were not blind because you could not see. You were blind because
    you chose not to look."

### The daughter
She died waiting. A ghost, seen from above on the Stairway, and once more beside her mother in the
light behind the Wheel, just before the ending.

## How each space trick works (and what it costs)

| Trick | How | Cost on integrated GPUs |
|---|---|---|
| Impossible loop | Invisible trigger plus an instant teleport between two identical-looking spots. No rendering trick. | Free |
| Bigger on the inside | A portal: a second camera looks straight through the opening (off-axis, its near plane is the opening), plus a seamless teleport when you cross. | One extra render per portal in sight, 5 at most per frame (2 with LOW GRAPHICS). |
| Recursive | The same, for the portals those cameras see, up to four deep; beyond that last frame's picture. | Takes from the same 5. |
| Invisible portal | A portal as large as the whole cross-section, with the room built the same on both sides. No frame, so nobody sees it. | As above. |
| Gravity shift | Rotate the player's up direction (and the camera) along authored surfaces. | Free to render. It needs changes to `player.gd` movement, which today assumes up is +Y. |

All of them are built as **reusable nodes** (`Portal`, `LoopTrigger`, `GravityZone`) that you drop
into a scene in the editor and wire with exported properties.

## Editing the levels

Open a scene in `scenes/story/` and move things. All of it is made of these nodes, with their settings in
the inspector (add one with "Add Child Node" and its name):

| Node | What it is |
|---|---|
| `KitBlock` | a wall, floor or box: size, surface, flesh, blood, solid |
| `KitStairs` | a flight of stairs with a smooth ramp under it |
| `KitDoor` | a block that slides up; fights open and close it |
| `KitProp` | barrel, sack, bottle rack, table, chair, bed, portrait, torch, lamp, candle, brazier, carcasses, column, arch |
| `EyeSwarm` | eyes on a wall that follow you |
| `Encounter` | a fight: who (`enemies`), where (its Marker3D children), what starts it (`trigger`), which doors shut (`lock`) and open (`reward`), which fight must come first (`after`) |
| `GazePoint` | something to look at, and what is said |
| `StoryTrigger` | lines said when you walk in |
| `LevelExit` | the way to the next scene |
| `Portal`, `LoopTrigger`, `GravityZone` | the space tricks |
| `Ghost`, `WifeScene`, `WheelFight`, `BehindYou`, `DaughterStairs` | one-off pieces of the story |

The root is a `StoryLevel` (title, opening lines, ambience). The retro screen of all of them is
`scenes/story/grade.tscn`.

- `tools/story_test.tscn` plays every level from start to exit. Run it after an edit. Its walking routes are
  fixed, so moving a wall into one needs a new route.
- `tools/story_tour.tscn -- out=<dir>` takes pictures of them.
- `tools/make_story_levels.tscn -- cellar` laid the levels out the first time. Running it again
  **overwrites** that level, edits included.

## Menu

`BEGIN` (story from the House) · `CHAPTERS` (every level above, all open) · `ENDLESS` (today's
wave mode, Hell or Heaven) · `QUIT`.

## Still open

- No boss bar for the Warden, the wife or the Wheel in story mode (the bar belongs to the wave HUD).
- No checkpoints: dying restarts the level.
- Difficulty is a first guess. It has only been tested by a script that cannot die.
