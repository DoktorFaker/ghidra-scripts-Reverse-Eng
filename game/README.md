# Below the Waterline

An original 2D puzzle-platformer in a monochrome silhouette style, built in Godot 4.6.
Status: **playable prototype of Chapter 1**.

A small hooded figure, Pell, crosses the grounds of the sinking Grand Marlowe Hotel at night.
There are no words. You run, climb, push and hide, and if something catches you, you try again
from a moment earlier.

![Garden path](docs/01_garden.jpg)
![Searchlight courtyard](docs/04_courtyard.jpg)
![The Bellhop gives chase](docs/05_chase.jpg)

## Play it

**In a browser:** https://below-the-waterline.pages.dev

**In Godot:**


1. Install [Godot 4.6](https://godotengine.org/download) (the standard build, not .NET).
2. In the Project Manager choose **Import** and pick `game/project.godot`.
3. Press **F5**.

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | A / D or arrow keys | Left stick / D-pad |
| Jump | Space, W or Up | A |
| Grab (hold): push and pull crates | E, Shift or Ctrl | X or RB |
| Pause | Esc or P | Start |

Jump at a wall while holding toward it to grab its edge and climb up.

## Chapter 1

| Stretch | What happens |
|---|---|
| Garden path | Jump the step, grab the top of the garden wall and climb over. |
| Service yard | A shutter blocks the way. Grab the crate and push it onto the pressure plate to lift it. |
| Loading dock | The wall is too high. Push the crate off the dock, push it to the wall, climb it. |
| Courtyard | A lamp on a pole sweeps the ground. Wait behind the laundry carts until the beam passes. |
| Kitchen yard | The Bellhop bursts out of a door. Run, vault the bins, climb the coal bunker and jump the flooded gap. It can't follow across. |
| Basement steps | Down into the water and through the drain. |

## Play in a browser / publish to the web

```bash
bash game/tools/build_web.sh
```

This needs Godot's Web export templates installed. It builds `build/web/`: upload that folder
(or a zip of it) to Cloudflare Pages via **Workers & Pages → Create → Pages → Upload assets**, or
to any static host. The engine file is shipped gzipped because Cloudflare Pages refuses files over 25 MB.

## The look

- **Depth:** grey parallax layers (the town, the hotel, the garden) scroll at different speeds and are drawn out of focus. Black shapes in the foreground pass in front, blurred.
- **Film:** a full-screen pass turns everything monochrome and adds a contrast curve, soft focus at the edges, a heavy vignette, grain, flicker and the odd scratch.
- **Pell:** smooth curved shapes on a jointed skeleton, animated in code. It has a full run cycle with knee lift, toe-off, hip bob and arm swing; idle breathing and glances; turning; jump take-off, tuck and falling flail; landing squash; push and pull poses; a ledge hang and climb; and deaths. The coat hem and hood tip are on springs, so they trail and bounce.

![Pell's poses](docs/pell_poses.jpg)

## How it is built

Everything is generated in code, so there are no art or sound files yet.

| File | Purpose |
|---|---|
| `scripts/main.gd` | Runs the chapter: sky, follow camera, dust, checkpoints, deaths, chase, ending |
| `scripts/chapter1.gd` | Level layout, parallax layers, crates, plate, shutter, searchlight |
| `scripts/player.gd` | Pell's movement: run, jump, ledge grab and climb, grabbing crates |
| `scripts/pell_rig.gd` | Pell's body shapes and all of the animation |
| `scripts/bellhop.gd` | The pursuer: emerges, chases, can't climb high or cross gaps |
| `scripts/searchlight.gd` | The sweeping lamp and its line-of-sight check |
| `scripts/plate.gd`, `shutter.gd` | Pressure plate and the shutter it lifts |
| `scripts/hud.gd` | Film effect, fades, titles, pause |
| `scripts/sfx.gd` | Wind, footsteps, machinery and stingers, synthesised in code |
| `scripts/level_builder.gd` | Shape helpers and the depth-of-field blur |

## Tests

An automated playtest drives the real game with simulated input through every obstacle,
puzzle and danger (30 checks):

```bash
godot --headless --path game --import
godot --headless --path game res://tests/run_tests.tscn
```

`tests/screenshots.tscn` and `tests/pose_sheet.tscn` render preview images. They need a display (or `xvfb-run`).
