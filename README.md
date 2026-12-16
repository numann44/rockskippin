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

- A PERFECT streak raises the combo (COMBO x2...): x2 at 3 in a row, x3 at 6, x4 at 10 and x5 at 15.
- EARLY/LATE risk: two in a row make the stone **heavy** (lower, quicker skips), three is the
  **last chance**, and a fourth sinks it. Only a PERFECT makes it light again, and that
  **NICE SAVE!** is worth 5 bonus points times the combo.
- Long flight: after 6 PERFECTs in a row a FLY gauge (wings + one dot per PERFECT, the same dot
  language as the wind/RUSH tags) appears at a fixed spot high in the sky, away from the stone; 6 more
  PERFECTs fill it (it pulses and reads READY!) and launch a long flight (bonus points, the camera pulls back). Land it with a tap,
  then the next few skips have a slower breather rhythm. One EARLY or LATE tap only puts the meter at
  risk (it turns red and reads AT RISK, the charge stays); a PERFECT saves it, a second slip empties it.
- Speed: the rhythm gets quicker from 0.82 s per skip down to a 0.30 s floor, reached at skip 90
  (about 0.62 s at skip 20, 0.46 s at 40, 0.36 s at 60). Skips never get lower than 40 px, so the arc stays readable.
- PERFECT window: it starts at ±40 ms and every 3 PERFECTs in a row narrow it by 1 ms, down to ±26 ms.
  An EARLY or LATE tap wins back half the way to ±40 ms. The target ring on the water gets a little
  smaller as the window narrows. Taps are judged in real time by when they happened (not the last
  frame), and slow-motion moments never widen the window.
- Risk reward: a PERFECT hit while the window is narrower is worth more, +2.5% of its base points
  for each ms below ±40 (up to +35% at ±26 ms), rounded.
- Speed levels: every 10 skips the level goes up (up to 15). Points per skip grow with the level, and
  from level 4 to 15 the EARLY/LATE window tightens a little each level (±120 to ±100 ms).
- Stages: every 25 skips is a new stage (POND, CREEK, ...). They are no longer shown; they only
  feed the hidden adaptive system's statistics.
- **Event director** (scripts/director.gd): one place decides when LONG/QUICK, wind, a small
  LONG-normal-QUICK pattern and RUSH happen. The run is a chain of waves (calm, build-up, peak, rest;
  10 skips while the rhythm is slow, 9 in the middle, 8 at top tempo). Each wave adds to a budget that
  grows with distance (1.6 + 0.019 per skip, at most 3.8) and each event has a cost (wind, LONG, QUICK 1,
  pattern 2, RUSH 3), spent in the build-up and peak. Rules: at least 2 calm skips after every event,
  never the same type twice in a row and the same type at most once per wave (twice in a big wave),
  never more than 8 skips without an event, the first event of a run is a LONG or QUICK on the 7th or 8th
  skip, RUSH from skip 30 and at least 22 skips apart (16 from level 10). The type that has been away the
  longest is preferred, so every run gets a varied mix. In the rest of a wave the rhythm breathes 5%
  slower, and the first wave after a level up starts with **SPEED UP!** (only while the rhythm can still
  get faster, never during an event).
- **Onboarding** (invisible, no text or tutorial screens): a new player meets the mechanics one at a
  time, in this order: LONG (7th skip), QUICK, wind, SPEED UP, the LONG-normal-QUICK pattern, RUSH, each
  alone with calm skips around it. Whatever a short run did not show comes early in the next run, so by
  run 2 (run 3 at the latest) everything has been seen. These runs are a little more relaxed (EARLY/LATE
  window 20% wider, rhythm 4% slower); onboarding ends once a run showed everything, or after run 3.
  Players with an older save of 3+ runs count as already onboarded.
