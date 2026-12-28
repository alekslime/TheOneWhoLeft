# Story mode

Status: **first playable version of every level is built** (`scenes/story/`, in the order below).
Waves stay in the game as their own menu entry (ENDLESS).

Decided by the owner: all four space tricks; enemies placed at points, not waves; levels that can be
edited in the editor; a loud, simple myth in the manner of DOOM, DUSK and ULTRAKILL, told clearly.

## Nobody leaves Hell. One man did.

- **He** is the only soul who ever walked out of Hell. Nobody there knows his name, so they call him
  The One Who Left. He has hidden in a farmhouse for nine years, with the hole he climbed out of behind
  a locked door.
- **The Wheel** built Hell as a prison and watches every soul in it. It blinked once, when the Hostess
  drew its eye, and that is when he got out. It has not closed an eye since.
- **Why he goes back:** they have found him. He goes down to put out every eye the Wheel has, so that
  everybody can walk out.
- **Why the rooms are wrong:** after he escaped, Hell was rebuilt so that no road leads out.

- **The Blink:** he can do what the Wheel did. Eyes shut (Q), he sees the afterimage of the room, nothing
  can find him, and some things exist only there (`scenes/player/blink.gd`). Only for `SAFE` seconds: held
  longer the afterimage lasts longer, but he is no longer hidden, and the Lodger walks.
- **The Lodger:** the Wheel blinked once, and two of them got out. The other has no eyes, so nothing ever
  looked back at it, and it only walks while an eye is shut. It has lived in his house for nine years, in
  the half he never saw. It wants out for good, and for that the Wheel has to blink again. It is far off in
  the afterimage of most levels from the Cellar on, hunts him in Lights Out, says what it wants in the
  Other House, and in Heaven it walks into the eye while he keeps his own shut.

Rules for new lines: short and mean. Nobody knows his name or his face. The Wheel is "it". Say plainly
where he is and who is in the way. No family, no war, no guilt.

## Story outline

| Level | What it is | Space | Fight |
|---|---|---|---|
| **The House** | His hiding place. Somebody has been in it, and something is lying in his bed | | none |
| **The Cellar** | The believers dig toward his house from here. They were promised freedom for him. Their tunnel stops one wall short of his hideout | loop: the stairs up lead back down; a tunnel whose end gets no nearer (dolly zoom) | believers, one at a time |
| **The Hall of Hooks** | Those who tried to follow him. A hub: two levers open the far door; stairs scratched on the wall by one who remembered the way | bigger inside: a cupboard holds it; the tunnel they dug after him turns over every few seconds; the followers heaped into a ball with its own pull, walked right round to the lever underneath, out through a drain | ambushes at three points, one in the tunnel, one on the heap |
| **The Corridor** | The letters they sent him | loop and gaze: the way out is behind you | none |
| **The Rooms** | The part of Hell that was rebuilt | a pillar round into another room, two tunnels, a cube walked on all sides, a room in a box, a floor that keeps giving way | none |
| **Lights Out** | The ward for those who would not look at the Wheel. The lamps go out one by one, and the Lodger is in there with him | no light at all: the room is only seen as an afterimage; curtains and beds to find the switches between, beams over nothing; pools of lamplight the Lodger does not enter | the stitched, only hurt during an afterimage; a roll call, where one of the nine is not a patient; false medicine that bites |
| **The Abattoir** | Prisoners go in, guards come out. Eight rooms round a hub: three switches start the line | the corridor that never ends (dolly zoom), the way in heals over (changes when you look away), a cold store that grows behind you, a drum walked all the way round, the long way round the sorting room's walls, a window that shows the workshop from above, then up the wall, over the ceiling and back over the intake upside down | the biggest of Hell: a fight in every room, three waves in the workshop |
| **The Guest House** | A trap in the shape of a home. A guest book nobody signed out of; a dining room laid for sixteen and one at the head, with his name on the chair | recursive: a hall with no ends; the wardrobe makes you small, the dollhouse is the ballroom; the guests sit down while you look at the portraits | the Hostess: cannot be shot, only moves when you look away; then supper |
| **The Breach** | The prison yard. Two keys wake the Warden: one in his watch room, one at the top of the stairs he had broken | open sky; his tower is that night again whenever you look away; a door standing alone in the yard opens into the inside of an eye, walked all round, its pupil showing the yard from above; the missing steps are there only while you are not looking at them (go up backwards) | a fight for each key, then the Warden, who was on duty that night and was punished for it |
| **The Blind Spot** | What the Wheel missed the one time it blinked, adrift in the dark | floors that are only there in the afterimage; three doors, and the man running through the right one is him, nine years ago; a room that is another year at every blink; wreckage that is his house from one spot; a shut eye that opens when yours are shut | guards nobody can see: two embers, and the rest only after a blink |
| **The Other House** | His own house, and the half of it he never saw. The Lodger lived there | two houses in one: walls that are gone during the afterimage, and rooms that are only there then; a corridor with the Lodger once for every year | five of the same man, one of them real; then no fight: sit down at the table, and keep your eyes shut |
| **The Stairway** | The kid who climbed out behind him got this far. She knows the way up | loop: it climbs until you look down the middle | none |
| **Heaven** | Nobody is in it. It was only ever the guard tower | the endless mode's drowned marble city (heaven_arena.gd in story mode, run by story/heaven_story.gd): the gate opens behind you, the rotunda shuts on you; an impossible triangle over the plaza closes only from where you come in, the kid stands in the water's reflection with nobody above, and the causeway goes on until the third time | two groups in the plaza, then the Wheel; its last eye cannot be shot out: shut your eyes and let the Lodger walk to it until the Wheel blinks; after it, everybody it kept on the causeway |
| **Ending** | Every door in Hell opens. They walk out past him, and he is the last to leave. What is said depends on how many of the eleven names were found; the score's missing last note is played here | | |

