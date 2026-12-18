<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/Logo%20Banner.jpg">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/Logo%20Banner-negative.jpg">
  <img alt="The One Who Left" src="docs/branding/Logo%20Banner.jpg" width="100%">
</picture>

*A psychological horror experience about guilt, blindness, and the things we refuse to see.*

Built with Godot 4.x.

</div>

---

## Overview

You return home from war expecting to find the life you left behind.

Instead, you find silence.

The house that once represented safety has become a grave. Your wife and daughter are dead. Something else is inside: a voice, a presence, a god that has been waiting.

What begins as a search for the source of this evil becomes a journey through guilt, memory, and the consequences of the person you became.

---

## Impossible spaces

The world is non-Euclidean: its rooms do not fit together, and no map of them could be drawn. There are no loading screens and no fades. You walk through, and only afterwards do you notice that the room was wrong.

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
</table>

How it behaves:

- **Doorways lead where they like.** You can see through them, walk through them and shoot through them.
- **Inside and outside disagree.** A cupboard holds a cathedral.
- **Down is a matter of opinion.** Gravity turns with you, and some fights happen on the ceiling.
- **Some places only change when you look,** or when you stop looking. One corridor lets you out only if you turn around.

How it works: each doorway has its own camera that draws what lies beyond it, and crossing it moves you without a cut. Doorways can be seen through other doorways, up to four deep. It is all written in GDScript, and runs on integrated graphics.

---

## Screenshots

*Captured in the game engine, with the HUD and weapons hidden.*

### The House

<table>
<tr>
<td width="50%"><img alt="The house in a green evening field" src="docs/screenshots/house-remembered.jpg" width="100%"><br><sub>The home you remember.</sub></td>
<td width="50%"><img alt="The same house, grey, with bare trees and red poppies" src="docs/screenshots/house-now.jpg" width="100%"><br><sub>The home you came back to.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="A dinner table lit by candles and evening sun" src="docs/screenshots/house-table.jpg" width="100%"><br><sub>She laid your plate every evening.</sub></td>
<td width="50%"><img alt="A hallway with a photograph and a candle" src="docs/screenshots/house-hall.jpg" width="100%"><br><sub>Someone has scratched out your face.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="A bedroom in red light with eyes open on the walls" src="docs/screenshots/house-eyes.jpg" width="100%"><br><sub>You came back. Now you want to see.</sub></td>
<td width="50%"><img alt="A red stairway leading down" src="docs/screenshots/house-stairs.jpg" width="100%"><br><sub>Your room is open.</sub></td>
</tr>
</table>

### Hell

<table>
<tr>
<td width="50%"><img alt="Believers between wine racks in a cellar" src="docs/screenshots/story-cellar.jpg" width="100%"><br><sub><b>The Cellar.</b> The stairs up lead back down.</sub></td>
<td width="50%"><img alt="A pillared red hall full of believers" src="docs/screenshots/story-hooks.jpg" width="100%"><br><sub><b>The Hall of Hooks.</b> All of this is inside a cupboard.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="A believer with an open jaw reaching for the camera" src="docs/screenshots/story-abattoir.jpg" width="100%"><br><sub><b>The Abattoir.</b> The way out is on the ceiling.</sub></td>
<td width="50%"><img alt="A black sun over a red courtyard and a wall of eyes" src="docs/screenshots/story-breach.jpg" width="100%"><br><sub><b>The Breach.</b> Not one of them is closed.</sub></td>
</tr>
</table>

### The Guest House

<table>
<tr>
<td width="50%"><img alt="A pale ghost standing in a ballroom" src="docs/screenshots/story-wife.jpg" width="100%"><br><sub><b>Your wife.</b> She cannot be shot. Do not look away from her.</sub></td>
<td width="50%"><img alt="A mirror showing a man in a coat and hat" src="docs/screenshots/space-mirror.jpg" width="100%"><br><sub><b>The mirror.</b> He does not turn round either.</sub></td>
</tr>
</table>

### The Stairway

