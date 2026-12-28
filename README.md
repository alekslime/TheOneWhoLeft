<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/Logo%20Banner.jpg">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/Logo%20Banner-negative.jpg">
  <img alt="The One Who Left" src="docs/branding/Logo%20Banner.jpg" width="100%">
</picture>

*Nobody leaves Hell. One man did.*

Built with Godot 4.x.

</div>

---

## Overview

A fast first-person shooter about the only soul who ever walked out of Hell, and what happens when he goes back for everybody else.

You have been hiding in a farmhouse for nine years, with one room always locked. The hole you climbed out of is behind that door. Tonight something climbed up after you.

Take your gun. Go back down. Put out every eye the Wheel has.

---

## Impossible spaces

After you got out, Hell was rebuilt so that no road leads out of it. The world is non-Euclidean: its rooms do not fit together, and your old map is worthless. There are no loading screens and no fades. You walk through, and only afterwards do you notice that the room was wrong.

<img alt="A candlelit hallway that repeats into the distance" src="docs/screenshots/space-hall.jpg" width="100%">
<sub><b>A hall with no ends.</b> Walk far enough and you see somebody ahead of you. It is your own back.</sub>

<table>
<tr>
<td width="50%"><img alt="A wooden room with a table on the floor and another on the wall" src="docs/screenshots/space-cube.jpg" width="100%"><br><sub><b>Every wall is a floor.</b> Walk across the room, then up the wall, then over the ceiling.</sub></td>
<td width="50%"><img alt="A bedroom with a box on the floor that contains the same bedroom" src="docs/screenshots/space-box.jpg" width="100%"><br><sub><b>The room is in the box.</b> The box is in the room. Look up.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="Two brick tunnels, one long and one short, side by side" src="docs/screenshots/space-tunnels.jpg" width="100%"><br><sub><b>Two tunnels.</b> The long one takes a few steps. The short one does not.</sub></td>
<td width="50%"><img alt="A square hole in a wooden floor, with the same room below" src="docs/screenshots/space-well.jpg" width="100%"><br><sub><b>A hole in the floor.</b> Under it is the same room, with the same hole.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="A ballroom with a ghost in it, seen inside a doll house" src="docs/screenshots/space-dollhouse.jpg" width="100%"><br><sub><b>The dollhouse.</b> The ballroom inside it is real, and so is whoever is standing there. Get small enough and you can walk in.</sub></td>
<td width="50%"><img alt="A huge eye looking through the door of a nursery" src="docs/screenshots/space-eye.jpg" width="100%"><br><sub><b>The nursery,</b> once you are that small.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="An oil painting of a studio in a gilt frame on a gallery wall" src="docs/screenshots/space-painting.jpg" width="100%"><br><sub><b>A painting of a studio.</b> The candles in it are burning. Come close and the paint thins away.</sub></td>
<td width="50%"><img alt="A painter's studio with an easel and pale guests standing still" src="docs/screenshots/space-studio.jpg" width="100%"><br><sub><b>Step in.</b> Her guests are still sitting for her. The one on the easel is you.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="A brick stairwell going down out of sight" src="docs/screenshots/space-stairs.jpg" width="100%"><br><sub><b>The stairs.</b> They go down, and down, and are the same stairs every time.</sub></td>
<td width="50%"><img alt="An impossible triangle hanging over a marble city" src="docs/screenshots/heaven-triangle.jpg" width="100%"><br><sub><b>Over Heaven.</b> It closes from exactly where you come in. Take a step and it comes apart.</sub></td>
</tr>
</table>

How it behaves:

- **Doorways lead where they like.** You can see through them, walk through them and shoot through them.
- **Inside and outside disagree.** A cupboard holds a cathedral.
- **Down is a matter of opinion.** Gravity turns with you, and some fights happen on the ceiling.
- **Some places only change when you look,** or when you stop looking. One corridor lets you out only if you turn around.
- **Your eyes are part of the trap.** A painting that is a door, a triangle that only closes from one spot, a causeway that goes on until you have walked it three times.

How it works: each doorway has its own camera that draws what lies beyond it, and crossing it moves you without a cut. Doorways can be seen through other doorways, up to four deep. It is all written in GDScript, and runs on integrated graphics.

---

## The Blink

The Wheel blinked once, and that is how you got out. You can do it too.

Hold **Q** and your eyes shut. You see the room as it was, burned on the inside of your lids. For the first second and a half, and for a moment after you look again, everything hunting you goes for the place where it last saw you. The first shot once you look again does not miss its mark.

Keep them shut longer and the afterimage lasts longer. But you are no longer hidden, and there is something that only walks while your eyes are closed.

