# Below the Waterline

An original fixed-camera horror adventure, built in Godot 4.6. Status: **playable prototype of Chapter 1**.

Pell, a night courier, wakes up in a flooded hotel lift and follows the hum of an old radio deeper into
the Grand Marlowe Hotel, which is slowly sinking. Nothing here can be fought. You crawl, climb, hide, and run.

![Laundry](docs/02_laundry.jpg)
![The Bellhop in the guest corridor](docs/03_corridor_bellhop.jpg)
![Kitchen chase](docs/05_kitchen_chase.jpg)

## Play it

1. Install [Godot 4.6](https://godotengine.org/download) (the standard build; no C#/.NET needed).
2. In the Project Manager choose **Import**, and pick `game/project.godot`.
3. Press **F5** (Run Project).

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | WASD / arrow keys | Left stick / D-pad |
| Run (loud) | Shift | RB |
| Crouch / crawl (silent) | Ctrl or C | B |
| Jump | Space | A |
| Use | E | X |
| Pause | Esc or P | Start |

## Chapter 1: The Grand Marlowe Hotel

| Area | What you do |
|---|---|
| Flooded lift lobby | Wade through water, jump fallen luggage, crawl under a collapsed ceiling. |
| Laundry | Push a crate to the linen cabinet, climb up, take the service key, unlock the staff door. |
| Guest corridor | **The Bellhop** patrols. It is blind and hunts by sound: walking is heard nearby, running far away, crawling not at all. Ring the reception bell to lure it, or hide under the tables. |
| Kitchen | The door slams and the chase begins. Jump the counter, crawl under the pot rack (the Bellhop must go the long way round), heave the heavy door open. |
| Service stairs | Down, below the waterline. End of the chapter. |

If the Bellhop touches you, you restart from the last room you entered.

## How it is built

Everything is made in code with placeholder art (coloured boxes, synthesised sound), so the
project has no asset files yet. Each piece can be swapped for real models and audio later.

| File | Purpose |
|---|---|
| `scripts/main.gd` | Runs a chapter: fixed cameras, checkpoints, hints, interaction, chase, ending |
| `scripts/chapter1.gd` | Chapter 1 layout, lights, camera zones, hide spots, checkpoints |
| `scripts/player.gd` | Movement relative to the fixed camera, crouch, jump, crate pushing, footstep noise |
| `scripts/stalker.gd` | Pursuer AI: patrol, investigate noise, listen, chase. It can use hearing, sight or both. |
| `scripts/door.gd`, `pickup.gd`, `bell.gd` | Things you can use |
| `scripts/radio.gd` | The humming radio that leads the way |
| `scripts/sfx.gd` | Placeholder sounds generated in code |
| `scripts/hud.gd` | Hints, prompts, fades, vignette and grain |
| `scripts/game.gd` | Global state (autoload `Game`): input map, noise events, inventory, pause |

## Tests

An automated playtest drives the real game with simulated input and checks every obstacle,
puzzle and Bellhop behaviour (42 checks):

```bash
godot --headless --path game --import
godot --headless --path game res://tests/run_tests.tscn
```

`tests/screenshots.tscn` renders preview images. It needs a display (or `xvfb-run`).

## Ideas for later chapters

Each chapter brings a new pursuer that hunts in a different way, reusing `stalker.gd`:

- **The Pickle Works:** a foreman who hunts by sight with a lantern. Break line of sight behind vats.
- **The Tide-Locked Chapel:** a choir that follows your wet footprints. Dry off or take the long way.
