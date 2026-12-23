# Performance on integrated graphics

Measured on 2026-12-23 on an Intel HD Graphics 530 (a laptop's integrated GPU, Skylake, i7-6820HQ)
at 1920x1080, with the default 3D resolution of 50%, using `tools/bench.gd` (`--gpu-index 1`
picks the Intel chip on that laptop; `0` is its NVIDIA Quadro M3000M). Frames per second at
each level's start, waves held:

| Place | Normal | LOW GRAPHICS |
|---|---:|---:|
| Cellar | 51 | 54 |
| Hall of Hooks | 44 | 51 |
| Corridor | 57 | 67 |
| Rooms | 55 | 59 |
| Abattoir | 43 | 54 |
| Guest House | 39 | 48 |
| Breach | 49 | 50 |
| Stairway | 59 | 74 |
| Heaven | 54 | 64 |
| House | 47 | 53 |
| Endless Hell, halls 1-4 | 42 / 44 / 49 / 37 | 39-45 / 40 / 45 / 42 |
| Endless Heaven | 56 | 59 |

Playable everywhere, 60 fps nowhere at 1080p on this chip. Same levels on the NVIDIA: 150-180.

## Where the time goes

`tools/bench.gd` turns one thing off at a time (`exp=`). On the three slowest places:

| Off | Guest House | Hell hall 4 | Hell hall 1 |
|---|---:|---:|---:|
| nothing | 39 | 38 | 36 |
| the screen shader (`nocrt`) | **50** | **49** | **51** |
| shadows | 36 | 36 | 42 |
| omni and spot lights | 42 | 40 | 45 |
| fog | 40 | 36 | 40 |
| particles | 38 | 37 | 41 |
| glow | 39 | 41 | 40 |
| reflections (SSR) | 37 | 43 | n/a |

- **The screen shader (`scenes/player/crt.gdshader`) costs about 6 ms a frame at 1080p**, more than
  anything in the levels. Not its maths: switching off its sharpen, colour fringes, grain,
  scratches and jitter (`exp=crt:name=value`) changes nothing measurable. The cost is the pass
  itself: a canvas shader that reads `hint_screen_texture` makes Godot copy the whole 1080p
  screen, then runs once per screen pixel, though its grid is only 793x484.
- Drawing the 2D layer at half size (`exp=half2d`, 3D kept at the same pixel count) wins 24-32%
  (Guest House 38→47, Hell hall 4 39→52, hall 1 42→55), but the HUD is laid out in 1920x1080
  pixels and comes out twice as large, so it is not used as is.

## Done

- LOW GRAPHICS also builds the endless Breach lean (`hell_quality = 0`: fewer lights, chains,
  embers): hall 4 38→42.

## Next, by expected gain

1. **Screen shader without the screen copy.** Render the 3D view into a `SubViewport` and draw it
   with the CRT shader as a texture (`TEXTURE`, not `hint_screen_texture`), or as a post-process
   on the camera. Either removes the full-screen copy; drawing that viewport at the shader's
   grid size (793x484, scaled up with nearest) would also cut the pass to a fifth of the pixels.
   Touches every level's `CanvasLayer/ColorRect2`, so worth doing once, in `scenes/story/grade.tscn`
   and the endless levels.
2. **HUD that keeps its size at a smaller 2D layer**, which would make `half2d` usable under LOW.
3. **The Guest House's 1,150 draw calls** (twice any other level): merging its repeated props
   would help the CPU side on slow machines.
