# art/

All game art, found by file name at runtime (see `scripts/art.gd`). Subfolders are only for tidiness.

- `throwables/`: `<id>.png` side view (512x512), `<id>_spin.png` 8-frame spin strip (4096x512), `<id>_top.png` top view
- `backgrounds/`: per theme `bg_<theme>_sky` (1080x1920), `_far` (1080x800), `_mid` (1080x600), `_liquid` (1080x700 tile),
  plus `palettes.json` (liquid and splash colors, copied into `scripts/themes.gd`) and `parallax-layout.json`
- `obstacles/`: obstacles, pickups and targets (buoys are used as distance markers; the rest is for later)
- `ui/`: buttons, stars, logo, app icon, result panel, and white FX sheets tinted in code
- `fonts/`: Lilita One by Juan Montoreano (SIL Open Font License 1.1, see `LilitaOne-OFL.txt`), the game's UI font

To replace a picture, drop a new PNG with the same name; Godot re-imports it automatically.
