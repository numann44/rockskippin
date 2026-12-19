# art_unused/

Pictures the game never draws, moved out of `art/` so they are not packed into the app (size
work, 2026-12-16). The `.gdignore` file keeps Godot from importing or exporting this folder.

To use one again, move it back to the same place under `art/` (the game finds art by file name).
`tests/unused_art_check.gd` fails when code starts asking for a picture that is here.

## Removed buoys (19)

Buoys were removed from runs (2026-12-08); nothing draws them.

- `obstacles/obstacle_buoy.png`
- `obstacles/target_bullseye_buoy.png`
- `ui/buoy_candy_land.png`
- `ui/buoy_candy_land_best.png`
- `ui/buoy_chocolate_factory.png`
- `ui/buoy_chocolate_factory_best.png`
- `ui/buoy_frozen_lake.png`
- `ui/buoy_frozen_lake_best.png`
- `ui/buoy_lake_morning.png`
- `ui/buoy_lake_morning_best.png`
- `ui/buoy_lava_volcano.png`
- `ui/buoy_lava_volcano_best.png`
- `ui/buoy_record.png`
- `ui/buoy_space.png`
- `ui/buoy_space_best.png`
- `ui/buoy_swamp.png`
- `ui/buoy_swamp_best.png`
- `ui/buoy_tropical_beach.png`
- `ui/buoy_tropical_beach_best.png`

## Old pickups/targets (no pickups in game) (6)

Early prototype pickups and targets; the game has no pickups.

- `obstacles/pickup_boost.png`
- `obstacles/pickup_coin.png`
- `obstacles/pickup_extra_skip.png`
- `obstacles/pickup_gem.png`
- `obstacles/pickup_star.png`
- `obstacles/target_ring.png`

## Old LONG obstacle fallbacks (every creature has its own art) (7)

Only used by scripts/obstacles.gd as `fallback` when a LONG creature has no picture; every creature has one.

- `obstacles/obstacle_asteroid.png`
- `obstacles/obstacle_croc.png`
- `obstacles/obstacle_gummy_bear.png`
- `obstacles/obstacle_iceberg.png`
- `obstacles/obstacle_lava_rock.png`
- `obstacles/obstacle_log.png`
- `obstacles/obstacle_rock.png`

## Throwable top views (never drawn) (12)

Top views from the first throwable pack; no code draws a top view.

- `throwables/obj_cookie_top.png`
- `throwables/obj_crystal_shard_top.png`
- `throwables/obj_frisbee_top.png`
- `throwables/obj_golden_stone_top.png`
- `throwables/obj_pancake_top.png`
- `throwables/obj_pizza_slice_top.png`
- `throwables/obj_rubber_duck_flat_top.png`
- `throwables/obj_vinyl_top.png`
- `throwables/stone_classic_top.png`
- `throwables/stone_heart_top.png`
- `throwables/stone_heavy_top.png`
- `throwables/stone_pebble_small_top.png`

## Old in-run pills and stars (replaced) (6)

Pack 6 pills and the empty star were replaced (pack 7 boxless cues, rate card uses full stars only); the FLY pips are only a fallback for the feathers.

- `ui/ui_fly_pip_empty.png`
- `ui/ui_fly_pip_full.png`
- `ui/ui_fly_pip_risk.png`
- `ui/ui_rush_tag.png`
- `ui/ui_star_empty.png`
- `ui/ui_wind_tag.png`

## Old top-up card art (card now uses UI kit) (3)

scripts/topup_card.gd builds the card from the UI kit (pack 44).

- `ui/topup/topup_button_shop.png`
- `ui/topup/topup_button_topup.png`
- `ui/topup/topup_panel.png`

## Old daily gift tiles (now UI kit cards) (6)

main.gd uses these only when `kit_card` is missing.

- `ui/diamonds/login_tile.png`
- `ui/diamonds/login_tile_big.png`
- `ui/diamonds/login_tile_big_done.png`
- `ui/diamonds/login_tile_big_today.png`
- `ui/diamonds/login_tile_done.png`
- `ui/diamonds/login_tile_today.png`