- **Skill profile** (scripts/skill.gd, hidden, saved locally): PERFECT rate, early/late habit, usual
  best streak, how often FLY fills and how well this player does in each mechanic (LONG, QUICK,
  tailwind, headwind, pattern, RUSH, SPEED UP), compared with their own plain skips. It only tilts the
  mix a little toward what the player does worse (at most 20% more often, at least 90%), with one more
  calm skip after a weak mechanic, and the mechanic that ended the last run never opens the next one.
  Variety always wins over it: every reachable type (LONG, QUICK, wind, pattern, RUSH) comes once per
  rotation before any comes again, and no type passes 40% of a run's events. Inside a run a
  PERFECT streak past the player's usual one or a filling FLY gauge raises the pressure a little; two
  slips in a row drop it back to normal until the next wave is over.
  `tests/teach_sim.gd` plays simulated players (novice, average, strong, weak in wind, weak at LONG, an
  extreme mix) against the 0.1.12 director and prints each type's share (results in tests/sim_results_teach.txt).
  `tests/director_sim.gd` prints sample timelines and averages; `tests/director_check.gd` logs a real run.
- **RUSH** (scripts/rush.gd): a short burst of quicker skips worth **double points**, scheduled by the
  director. One skip before
  it the speed streaks turn orange; then a RUSH tag (dots = skips left) shows in the water just below the stone. It is
  10-20% quicker (harder ones get more common later in the run), lasts at most 6 skips and ends at once
  after 3 PERFECTs in a row inside it (**RUSH CLEAR!**, +8 x combo). Two breather skips follow
  (+10%, +5%). It never starts while the stone is heavy, during a gust, a long flight or its breather.
- Drag: each EARLY/LATE tap in a row also slows the stone down (shorter skips) until a PERFECT.
- Rhythm breaks: now and then a single skip comes clearly longer or quicker. The ring
  turns violet the moment the stone takes off, so you can read it but not memorize it.
- Wind gusts: now and then a tailwind (quicker rhythm) or headwind (slower) blows for
  5 skips, shown by a tag in the water right under the stone (chevrons, the word and one pip per
  skip left) and tinted streaks blowing across the stone's path. Events never overlap and never start
  while the stone is heavy or during a long flight and its breather.
- Cues where you look: the grade (PERFECT / EARLY / LATE and the points) pops above the stone, one
  at a time. Events (QUICK/LONG SKIP, HEAVY, LAST CHANCE, NICE SAVE!, RUSH CLEAR!...) show as one
  colored chip just under the water line; the wind/RUSH tag sits right below it and the FLY gauge has
  its own home high in the sky, so the area around the stone stays clean for the hit feedback; a less important one never pushes out a fresh, more
  important one. The top of the screen keeps only the score, the COMBO pill and one BEST line, which
  switches to the points still needed ("120 TO GO") when the record is close.
- No distance buoys are drawn in a run (removed 2026-12-08); the map's record still shows as the
  BEST / TO GO line and the ghost stone.
- Framing: the water line sits at 72% of the screen height, so the water below the stone is shallow.
- Game over card: just the score and the skip count (with your stone as the icon), plus a NEW BEST
  ribbon when you set one.
- Ghost stone: when your best score is about 3 PERFECT skips away, a faint "BEST" stone appears just
  ahead of you and gets closer as you close in. Beat the score and you get
  **PASSED YOUR BEST!**
- One best score for the whole game.

Every skip is a little faster than the last, so the rhythm keeps getting harder. There are no hand-made levels:
each run is endless and the goal is to beat your own best score. On the start screen use the arrows to pick
a background and tap the stone to change what you throw (12 throwables). Backgrounds and throwables are
skins only: they all play the same and share one best score.

Each throwable still has its own character, purely in looks and sound (`scripts/throwables.gd`, "feel"):
its own arc shape between the same contact times (the Grumpy Rock hops low and heavy, the frisbee hovers,
the pancake floats and flops), squash and stretch, spin, wobble or tumble, splash and ripple size, little
particles (cookie crumbs, pizza bits, hearts, notes, glints), camera shake, its own throw, skip, PERFECT and
sink sounds (the PERFECT sound climbs a pentatonic scale with the streak) and its own way of going under at
the end of a run. Hop timing, the PERFECT window, scoring and the adaptive system are identical for all of
them; `tests/feel_timing_check.gd` proves it by playing the same seeded run with each throwable.

