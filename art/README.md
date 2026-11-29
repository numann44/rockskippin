# art/

All game art, found by file name at runtime (see `scripts/art.gd`). Subfolders are only for tidiness.

- `throwables/`: `<id>.png` side view (512x512), `<id>_spin.png` 8-frame spin strip (4096x512), `<id>_top.png` top view
- `backgrounds/`: per theme `bg_<theme>_sky` (1080x1920), `_far` (1080x800), `_mid` (1080x600), `_liquid` (1080x700 tile),
  plus `palettes.json` (liquid and splash colors, copied into `scripts/themes.gd`) and `parallax-layout.json`
- `obstacles/`: obstacles, pickups and targets (buoys are used as distance markers; the rest is for later)
- `ui/`: buttons, stars, logo, app icon, result panel, and white FX sheets tinted in code
- `ui/` also holds the score pack (`ui_badge_x1..x5`, `ui_icon_crown`, `ui_icon_heavy`, `fx_burst_rays`) and, when delivered,
  the flight pack (`ui_energy_frame` 720x110 with a 600x56 window, `ui_energy_fill` 600x56 stripe, `ui_energy_full_glow`,
  `fx_wind_streaks`, `fx_flight_trail`, `ui_flight_wings`), the menu pack (`splash_key_art`, `ui_button_play_wide`,
  `ui_ribbon`, `ui_card_stone`, `ui_button_sound_on/off`, `ui_button_help`, `ui_howto_tap/ring/streak`) and the wind pack
  (`ui_wind_badge` 560x300, `ui_wind_arrow` 200x200 pointing right). Missing files fall back to shapes drawn in code.
- `fonts/`: Lilita One by Juan Montoreano (SIL Open Font License 1.1, see `LilitaOne-OFL.txt`), the game's UI font

To replace a picture, drop a new PNG with the same name; Godot re-imports it automatically.