## Old buttons/cards replaced by UI kit (pack 44) (30)

scripts/art.gd ALIAS / TILES serve the UI kit picture for these ids whenever the kit is there.

- `ui/album/ui_button_album.png`
- `ui/diamonds/ui_button_close.png`
- `ui/diamonds/ui_button_continue_ad.png`
- `ui/diamonds/ui_button_continue_diamond.png`
- `ui/diamonds/ui_button_x2_wide.png`
- `ui/missions/missions_bar_back.png`
- `ui/missions/missions_bar_fill_gold.png`
- `ui/missions/missions_bar_fill_green.png`
- `ui/missions/missions_card.png`
- `ui/missions/missions_card_done.png`
- `ui/missions/missions_card_hard.png`
- `ui/missions/ui_button_missions.png`
- `ui/rate/ui_button_mail.png`
- `ui/rate/ui_button_rate.png`
- `ui/shop/ui_button_shop.png`
- `ui/ui_button_back.png`
- `ui/ui_button_buy_wide.png`
- `ui/ui_button_buy_wide_off.png`
- `ui/ui_button_help.png`
- `ui/ui_button_home.png`
- `ui/ui_button_maps.png`
- `ui/ui_button_music_off.png`
- `ui/ui_button_music_on.png`
- `ui/ui_button_next.png`
- `ui/ui_button_pause.png`
- `ui/ui_button_play.png`
- `ui/ui_button_retry.png`
- `ui/ui_button_sound_off.png`
- `ui/ui_button_sound_on.png`
- `ui/ui_panel_level_complete.png`

## Map skip effects switched off (biome_fx UNUSED) (56)

Listed in `UNUSED` in scripts/biome_fx.gd (skip FX rework 2026-12-05): never loaded.

- `biomes/candy_land/fx_candy_land_launch.png`
- `biomes/candy_land/fx_candy_land_mark.png`
- `biomes/candy_land/fx_candy_land_perfect_bits.png`
- `biomes/candy_land/fx_candy_land_perfect_ring.png`
- `biomes/candy_land/fx_candy_land_ring.png`
- `biomes/candy_land/fx_candy_land_sink.png`
- `biomes/candy_land/fx_candy_land_slip_bits.png`
- `biomes/chocolate_factory/fx_chocolate_factory_launch.png`
- `biomes/chocolate_factory/fx_chocolate_factory_mark.png`
- `biomes/chocolate_factory/fx_chocolate_factory_perfect_bits.png`
- `biomes/chocolate_factory/fx_chocolate_factory_perfect_ring.png`
- `biomes/chocolate_factory/fx_chocolate_factory_ring.png`
- `biomes/chocolate_factory/fx_chocolate_factory_sink.png`
- `biomes/chocolate_factory/fx_chocolate_factory_slip_bits.png`
- `biomes/frozen_lake/fx_frozen_lake_launch.png`
- `biomes/frozen_lake/fx_frozen_lake_mark.png`
- `biomes/frozen_lake/fx_frozen_lake_perfect_bits.png`
- `biomes/frozen_lake/fx_frozen_lake_perfect_ring.png`
- `biomes/frozen_lake/fx_frozen_lake_ring.png`
- `biomes/frozen_lake/fx_frozen_lake_sink.png`
- `biomes/frozen_lake/fx_frozen_lake_slip_bits.png`
- `biomes/lake_morning/fx_lake_morning_launch.png`
- `biomes/lake_morning/fx_lake_morning_mark.png`
- `biomes/lake_morning/fx_lake_morning_perfect_bits.png`
- `biomes/lake_morning/fx_lake_morning_perfect_ring.png`
- `biomes/lake_morning/fx_lake_morning_ring.png`
- `biomes/lake_morning/fx_lake_morning_sink.png`
- `biomes/lake_morning/fx_lake_morning_slip_bits.png`
- `biomes/lava_volcano/fx_lava_volcano_launch.png`
- `biomes/lava_volcano/fx_lava_volcano_mark.png`
- `biomes/lava_volcano/fx_lava_volcano_perfect_bits.png`
- `biomes/lava_volcano/fx_lava_volcano_perfect_ring.png`
- `biomes/lava_volcano/fx_lava_volcano_ring.png`
- `biomes/lava_volcano/fx_lava_volcano_sink.png`
- `biomes/lava_volcano/fx_lava_volcano_slip_bits.png`
- `biomes/space/fx_space_launch.png`
- `biomes/space/fx_space_mark.png`
- `biomes/space/fx_space_perfect_bits.png`
- `biomes/space/fx_space_perfect_ring.png`
- `biomes/space/fx_space_ring.png`
- `biomes/space/fx_space_sink.png`
- `biomes/space/fx_space_slip_bits.png`
- `biomes/swamp/fx_swamp_launch.png`
- `biomes/swamp/fx_swamp_mark.png`
- `biomes/swamp/fx_swamp_perfect_bits.png`
- `biomes/swamp/fx_swamp_perfect_ring.png`
- `biomes/swamp/fx_swamp_ring.png`
- `biomes/swamp/fx_swamp_sink.png`
- `biomes/swamp/fx_swamp_slip_bits.png`
- `biomes/tropical_beach/fx_tropical_beach_launch.png`
- `biomes/tropical_beach/fx_tropical_beach_mark.png`
- `biomes/tropical_beach/fx_tropical_beach_perfect_bits.png`
- `biomes/tropical_beach/fx_tropical_beach_perfect_ring.png`
- `biomes/tropical_beach/fx_tropical_beach_ring.png`
- `biomes/tropical_beach/fx_tropical_beach_sink.png`
- `biomes/tropical_beach/fx_tropical_beach_slip_bits.png`

