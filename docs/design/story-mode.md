# Story mode: draft

Status: **draft for the owner to correct.** Nothing here is built yet. Change anything: names,
beats, order. Waves stay in the game as their own menu entry (ENDLESS).

## The idea in one line

The halls bend the way memory does. Every impossible space is something he refused to look at,
and the levels only make sense once he stops looking away.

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
3. **The Long Corridor.** The "letters sent back" made into a place. A corridor that grows longer
   as you walk away from the end you don't want to reach, and shorter as you face it.
   - Space, *impossible loop + gaze*: it reuses the House's look-to-trigger system. Turning your
     back on the door at the end adds corridor.
   - Fight: none. Breather and story.
4. **The Abattoir.** "Salvation through suffering." The cult's machine.
   - Space, *gravity shift*: the conveyor carries you up the wall and onto the ceiling, and you
     fight upside down over the killing floor.
   - Fight: the biggest placed battle of Hell. Bloated enemies on the line.
5. **The Mansion (from the README).** A beautiful house with rooms prepared for guests, and
   portraits with no faces. Every hallway is a copy of the family house, rearranged.
   - Space, *recursive*: a dollhouse in the nursery is a live view of the room you stand in.
     Reach into it to move things in the real room.
   - Fight: few, but frightening. The wife waits at the centre: "not alive, not entirely gone."
     She is not a boss fight. She makes him *watch* (a gaze scene, like the House ending).
6. **The Breach / The Warden.** The open-sky hell. The Warden "kept the others in," and he
   is the guard of this place. Boss fight, then the sky opens upward.

### Act III: Heaven, what was watching

7. **The Stairway (from the README).** A spiral staircase covered in eyes, the way up.
   - Space, *impossible loop + recursion*: each turn of the spiral shows the floor below, and it
     is always the room you just left, smaller. Looking down is how you climb.
   - Fight: choir enemies on the landings.
8. **The Plaza (exists, reworked).** Heaven without anyone in it. "Nobody came to meet you."
   - Space, *bigger on the inside*: the rotunda is small from outside and vast inside (this
     is partly there already with its mirror trick).
   - Fight: placed groups per district of the plaza instead of waves.
9. **The Wheel (exists).** The god that sees everything. Put out its eyes. When it is blind:
   "Nothing is watching now," and then he has to look at himself.
10. **Ending (exists).** "You were not blind because you could not see. You were blind because
    you chose not to look."

### The daughter
She is in the House but missing from Hell. Proposal: she is the one face the cult could not
take. She appears only in the Stairway's smallest reflection, always one floor below,
and is the last thing seen before the ending. **Owner's call.**

## How each space trick works (and what it costs)

| Trick | How | Cost on integrated GPUs |
|---|---|---|
| Impossible loop | Invisible trigger plus an instant teleport between two identical-looking spots. No rendering trick. | Free |
| Bigger on the inside | A portal: a quad showing a second camera's view, plus a seamless teleport when you cross. | One extra render of the scene per visible portal. Limit to 1–2 on screen, at half resolution. |
| Recursive | A portal that can see itself. Cap the depth at 2. | The most expensive. Low resolution, small rooms only. |
| Gravity shift | Rotate the player's up direction (and the camera) along authored surfaces. | Free to render. It needs changes to `player.gd` movement, which today assumes up is +Y. |

All of them are built as **reusable nodes** (`Portal`, `LoopTrigger`, `GravityZone`) that you drop
into a scene in the editor and wire with exported properties.

## Encounters (no waves in story mode)

- `EncounterPoint`: a node placed in the editor with a list of enemies and spawn markers.
- `EncounterTrigger`: an area that starts one or more points when you walk in. It can lock doors
  until the group is dead.
- It reuses the current enemy scenes and variants (believer, fast, ranged, bound, frenzied,
  bloated, choirmaster, warden), so enemy behaviour is unchanged.
- The `WaveSpawner` stays as it is for ENDLESS.

## Menu

`BEGIN` (story from the House) · `CHAPTERS` (each level above, once reached) · `ENDLESS` (today's
wave mode, Hell or Heaven) · `QUIT`.

## Build order

1. **Tech room.** One test scene with a working portal, a loop, a gravity zone and a recursive
   view. Benchmark it on the HD 530 before building anything on top of it.
2. **Encounter nodes** plus the ENDLESS menu entry (waves keep working).
3. **Editor kit.** The builder's walls, flesh, hooks, lights and props as placeable scenes
   (step B of `editable-arena.md`).
4. Levels in story order, one at a time, each its own PR with screenshots.

## Questions for the owner

1. Is the outline right? Especially the wife (a gaze scene, not a fight) and the daughter.
2. Should the Forest from the README be in the game, between the House and Hell? It is left out above.
3. Gravity shifts change player movement. Is it OK to touch `player.gd` for that?
4. Today's four Hell halls and the Heaven plaza: rework them into the story levels above, or
   keep them only for ENDLESS and build the story levels fresh?
