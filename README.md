# Rock Skippin'

A cute stone skipping game for iOS and Android, made with Godot 4 (portrait, 1080x1920).

## How to play

Touch the screen, pull back like a slingshot, and release. The flatter and faster the stone
hits the liquid, the more it skips.

- Green aim dots: the stone will skip. Red: too steep, it will sink.
- A very flat first touch is a **PERFECT!** with slow motion and a speed bonus.
- Each level has three skip goals for 1 / 2 / 3 stars. One star unlocks the next level.
- Tap the button at the bottom to change what you throw (12 throwables).

## Running

1. Install [Godot 4](https://godotengine.org/download) (standard build, not .NET). Tested with 4.7.2.
2. Open Godot, click **Import**, and pick `project.godot` in this folder.
3. Press **F5** (on Mac **Cmd+B**) to play. On desktop the mouse works as touch.

## Project layout

- `scenes/main.tscn`: main scene
- `scripts/main.gd`: game loop, physics, camera, effects, UI
- `scripts/themes.gd`: the 8 level themes (colors, liquid behaviour, star goals)
- `scripts/throwables.gd`: the 12 throwables (size, color, physics)
- `scripts/art.gd`: finds art in `art/` by file name
- `scripts/*.gd`: placeholder drawing for hills, clouds, shore, stone, ripples, aim, stars
- `shaders/`: sky and liquid shaders
- `art/`: drop generated art here; see `art/README.md` for the file names

Until art is added, everything is drawn in code as placeholders.