## Moving background props not in any map list (17)

No `ambient` entry in scripts/biomes.gd uses this prop number for its map.

- `biomes/candy_land/amb_candy_land_1.png`
- `biomes/candy_land/amb_candy_land_2.png`
- `biomes/candy_land/amb_candy_land_3.png`
- `biomes/candy_land/amb_candy_land_4.png`
- `biomes/chocolate_factory/amb_chocolate_factory_2.png`
- `biomes/chocolate_factory/amb_chocolate_factory_4.png`
- `biomes/frozen_lake/amb_frozen_lake_2.png`
- `biomes/frozen_lake/amb_frozen_lake_3.png`
- `biomes/frozen_lake/amb_frozen_lake_4.png`
- `biomes/lake_morning/amb_lake_morning_2.png`
- `biomes/lake_morning/amb_lake_morning_4.png`
- `biomes/lava_volcano/amb_lava_volcano_1.png`
- `biomes/swamp/amb_swamp_2.png`
- `biomes/swamp/amb_swamp_3.png`
- `biomes/swamp/amb_swamp_4.png`
- `biomes/tropical_beach/amb_tropical_beach_2.png`
- `biomes/tropical_beach/amb_tropical_beach_3.png`
## Pre-kit art the screens no longer draw (15, moved 2026-12-17)

The shop, daily missions, daily gift and RATE US screens build the UI kit (pack 44) version whenever
`kit_panel` / `kit_button_*` (and for RATE US `rate_heart_scene`) are there, so these older pictures
are only reached when the kit is missing. `ui_fly_badge` is only a fallback for `ui_fly_wings`.

- `ui/diamonds/login_panel.png`
- `ui/missions/missions_button_collect.png`
- `ui/missions/missions_button_swap.png`
- `ui/rate/rate_card.png`
- `ui/rate/ui_button_rate_wide.png`
- `ui/shop/shop_board.png`
- `ui/shop/shop_button_ad.png`
- `ui/shop/shop_button_dia.png`
- `ui/shop/shop_button_price.png`
- `ui/shop/shop_card_free.png`
- `ui/shop/shop_card_gold.png`
- `ui/shop/shop_card_no_ads.png`
- `ui/shop/shop_card_no_ads_owned.png`
- `ui/shop/shop_card_pack.png`
- `ui/ui_fly_badge.png`