## How each space trick works (and what it costs)

| Trick | How | Cost on integrated GPUs |
|---|---|---|
| Impossible loop | Invisible trigger plus an instant teleport between two identical-looking spots. No rendering trick. | Free |
| Bigger on the inside | A portal: a second camera looks straight through the opening (off-axis, its near plane is the opening), plus a seamless teleport when you cross. | One extra render per portal in sight, 5 at most per frame (2 with LOW GRAPHICS). |
| Recursive | The same, for the portals those cameras see, up to four deep; beyond that last frame's picture. | Takes from the same 5. |
| Invisible portal | A portal as large as the whole cross-section, with the room built the same on both sides. No frame, so nobody sees it. | As above. |
| Gravity shift | Rotate the player's up direction (and the camera) along authored surfaces. A zone can also pull toward an axis (walk the inside of a drum) or turn while you stand in it. | Free to render. |
| Changes when you look away | `UnseenSwap`: one child per version of a place; it moves on to the next once the player's camera has not seen it for a moment. | Free. |
| Only while unseen | `OnlyUnseen`: each child is there only while the camera is not on it (steps you climb backwards). | Free. |
| A small world | `KitBall` with a `GravityZone` in SPHERE mode: walk all the way round it (outward pull), or round its inside (`hollow`, inward pull). | Free; the ball is one sphere mesh. |
| Dolly zoom | `DollyZone`: the view angle changes as you walk so the thing ahead keeps its size, and the walls stretch. | Free (only the camera's angle). |
| The picture going wrong | `WarpZone` (while inside) and a knock on portals, loops, swaps and turns (`jolt`): ripple, swirl, bulge, split colours, a flash of negative, all in the retro screen's pass. Scaled by the SHAKE setting, so shake 0 turns them off. | Nothing at 0; a few instructions in the one full-screen pass already there. |

All of them are built as **reusable nodes** (`Portal`, `LoopTrigger`, `GravityZone`, `UnseenSwap`, `OnlyUnseen`, `KitBall`, `DollyZone`, `WarpZone`) that you drop
into a scene in the editor and wire with exported properties.

## The music

Quiet is dread, a fight is metal. Every set in `assets/music/` is five stems in step, and
`music/music_manager.gd` lets them in on the beat as it gets worse:

| Stem | When |
|---|---|
| `bed` | always |
| `pulse` | somebody is within 48 m, or a fight is about to start: an engine, far below |
| `rhythm`, `riff` | enemies are close |
| `rage` | a crowd, rage, hardly any health, or you are killing fast: both feet, and the saucer |

When the last one falls the band stops on the beat and one chord rings (`won.ogg`).

**Eyes shut is under water.** The guns, the steps and the music go dull, sway and slow down, only the
engine still comes through, and `under.ogg` is heard, which is not there with the eyes open. The
afterimage is the way back up. Every player without a bus is put on the bus `World` by itself; a sound
that should stay clear with the eyes shut goes on the bus `Under` (the heartbeat and the lids do).

All of it is written and played by `tools/audio/score.py`: the band is real recordings through captured
amplifiers (`engine.py`, `metal.py`; get them once with `fetch_samples.py`, needs torch), the dread is
`synth.py`. Riffs are written as text there, sixteen steps to a bar, a held chord and chugs at the same time.

| Set | Where | |
|---|---|---|
| `hell` | Cellar, Abattoir | 140 with the snare once a bar, in low C |
| `forge` | Hall of Hooks, Breach | 112, chugs in threes against a four |
| `boss` | the Warden | 164, the busiest feet |
| `guest` | Guest House | 104, a waltz with a music box |
| `blind`, `dark` | Corridor, Rooms, Blind Spot; Lights Out, Other House | 120 over a heartbeat of 60, the longest chords |
| `heaven` | Stairway (bed only), Heaven | 96, with organ and choir |

## Editing the levels

Open a scene in `scenes/story/` and move things. All of it is made of these nodes, with their settings in
the inspector (add one with "Add Child Node" and its name):

| Node | What it is |
|---|---|
| `KitBlock` | a wall, floor or box: size, surface, flesh, blood, solid. Its walls darken into corners and along the floor, and age (streaks, damp, dirt) by themselves: `CONTACT_SHADING` and `GRIME` in `kit_materials.gd` |
| `KitStairs` | a flight of stairs with a smooth ramp under it |
| `KitDoor` | a block that slides up; fights open and close it |
| `KitProp` | barrel, sack, bottle rack, table, chair, bed, portrait, torch, lamp, candle, brazier, carcasses, column, arch, and people: a seated guest (suit, sack over the head), a body on its back, a body slumped against a wall |
| `DustMotes` | dust drifting in the air round the player; every story level adds one (`StoryLevel._add_dust`), tinted by its light. Hanging lamps cast a faint shaft of lit air; LOW GRAPHICS hides the shafts and halves the dust |
| `KitTrim` | a room's skirting, cornice, door frames, corner pillars and ceiling beams, one mesh, nothing solid. The generator adds one to every room (`TRIM`); style follows the wall: stone, wood, steel or tile. Walls 6 m or longer are split into bays by piers (and, in high stone and steel rooms, beams across); `busy` keeps piers off wall stretches with something against them, filled in by the generator (`_trim_busy`) |
| `EyeSwarm` | eyes on a wall that follow you |
| `Encounter` | a fight: who (`enemies`), where (its Marker3D children), what starts it (`trigger`), which doors shut (`lock`) and open (`reward`), which fight must come first (`after`), what is said when it begins (`lines`). Each arrival is announced by a tear of ash and a wet sound `warn` seconds before; anything placed under a marker (a carcass on a hook) vanishes when its enemy comes out |
| `Checkpoint` | walk in and the level is saved: for the last steps before a boss |
| `GazePoint` | something to look at, and what is said |
| `StoryTrigger` | lines said when you walk in; `note` shows a key and what it does, `{blink}` written as the key it is on |
| `LevelExit` | the way to the next scene |
| `Portal`, `LoopTrigger`, `GravityZone` | the space tricks |
| `UnseenSwap` | a place in versions (its children); it changes to the next one when you are not looking. Set `state` in the inspector to edit each version. `needs_seen` makes each change wait for a GazePoint to be looked at; `last_starts` begins a fight at the last version; `remember` off leaves it out of checkpoints |
| `OnlyUnseen` | its children are there only while you are not looking at them |
| `AfterBlock` | a floor that is only there in the afterimage: while the player's eyes are shut and for `Blink.AFTER` seconds after (`space/after_image.gd` draws such things) |
| `Abyss` | where there is no floor: whoever falls in is back at `back_to` |
| `Runner`, `FollowHim` | him, nine years ago, running along `route`; a room whose `doors` lead back into it unless taken in the `order` he takes them |
| `BlindDoor` | an eye as big as a gate, open while yours are shut |
| `Anamorph` | wreckage that is a picture when seen from `eye` |
| `HiddenName` | a name on a wall, found by looking at it in the afterimage. `story/story_names.gd` lists them and which level each is in |
| `Lodger` | it follows the player's own steps, only while their eyes are shut; `wakes` and `ends` are areas |
| `AfterFigure` | somebody who is only in the afterimage: a prisoner or the Lodger, in a pose; `shy` metres away it is gone; `lines` said once when seen |
| `SafeLight` | a lamp the Lodger does not come into while you stand in it. Heals, and is a checkpoint |
| `Liar` | false medicine: bites, unless looked at in the afterimage first (`honest` makes it real) |
| `RollCall`, `Pact`, `LightsOut` | the ring of chairs; the kitchen table; the lamps that go out one after another |
| `TwoWorlds` | its children are there only while you look, or only in the afterimage |
| `KitBall` | a ball to stand on, or inside (`hollow`) |
| `DollyZone`, `WarpZone` | the corridor that stretches; the picture that ripples and turns |
| `PowerSwitch`, `Breaker` | a lever you walk up to (it can start a fight); the power that comes on when every switch is thrown (opens doors, wakes machines, starts fights) |
| `MeatLine` | carcasses riding overhead while it is `running` |
| `Ghost`, `HostessScene`, `WheelFight`, `BehindYou`, `KidStairs` | one-off pieces of the story |

The root is a `StoryLevel` (title, opening lines, ambience). `black` makes a level that can only be seen in the
afterimage (`space/dark_sight.gd`). An `Encounter` takes `stitched_` and `unseen_` before any enemy, and `twins`. The retro screen of all of them is
`scenes/story/grade.tscn`.

**Pace.** `StoryLevel.dread` (on): between fights the player walks (5 m/s), gun lowered, no dash, slide or slam,
the lamps dimmer and the HUD faded. Any running Encounter, live enemy within 26 m, being hurt, or a node in the
group `fight` (the Hostess, the wheel) brings full speed, the gun up and the room's light turned red; when it ends,
a breath and 3.5 s later the dread again (`story/pace.gd`). Calm stretches and the endless arena are untouched.

**Checkpoints.** Every `Encounter` won is one (switch it off with its `checkpoint` setting), and so is every
`Checkpoint` area. Dying brings you back there with full health and ammunition; fights already won stay won.
A new node whose state matters after a respawn needs `checkpoint_state()` and `restore_checkpoint()`.

- `tools/story_test.tscn -- die` dies after every fight and goes on from the checkpoint; `tools/death_test.tscn`
  does it once for real, through the death screen.
- `tools/story_test.tscn` plays every level from start to exit. Run it after an edit. Its walking routes are
  fixed, so moving a wall into one needs a new route.
- `tools/house_test.tscn` does the same for the House, and `tools/body_test.tscn` checks that your own body never blocks your view.
- `tools/combat_test.tscn` tries the Blink, the parry, every gun's second fire, the stitched, the twins, the liars and the music.
- `tools/story_tour.tscn -- out=<dir>` takes pictures of them (`clean` hides the HUD, `fight` starts the fights); `tools/house_tour.tscn` does the House.
- `tools/make_story_levels.tscn -- cellar` laid the levels out the first time. Running it again
  **overwrites** that level, edits included. `tools/make_dark_levels.tscn` does the same for Lights Out and the Other House.
- `tools/story_test.tscn -- lights_out.2` plays only one part of a long level, so the parts can run at the same time.

## Menu

`CONTINUE` (the last checkpoint, kept on disk) · `BEGIN` (story from the House) · `CHAPTERS` (every level above, all open) · `ENDLESS` (today's
wave mode, Hell or Heaven) · `NAMES` (once one is found) · `SETTINGS` · `CONTROLS` · `QUIT`.

## Still open

- Difficulty is a first guess. It has only been tested by a script that cannot die.
