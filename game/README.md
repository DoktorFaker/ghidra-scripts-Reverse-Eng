# Below the Waterline

An original 2D puzzle-platformer in a monochrome silhouette style, built in Godot 4.6.
Status: **playable prototype of Chapter 1**.

A small hooded figure, Pell, crosses the grounds of the sinking Grand Marlowe Hotel at night.
There are no words. You run, climb, push and hide, and if something catches you, you try again
from a moment earlier.

![Lamps in the service yard](docs/01_lamps.jpg)
![Searchlight courtyard](docs/02_courtyard.jpg)
![The hedge garden](docs/03_garden.jpg)
![The orchard road](docs/04_bike.jpg)

## Play it

**In a browser:** https://below-the-waterline.pages.dev (works on phones too: hold the phone sideways and use the on-screen buttons)

**In Godot:**


1. Install [Godot 4.6](https://godotengine.org/download) (the standard build, not .NET).
2. In the Project Manager choose **Import** and pick `game/project.godot`.
3. Press **F5**.

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | A / D or arrow keys | Left stick / D-pad |
| Jump | Space, W or Up | A |
| Grab (hold): push and pull crates; get on/off the bike; pull a lever | E, Shift or Ctrl | X or RB |
| Hide (hold, inside a bush) | S or Down | D-pad down |
| Pause | Esc or P | Start |

On a phone or tablet, on-screen buttons appear: ◀ ▶ on the left; jump, grab (hand) and hide (▼) on the right. Phones use a lighter version of the blur and light-ray effects.

Jump at a wall while holding toward it to grab its edge and climb up.

## Chapter 1

| Stretch | What happens |
|---|---|
| Garden path | Jump the step, grab the top of the garden wall and climb over. |
| Service yard | A shutter blocks the way. Grab the crate and push it onto the pressure plate to lift it. |
| Loading dock | The wall is too high. Push the crate off the dock, push it to the wall, climb it. |
| Courtyard | A lamp on a pole sweeps the ground. Wait behind the laundry carts until the beam passes. |
| Kitchen yard | The Bellhop bursts out of a door. Run, vault the bins, climb the coal bunker and jump the flooded gap. It can't follow across. |
| Basement | Wade through the flooded cellar and climb out into the garden. |
| Hedge garden | **The Gardener** walks the paths with his lantern and hunts by sight. Hold down inside a bush to hide while his light passes. Pull the lever to open the gate, but its screech brings him over to look. |
| Orchard road | Take the bike. The Bellhop rises behind you. Hop the fallen branches, hit the ramp at speed and fly across the ravine, too wide to jump on foot. |
| Boathouse | Out along the jetty, to the end of the chapter. |

## Play in a browser / publish to the web

```bash
bash game/tools/build_web.sh
```

This needs Godot's Web export templates installed. It builds `build/web/`: upload that folder
(or a zip of it) to Cloudflare Pages via **Workers & Pages → Create → Pages → Upload assets**, or
to any static host. The engine file is shipped gzipped because Cloudflare Pages refuses files over 25 MB.

## The look

- **Depth:** two hazy mountain ridges, the distant town, the hotel and the garden scroll at different speeds and are drawn out of focus; the farther, the paler. Black shapes in the foreground pass in front, blurred.
- **Light:** a hazy moon sits low behind the hotel. A screen-space volumetric pass gathers its light through the fog, so roofs, trees and figures cut long shafts of shadow. Hanging lamps sway, flicker and throw soft cones. The Gardener's lantern and the courtyard searchlight light the ground.
- **Rim light:** characters and solid edges catch the light from above, so silhouettes read as rounded shapes, not cut-out cardboard.
- **Life:** grass and laundry sway in the wind, water ripples, crows flap off as you approach, and dust drifts through the air.
- **Film:** a full-screen pass turns everything monochrome and adds a contrast curve, soft focus at the edges, a heavy vignette, grain, flicker and the odd scratch.
- **Pell:** smooth curved shapes on a jointed skeleton, animated in code. It has a full run cycle with knee lift, toe-off, hip bob and arm swing; idle breathing and glances; turning; jump take-off, tuck and falling flail; landing squash; push and pull poses; a ledge hang and climb; hiding; riding the bike (legs and arms solved with inverse kinematics to the pedals and handlebars); and deaths. The coat hem and hood tip are on springs, so they trail and bounce.

## Sound

Footsteps are real recordings and change with the surface (grass, gravel, stone, wood, metal, water). Doors, creaking metal, latches, impacts and cloth are recorded too. All are CC0 (public domain); see [sounds/CREDITS.md](sounds/CREDITS.md). Wind, water, the heartbeat during chases, bells, crows and the bike are synthesised in code. Monsters' footsteps are positional, so you hear them coming.

![Pell's poses](docs/pell_poses.jpg)

## How it is built

Characters, lights and effects are made in code. The scenery (gnarled trees, the gothic hotel wings, the
distant church and mill, wrought-iron fences, lamp posts, the statue, urns, bench and hiding bushes) is modelled
in **Blender** by `art/blender/silhouettes.py`, which uses the modelling library from
[blender-object-bundle](https://github.com/DoktorFaker/blender-object-bundle-fir-games-graphics-) (MIT, in
`art/blender/lib/`). It renders each piece as a white silhouette sprite into `art/sprites/`, plus a manifest of sizes
and window positions; the game tints each sprite to its layer's grey. To rebuild the art (Blender 4.2+):

```bash
blender -b --factory-startup -P game/art/blender/silhouettes.py
```

Recorded sounds live in `sounds/`.

| File | Purpose |
|---|---|
| `scripts/main.gd` | Runs the chapter: sky, follow camera, dust, checkpoints, deaths, chase, ending |
| `scripts/chapter1.gd` | Level layout, parallax layers, crates, plate, shutter, searchlight |
| `scripts/player.gd` | Pell's movement: run, jump, ledge grab and climb, grabbing crates |
| `scripts/pell_rig.gd` | Pell's body shapes and all of the animation |
| `scripts/bellhop.gd` | The pursuer: emerges, chases, can't climb high or cross gaps |
| `scripts/gardener.gd` | The lantern-carrying Gardener: patrols, hunts by sight, investigates noises |
| `scripts/bike.gd` | The bicycle (wheels and pedals turn as Pell rides) |
| `scripts/lever.gd`, `scripts/crow.gd` | The garden lever, and crows that fly off |
| `scripts/searchlight.gd` | The sweeping lamp and its line-of-sight check |
| `scripts/plate.gd`, `shutter.gd` | Pressure plate and the shutter it lifts |
| `scripts/hud.gd` | Film effect, fades, titles, pause |
| `scripts/sfx.gd` | Wind, footsteps, machinery and stingers, synthesised in code |
| `scripts/level_builder.gd` | Shape helpers and the depth-of-field blur |

## Tests

An automated playtest drives the real game with simulated input through every obstacle,
puzzle and danger (56 checks):

```bash
godot --headless --path game --import
godot --headless --path game res://tests/run_tests.tscn
```

`tests/screenshots.tscn` and `tests/pose_sheet.tscn` render preview images. They need a display (or `xvfb-run`).