## Running

1. Install [Godot 4](https://godotengine.org/download) (standard build, not .NET). Tested with 4.7.2.
2. Open Godot, click **Import**, and pick `project.godot` in this folder.
3. Press **F5** (on Mac **Cmd+B**) to play. On desktop the mouse works as touch.

Test helpers (after `--` on the command line): `--autoplay` plays perfectly by itself, `--autoplay-early` and `--autoplay-late` tap a little early or late every time,
`--theme=N` and `--throwable=N` pick the background and throwable, `--screen=title|menu|play` opens a screen
directly, `--howto` opens the how-to-play card, `--rhythm-test` makes rhythm events
come as often as the director's spacing rules allow, and `--demo` plays a scripted tour (menu, every throwable and
background, then a run with PERFECTs, EARLY and LATE taps, a flight, gusts, breaks and a miss) for gameplay videos. Test runs (`--autoplay*`, `--demo`) never save a record or a ghost.

## Hidden adaptive record system (developers)

`scripts/adaptive.gd` keeps a local player profile in the save file (lifetime totals, record history,
runs and near misses since the last record, the last 20 runs, timing error per rhythm speed, success on
each rhythm event, choke near the record, recovery after an EARLY/LATE, death map, fatigue, session
habits) and quietly shapes each run. It is never shown to the player. Every value is a matter of degree:

1. **Natural chance**: a log-normal fit of the recent scores gives the chance of beating the record on
   the next run with no intervention.
2. **Target pace**: a plateau confidence (0 to 1, learned from record gains, how cheaply records came and
   records per day) and maturity set the intended runs per record (6 for new players up to 15) and near
   misses per record (3 to 8). The target is never easier than the player's own natural pace.
3. **Only the difference is applied**: above the target the run gets a little busier near the record
   (capped by a pressure that drops with every near miss on that record, never reset by anything
   else); below it nothing is added. Maturity (runs, days played, best skips) scales it, and it is off
   for a player's first 5 runs and on a map with no record yet.
4. **Only close to the record, never past it**: the pressure ramps up from 85% of the record shown on
   the current map to the record itself, so most of a run plays the same for everyone. Past the record
   nothing is added: the extra events fade out within 2-3 skips and the director takes the unspent
   extra budget back at once. Breaking a record is never punished.
5. **One lever**: event frequency only. At its strongest the event director gets x1.15 event budget
   and picks patterns and RUSH a little more often; the calm gap after events never shrinks. The record
   never changes the PERFECT or EARLY/LATE window, the rhythm, the cue lead time, RUSH speed or which
   event type comes. Only for players who handle events. A brand-new player's first runs get a light
   warm-up instead (a slightly wider window and slower rhythm, fading with maturity).

All tuning constants are at the top of `adaptive.gd`; `ENABLED = false` turns it all off (for a
leaderboard or daily challenge). Test runs (`--autoplay*`, `--demo`) leave it off unless
`--adaptive-test` is given (nothing is saved then); `--adaptive-debug` prints its decisions in debug builds.

`tests/adaptive_sim.gd` plays a population of simulated players (precision, early/late bias, learning
curve, consistency, play pattern, reaction to near misses, experts, players who never reach skip 50, a
lucky outlier record, frame drops) with the system off and on and prints a table per archetype:

```
godot --headless --path . -s tests/adaptive_sim.gd -- --players=400 --runs=150
```

`--adaptive=res://tests/adaptive_initial.gd` runs the first, untuned version for comparison.