<table>
<tr>
<td width="50%"><img alt="A marble hallway with eyes on its walls" src="docs/screenshots/story-eyes.jpg" width="100%"><br><sub>They have always been watching.</sub></td>
<td width="50%"><img alt="A ghost on a platform in the middle of a spiral staircase" src="docs/screenshots/story-stairway.jpg" width="100%"><br><sub>You keep climbing. She stays just below you.</sub></td>
</tr>
</table>

### Heaven

<img alt="A wheel of eyes hanging in a tall marble hall with eyes on its walls" src="docs/screenshots/story-wheel.jpg" width="100%">
<sub>From the outside, this is a shrine with room for one person.</sub>

<img alt="Dark figures in front of a huge sun in a white marble plaza" src="docs/screenshots/heaven-plaza.jpg" width="100%">

<table>
<tr>
<td width="50%"><img alt="An open marble gate with a wheel of eyes behind it" src="docs/screenshots/heaven-gate.jpg" width="100%"><br><sub>The gate opens.</sub></td>
<td width="50%"><img alt="A domed hall with a wheel of eyes hanging in a shaft of light" src="docs/screenshots/heaven-rotunda.jpg" width="100%"><br><sub><b>The Rotunda.</b> It has been watching the whole time.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="The wheel of eyes in red light" src="docs/screenshots/heaven-wheel.jpg" width="100%"><br><sub><b>The Wheel.</b></sub></td>
<td width="50%"><img alt="The wheel firing red beams from its eyes" src="docs/screenshots/heaven-beams.jpg" width="100%"><br><sub>Put out its eyes.</sub></td>
</tr>
</table>

---

## How to play

- **Story** starts in the House and goes down through Hell, the Guest House and the Stairway to Heaven. **CHAPTERS** on the title screen jumps to any part of it.
- **ENDLESS** is the arenas: wave after wave, in Hell or in Heaven.
- **LOW GRAPHICS** in the pause menu helps on slower machines.

### ENDLESS

<table>
<tr>
<td width="50%"><img alt="Two believers in a brick cellar" src="docs/screenshots/hell-cellar.jpg" width="100%"><br><sub><b>The Cellar.</b> Home. It was never empty.</sub></td>
<td width="50%"><img alt="Believers in a vaulted hall" src="docs/screenshots/hell-hooks.jpg" width="100%"><br><sub><b>The Hall of Hooks.</b> They hung their offerings here.</sub></td>
</tr>
<tr>
<td width="50%"><img alt="Rusted machines and hanging meat" src="docs/screenshots/hell-abattoir.jpg" width="100%"><br><sub><b>The Abattoir.</b> Salvation through suffering.</sub></td>
<td width="50%"><img alt="Ruined arches under a burning sky" src="docs/screenshots/hell-breach.jpg" width="100%"><br><sub><b>The Breach.</b> It was watching the whole time.</sub></td>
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

The world was once green.

The forests were alive. The fields were peaceful. Everything felt untouched.

Then you returned.

The moment you step back into your home, everything changes. The warmth disappears, the colors fade, and the place you once knew becomes unrecognizable.

Inside, you find the bodies of your wife and daughter.

You were away fighting a war. You told yourself it was necessary. You told yourself you would return.

But while you were gone, something else arrived.

A voice.

A presence.

Something they worshipped.

Something that promises salvation through suffering.

Something that sees everything.

However, the truth is more complicated than simple abandonment.

You did not leave because you stopped loving them.

You left because you were afraid.

Afraid of seeing what your absence had done. Afraid of admitting that the person who returned from war was no longer the same person who left.

The war did not change you all at once.

It happened slowly.

You became distant. You stopped talking. You stopped noticing the pain of the people waiting for you.

Your body came home.

But part of you never did.

---

# The One Who Left

<div align="center">
  <img alt="The One Who Left" src="docs/branding/Text.png" width="600">
</div>

Nobody remembers your name.

Nobody calls you by it.

The cult does not know it. The dead do not speak it. Even the entity waiting at the end of your journey refuses to acknowledge it.

To them, you are not a person.

You are a memory.

A mistake.

A wound.

> The One Who Left.

The name is not only about leaving your home.

It represents the moment you stopped seeing the people who needed you.

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/the-journey-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/the-journey-light.png">
  <img alt="The Journey" src="docs/branding/headings/the-journey-dark.png" height="60">