<table>
<tr>
<td width="50%"><img alt="A pillared hall in negative between two closing eyelids, with pale figures in it" src="docs/screenshots/blind-shut.jpg" width="100%"><br><sub><b>Eyes shut.</b> There are things in the afterimage that were not in the room.</sub></td>
<td width="50%"><img alt="A pale blue guard with burning eyes close to the camera" src="docs/screenshots/blind-unseen.jpg" width="100%"><br><sub><b>The unseen.</b> The Wheel blinked, and nobody has seen these guards since. All you get is two embers in the dark.</sub></td>
</tr>
</table>

Some things are only ever there in the afterimage: a floor, a man running, eleven names scratched on eleven walls.

---

## Screenshots

*Captured in the game engine, with the HUD and weapons hidden.*

### The House

<table>
<tr>
<td width="50%"><img alt="A farmhouse in a green evening field" src="docs/screenshots/house-remembered.jpg" width="100%"><br><sub>Nine years of quiet.</sub></td>
<td width="50%"><img alt="The same house, grey, with bare trees and red poppies" src="docs/screenshots/house-now.jpg" width="100%"><br><sub>Then they found you.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="A framed drawing of a man in a hat with his face scratched out in red" src="docs/screenshots/house-wanted.jpg" width="100%"><br><sub>Wanted. Nobody down there ever got a good look at your face.</sub></td>
<td width="50%"><img alt="A drawing of rings going down to an eye, and a red line leading out" src="docs/screenshots/house-map.jpg" width="100%"><br><sub>The only map of the way out.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="A table laid for three by candlelight" src="docs/screenshots/house-table.jpg" width="100%"><br><sub>You live alone. Somebody has laid the table for three.</sub></td>
<td width="50%"><img alt="A shape under a sheet in a red bedroom with eyes open on the walls" src="docs/screenshots/house-eyes.jpg" width="100%"><br><sub>It lay down in your bed to wait.</sub></td>
</tr>
</table>

### Hell

<table>
<tr>
<td width="50%"><img alt="Believers between wine racks in a cellar" src="docs/screenshots/story-cellar.jpg" width="100%"><br><sub><b>The Cellar.</b> They moved the way out. The stairs up lead back down.</sub></td>
<td width="50%"><img alt="A pillared red hall full of believers" src="docs/screenshots/story-hooks.jpg" width="100%"><br><sub><b>The Hall of Hooks.</b> All of this is inside a cupboard.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="A believer with an open jaw reaching for the camera" src="docs/screenshots/story-abattoir.jpg" width="100%"><br><sub><b>The Abattoir.</b> The way out is on the ceiling.</sub></td>
<td width="50%"><img alt="A black sun over a red courtyard and a wall of eyes" src="docs/screenshots/story-breach.jpg" width="100%"><br><sub><b>The Breach.</b> It blinked once. It has not closed an eye since.</sub></td>
</tr>
</table>

### The Guest House

<table>
<tr>
<td width="50%"><img alt="A pale ghost standing in a ballroom" src="docs/screenshots/story-hostess.jpg" width="100%"><br><sub><b>The Hostess.</b> She cannot be shot, and she only moves when you look away.</sub></td>
<td width="50%"><img alt="A mirror showing a man in a coat and hat" src="docs/screenshots/space-mirror.jpg" width="100%"><br><sub><b>The mirror.</b> Even the mirrors are only guessing at your face.</sub></td>
</tr>
</table>

### The Blind Spot

<img alt="A bridge of light over a black void with a pale man running along it" src="docs/screenshots/blind-bridge.jpg" width="100%">
<sub><b>What the Wheel missed.</b> There is no floor. Shut your eyes, look again, and run.</sub>

<table>
<tr>
<td width="50%"><img alt="A farmhouse with one lit window hanging in the dark" src="docs/screenshots/blind-home.jpg" width="100%"><br><sub><b>Your house.</b> From this one spot. Take a step and it is wreckage.</sub></td>
<td width="50%"><img alt="A huge open eye at the end of a red stone floor" src="docs/screenshots/blind-eye.jpg" width="100%"><br><sub><b>The way out.</b> It opens when yours are shut.</sub></td>
</tr>
</table>

### Lights Out

<img alt="Outlines of people sitting in a ring of chairs under a lamp, one of them red" src="docs/screenshots/lights-roll.jpg" width="100%">
<sub><b>Roll call.</b> There is no light in this ward. You see it only just after you blink. The book says eight patients. Count the chairs.</sub>

