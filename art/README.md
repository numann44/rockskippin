# art/

Drop generated art here (subfolders are fine). If a file name matches, the game uses it
automatically; otherwise it shows the placeholder drawn in code.

## Throwables (512x512, transparent PNG)
`<id>.png` side view, `<id>_spin.png` 8-frame spin strip (4096x512), `<id>_top.png` top view.

stone_classic, stone_pebble_small, stone_heavy, stone_heart, obj_pancake, obj_vinyl,
obj_pizza_slice, obj_frisbee, obj_cookie, obj_rubber_duck_flat, obj_crystal_shard, obj_golden_stone

## Backgrounds (4 layers per theme, all 1080 wide)
- `bg_<theme>_sky.png` 1080x1920, opaque
- `bg_<theme>_far.png` 1080x800, transparent, tiles horizontally
- `bg_<theme>_mid.png` 1080x600, transparent, tiles horizontally
- `bg_<theme>_liquid.png` 1080x700, liquid texture that tiles in every direction (waves are animated in code)

Themes: lake_morning, tropical_beach, swamp, frozen_lake, lava_volcano, candy_land, space, chocolate_factory
