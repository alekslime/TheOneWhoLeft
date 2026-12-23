# Editable arena: a proposal

Status: proposal, nothing built yet. Decide before any code changes.

## Goal

Today every hall of Hell is built in code at runtime by `scripts/arena_builder.gd` and the
per-hall modules (`cellar_arena.gd`, `hooks_arena.gd`, `abattoir_arena.gd`, `hell_arena.gd`).
The goal is to open the level in the Godot editor, see the halls, and move, delete or add
objects by hand, while keeping:

- the builder, so a new layout can still be generated from a seed;
- the progression (doors, spawn rects, lights per hall), which reads the builder's `_chambers`;
- a small repo: no baked meshes, no new binary files.

## Three ways to do it

### A. Bake the finished meshes into a scene

Run the builder in the editor, set `owner` on everything under `Arena`, save it as
`hell_baked.tscn`.

- Simple, and what you see is exactly what you get.
- But every `SurfaceTool` mesh would be saved into the scene. The level has ~2,400 nodes
  (`tools/arena_fingerprint.gd` counts them) and many meshes, so the scene is many MB of text,
  and every rebake is a huge diff. That breaks the "keep the repo small" rule.
- Editing a mesh by hand is impossible anyway; you would only move nodes.

### B. Bake *placements*, rebuild meshes from them (recommended)

Split "decide where things go" from "make the mesh". The builder already does this
internally: it rolls `_rng`, then calls helpers like `_add_box`, `_fixture`, `_make_hog`.

1. A small `@tool` node, `ArenaPiece` (a `Node3D`), holds a `kind` (e.g. `"barrel"`,
   `"torch"`, `"hog"`), a few parameters (size, colour, seed) and its own transform. In
   `_ready` it asks the matching module to build its mesh and collider as children, in the
   editor too.
2. A layout resource, `ArenaLayout` (`.tres`, text), holds what the progression needs: per hall
   the rect, `last_wave`, door positions and which lights belong to it.
3. A "Bake" button (an `EditorScript`, or a button on the builder in the inspector) runs the
   builder in *record* mode: instead of adding meshes it adds `ArenaPiece` nodes, and it writes
   the `ArenaLayout`. Result: `hell_layout.tscn` (just transforms + a few numbers per piece,
   small text) plus `hell_layout.tres`.
4. The builder gets `@export var layout: PackedScene`. Empty: generate from the seed as today.
   Set: instance the scene, read the `ArenaLayout`, and go straight to progression.

You can then drag a barrel, delete a carcass, or duplicate a torch in the editor, and the game
plays the edited version.

### C. Keep it procedural, add hand-placed overrides

Leave the builder as is, and add an `Overrides` node where hand-placed pieces are added and
markers delete generated pieces near them. Cheapest to build, but you never *see* the
generated level in the editor, so placing things is guesswork.

## Recommendation: B, in small steps

Each step keeps the game identical, which `tools/arena_fingerprint.gd` can prove (dump before,
dump after, compare).

0. Done: hall data and shaders are out of the builder (`arena_stages.gd`, `arena_shaders.gd`).
1. Next split of the builder, with no behaviour change: materials (`_make_mats`, `_gore_mat`,
   `_flesh_mat`, `_floor_mat`), atmosphere/backdrop, and progression each become their own
   script, called by the builder. Materials done: `arena_materials.gd`. Atmosphere and backdrop
   done: `arena_atmosphere.gd`. The fingerprint, which now also records every material's
   parameters, the environment, the sun and the screen grade, was identical before and after
   each; the halls' fades were compared after entering hall 2 and the Breach. Progression done:
   `arena_progression.gd`, compared hall by hall (doors, held waves, lights, sun) through a
   whole run. Step 1 is complete; the builder now plans the layout and places pieces. The builder becomes "plan the layout, then place pieces".
2. Route every placement through one function, `_place(kind, xform, params)`. In normal mode it
   builds the mesh as now; this is the only step that touches many lines.
3. Add `ArenaPiece` and record mode for **one hall** (the Cellar) and try editing it.
4. Add `ArenaLayout` and the builder's `layout` export; progression reads from it.
5. Convert the other halls one by one.

## Things to watch

- **`_rng` order.** Layouts must stay the same per seed, so record mode must roll the dice
  in exactly the same order as build mode. Step 2 guarantees that by using the same code path.
- **MultiMeshes and scatter** (gibs, growths, motes, embers): thousands of instances. Bake them
  as one `ArenaScatter` piece per hall (area + count + seed), not one node each.
- **Colliders** stay attached to their piece, so moving a piece moves its collision. Enemies
  mostly chase in straight lines, so big moves can block paths; that is a design choice.
- **Upgrade toggles** (`cellar_upgrade`, ...) become a property of the bake: bake with the
  toggles you want.
- **Animated pieces** (swaying carcasses, the moving line in the Abattoir) keep their `_process`
  in the piece, so they also animate in the editor (`@tool`); guard with
  `Engine.is_editor_hint()` where that is unwanted.
- **Cost:** a baked layout loads faster than generating it (no `_rng`, no layout search), so
  this also helps startup on slow machines.

## Open questions for you

1. Is editing *positions* enough, or do you want to change materials and sizes per piece too?
2. Should a baked layout replace the seed in the shipped game, or stay a separate option?
3. Do Heaven and the House need the same treatment, or only Hell?