<table>
<tr>
<td width="50%"><img alt="Three pale outlined figures striding down a dark red hall" src="docs/screenshots/lights-patients.jpg" width="100%"><br><sub><b>The stitched.</b> They sewed their own eyes shut. They can only be hurt while the afterimage lasts.</sub></td>
<td width="50%"><img alt="Narrow outlined beams over a black void, a thin red figure standing on one" src="docs/screenshots/lights-beams.jpg" width="100%"><br><sub><b>No floor.</b> It is out here too, and it knows the way.</sub></td>
</tr>
</table>

### The Other House

<table>
<tr>
<td width="50%"><img alt="An outlined kitchen with a thin red figure standing behind the table" src="docs/screenshots/other-kitchen.jpg" width="100%"><br><sub><b>Your kitchen.</b> The Wheel blinked once. Two of you got out.</sub></td>
<td width="50%"><img alt="An outlined bedroom with a thin red figure bending over the bed" src="docs/screenshots/other-bed.jpg" width="100%"><br><sub><b>Your bed.</b> Nine years, every night.</sub></td>
</tr>
</table>

### The Stairway

<table>
<tr>
<td width="50%"><img alt="A marble hallway with eyes on its walls" src="docs/screenshots/story-eyes.jpg" width="100%"><br><sub>The stairs to the guard tower.</sub></td>
<td width="50%"><img alt="A ghost on a platform in the middle of a spiral staircase" src="docs/screenshots/story-stairway.jpg" width="100%"><br><sub>The kid who followed you out. She got this far.</sub></td>
</tr>
</table>

### Heaven

<img alt="Dark figures in front of a huge sun in a white marble plaza" src="docs/screenshots/heaven-plaza.jpg" width="100%">
<sub><b>Heaven.</b> A city of marble on still water, and the faithful waiting in it.</sub>

<table>
<tr>
<td width="50%"><img alt="An open marble gate with a wheel of eyes behind it" src="docs/screenshots/heaven-gate.jpg" width="100%"><br><sub>It was only ever the guard tower.</sub></td>
<td width="50%"><img alt="A domed hall with a wheel of eyes hanging in a shaft of light" src="docs/screenshots/heaven-rotunda.jpg" width="100%"><br><sub><b>The Rotunda.</b> It has not blinked since you left.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="The wheel of eyes in red light" src="docs/screenshots/heaven-wheel.jpg" width="100%"><br><sub><b>The Wheel.</b></sub></td>
<td width="50%"><img alt="The wheel firing red beams from its eyes" src="docs/screenshots/heaven-beams.jpg" width="100%"><br><sub>Put out its eyes.</sub></td>
</tr>
</table>

<table>
<tr>
<td width="50%"><img alt="The reflection of a child in the still water, with nobody standing above it" src="docs/screenshots/heaven-water.jpg" width="100%"><br><sub><b>In the water.</b> A kid, upside down. Look up: there is nobody there.</sub></td>
<td width="50%"><img alt="A marble causeway between columns running out into white haze, a small figure far down it" src="docs/screenshots/heaven-causeway.jpg" width="100%"><br><sub><b>The causeway.</b> Everybody it kept is waiting at the end. It goes on, and on, until the third time.</sub></td>
</tr>
</table>

---

## How to play

- **Story** starts in the House and goes down through Hell, Lights Out, the Guest House, the Blind Spot, the Other House and the Stairway to Heaven. **CHAPTERS** on the title screen jumps to any part of it.
- The story saves at every checkpoint. **CONTINUE** on the title screen picks up where you died or quit.
- **ENDLESS** is the arenas: wave after wave, in Hell or in Heaven.
- **Every gun has a second fire** on **E**. Heads take the most damage. When something raises an arm to hit you, punch it aside with **F**.
- **The music is a metal band** that waits in the dark with you. It comes in on the beat when a fight starts, and gets worse when the fight does. Shut your eyes and all of it is under water.
- **DIFFICULTY** is in SETTINGS, on the title screen and when you pause. So is a volume for the music.
- **LOW GRAPHICS** in the settings helps on slower machines.

### ENDLESS

<table>
<tr>
<td width="50%"><img alt="Two believers in a brick cellar" src="docs/screenshots/hell-cellar.jpg" width="100%"><br><sub><b>The Cellar.</b> The way back down.</sub></td>
<td width="50%"><img alt="Believers in a vaulted hall" src="docs/screenshots/hell-hooks.jpg" width="100%"><br><sub><b>The Hall of Hooks.</b> The ones who tried to follow you.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="Rusted machines and hanging meat" src="docs/screenshots/hell-abattoir.jpg" width="100%"><br><sub><b>The Abattoir.</b> Prisoners go in. Guards come out.</sub></td>
<td width="50%"><img alt="Ruined arches under a burning sky" src="docs/screenshots/hell-breach.jpg" width="100%"><br><sub><b>The Breach.</b> It has not closed an eye since.</sub></td>
</tr>
</table>

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/the-story-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/the-story-light.png">
  <img alt="The Story" src="docs/branding/headings/the-story-dark.png" height="60">
