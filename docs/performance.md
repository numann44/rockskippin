# Smooth play on weak phones

Notes from the old-phone stutter work (2026-12-08 and 2026-12-18). What made frames slow, what
fixed it, and how to measure it again.

## Measuring

`tests/startup_probe.gd` launches the game like a player (menu, PLAY after 2 s, then autoplay) and
logs every slow frame from the very first one, with what happened in it (new kinds of drawing,
pictures loaded on the main thread, texture memory change, nodes added).

A first launch after install (no compiled shaders anywhere):

```
rm -rf ~/.local/share/godot/app_userdata/*/shader_cache
MESA_SHADER_CACHE_DISABLE=true xvfb-run -a -s "-screen 0 1080x1920x24" \
  godot --path . --rendering-driver opengl3 --script res://tests/startup_probe.gd -- --screen=menu --frames=3000
```

Useful extras: `--no-warmup` (the game without the shader warm-up), `--mark` (frame markers on
stdout: with `MESA_SHADER_DUMP_PATH=<dir>` each compiled shader's file time tells the frame it was
compiled in), `--collect-labels` (font size / outline pairs and letters drawn), `--overdraw`
(how many screens of pictures are drawn).

`tests/perf_probe.gd` measures a long run (frame times, draw calls, memory).

## Causes found and fixes

| Cause | Fix |
|---|---|
| The Compatibility renderer compiles a shader variant the first time it is drawn: PLAY (stone's underwater shader), first throw (polygons), first skip (particles), first RUSH (edge shader), lines. 80-180 ms each on a first launch. | `scripts/warmup.gd` draws one tiny almost invisible piece of each variant under everything in the first frame, behind the boot splash. Godot keeps compiled shaders in `user://shader_cache`, so later launches are quick. A new shader or a new kind of drawing in a run belongs in `main._warm_shaders()`. |
| The map haze made a new Shader on every map switch (compiled again each time). | One shared haze shader (`biome_fx.haze_shader()`). |
| Letters are drawn into the font cache on first use: the first PERFECT and score digits made a new glyph page mid-run. | The in-run words and digits are drawn off screen in the first frame (`main._warm_shaders()`). |
| A LONG / QUICK creature's three pictures loaded on the main thread when it was made (~10 ms each time on a desktop). | `Art.request()` starts them on a background thread one skip before they show; `obstacle.gd` takes them when ready. |
| Picture sizes read back from the GPU (`get_image()`): obstacle heights, throwable pose sizes, menu card crop. A read-back stalls a phone's GPU pipeline. | `scripts/art_rects.gd`, made by `tools/gen_art_rects.gd`. Run it after adding or changing obstacle, creature or throwable art; `-- --check` fails when it is out of date. |
| All ads loaded at once right at launch (web views, CPU). | `ads_admob.gd`: SDK starts 1.5 s after launch, one load at a time with 2 s gaps, only CONTINUE's ad loads during a run. |
| (2026-12-08) Synchronous picture decodes on screen switches, Vulkan Mobile renderer on Android. | Threaded `Art.prefetch` groups, Compatibility renderer. |

## Headless test crash

About one headless test run in 300 crashed inside the background picture loading. Headless runs use
Godot's dummy renderer, whose texture list is not thread safe (`RID_PtrOwner` in
`servers/rendering/dummy/storage/texture_storage.h`); the OpenGL one is
(`RID_Owner<Texture, true>`, "Textures can be created from threads"). Phones never use the dummy
renderer. `Art` now loads on the main thread in headless runs (`Art.threaded()`).