</picture>
</h1>

## The House

The place where everything ended.

A home corrupted by absence. The rooms remain untouched, frozen in time: a child's toy, a family photograph, a dinner table prepared for people who will never return.

The house does not simply haunt you.

It remembers you.

---

## The Forest

The world outside appears peaceful.

Almost too peaceful.

The same forest that once represented life becomes the path toward something ancient.

The deeper you travel, the less the forest feels like a place and the more it feels like something watching.

---

## The Mansion

A beautiful place hiding something rotten.

Candles burn endlessly. Rooms are prepared for guests who never arrive. Portraits show families with missing faces.

Every hallway feels familiar.

Every room feels like a memory you buried.

At the center waits what remains of the person you lost.

Your wife.

Not alive, but not entirely gone.

She does not simply blame you for leaving.

She wants you to understand what it felt like to love someone who was no longer truly there.

---

## The Stairway

Near the end of your journey, you discover a place that should not exist.

A hallway.

A spiral staircase.

A path leading somewhere beyond reality.

The walls and sky are covered in eyes that follow your movements.

They have always been watching.

You thought blindness meant not seeing.

You were wrong.

Sometimes the worst thing is being forced to see everything.

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/the-god-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/the-god-light.png">
  <img alt="The God" src="docs/branding/headings/the-god-dark.png" height="60">
</picture>
</h1>

Nobody knows what it truly is.

The cult calls it a god.

Others call it a monster.

Some believe it is the punishment humanity created for itself.

It does not destroy worlds or conquer civilizations.

It watches.

It waits.

It feeds on what people become when nobody is watching.

Cruelty.

Fear.

Indifference.

Abandonment.

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/the-final-door-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/the-final-door-light.png">
  <img alt="The Final Door" src="docs/branding/headings/the-final-door-dark.png" height="60">
</picture>
</h1>

At the top of the staircase, after hearing the voice that has followed you since the beginning, a door appears.

There is no room behind it.

No explanation.

Only darkness.

The entity mocks your journey, your pain, and your belief that destroying it will fix everything.

Because the truth is worse.

The god was never hiding.

It was always present in the things people chose not to see.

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

One wing remains.

It left something behind.

It returned changed.

It never truly came home.

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/themes-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/themes-light.png">
  <img alt="Themes" src="docs/branding/headings/themes-dark.png" height="60">
</picture>
</h1>

## Blindness

The greatest blindness is not the inability to see.

It is seeing suffering and choosing to look away.

## Guilt

Can someone forgive themselves for something they cannot forgive?

## Identity

When everything is taken away, what remains?

A name?

A memory?

A mistake?

## Humanity

What happens when people stop seeing each other as human?

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/inspirations-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/inspirations-light.png">
  <img alt="Inspirations" src="docs/branding/headings/inspirations-dark.png" height="60">
</picture>
</h1>

Inspired by psychological horror, existential horror, and themes explored in:

- *Blindness* — José Saramago
- Cosmic horror
- War trauma narratives
- Gothic horror
- Religious symbolism

This is not a story about defeating evil.

It is a story about confronting what happens when humanity loses sight of itself.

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

Third-party assets:

- Each asset folder has a `CREDITS.txt` with sources and licenses.
- Not cleared for a public release yet: three weapon models (the revolver, AR-15 and M32) are under the Sketchfab Standard license, and the revolver is fan art of a model from *Team Fortress 2*. They need replacing, or permission, before the game is distributed. See `assets/gun/CREDITS.txt`.

---

<h1 align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/headings/developer-note-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/headings/developer-note-light.png">
  <img alt="Developer Note" src="docs/branding/headings/developer-note-dark.png" height="60">
</picture>
</h1>

This project explores horror beyond monsters.

The most terrifying things are not always the creatures waiting in the dark.

Sometimes they are the memories we carry with us.

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/branding/Logo1-negative.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/branding/Logo1.png">
  <img alt="The One Who Left" src="docs/branding/Logo1-negative.png" width="260">
</picture>

</div>

> "You were not blind because you could not see.
>
> You were blind because you chose not to look."