</picture>
</h1>

The Wheel built Hell as a prison, and it watches every soul inside.

It has hundreds of eyes. It never sleeps.

Once, it blinked.

By the time it looked again, one cell was empty.

Nobody down there knows the man's name, so they gave him one.

<div align="center">
  <img alt="The One Who Left" src="docs/branding/Text.png" width="600">
</div>

Every prisoner in Hell was made the same promise: bring him back, and you can go.

It is a lie. They have been digging toward your house ever since.

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/the-journey-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/the-journey-light.png">
  <img alt="The Journey" src="docs/branding/headings/the-journey-dark.png" height="60">
</picture>
</h1>

| | |
|---|---|
| **The House** | Your hiding place. Somebody has been in it. |
| **The Cellar** | Under the floor. The only road left goes down. |
| **The Hall of Hooks** | The ones who tried to follow you. |
| **The Corridor** | Every letter they ever wrote you. It has no end, for a man who never looks back. |
| **The Rooms** | The part of Hell that was rebuilt so that nobody could do it again. |
| **Lights Out** | The ward for those who would not look at the Wheel. Somebody in it is not a patient. |
| **The Abattoir** | Prisoners go in. Guards come out. |
| **The Guest House** | A trap in the shape of a home. The Hostess has never lost a guest. |
| **The Breach** | The yard, and the Warden, who was on duty the night you left. |
| **The Blind Spot** | What the Wheel missed, the one time it blinked. |
| **The Other House** | Yours. The half of it you never saw, and who lived there. |
| **The Stairway** | The kid who climbed out behind you got this far. |
| **Heaven** | There is nobody in it. It was only ever the guard tower. |

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/the-god-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/the-god-light.png">
  <img alt="The God" src="docs/branding/headings/the-god-dark.png" height="60">
</picture>
</h1>

They call it a god because it sees everything.

It is a guard. It has rings of eyes around a heart, and it can only be hurt when it is blind.

So put them out. The last one will not go out. That one has to blink.

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/the-final-door-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/the-final-door-light.png">
  <img alt="The Final Door" src="docs/branding/headings/the-final-door-dark.png" height="60">
</picture>
</h1>

Every door in Hell has one lock, and the Wheel is holding it shut.

When the last eye goes dark, they all open at once.

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/the-butterfly-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/the-butterfly-light.png">
  <img alt="The Butterfly" src="docs/branding/headings/the-butterfly-dark.png" height="60">
</picture>
</h1>

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/butterfly-negative.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/butterfly.png">
  <img alt="The butterfly" src="docs/branding/butterfly-negative.png" width="360">
</picture>

</div>

The butterfly is the mark of the game.

One wing got out.

It is going back for the other.

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/inspirations-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/inspirations-light.png">
  <img alt="Inspirations" src="docs/branding/headings/inspirations-dark.png" height="60">
</picture>
</h1>

- *DOOM*, *DUSK* and *ULTRAKILL*, for the speed and the myth
- Dante, for the map
- Impossible architecture
- Gothic horror
- Biblical angels, as described

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/development-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/development-light.png">
  <img alt="Development" src="docs/branding/headings/development-dark.png" height="60">
</picture>
</h1>

Engine:

- Godot 4.x

Language:

- GDScript

Status:

- In development

Checks:

- `GODOT=/path/to/godot tools/check.sh` compiles every script, loads every scene and fails on any engine error.
- `GODOT=/path/to/godot tools/tests.sh` plays the story, the House, a death, saving and the space lab with real physics, and fails if any check does (needs a display or `xvfb-run`).

Building:

- `godot --headless --path . --export-release "Windows Desktop" build/windows/TheOneWhoLeft.exe` makes a single Windows executable (the `Linux` preset works the same way). It needs Godot's export templates installed.

Third-party assets:

- Each asset folder has a `CREDITS.txt` with sources and licenses.
- The game is shared privately, with friends. Three weapon models (the revolver, AR-15 and M32) are under the Sketchfab Standard license, and the revolver is fan art of a model from *Team Fortress 2*, so they would need replacing before any public release. See `assets/gun/CREDITS.txt`.

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/developer-note-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/developer-note-light.png">
  <img alt="Developer Note" src="docs/branding/headings/developer-note-dark.png" height="60">
</picture>
</h1>

A shooter where the rooms are as dangerous as what is in them.

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/Logo1-negative.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/Logo1.png">
  <img alt="The One Who Left" src="docs/branding/Logo1-negative.png" width="260">
</picture>

</div>

> Nobody leaves Hell. One man did.
