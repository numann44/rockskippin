# Rock Skippin'

A cute stone skipping game for iOS and Android, made with Godot 4 (portrait, 1080x1920).

## How to play

1. Tap to throw the stone.
2. Watch the ring on the water: the outer ring shrinks onto the inner one at the exact moment the stone lands.
3. Tap right as the stone touches the water:
   - **PERFECT**: a higher skip, 3 points times your multiplier, and your PERFECT streak grows
   - **EARLY** or **LATE** (a bit before or after touchdown): a normal skip, 1 point, and the streak and
     multiplier reset. The splash lands ahead of the stone on EARLY and behind it on LATE.
   - Far too early (**SPLASH!**) or no tap in time (**SUNK!**): the stone sinks and the run is over.

### Scoring

- A PERFECT streak raises the multiplier: x2 at 3 in a row, x3 at 6, x4 at 10 and x5 at 15.
- EARLY/LATE risk: two in a row make the stone **heavy** (lower, quicker skips), three is the
  **last chance**, and a fourth sinks it. Only a PERFECT makes it light again, and that
  **clutch save** is worth 5 bonus points times the multiplier.
- Long flight: after 6 PERFECTs in a row an energy bar appears; 6 more PERFECTs in a row fill it
  and launch a long flight (bonus points, the camera pulls back). Land it with a tap, then the next
  few skips have a slower breather rhythm. An EARLY or LATE tap empties the bar, and each flight needs a fresh
  streak of 12.
- Speed: the rhythm gets quicker for the whole run, easing from 0.82 s per skip toward a 0.28 s floor
  (about 0.30 s around skip 150). Skips never get lower than 40 px, so the arc stays readable.
- Speed levels: every 10 skips the level goes up (up to 15). Points per skip grow with the level, and
  from level 4 to 15 the PERFECT and EARLY/LATE windows tighten a little each level (to ±36 / ±100 ms).
- Stages: every 25 skips you reach a new stage (POND, CREEK, RIVER, RAPIDS, FALLS, STORM, LEGEND),
  shown during the run and on the result card.
- Wave tempo: from level 3 the last four skips of each level are a **RUSH** (quicker), followed by two
  breather skips at the start of the next level.
- Drag: each EARLY/LATE tap in a row also slows the stone down (shorter skips) until a PERFECT.
- Rhythm breaks: from level 3, now and then a single skip comes clearly longer or quicker. The ring
  turns violet the moment the stone takes off, so you can read it but not memorize it.
- Wind gusts: from level 2, now and then a tailwind (quicker rhythm) or headwind (slower) blows for
  5 skips, shown by an arrow in the top-right corner. Breaks and gusts are rare, never overlap, and
  never start while the stone is heavy, during a RUSH, or during a long flight and its breather.
  After level 10 they come more often.
- Under your best score the HUD counts the points still needed ("120 TO GO").
- Ghost stone: when your best score is about 3 PERFECT skips away, a faint "BEST" stone appears just
  ahead of you and gets closer as you close in. Beat the score and you get
  **PASSED YOUR BEST!**
- One best score for the whole game.

Every skip is a little faster than the last, so the rhythm keeps getting harder. There are no hand-made levels:
each run is endless and the goal is to beat your own best score. On the start screen use the arrows to pick
a background and tap the stone to change what you throw (12 throwables). Backgrounds and throwables are
skins only: they all play the same and share one best score.

## Running

1. Install [Godot 4](https://godotengine.org/download) (standard build, not .NET). Tested with 4.7.2.
2. Open Godot, click **Import**, and pick `project.godot` in this folder.
3. Press **F5** (on Mac **Cmd+B**) to play. On desktop the mouse works as touch.

Test helpers (after `--` on the command line): `--autoplay` plays perfectly by itself, `--autoplay-early` and `--autoplay-late` tap a little early or late every time,
`--theme=N` and `--throwable=N` pick the background and throwable, `--screen=title|menu|play` opens a screen
directly, `--howto` opens the how-to-play card, `--rhythm-test` makes rhythm breaks and wind gusts
come as often as their cooldowns allow, and `--demo` plays a scripted tour (menu, every throwable and
background, then a run with PERFECTs, EARLY and LATE taps, a flight, gusts, breaks and a miss) for gameplay videos (it never saves a record).

## Project layout

- `scenes/main.tscn`: main scene
- `scripts/main.gd`: game loop, skip timing, camera, effects, UI
- `scripts/themes.gd`: the 8 background themes (look only)
- `scripts/throwables.gd`: the 12 throwables (look only)
- `scripts/stone.gd`, `cue.gd`, `buoys.gd`: the stone, the timing ring, distance buoys
- `scripts/art.gd`: finds art in `art/` by file name
- `shaders/water.gdshader`: the animated liquid
- `audio/`: sound effects (synthesized for this game)
- `art/`: all images, see `art/README.md`
