# art/

All game art, found by file name at runtime (see `scripts/art.gd`). Subfolders are only for tidiness.

- `throwables/`: `<id>.png` side view (512x512), `<id>_spin.png` 8-frame spin strip (4096x512), `<id>_top.png` top view.
  Pack 8 (optional, each replaces a code-driven pose): `<id>_squash`, `<id>_stretch`, `<id>_happy` (512x512), plus particle sheets (512x128, 4 cells): `fx_crumbs`,
  `fx_pizza_bits`, `fx_hearts`, `fx_syrup`, `fx_notes`, `fx_rock_bits`, `fx_frisbee_air`, `fx_duck_bubbles`,
  `fx_crystal_glints`, `fx_gold_glints`, `fx_pebble_drops`, `fx_classic_drops`, `fx_sink_bubbles`, `fx_heart_ring`,
  and `fx_ripple_thin` (512x512). White sheets (air, droplets, bubbles) are tinted in code. Sinking is code-driven
  (the object goes into the real water, `shaders/underwater.gdshader`); the pack's `<id>_sink` strips are not used.
  Pack 24 (optional, FLY poses): `<id>_rise`, `<id>_glide`, `<id>_dive` (512x512). All three must be present for a throwable; the game crossfades them by flight phase, otherwise it poses the spin strip in code.
- `backgrounds/`: per theme `bg_<theme>_sky` (1080x1920), `_far` (1080x800), `_mid` (1080x600), `_liquid` (1080x700 tile),
  plus `palettes.json` (liquid and splash colors, copied into `scripts/themes.gd`) and `parallax-layout.json`
- `obstacles/`: obstacles, pickups and targets (buoy art is kept but no longer drawn in a run)
- `ui/boot_splash.png`: boot splash (1080x1920, project setting stretch mode Cover, so tall phones crop the sides and tablets the top/bottom; keep the logo and stones away from the edges)
- `ui/app_icon/`: app icon pack 45 (Android adaptive foreground + background 432, iOS 1024 also used as the legacy Android and project icon, Play Store 512; no monochrome layer on purpose)
- `ui/`: buttons, stars, logo, result panel, and white FX sheets tinted in code
- `ui/` also holds the score pack (`ui_badge_x1..x5`, `ui_icon_crown`, `ui_icon_heavy`, `fx_burst_rays`) and, when delivered,
  the flight pack (`ui_energy_frame` 720x110 with a 600x56 window, `ui_energy_fill` 600x56 stripe, `ui_energy_full_glow`,
  `fx_wind_streaks`, `fx_flight_trail`, `ui_flight_wings`), the menu pack (`splash_key_art`, `ui_button_play_wide`,
  `ui_ribbon`, `ui_card_stone`, `ui_button_sound_on/off`, `ui_button_help`, `ui_howto_tap/ring/streak`) and the wind pack
  (`ui_wind_badge`, no longer used). Pack 6 (cues): `ui_event_chip` 400x96, `ui_wind_tag` and `ui_rush_tag` 720x192 (white, tinted
  in code), `fx_rush_streaks` 1024x256, `ui_rush_escaped` 480x240, `ui_fly_pip_empty/full/risk` 96x96, `ui_fly_badge` 208x160, `buoy_record` 256x256 (falls back to
  `target_bullseye_buoy`), `ui_ribbon_new_best` 1120x340. Missing files fall back to shapes drawn in code.
  Pack 7 (boxless cues): `ui_fly_wings` 256x192, `ui_fly_feather_empty/full/risk` 96x96 (FLY gauge, used instead of the pips),
  `ui_wind_gust` and `ui_rush_icon` 192x160 (white, tinted in code; the gust is mirrored for headwind), `ui_dot_full/empty`
  96x96 (white pebble dots, tinted). Pack 6's `ui_wind_tag`, `ui_rush_tag` and `ui_event_chip` pills are no longer drawn in run.
- Pack 14 (audio toggles, optional): `ui_button_music_on/off`, `ui_button_sound_on/off`, `ui_button_help` (256x256) in `ui/`;
  until they arrive the menu draws plain teal placeholder buttons.
- Pack 15 (map cards, optional): `ui_card_map` (700x1000), `ui_button_back` and `ui_button_maps` (256x256) in `ui/`. Until they
  arrive the WORLDS screen draws a plain cream card and uses the flipped `ui_button_next`. Optional per map:
  `map_card_<theme>` (640x760) replaces the card picture that is otherwise built from the map's background layers.
- Pack 10 (map buoys, optional): `buoy_<theme>` and `buoy_<theme>_best` (512x512, waterline at y = 420, nothing below it) in `ui/`.
  No longer drawn: buoys were removed from runs on 2026-12-08 (the files stay in the repository).
- Pack 12 (gold, optional): `ui_coin` and `ui_coin_side` 256x256, `ui_lock` 256x256, `ui_unlock_burst` 512x512, `ui_button_buy_wide`
  and `ui_button_buy_wide_off` 620x210 (blank middle, the game writes UNLOCK and the price) in `ui/`. Placeholders are drawn in code.
- Packs 15-22 (map identity, optional, one per map; prompts give exact sizes): in `biomes/<map>/` the liquid's surface strip
  `liq_<map>_surface` (1080x96) and floaters `liq_<map>_floaters` (1024x256, 4 cells), moving props `amb_<map>_1..4` (512x512),
  `fx_<map>_splash` and `fx_<map>_sink` (4096x512, 8 frames), `fx_<map>_mark` (512x256), `_ring`, `_perfect_ring`, `_launch`,
  `_perfect` (512x512), `_fly` (1024x256), particle sheets `_drops`, `_trail`, `_perfect_bits`, `_slip_bits` (white), `_sink_bits`,
  `_react_rock/gem/food/toy` (512x128, 4 cells) and the material coat `coat_<map>` (512x512, seamless). New backgrounds keep their
  names in `backgrounds/`; new creatures go in `obstacles/` with a third frame `<id>_idle2`. Settings per map: `scripts/biomes.gd`.
  Pack 15 (Lava Volcano) is in.
- `fonts/`: Lilita One by Juan Montoreano (SIL Open Font License 1.1, see `LilitaOne-OFL.txt`), the game's UI font

To replace a picture, drop a new PNG with the same name; Godot re-imports it automatically.

Size (2026-12-16): pictures no code draws live in `art_unused/` (not imported, not in the app; see its README).
All pictures are stored lossless (WebP lossless at the strongest setting: `rendering/textures/webp_compression`
in `project.godot`, method 6, factor 100), so the game shows exactly the same pixels. After pulling this change,
delete the `.godot/imported/` folder once (or reimport all art) so the existing cache is rebuilt with the new
setting; Godot does not reimport on its own when only that project setting changes.

Exception (2026-12-17, pending the owner's OK of the comparison sheets): everything under `throwables/` (side views,
spin strips, poses, mastery looks) is imported as WebP lossy at the highest quality (`compress/mode=1`,
`compress/lossy_quality=1.0` in each `.import`). These pictures are only ever drawn at about half their stored size or
smaller, where the difference measures above 46 dB PSNR. A new throwable picture must get the same two import lines.

Update (2026-12-18, trial for the store release, pending the owner's OK of the before/after captures): every picture in `art/` is now imported as WebP lossy at the
highest quality (`compress/mode=1`, `compress/lossy_quality=1.0`), except the app icons (`ui/app_icon/`) and
`ui/boot_splash.png`. A new picture must get the same two lines in its `.import`.