`tests/record_ease_sim.gd` is a focused check of the record pressure: one player with the pressure at its
strongest, the chance to reach the same score with two different records, and the levers skip by skip
after passing the record (`--old=res://path/to/other_adaptive.gd` compares another version). Results of
the change that softened it are in `tests/sim_results_record_ease.txt`.

```
godot --headless --path . -s tests/record_ease_sim.gd -- --runs=3000 --sd=22 --target=800 --rec-a=750 --rec-b=1000
```

## Project layout

- `scenes/main.tscn`: main scene
- `scripts/main.gd`: game loop, skip timing, camera, effects, UI
- `scripts/themes.gd`: the 8 background themes (look only)
- `scripts/throwables.gd`: the 12 throwables (look only)
- `scripts/stone.gd`, `stone_fx.gd`, `cue.gd`: the stone and its per-throwable feel and particles, the timing ring
- `scripts/wind_tag.gd`, `wind.gd`, `rush.gd`: the timed tag (wind, RUSH, FLY gauge), wind streaks, RUSH rules
- `tests/capture_cues.gd`: saves screenshots of the in-run cues and the game over card
- `tests/capture_feel.gd`: records one throwable's throw, skips and sinking frame by frame
- `tests/feel_timing_check.gd`: prints a seeded run's gameplay values; identical for every throwable
- `tests/combo_rhythm_check.gd`: proves a multiplier step (x2..x5) never changes the real time between touchdowns
- `scripts/adaptive.gd`: hidden adaptive record system (player profile and director)
- `tests/adaptive_sim.gd`: simulation that tunes and checks it
- `scripts/art.gd`: finds art in `art/` by file name
- `shaders/water.gdshader`: the animated liquid
- `audio/`: sound effects (synthesized for this game); `audio/throwables/<id>_{throw,skip,perfect,sink}.wav`
  are each throwable's own sounds, made by `tools/make_throwable_sfx.py`. Drop in a WAV with the same name
  to replace one.
- `scripts/music.gd`: adaptive background music. The game's tune "Pocket Pier" is split into three layers of
  the same loop that play in sync: `audio/music/pocket_pier_calm.ogg` (tonal part), `_groove.ogg` (drums, joins
  at 3 PERFECTs in a row) and `_full.ogg` (the rest, joins at 6, and during a RUSH or a long flight; the
  filter also opens up). An EARLY/LATE tap drops one level, a heavy stone muffles it, sinking slows it down.
  It is never synced to the skips and never changes gameplay. A throwable can get its own tune by adding
  `audio/music/<id>_{calm,groove,full}.ogg`.
- `audio/stones/<id>_{launch,normal,perfect,perfect_chain}.wav`: each throwable's own throw, EARLY/LATE skip
  and PERFECT sounds (`perfect_chain` from the 3rd PERFECT in a row). They come first; the older synthesized
  `audio/throwables/` sounds are only used where a file is missing (the sink sounds).
- `audio/ui/`: menu and reward sounds (button tap, window open/close, error, swap, gold, diamond, purchase,
  gift, mission, level up, new record, new card), played with `_play("<key>")`; the keys are in `SFX` in
  `scripts/main.gd`. These and the Seashell, Ninja Star and Shield sounds were made with Google Flow Music,
  with the game's own sounds as references, then cut and level matched.
- `tests/sfx_check.gd`: checks that every throwable has its 5 sounds and that the levels, lengths and reward
  sounds are right
- `tests/capture_music.gd`: records a run with sound (PERFECT streak, a slip, sinking) to hear the music
- `art/`: all images, see `art/README.md`

## Android build

`export_presets.cfg` holds an "Android" preset (package `com.rockskippin.game`, portrait, arm64-v8a, no Gradle build).
Export with Godot 4.7.2 and its export templates installed:

```
godot --headless --path . --export-release Android build/rockskippin.apk
```

The preset has `package/signed=false`. Sign the APK with your own debug or release keystore
(for example `apksigner sign --ks <keystore> build/rockskippin.apk`) before installing it on a device.
Never commit keystores; `build/` is ignored.
