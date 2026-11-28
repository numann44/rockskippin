# Rock Skippin'

A cute stone skipping game for iOS and Android, made with Godot 4 (portrait, 1080x1920).

## How to play

1. Tap to throw the stone.
2. Watch the ring on the water: the outer ring shrinks onto the inner one at the exact moment the stone lands.
3. Tap right as the stone touches the water:
   - **PERFECT**: a higher skip, and your combo grows
   - **GOOD**: a normal skip, and your combo resets
   - Too early, too late or no tap: the stone sinks and the run is over.

Every skip is a little faster than the last, so the rhythm keeps getting harder. There are no levels:
each run is endless and the goal is to beat your own best. On the start screen use the arrows to pick
a background (each keeps its own best) and tap the stone to change what you throw (12 throwables).

## Running

1. Install [Godot 4](https://godotengine.org/download) (standard build, not .NET). Tested with 4.7.2.
2. Open Godot, click **Import**, and pick `project.godot` in this folder.
3. Press **F5** (on Mac **Cmd+B**) to play. On desktop the mouse works as touch.

Test helpers (after `--` on the command line): `--autoplay` plays perfectly by itself,
`--theme=N` and `--throwable=N` pick the background and throwable.

## Project layout

- `scenes/main.tscn`: main scene
- `scripts/main.gd`: game loop, skip timing, camera, effects, UI
- `scripts/themes.gd`: the 8 background themes (colors, rhythm)
- `scripts/throwables.gd`: the 12 throwables (size, speed, bounce)
- `scripts/stone.gd`, `cue.gd`, `buoys.gd`: the stone, the timing ring, distance buoys
- `scripts/art.gd`: finds art in `art/` by file name
- `shaders/water.gdshader`: the animated liquid
- `audio/`: sound effects (synthesized for this game)
- `art/`: all images, see `art/README.md`
