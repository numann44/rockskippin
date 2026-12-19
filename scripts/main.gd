extends Node2D
## Rock Skippin' - main game.
##
## Tap to throw. Then tap exactly when the stone touches the liquid:
##   PERFECT (tight window) -> high skip, combo grows
##   EARLY / LATE (wider window, a bit before or after touchdown) -> normal skip, combo resets
##   no tap in time (SUNK!) or a SECOND tap before the EARLY window on one hop (SPLASH!)
##   -> the stone sinks and the run ends. The first too-early tap on a hop is forgiven.
## Skips get faster as the run goes on, so the rhythm keeps getting harder.

const Num := preload("res://scripts/num.gd")
const Themes := preload("res://scripts/themes.gd")
const Throwables := preload("res://scripts/throwables.gd")
const Art := preload("res://scripts/art.gd")
const StoneScript := preload("res://scripts/stone.gd")
const CueScript := preload("res://scripts/cue.gd")
const WindScript := preload("res://scripts/wind.gd")
const WindTagScript := preload("res://scripts/wind_tag.gd")
const RushScript := preload("res://scripts/rush.gd")
const EventFxScript := preload("res://scripts/event_fx.gd")
const RushTrailScript := preload("res://scripts/rush_trail.gd")
const MapMix := preload("res://scripts/map_mix.gd")
const DirectorScript := preload("res://scripts/director.gd")
const GhostScript := preload("res://scripts/ghost.gd")
const Obstacles := preload("res://scripts/obstacles.gd")
const ObstacleScript := preload("res://scripts/obstacle.gd")
const AdaptiveScript := preload("res://scripts/adaptive.gd")
const SkillScript := preload("res://scripts/skill.gd")
const LatencyScript := preload("res://scripts/latency.gd")
const DayGuardScript := preload("res://scripts/day_guard.gd")
const NetTimeScript := preload("res://scripts/net_time.gd")
const WaterShader := preload("res://shaders/water.gdshader")
const BiomeFxScript := preload("res://scripts/biome_fx.gd")
const Biomes := preload("res://scripts/biomes.gd")
const MusicScript := preload("res://scripts/music.gd")
const Gold := preload("res://scripts/gold.gd")
const TestGrant := preload("res://scripts/test_grant.gd")
const AlbumScript := preload("res://scripts/album.gd")
const ProgressScript := preload("res://scripts/progress.gd")
const Mastery := preload("res://scripts/mastery.gd")
const MapLevels := preload("res://scripts/map_levels.gd")
const AlbumScreen := preload("res://scripts/album_screen.gd")
const MissionsScript := preload("res://scripts/missions.gd")
const MissionsScreen := preload("res://scripts/missions_screen.gd")
const MasteryScreen := preload("res://scripts/mastery_screen.gd")
const Diamonds := preload("res://scripts/diamonds.gd")
const Ads := preload("res://scripts/ads.gd")
const Analytics := preload("res://scripts/analytics.gd")
const RateScript := preload("res://scripts/rate.gd")
const RateCard := preload("res://scripts/rate_card.gd")
const LandmarksScript := preload("res://scripts/landmarks.gd")
const ShopScript := preload("res://scripts/shop.gd")
const ShopScreen := preload("res://scripts/shop_screen.gd")
const Store := preload("res://scripts/store.gd")
const Licenses := preload("res://scripts/licenses.gd")
const AdRules := preload("res://scripts/ad_rules.gd")
const Notify := preload("res://scripts/notify.gd")
const RemindersScript := preload("res://scripts/reminders.gd")
const TopupCard := preload("res://scripts/topup_card.gd")
const Warmup := preload("res://scripts/warmup.gd")
const ArtRects := preload("res://scripts/art_rects.gd")
## Each throwable's own sounds: audio/throwables/<id>_<kind>.wav (drop in a file with the
## same name to replace one). A missing file falls back to the general sound.
const THR_SFX_KINDS := ["throw", "skip", "perfect", "sink"]
const THR_SFX_FALLBACK := {"throw": "throw", "skip": "skip", "perfect": "perfect", "sink": "sink", "perfect_chain": "perfect"}
## The game's own per-throwable sounds, audio/stones/<id>_<name>.wav, come first:
## launch = throw, normal = EARLY/LATE skip, perfect, perfect_chain = 3rd PERFECT in a row and on
const STONE_SFX := {"throw": "launch", "skip": "normal", "perfect": "perfect", "perfect_chain": "perfect_chain"}
## PERFECTs in a row before the perfect_chain sound takes over
const CHAIN_FROM := 3
const SFX := {
	"throw": preload("res://audio/throw.wav"),
	"skip": preload("res://audio/skip.wav"),
	"near": preload("res://audio/near.wav"),
	"perfect": preload("res://audio/perfect.wav"),
	"sink": preload("res://audio/sink.wav"),
	# Menus and rewards (audio/ui)
	"click": preload("res://audio/ui/button_tap.wav"),
	"open": preload("res://audio/ui/window_open.wav"),
	"close": preload("res://audio/ui/window_close.wav"),
	"error": preload("res://audio/ui/error.wav"),
	"swap": preload("res://audio/ui/swap.wav"),
	"gold": preload("res://audio/ui/gold_collect.wav"),
	"diamond": preload("res://audio/ui/diamond_collect.wav"),
	"purchase": preload("res://audio/ui/purchase.wav"),
	"gift": preload("res://audio/ui/gift.wav"),
	"mission": preload("res://audio/ui/mission_done.wav"),
	"level_up": preload("res://audio/ui/level_up.wav"),
	"record": preload("res://audio/ui/new_record.wav"),
	"new_card": preload("res://audio/ui/new_card.wav"),
}

## Screens that open over the menu as windows, with a soft swish in and out
const WINDOW_SCREENS := ["shop", "missions", "mastery", "album", "maps"]

enum State { READY, FLYING, SINKING, RESULT }
## NEAR is a tap in the wider window: shown as EARLY (before touchdown) or LATE (after it)
enum Grade { NONE, NEAR, PERFECT, DOOMED }

const WATER_Y := 0.0
## The world is drawn 1.5x bigger than the 1080x1920 viewport: 720x1280 world units are visible.
const BASE_ZOOM := 1.5
const VIEW_W := 720.0
## Puts the water line at y=1220 on a 1920-high screen, matching the background art layout.
const CAM_Y := -173.0
## Where the water line sits on screen (share of the screen height, from the top). Lower = less
## empty water under the stone. The camera height follows the screen's aspect ratio.
## Water line height on screen (0 = top, 1 = bottom); test runs can override it
var water_screen := 0.64
## FLY gauge height above the water line (px)
var fly_above := 610.0
const START_POS := Vector2(70, -150)
const PX_PER_METER := 50.0

## Timing windows around touchdown, in seconds.
## Timing windows, in real seconds (slow motion never widens them)
const NEAR_WINDOW := 0.12
## Taps earlier than this before touchdown are ignored (no penalty).
const EARLY_GUARD := 0.2

const FIRST_HOP_TIME := 1.05
const FIRST_HOP_DIST := 560.0
const FIRST_HOP_HEIGHT := 150.0
## Rhythm (the same for every theme and throwable): the skip time goes from START_HOP
## to FLOOR_HOP along a quadratic curve that lands on the floor at skip FLOOR_AT
## (see base_hop_time); from FLOOR_AT on it holds at the floor. 0.1.27: the floor is 20% slower
## (0.30 -> 0.36 s) and the climb about 25% gentler (floor at skip 110 instead of 90).
const START_HOP := 0.82
const FLOOR_HOP := 0.36
const FLOOR_AT := 110.0
## Past FLOOR_AT the rhythm keeps getting a little faster, in a straight line down to LATE_HOP at skip
## LATE_AT, then holds (a strong player still feels the pace grow on a long run)
const LATE_HOP := 0.32
const LATE_AT := 260.0
## Skips never get flatter than this (pixels), so the arc stays readable at speed
const MIN_HOP_HEIGHT := 40.0
## Speed levels: every LEVEL_EVERY skips the level goes up (points grow, windows tighten)
const LEVEL_EVERY := 10
const MAX_LEVEL := 15
## From this level on the EARLY/LATE window would get a little tighter each level, down to
## NEAR_WINDOW_MIN. 0.1.27: the minimum is 20% wider (0.10 -> 0.12 s), the same as NEAR_WINDOW,
## so the EARLY/LATE window now stays at 120 ms all run.
const TIGHTEN_FROM := 4
const NEAR_WINDOW_MIN := 0.12
const NEAR_STEP := 0.0017
## Streak-driven PERFECT window: every PERFECT_TIGHTEN_EVERY PERFECTs in a row narrow it by
## PERFECT_TIGHTEN_STEP, down to PERFECT_WINDOW_MIN. An EARLY/LATE tap wins back half the way to PERFECT_WINDOW.
const PERFECT_WINDOW := 0.040
## (0.1.27: minimum 20% wider, 26 -> 31 ms)
const PERFECT_WINDOW_MIN := 0.031
const PERFECT_TIGHTEN_STEP := 0.001
const PERFECT_TIGHTEN_EVERY := 3
## Risk reward: each ms the PERFECT window is narrower than PERFECT_WINDOW adds this share
## of the PERFECT base points (+35% at the minimum window), rounded
const TIGHT_BONUS_PER_MS := 0.025
## Stages: a named milestone every STAGE_EVERY skips, a goal to reach besides the score
const STAGE_EVERY := 25
const STAGES := ["POND", "CREEK", "RIVER", "RAPIDS", "FALLS", "STORM", "LEGEND"]
const STAGE_COLOR := Color("#e76f51")
## EARLY/LATE taps in a row drag the stone: forward speed multiplier by how many in a row
const DRAG := [1.0, 0.88, 0.78, 0.68]
## Rhythm breaks: now and then one skip comes clearly longer or quicker. When (and which rhythm event
## comes at all) is decided by the event director (scripts/director.gd).
## The break is decided one skip ahead: an obstacle shows up in the world (on the water for LONG,
## overhead for QUICK, see scripts/obstacles.gd), then the ring turns violet from takeoff.
const BREAK_LONG := 1.6
## QUICK skip time: BREAK_QUICK of the normal skip at the slow start, easing to BREAK_QUICK_FAST at
## top tempo, never shorter than QUICK_FLOOR seconds and always at most QUICK_RATIO_MAX of the
## normal skip (so it is clearly quicker). Once the rhythm is so fast that both cannot hold, QUICK
## skips stop and rhythm breaks are LONG (QUICK fades out from QUICK_FADE_FROM).
const BREAK_QUICK := 0.62
const BREAK_QUICK_FAST := 0.80
const QUICK_FLOOR := 0.30
const QUICK_RATIO_MAX := 0.82
const QUICK_FADE_FROM := 0.46
## Floor for other quicker hops (RUSH, tailwind)
const QUICK_MIN := 0.26
## Arc clearance around obstacles (presentation only): a LONG arc peaks this far above the obstacle,
## a QUICK arc stays this far under the overhead one
const LONG_CLEAR := 42.0
const QUICK_CLEAR := 30.0
const BREAK_COLOR := Color("#c792ff")
## Wind gusts: a few skips of tailwind (quicker rhythm) or headwind (slower), shown by an arrow
const GUST_HOPS := 5
const GUST_TAIL := 0.82
const GUST_HEAD := 1.22
## How strong the gust is on each of its hops: eases in and out
const GUST_RAMP := [0.5, 1.0, 1.0, 1.0, 0.5]
## RUSH rules (schedule, length, escape, power) live in scripts/rush.gd
const RUSH_COLOR := Color("#ff9f1c")
## Event callout priorities: a newer event only replaces a fresh one of higher priority
const PRIO_INFO := 1
const PRIO_ENERGY := 2
const PRIO_LOST := 3
const PRIO_MULT := 4
const PRIO_RHYTHM := 5
const PRIO_CLUTCH := 6
const PRIO_BEST := 7
const PRIO_HEAVY := 8
const PRIO_LAST := 9
const BASE_SPEED := 620.0
const MAX_SPEED := 1100.0
const HEIGHT_K := 190.0
const SAVE_PATH := "user://save.cfg"
const SafeSave := preload("res://scripts/safe_save.gd")
const SFX_BUS := "SFX"

## Scoring: PERFECT is worth more than EARLY/LATE, and a PERFECT streak raises the multiplier.
const POINTS_PERFECT := 3
const POINTS_NEAR := 1
## Extra points (times the multiplier) for a PERFECT that saves a heavy stone
const CLUTCH_BONUS := 5
## PERFECT streak needed for x2, x3, x4 and x5
const MULT_STEPS := [3, 6, 10, 15]
## A multiplier step (and every 5th PERFECT at the top multiplier) never touches game time: it used to
## start a 0.6 s slow motion, which pushed the next touchdown ~0.2 s late and broke the player's tapping
## rhythm (playtest 0.1.37). The moment is now presentation only: badge pop, burst, chime, flash, punch.
const MULT_COLORS := [Color("#ffffff"), Color("#b9f6ca"), Color("#7ad7ff"), Color("#ffd166"), Color("#ff7ae0")]
## EARLY/LATE risk, indexed by how many in a row: 2 = heavy, 3 = last chance, HEAVY_SINK = sinks
const HEAVY_SINK := 4
const HEAVY_HEIGHT := [1.0, 1.0, 0.6, 0.4]
const HEAVY_TIME := [1.0, 1.0, 0.92, 0.85]
const HEAVY_TINT := [Color(1, 1, 1), Color(1, 1, 1), Color(0.72, 0.7, 0.82), Color(0.55, 0.5, 0.64)]
## Long flight: PERFECTs in a row (counted since the last flight) charge the flight meter.
## The flight meter on the stone shows up at ENERGY_SHOW and launches the flight at ENERGY_FULL.
## The first EARLY or LATE tap only puts it at risk (a PERFECT saves it); a second one empties it.
const ENERGY_SHOW := 6
const ENERGY_FULL := 12
const FLIGHT_TIME := 2.6
const FLIGHT_HEIGHT := 430.0
const FLIGHT_SPEED := 1.5
const FLIGHT_ZOOM := 1.1
## Flight bonus points, times the multiplier (see flight_bonus()). The whole bonus is shown once, next
## to LIFTOFF; the points then tick into the score while the stone is in the air, FLY_TICKS times
## (no numbers of their own).
const FLIGHT_BONUS := 50
const FLY_TICKS := 5
## Where in the flight (0 = liftoff, 1 = touchdown) the first and the last tick come
const FLY_TICK_FROM := 0.14
const FLY_TICK_TO := 0.74
## After landing, this many skips get a slower, easier rhythm (a breather)
const BREATHER_HOPS := 3
const BREATHER_SLOW := 1.3
const ENERGY_COLOR := Color("#7ad7ff")
const DANGER_SHADER := """
shader_type canvas_item;
uniform float intensity = 0.0;
void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.0, 1.25);
	float v = smoothstep(0.36, 0.82, length(d));
	COLOR = vec4(0.85, 0.07, 0.12, v * intensity);
}
"""
## How long before touchdown the timing ring appears (must match cue.gd SHOW_TIME).
const CUE_SHOW_TIME := 0.55

const TEXT_DARK := Color("#2b2235")
const TEXT_PANEL := Color("#4a3328")
const GOLD := Color("#ffd166")
## Gold amounts written on the cream card (GOLD itself is too light there)
const GOLD_TEXT := Color("#c98a12")
## Diamond numbers (counter, rewards); placeholder colour until the art sets the look
const DIA_COLOR := Color("#8fe3ff")
const DIA_TEXT := Color("#2f8fb8")
const MINT := Color("#b9f6ca")
const RED := Color("#ff8a80")
## In-run lettering: every floating word gets its own hue so it reads at a glance.
## Timing grades are one family (same size and slot) told apart by temperature:
## EARLY cool blue, PERFECT gold in the middle, LATE hot red. Event words use the hues left over,
## and danger words (HEAVY, LAST CHANCE, sinking) are white with a red rim instead of a red fill,
## so they never read as LATE. RUSH keeps orange as its own color (tag, streaks).
const EARLY_COLOR := Color("#5b8cff")
const LATE_COLOR := Color("#ff4d4d")
const SPEED_UP_COLOR := Color("#ff6ad5")
const SAVED_COLOR := Color("#7cf29a")
const DANGER_FILL := Color("#ffffff")
const DANGER_RIM := Color("#c1121f")

## Kept across scene reloads.
static var theme_index := 0
static var throwable_index := 0
## Which screen the scene starts on: "title" (first launch), "menu" or "play"
static var screen := "title"
## Music and sound effects are switched off separately (menu buttons, kept in the save)
static var music_on := true
static var sfx_on := true
## Test helper (--demo): a scripted tour for a gameplay video. It walks the menu (every
## throwable, every background), starts a run and plays it with planned PERFECTs, EARLY and LATE taps and a miss.
static var demo_step := 0
## Hidden adaptive record system (scripts/adaptive.gd): the player profile, kept across scene reloads
static var adaptive: RefCounted = null
## Hidden skill profile (scripts/skill.gd): onboarding progress and what this player is good and weak at
static var skill: RefCounted = null

var theme_cfg: Dictionary
var thr: Dictionary
## The current throwable's feel (presentational only, see scripts/throwables.gd) and sounds
var feel: Dictionary
var thr_sfx: Dictionary = {}
## Adaptive background music (scripts/music.gd)
var music: Node
var state: State = State.READY
var paused := false
## Resume countdown (3, 2, 1) on top of a paused run: the run stays frozen until it ends
var counting := false
var countdown_node: Control
var countdown_tween: Tween
## Seconds each digit of the resume countdown stays on screen
const COUNT_STEP := 0.7
## Longest frame the countdown counts (s): a hitch only slows the numbers down
## Frames drawn after an ad closes before the revive and its countdown start
const REVIVE_BACK_FRAMES := 12
const COUNT_MAX_DT := 1.0 / 30.0
var autoplay := false
## Test helper: false lets a test script do the autoplay taps itself (tests/map_parity_check.gd)
var autoplay_taps := true
## Test helpers: autoplay taps a little early or a little late on every skip
var autoplay_early := false
var autoplay_late := false
var assist := false
## True once the player has finished their first game ever (saved). The slow-motion assist only runs before that.
var first_game_done := false
## Hidden per-device input latency compensation (scripts/latency.gd)
var latency: RefCounted = LatencyScript.new()
## Test helper: rhythm breaks and wind gusts come as often as their cooldowns allow, from LV1
var rhythm_test := false
## Test helper (preview captures): the next calm skip schedules this break (1 LONG, -1 QUICK)
var force_break := 0
## Test helper (preview captures): the director stays quiet and the next calm skip starts this event
## ("gust" or "rush"), if events_scripted is on
var events_scripted := false
var force_event := ""
var force_gust_dir := 0
## How a wind gust and a RUSH look (scripts/event_fx.gd): 8 = the user's pick (2026-12-14), 0 = the old
## shared streaks, 1..7 = preview options (--event-look=N)
var event_look := 8
var event_fx: Control
var rush_trail: Node2D
var demo := false
var demo_wait := 0.0
var demo_gusts := 0
var demo_end_t := 0.0
## The adaptive system is on for real play; test runs (autoplay, demo) leave it off unless
## --adaptive-test is given, and then nothing is saved. --adaptive-debug prints its decisions (debug builds only).
var adaptive_on := false
## Test helper (--teach-test): the run is a brand-new player's first onboarding run (nothing saved)
var teach_test := false
var adaptive_debug := false
var adaptive_rng := RandomNumberGenerator.new()
## Randomness for looks and sounds only, so presentation never shifts the gameplay random stream
var fx_rng := RandomNumberGenerator.new()
## Base skip time and rhythm event of the current hop (for the profile's per-rhythm and per-event skill)
var cur_base_hop := 0.82
var cur_event := ""

var skips := 0
var combo := 0
## Missions: skips landed at x5, PERFECTs in a row from the first skip, creatures passed this run
var x5_skips := 0
var clean_start := 0
var creatures_run := 0
var best_combo_run := 0
var perfects := 0
## RUSHes cleared this run (3 PERFECTs in a row inside one)
var rush_clears := 0
## Long flights this run and the flight's ticks still to pay
var flights := 0
var fly_ticks_left := 0
## Flight bonus points still to tick into the score
var fly_bonus_left := 0
## The player's gold and the throwables they own (id -> true). Saved in the profile.
var gold := 0
var owned := {}
## Maps bought with gold (the free one is always open), and each map's own records
var owned_maps := {}
var map_best := {}
var map_meters := {}
## The highest best score over all maps: the record the hidden adaptive profile tracks (each run is paced against the current map's best)
var overall_best := 0
## The map that is picked for play (theme_index may show a locked one on the map cards)
var map_selected := 0
## Screenshot scripts set this so they never write the player's save
var save_disabled := false
## Gold the counter shows right now (it counts up when a run pays out)
var shown_gold := 0.0
var best_skips := 0
var best_combo := 0
var score := 0
var shown_score := 0.0
var best_score := 0
## Longest distance ever reached, in meters
var best_meters := 0
var mult := 1
var top_mult_run := 1
var near_streak := 0
## Current PERFECT window (real seconds), driven by the PERFECT streak
var perfect_win := PERFECT_WINDOW
## PERFECTs in a row counted toward the next narrowing step
var tighten_count := 0
## Real time of the last game update, so a tap can be judged by when it happened, not the last frame
var frame_usec := 0
var contact_real := 0.0
var energy := 0
## This run's map mix (scripts/map_mix.gd): the map's own mix and flavour of the events, the FLY gauge
## (e_show / e_full PERFECTs) and its gold speciality (map_gold_count counts it)
var mix: Dictionary = MapMix.profile("")
var e_show: int = ENERGY_SHOW
var e_full: int = ENERGY_FULL
var map_gold_count := 0
var flying_long := false
var breather_left := 0
var flight_k := 0.0
var flight_fx_t := 0.0
var rhythm_break := 0  # 1 = long skip, -1 = quick skip (this hop only)
## A break decided for the NEXT hop (its obstacle is already in the world)
var pending_break := 0
## The obstacle of the pending or current break (null when none)
var break_obstacle: Node2D = null
## Obstacles still in the world (freed once far behind the camera)
var obstacles: Array = []
## Creature album: what each obstacle wears and what the player has found (scripts/album.gd)
var album = AlbumScript.new()
## Long-term progress: map levels and lifetime counters (scripts/progress.gd)
var progress = ProgressScript.new()
## Test switch (--no-album): obstacles keep the older per-map list (tests/album_check.gd compares runs)
var album_off := false
var album_root: Control
var btn_album: Control
## Daily missions and rank (scripts/missions.gd) and their screen (scripts/missions_screen.gd)
var missions = MissionsScript.new()
var missions_root: Control
## First-time hints, each shown once ever (saved): the teaching line under an in-run callout, a
## screen's one line on its first open, and the gentle pulse of a menu button never opened yet
var guide_seen := {}
## True for the player's very first run ever (started from TAP TO START): its result leads to the menu
var first_run := false
## The skip the last TAP! cue of the new-player assist was shown for
var first_game_cue := -1
## Stone mastery (scripts/mastery.gd): the screen, and on the menu card the 5 pips, the bar to the
## next level and the MASTER badge
var mastery_root: Control
var stone_card: Control
var mastery_row: Control
var btn_missions: Control
## Notification marks on menu buttons (top right corner, same look): missions not finished today
## (a red dot with the count) and new creatures not looked at yet in the album (a red dot, or NEW)
var missions_mark: Control
var album_mark: Control
## "dot" or "new": how the album's mark looks
var album_mark_style := "dot"
## Tests only (--day=YYYY-MM-DD): the date the missions think it is
var day_override := ""
## The clock behind every daily reset: moving the phone's date never hands a day out twice
var day_guard = DayGuardScript.new()
## The real time from the internet for the guard (null in tests and demos); while its first answer
## is on the way, no new day begins (the game itself does not wait)
var net_time: Node
## Diamonds, the daily login and the x2 uses (scripts/diamonds.gd); counter next to the gold
var dia = Diamonds.new()
## Store rating + feedback (scripts/rate.gd) and the RATE US card the menu's RATE button opens
var rate = RateScript.new()
var rate_root: Control
## SHOP (scripts/shop_screen.gd) and its menu button (top left, mirroring the counters)
var shop_root: Control
var btn_shop: Control
var shop = ShopScript.new()
## Reminder notifications: what and when (scripts/reminders.gd), sent through scripts/notify.gd
var reminders = RemindersScript.new()
## When the game over interstitial may show (scripts/ad_rules.gd); saved
var ad_rules = AdRules.new()
## True while the game over card waits for its interstitial to close
var ad_busy := false
## The game over card on screen was a NEW BEST (no interstitial on leaving it)
var result_new_best := false
## Screen the SHOP goes back to ("menu", or "maps" when opened from a map's top-up)
var shop_return := "menu"
## Top-up window: UNLOCK without enough gold (scripts/topup_card.gd)
var topup_root: Control
var btn_rate: Control
var dia_icon: Control
var dia_label: Label
var shown_dia := 0
## CONTINUE? after a sink: once per run, 10 diamonds or an ad, a few seconds to choose
var revived := false
## A revive ad is on screen (or just closed): the sink waits, CONTINUE? is not offered again
var revive_ad_busy := false
## The game is in front (false while an ad or another app covers it)
var app_focused := true
var cont_active := false
var cont_left := 0.0
var cont_root: Control
var cont_ring: Control
var cont_num: Label
var cont_dia_btn: Control
var cont_ad_btn: Control
## X on CONTINUE?: skip the countdown and go straight to the game over card
var cont_close: Control
## The X takes taps only from this time on, so a tap left over from the run cannot skip the offer
var cont_close_at := 0.0
## x2 on the game over card (ad only): doubles the SCORE gold line once
var x2_btn: Control
## Where x2 sits on the card (being chosen): "pill" a wide gold button under the total (the card
## grows), "row" a big round gold button between HOME and RETRY, "total" the total itself on a
## gold pill with an x2 tag. Tests pick one with --x2-style=
var result_btn_row: HBoxContainer
const X2_PILL_GROW := 160.0
var result_score_gold := 0
var result_score_row: Control
var x2_busy := false
## Daily login window (7-day cycle), shown on the first menu visit of a day before the missions
var login_root: Control
var login_open := false
var login_tiles: Control
var login_collect: Control
var login_claimed := false
## X pressed on today's gift: it stays claimable and opens again the next time a run ends on the menu
var login_snoozed := false
var login_close: Control
var login_panel: Control
## The cycle day (0..6) the open window is about
var login_day_i := 0
## Tests only: creature ids the next breaks wear, in order (overrides the album pick)
var force_skins: Array = []
## Shuffle bags per break kind, so a map's obstacles take turns
var obstacle_bags := {"long": [], "quick": []}
## The second half of a LONG-normal-QUICK pattern: its kind (1 LONG, -1 QUICK) and the skip on which
## it is announced (0 = none)
var pattern_kind := 0
var pattern_due := 0
var pattern_armed := false
var gust_left := 0
var gust_dir := 0  # 1 = tailwind, -1 = headwind
var gust_vis := 0.0
## True while the hop in the air is a RUSH hop (mirrors rush.active)
var rushing := false
var rush: RefCounted = RushScript.new()
## Decides when rhythm events happen (waves, budget, spacing rules)
var director: RefCounted = DirectorScript.new()
## Skill profile bookkeeping for this run: breaks left in the current pattern, the pattern flag of the
## hop in the air, and judged hops left after a SPEED UP
var pattern_breaks := 0
var cur_pattern := false
var speed_up_hops := 0
## True when the hop in the air is a rhythm event hop or one is announced (set each landing)
var events_busy := false
## RUSH tag in the water under the stone (same look as the wind tag)
var rush_tag: Control
var rush_vis := 0.0

var hop_from := Vector2.ZERO
var hop_to_x := 0.0
var hop_time := 1.0
var hop_height := 100.0
var hop_t := 0.0
var hop_speed := BASE_SPEED
var in_contact := false
var contact_t := 0.0
var pending: Grade = Grade.NONE
## A too-early tap was forgiven on this hop: a second one dooms the stone
var early_spent := false
## True when the last graded tap came before touchdown (EARLY), false after it (LATE)
var tap_early := false
var fail_msg := ""

var trauma := 0.0
var hitstop_left := 0.0
var slowmo_left := 0.0
var slowmo_total := 1.0
var slowmo_scale := 0.4
var zoom_punch := 0.0
var flash_alpha := 0.0
var sink_vel := Vector2.ZERO
var sink_timer := 0.0
var result_ready_at := 0.0
## The game over card's count-up (score, gold lines, total, coins). A tap while it runs only
## fast-forwards it; once everything has landed (settled) the next tap closes the card.
var result_tween: Tween
var result_settled := false
var result_earned := 0
var result_gold_end := 0.0
var result_coins_flown := false
## Short guard after the card settles, so the tap that skipped the count does not also close it
const RESULT_CLOSE_GUARD := 0.22
## Taps are ignored this long after the game over card opens, so fast in-run taps (or taps on the
## CONTINUE? moment) cannot fast-forward the card or start a new run by accident
const RESULT_OPEN_GUARD := 1.0
## The CONTINUE? X ignores taps this long after the offer appears (taps left over from the run)
const CONT_CLOSE_GUARD := 0.4
var ui_time := 0.0

var world: Node2D
## Theme visuals, swapped in place with a crossfade when the background changes
var bg_layer: CanvasLayer
var sky: Control
var theme_layers: Array[Node2D] = []
var water: ColorRect
var theme_trash: Array[Node] = []
var theme_tween: Tween
var stone_tween: Tween
## Seconds a background change takes to fade in
const THEME_FADE := 0.35
var cam: Camera2D
## The map's own effects (art packs 15-22, scripts/biome_fx.gd); inactive on maps without a pack
var biome: Node2D
var biome_trail_t := 0.0
var stone: Node2D
var ghost: Node2D
var trail: Line2D
var cue: Node2D
var dot_tex: Texture2D
var blob_tex: Texture2D
var splash_tex: Texture2D
var ring_tex: Texture2D
var sparkle_tex: Texture2D
var thin_ring_tex: Texture2D
var puff_tex: Texture2D
var sfx_players: Array[AudioStreamPlayer] = []

var hud_root: Control
var flash_rect: ColorRect
var score_label: Label
var mult_badge: PanelContainer
var mult_badge_img: TextureRect
var burst: TextureRect
var heavy_icon: TextureRect
var mult_style: StyleBoxFlat
var mult_label: Label
var mult_bar: Control
var mult_fill: ColorRect
## One small line under the multiplier: BEST n, then n TO GO when the record is close
var best_label: Label
var danger_rect: ColorRect
var danger_mat: ShaderMaterial
var danger_level := 0.0
## FLY gauge: a tag with wings and one dot per PERFECT (scripts/wind_tag.gd), fixed in the sky band
var fly_meter: Control
## Where the in-run cues sit (see _place_cues); --layout=A/B/C picks a variant for screenshots
var cue_layout := "D"
var energy_shown := false
## True after one slip while the flight meter shows: the next slip empties it, a PERFECT saves it
var energy_risk := false
## True once this FLY bar has used its one forgiven slip (a second slip in the same bar empties it,
## even after a PERFECT took it out of risk). Cleared when the bar empties or launches.
var energy_saved := false
var wind: Control
## Wind gust tag in the water under the stone (scripts/wind_tag.gd)
var gust_root: Control
var wings: Sprite2D
var flight_trail: Sprite2D
var pause_btn: Control
var ready_root: Control
var title_root: Control
var menu_root: Control
var menu_dock: Control
var btn_settings: Control
var settings_root: Control
var settings_panel: Control
var settings_close: Control
## The menu's 1080x1700 content box and each child's design offsets (see _layout_menu)
var menu_box: Control
var menu_base := {}
var hint_root: Control
var howto_root: Control
var logo: TextureRect
var menu_logo: TextureRect
var tap_label: Label
var hint_label: Label
var btn_play: Control
var btn_music: Control
## SETTINGS: the REMINDERS switch (notifications)
var btn_notify: Control
var btn_sound: Control
var btn_help: Control
## SETTINGS bottom row: PRIVACY (the policy page) and AD CHOICES (Google's consent form again,
## shown only where the law requires it: EEA/UK)
var btn_privacy: Control
var btn_ad_choices: Control
## SETTINGS footer: the version, and LICENSES (the open source notices window, scripts/licenses.gd)
var btn_licenses: Control
var licenses_root: Control
var licenses_panel: Control
var licenses_close: Control
var licenses_scroll: ScrollContainer
## SETTINGS > LANGUAGE: the button (shows the language in its own name) and the list window
var btn_lang: Control
var lang_root: Control
var lang_panel: Control
var lang_close: Control
var lang_scroll: ScrollContainer
var _lang_press := Vector2.INF
## The privacy policy (GitHub Pages repo numann44/numann44.github.io; source copy legal/privacy-policy.html)
const PRIVACY_URL := "https://numann44.github.io/privacy.html"
var stone_prev: Control
var stone_next: Control
var speed_level := 1
var theme_label: Label
var theme_caption: Label
var menu_best: Label
var stone_img: TextureRect
var stone_name: Label
## Opens the WORLDS screen (the map name next to it opens it too)
var btn_maps: Control
# Map cards screen
var maps_root: Control
var maps_title: Label
var maps_box: Control
var maps_strip: Control
var map_cards: Array[Control] = []
var map_dots: Array[Control] = []
var map_back: Control
var map_prev: Control
var map_next: Control
var map_play: Control
var map_buy: Control
var map_buy_price: Label
var map_scroll := 0.0
var map_drag := 0.0
var map_dragging := false
var map_touch_down := false
var map_scroll_tween: Tween
var map_lock_tween: Tween
var result_root: Control
var result_panel: Control
## Game over card size and its fixed slots (card pixels from the top: x = top, y = bottom).
## The card art is a nine-patch, so the extra height over the art's 1100 px stretches cleanly.
const RESULT_W := 810.0
const RESULT_H := 1240.0
const RESULT_CAP_Y := Vector2(92, 146)
const RESULT_SCORE_Y := Vector2(146, 356)
const RESULT_LINES_Y := Vector2(372, 732)
const RESULT_LINES_W := 620.0
const RESULT_LINE_H := 74.0
const RESULT_TOTAL_Y := Vector2(738, 840)
const RESULT_BUTTONS_Y := Vector2(846, 1050)
var result_ribbon: Control
var result_score: Label
var result_lines: VBoxContainer
var result_total: Control
var result_total_label: Label
var result_coin: Control
var gold_root: Control
var gold_label: Label
var gold_coin: Control
var gold_tween: Tween
var card_lock: Control
var btn_buy: Control
var buy_price: Label
## In-run callouts. Grades (PERFECT / EARLY / LATE and their points) pop above the stone,
## events (wind, rhythm breaks, RUSH, HEAVY...) show as one colored chip in the water under the
## landing spot. Only one of each shows at a time: a new one replaces the old, unless the old
## one is more important and still fresh.
var grade_node: Control
var event_chip: Control
var event_prio := -1
var event_born := 0.0
var btn_home: Control
var btn_retry: Control
var pause_root: Control
var btn_resume: Control
var btn_pause_home: Control


func _ready() -> void:
	randomize()
	music = MusicScript.new()
	add_child(music)
	var themes := Themes.all()
	var things := Throwables.all()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--theme="):
			theme_index = int(a.get_slice("=", 1)) - 1
		elif a.begins_with("--event-look="):
			event_look = int(a.get_slice("=", 1))
		elif a.begins_with("--throwable="):
			throwable_index = int(a.get_slice("=", 1)) - 1
		elif a.begins_with("--screen="):
			screen = a.get_slice("=", 1)
		elif a.begins_with("--day="):
			day_override = a.get_slice("=", 1)
		elif a.begins_with("--currency="):
			Store.currency = a.get_slice("=", 1)
	autoplay_early = "--autoplay-early" in args
	autoplay_late = "--autoplay-late" in args
	autoplay = "--autoplay" in args or autoplay_early or autoplay_late
	rhythm_test = "--rhythm-test" in args
	for a in args:
		if a.begins_with("--layout="):
			cue_layout = a.get_slice("=", 1)
		elif a.begins_with("--water="):
			water_screen = float(a.get_slice("=", 1))
		elif a.begins_with("--fly="):
			fly_above = float(a.get_slice("=", 1))
	demo = "--demo" in args
	album_off = "--no-album" in args
	if demo:
		rhythm_test = true
	theme_index = posmod(theme_index, themes.size())
	throwable_index = posmod(throwable_index, things.size())
	theme_cfg = themes[theme_index]
	thr = things[throwable_index]
	_start_net_time()
	_load_save()
	# The language (phone's, or the player's pick) and its fonts, before any text is built
	Loc.setup()
	# TAP TO START is only for a brand-new player: every later launch opens on the menu
	if screen == "title" and first_game_done and not _has_arg("--screen="):
		screen = "menu"
	theme_cfg = themes[theme_index]
	map_selected = theme_index
	_apply_map_records()
	for a in args:
		# Screenshots and tests: start with this much gold (never saved by test runs)
		if a.begins_with("--gold="):
			gold = int(a.get_slice("=", 1))
			shown_gold = gold
	adaptive_on = not (autoplay or demo) or "--adaptive-test" in args
	teach_test = "--teach-test" in args
	adaptive_debug = "--adaptive-debug" in args and OS.is_debug_build()
	adaptive_rng.randomize()
	_apply_audio()
	if autoplay:
		screen = "play"
	# New-player assist: only in the very first game after install
	assist = not first_game_done and not autoplay and not demo
	if demo and demo_step < _demo_plan().size():
		demo_wait = float(_demo_plan()[demo_step][0])
	_load_textures()
	_build_background()
	_build_world()
	_build_hud()
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		add_child(p)
		sfx_players.append(p)
	_reset()
	_warm_shaders()
	if autoplay:
		get_tree().create_timer(0.6).timeout.connect(_throw)
	if "--howto" in args:
		howto_root.visible = true
	_prefetch_neighbors()
	_start_services()
	# Back from a language change: the menu with SETTINGS open, as the player left it
	if Loc.reopen_settings:
		Loc.reopen_settings = false
		if screen == "menu":
			settings_root.visible = true


# ================================================================= setup

## Compiles every shader a run uses in the first frame, behind the boot splash (scripts/warmup.gd)
func _warm_shaders() -> void:
	if _has_arg("--no-warmup"):
		return
	var haze := ShaderMaterial.new()
	haze.shader = BiomeFxScript.haze_shader()
	var anim := CanvasItemMaterial.new()
	anim.particles_animation = true
	anim.particles_anim_h_frames = 4
	anim.particles_anim_v_frames = 1
	anim.particles_anim_loop = false
	var jobs: Array = [[null, "poly,inst,prim"], [anim, "rect,inst"], [haze, "rect"], [stone.material, "rect"],
		[danger_mat, "rect"]]
	if event_fx.get("_edges_mat") != null:
		jobs.append([event_fx.get("_edges_mat"), "rect"])
	var tex: Texture2D = sparkle_tex if sparkle_tex else dot_tex
	# The in-run words and numbers at their sizes (letters are drawn into the font's cache on first use)
	var words := [[170, "0123456789"], [48, "+0123456789"], [100, "LIFTOFF!"]]
	for w in ["PERFECT!", "NICE LANDING!", "EARLY", "LATE"]:
		words.append([76, w])
	for w in ["GOAL!", "HEAVY!", "LAST CHANCE!", "LONG!", "NEW BEST!", "RUSH CLEAR!", "SAVED!", "SPEED UP!", "TAP!", "FLY"]:
		words.append([60, w])
	var labels := []
	for w in words:
		var l := _label(int(w[0]), Color.WHITE)
		l.text = String(w[1])
		labels.append(l)
	add_child(Warmup.make(jobs, tex, labels))


func _load_textures() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.55, Color(1, 1, 1, 0.9))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	dot_tex = t
	splash_tex = Art.tex("fx_splash")
	ring_tex = Art.tex("fx_ripple_ring")
	sparkle_tex = Art.tex("fx_sparkle")
	thin_ring_tex = Art.tex("fx_ripple_thin")
	puff_tex = Art.tex("fx_dust_puff")


func _tid(layer: String) -> String:
	return "bg_%s_%s" % [theme_cfg["id"], layer]


func _build_background() -> void:
	bg_layer = CanvasLayer.new()
	bg_layer.layer = -10
	add_child(bg_layer)
	sky = _make_sky()
	bg_layer.add_child(sky)


func _make_sky() -> Control:
	# The sky is one still picture pinned to the screen (sun, moon and clouds painted in); only the
	# scenery in front of it scrolls
	var sky_tex := Art.tex(_tid("sky"))
	var bprof := Biomes.profile(theme_cfg["id"])
	if bprof.has("sky_gradient") and not bool(bprof.get("use_sky", true)):
		# The pack's sky art is switched off: a plain gradient in the map's colors stands in
		var g := Gradient.new()
		g.set_color(0, bprof["sky_gradient"][0])
		g.set_color(1, bprof["sky_gradient"][1])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		gt.width = 8
		gt.height = 256
		sky_tex = gt
	var c: Control
	if sky_tex:
		var rect := TextureRect.new()
		rect.texture = sky_tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		c = rect
	else:
		var cr := ColorRect.new()
		cr.color = Color(theme_cfg["liquid"]).lightened(0.4)
		c = cr
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Makes a horizontally repeating art layer whose bottom edge sits on the water line
## (null when the theme has no art for it). When the map has landmark art for the layer, the
## neutral base strip tiles instead and the landmarks pass by on their own (see landmarks.gd):
## the returned layer then carries them as meta "marks", to be added right above it.
func _make_layer(layer: String, scroll: float) -> Parallax2D:
	var marks := LandmarksScript.textures(String(theme_cfg["id"]), layer)
	var tex: Texture2D = null
	if not marks.is_empty():
		tex = Art.tex(_tid(layer + "_base"))
	if tex == null:
		marks.clear()
		tex = Art.tex(_tid(layer))
	if tex == null:
		return null
	var s := VIEW_W / float(tex.get_width())
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = false
	spr.scale = Vector2(s, s)
	spr.position = Vector2(0, WATER_Y + 2.0 - tex.get_height() * s)
	var p := Parallax2D.new()
	p.scroll_scale = Vector2(scroll, 1.0)
	p.repeat_size = Vector2(VIEW_W, 0.0)
	p.repeat_times = 4
	p.add_child(spr)
	if not marks.is_empty():
		var m := LandmarksScript.new()
		# Own seed, so the landmarks never shift the run's random sequence (events, creatures)
		m.setup(layer, scroll, marks, VIEW_W / 1080.0, WATER_Y + 2.0, Time.get_ticks_usec() + hash(layer))
		p.set_meta("marks", m)
		# Some landmarks rise from behind the strip (space: planets behind the hills)
		p.set_meta("marks_behind", layer in Biomes.profile(theme_cfg["id"]).get("marks_behind", []))
	return p


## Adds a scenery layer to the world, with its landmarks (if any) right above it
func _add_layer(p: Parallax2D, at := -1) -> void:
	world.add_child(p)
	if at >= 0:
		world.move_child(p, at)
	if p.has_meta("marks"):
		var m: Node = p.get_meta("marks")
		world.add_child(m)
		world.move_child(m, p.get_index() + (0 if p.get_meta("marks_behind", false) else 1))


## The node drawn last for a scenery layer: its landmarks, or the layer itself
func _layer_top(p: Node) -> Node:
	return p.get_meta("marks") if p.has_meta("marks") and not p.get_meta("marks_behind", false) else p


const LAYERS := [["far", 0.2], ["mid", 0.45]]


func _make_water() -> ColorRect:
	var w := ColorRect.new()
	w.position = Vector2(-3000, WATER_Y - 6.0)
	w.size = Vector2(200000, 1400)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A new material on the same shader: only uniforms change, nothing is recompiled
	var wm := ShaderMaterial.new()
	wm.shader = WaterShader
	wm.set_shader_parameter("rect_size", w.size)
	wm.set_shader_parameter("base_color", theme_cfg["liquid"])
	wm.set_shader_parameter("foam_color", theme_cfg["foam"])
	wm.set_shader_parameter("glow_color", theme_cfg["glow_color"])
	wm.set_shader_parameter("glow", theme_cfg["glow"])
	wm.set_shader_parameter("wave_amp", theme_cfg["wave"])
	var liquid_tex := Art.tex(_tid("liquid"))
	if liquid_tex:
		var s := VIEW_W / float(liquid_tex.get_width())
		wm.set_shader_parameter("liquid_tex", liquid_tex)
		wm.set_shader_parameter("use_tex", true)
		wm.set_shader_parameter("tex_world_size", Vector2(VIEW_W, liquid_tex.get_height() * s))
		# The 1080x700 liquid pictures end in a flat faded strip: on tall screens the shader mirrors the
		# picture back before it. Tall pictures (art pack 23, 1080x1100) reach the bottom of every phone.
		wm.set_shader_parameter("tex_clean_end", 1.0 if liquid_tex.get_height() >= 1000 else 0.88)
	if biome and biome.active:
		biome.apply_water(wm)
		if biome.tex.get("surface"):
			# Room above the line for the surface strip's bumps (crust edges, ice rims...)
			w.position.y -= 20.0
			wm.set_shader_parameter("surface_offset", 26.0)
	w.material = wm
	return w


## The map's effects node, built before its water (the water reads the liquid's settings from it)
func _make_biome() -> Node2D:
	var b := BiomeFxScript.new()
	b.setup(String(theme_cfg["id"]), theme_layers, cam)
	b.apply_layers()
	return b


## The flight trail and the stone's material follow the map
func _apply_biome_look() -> void:
	if flight_trail:
		var ft: Texture2D = biome.t("fly") if biome else null
		flight_trail.texture = ft if ft else Art.tex("fx_flight_trail")
		var a := flight_trail.modulate.a
		flight_trail.modulate = Color(Color.WHITE if ft else GOLD, a)
		flight_trail.scale = Vector2(0.5, 0.5) if ft else Vector2(0.6, 0.6)
		flight_trail.offset = Vector2(-flight_trail.texture.get_width() / 2.0, 0)
	_apply_biome_stone()


func _apply_biome_stone() -> void:
	if stone == null or biome == null:
		return
	var react: Dictionary = {}
	if biome.active:
		react = biome.prof["react"].get(Biomes.material_of(stone.id), {})
	stone.set_biome(react, biome.t("coat"), float(biome.prof.get("sink_slow", 1.0)) if biome.active else 1.0)
	stone.liquid_swap = {"drops": biome.t("drops"), "bubbles": biome.t("sink_bits")} if biome.active else {}
	# Pack 31: the map's liquid on the throwable's lower edge while it skips, and taking it over as it sinks
	var wid: String = biome.theme_id if biome.active else ""
	stone.set_wet(Biomes.wet(wid), Biomes.wet_art(wid))


func _build_world() -> void:
	world = Node2D.new()
	add_child(world)
	for l in LAYERS:
		var p := _make_layer(l[0], l[1])
		if p:
			_add_layer(p)
			theme_layers.append(p)

	biome = _make_biome()
	water = _make_water()
	world.add_child(water)
	world.add_child(biome)

	cue = CueScript.new()
	cue.ring_tex = ring_tex
	cue.perfect_window = PERFECT_WINDOW
	cue.tint = theme_cfg["foam"]
	world.add_child(cue)

	trail = Line2D.new()
	trail.width = 12.0
	var wc := Curve.new()
	wc.add_point(Vector2(0, 0))
	wc.add_point(Vector2(1, 1))
	trail.width_curve = wc
	var tg := Gradient.new()
	tg.set_color(0, Color(1, 1, 1, 0))
	tg.set_color(1, Color(1, 1, 1, 0.55))
	trail.gradient = tg
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	world.add_child(trail)

	var trail_tex := Art.tex("fx_flight_trail")
	if trail_tex:
		flight_trail = Sprite2D.new()
		flight_trail.texture = trail_tex
		flight_trail.offset = Vector2(-trail_tex.get_width() / 2.0, 0)
		flight_trail.modulate = Color(GOLD, 0.0)
		flight_trail.scale = Vector2(0.6, 0.6)
		world.add_child(flight_trail)
	var wings_tex := Art.tex("ui_flight_wings")
	if wings_tex:
		wings = Sprite2D.new()
		wings.texture = wings_tex
		wings.visible = false
		world.add_child(wings)

	# Ghost of the best, drawn under the real stone; it looks like the best run's throwable
	ghost = GhostScript.new()
	world.add_child(ghost)
	_refresh_ghost()

	stone = StoneScript.new()
	stone.dot_tex = dot_tex
	stone.sparkle_tex = sparkle_tex
	stone.fx_parent = world
	_setup_look(stone, thr)
	rush_trail = RushTrailScript.new()
	rush_trail.stone = stone
	world.add_child(rush_trail)
	world.add_child(stone)
	_load_thr_feel()

	cam = Camera2D.new()
	cam.zoom = Vector2(BASE_ZOOM, BASE_ZOOM)
	world.add_child(cam)
	cam.make_current()
	biome.cam = cam
	_apply_biome_look()


# ----------------------------------------------------------------- HUD helpers

## How far the top row of the WORLDS, album, missions and mastery screens (back button, title, gold) sits below the
## screen's top edge, on top of their old spot (user, 2026-12-09: it was almost at the edge). Phones
## with a camera cutout get the cutout's height on top, so nothing hides under it.
const TOP_PAD := 130.0


## Tests only (tests/screen_fit.gd): pretend this phone has a camera cutout at the top (x) and a
## gesture bar at the bottom (y) this tall, in screen units. Negative = ask the phone.
static var debug_safe := Vector2(-1.0, -1.0)


## The camera cutout / status bar inset at the top of this phone, in screen units
func top_inset() -> float:
	if debug_safe.x >= 0.0:
		return debug_safe.x
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return 0.0
	var safe := DisplayServer.get_display_safe_area()
	return minf(maxf(float(safe.position.y), 0.0) * get_viewport().get_visible_rect().size.y / float(win.y), 160.0)


## TOP_PAD plus the camera cutout / status bar inset of this phone, in screen units
func top_pad() -> float:
	return TOP_PAD + top_inset()


## The gesture bar / rounded corner inset at the bottom of this phone, in screen units
func bottom_pad() -> float:
	if debug_safe.y >= 0.0:
		return debug_safe.y
	var win := DisplayServer.window_get_size()
	if win.y <= 0:
		return 0.0
	var safe := DisplayServer.get_display_safe_area()
	var gap := float(win.y) - float(safe.position.y + safe.size.y)
	if safe.size.y <= 0 or gap <= 0.0:
		return 0.0
	return minf(gap * get_viewport().get_visible_rect().size.y / float(win.y), 120.0)


func _anchor(c: Control, anchors: Vector4, offsets: Vector4) -> void:
	c.anchor_left = anchors.x
	c.anchor_top = anchors.y
	c.anchor_right = anchors.z
	c.anchor_bottom = anchors.w
	c.offset_left = offsets.x
	c.offset_top = offsets.y
	c.offset_right = offsets.z
	c.offset_bottom = offsets.w


func _first_tex(names: Array) -> Texture2D:
	for n in names:
		var t := Art.tex(n)
		if t:
			return t
	return null


## Two one-line labels written one over the other (a button's word over its price): in a script
## that reaches higher or lower than English letters, both get a little smaller until their letters
## no longer touch. English is never changed.
func unstack(upper: Label, lower: Label, gap := 2.0) -> void:
	if Loc.lang == "en":
		return
	var font: Font = load(Loc.GAME_FONT)
	var a := upper.get_theme_font_size("font_size")
	var b := lower.get_theme_font_size("font_size")
	var a0 := a
	for i in 8:
		var ua := Loc.ink_span(tr(upper.text), a)
		var lb := Loc.ink_span(tr(lower.text), b)
		var base_u := upper.position.y + (upper.size.y - font.get_height(a)) / 2.0 + font.get_ascent(a)
		var base_l := lower.position.y + (lower.size.y - font.get_height(b)) / 2.0 + font.get_ascent(b)
		var ou := float(upper.get_theme_constant("outline_size")) / 2.0
		var ol := float(lower.get_theme_constant("outline_size")) / 2.0
		if base_u + ua.y + ou + gap <= base_l + lb.x - ol or a <= int(a0 * 0.8):
			break
		a -= 2
		b -= 2
	upper.add_theme_font_size_override("font_size", a)
	lower.add_theme_font_size_override("font_size", b)
	upper.set("no_height_fit", true)
	lower.set("no_height_fit", true)


func _label(font_size: int, color: Color, outline := true, outline_color := TEXT_DARK) -> Label:
	var l := FitLabel.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", outline_color)
		l.add_theme_constant_override("outline_size", maxi(8, font_size / 6))
	return l


## How far a locked throwable's picture and name sit lower on the menu card (no mastery strip)
const CARD_LOCKED_DY := 34.0

var _drawn_cache := {}


## A picture cropped to what is drawn on it. The throwable art has different empty margins, so
## pictures placed by their canvas sit at different heights and sizes; cropped, they line up by
## what the eye sees. Cached per picture.
func drawn_tex(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var key := tex.resource_path if tex.resource_path != "" else str(tex.get_rid())
	if _drawn_cache.has(key):
		return _drawn_cache[key]
	var out: Texture2D = tex
	# The drawn part from the table made ahead (tools/gen_art_rects.gd); reading the picture back
	# from the GPU stalled the menu on phones when a throwable card was shown
	var used := Rect2i()
	var full := Vector2i(tex.get_width(), tex.get_height())
	var pic := tex.resource_path.get_file().get_basename()
	if ArtRects.RECT.has(pic) and Vector2i(ArtRects.RECT[pic][4], ArtRects.RECT[pic][5]) == full:
		var r: Array = ArtRects.RECT[pic]
		used = Rect2i(r[0], r[1], r[2], r[3])
	else:
		var img := tex.get_image()
		if img:
			if img.is_compressed():
				img.decompress()
			used = img.get_used_rect()
	if used.size.x > 0 and used.size.y > 0:
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(used.grow(2)).intersection(Rect2(Vector2.ZERO, Vector2(full)))
		out = at
	_drawn_cache[key] = out
	return out


func _image(tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A tappable image button (taps are hit-tested in _unhandled_input).
func _button(art_id: String, fallback_text: String, size_px: float) -> Control:
	var tex := Art.tex(art_id)
	var c: Control
	if tex:
		c = _image(tex)
	else:
		var p := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#4fb3a9")
		sb.set_corner_radius_all(30)
		p.add_theme_stylebox_override("panel", sb)
		var l := _label(40, Color.WHITE)
		l.text = fallback_text
		p.add_child(l)
		c = p
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(size_px, size_px)
	c.pivot_offset = Vector2(size_px, size_px) / 2.0
	return c


## A square menu button from art (audio pack 14: ui_button_music_on/off, ui_button_sound_on/off,
## ui_button_help). Until the art arrives a plain teal button with a drawn icon stands in;
## its "on" meta picks the crossed-out look for music/sound.
func _icon_button(art_id: String, icon: String, on: bool) -> Control:
	var tex := Art.tex(art_id)
	var c: Control
	if tex:
		c = _image(tex)
	else:
		c = Control.new()
		c.set_meta("on", on)
		c.draw.connect(func() -> void: _draw_icon_placeholder(c, icon, bool(c.get_meta("on"))))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(150, 150)
	c.pivot_offset = Vector2(75, 75)
	return c


func _draw_icon_placeholder(c: Control, icon: String, on: bool) -> void:
	var s := c.size
	var w := maxf(4.0, s.x * 0.045)
	var body := Color("#5bb8b0") if on else Color("#8fa3a1")
	var rect := Rect2(s * 0.04, s * 0.92)
	var sb := StyleBoxFlat.new()
	sb.bg_color = body
	sb.set_corner_radius_all(int(s.x * 0.24))
	sb.border_color = TEXT_DARK
	sb.set_border_width_all(int(w))
	sb.border_width_bottom = int(w * 2.2)
	c.draw_style_box(sb, rect)
	var ink := Color("#f7e4c3")
	var o := s / 2.0
	var u := s.x / 150.0
	match icon:
		"sound":
			var cone := PackedVector2Array([o + Vector2(-34, -12) * u, o + Vector2(-18, -12) * u,
				o + Vector2(2, -30) * u, o + Vector2(2, 30) * u, o + Vector2(-18, 12) * u, o + Vector2(-34, 12) * u])
			c.draw_colored_polygon(cone, ink)
			c.draw_polyline(cone + PackedVector2Array([cone[0]]), TEXT_DARK, w * 0.8, true)
			if on:
				c.draw_arc(o + Vector2(6, 0) * u, 18 * u, -0.9, 0.9, 12, ink, w * 1.1, true)
				c.draw_arc(o + Vector2(6, 0) * u, 32 * u, -0.9, 0.9, 16, ink, w * 1.1, true)
		"notify":
			# A bell, crossed out when off (placeholder until ui_button_notify_on/off arrive)
			var bell := PackedVector2Array()
			for k in 13:
				var a := PI + PI * k / 12.0
				bell.append(o + Vector2(cos(a) * 24, -6 + sin(a) * 28) * u)
			bell.append_array(PackedVector2Array([o + Vector2(24, 20) * u, o + Vector2(34, 28) * u,
				o + Vector2(-34, 28) * u, o + Vector2(-24, 20) * u]))
			c.draw_colored_polygon(bell, ink)
			c.draw_polyline(bell + PackedVector2Array([bell[0]]), TEXT_DARK, w * 0.8, true)
			c.draw_circle(o + Vector2(0, 36) * u, 8 * u, ink)
			if not on:
				c.draw_line(o + Vector2(-38, -38) * u, o + Vector2(38, 38) * u, TEXT_DARK, w * 1.4, true)
		"music":
			var stem_x := [-14.0, 22.0]
			c.draw_line(o + Vector2(stem_x[0], 20) * u, o + Vector2(stem_x[0], -28) * u, ink, w * 1.2)
			c.draw_line(o + Vector2(stem_x[1], 12) * u, o + Vector2(stem_x[1], -36) * u, ink, w * 1.2)
			c.draw_line(o + Vector2(stem_x[0], -28) * u, o + Vector2(stem_x[1], -36) * u, ink, w * 2.4)
			c.draw_circle(o + Vector2(stem_x[0] - 10, 22) * u, 13 * u, ink)
			c.draw_circle(o + Vector2(stem_x[1] - 10, 14) * u, 13 * u, ink)
		"map":
			# A folded paper map with a little route and a dot
			var m := PackedVector2Array([o + Vector2(-38, -26) * u, o + Vector2(-13, -34) * u, o + Vector2(13, -26) * u,
				o + Vector2(38, -34) * u, o + Vector2(38, 26) * u, o + Vector2(13, 34) * u, o + Vector2(-13, 26) * u, o + Vector2(-38, 34) * u])
			c.draw_colored_polygon(m, ink)
			c.draw_polyline(m + PackedVector2Array([m[0]]), TEXT_DARK, w * 0.8, true)
			c.draw_line(o + Vector2(-13, -34) * u, o + Vector2(-13, 26) * u, TEXT_DARK, w * 0.6, true)
			c.draw_line(o + Vector2(13, -26) * u, o + Vector2(13, 34) * u, TEXT_DARK, w * 0.6, true)
			c.draw_circle(o + Vector2(22, -8) * u, 7 * u, Color("#e76f51"))
		"album":
			# Two collectible cards fanned out (placeholder until ui_button_album arrives)
			for k in [[-0.22, Vector2(-8, 2), Color("#cfe6c4")], [0.16, Vector2(8, -2), ink]]:
				var r := Rect2(Vector2(-20, -28) * u, Vector2(40, 56) * u)
				c.draw_set_transform(o + (k[1] as Vector2) * u, float(k[0]))
				var csb := StyleBoxFlat.new()
				csb.bg_color = k[2]
				csb.set_corner_radius_all(int(7 * u))
				csb.border_color = TEXT_DARK
				csb.set_border_width_all(int(w * 0.8))
				c.draw_style_box(csb, r)
			c.draw_circle(Vector2(0, -4) * u, 9 * u, Color("#6fb7e0"))
			c.draw_set_transform(Vector2.ZERO)
		"missions":
			# A little checklist (placeholder until ui_button_missions arrives)
			var r := Rect2(o + Vector2(-30, -38) * u, Vector2(60, 76) * u)
			var psb := StyleBoxFlat.new()
			psb.bg_color = ink
			psb.set_corner_radius_all(int(8 * u))
			psb.border_color = TEXT_DARK
			psb.set_border_width_all(int(w * 0.8))
			c.draw_style_box(psb, r)
			for k in 3:
				var y := (-20 + k * 20) * u
				c.draw_line(o + Vector2(-18 * u, y), o + Vector2(-12 * u, y + 6 * u), Color("#57cc99"), w * 0.9, true)
				c.draw_line(o + Vector2(-12 * u, y + 6 * u), o + Vector2(-4 * u, y - 6 * u), Color("#57cc99"), w * 0.9, true)
				c.draw_line(o + Vector2(2 * u, y), o + Vector2(20 * u, y), TEXT_DARK, w * 0.7, true)
		"rate":
			# A cream star (placeholder until ui_button_rate arrives)
			var star := PackedVector2Array()
			for k in 10:
				var ang := -PI / 2.0 + k * PI / 5.0
				star.append(o + Vector2(0, 3) * u + Vector2(cos(ang), sin(ang)) * (44.0 if k % 2 == 0 else 19.0) * u)
			c.draw_colored_polygon(star, ink)
			c.draw_polyline(star + PackedVector2Array([star[0]]), TEXT_DARK, w * 0.8, true)
		"mail":
			# A closed envelope (placeholder until ui_button_mail arrives)
			var r := Rect2(o + Vector2(-38, -26) * u, Vector2(76, 52) * u)
			c.draw_rect(r, ink)
			c.draw_rect(r, TEXT_DARK, false, w * 0.8)
			c.draw_polyline(PackedVector2Array([r.position, o + Vector2(0, 4) * u, r.position + Vector2(76, 0) * u]), TEXT_DARK, w * 0.8, true)
		"shop":
			# A little shop front with a striped awning (placeholder until ui_button_shop arrives)
			c.draw_rect(Rect2(o + Vector2(-32, -6) * u, Vector2(64, 42) * u), ink)
			c.draw_rect(Rect2(o + Vector2(-32, -6) * u, Vector2(64, 42) * u), TEXT_DARK, false, w * 0.8)
			for k in 4:
				var x := -40 + k * 20
				c.draw_rect(Rect2(o + Vector2(x, -36) * u, Vector2(20, 26) * u), Color("#e76f51") if k % 2 == 0 else ink)
			c.draw_rect(Rect2(o + Vector2(-40, -36) * u, Vector2(80, 26) * u), TEXT_DARK, false, w * 0.8)
			c.draw_rect(Rect2(o + Vector2(-10, 12) * u, Vector2(20, 24) * u), Color("#5bb8b0"))
		"settings":
			# A gear (placeholder until the style kit's ui_button_settings arrives)
			for k in 8:
				var a := TAU * k / 8.0
				var d := Vector2(cos(a), sin(a))
				var t := Vector2(-d.y, d.x)
				var pts := PackedVector2Array([o + (d * 26 - t * 9) * u, o + (d * 42 - t * 7) * u,
					o + (d * 42 + t * 7) * u, o + (d * 26 + t * 9) * u])
				c.draw_colored_polygon(pts, ink)
			c.draw_circle(o, 30 * u, ink)
			c.draw_arc(o, 30 * u, 0, TAU, 32, TEXT_DARK, w * 0.6, true)
			c.draw_circle(o, 12 * u, body)
			c.draw_arc(o, 12 * u, 0, TAU, 24, TEXT_DARK, w * 0.6, true)
		"help":
			var l := _label(int(70 * u), ink)
			l.text = "?"
			l.size = s
			if c.get_child_count() == 0:
				c.add_child(l)
			return
	if not on:
		c.draw_line(o + Vector2(-38, -38) * u, o + Vector2(38, 38) * u, TEXT_DARK, w * 2.6, true)
		c.draw_line(o + Vector2(-38, -38) * u, o + Vector2(38, 38) * u, Color("#e76f51"), w * 1.3, true)


## The gold coin (art pack 12: ui_coin). Until the art arrives a plain placeholder coin is drawn.
func _coin_icon(size_px: float) -> Control:
	var tex := Art.tex("ui_coin")
	var c: Control
	if tex:
		c = _image(tex)
	else:
		c = Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(func() -> void:
			var r := c.size.x * 0.42
			var o := c.size / 2.0
			c.draw_circle(o + Vector2(0, r * 0.12), r, Color("#e0a030"))
			c.draw_circle(o, r, GOLD)
			c.draw_circle(o, r * 0.68, Color("#f5bd4a"))
			c.draw_arc(o, r, 0.0, TAU, 40, TEXT_DARK, maxf(2.0, r * 0.14), true)
			c.draw_arc(o + Vector2(0, r * 0.12), r, 0.2, PI - 0.2, 20, TEXT_DARK, maxf(2.0, r * 0.14), true)
			c.draw_arc(o, r * 0.55, PI * 1.1, PI * 1.45, 8, Color("#fff3c4"), maxf(2.0, r * 0.12), true))
	c.custom_minimum_size = Vector2(size_px, size_px)
	c.size = Vector2(size_px, size_px)
	c.pivot_offset = Vector2(size_px, size_px) / 2.0
	return c


## The diamond (art: ui_diamond, same family as the coin). Until the art arrives a plain
## placeholder gem is drawn.
func _diamond_icon(size_px: float) -> Control:
	var tex := Art.tex("ui_diamond")
	var c: Control
	if tex:
		c = _image(tex)
	else:
		c = Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(func() -> void:
			var w := c.size.x
			var o := c.size / 2.0
			var top := PackedVector2Array([o + Vector2(-0.42, -0.12) * w, o + Vector2(-0.22, -0.34) * w,
				o + Vector2(0.22, -0.34) * w, o + Vector2(0.42, -0.12) * w])
			var gem := PackedVector2Array([o + Vector2(-0.42, -0.12) * w, o + Vector2(-0.22, -0.34) * w,
				o + Vector2(0.22, -0.34) * w, o + Vector2(0.42, -0.12) * w, o + Vector2(0.0, 0.40) * w])
			c.draw_colored_polygon(gem, DIA_COLOR)
			c.draw_colored_polygon(top, Color("#d4f6ff"))
			gem.append(gem[0])
			c.draw_polyline(gem, TEXT_DARK, maxf(2.0, w * 0.06), true))
	c.custom_minimum_size = Vector2(size_px, size_px)
	c.size = Vector2(size_px, size_px)
	c.pivot_offset = Vector2(size_px, size_px) / 2.0
	return c


## Diamonds fly from `from` to the counter, which then counts up and pops.
func _fly_diamonds(n: int, from: Vector2) -> void:
	var to := dia_icon.get_global_rect().get_center()
	var k := clampi(n, 2, 6)
	for i in k:
		var d := _diamond_icon(64)
		d.top_level = true
		hud_root.add_child(d)
		d.global_position = from - d.size / 2.0
		var mid := from.lerp(to, 0.5) + Vector2(fx_rng.randf_range(-140.0, 140.0), fx_rng.randf_range(-70.0, 70.0))
		var tw := create_tween()
		tw.tween_interval(i * 0.06)
		tw.tween_method(func(t: float) -> void:
			d.global_position = from.lerp(mid, t).lerp(mid.lerp(to, t), t) - d.size / 2.0
			d.scale = Vector2.ONE * lerpf(1.0, 0.7, t), 0.0, 1.0, 0.5).set_ease(Tween.EASE_IN)
		tw.tween_callback(d.queue_free)
	get_tree().create_timer(0.55).timeout.connect(_count_dia)


## The diamond counter catches up with the real count
func _count_dia() -> void:
	if shown_dia == dia.count:
		dia_label.text = Num.fmt(dia.count)
		return
	shown_dia = dia.count
	dia_label.text = Num.fmt(dia.count)
	_pop(dia_icon, 1.3)
	_play("diamond", 1.0, -7.0)


## The padlock on a locked throwable (art pack 12: ui_lock), placeholder drawn until the art arrives.
func _lock_icon(size_px: float) -> Control:
	var tex := Art.tex("ui_lock")
	var c: Control
	if tex:
		c = _image(tex)
	else:
		c = Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(func() -> void:
			var w := c.size.x
			var line := maxf(3.0, w * 0.06)
			c.draw_arc(Vector2(w * 0.5, w * 0.42), w * 0.2, PI, TAU, 16, TEXT_DARK, w * 0.13, true)
			c.draw_arc(Vector2(w * 0.5, w * 0.42), w * 0.2, PI, TAU, 16, GOLD, w * 0.06, true)
			var body := Rect2(w * 0.2, w * 0.42, w * 0.6, w * 0.46)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("#f7e4c3")
			sb.set_corner_radius_all(int(w * 0.1))
			sb.set_border_width_all(int(line))
			sb.border_color = TEXT_DARK
			c.draw_style_box(sb, body)
			c.draw_circle(Vector2(w * 0.5, w * 0.6), w * 0.06, TEXT_DARK)
			c.draw_line(Vector2(w * 0.5, w * 0.62), Vector2(w * 0.5, w * 0.74), TEXT_DARK, line, true))
	c.custom_minimum_size = Vector2(size_px, size_px)
	c.size = Vector2(size_px, size_px)
	c.pivot_offset = Vector2(size_px, size_px) / 2.0
	return c


func _full(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	hud_root = _full(Control.new())
	hud.add_child(hud_root)

	flash_rect = _full(ColorRect.new()) as ColorRect
	flash_rect.color = Color(1, 1, 1, 0)
	hud_root.add_child(flash_rect)

	wind = WindScript.new()
	wind.tex = Art.tex("fx_wind_streaks")
	wind.rush_tex = Art.tex("fx_rush_streaks")
	wind.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.add_child(wind)
	event_fx = EventFxScript.new()
	event_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.add_child(event_fx)

	danger_rect = _full(ColorRect.new()) as ColorRect
	danger_mat = ShaderMaterial.new()
	var dsh := Shader.new()
	dsh.code = DANGER_SHADER
	danger_mat.shader = dsh
	danger_rect.material = danger_mat
	hud_root.add_child(danger_rect)

	# --- in-game HUD
	score_label = _label(170, Color.WHITE)
	_anchor(score_label, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 220, 300, 430))
	score_label.pivot_offset = Vector2(300, 105)
	hud_root.add_child(score_label)

	# Multiplier badge with a progress bar towards the next tier.
	# Optional art: fx_burst_rays (behind the badge on tier up), ui_badge_x1..x5 (badge per tier).
	var burst_tex := Art.tex("fx_burst_rays")
	if burst_tex:
		burst = _image(burst_tex)
		_anchor(burst, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 171, 300, 771))
		burst.pivot_offset = Vector2(300, 300)
		burst.modulate.a = 0.0
		hud_root.add_child(burst)
	mult_badge = PanelContainer.new()
	mult_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mult_style = StyleBoxFlat.new()
	mult_style.bg_color = MULT_COLORS[0]
	mult_style.set_corner_radius_all(44)
	mult_style.set_border_width_all(7)
	mult_style.border_color = TEXT_DARK
	mult_badge.add_theme_stylebox_override("panel", mult_style)
	_anchor(mult_badge, Vector4(0.5, 0, 0.5, 0), Vector4(-150, 428, 150, 514))
	mult_badge.pivot_offset = Vector2(150, 43)
	hud_root.add_child(mult_badge)
	if Art.tex("ui_badge_x1"):
		mult_style.draw_center = false
		mult_style.set_border_width_all(0)
		mult_badge_img = _image(Art.tex("ui_badge_x1"))
		mult_badge.add_child(mult_badge_img)
	mult_label = _label(48, TEXT_DARK, false)
	# A longer word keeps a margin to the pill's round ends
	mult_label.set("max_w", 300.0 - 2.0 * 26.0)
	mult_badge.add_child(mult_label)

	mult_bar = PanelContainer.new()
	mult_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(TEXT_DARK, 0.55)
	bar_bg.set_corner_radius_all(10)
	mult_bar.add_theme_stylebox_override("panel", bar_bg)
	_anchor(mult_bar, Vector4(0.5, 0, 0.5, 0), Vector4(-150, 526, 150, 544))
	hud_root.add_child(mult_bar)
	mult_fill = ColorRect.new()
	mult_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mult_fill.position = Vector2(4, 4)
	mult_fill.size = Vector2(0, 10)
	mult_bar.add_child(mult_fill)

	# Best score as one small line under the multiplier (no corner info)
	best_label = _label(38, GOLD)
	_anchor(best_label, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 550, 300, 602))
	best_label.pivot_offset = Vector2(300, 26)
	hud_root.add_child(best_label)

	# FLY gauge: wings, the word and one dot per PERFECT, at its own fixed spot above the stone
	fly_meter = WindTagScript.new()
	fly_meter.total = ENERGY_FULL - ENERGY_SHOW
	fly_meter.font = load(Loc.GAME_FONT)
	fly_meter.tint = ENERGY_COLOR
	fly_meter.word = "FLY"
	fly_meter.bg = Art.tex("ui_fly_gauge")
	fly_meter.icon = Art.tex("ui_fly_wings") if Art.tex("ui_fly_wings") else Art.tex("ui_fly_badge")
	fly_meter.dot_empty = _first_tex(["ui_fly_feather_empty", "ui_fly_pip_empty"])
	fly_meter.dot_full = _first_tex(["ui_fly_feather_full", "ui_fly_pip_full"])
	fly_meter.dot_risk = _first_tex(["ui_fly_feather_risk", "ui_fly_pip_risk"])
	fly_meter.visible = false
	hud_root.add_child(fly_meter)

	# Wind gust tag: lives in the water under the stone (positioned every frame in _update_hud)
	gust_root = WindTagScript.new()
	gust_root.font = load(Loc.GAME_FONT)
	gust_root.total = GUST_HOPS
	gust_root.icon = Art.tex("ui_wind_gust")
	gust_root.icon_tint = true
	gust_root.icon_flip = true
	gust_root.dot_full = Art.tex("ui_dot_full")
	gust_root.dot_empty = Art.tex("ui_dot_empty")
	gust_root.dot_tint = true
	gust_root.visible = false
	hud_root.add_child(gust_root)
	# RUSH tag: same lane (a RUSH and a gust never overlap); pips = RUSH skips left
	rush_tag = WindTagScript.new()
	rush_tag.font = gust_root.font
	rush_tag.total = RushScript.MAX_HOPS
	rush_tag.word = "RUSH x2"
	rush_tag.tint = RUSH_COLOR
	rush_tag.icon = Art.tex("ui_rush_icon")
	rush_tag.icon_tint = true
	rush_tag.dot_full = Art.tex("ui_dot_full")
	rush_tag.dot_empty = Art.tex("ui_dot_empty")
	rush_tag.dot_tint = true
	rush_tag.visible = false
	hud_root.add_child(rush_tag)

	# Heavy warning icon under the HUD (optional art: ui_icon_heavy)
	var heavy_tex := Art.tex("ui_icon_heavy")
	if heavy_tex:
		heavy_icon = _image(heavy_tex)
		_anchor(heavy_icon, Vector4(0.5, 0, 0.5, 0), Vector4(-70, 620, 70, 760))
		heavy_icon.pivot_offset = Vector2(70, 70)
		heavy_icon.visible = false
		hud_root.add_child(heavy_icon)

	pause_btn = _button("ui_button_pause", "II", 130)
	# Below a camera cutout / status bar when the phone has one
	var py := maxf(70.0, top_inset() + 20.0)
	_anchor(pause_btn, Vector4(1, 0, 1, 0), Vector4(-175, py, -45, py + 130.0))
	hud_root.add_child(pause_btn)

	# --- title, menu and pre-throw hint (ready state)
	ready_root = _full(Control.new())
	hud_root.add_child(ready_root)
	_build_title()
	_build_menu()
	_build_maps()
	_build_album()
	_build_missions()
	_build_mastery()
	_build_shop()
	_build_hint()
	_build_howto()

	# --- result screen
	result_root = _full(Control.new())
	hud_root.add_child(result_root)
	var dim := _full(ColorRect.new()) as ColorRect
	dim.color = Color(0.1, 0.07, 0.15, 0.45)
	result_root.add_child(dim)

	# The card is a nine-patch, so it can grow taller for the gold lines without stretching its
	# corners and the little pebbles at the bottom
	var panel_tex := Art.tex("ui_panel_level_complete")
	if panel_tex:
		var np := NinePatchRect.new()
		np.texture = panel_tex
		np.patch_margin_left = 110
		np.patch_margin_right = 110
		np.patch_margin_top = 120
		np.patch_margin_bottom = 150
		result_panel = np
	else:
		var pc := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#f7e4c3")
		sb.set_corner_radius_all(60)
		pc.add_theme_stylebox_override("panel", sb)
		result_panel = pc
	result_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(result_panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-RESULT_W / 2.0, -RESULT_H / 2.0, RESULT_W / 2.0, RESULT_H / 2.0))
	result_panel.pivot_offset = Vector2(RESULT_W, RESULT_H) / 2.0
	result_root.add_child(result_panel)

	# Every block has its own fixed slot inside the card's cream area, so the number of gold
	# lines never moves the score or the buttons: the lines get a fixed area of their own and
	# tighten to fit it (_fill_result_lines). Slots are in card pixels from the top; the buttons
	# keep clear of the pebbles at the bottom.
	# The big number alone is the score: no SCORE caption over it, so the word SCORE is used once,
	# on the gold line it pays (the number takes the caption's slot too)
	result_score = _label(190, TEXT_PANEL, false)
	_anchor(result_score, Vector4(0, 0, 1, 0), Vector4(40, RESULT_CAP_Y.x, -40, RESULT_SCORE_Y.y))
	result_panel.add_child(result_score)
	result_lines = VBoxContainer.new()
	result_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_lines.alignment = BoxContainer.ALIGNMENT_CENTER
	result_lines.add_theme_constant_override("separation", 0)
	_anchor(result_lines, Vector4(0.5, 0, 0.5, 0), Vector4(-RESULT_LINES_W / 2.0, RESULT_LINES_Y.x, RESULT_LINES_W / 2.0, RESULT_LINES_Y.y))
	result_panel.add_child(result_lines)
	var total_row := HBoxContainer.new()
	total_row.alignment = BoxContainer.ALIGNMENT_CENTER
	total_row.add_theme_constant_override("separation", 16)
	total_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(total_row, Vector4(0, 0, 1, 0), Vector4(40, RESULT_TOTAL_Y.x, -40, RESULT_TOTAL_Y.y))
	result_panel.add_child(total_row)
	result_total = total_row
	result_coin = _coin_icon(84)
	result_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	total_row.add_child(result_coin)
	result_total_label = _label(84, GOLD_TEXT, false)
	total_row.add_child(result_total_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(row, Vector4(0, 0, 1, 0), Vector4(40, RESULT_BUTTONS_Y.x, -40, RESULT_BUTTONS_Y.y))
	result_panel.add_child(row)
	result_btn_row = row
	btn_home = _button("ui_button_home", "HOME", 170)
	btn_retry = _button("ui_button_retry", "RETRY", 200)
	btn_home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_retry.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(btn_home)
	row.add_child(btn_retry)

	# NEW BEST ribbon over the panel's top edge (optional art: ui_ribbon_new_best, a blank
	# 1120x340 ribbon; the game writes the words on it)
	var ribbon_tex := Art.tex("ui_ribbon_new_best")
	if ribbon_tex:
		result_ribbon = _image(ribbon_tex)
		var rl := _label(64, TEXT_DARK, false)
		rl.text = "NEW BEST!"
		rl.set_anchors_preset(Control.PRESET_FULL_RECT)
		# The art keeps its shape (about 460 wide in this 560 box) and its folded ends take the
		# sides: the words stay on the flat middle, a longer translation shrinks to fit there
		rl.offset_left = 115.0
		rl.offset_right = -115.0
		result_ribbon.add_child(rl)
	else:
		result_ribbon = _chip("NEW BEST!", GOLD, 64)
	result_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(result_ribbon, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-280, -RESULT_H / 2.0 - 95, 280, -RESULT_H / 2.0 + 45))
	result_ribbon.pivot_offset = Vector2(280, 70)
	result_ribbon.rotation = -0.05
	result_root.add_child(result_ribbon)

	_build_x2(total_row)

	# --- pause screen
	pause_root = _full(Control.new())
	hud_root.add_child(pause_root)
	var pdim := _full(ColorRect.new()) as ColorRect
	pdim.color = Color(0.1, 0.07, 0.15, 0.55)
	pause_root.add_child(pdim)
	var ptitle := _label(110, Color.WHITE)
	ptitle.text = "PAUSED"
	_anchor(ptitle, Vector4(0, 0.5, 1, 0.5), Vector4(0, -360, 0, -200))
	pause_root.add_child(ptitle)
	btn_resume = _button("ui_button_play", "PLAY", 230)
	_anchor(btn_resume, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-260, -115, -30, 115))
	pause_root.add_child(btn_resume)
	btn_pause_home = _button("ui_button_home", "HOME", 230)
	_anchor(btn_pause_home, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(30, -115, 260, 115))
	pause_root.add_child(btn_pause_home)
	pause_root.visible = false

	# --- gold counter (menu and game over): just the coin and the number, no frame
	gold_root = HBoxContainer.new()
	(gold_root as HBoxContainer).alignment = BoxContainer.ALIGNMENT_END
	gold_root.add_theme_constant_override("separation", 14)
	gold_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Right-aligned; the row may reach as far left as just past the back / settings button (x 170),
	# so long numbers never push the pills off the right edge
	_anchor(gold_root, Vector4(1, 0, 1, 0), Vector4(-910, 56, -48, 146))
	hud_root.add_child(gold_root)
	# Diamonds first (smaller number, rarer), then a gap, then the gold. With the UI kit each sits in
	# a cream pill whose round + (part of the art) says that tapping the counters opens the shop.
	var dia_box: Control = gold_root
	var gold_box: Control = gold_root
	# On the kit's cream pill the numbers are dark ink (white read badly there)
	var on_pill := Art.has("kit_counter_pill")
	if on_pill:
		var dp := _counter_pill()
		gold_root.add_child(dp)
		dia_box = dp.get_meta("row")
	dia_icon = _diamond_icon(62 if on_pill else 76)
	dia_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dia_box.add_child(dia_icon)
	dia_label = _label(56, TEXT_DARK, false) if on_pill else _label(68, Color.WHITE)
	dia_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	dia_label.text = Num.fmt(dia.count)
	dia_box.add_child(dia_label)
	var cgap := Control.new()
	cgap.custom_minimum_size = Vector2(26 if dia_box == gold_root else 10, 0)
	cgap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_root.add_child(cgap)
	if dia_box != gold_root:
		var gp := _counter_pill()
		gold_root.add_child(gp)
		gold_box = gp.get_meta("row")
	gold_coin = _coin_icon(64 if on_pill else 84)
	gold_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_box.add_child(gold_coin)
	gold_label = _label(56, TEXT_DARK, false) if on_pill else _label(68, Color.WHITE)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	gold_box.add_child(gold_label)
	gold_label.text = Num.fmt(gold)
	gold_root.visible = false

	_build_continue()
	_build_login()
	rate_root = RateCard.new()
	rate_root.main = self
	hud_root.add_child(rate_root)
	rate_root.build()
	rate_root.closed.connect(func() -> void: _play("click"))
	topup_root = TopupCard.new()
	topup_root.main = self
	hud_root.add_child(topup_root)
	topup_root.build()
	topup_root.closed.connect(func() -> void: _play("click"))
	# The counters stay on top of the login window, so its reward is seen landing
	hud_root.move_child(gold_root, -1)


## Daily gift board: a framed board (login_panel, falls back to the game over card art) with a
## DAILY GIFT ribbon over its top edge (login_banner, falls back to the NEW BEST ribbon), a close X
## at its top-right corner (ui_button_close), the 7 days as tiles (login_tile / _today / _done,
## day 7 wide: login_tile_big / _big_today / _big_done) and one COLLECT. Opens on the first menu
## visit of a day, before the missions; X closes it without claiming (the gift waits).
const LOGIN_TILE := Vector2(190, 260)
const LOGIN_GAP := 18.0
const LOGIN_W := 960.0
const LOGIN_H := 1066.0
const LOGIN_TILES_Y := 150.0
const LOGIN_BTN := Vector2(396, 242)

func _build_login() -> void:
	login_root = _full(Control.new())
	login_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(login_root)
	var dim := _full(ColorRect.new()) as ColorRect
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	login_root.add_child(dim)
	var kit := Art.has("kit_panel")
	var ptex: Texture2D = Art.tex("login_panel")
	if ptex == null:
		ptex = Art.tex("ui_panel_level_complete")
	if kit:
		login_panel = kit_panel()
	elif ptex:
		var np := NinePatchRect.new()
		np.texture = ptex
		np.patch_margin_left = 110
		np.patch_margin_right = 110
		np.patch_margin_top = 120
		np.patch_margin_bottom = 150
		login_panel = np
	else:
		login_panel = _wide_button("", "", Color("#f7e4c3"), LOGIN_W, LOGIN_H)
	login_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(login_panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-LOGIN_W / 2.0, -LOGIN_H / 2.0, LOGIN_W / 2.0, LOGIN_H / 2.0))
	login_panel.pivot_offset = Vector2(LOGIN_W, LOGIN_H) / 2.0
	login_root.add_child(login_panel)
	login_tiles = Control.new()
	login_tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	login_tiles.position = Vector2((LOGIN_W - (LOGIN_TILE.x * 4.0 + LOGIN_GAP * 3.0)) / 2.0, LOGIN_TILES_Y)
	login_tiles.size = Vector2(LOGIN_TILE.x * 4.0 + LOGIN_GAP * 3.0, LOGIN_TILE.y * 2.0 + LOGIN_GAP + 24.0)
	login_panel.add_child(login_tiles)
	# COLLECT: the missions button art (360x220, its coin on the top-right corner) at its own
	# proportions; the word sits on the green face, clear of the coin
	var has_cb := Art.tex("missions_button_collect") != null and not kit
	if kit:
		# Narrow enough to stay clear of the pebbles on the panel's bottom-right waterline
		login_collect = kit_button("primary", "COLLECT", 400, 150, 66)
		login_collect.position = Vector2((LOGIN_W - 400.0) / 2.0, LOGIN_TILES_Y + LOGIN_TILE.y * 2.0 + LOGIN_GAP + 24.0 + 20.0)
	else:
		login_collect = _wide_button("missions_button_collect", "" if has_cb else "COLLECT", Color("#58c4a8"), LOGIN_BTN.x, LOGIN_BTN.y)
		login_collect.size = LOGIN_BTN
		login_collect.position = Vector2((LOGIN_W - LOGIN_BTN.x) / 2.0, LOGIN_TILES_Y + LOGIN_TILE.y * 2.0 + LOGIN_GAP + 24.0 + 16.0)
	if has_cb:
		var k := LOGIN_BTN.x / 360.0
		var cl := _label(int(58 * k), Color.WHITE)
		cl.text = "COLLECT"
		# Centred on the green face (x 30..330, y 56..188 of the 360x220 art); the coin stays above
		cl.position = Vector2(30, 56) * k
		cl.size = Vector2(300, 132) * k
		login_collect.add_child(cl)
	login_panel.add_child(login_collect)
	# DAILY GIFT ribbon over the board's top edge (blank art; the game writes the words)
	var btex: Texture2D = Art.tex("login_banner")
	if btex == null:
		btex = Art.tex("ui_ribbon_new_best")
	var banner: Control
	if kit:
		banner = kit_plate("DAILY GIFT", 640.0, 150.0)
	elif btex:
		banner = _image(btex)
		var bl := _label(80, TEXT_DARK, false)
		bl.text = "DAILY GIFT"
		bl.set_anchors_preset(Control.PRESET_FULL_RECT)
		bl.offset_bottom = -14
		banner.add_child(bl)
	else:
		banner = _chip("DAILY GIFT", GOLD, 80)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if kit:
		banner.position = Vector2((LOGIN_W - 640.0) / 2.0, -75.0)
	else:
		banner.size = Vector2(760, 230)
		banner.position = Vector2((LOGIN_W - 760.0) / 2.0, -140.0)
	login_panel.add_child(banner)
	# Close X on the board's top-right corner
	login_close = _wide_button("ui_button_close", "" if Art.tex("ui_button_close") else "X", Color("#e76f51"), 130, 130)
	if login_close is Panel:
		((login_close as Panel).get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(65)
	login_close.position = Vector2(LOGIN_W - 96.0, -66.0) if kit else Vector2(LOGIN_W - 100.0, -36.0)
	login_panel.add_child(login_close)
	login_root.visible = false


## Rebuilds the 7 tiles for the cycle as it stands (claimed days before today's, today, upcoming)
func _fill_login() -> void:
	for c in login_tiles.get_children():
		login_tiles.remove_child(c)
		c.queue_free()
	var today_i := login_day_i
	for i in Diamonds.LOGIN.size():
		var big := i == 6
		var st := "done" if i < today_i or (i == today_i and login_claimed) else ("today" if i == today_i else "next")
		var pos := Vector2((LOGIN_TILE.x + LOGIN_GAP) * (i % 4), 0.0) if i < 4 else Vector2((LOGIN_TILE.x + LOGIN_GAP) * (i - 4), LOGIN_TILE.y + LOGIN_GAP + 24.0)
		var sz := Vector2(LOGIN_TILE.x * 2.0 + LOGIN_GAP, LOGIN_TILE.y) if big else LOGIN_TILE
		login_tiles.add_child(_login_tile(i, st, pos, sz, big))


func _login_tile(i: int, st: String, pos: Vector2, sz: Vector2, big: bool) -> Control:
	if Art.has("gift_tile"):
		return _gift_tile(i, st, pos, sz, big)
	var art := ("login_tile_big" if big else "login_tile") + ("" if st == "next" else "_" + st)
	var t: Control
	if Art.has("kit_card"):
		t = kit_card({"today": "selected", "done": "done"}.get(st, ""))
	else:
		t = _wide_button(art, "", Color("#f7e4c3") if st != "today" else Color("#ffe8a3"), sz.x, sz.y)
	if t is Panel:
		var sb := (t as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		sb.border_color = GOLD if st == "today" else TEXT_DARK
		sb.set_corner_radius_all(36)
	t.position = pos
	t.size = sz
	var r: Dictionary = Diamonds.LOGIN[i]
	# Everything stays inside the card's rim (about 24 px on every side at this size)
	var day := _label(30, Color(TEXT_PANEL, 0.75), false)
	day.text = Loc.f("DAY {n}", {"n": i + 1})
	day.position = Vector2(0, 26)
	day.size = Vector2(sz.x, 36)
	t.add_child(day)
	var is_dia := r.has("dia")
	var icon_px := 140.0 if big else 84.0
	var ic := _diamond_icon(icon_px) if is_dia else _coin_icon(icon_px)
	var amt := _label(72 if big else 44, DIA_TEXT if is_dia else GOLD_TEXT, false)
	amt.text = Num.plus(int(r.get("dia", r.get("gold", 0))))
	var done := st == "done"
	var tick_tex := Art.tex("missions_check") if done else null
	if tick_tex:
		# Collected: the green tick takes the reward's place (no faded icon behind it)
		ic = _image(tick_tex)
		ic.custom_minimum_size = Vector2(icon_px, icon_px)
		ic.size = Vector2(icon_px, icon_px)
	if big:
		# Day 7: the big reward and its amount as one centred group
		var g := HBoxContainer.new()
		g.alignment = BoxContainer.ALIGNMENT_CENTER
		g.add_theme_constant_override("separation", 18)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.position = Vector2(0, 66)
		g.size = Vector2(sz.x, icon_px + 20.0)
		ic.custom_minimum_size = Vector2(icon_px, icon_px)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.add_child(ic)
		g.add_child(amt)
		t.add_child(g)
	else:
		ic.position = Vector2((sz.x - icon_px) / 2.0, 72.0)
		amt.position = Vector2(24, sz.y - 104.0)
		amt.size = Vector2(sz.x - 48.0, 56)
		t.add_child(ic)
		t.add_child(amt)
	if done:
		amt.modulate.a = 0.45
		if tick_tex == null:
			ic.modulate.a = 0.45
	elif st == "today":
		t.pivot_offset = sz / 2.0
		t.set_meta("today", true)
	return t


## Day tile from pack 48 (art drawn at twice the tile size): "DAY n" at the top, the reward in the
## middle, the amount on the darker strip along the bottom (the lower 50 px of the inside).
## Day 7 shows the diamond pile. Collected days show the green tick and a faded amount.
func _gift_tile(i: int, st: String, pos: Vector2, sz: Vector2, big: bool) -> Control:
	var t := Control.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = pos
	t.size = sz
	var face := kit_nine(("gift_tile_big" if big else "gift_tile") + ("" if st == "next" else "_" + st), Vector4(60, 60, 60, 140))
	face.size = sz * 2.0
	face.scale = Vector2(0.5, 0.5)
	t.add_child(face)
	var done := st == "done"
	var r: Dictionary = Diamonds.LOGIN[i]
	var is_dia := r.has("dia")
	var day := _label(30, Color(TEXT_PANEL, 0.75), false)
	day.text = Loc.f("DAY {n}", {"n": i + 1})
	day.position = Vector2(0, 22)
	day.size = Vector2(sz.x, 36)
	t.add_child(day)
	var ic: Control
	var tick_tex := Art.tex("missions_check") if done else null
	if tick_tex:
		ic = _image(tick_tex)
		ic.size = Vector2(84, 84)
	elif big and is_dia and Art.has("gift_day7_pile"):
		ic = _image(Art.tex("gift_day7_pile"))
		ic.size = Vector2(144, 112)
	else:
		ic = _diamond_icon(84.0) if is_dia else _coin_icon(84.0)
		ic.size = Vector2(84, 84)
	# Centred between the day label and the amount strip
	ic.position = Vector2((sz.x - ic.size.x) / 2.0, 128.0 - ic.size.y / 2.0)
	t.add_child(ic)
	var amt := _label(40 if not big else 44, DIA_TEXT if is_dia else GOLD_TEXT, false)
	amt.text = Num.plus(int(r.get("dia", r.get("gold", 0))))
	amt.position = Vector2(20, 195)
	amt.size = Vector2(sz.x - 40.0, 50)
	t.add_child(amt)
	if done:
		amt.modulate.a = 0.5
	elif st == "today":
		t.pivot_offset = sz / 2.0
		t.set_meta("today", true)
	return t


func _open_login() -> void:
	login_claimed = false
	login_day_i = int(dia.login_today()["day"]) - 1
	_fill_login()
	login_open = true
	login_root.visible = true
	# The menu (logo, BEST, card) hides behind the window so its title stays clean
	menu_root.visible = false
	login_root.modulate.a = 0.0
	login_collect.visible = true
	var tw := create_tween()
	tw.tween_property(login_root, "modulate:a", 1.0, 0.25)
	login_close.visible = true
	login_panel.scale = Vector2(0.85, 0.85)
	tw.parallel().tween_property(login_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## COLLECT: today's reward flies to its counter, the tile turns claimed, then the window closes and
## the day's missions open as before
func _claim_login() -> void:
	if login_claimed:
		return
	var r: Dictionary = dia.claim_login(_today())
	if r.is_empty():
		_close_login()
		return
	login_claimed = true
	_press(login_collect)
	var from := login_collect.get_global_rect().get_center()
	for t in login_tiles.get_children():
		if t.has_meta("today"):
			from = (t as Control).get_global_rect().get_center()
	if r.has("gold"):
		gold += int(r["gold"])
		_fly_coins(int(r["gold"]), 0.5, from)
		get_tree().create_timer(0.35).timeout.connect(_gold_arrives)
	else:
		_fly_diamonds(int(r["dia"]), from)
	_play("gift", 1.0, -4.0)
	reminders.gift_claims += 1
	_save()
	_fill_login()
	login_collect.visible = false
	login_close.visible = false
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		_close_login()
		_maybe_ask_reminders())


## X: closes without claiming; the gift stays for today and comes back after the next run
func _snooze_login() -> void:
	if login_claimed:
		return
	login_snoozed = true
	_press(login_close)
	_play("click", 1.0, -4.0)
	_close_login()


func _close_login() -> void:
	if not login_open:
		return
	login_open = false
	var tw := create_tween()
	tw.tween_property(login_root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func() -> void:
		login_root.visible = false
		menu_root.visible = screen == "menu"
		_maybe_auto_open_missions())


## The store's own rating card, after a NEW BEST (scripts/rate.gd decides who is eligible): on
## the settled game over card when it has nothing left to tap (no x2), else on the next calm menu.
## Never mid-run, never over the gift / missions / CONTINUE?, never with our own question first.
func _maybe_rate_prompt() -> void:
	if not rate.pending or demo or autoplay:
		return
	get_tree().create_timer(RateScript.DELAY).timeout.connect(func() -> void:
		if not rate.pending or paused or cont_active or x2_busy or login_open or rate_root.visible:
			return
		var calm_card := state == State.RESULT and result_settled and not x2_btn.visible
		var calm_menu := state == State.READY and screen == "menu" and not howto_root.visible
		if calm_card or calm_menu:
			rate.request_review(get_tree(), Time.get_unix_time_from_system())
			_save())


## RATE on the RATE US card: the store's review page; the game never asks by itself again
func _rate_open_store() -> void:
	rate.open_store()
	_save()


## Envelope on the RATE US card: the mail app, with the version and device filled in
func _rate_open_mail() -> void:
	rate.open_mail(String(ProjectSettings.get_setting("application/config/version", "dev")))


## x2 on the game over card: a wide warm-gold pill (ui_button_x2_wide, 440x140) right under the
## total, with a coin, "x2" and the ad TV.
## The card grows to fit it; without x2 the card is exactly as before.
func _build_x2(_total_row: Control) -> void:
	x2_btn = _wide_button("ui_button_x2_wide", "", GOLD, 440, 140)
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 12)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.offset_bottom = -8
	x2_btn.add_child(r)
	var c := _coin_icon(72.0)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(c)
	var l := _label(80, Color.WHITE)
	l.text = "x2"
	r.add_child(l)
	var tv: Control = _image(Art.tex("ui_icon_ad")) if Art.tex("ui_icon_ad") else _ad_icon_placeholder(56.0)
	tv.custom_minimum_size = Vector2(60, 60)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(tv)
	_anchor(x2_btn, Vector4(0.5, 0, 0.5, 0), Vector4(-220, RESULT_TOTAL_Y.y + 6, 220, RESULT_TOTAL_Y.y + 146))
	result_panel.add_child(x2_btn)
	_set_x2(false)


## Placeholder for ui_icon_ad until the art arrives: a small white TV with a play triangle
func _ad_icon_placeholder(px: float) -> Control:
	var tv := Control.new()
	tv.custom_minimum_size = Vector2(px, px)
	tv.size = Vector2(px, px)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.draw.connect(func() -> void:
		var w := tv.size.x
		var body := Rect2(w * 0.04, w * 0.18, w * 0.92, w * 0.68)
		tv.draw_rect(body, Color.WHITE)
		tv.draw_rect(body, TEXT_DARK, false, maxf(2.0, w * 0.05))
		tv.draw_line(Vector2(w * 0.35, w * 0.04), Vector2(w * 0.5, w * 0.18), Color.WHITE, maxf(2.0, w * 0.05))
		tv.draw_line(Vector2(w * 0.65, w * 0.04), Vector2(w * 0.5, w * 0.18), Color.WHITE, maxf(2.0, w * 0.05))
		var c := body.get_center()
		var s := w * 0.17
		tv.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.7, -s), c + Vector2(-s * 0.7, s), c + Vector2(s, 0)]), Color("#e76f51")))
	return tv


## Shows or hides x2 and lays the card out for it; hidden = the card exactly as without x2
func _set_x2(on: bool) -> void:
	x2_btn.visible = on
	var grow := X2_PILL_GROW if on else 0.0
	result_panel.offset_top = -RESULT_H / 2.0 - grow / 2.0
	result_panel.offset_bottom = RESULT_H / 2.0 + grow / 2.0
	result_panel.pivot_offset = Vector2(RESULT_W, RESULT_H + grow) / 2.0
	result_btn_row.offset_top = RESULT_BUTTONS_Y.x + grow
	result_btn_row.offset_bottom = RESULT_BUTTONS_Y.y + grow
	result_ribbon.offset_top = -RESULT_H / 2.0 - 95 - grow / 2.0
	result_ribbon.offset_bottom = -RESULT_H / 2.0 + 45 - grow / 2.0


## CONTINUE? after the stone sinks: the word in the free lettering of the run, a ring that runs
## down with the seconds left, and two choices: diamonds (ui_button_continue_diamond) or an ad
## (ui_button_continue_ad with ui_icon_ad). No tap = the run ends; a small X centred under the two
## choices (ui_button_close, the daily gift's X) ends it at once.
func _build_continue() -> void:
	cont_root = _full(Control.new())
	cont_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(cont_root)
	var dim := _full(ColorRect.new()) as ColorRect
	dim.color = Color(0.1, 0.07, 0.15, 0.35)
	cont_root.add_child(dim)
	var word := _label(130, Color.WHITE)
	word.text = "CONTINUE?"
	_anchor(word, Vector4(0, 0, 1, 0), Vector4(0, 780, 0, 960))
	cont_root.add_child(word)
	cont_close = _wide_button("ui_button_close", "" if Art.tex("ui_button_close") else "X", Color("#e76f51"), 110, 110)
	if cont_close is Panel:
		((cont_close as Panel).get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(55)
	# The ring (art ui_continue_ring, 300x300, a light ring the game wipes round) with the seconds
	cont_ring = Control.new()
	cont_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(cont_ring, Vector4(0.5, 0, 0.5, 0), Vector4(-150, 1000, 150, 1300))
	cont_ring.draw.connect(func() -> void:
		if cont_ring.has_meta("bar"):
			return
		var o := cont_ring.size / 2.0
		var r := cont_ring.size.x * 0.42
		var k := clampf(cont_left / Diamonds.REVIVE_WAIT, 0.0, 1.0)
		cont_ring.draw_arc(o, r, 0.0, TAU, 64, Color(TEXT_DARK, 0.45), 30.0, true)
		if k > 0.0:
			cont_ring.draw_arc(o, r, -PI / 2.0, -PI / 2.0 + TAU * k, 64, Color.WHITE, 22.0, true))
	cont_root.add_child(cont_ring)
	# With the art: the ring's track (ui_continue_ring_back) and its fill (ui_continue_ring_fill),
	# which runs down clockwise from the top
	var rb := Art.tex("ui_continue_ring_back")
	var rf := Art.tex("ui_continue_ring_fill")
	if rb and rf:
		var bar := TextureProgressBar.new()
		bar.texture_under = rb
		bar.texture_progress = rf
		bar.fill_mode = TextureProgressBar.FILL_CLOCKWISE
		bar.max_value = 1000.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 600x600 art drawn at half size inside the 300x300 ring spot
		bar.size = Vector2(600, 600)
		bar.scale = Vector2(0.5, 0.5)
		cont_ring.add_child(bar)
		cont_ring.set_meta("bar", bar)
	cont_num = _label(150, Color.WHITE)
	cont_num.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont_ring.add_child(cont_num)
	# The two choices side by side
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(row, Vector4(0, 0, 1, 0), Vector4(0, 1380, 0, 1590))
	cont_root.add_child(row)
	# The X: smaller and quieter than the choices, with a clear gap under them so a thumb aimed
	# at a choice does not land on it
	_anchor(cont_close, Vector4(0.5, 0, 0.5, 0), Vector4(-55, 1660, 55, 1770))
	cont_close.modulate = Color(1, 1, 1, 0.85)
	cont_root.add_child(cont_close)
	cont_dia_btn = _wide_button("ui_button_continue_diamond", "", Color("#4fb3d9"), 380, 200)
	var drow := HBoxContainer.new()
	drow.alignment = BoxContainer.ALIGNMENT_CENTER
	drow.add_theme_constant_override("separation", 12)
	drow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drow.set_anchors_preset(Control.PRESET_FULL_RECT)
	drow.offset_bottom = -12
	cont_dia_btn.add_child(drow)
	var dic := _diamond_icon(84)
	dic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	drow.add_child(dic)
	var dl := _label(84, Color.WHITE)
	dl.text = Num.fmt(Diamonds.REVIVE_COST)
	drow.add_child(dl)
	row.add_child(cont_dia_btn)
	# Ad choice: leaf green (clearly not the diamond's aqua), the ad TV and the word FREE
	cont_ad_btn = _wide_button("ui_button_continue_ad", "", Color("#7cc142"), 380, 200)
	var arow := HBoxContainer.new()
	arow.alignment = BoxContainer.ALIGNMENT_CENTER
	arow.add_theme_constant_override("separation", 14)
	arow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arow.set_anchors_preset(Control.PRESET_FULL_RECT)
	arow.offset_bottom = -12
	cont_ad_btn.add_child(arow)
	var ad_icon: Control = _image(Art.tex("ui_icon_ad")) if Art.tex("ui_icon_ad") else _ad_icon_placeholder(88.0)
	var al := _label(72, Color.WHITE)
	al.text = "FREE"
	# A word much longer than FREE gets a smaller TV beside it, and keeps a margin to the
	# button's ends (it gets smaller itself rather than run to them): beside the big TV it could
	# not stay at 80% of its size (380 - 88 - 14 - 32 = 246 px of room at most)
	var tv := 88.0
	if Loc.lang != "en" and al.get_theme_font("font").get_string_size(al.atr(al.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x > 307.0:
		tv = 64.0
	ad_icon.custom_minimum_size = Vector2(tv, tv)
	ad_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arow.add_child(ad_icon)
	al.set("max_w", 380.0 - tv - 14.0 - 2.0 * 16.0)
	arow.add_child(al)
	row.add_child(cont_ad_btn)
	cont_root.visible = false


## A sink may be undone once per run (scripts/diamonds.gd revive_ok), and only when the player
## can pay for it: with no ad to show (offline, none loaded) CONTINUE? comes only with enough
## diamonds, and never asks to go online
func _revive_offer_ok() -> bool:
	if demo or autoplay or revived or first_run or not Diamonds.revive_ok(score, best_score):
		return false
	return Ads.rewarded_ready("revive") or dia.can_spend(Diamonds.REVIVE_COST)


func _offer_continue() -> void:
	cont_active = true
	cont_left = Diamonds.REVIVE_WAIT
	cont_root.visible = true
	cont_close_at = _now() + CONT_CLOSE_GUARD
	cont_root.modulate.a = 0.0
	var can := dia.can_spend(Diamonds.REVIVE_COST)
	cont_dia_btn.modulate = Color.WHITE if can else Color(1, 1, 1, 0.45)
	# No ad ready (offline, none loaded yet): the ad choice is not shown at all, the diamond one
	# stands alone in the middle
	cont_ad_btn.visible = Ads.rewarded_ready("revive")
	var tw := create_tween()
	tw.tween_property(cont_root, "modulate:a", 1.0, 0.2)
	cont_dia_btn.scale = Vector2(0.6, 0.6)
	cont_ad_btn.scale = Vector2(0.6, 0.6)
	tw.parallel().tween_property(cont_dia_btn, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(cont_ad_btn, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_update_continue(0.0)


func _update_continue(dt: float) -> void:
	cont_left -= dt
	cont_num.text = str(maxi(1, int(ceil(cont_left))))
	if cont_ring.has_meta("bar"):
		(cont_ring.get_meta("bar") as TextureProgressBar).value = 1000.0 * clampf(cont_left / Diamonds.REVIVE_WAIT, 0.0, 1.0)
	cont_ring.queue_redraw()
	if cont_left <= 0.0:
		_end_continue()


## X (or Android back) on CONTINUE?: no revive, the game over card opens at once. Its own open
## guard (RESULT_OPEN_GUARD) keeps this tap and any right after it from reaching the card.
func _skip_continue() -> void:
	if not cont_active:
		return
	_press(cont_close)
	_end_continue()


## No choice (time ran out): the run ends as before
func _end_continue() -> void:
	cont_active = false
	cont_root.visible = false
	_show_result()


func _continue_with(kind: String) -> void:
	if not cont_active:
		return
	if kind == "dia":
		if not dia.spend(Diamonds.REVIVE_COST):
			return
		_press(cont_dia_btn)
		shown_dia = dia.count
		dia_label.text = Num.fmt(dia.count)
		_save()
		_revive()
	else:
		_press(cont_ad_btn)
		cont_active = false
		revive_ad_busy = true
		Ads.show_rewarded(get_tree(), "revive", func(ok: bool) -> void:
			if ok:
				_revive_when_back()
			else:
				revive_ad_busy = false
				_end_continue())


## After a revive ad: the game must be in front again and drawing before the stone comes back,
## so the whole 3-2-1 is seen (the screen can take a moment to return after an ad)
func _revive_when_back() -> void:
	while not app_focused:
		await get_tree().process_frame
	for i in REVIVE_BACK_FRAMES:
		await get_tree().process_frame
	# The run was left meanwhile (home, a new run): nothing to bring back
	if not revive_ad_busy or state != State.SINKING:
		return
	revive_ad_busy = false
	_revive()


## Back on the surface where it went under: the run goes on after the 3-2-1 countdown, with its
## score; the multiplier and the events start over as after a sink.
func _revive() -> void:
	cont_active = false
	cont_root.visible = false
	revived = true
	state = State.FLYING
	for o in obstacles:
		if is_instance_valid(o):
			o.queue_free()
	obstacles.clear()
	break_obstacle = null
	stone.reset_feel()
	stone.modulate = Color.WHITE
	stone.z_index = 0
	stone.spin_speed = 26.0
	stone.position = Vector2(stone.position.x, WATER_Y)
	hop_from = stone.position
	hop_time = FIRST_HOP_TIME
	hop_height = FIRST_HOP_HEIGHT
	hop_to_x = hop_from.x + FIRST_HOP_DIST
	hop_t = 0.0
	in_contact = false
	pending = Grade.NONE
	early_spent = false
	trail.clear_points()
	trail.modulate.a = 1.0
	pause_btn.visible = true
	music.run_start()
	stone.on_throw()
	_puff(stone.position, float(feel["puff"]))
	# One frame of the stone's own drawing now, so it shows on the surface during the countdown
	# (the world is frozen until then and would keep the sunk picture)
	stone._process(0.0)
	stone.queue_redraw()
	# Frozen until the countdown ends, like resuming from pause
	_set_paused(true)
	pause_root.visible = false
	_countdown(func() -> void: _set_paused(false))



# ================================================================= title / menu

## Dims the top and bottom of the screen so menu text stays readable over the scenery.
func _menu_shade(parent: Control, top_alpha: float, bottom_alpha: float) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(TEXT_DARK, top_alpha))
	g.set_color(1, Color(TEXT_DARK, bottom_alpha))
	g.add_point(0.45, Color(TEXT_DARK, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 256
	var shade := _image(gt)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(shade)


## A wide button: art if present, otherwise a rounded panel; the text is always drawn by code.
func _wide_button(art_id: String, text: String, color: Color, w: float, h: float) -> Control:
	var c: Control
	var tex := Art.tex(art_id)
	var tex_file := tex.resource_path.get_file() if tex else ""
	if tex_file.begins_with("kit_button_") and tex_file != "kit_button_close.png":
		# UI kit face: nine-patch, so any width keeps the round ends
		return kit_button(tex_file.trim_prefix("kit_button_").get_basename(), text, w, h)
	if tex:
		var img := _image(tex)
		img.stretch_mode = TextureRect.STRETCH_SCALE
		c = img
	else:
		var p := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.set_corner_radius_all(int(h * 0.4))
		sb.set_border_width_all(8)
		sb.border_color = TEXT_DARK
		sb.shadow_color = Color(TEXT_DARK, 0.5)
		sb.shadow_size = 0
		sb.shadow_offset = Vector2(0, 10)
		p.add_theme_stylebox_override("panel", sb)
		c = p
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(w, h)
	c.pivot_offset = Vector2(w, h) / 2.0
	var l := _label(int(h * 0.42), Color.WHITE)
	l.text = text
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_bottom = -h * 0.06
	c.add_child(l)
	return c


func _build_title() -> void:
	title_root = _full(Control.new())
	ready_root.add_child(title_root)
	var art := Art.tex("splash_key_art")
	if art:
		var bg := _image(art)
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		title_root.add_child(bg)
	_menu_shade(title_root, 0.25, 0.55)
	logo = _image(Art.tex("ui_logo"))
	_anchor(logo, Vector4(0.5, 0, 0.5, 0), Vector4(-470, 260, 470, 730))
	logo.pivot_offset = Vector2(470, 235)
	title_root.add_child(logo)
	var tagline := _label(44, Color.WHITE)
	tagline.text = "Time every skip. Beat your best."
	_anchor(tagline, Vector4(0, 0, 1, 0), Vector4(40, 740, -40, 810))
	title_root.add_child(tagline)
	tap_label = _label(80, Color.WHITE)
	tap_label.text = "TAP TO START"
	# The bottom lines stay clear of a gesture bar / home indicator
	var bp := bottom_pad()
	_anchor(tap_label, Vector4(0, 1, 1, 1), Vector4(0, -470 - bp, 0, -360 - bp))
	tap_label.pivot_offset = Vector2(540, 55)
	title_root.add_child(tap_label)
	# A brand-new player starts right away: the one thing to know comes with TAP TO START
	var tip := _label(42, Color.WHITE)
	tip.text = "then tap again when it touches the water"
	_anchor(tip, Vector4(0, 1, 1, 1), Vector4(0, -350 - bp, 0, -290 - bp))
	title_root.add_child(tip)


func _build_menu() -> void:
	menu_root = _full(Control.new())
	ready_root.add_child(menu_root)
	_menu_shade(menu_root, 0.35, 0.6)
	# All menu content sits in one 1080x1700 box centered on the screen, so it stays balanced
	# on tall phones instead of hugging the top
	var mbox := Control.new()
	mbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(mbox, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-540, -850, 540, 850))
	menu_root.add_child(mbox)
	menu_box = mbox

	# Layout A (2026-12-15): logo, BEST line and map name on top, the throwable card and PLAY in the
	# upper middle; SHOP, WORLDS, ALBUM and DAILY in a dock at the bottom of the screen; music, sound,
	# how-to-play and RATE US inside the settings window behind the gear at the top left.
	menu_logo = _image(Art.tex("ui_logo"))
	_anchor(menu_logo, Vector4(0.5, 0, 0.5, 0), Vector4(-320, 60, 320, 380))
	menu_logo.pivot_offset = Vector2(320, 160)
	mbox.add_child(menu_logo)

	# Best score: one line of text under the logo (the coded orange bar is gone)
	menu_best = _label(54, Color("#ffd166"))
	_anchor(menu_best, Vector4(0.5, 0, 0.5, 0), Vector4(-330, 392, 330, 462))
	mbox.add_child(menu_best)
	_refresh_menu_best()

	# The map's name: tapping it opens WORLDS too
	theme_caption = _label(30, Color(1, 1, 1, 0.85))
	theme_caption.visible = false
	mbox.add_child(theme_caption)
	theme_label = _label(44, Color.WHITE)
	_anchor(theme_label, Vector4(0.5, 0, 0.5, 0), Vector4(-305, 470, 305, 535))
	theme_label.pivot_offset = Vector2(305, 32)
	mbox.add_child(theme_label)
	_refresh_theme_text()

	# Throwable card
	var card_tex := Art.tex("ui_card_stone")
	var card: Control
	if card_tex:
		var ci := _image(card_tex)
		ci.stretch_mode = TextureRect.STRETCH_SCALE
		card = ci
	else:
		var cp := Panel.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(Color("#f7e4c3"), 0.92)
		csb.set_corner_radius_all(48)
		csb.set_border_width_all(7)
		csb.border_color = TEXT_DARK
		cp.add_theme_stylebox_override("panel", csb)
		card = cp
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(card, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 570, 300, 940))
	mbox.add_child(card)
	stone_card = card
	# Every picture is fitted by what is drawn on it into one box, so all throwables sit alike
	stone_img = _image(drawn_tex(Art.tex(_look(String(thr["id"])))))
	_anchor(stone_img, Vector4(0.5, 0, 0.5, 0), Vector4(-130, 40, 130, 192))
	stone_img.pivot_offset = Vector2(130, 76)
	card.add_child(stone_img)
	stone_name = _label(44, TEXT_PANEL, false)
	stone_name.text = String(thr["name"])
	_anchor(stone_name, Vector4(0, 0, 1, 0), Vector4(10, 224, -10, 284))
	card.add_child(stone_name)
	_build_mastery_row(card)
	# Not bought yet: the throwable shows in full colour, so the player sees what they save for,
	# with a small padlock in the card's top right corner, always clear of the picture and the name
	card_lock = _lock_icon(84)
	_anchor(card_lock, Vector4(0.5, 0, 0.5, 0), Vector4(190, 22, 274, 106))
	card_lock.rotation = 0.12
	card.add_child(card_lock)
	stone_prev = _button("ui_button_next", "<", 110)
	if stone_prev is TextureRect:
		(stone_prev as TextureRect).flip_h = true
	_anchor(stone_prev, Vector4(0.5, 0, 0.5, 0), Vector4(-420, 700, -310, 810))
	mbox.add_child(stone_prev)
	stone_next = _button("ui_button_next", ">", 110)
	_anchor(stone_next, Vector4(0.5, 0, 0.5, 0), Vector4(310, 700, 420, 810))
	mbox.add_child(stone_next)

	# Play
	btn_play = _wide_button("ui_button_play_wide", "PLAY", Color("#57cc99"), 620, 200)
	_anchor(btn_play, Vector4(0.5, 0, 0.5, 0), Vector4(-310, 1040, 310, 1240))
	mbox.add_child(btn_play)
	# In place of PLAY while a locked throwable is shown: UNLOCK, the coin and the price
	var buy := _buy_button()
	btn_buy = buy[0]
	buy_price = buy[1]
	_anchor(btn_buy, Vector4(0.5, 0, 0.5, 0), Vector4(-310, 1040, 310, 1240))
	mbox.add_child(btn_buy)
	_refresh_lock()

	# The dock: four sections with their names, on the screen's bottom edge (outside the menu box)
	menu_dock = Control.new()
	menu_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(menu_dock, Vector4(0, 1, 1, 1), Vector4(0, -DOCK_H - DOCK_LIFT, 0, -DOCK_LIFT))
	menu_root.add_child(menu_dock)
	btn_shop = _dock_slot("ui_button_shop", "shop", "SHOP", 0, true)
	btn_maps = _dock_slot("ui_button_maps", "map", "WORLDS", 1)
	btn_album = _dock_slot("ui_button_album", "album", "ALBUM", 2)
	btn_missions = _dock_slot("ui_button_missions", "missions", "DAILY", 3)
	missions_mark = _notice_mark(btn_missions)
	album_mark = _notice_mark(btn_album)

	# Settings: the gear at the top left opens a window with music, sound, how to play, RATE US
	btn_settings = _icon_button("ui_button_settings", "settings", true)
	btn_settings.custom_minimum_size = Vector2(120, 120)
	btn_settings.pivot_offset = Vector2(60, 60)
	_anchor(btn_settings, Vector4(0, 0, 0, 0), Vector4(40, 36, 160, 156))
	menu_root.add_child(btn_settings)
	_build_settings()
	for c in mbox.get_children():
		menu_base[c] = Vector2((c as Control).offset_top, (c as Control).offset_bottom)
	get_viewport().size_changed.connect(_layout_menu)
	_layout_menu()


## One section of the bottom dock: its icon and its name under it. Four slots share the width with
## equal gaps and side margins. The returned control is the icon (taps check the whole slot via
## its "slot" meta). SHOP is the first slot and stands out with a warm gold plate behind it.
func _dock_slot(art_id: String, icon: String, name: String, index: int, featured := false) -> Control:
	var slot_w := (1080.0 - 2.0 * DOCK_SIDE) / 4.0
	var slot := Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(slot, Vector4(0.5, 0, 0.5, 1), Vector4(-540.0 + DOCK_SIDE + slot_w * index, 0,
		-540.0 + DOCK_SIDE + slot_w * (index + 1), 0))
	menu_dock.add_child(slot)
	if featured and not Art.has("kit_tile_featured"):
		# Placeholder until the style kit's dock art arrives: a soft gold plate behind the slot
		var plate := Panel.new()
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(Color("#ffd166"), 0.9)
		psb.set_corner_radius_all(44)
		psb.set_border_width_all(6)
		psb.border_color = TEXT_DARK
		plate.add_theme_stylebox_override("panel", psb)
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_anchor(plate, Vector4(0, 0, 1, 1), Vector4(14, -6, -14, 4))
		slot.add_child(plate)
	var b := _icon_button(art_id, icon, true)
	b.custom_minimum_size = Vector2(DOCK_ICON, DOCK_ICON)
	b.size = Vector2(DOCK_ICON, DOCK_ICON)
	b.pivot_offset = Vector2(DOCK_ICON, DOCK_ICON) / 2.0
	_anchor(b, Vector4(0.5, 0, 0.5, 0), Vector4(-DOCK_ICON / 2.0, 12, DOCK_ICON / 2.0, 12 + DOCK_ICON))
	slot.add_child(b)
	# Dark words only on the placeholder plate; with the kit all four names look the same
	var on_plate := featured and not Art.has("kit_tile_featured")
	var l := _label(38, TEXT_DARK if on_plate else Color.WHITE, not on_plate)
	l.text = name
	_anchor(l, Vector4(0, 1, 1, 1), Vector4(0, -66, 0, -12))
	slot.add_child(l)
	b.set_meta("slot", slot)
	return b


## A tap on a dock section: the icon or anywhere in its slot (name and gaps around it)
func _hit_slot(b: Control, pos: Vector2) -> bool:
	var slot: Control = b.get_meta("slot", b)
	return slot.is_visible_in_tree() and slot.get_global_rect().has_point(pos)


## The settings window (layout A): music, sound, how to play and RATE US, each an icon with its
## name, two by two in the shared popup panel, closed by the X or a tap outside.
func _build_settings() -> void:
	settings_root = _full(Control.new())
	menu_root.add_child(settings_root)
	var dim := _full(ColorRect.new()) as ColorRect
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	settings_root.add_child(dim)
	var panel := kit_panel()
	# Tall enough that the bottom row stays clear of the pebbles on the panel's waterline
	_anchor(panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-420, -505 - SETTINGS_LANG_H / 2.0, 420, 585 + SETTINGS_LANG_H / 2.0))
	settings_root.add_child(panel)
	settings_panel = panel
	kit_title(panel, "SETTINGS", 840.0)
	settings_close = _image(Art.tex("ui_button_close")) if Art.tex("ui_button_close") else _icon_button("", "close", true)
	settings_close.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(settings_close, Vector4(1, 0, 1, 0), Vector4(-96, -66, 34, 64))
	settings_close.pivot_offset = Vector2(60, 60)
	panel.add_child(settings_close)
	btn_music = _icon_button(_audio_art("music", music_on), "music", music_on)
	btn_sound = _icon_button(_audio_art("sound", sfx_on), "sound", sfx_on)
	btn_notify = _icon_button(_audio_art("notify", _notify_shown_on()), "notify", _notify_shown_on())
	btn_help = _icon_button("ui_button_help", "help", true)
	btn_rate = _icon_button("ui_button_rate", "rate", true)
	# Three switches on the top row (music, sound, reminders), how to play and RATE US under them
	var items := [[btn_music, "MUSIC", -240.0, 0], [btn_sound, "SOUND", 0.0, 0], [btn_notify, "REMINDERS", 240.0, 0],
		[btn_help, "HOW TO PLAY", -190.0, 1], [btn_rate, "RATE US", 190.0, 1]]
	var rows: Array = [[], []]
	for it in items:
		var b: Control = it[0]
		var cx: float = it[2]
		var cy := 150.0 + 300.0 * float(it[3])
		_anchor(b, Vector4(0.5, 0, 0.5, 0), Vector4(cx - 75, cy, cx + 75, cy + 150))
		panel.add_child(b)
		# The top row's words are a little smaller so REMINDERS keeps clear of the panel's rim
		var half := 118.0 if int(it[3]) == 0 else 180.0
		var l := _label(34 if int(it[3]) == 0 else 38, TEXT_PANEL, false)
		l.text = String(it[1])
		# A longer word stays clear of the panel's rim as English does
		l.set("max_w", 200.0 if int(it[3]) == 0 else 300.0)
		_anchor(l, Vector4(0.5, 0, 0.5, 0), Vector4(cx - half, cy + 158, cx + half, cy + 210))
		panel.add_child(l)
		rows[int(it[3])].append(l)
	# The names of a row read as a set: one size for the row
	for r in rows:
		for l in r:
			l.set("peers", r)
	# LANGUAGE: its word, then a wide button with the current language in its own name
	var lang_l := _label(34, TEXT_PANEL, false)
	lang_l.text = "LANGUAGE"
	_anchor(lang_l, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 700, 300, 750))
	panel.add_child(lang_l)
	btn_lang = kit_button("secondary", Loc.name_of(Loc.lang), 520, 116, 50)
	btn_lang.position = Vector2(420 - 260, 756)
	panel.add_child(btn_lang)
	# Bottom row: the shared kit's teal button (pack 44), words in the game font
	btn_privacy = kit_button("secondary", "PRIVACY", 340, 120, 50)
	# A longer word keeps a margin to the button's ends
	(btn_privacy.get_meta("label") as Label).set("max_w", 340.0 - 2.0 * 36.0)
	btn_ad_choices = kit_button("secondary", "AD CHOICES", 340, 120, 50)
	for b in [btn_privacy, btn_ad_choices]:
		panel.add_child(b)
	_layout_settings_row()
	# Footer: the version, small and faded, then LICENSES; the whole line opens the notices
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 30)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ver := _label(36, Color(TEXT_PANEL, 0.55), false)
	ver.text = "v" + game_version()
	foot.add_child(ver)
	var lic := _label(36, TEXT_PANEL, false)
	lic.text = "LICENSES"
	foot.add_child(lic)
	_anchor(foot, Vector4(0.5, 0, 0.5, 0), Vector4(-220, 846 + SETTINGS_LANG_H, 220, 900 + SETTINGS_LANG_H))
	panel.add_child(foot)
	btn_licenses = foot
	settings_root.visible = false
	_build_licenses()
	_build_lang()


## Height the LANGUAGE row adds to the settings window (its word and button, above PRIVACY)
const SETTINGS_LANG_H := 190.0


## The LANGUAGE window: the kit panel with a title plate and an X, every language in its own name
## in a scrolling column, the current one in the primary colour. Picking one saves it and reloads the
## game scene, so every screen is built again in that language and its fonts.
func _build_lang() -> void:
	lang_root = _full(Control.new())
	menu_root.add_child(lang_root)
	var dim := _full(ColorRect.new()) as ColorRect
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	lang_root.add_child(dim)
	var panel := kit_panel()
	lang_root.add_child(panel)
	lang_panel = panel
	kit_title(panel, "LANGUAGE", 900.0)
	lang_close = _image(Art.tex("ui_button_close")) if Art.tex("ui_button_close") else _icon_button("", "close", true)
	lang_close.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(lang_close, Vector4(1, 0, 1, 0), Vector4(-96, -66, 34, 64))
	panel.add_child(lang_close)
	lang_scroll = ScrollContainer.new()
	lang_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lang_scroll.scroll_deadzone = 12
	_anchor(lang_scroll, Vector4(0, 0, 1, 1), Vector4(70, 105, -60, -215))
	panel.add_child(lang_scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 16)
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	lang_scroll.add_child(col)
	for entry in Loc.LANGS:
		var code := String(entry[0])
		var row := kit_button("primary" if code == Loc.lang else "secondary", String(entry[1]), 640, 110, 50)
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		# The names are already in their own language: never translate them
		(row.get_meta("label") as Label).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		row.gui_input.connect(func(ev: InputEvent) -> void: _lang_row_input(ev, code, row))
		col.add_child(row)
	lang_root.visible = false


## A row is picked on release, only if the finger did not move (a drag scrolls the list)
func _lang_row_input(ev: InputEvent, code: String, row: Control) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			_lang_press = mb.global_position
		elif _lang_press != Vector2.INF and mb.global_position.distance_to(_lang_press) < 24.0:
			_lang_press = Vector2.INF
			_press(row)
			_pick_lang(code)


func _open_lang(on: bool) -> void:
	_play("click")
	if on:
		var top := top_pad() + 250.0
		_anchor(lang_panel, Vector4(0.5, 0, 0.5, 1), Vector4(-450, top, 450, -110))
		# Start with the current language in view
		await get_tree().process_frame
		var i := maxi(0, Loc.index_of(Loc.lang))
		lang_scroll.scroll_vertical = maxi(0, int(i * 126.0 - 200.0))
	settings_root.visible = not on
	lang_root.visible = on


## Saves the pick and builds the game again in that language, back on the menu with SETTINGS open
func _pick_lang(code: String) -> void:
	if code == Loc.lang:
		_open_lang(false)
		return
	_save()
	Loc.save_pick(code)
	Loc.apply(code)
	Loc.reopen_settings = true
	get_tree().call_deferred("reload_current_scene")


## The game's version (Project Settings > application/config/version; keep it equal to the export
## preset's version/name)
func game_version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", ""))


## The LICENSES window: the shared kit panel with a title plate and an X, the notices of
## scripts/licenses.gd in a scrolling column. The text is built on the first open.
func _build_licenses() -> void:
	licenses_root = _full(Control.new())
	menu_root.add_child(licenses_root)
	var dim := _full(ColorRect.new()) as ColorRect
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	licenses_root.add_child(dim)
	var panel := kit_panel()
	licenses_root.add_child(panel)
	licenses_panel = panel
	kit_title(panel, "LICENSES", 900.0)
	licenses_close = _image(Art.tex("ui_button_close")) if Art.tex("ui_button_close") else _icon_button("", "close", true)
	licenses_close.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(licenses_close, Vector4(1, 0, 1, 0), Vector4(-96, -66, 34, 64))
	panel.add_child(licenses_close)
	# Clear of the title plate at the top and of the panel's waterline and pebbles at the bottom
	licenses_scroll = ScrollContainer.new()
	licenses_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	licenses_scroll.scroll_deadzone = 12
	_anchor(licenses_scroll, Vector4(0, 0, 1, 1), Vector4(70, 105, -60, -215))
	panel.add_child(licenses_scroll)
	licenses_root.visible = false


func _fill_licenses() -> void:
	if licenses_scroll.get_child_count() > 0:
		return
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 14)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	licenses_scroll.add_child(col)
	var head := _label(44, TEXT_PANEL, false)
	head.text = "Rock Skippin  v" + game_version()
	col.add_child(head)
	for sec in Licenses.sections():
		var h := _label(38, TEXT_PANEL, false)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.text = String(sec[0])
		col.add_child(h)
		var b := _label(26, Color(TEXT_PANEL, 0.85), false)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.text = String(sec[1]) + "\n"
		col.add_child(b)


## Opens the LICENSES window over the menu (the settings window waits behind it), or closes it
## back to the settings
func _open_licenses(on: bool) -> void:
	_play("click")
	if on:
		_fill_licenses()
		# Between the counter row and the bottom dock area, as tall as the phone allows
		var top := top_pad() + 250.0
		_anchor(licenses_panel, Vector4(0.5, 0, 0.5, 1), Vector4(-450, top, 450, -110))
		licenses_scroll.scroll_vertical = 0
	settings_root.visible = not on
	licenses_root.visible = on


## PRIVACY alone in the middle, or PRIVACY and AD CHOICES side by side where Google's consent SDK
## says the player must be able to change their choice
func _layout_settings_row() -> void:
	var two := Ads.privacy_options_required()
	btn_ad_choices.visible = two
	var y := 712.0 + SETTINGS_LANG_H
	var w := 340.0
	if two:
		btn_privacy.position = Vector2(420 - 20 - w, y)
		btn_ad_choices.position = Vector2(420 + 20, y)
	else:
		btn_privacy.position = Vector2(420 - w / 2.0, y)


func _open_settings(on: bool) -> void:
	_play("click")
	if on:
		_layout_settings_row()
		_refresh_notify_button()
	settings_root.visible = on


# ----------------------------------------------------------------- UI kit (pack 44)
## One shared set of parts for every menu window (2026-12-15): kit_panel, kit_title_plate, kit_card*,
## kit_button_* and kit tiles/icons. All words are written by the game in its own font; the art
## carries none. Parts stretch as nine-patches, so their corners and the panel's waterline keep shape.

## Room kept under a full screen's last line, above the gesture bar
const FIT_BOTTOM := 70.0


## Lays a full screen's box (1080x1700, title title_y into it, last line ending content_end) into
## the room between the counter row and the bottom, the rule shared by DAILY and WORLDS:
## - short phones: as fit_under_counters (moved down under the counters, drawn smaller if needed)
## - taller phones: the spare height first opens the screen's own gaps (gaps: the most each may
##   take, in order; the screen decides where each goes), then what is left is split above and
##   below so the whole screen sits centred in its room, never an empty band at the bottom.
## Returns the height each gap got.
func fit_box(box: Control, title_y: float, content_end: float, gaps: Array) -> Array:
	var vh := get_viewport().get_visible_rect().size.y
	var start := 56.0 + top_pad() + 90.0 + 10.0
	var bottom := vh - bottom_pad() - FIT_BOTTOM
	var need := content_end - title_y
	var room := bottom - start
	var out := []
	for g in gaps:
		out.append(0.0)
	var k := 1.0
	var box_top := start - title_y
	if room < need:
		k = clampf(room / need, 0.8, 1.0)
		box_top = start - title_y * k
	else:
		var spare := room - need
		var total := 0.0
		for g in gaps:
			total += float(g)
		var give := minf(spare, total)
		for i in gaps.size():
			out[i] = float(gaps[i]) * give / maxf(total, 1.0)
		box_top += (spare - give) / 2.0
	box.pivot_offset = Vector2(540, 0)
	box.scale = Vector2(k, k)
	box.offset_top = box_top - vh / 2.0
	box.offset_bottom = box.offset_top + 1700.0
	return out


## A counter pill (kit_counter_pill): the icon and number inside, the art's round + on the right
func _counter_pill() -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxTexture.new()
	sb.texture = Art.tex("kit_counter_pill")
	sb.texture_margin_left = 55
	sb.texture_margin_right = 110
	sb.texture_margin_top = 40
	sb.texture_margin_bottom = 40
	# The cream part runs from x 15 to 305 of the 420 px art and the round + takes the rest: the
	# icon and number keep clear of both ends, and the pill grows with the number
	sb.content_margin_left = 24
	sb.content_margin_right = 128
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.custom_minimum_size = Vector2(0, 100)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(row)
	pc.set_meta("row", row)
	return pc


## A kit picture as a nine-patch (margins: left, top, right, bottom in the picture's pixels)
func kit_nine(id: String, m: Vector4) -> Control:
	var tex := Art.tex(id)
	if tex == null:
		var p := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#f7e4c3")
		sb.set_corner_radius_all(40)
		sb.set_border_width_all(7)
		sb.border_color = TEXT_DARK
		p.add_theme_stylebox_override("panel", sb)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return p
	var n := NinePatchRect.new()
	n.texture = tex
	n.patch_margin_left = int(m.x)
	n.patch_margin_top = int(m.y)
	n.patch_margin_right = int(m.z)
	n.patch_margin_bottom = int(m.w)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


## The popup window: cream inside, teal rim, waterline and pebbles along the bottom
func kit_panel() -> Control:
	return kit_nine("kit_panel", Vector4(110, 110, 110, 190))


## A list card: "" (normal), "selected" (gold rim) or "done" (muted)
func kit_card(state := "") -> Control:
	return kit_nine("kit_card" + ("_" + state if state != "" else ""), Vector4(60, 60, 60, 60))


## A wide button: "primary" (green), "secondary" (teal), "pay" (gold) or "off"; text may be "".
## Small buttons draw the art at its own height and scale it down, so the rounded ends keep shape.
func kit_button(kind: String, text: String, w: float, h: float, font := 0) -> Control:
	var b := Control.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.custom_minimum_size = Vector2(w, h)
	b.size = Vector2(w, h)
	b.pivot_offset = Vector2(w, h) / 2.0
	var k := minf(1.0, h / 200.0)
	var face := kit_nine("kit_button_" + kind, Vector4(90, 80, 90, 90))
	face.position = Vector2.ZERO
	face.size = Vector2(w, h) / k
	face.scale = Vector2(k, k)
	b.add_child(face)
	b.resized.connect(func() -> void: face.size = b.size / k)
	if text != "":
		var l := _label(font if font > 0 else int(h * 0.42), Color.WHITE if kind != "off" else Color("#f4efe6"))
		l.text = text
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.offset_bottom = -h * 0.06
		b.add_child(l)
		b.set_meta("label", l)
	return b


## The title plate that sits across a panel's top edge, with the title written on it
func kit_plate(text: String, w := 640.0, h := 150.0) -> Control:
	var p := kit_nine("kit_title_plate", Vector4(80, 60, 80, 60))
	p.custom_minimum_size = Vector2(w, h)
	p.size = Vector2(w, h)
	# Big title words, shrunk only when a long title would touch the plate's round ends
	var fs := int(h * 0.56)
	var l := _label(fs, Color.WHITE)
	var f: Font = l.get_theme_font("font")
	while fs > 30 and f.get_string_size(Loc.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - 110.0:
		fs -= 2
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_constant_override("outline_size", maxi(8, fs / 6))
	l.text = text
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_bottom = -h * 0.05
	p.add_child(l)
	p.set_meta("label", l)
	return p


## Puts a title plate centred across the top edge of a panel of width w
func kit_title(panel: Control, text: String, w: float, max_w := 640.0) -> Control:
	var pw := minf(w - 120.0, max_w)
	var plate := kit_plate(text, pw, 150.0)
	plate.position = Vector2((w - pw) / 2.0, -75.0)
	panel.add_child(plate)
	return plate


# ================================================================= map cards

const MAP_CARD_W := 700.0
const MAP_CARD_H := 1000.0
const MAP_SPACING := 780.0
## Picture on a map card: the map's own background art, cropped from the 1080x1920 scene
const MAP_PIC := Vector2(640, 760)
const MAP_CROP_TOP := 380.0
const MAP_LOCKED_TINT := Color(0.36, 0.32, 0.44)
const MAP_SWIPE := 110.0
## The map level row on a map card: badge, skips bar, flag
const MAP_STAR_BAR := Vector2(440, 40)
const MAP_LEVEL_BADGE := 84.0
const MAP_LEVEL_ROW_W := 84.0 - 14.0 + 440.0 + 30.0


## The map screen: one big card per map in a row the player swipes through. A card shows the map's
## picture, name and best score; a locked map is dimmed with a padlock and the big button below
## shows UNLOCK and its price (PLAY once it is open). The world behind switches with the card.
## Art (all optional, placeholders until then): ui_card_map (card frame), map_card_<id> (picture).
func _build_maps() -> void:
	maps_root = _full(Control.new())
	ready_root.add_child(maps_root)
	_menu_shade(maps_root, 0.45, 0.6)
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(box, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-540, -850, 540, 850))
	maps_root.add_child(box)
	maps_box = box
	maps_title = _label(84, Color.WHITE)
	maps_title.text = "WORLDS"
	_anchor(maps_title, Vector4(0, 0, 1, 0), Vector4(0, 60, 0, 170))
	box.add_child(maps_title)

	maps_strip = Control.new()
	maps_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(maps_strip, Vector4(0, 0, 1, 0), Vector4(0, 210, 0, 210 + MAP_CARD_H))
	maps_strip.pivot_offset = Vector2(540, MAP_CARD_H / 2.0)
	box.add_child(maps_strip)
	map_cards.clear()
	for t in Themes.all():
		var card := _map_card(t)
		maps_strip.add_child(card)
		map_cards.append(card)

	# Where you are in the row: small dots, the current one bigger and gold
	var dots := HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", 22)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(dots, Vector4(0, 0, 1, 0), Vector4(0, 1235, 0, 1275))
	box.add_child(dots)
	map_dots.clear()
	for i in Themes.all().size():
		var d := Control.new()
		d.custom_minimum_size = Vector2(26, 26)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.set_meta("on", false)
		d.draw.connect(func() -> void:
			var on := bool(d.get_meta("on"))
			var r := 13.0 if on else 8.0
			d.draw_circle(d.size / 2.0, r + 3.0, TEXT_DARK)
			d.draw_circle(d.size / 2.0, r, GOLD if on else Color(1, 1, 1, 0.7)))
		dots.add_child(d)
		map_dots.append(d)

	map_prev = _button("ui_button_next", "<", 110)
	if map_prev is TextureRect:
		(map_prev as TextureRect).flip_h = true
	_anchor(map_prev, Vector4(0.5, 0, 0.5, 0), Vector4(-530, 600, -420, 710))
	box.add_child(map_prev)
	map_next = _button("ui_button_next", ">", 110)
	_anchor(map_next, Vector4(0.5, 0, 0.5, 0), Vector4(420, 600, 530, 710))
	box.add_child(map_next)

	map_play = _wide_button("ui_button_play_wide", "PLAY", Color("#57cc99"), 620, 210)
	_anchor(map_play, Vector4(0.5, 0, 0.5, 0), Vector4(-310, 1320, 310, 1530))
	box.add_child(map_play)
	var buy := _buy_button()
	map_buy = buy[0]
	map_buy_price = buy[1]
	_anchor(map_buy, Vector4(0.5, 0, 0.5, 0), Vector4(-310, 1320, 310, 1530))
	box.add_child(map_buy)

	# Back arrow: its own art when it arrives (ui_button_back), else the flipped "next" button
	var has_back := Art.tex("ui_button_back") != null
	map_back = _button("ui_button_back" if has_back else "ui_button_next", "<", 130)
	if map_back is TextureRect and not has_back:
		(map_back as TextureRect).flip_h = true
	var pad := top_pad()
	_anchor(map_back, Vector4(0, 0, 0, 0), Vector4(45, 40 + pad, 175, 170 + pad))
	maps_root.add_child(map_back)
	map_scroll = float(theme_index)
	_layout_maps()
	_refresh_maps()


# ================================================================= creature album

## The album screen (scripts/album_screen.gd): one page per map, its creature cards, a big card view.
func _build_album() -> void:
	album_root = AlbumScreen.new()
	album_root.main = self
	ready_root.add_child(album_root)
	album_root.build()
	album_root.closed.connect(func() -> void:
		_refresh_menu_marks()
		_play("click")
		_show_screen("menu"))


## The mastery screen (scripts/mastery_screen.gd): one throwable's looks, level and progress.
func _build_mastery() -> void:
	mastery_root = MasteryScreen.new()
	mastery_root.main = self
	ready_root.add_child(mastery_root)
	mastery_root.build()
	mastery_root.closed.connect(func() -> void:
		_play("click")
		# A look picked on the mastery screen shows on the waiting stone and its ghost at once
		if stone and stone.art_id != _look(String(thr["id"])):
			_setup_look(stone, thr)
		_refresh_ghost()
		_show_screen("menu"))


func _open_mastery() -> void:
	mastery_root.open(throwable_index)
	_show_screen("mastery")


## The card's mastery row: 5 pips with the reached levels filled, a thin bar to the next level under
## them; a MASTER badge in their place at level 5. Hidden on a throwable not bought yet.
func _build_mastery_row(card: Control) -> void:
	mastery_row = Control.new()
	mastery_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(mastery_row, Vector4(0, 0, 1, 0), Vector4(0, 286, 0, 352))
	mastery_row.set_meta("lv", 0)
	mastery_row.set_meta("frac", 0.0)
	mastery_row.draw.connect(_draw_mastery_row)
	card.add_child(mastery_row)


func _draw_mastery_row() -> void:
	var c := mastery_row
	var lv := int(c.get_meta("lv"))
	var w := c.size.x
	# Textures drawn here must outlive this call (a texture freed right after its draw call renders
	# white), so the row keeps them
	if not c.has_meta("keep"):
		c.set_meta("keep", ["ui_mastery_master_badge", "ui_mastery_master_badge_blank", "ui_mastery_pip_full", "ui_mastery_pip_empty",
			"ui_mastery_bar_frame", "ui_mastery_bar_fill"].map(func(n: String) -> Texture2D: return Art.tex(n)))
	if lv >= Mastery.MAX:
		var badge := Art.tex("ui_mastery_master_badge")
		var blank := Art.tex("ui_mastery_master_badge_blank") if Loc.lang != "en" else null
		var r := Rect2(w / 2.0 - 120, 0, 240, 62)
		c.set_meta("fit_block", r)
		if blank:
			# Other languages: the ribbon without its word (art pack 51), the word in the game font
			# between the leaves (x 120..392, y 40..124 of the 512x160 picture)
			var bsz := Vector2(blank.get_width(), blank.get_height())
			var bk := minf(r.size.x / bsz.x, r.size.y / bsz.y)
			var br := Rect2(r.get_center() - bsz * bk / 2.0, bsz * bk)
			c.draw_texture_rect(blank, br, false)
			var gf := load(Loc.GAME_FONT) as Font
			var word := Loc.t("MASTER")
			var room := Rect2(br.position + Vector2(120, 40) * bk, Vector2(272, 84) * bk)
			var bfs := 30
			while bfs > 14 and gf.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x > room.size.x:
				bfs -= 1
			var bw := gf.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x
			var span := Loc.ink_span(word, bfs)
			var base := Vector2(room.get_center().x - bw / 2.0, room.get_center().y - (span.x + span.y) / 2.0)
			c.draw_string_outline(gf, base, word, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, 7, TEXT_DARK)
			c.draw_string(gf, base, word, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, Color.WHITE)
		elif badge:
			var sz := Vector2(badge.get_width(), badge.get_height())
			var k := minf(r.size.x / sz.x, r.size.y / sz.y)
			c.draw_texture_rect(badge, Rect2(r.get_center() - sz * k / 2.0, sz * k), false)
		else:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("#e76f51")
			sb.border_color = TEXT_DARK
			sb.set_border_width_all(5)
			sb.set_corner_radius_all(26)
			c.draw_style_box(sb, r)
			var f: Font = ThemeDB.fallback_font if mastery_row.get_theme_default_font() == null else mastery_row.get_theme_default_font()
			var fs := 38
			var mw := Loc.t("MASTER")
			var tw := f.get_string_size(mw, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			c.draw_string_outline(f, Vector2(w / 2.0 - tw / 2.0, 45), mw, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, TEXT_DARK)
			c.draw_string(f, Vector2(w / 2.0 - tw / 2.0, 45), mw, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		return
	var full := Art.tex("ui_mastery_pip_full")
	var empty := Art.tex("ui_mastery_pip_empty")
	var pip := 34.0
	var gap := 14.0
	var x0 := w / 2.0 - (5 * pip + 4 * gap) / 2.0
	# What tests/screen_fit.gd treats as a picture: no text may run into the pips
	c.set_meta("fit_block", Rect2(x0, 2, 5 * pip + 4 * gap, pip))
	for i in Mastery.MAX:
		var r := Rect2(x0 + i * (pip + gap), 2, pip, pip)
		var on := i < lv
		var t: Texture2D = full if on else empty
		if t:
			c.draw_texture_rect(t, r, false)
		else:
			c.draw_circle(r.get_center(), pip / 2.0, TEXT_DARK)
			c.draw_circle(r.get_center(), pip / 2.0 - 5.0, Color("#57cc99") if on else Color(1, 1, 1, 0.75))
	# Thin bar to the next level
	var bar := Rect2(w / 2.0 - 120, 46, 240, 14)
	var frame := Art.tex("ui_mastery_bar_frame")
	var fill := Art.tex("ui_mastery_bar_fill")
	var frac := float(c.get_meta("frac"))
	if frame:
		c.draw_texture_rect(frame, bar, false)
	else:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(TEXT_DARK, 0.25)
		sb.set_corner_radius_all(7)
		c.draw_style_box(sb, bar)
	if frac > 0.0:
		var fr := Rect2(bar.position, Vector2(maxf(bar.size.y, bar.size.x * frac), bar.size.y))
		if fill:
			c.draw_texture_rect_region(fill, fr, Rect2(0, 0, fill.get_width() * fr.size.x / bar.size.x, fill.get_height()))
		else:
			var sb2 := StyleBoxFlat.new()
			sb2.bg_color = Color("#57cc99")
			sb2.set_corner_radius_all(7)
			c.draw_style_box(sb2, fr)


## The card shows the throwable's current look and its mastery row
func _refresh_mastery_card() -> void:
	if mastery_row == null:
		return
	var tid := String(thr["id"])
	var per := int(progress.throwable_perfects.get(tid, 0))
	mastery_row.visible = is_owned(thr)
	mastery_row.set_meta("lv", Mastery.level(per))
	mastery_row.set_meta("frac", Mastery.frac(per))
	mastery_row.queue_redraw()
	if stone_img and (stone_tween == null or not stone_tween.is_running()):
		stone_img.texture = drawn_tex(Art.tex(_look(tid)))


## Menu top row (SHOP button + diamond/gold counter): on 16:9 it stays at the very top (the logo
## needs the room); on taller phones it comes down a little, and always clears a notch
func menu_top_y() -> float:
	var h := get_viewport().get_visible_rect().size.y
	var inset := top_pad() - TOP_PAD
	return 56.0 + maxf(inset, clampf((h - 1920.0) * 0.3, 0.0, MENU_TOP_DROP_MAX))


const MENU_TOP_DROP_MAX := 130.0
## Extra height on tall phones used to open the gaps between the menu's parts (at most this);
## the rest centres the menu between the top row and the bottom
const MENU_SPREAD_MAX := 300.0
const MENU_BOTTOM_MARGIN := 80.0
## The bottom dock (layout A): height of one section (icon + name) and its lift off the edge
const DOCK_H := 230.0
const DOCK_LIFT := 170.0
const DOCK_SIDE := 48.0
const DOCK_ICON := 150.0


## The menu box sits under the top row; on tall phones every part moves down by its share of the
## spare height (more the lower it sits), so the gaps open evenly instead of an empty band at the
## bottom. 16:9 phones keep the original centred layout.
func _layout_menu() -> void:
	if menu_box == null:
		return
	var h := get_viewport().get_visible_rect().size.y
	var top_y := menu_top_y()
	btn_settings.offset_top = top_y - 15.0
	btn_settings.offset_bottom = top_y + 105.0
	var dock_lift := DOCK_LIFT + bottom_pad()
	menu_dock.offset_top = -DOCK_H - dock_lift
	menu_dock.offset_bottom = -dock_lift
	if screen == "menu" and gold_root:
		gold_root.offset_top = top_y
		gold_root.offset_bottom = top_y + 90.0
	# The logo (70 px into the box) starts 40 px under the top row
	var box_top := maxf(top_y + 90.0 + 40.0 - 70.0, (h - 1700.0) / 2.0)
	var avail := h - box_top - MENU_BOTTOM_MARGIN
	var spread := clampf(avail - 1700.0, 0.0, MENU_SPREAD_MAX * 0.8)
	box_top += maxf(avail - 1700.0 - spread, 0.0) / 2.0
	menu_box.anchor_top = 0.0
	menu_box.anchor_bottom = 0.0
	menu_box.offset_top = box_top
	menu_box.offset_bottom = box_top + 1700.0 + spread
	for c in menu_base:
		var b: Vector2 = menu_base[c]
		var sh := spread * clampf(b.x / 1700.0, 0.0, 1.0)
		(c as Control).offset_top = b.x + sh
		(c as Control).offset_bottom = b.y + sh


## The SHOP (scripts/shop_screen.gd): NO ADS, diamond packs, free diamonds for an ad, gold for
## diamonds. Purchases through scripts/store.gd, the free diamond's ad through scripts/ads.gd.
func _build_shop() -> void:
	shop_root = ShopScreen.new()
	shop_root.main = self
	ready_root.add_child(shop_root)
	shop_root.build()
	shop_root.visible = false
	shop_root.closed.connect(func() -> void:
		_play("click")
		_save()
		_show_screen(shop_return))


## Ads (consent form first where the law needs it) and the store start once the game is up.
## Tests and recorded runs keep the stubs quiet the same way (they never show anything).
func _start_services() -> void:
	# Ads load one at a time; during a run only CONTINUE's ad may load (smooth play on weak phones)
	Ads.start(get_tree(), func() -> bool: return screen == "play" and state != State.RESULT)
	Store.changed = func() -> void:
		if is_instance_valid(shop_root) and shop_root.visible:
			shop_root.refresh()
	Store.start(get_tree(), _store_grant)
	Notify.start()
	_reminders_opened()


# ----------------------------------------------------------------- reminders (notifications)
## Planning lives in scripts/reminders.gd, sending in scripts/notify.gd. Here: the game's side.

## The game opened (launch, back from the background): whatever was planned is cancelled (the
## player is here), the lines already shown are remembered, and the hour is noted
func _reminders_opened() -> void:
	if demo or autoplay:
		return
	Notify.cancel(reminders.settle(Time.get_unix_time_from_system()))
	reminders.note_open(int(Time.get_time_dict_from_system()["hour"]))
	_save()


## Going to the background or closing: plans the next days' lines (nothing without the switch on
## and the phone's permission)
func _plan_reminders() -> void:
	if demo or autoplay:
		return
	Notify.cancel(reminders.settle(Time.get_unix_time_from_system()))
	if reminders.enabled and Notify.has_permission():
		var now := Time.get_unix_time_from_system()
		for n in reminders.plan(_reminder_facts()):
			Notify.schedule(int(n["id"]), int(round(float(n["at"]) - now)), String(n["title"]), String(n["body"]))
	_save()


## What is true now, for the lines (scripts/reminders.gd plan)
func _reminder_facts() -> Dictionary:
	day_guard.update_now()
	var gift: Dictionary = dia.login_today()
	var last: Dictionary = Themes.all()[map_selected]
	if not is_map_owned(last):
		last = Themes.all()[0]
	return {
		"now": Time.get_unix_time_from_system(),
		"bias": DayGuardScript.system_bias(),
		"to_next": _seconds_to_next_day(),
		"gift_day": int(gift["day"]),
		"gift_dia": int(gift.get("dia", 0)),
		"unlock": _affordable_unlock(),
		"best": overall_best,
		"best_text": _thousands(overall_best),
		"last_map": String(last["name"]),
		"diamonds": ShopScript.AD_PER_DAY > 0,
	}


## The cheapest locked map (or else stone) the gold already pays for, by name ("" if none)
func _affordable_unlock() -> String:
	for list in [Themes.all(), Throwables.all()]:
		var pick := {}
		for t in list:
			var price := int(t.get("price", 0))
			if price <= 0 or t.has("dia") or price > gold:
				continue
			var mine: bool = owned_maps.has(String(t["id"])) if list == Themes.all() else owned.has(String(t["id"]))
			if not mine and (pick.is_empty() or price < int(pick["price"])):
				pick = t
		if not pick.is_empty():
			return String(pick["name"])
	return ""


## After the second daily gift: the phone's permission question, once
func _maybe_ask_reminders() -> void:
	if demo or autoplay or not reminders.should_ask():
		return
	reminders.asked = true
	_save()
	Notify.ask_permission(func(_granted: bool) -> void:
		_refresh_notify_button())


## SETTINGS switch: off <-> on. Turning it on asks the phone the first time; after a "no" the
## phone's own settings page for the game opens (the game never asks twice)
func _toggle_reminders() -> void:
	_play("click")
	if reminders.enabled and (Notify.has_permission() or not reminders.asked):
		reminders.enabled = false
	elif not Notify.has_permission():
		reminders.enabled = true
		if reminders.asked:
			Notify.open_settings()
		else:
			reminders.asked = true
			Notify.ask_permission(func(_granted: bool) -> void:
				_refresh_notify_button())
	else:
		reminders.enabled = true
	_save()
	_refresh_notify_button()


## The switch shows ON only when reminders can really come (switch on and permission given, or
## not asked yet: then the question comes with the second gift)
func _notify_shown_on() -> bool:
	return reminders.enabled and (Notify.has_permission() or not reminders.asked)


func _refresh_notify_button() -> void:
	if btn_notify == null:
		return
	var on := _notify_shown_on()
	var tex := Art.tex(_audio_art("notify", on))
	if btn_notify is TextureRect and tex:
		(btn_notify as TextureRect).texture = tex
	else:
		btn_notify.set_meta("on", on)
		btn_notify.queue_redraw()


## Every store purchase is delivered here, once per purchase token (scripts/shop.gd grant): the
## reward is saved before the store is told it may consume / acknowledge it.
func _store_grant(product_id: String, token: String) -> bool:
	if demo or autoplay:
		return false
	var ok: bool = shop.grant(product_id, token, dia)
	if ok:
		_save()
		# A purchase that arrives outside the shop's own flow (a pending payment completed, a
		# restore) still shows on the counter
		get_tree().create_timer(1.0).timeout.connect(_count_dia)
	return ok


## The game over card closes (HOME, RETRY, Android back). On some closes an interstitial shows
## first (scripts/ad_rules.gd decides; never with NO ADS); the card waits under it, then goes on.
func _leave_result(to_home: bool) -> void:
	if ad_busy:
		return
	var go := func() -> void:
		ad_busy = false
		if state != State.RESULT:
			return
		if to_home:
			if adaptive_on:
				adaptive.on_quit()
			_go_home()
		else:
			if adaptive_on:
				adaptive.on_retry(Time.get_unix_time_from_system())
			_reset()
	var now := Time.get_unix_time_from_system()
	ad_rules.note_full_screen(maxf(ad_rules.last_full_at, Ads.last_full_screen_at))
	if not (demo or autoplay) and shop.interstitials_allowed() and Ads.interstitial_ready() \
			and ad_rules.should_show(_today(), now, result_new_best):
		ad_busy = true
		Ads.show_interstitial(get_tree(), func(shown: bool) -> void:
			if shown:
				ad_rules.note_interstitial(_today(), Time.get_unix_time_from_system())
				_save()
			go.call())
		return
	go.call()


func _open_shop() -> void:
	shop_return = "maps" if screen == "maps" else "menu"
	shop_root.open()
	_show_screen("shop")


## The missions screen (scripts/missions_screen.gd): rank, today's 3 missions, swaps.
func _build_missions() -> void:
	missions_root = MissionsScreen.new()
	missions_root.main = self
	ready_root.add_child(missions_root)
	missions_root.build()
	missions_root.closed.connect(func() -> void:
		_play("click")
		missions.mark_auto_opened(_today())
		_save()
		_show_screen("menu"))


## Today for everything daily (login gift, free diamond ads, missions, ad caps): the local date of
## the day guard's own clock, which moving the phone's date back and forth cannot replay
## (scripts/day_guard.gd). Tests can set it with --day=.
func _today() -> String:
	if day_override != "":
		return day_override
	if net_time != null and net_time.pending and day_guard.day != "":
		return day_guard.day
	return day_guard.update_now(_net_wall())


func _net_wall() -> float:
	if net_time == null:
		return -1.0
	return net_time.now_estimate(DayGuardScript.system_boot_s(), Time.get_ticks_msec() / 1000.0)


## Starts the internet time check at launch (not in tests, demos or a headless run)
func _start_net_time() -> void:
	if demo or autoplay or day_override != "" or "--no-net-time" in OS.get_cmdline_user_args() \
			or DisplayServer.get_name() == "headless":
		return
	net_time = NetTimeScript.new()
	add_child(net_time)
	# The answer (or no answer) decides the day: refresh what waited for it
	net_time.done.connect(func(_ok: bool) -> void:
		_refresh_missions_day()
		if screen == "menu":
			_maybe_auto_open_missions())
	net_time.check()


## Seconds until the next daily reset (phone clock), for the countdown labels
func _seconds_to_next_day() -> float:
	if day_override != "":
		var t := Time.get_time_dict_from_system()
		return 86400.0 - (int(t["hour"]) * 3600 + int(t["minute"]) * 60 + int(t["second"]))
	day_guard.update_now()
	return day_guard.seconds_to_next_day_now()


## What the missions may ask for: owned throwables and maps, mechanics the player has done once
func _mission_ctx() -> Dictionary:
	# Only what the player really unlocked (never the "everything open" of demo/autoplay runs)
	var thrs := []
	for t in Throwables.all():
		if (int(t.get("price", 0)) <= 0 and not t.has("dia")) or owned.has(String(t["id"])):
			thrs.append(t["id"])
	var maps := []
	for t in Themes.all():
		if int(t.get("price", 0)) <= 0 or owned_maps.has(String(t["id"])):
			maps.append(t["id"])
	var tot: Dictionary = progress.totals
	var mastery := {}
	for id in thrs:
		mastery[id] = progress.mastery_level(String(id))
	return {"throwables": thrs, "maps": maps, "mastery": mastery,
		"met": {"fly": int(tot.get("flights", 0)) > 0, "rush": int(tot.get("rush_clears", 0)) > 0}}


func _refresh_missions_day() -> void:
	var changed: bool = missions.ensure_day(_today(), _mission_ctx())
	# Rewards the player left uncollected yesterday are paid now (also when the new day began at a
	# run's start), and a finished DIAMOND mission's diamonds
	if missions.auto_dia > 0:
		dia.add(missions.auto_dia)
		missions.auto_dia = 0
		_count_dia()
		changed = true
	if missions.auto_granted > 0:
		gold += missions.auto_granted
		missions.auto_granted = 0
		_count_gold(0.8)
		changed = true
	if changed:
		_save()
	_refresh_menu_marks()


func _open_missions() -> void:
	_refresh_missions_day()
	missions_root.open()
	_show_screen("missions")


## First-time teaching lines: the first time a callout shows, this short line sits under its word
const TEACH_LINES := {
	"LONG!": "wait for it",
	"QUICK!": "tap sooner",
	"FLY": "PERFECTs fill it",
}


## Menu buttons that pulse gently until their screen is first opened: screen -> its button
func _unopened_buttons() -> Dictionary:
	return {"maps": btn_maps, "missions": btn_missions, "album": btn_album, "mastery": mastery_row}


## A gentle beat on each menu button whose screen the player has not opened yet (no words)
func _pulse_unopened() -> void:
	if screen != "menu" or state != State.READY or not first_game_done or demo or autoplay:
		return
	var buttons := _unopened_buttons()
	for which in buttons:
		if guide_seen.has("opened_" + which):
			continue
		var c: Control = buttons[which]
		if c == mastery_row and not mastery_row.is_visible_in_tree():
			continue
		if c.pivot_offset == Vector2.ZERO:
			c.pivot_offset = c.size / 2.0
		# A short swell every 1.6 s, resting in between
		var k := fmod(ui_time, 1.6) / 1.6
		c.scale = Vector2.ONE * (1.0 + 0.09 * maxf(0.0, sin(k * TAU * 2.0)) * float(k < 0.25))


## The one line a screen shows on its first open, in place of its title, then the title comes back
const SCREEN_HINTS := {
	"maps": "skip far here to level up",
	"mastery": "PERFECTs evolve your stone",
}


func _maybe_screen_hint(which: String) -> void:
	var key := "hint_" + which
	if demo or autoplay or not SCREEN_HINTS.has(which) or guide_seen.has(key):
		return
	var head: Label = maps_title if which == "maps" else mastery_root.get("head_label")
	if head == null:
		return
	guide_seen[key] = true
	_save()
	var hint := _label(50, GOLD)
	hint.text = String(SCREEN_HINTS[which])
	hint.set("english", hint.text)
	hint.set("slack", 1.3)
	hint.anchor_left = head.anchor_left
	hint.anchor_right = head.anchor_right
	hint.anchor_top = head.anchor_top
	hint.anchor_bottom = head.anchor_bottom
	hint.offset_left = head.offset_left + 20
	hint.offset_right = head.offset_right - 20
	hint.offset_top = head.offset_top
	hint.offset_bottom = head.offset_bottom
	hint.modulate.a = 0.0
	head.get_parent().add_child(hint)
	var tw := create_tween()
	tw.tween_interval(0.4)
	tw.tween_property(head, "modulate:a", 0.0, 0.25)
	tw.tween_property(hint, "modulate:a", 1.0, 0.25)
	tw.tween_interval(3.2)
	tw.tween_property(hint, "modulate:a", 0.0, 0.3)
	tw.tween_property(head, "modulate:a", 1.0, 0.3)
	tw.tween_callback(hint.queue_free)


## The teaching line for a callout the first time it shows ("" after that, and in test runs)
func _teach_line(key: String) -> String:
	if demo or autoplay or not TEACH_LINES.has(key) or guide_seen.has(key):
		return ""
	guide_seen[key] = true
	return String(TEACH_LINES[key])


## A first-time line alone (wind, RUSH and the FLY gauge have their own tags for the word)
func _teach_chip(key: String) -> void:
	var t := _teach_line(key)
	if t != "":
		_event("", Color.WHITE, PRIO_RHYTHM, t)


## The first menu visit of a day opens the missions by themselves (not before the very first run)
func _maybe_auto_open_missions() -> void:
	if demo or autoplay or not first_game_done or screen != "menu" or state != State.READY or login_open:
		return
	# The day's login gift comes first; closing it opens the missions (one flow)
	if dia.can_claim_login(_today()) and not login_snoozed:
		_open_login()
		return
	if missions.should_auto_open(_today()):
		_open_missions()


## SWAP on a mission card: the day's first is free, then it costs gold
func _try_swap_mission(i: int, button: Control) -> void:
	if not missions.can_swap(i):
		return
	var price: int = missions.swap_price()
	if gold < price:
		_play("error", 1.0, -4.0)
		missions_root.shake(button)
		return
	if not missions.swap(i, _mission_ctx()):
		_play("error", 1.0, -4.0)
		missions_root.shake(button)
		return
	gold -= price
	shown_gold = gold
	gold_label.text = Num.fmt(gold)
	_save()
	_play("swap", 1.0, -3.0)
	missions_root.refresh()
	missions_root.pop(i)


## During a real run: missions the run has just finished say GOAL! once (in the PERFECT style)
## The run's numbers the missions count (see Missions.STATS)
func _mission_stats() -> Dictionary:
	return {"meters": int(maxf(0.0, stone.position.x - START_POS.x) / PX_PER_METER), "score": score,
		"perfects": perfects, "streak": best_combo_run, "flights": flights, "rush_clears": rush_clears,
		"skips": skips, "x5_skips": x5_skips, "clean_start": clean_start, "creatures": creatures_run}


func _mission_tick() -> void:
	if missions.on_stats(_mission_stats()) > 0:
		if is_instance_valid(event_chip) and ui_time - event_born < 0.6:
			# Another word is showing: GOAL! follows it instead of cutting it off
			get_tree().create_timer(0.7).timeout.connect(func() -> void:
				if state == State.FLYING:
					_event("GOAL!", GOLD, PRIO_BEST)
					_play("mission", 1.0, -5.0))
		else:
			_event("GOAL!", GOLD, PRIO_BEST)
			_play("mission", 1.0, -5.0)


## The game over line of the missions: ONE line saying how many finished in this run ("GOAL",
## "GOAL x2"), with no gold: their gold waits for COLLECT on the missions screen.
func _mission_lines(lines: Array) -> Array:
	var goal_n := 0
	for l in lines:
		if l["label"] == "GOAL":
			goal_n += 1
	if goal_n == 0:
		return []
	return [{"label": Loc.t("GOAL") + ("  x%d" % goal_n if goal_n > 1 else ""), "count": 0, "gold": 0, "no_gold": true}]


## COLLECT on a finished mission (i >= 0), the all-3 bonus (i = -1) or the DIAMOND mission (i = -2,
## its diamonds fly to the diamond counter). For the others the gold flies from the
## button into the counter, which counts up; a rank reached on this tap pays its gold with it
func _collect_mission(i: int, button: Control) -> void:
	if i == -2:
		# The DIAMOND mission: its diamonds fly to the diamond counter
		var dn2: int = missions.collect_long()
		if dn2 <= 0:
			return
		dia.add(dn2)
		Analytics.log_event("mission_collect", {"kind": "diamond"})
		_fly_diamonds(dn2, button.get_global_rect().get_center())
		_save()
		_play("mission", 1.0, -4.0)
		missions_root.refresh()
		_refresh_menu_marks()
		return
	var g := 0
	var rank_up := 0
	if i < 0:
		g = missions.collect_bonus()
	else:
		var got: Dictionary = missions.collect(i)
		g = int(got["gold"])
		rank_up = int(got.get("rank_up", 0))
	if g <= 0:
		return
	gold += g
	Analytics.log_event("mission_collect", {"kind": "daily"})
	# Every 5th rank also brings diamonds
	var dn := Diamonds.for_rank(rank_up)
	if dn > 0:
		dia.add(dn)
		_fly_diamonds(dn, button.get_global_rect().get_center())
	_save()
	_play("level_up" if rank_up > 0 else "mission", 1.0, -4.0)
	_fly_coins(g, 0.5, button.get_global_rect().get_center())
	get_tree().create_timer(0.35).timeout.connect(_gold_arrives)
	missions_root.refresh()
	_refresh_menu_marks()


## An album reward (a rarity's, or the whole map's when tier is ""), collected on its album page:
## coins and diamonds fly from the button to the counters
func _collect_album_tier(map_id: String, tier: String, button: Control) -> void:
	var r: Dictionary = album.collect_map(map_id) if tier == "" else album.collect_tier(map_id, tier)
	var g := int(r["gold"])
	var dn := int(r["diamonds"])
	if g <= 0 and dn <= 0:
		return
	gold += g
	var at := button.get_global_rect().get_center()
	if dn > 0:
		dia.add(dn)
		_fly_diamonds(dn, at)
	_save()
	_play("mission", 1.0, -4.0)
	if g > 0:
		_fly_coins(g, 0.5, at)
		get_tree().create_timer(0.35).timeout.connect(_gold_arrives)
	album_root.refill_keep_scroll()
	_refresh_menu_marks()


## Collected coins reach the counter: a clink, and the number counts up
func _gold_arrives() -> void:
	_play("gold", 1.0, -8.0)
	_count_gold(0.6)


func _open_album() -> void:
	album_root.open(String(theme_cfg["id"]))
	_show_screen("album")


## After a landed skip: creatures the stone passed over or under on that hop are counted.
## A first find shows a small NEW! in its rarity color by the creature.
func _album_passes() -> void:
	for o in obstacles:
		if not is_instance_valid(o) or not o.reacted_once or o.has_meta("album_counted"):
			continue
		o.set_meta("album_counted", true)
		if AlbumScript.entry(o.id).is_empty():
			continue
		creatures_run += 1
		if album.passed(o.id, score):
			_album_new_word(o)


func _album_new_word(o: Node2D) -> void:
	var tier := String(AlbumScript.entry(o.id)["tier"])
	var l := _label(58, AlbumScript.COLOR[tier], true)
	l.text = "NEW!"
	l.size = Vector2(320, 90)
	l.pivot_offset = l.size / 2.0
	# Screen space like the other cues. By the time the skip lands the creature is usually already
	# behind the left edge, so the word leans toward it and sits above the PERFECT line
	var ct := get_viewport().get_canvas_transform()
	var sp := ct * stone.position
	var op := ct * o.position
	l.position = Vector2(maxf(20.0, minf(op.x - 160.0, sp.x - 300.0)), maxf(sp.y - 520.0, 440.0))
	l.rotation = -0.06
	hud_root.add_child(l)
	l.scale = Vector2(0.3, 0.3)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.6)
	tw.tween_property(l, "position:y", l.position.y - 40, 0.45)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.45)
	tw.tween_callback(l.queue_free)
	_play("new_card", 1.0, -8.0)


## UNLOCK button: the word, a coin and the price. Returns [button, price label].
func _buy_button() -> Array:
	var b := _wide_button("ui_button_buy_wide", "", GOLD, 620, 210)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_bottom = -12
	b.add_child(row)
	var word := _label(62, Color.WHITE)
	word.text = "UNLOCK"
	# A longer word may use most of the button's side margins, not all of them
	word.set("english", "UNLOCK")
	word.set("slack", 1.35)
	row.add_child(word)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(10, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	var coin := _coin_icon(66)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(coin)
	# Diamond-only throwables ("dia" price) show the diamond in place of the coin
	var gem := _diamond_icon(66)
	gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gem.visible = false
	row.add_child(gem)
	b.set_meta("coin", coin)
	b.set_meta("gem", gem)
	var price := _label(62, Color.WHITE)
	row.add_child(price)
	return [b, price]


## Shows a buy button as ready (enough gold) or faded (not yet), like the throwable one.
## With diamonds = true the price is in diamonds (diamond icon, the diamond count decides).
func _style_buy(b: Control, price_label: Label, price: int, diamonds := false) -> void:
	price_label.text = Num.fmt(price)
	if b.has_meta("gem"):
		(b.get_meta("coin") as Control).visible = not diamonds
		(b.get_meta("gem") as Control).visible = diamonds
	# Five-digit prices: the whole row a little smaller, so it stays inside the button
	var fs := 62 if price < 10000 else 54
	var row := price_label.get_parent() as HBoxContainer
	row.add_theme_constant_override("separation", 14 if price < 10000 else 8)
	for c in row.get_children():
		if c is Label:
			(c as Label).add_theme_font_size_override("font_size", fs)
		elif c is TextureRect:
			c.custom_minimum_size = Vector2(66, 66) if price < 10000 else Vector2(58, 58)
	var can := dia.can_spend(price) if diamonds else gold >= price
	var tex := Art.tex("ui_button_buy_wide" if can else "ui_button_buy_wide_off")
	if b is TextureRect:
		if tex:
			(b as TextureRect).texture = tex
		b.modulate = Color.WHITE if can or tex else Color(0.85, 0.8, 0.72)
	elif b is Panel:
		var sb := (b as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		sb.bg_color = GOLD if can else Color("#d8c9a8")
	price_label.modulate = Color.WHITE if can else Color(1, 1, 1, 0.85)


func _map_card(t: Dictionary) -> Control:
	var tex := Art.tex("ui_card_map")
	var card: Control
	if tex:
		var ci := _image(tex)
		ci.stretch_mode = TextureRect.STRETCH_SCALE
		card = ci
	else:
		var cp := Panel.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color("#f7e4c3")
		csb.set_corner_radius_all(48)
		csb.set_border_width_all(7)
		csb.border_color = TEXT_DARK
		cp.add_theme_stylebox_override("panel", csb)
		card = cp
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size = Vector2(MAP_CARD_W, MAP_CARD_H)
	card.pivot_offset = card.size / 2.0
	card.set_meta("id", String(t["id"]))
	# The picture is filled in when the card first comes near the screen (_layout_maps)
	var pic := Control.new()
	pic.clip_contents = true
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.position = Vector2((MAP_CARD_W - MAP_PIC.x) / 2.0, 30)
	pic.size = MAP_PIC
	card.add_child(pic)
	var frame := Panel.new()
	var fsb := StyleBoxFlat.new()
	fsb.draw_center = false
	fsb.set_border_width_all(6)
	fsb.border_color = TEXT_DARK
	frame.add_theme_stylebox_override("panel", fsb)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.position = pic.position
	frame.size = pic.size
	card.add_child(frame)
	var lock := _lock_icon(230)
	lock.position = pic.position + pic.size / 2.0 - lock.size / 2.0
	lock.rotation = 0.1
	card.add_child(lock)
	# What the map is about, in 1-2 words on the picture's lower edge (scripts/map_mix.gd "tag")
	# with the map's small icon in front of the words once its art is in (art/ui/ui_maptag_<id>.png)
	var tag_row := HBoxContainer.new()
	tag_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tag_row.add_theme_constant_override("separation", 10)
	tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_row.position = Vector2(pic.position.x, pic.position.y + MAP_PIC.y - 78)
	tag_row.size = Vector2(MAP_PIC.x, 72)
	var tag_tex := Art.tex("ui_maptag_" + String(t["id"]))
	if tag_tex:
		var tag_icon := TextureRect.new()
		tag_icon.texture = tag_tex
		tag_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tag_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# (the art is cropped to the drawing: keep its shape, a fixed height)
		var tag_s := tag_tex.get_size()
		var tag_w := minf(150.0, 76.0 * tag_s.x / maxf(1.0, tag_s.y))
		tag_icon.custom_minimum_size = Vector2(tag_w, tag_w * tag_s.y / maxf(1.0, tag_s.x))
		tag_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_row.add_child(tag_icon)
	var tag_l := _label(38, Color.WHITE)
	tag_l.text = String(MapMix.profile(String(t["id"]))["tag"])
	tag_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag_row.add_child(tag_l)
	card.add_child(tag_row)
	card.set_meta("tag", tag_l)
	var name_l := _label(60, TEXT_PANEL, false)
	name_l.text = String(t["name"])
	name_l.position = Vector2(10, 800)
	name_l.size = Vector2(MAP_CARD_W - 20, 90)
	card.add_child(name_l)
	# The map's level: a badge with the level, a bar of the best run's skips toward the next
	# checkpoint ("147 / 150") and a small flag at the bar's end (art pack 33, placeholders until then)
	var lv_row := Control.new()
	lv_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv_row.position = Vector2((MAP_CARD_W - MAP_LEVEL_ROW_W) / 2.0, 880)
	lv_row.size = Vector2(MAP_LEVEL_ROW_W, MAP_LEVEL_BADGE)
	card.add_child(lv_row)
	var bar := Control.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.position = Vector2(MAP_LEVEL_BADGE - 14, (MAP_LEVEL_BADGE - MAP_STAR_BAR.y) / 2.0)
	bar.size = MAP_STAR_BAR
	lv_row.add_child(bar)
	bar.add_child(_level_bar_piece("map_level_bar_track", "missions_bar_back", MAP_STAR_BAR.x))
	var fill := _level_bar_piece("map_level_bar_fill", "missions_bar_fill_gold", MAP_STAR_BAR.x)
	bar.add_child(fill)
	var count_l := _label(26, Color.WHITE)
	count_l.size = MAP_STAR_BAR
	bar.add_child(count_l)
	var flag := _image(Art.tex("map_level_flag"))
	flag.size = Vector2(64, 80)
	# The pole's foot (bottom middle of the art) stands on the bar's round right end
	flag.position = Vector2(bar.position.x + MAP_STAR_BAR.x - 20 - flag.size.x / 2.0, bar.position.y + MAP_STAR_BAR.y / 2.0 - flag.size.y + 4)
	lv_row.add_child(flag)
	var badge := _level_badge()
	lv_row.add_child(badge)
	card.set_meta("level_row", lv_row)
	card.set_meta("level_badge", badge)
	card.set_meta("pic", pic)
	card.set_meta("lock", lock)
	card.set_meta("bar", bar)
	card.set_meta("bar_fill", fill)
	card.set_meta("bar_count", count_l)
	card.set_meta("name", name_l)
	return card


## The level badge on a map card: its art (map_level_badge) with the level written on it, or a
## plain gold disc until the art arrives
func _level_badge() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(MAP_LEVEL_BADGE, MAP_LEVEL_BADGE)
	var tex := Art.tex("map_level_badge")
	if tex:
		var pic := _image(tex)
		pic.size = c.size
		c.add_child(pic)
	else:
		c.draw.connect(func() -> void:
			c.draw_circle(c.size / 2.0, MAP_LEVEL_BADGE / 2.0, TEXT_DARK)
			c.draw_circle(c.size / 2.0, MAP_LEVEL_BADGE / 2.0 - 6.0, GOLD))
	var n := _label(40, Color.WHITE)
	n.size = c.size
	c.add_child(n)
	c.set_meta("num", n)
	return c


## A level bar piece: its own art when it arrives (map_level_bar_*), else the missions bar art
func _level_bar_piece(id: String, fallback: String, w: float) -> NinePatchRect:
	return _bar_piece(id if Art.tex(id) != null else fallback, w)


## One piece of the skips bar, in the missions bar art (art pack 28, 720x80, shown at half size):
## its 40 px round ends stay as drawn and the middle stretches to the width asked for
func _bar_piece(id: String, w: float) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.texture = Art.tex(id)
	n.patch_margin_left = 40
	n.patch_margin_right = 40
	n.size = Vector2(w * 2.0, MAP_STAR_BAR.y * 2.0)
	n.scale = Vector2(0.5, 0.5)
	return n


## 12345 -> "12,345" (scripts/num.gd)
func _thousands(n: int) -> String:
	return Num.fmt(n)


## Fills a card's picture from the map's background layers, laid out as in the game (art/backgrounds/
## parallax-layout.json), or from map_card_<id> when that art exists.
func _fill_map_picture(pic: Control, t: Dictionary) -> void:
	var id := String(t["id"])
	var own := Art.tex("map_card_" + id)
	if own:
		var r := _image(own)
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.size = pic.size
		pic.add_child(r)
		return
	var s := pic.size.x / 1080.0
	var bg := ColorRect.new()
	bg.color = Color(t["liquid"]).lightened(0.4)
	bg.size = pic.size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(bg)
	var water_y := (1220.0 - MAP_CROP_TOP) * s
	var liquid := ColorRect.new()
	liquid.color = t["liquid"]
	liquid.position = Vector2(0, water_y)
	liquid.size = Vector2(pic.size.x, pic.size.y - water_y)
	liquid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer in [["sky", 0.0], ["far", 420.0], ["mid", 620.0], ["liquid", 1220.0]]:
		if layer[0] == "liquid":
			pic.add_child(liquid)
		var tex := Art.tex("bg_%s_%s" % [id, layer[0]])
		if tex == null:
			continue
		var r := TextureRect.new()
		r.texture = tex
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.position = Vector2(0, (float(layer[1]) - MAP_CROP_TOP) * s)
		r.size = Vector2(tex.get_width(), tex.get_height()) * s
		pic.add_child(r)
	pic.set_meta("filled", true)


## Places the cards for the current scroll and drag: the centre one full size, its neighbours
## smaller and peeking in from the sides.
func _layout_maps() -> void:
	var maps := Themes.all()
	var view := map_scroll - map_drag / MAP_SPACING
	for i in map_cards.size():
		var card := map_cards[i]
		var d := float(i) - view
		var ad := absf(d)
		card.visible = ad < 1.7
		if not card.visible:
			continue
		var pic: Control = card.get_meta("pic")
		if not pic.has_meta("filled"):
			_fill_map_picture(pic, maps[i])
			pic.set_meta("filled", true)
		var k := minf(1.0, ad)
		card.position = Vector2(540.0 + d * MAP_SPACING - MAP_CARD_W / 2.0, 0)
		card.scale = Vector2.ONE * (1.0 - 0.16 * k)
		card.modulate = Color(1, 1, 1, 1.0 - 0.3 * k)
	var at := clampi(roundi(view), 0, map_dots.size() - 1)
	for i in map_dots.size():
		if bool(map_dots[i].get_meta("on")) != (i == at):
			map_dots[i].set_meta("on", i == at)
			map_dots[i].queue_redraw()


## Locked look of every card and the big button for the card in the middle.
func _refresh_maps() -> void:
	var maps := Themes.all()
	for i in map_cards.size():
		var card := map_cards[i]
		var own := is_map_owned(maps[i])
		var pic: Control = card.get_meta("pic")
		var lock: Control = card.get_meta("lock")
		pic.modulate = Color.WHITE if own else MAP_LOCKED_TINT
		lock.visible = not own
		lock.scale = Vector2.ONE
		lock.modulate.a = 1.0
		var mid := String(maps[i]["id"])
		# The level row only on maps the player has (a locked card shows its padlock). The bar fills
		# across the current level: from its checkpoint to the next one
		(card.get_meta("level_row") as Control).visible = own
		var lv: int = progress.level_on(mid)
		var num: Label = (card.get_meta("level_badge") as Control).get_meta("num")
		num.text = str(lv)
		# Three digits get a smaller size so they stay inside the badge's face
		num.add_theme_font_size_override("font_size", 40 if lv < 100 else 32)
		var goal: int = progress.next_goal(mid)
		var done: int = progress.best_skips_on(mid)
		var bar: Control = card.get_meta("bar")
		if own:
			var from := MapLevels.checkpoint(mid, lv)
			var frac := clampf(float(done - from) / float(maxi(1, goal - from)), 0.0, 1.0)
			var fill: Control = card.get_meta("bar_fill")
			fill.visible = frac > 0.0
			# The bar art is shown at half size: its width is set in art pixels (round ends need 52)
			fill.size.x = 2.0 * maxf(52.0, MAP_STAR_BAR.x * frac)
			(card.get_meta("bar_count") as Label).text = Loc.ltr("%s / %s" % [Num.fmt(done), Num.fmt(goal)])
		# Without the level line the name sits in the middle of the space under the picture
		(card.get_meta("name") as Label).position.y = 785.0 if own else 830.0
	var own_here := is_map_owned(theme_cfg)
	map_play.visible = own_here
	map_buy.visible = not own_here
	if map_lock_tween:
		map_lock_tween.kill()
		map_lock_tween = null
	if own_here:
		return
	var price := int(theme_cfg["price"])
	_style_buy(map_buy, map_buy_price, price)
	# Enough gold for it: the padlock gives a little shake now and then
	if gold >= price:
		var lock: Control = map_cards[theme_index].get_meta("lock")
		map_lock_tween = create_tween().set_loops()
		map_lock_tween.tween_interval(1.2)
		for r in [0.3, -0.1, 0.22, 0.1]:
			map_lock_tween.tween_property(lock, "rotation", r, 0.07)


## The most WORLDS takes from a tall phone's spare height: under the title, card growth (in px of
## card height, the card scales by it), between card and dots, between dots and the button
const MAPS_GAPS := [80.0, 120.0, 40.0, 70.0]
## How much bigger the cards are drawn on this phone (1 on 16:9)
var maps_card_k := 1.0


## WORLDS in the room under the counters (fit_box): on tall phones the card grows a little and the
## gaps open, the rest centres the screen, so no empty band is left under UNLOCK / PLAY
func _fit_maps() -> void:
	var got := fit_box(maps_box, 60.0, 1530.0, MAPS_GAPS)
	var g0: float = got[0]
	maps_card_k = 1.0 + float(got[1]) / MAP_CARD_H
	var grow: float = MAP_CARD_H * (maps_card_k - 1.0)
	# The strip scales round its centre: move it so its top stays g0 under the title
	maps_strip.offset_top = 210.0 + g0 + grow / 2.0
	maps_strip.offset_bottom = maps_strip.offset_top + MAP_CARD_H
	maps_strip.scale = Vector2.ONE * maps_card_k
	for b in [map_prev, map_next]:
		(b as Control).offset_top = 600.0 + g0 + grow / 2.0
		(b as Control).offset_bottom = 710.0 + g0 + grow / 2.0
	var dy_dots := g0 + grow + float(got[2])
	map_dots[0].get_parent().offset_top = 1235.0 + dy_dots
	map_dots[0].get_parent().offset_bottom = 1275.0 + dy_dots
	var dy_btn := dy_dots + float(got[3])
	for b in [map_play, map_buy]:
		(b as Control).offset_top = 1320.0 + dy_btn
		(b as Control).offset_bottom = 1530.0 + dy_btn


## Opens the map cards on the current map, or already moving one card to the side (menu arrows).
func _open_maps(step: int) -> void:
	map_drag = 0.0
	map_dragging = false
	map_touch_down = false
	map_scroll = float(theme_index)
	_refresh_maps()
	_fit_maps()
	_show_screen("maps")
	_layout_maps()
	if step != 0:
		_map_go(theme_index + step)


## Moves the row to a map card; the world behind switches to that map.
## wrap: the arrows go round (right on the last map brings the first, left on the first the last);
## the new card slides in from the side the arrow points to. Swipes stop at the ends.
func _map_go(index: int, wrap := false) -> void:
	var n := Themes.all().size()
	if wrap and (index < 0 or index >= n):
		index = posmod(index, n)
		map_scroll = float(index) + (1.0 if index == n - 1 else -1.0)
	index = clampi(index, 0, n - 1)
	if index != theme_index:
		_change_theme(index - theme_index)
		_play("click", 1.15, -4.0)
	if map_scroll_tween:
		map_scroll_tween.kill()
	map_scroll_tween = create_tween()
	map_scroll_tween.tween_method(func(v: float) -> void:
		map_scroll = v
		_layout_maps(), map_scroll, float(index), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_refresh_maps()


## Back to the menu. A locked map that was only being looked at gives way to the picked one.
func _close_maps() -> void:
	if is_map_owned(theme_cfg):
		map_selected = theme_index
		_save()
	else:
		_change_theme(map_selected - theme_index)
	_refresh_menu_best()
	_show_screen("menu")


## Swipes move the row; taps act on release, so a swipe that starts on a button never presses it.
func _maps_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		var dr := event as InputEventScreenDrag
		if dr.index != 0 or not map_touch_down:
			return
		var edge := (theme_index == 0 and map_drag + dr.relative.x > 0.0) or (theme_index == map_cards.size() - 1 and map_drag + dr.relative.x < 0.0)
		map_drag += dr.relative.x * (0.35 if edge else 1.0)
		if absf(map_drag) > 24.0:
			map_dragging = true
		if map_dragging:
			if map_scroll_tween:
				map_scroll_tween.kill()
			_layout_maps()
		return
	if not (event is InputEventScreenTouch):
		return
	var t := event as InputEventScreenTouch
	if t.index != 0:
		return
	if t.pressed:
		map_touch_down = true
		map_drag = 0.0
		map_dragging = false
		return
	if not map_touch_down:
		return
	map_touch_down = false
	if map_dragging:
		var step := 0
		if map_drag < -MAP_SWIPE:
			step = 1
		elif map_drag > MAP_SWIPE:
			step = -1
		map_scroll -= map_drag / MAP_SPACING
		map_drag = 0.0
		map_dragging = false
		_map_go(theme_index + step)
		return
	var pos := t.position
	if _hit(map_back, pos):
		_press(map_back)
		_close_maps()
	elif _hit(map_prev, pos):
		_press(map_prev)
		_map_go(theme_index - 1, true)
	elif _hit(map_next, pos):
		_press(map_next)
		_map_go(theme_index + 1, true)
	elif _hit(map_buy, pos):
		_try_buy_map()
	elif _hit(map_play, pos):
		_press(map_play)
		map_selected = theme_index
		_save()
		_refresh_menu_best()
		# A locked throwable is still on the menu card: go there to pick or buy one first
		if not is_owned(thr):
			_show_screen("menu")
			return
		_play("throw", 1.3, -6.0)
		_show_screen("play")
	else:
		# A tap on a neighbouring card brings it to the middle
		for i in map_cards.size():
			if i != theme_index and _hit(map_cards[i], pos):
				_map_go(i)
				return


## UNLOCK on a map card: buys it if there is enough gold, else the same "not yet" shake as throwables.
func _try_buy_map() -> void:
	if is_map_owned(theme_cfg):
		return
	var price := int(theme_cfg["price"])
	if gold < price:
		_press(map_buy)
		_play("error", 1.0, -4.0)
		topup_root.open(price - gold, _try_buy_map)
		return
	_press(map_buy)
	if map_lock_tween:
		map_lock_tween.kill()
		map_lock_tween = null
	gold -= price
	owned_maps[String(theme_cfg["id"])] = true
	Analytics.log_event("unlock", {"kind": "map", "item": String(theme_cfg["id"]), "currency": "gold"})
	map_selected = theme_index
	_save()
	_count_gold(0.5)
	_play("purchase", 1.0, -3.0)
	Input.vibrate_handheld(80)
	var card := map_cards[theme_index]
	var pic: Control = card.get_meta("pic")
	var lock: Control = card.get_meta("lock")
	# The padlock pops off, the picture fills with colour and the card bounces
	var burst_tex := Art.tex("ui_unlock_burst")
	if burst_tex:
		var b := _image(burst_tex)
		b.size = Vector2(520, 520)
		b.pivot_offset = b.size / 2.0
		b.position = lock.position + lock.size / 2.0 - b.size / 2.0
		card.add_child(b)
		b.scale = Vector2(0.4, 0.4)
		var bt := create_tween()
		bt.tween_property(b, "scale", Vector2(1.15, 1.15), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bt.parallel().tween_property(b, "rotation", 0.6, 0.6)
		bt.tween_property(b, "modulate:a", 0.0, 0.3)
		bt.tween_callback(b.queue_free)
	var tw := create_tween()
	tw.tween_property(lock, "scale", Vector2(1.6, 1.6), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lock, "rotation", -0.5, 0.25)
	tw.parallel().tween_property(lock, "modulate:a", 0.0, 0.28)
	tw.parallel().tween_property(pic, "modulate", Color.WHITE, 0.5)
	card.scale = Vector2(0.9, 0.9)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_refresh_maps)
	map_buy.visible = false
	map_play.visible = true
	map_play.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(map_play, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh_theme_text()


func _build_hint() -> void:
	hint_root = _full(Control.new())
	ready_root.add_child(hint_root)
	hint_label = _label(84, Color.WHITE)
	hint_label.text = "TAP TO THROW"
	_anchor(hint_label, Vector4(0, 0, 1, 0), Vector4(0, 600, 0, 710))
	hint_label.pivot_offset = Vector2(540, 55)
	hint_root.add_child(hint_label)
	var sub := _label(38, Color.WHITE)
	sub.text = "then tap again the moment it touches the water"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_anchor(sub, Vector4(0, 0, 1, 0), Vector4(90, 710, -90, 820))
	hint_root.add_child(sub)


func _build_howto() -> void:
	howto_root = _full(Control.new())
	ready_root.add_child(howto_root)
	var dim := _full(ColorRect.new()) as ColorRect
	dim.color = Color(0.1, 0.07, 0.15, 0.6)
	howto_root.add_child(dim)
	# UI kit popup (2026-12-15): panel, HOW TO PLAY plate, X, three short lines in the game font.
	# Any tap closes it (as before).
	var panel := kit_panel()
	_anchor(panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-430, -420, 430, 460))
	howto_root.add_child(panel)
	kit_title(panel, "HOW TO PLAY", 860.0)
	var x := _image(Art.tex("ui_button_close"))
	_anchor(x, Vector4(1, 0, 1, 0), Vector4(-96, -66, 34, 64))
	panel.add_child(x)
	var steps := [
		"TAP to throw the stone.",
		"TAP again as it touches the water.\nThe gold ring is PERFECT.",
		"PERFECTs build COMBO and FLY.\nFour misses in a row and it sinks!",
	]
	var y := 130.0
	var lines: Array = []
	for st in steps:
		var l := _label(44, TEXT_PANEL, false)
		l.text = String(st)
		# A translation may take a third line (the box has room for it) rather than get small;
		# fuller lines than the English keep clear of the rim
		l.set("max_lines", 3)
		l.set("pad_x", 30.0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_anchor(l, Vector4(0, 0, 1, 0), Vector4(70, y, -70, y + 170))
		panel.add_child(l)
		lines.append(l)
		y += 190.0
	# The three lines read as one text: one size for all
	for l in lines:
		l.set("peers", lines)
	howto_root.visible = false


func _show_screen(which: String) -> void:
	var was := screen
	screen = which
	if which != was:
		if which in WINDOW_SCREENS:
			_play("open", 1.0, -6.0)
		elif which == "menu" and was in WINDOW_SCREENS:
			_play("close", 1.0, -6.0)
	if which == "play":
		login_snoozed = false
	if (was == "play") != (which == "play") or (was == "maps") != (which == "maps"):
		_prefetch_neighbors()
	title_root.visible = which == "title"
	menu_root.visible = which == "menu"
	maps_root.visible = which == "maps"
	album_root.visible = which == "album"
	missions_root.visible = which == "missions"
	mastery_root.visible = which == "mastery"
	shop_root.visible = which == "shop"
	hint_root.visible = which == "play"
	gold_root.visible = which == "menu" or which == "maps" or which == "missions" or which == "album" or which == "shop"
	# On WORLDS, missions and the album the coin row comes down with the back button (the menu keeps its spot)
	var gold_y := 56.0 + (top_pad() if which == "maps" or which == "missions" or which == "album" or which == "shop" else top_inset())
	if which == "menu":
		gold_y = menu_top_y()
	gold_root.offset_top = gold_y
	gold_root.offset_bottom = gold_y + 90.0
	if which == "menu":
		_refresh_mastery_card()
		_refresh_missions_day()
		_maybe_auto_open_missions.call_deferred()
		_maybe_rate_prompt()
	elif _unopened_buttons().has(which):
		if not guide_seen.has("opened_" + which):
			guide_seen["opened_" + which] = true
			(_unopened_buttons()[which] as Control).scale = Vector2.ONE
			_save()
		_maybe_screen_hint(which)
	stone.visible = which == "play"
	score_label.visible = which == "play"
	if demo and demo_step > 1:
		# Demo recording: show the menu fully at once so a slow frame never lands in the video half faded in
		ready_root.modulate.a = 1.0
		return
	ready_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(ready_root, "modulate:a", 1.0, 0.25)
	if which == "menu":
		menu_logo.scale = Vector2(0.7, 0.7)
		tw.parallel().tween_property(menu_logo, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		btn_play.scale = Vector2(0.6, 0.6)
		tw.parallel().tween_property(btn_play, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif which == "maps":
		maps_strip.scale = Vector2.ONE * 0.85 * maps_card_k
		tw.parallel().tween_property(maps_strip, "scale", Vector2.ONE * maps_card_k, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif which == "title":
		logo.scale = Vector2(0.3, 0.3)
		tw.parallel().tween_property(logo, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Art id of a music/sound toggle: ui_button_music_on/off, ui_button_sound_on/off
func _audio_art(kind: String, on: bool) -> String:
	return "ui_button_%s_%s" % [kind, "on" if on else "off"]


## Mutes the Music and SFX buses on their own. The music keeps playing while muted, so its
## layers, intensity and timing carry on exactly as with sound (only the bus output is silent).
func _apply_audio() -> void:
	var sfx := AudioServer.get_bus_index(SFX_BUS)
	if sfx < 0:
		sfx = AudioServer.bus_count
		AudioServer.add_bus(sfx)
		AudioServer.set_bus_name(sfx, SFX_BUS)
		AudioServer.set_bus_send(sfx, "Master")
	AudioServer.set_bus_mute(sfx, not sfx_on)
	var mus := AudioServer.get_bus_index("Music")
	if mus >= 0:
		AudioServer.set_bus_mute(mus, not music_on)
	# Older builds muted everything on the master bus
	AudioServer.set_bus_mute(0, false)


func _toggle_audio(kind: String) -> void:
	if kind == "music":
		music_on = not music_on
	else:
		sfx_on = not sfx_on
	_apply_audio()
	_save()
	var on := music_on if kind == "music" else sfx_on
	var btn := btn_music if kind == "music" else btn_sound
	var tex := Art.tex(_audio_art(kind, on))
	if btn is TextureRect and tex:
		(btn as TextureRect).texture = tex
	else:
		btn.set_meta("on", on)
		btn.queue_redraw()
	_play("click")


## Switches the throwable in place (no scene reload): the card's picture pops out and the new one pops in.
func _change_throwable(step: int) -> void:
	throwable_index = posmod(throwable_index + step, Throwables.all().size())
	thr = Throwables.all()[throwable_index]
	_refresh_lock()
	# Remember the pick right away, so it is still picked after the app is closed (locked ones are not kept)
	if is_owned(thr):
		_save()
	var tid: String = thr["id"]
	_setup_look(stone, thr)
	_load_thr_feel()
	_play_thr("skip", 1.0, -4.0)
	_refresh_ghost()
	var new_tex := drawn_tex(Art.tex(_look(tid)))
	if stone_tween:
		stone_tween.kill()
	stone_tween = create_tween()
	stone_tween.tween_property(stone_img, "scale", Vector2(0.55, 0.55), 0.08).set_ease(Tween.EASE_IN)
	stone_tween.parallel().tween_property(stone_img, "rotation", -0.5 * step, 0.08)
	stone_tween.parallel().tween_property(stone_img, "modulate:a", 0.0, 0.08)
	stone_tween.parallel().tween_property(stone_name, "modulate:a", 0.0, 0.08)
	stone_tween.tween_callback(func() -> void:
		stone_img.texture = new_tex
		stone_img.rotation = 0.5 * step
		stone_name.text = String(thr["name"])
		_refresh_lock())
	stone_tween.tween_property(stone_img, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	stone_tween.parallel().tween_property(stone_img, "rotation", 0.0, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	stone_tween.parallel().tween_property(stone_img, "modulate:a", 1.0, 0.12)
	stone_tween.parallel().tween_property(stone_name, "modulate:a", 1.0, 0.15)
	_prefetch_neighbors()


## The picture id of a throwable's current look (its mastery level, scripts/mastery.gd)
func _look(tid: String) -> String:
	return Mastery.art_id(tid, progress.look_level(tid))


func _setup_look(s: Node, cfg: Dictionary) -> void:
	var look := _look(String(cfg["id"]))
	s.setup(cfg, Art.tex(look), Art.tex(look + "_spin"), look)


## The ghost looks like the throwable of the best run (or the current one when there is none).
func _refresh_ghost() -> void:
	ghost.map_id = String(theme_cfg["id"])
	var gid: String = ghost.load_run()
	var gcfg := thr
	for t in Throwables.all():
		if t["id"] == gid:
			gcfg = t
	var glook := _look(String(gcfg["id"]))
	ghost.setup(gcfg, Art.tex(glook), Art.tex(glook + "_spin"), glook)


func _refresh_menu_best() -> void:
	menu_best.text = Loc.f("BEST  {n}", {"n": Num.fmt(best_score)}) if best_score > 0 else "NO RECORD YET"


## Shows the card and the big button for the throwable on the card: owned = PLAY, else UNLOCK and
## its price (a faded button while the player cannot afford it yet).
func _refresh_lock() -> void:
	var own := is_owned(thr)
	stone_img.self_modulate = Color.WHITE
	card_lock.visible = not own
	# A locked throwable has no mastery strip under its name: the picture and name sit lower so the
	# card is not empty at the bottom; owned, they move back up above the strip
	var dy := 0.0 if own else CARD_LOCKED_DY
	stone_img.offset_top = 40.0 + dy
	stone_img.offset_bottom = 192.0 + dy
	stone_name.offset_top = 224.0 + dy
	stone_name.offset_bottom = 284.0 + dy
	_refresh_mastery_card()
	card_lock.scale = Vector2.ONE
	card_lock.modulate.a = 1.0
	btn_play.visible = own
	btn_buy.visible = not own
	if own:
		return
	if thr.has("dia"):
		_style_buy(btn_buy, buy_price, int(thr["dia"]), true)
	else:
		_style_buy(btn_buy, buy_price, int(thr["price"]))


## UNLOCK: buys the throwable on the card if there is enough gold, else a small "not yet" shake.
func _try_buy() -> void:
	var price := int(thr["price"])
	if is_owned(thr):
		return
	if thr.has("dia"):
		# Diamond-only throwable: never bought with gold; too few diamonds opens the SHOP
		_press(btn_buy)
		if not dia.spend(int(thr["dia"])):
			_play("error", 1.0, -4.0)
			_open_shop()
			return
		_count_dia()
	elif gold < price:
		# Not enough gold: offer to cover what is missing with diamonds
		_press(btn_buy)
		_play("error", 1.0, -4.0)
		topup_root.open(price - gold, _try_buy, stone_card)
		return
	else:
		_press(btn_buy)
		gold -= price
	owned[String(thr["id"])] = true
	Analytics.log_event("unlock", {"kind": "stone", "item": String(thr["id"]),
		"currency": "diamond" if thr.has("dia") else "gold"})
	_save()
	_count_gold(0.5)
	_play("purchase", 1.0, -3.0)
	_play_thr("perfect", 1.0, -3.0)
	Input.vibrate_handheld(60)
	# The padlock pops off and the throwable gives a little bounce
	var burst_tex := Art.tex("ui_unlock_burst")
	if burst_tex:
		var b := _image(burst_tex)
		b.size = Vector2(300, 300)
		b.pivot_offset = Vector2(150, 150)
		b.position = card_lock.position + card_lock.size / 2.0 - b.size / 2.0
		card_lock.get_parent().add_child(b)
		b.scale = Vector2(0.5, 0.5)
		var bt := create_tween()
		bt.tween_property(b, "scale", Vector2(1.1, 1.1), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bt.tween_property(b, "modulate:a", 0.0, 0.3)
		bt.tween_callback(b.queue_free)
	var tw := create_tween()
	tw.tween_property(card_lock, "scale", Vector2(1.5, 1.5), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(card_lock, "modulate:a", 0.0, 0.25)
	stone_img.scale = Vector2(0.8, 0.8)
	tw.parallel().tween_property(stone_img, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_refresh_lock)
	btn_buy.visible = false
	btn_play.visible = true
	btn_play.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(btn_play, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Counts the gold counter from what it shows to the real amount.
func _count_gold(duration: float) -> void:
	if gold_tween:
		gold_tween.kill()
	gold_tween = create_tween()
	gold_tween.tween_method(func(v: float) -> void:
		shown_gold = v
		gold_label.text = Num.fmt(int(round(v))), shown_gold, float(gold), duration)
	gold_tween.tween_callback(func() -> void: gold_label.text = Num.fmt(gold))


## A small notification mark on a menu button's top right corner: a red dot with a white number,
## a plain red dot, or the word NEW on a red pill. Placeholder look until its art arrives
## (ui_badge_dot: a round red dot, used for the plain dot and a one-digit count; the wide NEW pill
## stays drawn). Text is set with _set_mark.
func _notice_mark(button: Control) -> Control:
	var m := Control.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.size = Vector2(58, 58)
	m.position = Vector2(button.size.x - 36, -22)
	m.set_meta("text", "")
	# Loaded here, not inside the draw call (a first load while drawing can show up blank)
	var dot_tex := Art.tex("ui_badge_dot")
	m.draw.connect(func() -> void:
		var t := String(m.get_meta("text"))
		var w := m.size.x
		var h := m.size.y
		var r := h / 2.0
		var pill := Rect2(Vector2.ZERO, Vector2(w, h))
		if dot_tex and absf(w - h) < 1.0:
			# The art has a little transparent margin (6 of 128 px): grow it so the dot fills the mark
			var g := w * 6.0 / 116.0
			m.draw_texture_rect(dot_tex, pill.grow(g), false)
			return
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#e63946")
		sb.border_color = TEXT_DARK
		sb.set_border_width_all(5)
		sb.set_corner_radius_all(int(r))
		m.draw_style_box(sb, pill)
		# a soft shine like the other buttons
		m.draw_circle(Vector2(r * 0.7, r * 0.62), r * 0.18, Color(1, 1, 1, 0.45)))
	var l := _label(34, Color.WHITE, false)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_bottom = -2
	m.add_child(l)
	m.set_meta("label", l)
	m.visible = false
	button.add_child(m)
	return m


## Shows a mark with "" (plain dot), a number or "NEW"; hides it with null
func _set_mark(m: Control, text) -> void:
	if m == null:
		return
	m.visible = text != null
	if text == null:
		return
	var t := str(text)
	m.set_meta("text", t)
	(m.get_meta("label") as Label).text = t
	var big := t.length() > 1
	m.size = Vector2(96, 54) if big else (Vector2(58, 58) if t != "" else Vector2(44, 44))
	var button := m.get_parent() as Control
	var bw := button.custom_minimum_size.x if button.size.x <= 0.0 else button.size.x
	m.position = Vector2(bw - m.size.x * 0.62, -m.size.y * 0.38)
	(m.get_meta("label") as Label).add_theme_font_size_override("font_size", 30 if big else 34)
	m.queue_redraw()


## The menu's marks: rewards waiting for COLLECT (count) or else today's open missions (count),
## and unseen new creatures in the album
func _refresh_menu_marks() -> void:
	var waiting: int = missions.to_collect()
	var open := 0
	for mi in missions.list:
		if not bool(mi["done"]):
			open += 1
	var n := waiting if waiting > 0 else open
	_set_mark(missions_mark, n if n > 0 else null)
	if album.has_fresh() or album.set_waiting():
		_set_mark(album_mark, "NEW" if album_mark_style == "new" else "")
	else:
		_set_mark(album_mark, null)


## Shrinks a one-line label's font until its text fits the width
func _fit_label(l: Label, w: float, base: int) -> void:
	var font := l.get_theme_font("font")
	var fs := base
	while fs > 30 and font.get_string_size(Loc.t(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 2
	l.add_theme_font_size_override("font_size", fs)


func _refresh_theme_text() -> void:
	theme_caption.text = Loc.f("WORLD {n} / {all}", {"n": theme_index + 1, "all": Themes.all().size()})
	theme_label.text = String(theme_cfg["name"])
	_fit_label(theme_label, 600.0, 56)


## Loads the art of the neighbouring backgrounds and throwables on a background thread,
## so the next switch only swaps textures that are already in memory. On the WORLDS screen the
## neighbouring maps' effect art is loaded too (a swipe switches the whole map). In a run nothing
## but the current map and throwable is kept: the neighbours only cost memory there.
func _prefetch_neighbors() -> void:
	var ids := []
	var themes := Themes.all()
	var things := Throwables.all()
	var near := [0] if screen == "play" else [0, 1, -1]
	for d in near:
		var tid: String = themes[posmod(theme_index + d, themes.size())]["id"]
		for layer in ["sky", "far", "mid", "liquid"]:
			ids.append("bg_%s_%s" % [tid, layer])
		for layer in ["far", "mid"]:
			var marks := LandmarksScript.art_ids(tid, layer)
			if not marks.is_empty():
				ids.append("bg_%s_%s_base" % [tid, layer])
				ids.append_array(marks)
		if screen == "maps":
			ids.append_array(BiomeFxScript.art_ids(tid))
		var sid: String = _look(String(things[posmod(throwable_index + d, things.size())]["id"]))
		ids.append(sid)
		ids.append(sid + "_spin")
	Art.prefetch(ids)


# ================================================================= save data

func _load_save() -> void:
	var cf := ConfigFile.new()
	if SafeSave.read(SAVE_PATH, cf) == OK:
		# record/score is the overall best (the highest over all maps). Much older saves kept one
		# record per theme: take the highest.
		best_skips = _save_best(cf, "best")
		best_combo = _save_best(cf, "combo")
		overall_best = _save_best(cf, "score")
		var old_meters := int(cf.get_value("record", "meters", 0))
		# Each map has its own record. Saves from before map unlocks had one shared record: it goes
		# to Morning Lake, the free map where those runs were played. Their maps start locked like
		# any new player's (testing phase decision), gold and throwables stay.
		if cf.has_section("maps"):
			for id in cf.get_value("maps", "owned", []):
				owned_maps[String(id)] = true
			for t in Themes.all():
				var mid := String(t["id"])
				map_best[mid] = int(cf.get_value("maps", "best_" + mid, 0))
				map_meters[mid] = int(cf.get_value("maps", "meters_" + mid, 0))
				# The shared record is at least every map's own old record
				overall_best = maxi(overall_best, int(map_best[mid]))
		else:
			map_best["lake_morning"] = overall_best
			map_meters["lake_morning"] = old_meters
		# Saves from before the split had one switch for everything
		var old_sound := bool(cf.get_value("settings", "sound", true))
		music_on = bool(cf.get_value("settings", "music", old_sound))
		sfx_on = bool(cf.get_value("settings", "sfx", old_sound))
		# Saves from before this flag existed already have a played game behind them
		first_game_done = bool(cf.get_value("progress", "first_game_done", best_skips > 0))
		for k in cf.get_value("guide", "seen", []):
			guide_seen[String(k)] = true
		gold = maxi(0, int(cf.get_value("gold", "coins", 0)))
		# The last map picked, if it is still open (test runs pick their own with --theme)
		var last_map := String(cf.get_value("maps", "last", ""))
		if not _has_arg("--theme="):
			var maps := Themes.all()
			for i in maps.size():
				if maps[i]["id"] == last_map and is_map_owned(maps[i]):
					theme_index = i
		for id in cf.get_value("gold", "owned", []):
			owned[String(id)] = true
		# The last throwable picked, if it is still owned (test runs pick their own with --throwable)
		var last := String(cf.get_value("settings", "throwable", ""))
		if not _has_arg("--throwable="):
			var things := Throwables.all()
			for i in things.size():
				if things[i]["id"] == last and is_owned(things[i]):
					throwable_index = i
					thr = things[i]
	# A test build may carry a one-time gold grant (scripts/test_grant.gd, off in the repository)
	if TestGrant.GOLD > 0 and TestGrant.ID != "" and String(cf.get_value("progress", "test_grant", "")) != TestGrant.ID and not (demo or autoplay):
		gold += TestGrant.GOLD
		cf.set_value("progress", "test_grant", TestGrant.ID)
		cf.set_value("gold", "coins", gold)
		SafeSave.write(SAVE_PATH, cf)
	# A run cut off in the background (app closed or killed): pay its gold once, then drop it
	if cf.has_section("run_bank"):
		_pay_run_bank(cf)
		cf.set_value("gold", "coins", gold)
		SafeSave.write(SAVE_PATH, cf)
	shown_gold = gold
	album.rng.randomize()
	album.load_from(cf)
	progress.load_from(cf)
	missions.load_from(cf)
	day_guard.load_from(cf)
	dia.load_from(cf)
	shop.load_from(cf)
	ad_rules.load_from(cf)
	rate.load_from(cf)
	reminders.load_from(cf)
	# Diamonds to start with (players from before diamonds get them once too)
	if not (demo or autoplay):
		dia.ensure_start()
		ad_rules.ensure_first_day(_today())
	shown_dia = dia.count
	latency.load_from(cf)
	if adaptive == null:
		adaptive = AdaptiveScript.new()
		adaptive.load_from(cf, overall_best, best_skips)
	if skill == null:
		skill = SkillScript.new()
		var rates := {}
		for k in [["long", "break_long"], ["quick", "break_quick"], ["tailwind", "tailwind"], ["headwind", "headwind"], ["rush", "rush"]]:
			rates[k[0]] = adaptive.event_rate(k[1])
		# Saves from before the skill profile: players with a few runs count as already onboarded
		skill.load_from(cf, int(adaptive.d["total_runs"]), rates)
	# Saves from before the guide with a few runs behind them have nothing left to learn
	if not cf.has_section("guide") and first_game_done and int(progress.totals.get("runs", 0)) >= 3:
		for k in TEACH_LINES.keys() + ["hint_maps", "hint_mastery", "opened_maps", "opened_missions", "opened_album", "opened_mastery"]:
			guide_seen[k] = true


func _has_arg(prefix: String) -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return true
	return false


## Free throwables (price 0) are always owned; test runs (demo, autoplay) may throw anything.
func is_owned(t: Dictionary) -> bool:
	return (int(t.get("price", 0)) <= 0 and not t.has("dia")) or owned.has(String(t["id"])) or demo or autoplay


## The free map (price 0) is always open; test runs (demo, autoplay) may play on any map.
func is_map_owned(t: Dictionary) -> bool:
	return int(t.get("price", 0)) <= 0 or owned_maps.has(String(t["id"])) or demo or autoplay


## One record for the whole game: the best score (and distance) over all maps, chased on every map.
## Changing the map never changes it.
func _apply_map_records() -> void:
	best_score = overall_best
	best_meters = 0
	for mid in map_meters:
		best_meters = maxi(best_meters, int(map_meters[mid]))


func _save_best(cf: ConfigFile, old_section: String) -> int:
	var key := {"best": "skips", "combo": "combo", "score": "score"}[old_section] as String
	var v := int(cf.get_value("record", key, 0))
	if cf.has_section(old_section):
		for k in cf.get_section_keys(old_section):
			v = maxi(v, int(cf.get_value(old_section, k, 0)))
	return v


func _save() -> void:
	if save_disabled:
		return
	var cf := ConfigFile.new()
	SafeSave.read(SAVE_PATH, cf)
	for section in ["best", "combo", "score"]:
		if cf.has_section(section):
			cf.erase_section(section)
	cf.set_value("record", "skips", best_skips)
	cf.set_value("record", "combo", best_combo)
	cf.set_value("record", "score", overall_best)
	var top_meters := 0
	for mid in map_meters:
		top_meters = maxi(top_meters, int(map_meters[mid]))
	cf.set_value("record", "meters", top_meters)
	cf.set_value("maps", "owned", owned_maps.keys())
	for t in Themes.all():
		var mid := String(t["id"])
		cf.set_value("maps", "best_" + mid, int(map_best.get(mid, 0)))
		cf.set_value("maps", "meters_" + mid, int(map_meters.get(mid, 0)))
	var picked: Dictionary = Themes.all()[map_selected]
	if is_map_owned(picked) and not (demo or autoplay):
		cf.set_value("maps", "last", picked["id"])
	cf.set_value("settings", "music", music_on)
	cf.set_value("settings", "sfx", sfx_on)
	if cf.has_section_key("settings", "sound"):
		cf.erase_section_key("settings", "sound")
	cf.set_value("progress", "first_game_done", first_game_done)
	cf.set_value("guide", "seen", guide_seen.keys())
	cf.set_value("gold", "coins", gold)
	cf.set_value("gold", "owned", owned.keys())
	if is_owned(thr):
		cf.set_value("settings", "throwable", thr["id"])
	adaptive.save_to(cf)
	skill.save_to(cf)
	if not (demo or autoplay):
		album.save_to(cf)
		progress.save_to(cf)
		missions.save_to(cf)
		day_guard.save_to(cf)
		dia.save_to(cf)
		reminders.save_to(cf)
		shop.save_to(cf)
		ad_rules.save_to(cf)
		rate.save_to(cf)
	latency.save_to(cf)
	if cf.has_section("run_bank"):
		cf.erase_section("run_bank")
	SafeSave.write(SAVE_PATH, cf)


# ================================================================= input

func _hit(c: Control, pos: Vector2) -> bool:
	return c.is_visible_in_tree() and c.get_global_rect().has_point(pos)


func _unhandled_input(event: InputEvent) -> void:
	if login_open:
		if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
			var lp := (event as InputEventScreenTouch).position
			if login_collect.visible and _hit(login_collect, lp):
				_claim_login()
			elif login_close.visible and _hit(login_close, lp):
				_snooze_login()
		return
	if state == State.READY and screen == "maps" and not paused and not howto_root.visible:
		_maps_input(event)
		return
	# The album and missions screens take their own input
	if state == State.READY and (screen == "album" or screen == "missions" or screen == "mastery" or screen == "shop"):
		return
	if not (event is InputEventScreenTouch):
		return
	var t := event as InputEventScreenTouch
	if t.index != 0 or not t.pressed:
		return
	var pos := t.position
	if paused:
		if counting:
			# During the countdown only the pause button works (back to the pause screen)
			if _hit(pause_btn, pos):
				_press(pause_btn)
				_set_paused(true)
		elif _hit(btn_resume, pos):
			_press(btn_resume)
			_resume_run()
		elif _hit(btn_pause_home, pos):
			_go_home()
		return
	match state:
		State.READY:
			if howto_root.visible:
				_play("click")
				howto_root.visible = false
			elif screen == "title":
				# The very first run starts at once, with the selected (default) stone and map
				first_run = true
				_throw()
			elif screen == "maps":
				# Map cards take their taps on release, so a swipe never presses a button
				pass
			elif screen == "menu" and licenses_root.visible:
				if _hit(licenses_close, pos) or not _hit(licenses_panel, pos):
					_open_licenses(false)
			elif screen == "menu" and lang_root.visible:
				# Rows take their own taps (on release); here only the X and outside the window
				if _hit(lang_close, pos) or not _hit(lang_panel, pos):
					_open_lang(false)
			elif screen == "menu" and settings_root.visible:
				if _hit(btn_music, pos):
					_press(btn_music)
					_toggle_audio("music")
				elif _hit(btn_sound, pos):
					_toggle_audio("sound")
					_press(btn_sound)
				elif _hit(btn_notify, pos):
					_press(btn_notify)
					_toggle_reminders()
				elif _hit(btn_help, pos):
					_press(btn_help)
					settings_root.visible = false
					howto_root.visible = true
				elif _hit(btn_rate, pos):
					_press(btn_rate)
					settings_root.visible = false
					rate_root.open()
				elif _hit(btn_privacy, pos):
					_press(btn_privacy)
					OS.shell_open(PRIVACY_URL)
				elif btn_ad_choices.visible and _hit(btn_ad_choices, pos):
					_press(btn_ad_choices)
					Ads.show_privacy_options(func() -> void: _layout_settings_row())
				elif _hit(btn_licenses, pos):
					_open_licenses(true)
				elif _hit(btn_lang, pos):
					_press(btn_lang)
					_open_lang(true)
				elif _hit(settings_close, pos) or not _hit(settings_panel, pos):
					_open_settings(false)
			elif screen == "menu":
				if _hit(btn_settings, pos):
					_press(btn_settings)
					_open_settings(true)
				elif _hit_slot(btn_shop, pos) or _hit(gold_root, pos):
					_press(btn_shop)
					_play("click")
					_open_shop()
				elif _hit_slot(btn_maps, pos):
					_press(btn_maps)
					_open_maps(0)
				elif _hit_slot(btn_missions, pos) or _hit(missions_mark, pos):
					_press(btn_missions)
					_play("click")
					_open_missions()
				elif _hit(theme_label, pos) or _hit(theme_caption, pos):
					_play("click")
					_open_maps(0)
				elif _hit(stone_prev, pos):
					_press(stone_prev)
					_change_throwable(-1)
				elif _hit(stone_next, pos):
					_press(stone_next)
					_change_throwable(1)
				elif _hit(btn_buy, pos):
					_try_buy()
				elif _hit(btn_play, pos):
					_press(btn_play)
					_save()
					_play("throw", 1.3, -6.0)
					_show_screen("play")
				elif _hit_slot(btn_album, pos):
					_press(btn_album)
					_open_album()
				elif _hit(stone_card, pos) and is_owned(thr):
					_press(stone_img)
					_open_mastery()
			else:
				_throw()
		State.FLYING:
			if _hit(pause_btn, pos):
				_press(pause_btn)
				_set_paused(true)
			else:
				_on_tap()
		State.SINKING:
			if cont_active:
				if _hit(cont_dia_btn, pos) and dia.can_spend(Diamonds.REVIVE_COST):
					_continue_with("dia")
				elif cont_ad_btn.visible and _hit(cont_ad_btn, pos) and Ads.rewarded_ready("revive"):
					_continue_with("ad")
				elif _now() >= cont_close_at and not _hit(cont_dia_btn, pos) and not (cont_ad_btn.visible and _hit(cont_ad_btn, pos)):
					# The X, or a tap anywhere outside the two choices: straight to game over
					_skip_continue()
		State.RESULT:
			if ad_busy or _now() < result_ready_at:
				return
			# Still counting: any tap (buttons included) just shows everything at once
			if not result_settled:
				_finish_result()
				return
			if x2_btn.visible and (_hit(x2_btn, pos)):
				_use_x2()
				return
			if x2_busy:
				return
			var on_home := _hit(btn_home, pos)
			var on_retry := btn_retry.visible and _hit(btn_retry, pos)
			# While something on the card still waits for the player (an unused x2), only the
			# buttons close it: a tap on empty space does nothing
			if _result_waiting() and not (on_home or on_retry):
				return
			if not (on_home or not btn_retry.visible):
				_press(btn_retry)
			_leave_result(on_home or not btn_retry.visible)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN:
			app_focused = true
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			app_focused = false
			# Home button, app switcher, a call...: a run in progress waits on the pause screen
			_pause_if_running()
			if what == NOTIFICATION_APPLICATION_PAUSED:
				# Reminders save the whole game, which drops run_bank: bank after them
				_plan_reminders()
				_bank_run_gold()
		NOTIFICATION_APPLICATION_RESUMED:
			app_focused = true
			# Back in the same process: the run goes on and pays at its game over as usual
			_clear_run_bank()
			if net_time != null:
				net_time.check_if_old()
			Ads.on_resume()
			Store.on_resume()
			_reminders_opened()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_plan_reminders()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_on_back()
	# Quitting: let the profile go so nothing leaks at exit
	if what == NOTIFICATION_PREDELETE:
		adaptive = null
		# The store's static callbacks point at this node: drop them before it goes
		Store.detach()
		Notify.detach()
		Art.prefetch([], "world")
		Art.prefetch([], "album")


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _press(c: Control) -> void:
	_play("click")
	c.scale = Vector2(0.85, 0.85)
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Switches the background in place (no scene reload): the new sky, scenery and liquid
## fade in over the old ones, which are freed once they are hidden.
func _change_theme(step: int) -> void:
	theme_index = posmod(theme_index + step, Themes.all().size())
	theme_cfg = Themes.all()[theme_index]
	_apply_map_records()
	_refresh_ghost()
	if theme_tween:
		theme_tween.kill()
	for n in theme_trash:
		if is_instance_valid(n):
			n.queue_free()
	theme_trash.clear()
	theme_tween = create_tween().set_parallel(true)

	var old_sky := sky
	sky = _make_sky()
	sky.modulate.a = 0.0
	bg_layer.add_child(sky)
	theme_tween.tween_property(sky, "modulate:a", 1.0, THEME_FADE)
	theme_trash.append(old_sky)

	# New scenery layers go right above their old counterparts; the old ones fade out
	var old_layers := theme_layers.duplicate()
	theme_layers.clear()
	for i in LAYERS.size():
		var p := _make_layer(LAYERS[i][0], LAYERS[i][1])
		if p == null:
			continue
		p.modulate.a = 0.0
		var above: Node = old_layers[i] if i < old_layers.size() else null
		_add_layer(p, _layer_top(above).get_index() + 1 if above else theme_layers.size())
		theme_layers.append(p)
		theme_tween.tween_property(p, "modulate:a", 1.0, THEME_FADE)
		if p.has_meta("marks"):
			var m: CanvasItem = p.get_meta("marks")
			m.modulate.a = 0.0
			theme_tween.tween_property(m, "modulate:a", 1.0, THEME_FADE)
	for o in old_layers:
		theme_tween.tween_property(o, "modulate:a", 0.0, THEME_FADE)
		theme_trash.append(o)
		if o.has_meta("marks"):
			var om: CanvasItem = o.get_meta("marks")
			theme_tween.tween_property(om, "modulate:a", 0.0, THEME_FADE)
			theme_trash.append(om)

	var old_water := water
	var old_biome := biome
	biome = _make_biome()
	water = _make_water()
	var wm := water.material as ShaderMaterial
	wm.set_shader_parameter("opacity", 0.0)
	world.add_child(water)
	world.move_child(water, old_water.get_index() + 1)
	world.add_child(biome)
	world.move_child(biome, water.get_index() + 1)
	theme_tween.tween_method(func(v: float) -> void: wm.set_shader_parameter("opacity", v), 0.0, 1.0, THEME_FADE)
	theme_trash.append(old_water)
	if old_biome:
		old_biome.active = false
		theme_tween.tween_property(old_biome, "modulate:a", 0.0, THEME_FADE)
		theme_trash.append(old_biome)
	_apply_biome_look()
	cue.tint = theme_cfg["foam"]

	theme_tween.chain().tween_callback(func() -> void:
		for n in theme_trash:
			if is_instance_valid(n):
				n.queue_free()
		theme_trash.clear())

	# The world name pops
	_refresh_theme_text()
	theme_label.scale = Vector2(0.8, 0.8)
	theme_label.modulate.a = 0.3
	var tw := create_tween().set_parallel(true)
	tw.tween_property(theme_label, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(theme_label, "modulate:a", 1.0, 0.2)
	_prefetch_neighbors()


## Back to the menu without reloading the scene.
func _go_home() -> void:
	_play("click")
	screen = "menu"
	Engine.time_scale = 1.0
	_refresh_menu_best()
	_refresh_ghost()
	_reset()
	_refresh_mastery_card()
	# Back in the menu: the neighbouring maps and throwables load again in the background
	_prefetch_neighbors()


func _set_paused(on: bool) -> void:
	_cancel_countdown()
	paused = on
	pause_root.visible = on
	world.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## The app was hidden (or back was pressed) during a run: show the pause screen. A run already
## counting down goes back to the pause screen too, so the player never comes back mid-countdown.
func _pause_if_running() -> void:
	if autoplay or demo or state != State.FLYING:
		return
	if not paused or counting:
		_set_paused(true)


## Android back gesture/button (quit_on_go_back is off, so the game decides): a run pauses
## (never quits by accident), a screen goes back to the menu, and on the menu it closes the game
## as before. A closed game always starts fresh on the menu.
func _on_back() -> void:
	if autoplay or demo:
		return
	match state:
		State.FLYING:
			_pause_if_running()
		State.SINKING:
			if cont_active and _now() >= cont_close_at:
				_skip_continue()
		State.RESULT:
			if result_settled and not (ad_busy or x2_busy):
				_leave_result(true)
		State.READY:
			if howto_root.visible:
				howto_root.visible = false
				return
			if licenses_root.visible:
				_open_licenses(false)
				return
			if lang_root.visible:
				_open_lang(false)
				return
			if settings_root.visible:
				settings_root.visible = false
				return
			if rate_root.visible:
				rate_root.close()
				return
			if topup_root.visible:
				topup_root.close()
				return
			match screen:
				"menu", "title":
					_plan_reminders()
					get_tree().quit()
				"maps":
					_close_maps()
				"album":
					album_root.call("_leave_page")
					album_root.call("release")
					album_root.closed.emit()
				"missions":
					missions_root.closed.emit()
				"mastery":
					mastery_root.closed.emit()
				"shop":
					shop_root.closed.emit()
				"play":
					_show_screen("menu")


## PLAY on the pause screen: the pause screen goes away and a 3, 2, 1 countdown runs over the
## frozen run, which continues once it ends
func _resume_run() -> void:
	pause_root.visible = false
	_countdown(func() -> void: _set_paused(false))


## Counts 3, 2, 1 in big free lettering (same style as the PERFECT word), then calls done.
## The caller keeps the game frozen meanwhile; reusable for anything that restarts play.
func _countdown(done: Callable, from := 3) -> void:
	_cancel_countdown()
	counting = true
	var screen_size := get_viewport().get_visible_rect().size
	var w := 600.0
	var h := 360.0
	var l := _label(260, Color.WHITE, true)
	l.size = Vector2(w, h)
	l.pivot_offset = l.size / 2.0
	# Upper middle of the screen: well above the stone and the water where it lands
	l.position = Vector2((screen_size.x - w) / 2.0, screen_size.y * 0.30 - h / 2.0)
	hud_root.add_child(l)
	countdown_node = l
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	# Stepped by hand in _process with a capped frame time: a long frame (the game coming back
	# from an ad or the background) can never swallow the numbers
	tw.pause()
	countdown_tween = tw
	for i in range(from, 0, -1):
		tw.tween_callback(func() -> void:
			l.text = str(i)
			l.scale = Vector2(1.6, 1.6)
			l.modulate.a = 1.0
			_play("click", 1.0 + (from - i) * 0.12))
		tw.tween_property(l, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(COUNT_STEP - 0.22 - 0.16)
		tw.tween_property(l, "modulate:a", 0.0, 0.16)
	tw.tween_callback(func() -> void:
		_cancel_countdown()
		done.call())


func _cancel_countdown() -> void:
	counting = false
	if countdown_tween:
		countdown_tween.kill()
		countdown_tween = null
	if is_instance_valid(countdown_node):
		countdown_node.queue_free()
	countdown_node = null


## The app is going to the background, where the OS may close it (or the player swipes it away).
## The run's gold so far is set aside in the save; it is paid at the next fresh start only, so a
## run that comes back and ends normally never pays twice. Album finds and missions are not banked:
## they only count at game over. Everything outside a run is saved as it changes; save once more.
func _bank_run_gold() -> void:
	if save_disabled or autoplay or demo:
		return
	if state == State.READY:
		_save()
		return
	if state != State.FLYING:
		return
	var earned := Gold.total(Gold.breakdown({"score": score, "new_best": false}))
	var cf := ConfigFile.new()
	SafeSave.read(SAVE_PATH, cf)
	cf.set_value("run_bank", "gold", earned)
	SafeSave.write(SAVE_PATH, cf)


func _clear_run_bank() -> void:
	if save_disabled:
		return
	var cf := ConfigFile.new()
	if SafeSave.read(SAVE_PATH, cf) != OK or not cf.has_section("run_bank"):
		return
	cf.erase_section("run_bank")
	SafeSave.write(SAVE_PATH, cf)


## Fresh start: a run cut off in the background pays the gold it had earned
func _pay_run_bank(cf: ConfigFile) -> void:
	if not cf.has_section("run_bank"):
		return
	if not (autoplay or demo):
		gold += int(cf.get_value("run_bank", "gold", 0))
	cf.erase_section("run_bank")


# ================================================================= the skip mechanic

func _throw() -> void:
	if state != State.READY:
		return
	state = State.FLYING
	if screen != "play":
		screen = "play"
		_prefetch_neighbors()
	music.run_start()
	ready_root.visible = false
	stone.visible = true
	pause_btn.visible = true
	score_label.visible = true
	hop_from = stone.position
	hop_speed = BASE_SPEED
	hop_time = FIRST_HOP_TIME
	hop_height = FIRST_HOP_HEIGHT
	hop_to_x = hop_from.x + FIRST_HOP_DIST
	hop_t = 0.0
	in_contact = false
	pending = Grade.NONE
	early_spent = false
	stone.spin_speed = 26.0
	cur_base_hop = START_HOP
	cur_event = ""
	adaptive.begin_run(adaptive_rng, Time.get_unix_time_from_system(), adaptive_on, best_score)
	# Onboarding (a new player's first runs: the mechanics one at a time) and the skill profile
	var learn := _learning()
	director.teach = learn and skill.teaching()
	director.unseen = skill.unseen() if director.teach else []
	director.skill = skill.director_weights() if learn else {}
	director.avoid_first = String(skill.d["killer"]) if learn else ""
	if teach_test:
		director.teach = true
		director.unseen = SkillScript.TEACH_ORDER.duplicate()
	# The map's own mix of the events (onboarding runs always play the default)
	mix = MapMix.profile("" if director.teach else String(theme_cfg["id"]))
	director.apply(mix)
	rush.power_scale = float(mix["rush_power"])
	e_show = int(mix["energy_show"])
	e_full = int(mix["energy_full"])
	fly_meter.total = e_full - e_show
	map_gold_count = 0
	director.reset()
	skill.begin_run()
	pattern_breaks = 0
	cur_pattern = false
	speed_up_hops = 0
	if adaptive_debug:
		print(skill.debug_line())
	if adaptive_debug:
		print(adaptive.debug_line())
	ghost.start(thr["id"])
	# The shared BEST as the run starts: passing it earns one more album find
	album.start_run(overall_best)
	progress.start_run(String(theme_cfg["id"]))
	# Missions count real runs only (test runs leave them alone)
	if _learning():
		# A new day may begin here: leftovers of yesterday are paid like on the menu
		_refresh_missions_day()
		missions.start_run(String(theme_cfg["id"]), String(thr["id"]))
	else:
		missions.run_map = ""
	if not (demo or autoplay):
		Analytics.log_event("run_start", {"map": String(theme_cfg["id"]), "stone": String(thr["id"])})
	stone.idle = false
	stone.water_tint = theme_cfg["foam"]
	stone.water_color = theme_cfg["liquid"]
	_apply_biome_stone()
	trail.modulate.a = 1.0
	stone.on_throw()
	_play_thr("throw")
	_puff(stone.position, float(feel["puff"]))
	_shake(0.12 * float(feel["shake"]))
	Input.vibrate_handheld(15)


## Arc height share (0..1) at hop progress u, peaking at u = peak (0.5 = the usual parabola)
static func arc_shape(u: float, peak: float) -> float:
	var p := clampf(peak, 0.2, 0.8)
	var d := (u - p) / (p if u < p else 1.0 - p)
	return maxf(0.0, 1.0 - d * d)


func _hop_pos(u: float) -> Vector2:
	var x := lerpf(hop_from.x, hop_to_x, u)
	var y := lerpf(hop_from.y, WATER_Y, u) - hop_height * arc_shape(u, float(mix.get("arc_peak", 0.5)))
	return Vector2(x, y)


## Seconds until touchdown (negative = touchdown already happened this many seconds ago).
func _time_to_touchdown() -> float:
	if in_contact:
		return -contact_t
	return hop_time - hop_t


## Timing error of a tap at this moment, in real seconds (< 0 early, > 0 late).
## The game state is from the last frame; the time since then is added, so a tap
## between frames is judged by when it happened. Slow motion does not widen the window.
func _tap_error(sub_frame: bool) -> float:
	var ts := _judge_scale()
	var since := 0.0
	if sub_frame and frame_usec > 0:
		since = clampf((Time.get_ticks_usec() - frame_usec) / 1000000.0, 0.0, 0.05)
	if in_contact:
		return contact_real + since
	return -(hop_time - hop_t) / ts + since


## The time scale used to turn game time into real time when judging a tap. While the
## new-player assist slows a landing down, taps are judged in game time (an easier window on purpose).
func _judge_scale() -> float:
	if _assist_active():
		return 1.0
	return clampf(Engine.time_scale, 0.05, 1.0)


func _assist_active() -> bool:
	return assist and state == State.FLYING and skips < 3


## Device latency compensation for this tap, in real seconds. Off for test runs and
## while the new-player assist judges taps in game time.
func _latency_offset() -> float:
	if demo or autoplay or _assist_active():
		return 0.0
	return float(latency.offset)


func _on_tap(sub_frame := true) -> void:
	if state != State.FLYING or pending != Grade.NONE:
		return
	var raw := _tap_error(sub_frame)
	# Shift (never widen) by the learned device latency
	var err := raw - _latency_offset()
	if not (demo or autoplay or _assist_active()):
		latency.add_tap(raw)
	if err < -EARLY_GUARD:
		return  # far from the water: ignore stray taps
	var grade := Grade.NONE
	if absf(err) <= _perfect_window():
		grade = Grade.PERFECT
	elif absf(err) <= _near_window():
		grade = Grade.NEAR
	if grade == Grade.NONE and err < 0.0 and not early_spent:
		# The first too-early tap on a hop is forgiven: it does nothing and is not counted
		early_spent = true
		return
	if adaptive_on:
		adaptive.record_tap(err, 2 if grade == Grade.PERFECT else (1 if grade == Grade.NEAR else 0), cur_base_hop, cur_event, score)
	_skill_tap(2 if grade == Grade.PERFECT else (1 if grade == Grade.NEAR else 0), err)
	if grade == Grade.NONE:
		# A second too-early tap on this hop: the stone is doomed (tapping non-stop never pays)
		pending = Grade.DOOMED
		fail_msg = "SPLASH!"
		# Instant feedback that the stone is doomed: it flushes red and wobbles
		stone.modulate = Color(1.0, 0.62, 0.6)
		stone.spin_speed = 8.0
		stone.on_doomed()
		_play("near", 0.6, -5.0)
		Input.vibrate_handheld(30)
		return
	tap_early = err < 0.0
	if in_contact:
		in_contact = false
		_skip(grade, contact_t)
	else:
		pending = grade


func _update_flight(delta: float) -> void:
	if in_contact:
		contact_t += delta
		contact_real += delta / _judge_scale()
		stone.position.x += hop_speed * 0.2 * delta
		stone.position.y = minf(contact_t * 150.0, 16.0)
		if contact_real - _latency_offset() > _near_window():
			if adaptive_on:
				adaptive.record_tap(contact_real - _latency_offset(), 0, cur_base_hop, cur_event, score)
			_skill_tap(0, contact_real - _latency_offset())
			_sink("SUNK!")
	else:
		hop_t += delta
		var u := hop_t / hop_time
		if u >= 1.0:
			var leftover := hop_t - hop_time
			stone.position = Vector2(hop_to_x, WATER_Y)
			match pending:
				Grade.PERFECT, Grade.NEAR:
					_skip(pending, leftover)
				Grade.DOOMED:
					_sink(fail_msg)
				_:
					in_contact = true
					contact_t = leftover
					contact_real = leftover / _judge_scale()
					_ripple(stone.position, 0.5)
		else:
			var p := _hop_pos(u)
			var dir := p - stone.position
			stone.position = p
			if dir.length() > 0.01:
				stone.rotation = lerp_angle(stone.rotation, dir.angle() * 0.5 * float(feel["tilt"]), minf(1.0, 14.0 * delta))
	# Presentation only: the stone draws its own arc shape between the same contact points
	stone.airborne = not in_contact and state == State.FLYING
	stone.hop_u = clampf(hop_t / hop_time, 0.0, 1.0)
	stone.hop_h = hop_height
	var drawn: Vector2 = stone.drawn_position()
	var prev: Vector2 = trail.get_point_position(trail.get_point_count() - 1) if trail.get_point_count() > 0 else drawn
	trail.add_point(drawn)
	while trail.get_point_count() > (40 if flying_long else 20):
		trail.remove_point(0)
	if flying_long:
		flight_fx_t -= delta
		if flight_fx_t <= 0.0:
			flight_fx_t = 0.08
			if not biome.t("trail"):
				_sparkles(drawn)
		# The flight pays out while it lasts: points and a coin at even steps along the arc
		var done := FLY_TICKS - fly_ticks_left
		if fly_ticks_left > 0 and stone.hop_u >= lerpf(FLY_TICK_FROM, FLY_TICK_TO, float(done) / float(FLY_TICKS - 1)):
			_fly_tick(drawn)
	var vel := drawn - prev
	if flight_trail:
		var target_a := 0.85 if flying_long else 0.0
		flight_trail.modulate.a = move_toward(flight_trail.modulate.a, target_a, delta * 4.0)
		flight_trail.position = drawn
		if vel.length() > 0.5:
			flight_trail.rotation = vel.angle()
	if wings:
		wings.visible = flying_long
		if flying_long:
			wings.position = drawn + Vector2(0, -6)
			var flap := 0.85 + 0.15 * sin(ui_time * 22.0)
			wings.scale = Vector2(0.42, 0.42 * flap)


## PERFECT window in real seconds: the streak-driven window plus the hidden adaptive adjustment
func _perfect_window() -> float:
	if not adaptive_on or state != State.FLYING:
		return perfect_win
	var dw := float(adaptive.levers["window"])
	if dw < 0.0:
		return maxf(minf(perfect_win, AdaptiveScript.WINDOW_FLOOR), perfect_win + dw)
	return perfect_win + dw


## Streak-driven window: a PERFECT counts toward the next narrowing step,
## an EARLY/LATE wins back half the way to the base window.
func _update_window(perfect: bool) -> void:
	if perfect:
		tighten_count += 1
		if tighten_count >= PERFECT_TIGHTEN_EVERY:
			tighten_count = 0
			perfect_win = maxf(PERFECT_WINDOW_MIN, perfect_win - PERFECT_TIGHTEN_STEP)
	else:
		tighten_count = 0
		perfect_win += (PERFECT_WINDOW - perfect_win) * 0.5


## Base points of a PERFECT at a speed level and PERFECT window (before the multiplier)
func _perfect_points(level: int, window: float) -> int:
	var base := POINTS_PERFECT + level - 1
	var tight_ms := maxf(0.0, (PERFECT_WINDOW - window) * 1000.0)
	return base + roundi(base * tight_ms * TIGHT_BONUS_PER_MS)


## Rhythm for a skip count (before heavy stone, rhythm events and breathers)
static func base_hop_time(n: int) -> float:
	if n > FLOOR_AT:
		return lerpf(FLOOR_HOP, LATE_HOP, clampf((float(n) - FLOOR_AT) / (LATE_AT - FLOOR_AT), 0.0, 1.0))
	var p := clampf(float(n - 1) / (FLOOR_AT - 1.0), 0.0, 1.0)
	return FLOOR_HOP + (START_HOP - FLOOR_HOP) * (1.0 - p) * (1.0 - p)


## The note (semitones) of the PERFECT sound for this PERFECT streak: the throwable's melody rises
## one note every "climb" PERFECTs; past its last note it plays a turn around the top notes
static func perfect_note(f: Dictionary, streak: int) -> float:
	var notes: Array = f["melody"]
	var i := maxi(0, streak - 1) / maxi(1, int(f["climb"]))
	var top := notes.size() - 1
	if i <= top:
		return float(notes[i])
	var turn := [top - 2, top, top - 1, top - 3, top - 1, top]
	return float(notes[clampi(turn[(i - top - 1) % turn.size()], 0, top)])


## Semitones that move a throwable's PERFECT chime into the key of its music: "key" is the
## music's tonic and "chime" the chime's own root note (both semitones from C), folded to the
## nearest octave so the chime is never shifted more than half an octave
static func chime_shift(f: Dictionary) -> float:
	var d := posmod(int(f["key"]) - int(f["chime"]), 12)
	return float(d - 12 if d > 5 else d)


## Time of a QUICK skip, for a skip that would normally take hop seconds (base = the rhythm's
## base skip time, which sets the tempo)
static func quick_hop_time(hop: float, base: float) -> float:
	var k := clampf((START_HOP - base) / (START_HOP - FLOOR_HOP), 0.0, 1.0)
	var t := hop * lerpf(BREAK_QUICK, BREAK_QUICK_FAST, k)
	return maxf(t, minf(QUICK_FLOOR, hop * QUICK_RATIO_MAX))


## A QUICK hop's time with this map's QUICK strength
func _quick_time(hop: float, base: float) -> float:
	return MapMix.quick_time(hop, quick_hop_time(hop, base), float(mix["quick_scale"]), QUICK_FLOOR)


## Share of rhythm breaks that are QUICK at this tempo (base skip time): half of them while the
## rhythm is slow, fading to none once a fair QUICK skip no longer fits
static func quick_share(base: float) -> float:
	var cutoff := QUICK_FLOOR / QUICK_RATIO_MAX
	return 0.5 * clampf((base - cutoff) / (QUICK_FADE_FROM - cutoff), 0.0, 1.0)


func _near_window() -> float:
	var w := maxf(NEAR_WINDOW_MIN, NEAR_WINDOW - NEAR_STEP * maxi(0, speed_level - TIGHTEN_FROM + 1))
	if adaptive_on and state == State.FLYING:
		w *= float(adaptive.levers["near"])
	if director.teach and state == State.FLYING:
		# Onboarding runs are a little more relaxed
		w *= DirectorScript.TEACH_NEAR
	return w


## Stage index (0 = POND) for a number of skips
func _stage_for(n: int) -> int:
	return mini(n / STAGE_EVERY, STAGES.size() - 1)


func _mult_for(streak: int) -> int:
	var m := 1
	for step in MULT_STEPS:
		if streak >= int(step):
			m += 1
	return m


func _skip(grade: Grade, leftover: float) -> void:
	var perfect := grade == Grade.PERFECT
	if not perfect and near_streak + 1 >= HEAVY_SINK:
		_sink("TOO HEAVY!")
		return
	var landed_flight := flying_long
	if landed_flight:
		_end_flight()
		# A new FLY gauge starts filling: the director pushes its first events (no charge on empty water)
		director.flight_landed()
	skips += 1
	_album_passes()
	var old_mult := mult
	var clutch := false
	if perfect:
		combo += 1
		perfects += 1
		best_combo_run = maxi(best_combo_run, combo)
		clutch = near_streak >= 2
		near_streak = 0
		energy += 1
		energy_risk = false
	else:
		combo = 0
		near_streak += 1
		if energy >= e_show and not energy_saved:
			# The bar's one forgiven slip: it only goes at risk and keeps its charge
			energy_risk = true
			energy_saved = true
			pass  # the FLY gauge itself turns red and says AT RISK
		else:
			_energy_lost()
			energy = 0
	mult = _mult_for(combo)
	top_mult_run = maxi(top_mult_run, mult)
	# Missions: skips landed at the top multiplier, and the all-PERFECT opening stretch
	if mult == MULT_STEPS.size() + 1:
		x5_skips += 1
	if perfect and clean_start == skips - 1:
		clean_start = skips
	var launch := perfect and energy >= e_full
	speed_level = mini(MAX_LEVEL, 1 + skips / LEVEL_EVERY)
	# Points grow with the speed level (level 1 is PERFECT 3 / EARLY or LATE 1), and a
	# PERFECT hit while the window is narrow is worth more
	var gained := _perfect_points(speed_level, perfect_win) * mult if perfect else POINTS_NEAR + speed_level - 1
	if rush.active:
		# Every skip landed inside a RUSH is worth double
		gained *= RushScript.SCORE_MULT
	# The map's gold speciality (the hop that just landed)
	match String(mix["gold"]):
		"quick":
			if perfect and rhythm_break < 0:
				map_gold_count += 1
		"long":
			if perfect and rhythm_break > 0:
				map_gold_count += 1
		"pattern":
			if cur_pattern and rhythm_break != 0 and pattern_breaks == 0:
				map_gold_count += 1
	_update_window(perfect)
	if adaptive_on:
		adaptive.step(score + gained, perfect_win)
	if clutch:
		gained += CLUTCH_BONUS * mult
	# A map's points factor (a harder map pays a little more per skip, an easier one less)
	gained = maxi(1, roundi(float(gained) * float(mix["points"])))
	var was_best := score > best_score
	score += gained
	var at := Vector2(stone.position.x, WATER_Y)

	# Next hop: shorter every skip (faster rhythm), a bit higher and longer on PERFECT,
	# lower and quicker while the stone is heavy
	hop_time = base_hop_time(skips) * float(mix["tempo"])
	cur_base_hop = hop_time
	hop_time *= float(HEAVY_TIME[near_streak])
	if adaptive_on:
		hop_time *= float(adaptive.levers["speed"])
	if director.teach:
		hop_time *= DirectorScript.TEACH_SLOW
	_update_tension()
	# (the hop that just landed was a LONG glide: a map may let the next one slide further)
	var after_long := rhythm_break > 0
	var rf := _rhythm_events(launch, perfect)
	if rhythm_break < 0:
		hop_time = _quick_time(hop_time, cur_base_hop)
	else:
		hop_time = maxf(hop_time * rf, minf(hop_time, QUICK_MIN))
	if not events_busy and not launch and director.resting():
		# The rest part of a wave: the rhythm breathes a little slower
		hop_time *= DirectorScript.REST_SLOW
	hop_speed = minf(MAX_SPEED, BASE_SPEED * (1.0 + 0.012 * skips)) * float(mix["speed"])
	hop_speed *= float(DRAG[near_streak])
	if after_long:
		hop_speed *= float(mix["after_long_speed"])
	hop_height = maxf(MIN_HOP_HEIGHT, HEIGHT_K * hop_time * hop_time)
	# A PERFECT bounces higher (how much is the map's: springy on Candy), EARLY/LATE stay flatter
	hop_height *= float(mix["perfect_arc"]) if perfect else float(mix["near_arc"])
	hop_height *= float(HEAVY_HEIGHT[near_streak])
	# Presentation only: a floaty map arcs higher (same timing)
	hop_height *= float(mix["arc"])
	# Presentation only: the arc clears the obstacle (high over a LONG one, flat under a QUICK one)
	if rhythm_break != 0 and is_instance_valid(break_obstacle):
		var arc := maxf(0.5, float(feel["arc"]))
		if rhythm_break > 0:
			# (the obstacle stands mid-hop: an arc that peaks earlier is a little lower there)
			var mid := arc_shape(0.5, float(mix.get("arc_peak", 0.5)))
			hop_height = maxf(hop_height, (break_obstacle.clear_height() + LONG_CLEAR) / arc / mid)
		else:
			hop_height = minf(hop_height, (break_obstacle.gap_height() - QUICK_CLEAR) / arc)
	cur_event = ""
	cur_pattern = false
	if landed_flight:
		cur_event = "after_flight"
	elif rhythm_break != 0:
		cur_event = "break_long" if rhythm_break > 0 else "break_quick"
		if pattern_breaks > 0:
			pattern_breaks -= 1
			cur_pattern = true
	elif gust_dir != 0 and gust_root.visible:
		cur_event = "tailwind" if gust_dir > 0 else "headwind"
	elif rushing:
		cur_event = "rush"
	# Presentation only: on a windy map the wind shapes the hop (tailwind long and flat, headwind short and high)
	if cur_event == "tailwind":
		hop_height *= float(mix["gust_arc"][0])
	elif cur_event == "headwind":
		hop_height *= float(mix["gust_arc"][1])
	if launch:
		# (a map may make the flight slower and longer to watch: same distance, same free landing)
		var ft := float(mix["flight_time"])
		hop_time = ft
		hop_height = FLIGHT_HEIGHT * float(mix["arc"])
		hop_speed *= FLIGHT_SPEED * FLIGHT_TIME / ft
	elif breather_left > 0:
		# Breather after a flight: a slower rhythm that eases back to normal
		var k := float(breather_left) / float(int(mix["breather"]))
		hop_time *= 1.0 + (BREATHER_SLOW - 1.0) * k
		hop_height *= 1.0 + 0.6 * (BREATHER_SLOW - 1.0) * k
		breather_left -= 1
	hop_from = at
	hop_to_x = at.x + hop_speed * hop_time
	_place_break_obstacle()
	hop_t = clampf(leftover, 0.0, 0.05)
	pending = Grade.NONE
	early_spent = false
	in_contact = false
	stone.position = at
	stone.modulate = HEAVY_TINT[near_streak]
	cue.danger = near_streak >= 2
	cue.special = Color(BREAK_COLOR, 1.0) if rhythm_break != 0 else Color(0, 0, 0, 0)

	# Juice
	var strength := 1.0 if perfect else 0.6
	# The only thing a skip throws up is a small squirt of the map's own liquid: an EARLY tap squirts
	# forward (ahead of the stone), a LATE one backward, a PERFECT one to both sides
	_squirt(at, 0.0 if perfect else (1.0 if tap_early else -1.0), perfect)
	stone.on_skip(perfect, near_streak, 0.0 if perfect else (1.0 if tap_early else -1.0))
	if biome.active:
		# The liquid wets the throwable's lower edge (presentation only)
		stone.biome_touch()
	_pop(score_label, 1.35)
	if perfect:
		_hitstop(0.05)
		zoom_punch = 0.05
		flash_alpha = 0.18
		_shake(0.28 * float(feel["shake"]))
		_play_thr("perfect_chain" if combo >= CHAIN_FROM and thr_sfx.has("perfect_chain") else "perfect",
				pow(2.0, (perfect_note(feel, combo) + chime_shift(feel)) / 12.0))
		music.on_perfect(combo)
		Input.vibrate_handheld(35)
		if launch:
			_start_flight(gained)
			return
		_grade("NICE LANDING!" if landed_flight else "PERFECT!", GOLD, Num.plus(gained), MULT_COLORS[mult - 1])
		if clutch:
			_event("SAVED!", SAVED_COLOR, PRIO_CLUTCH)
			_start_slowmo(0.5, 0.4)
		if mult > old_mult:
			_pop(mult_badge, 1.8)
			_pop(score_label, 1.6)
			_burst(MULT_COLORS[mult - 1])
			_play("perfect", 1.45, -2.0)
			flash_alpha = 0.3
			zoom_punch = 0.08
			_shake(0.2)
		elif mult == MULT_STEPS.size() + 1 and combo % 5 == 0:
			_pop(mult_badge, 1.5)
			zoom_punch = 0.06
		else:
			_pop(mult_badge, 1.25)
	else:
		_shake(0.15 * float(feel["shake"]))
		_play("near", 1.08 if tap_early else 0.92, -3.0)
		_play_thr("skip", fx_rng.randf_range(0.95, 1.03))
		music.on_slip()
		Input.vibrate_handheld(18)
		_grade("EARLY" if tap_early else "LATE", EARLY_COLOR if tap_early else LATE_COLOR, Num.plus(gained), Color.WHITE)
		# Drag: a short hitch, the stone dips and the water grabs it
		_start_slowmo(0.22 + 0.08 * near_streak, 0.55)
		stone.rotation = 0.35
		if near_streak >= 2:
			_bubbles(at)
		if old_mult > 1:
			_mult_lost(old_mult)
		if near_streak == 2:
			_event("HEAVY!", DANGER_FILL, PRIO_HEAVY, "", DANGER_RIM)
			_play("sink", 1.5, -8.0)
			_shake(0.25)
			Input.vibrate_handheld(50)
		elif near_streak == 3:
			_event("LAST CHANCE!", DANGER_FILL, PRIO_LAST, "", DANGER_RIM)
			_play("sink", 1.25, -5.0)
			_shake(0.35)
			Input.vibrate_handheld(70)
	if rhythm_break != 0:
		_event("LONG!" if rhythm_break > 0 else "QUICK!", BREAK_COLOR, PRIO_RHYTHM)
	if director.speed_up(speed_level, cur_base_hop, LATE_HOP * float(mix["tempo"]), events_busy):
		# A new wave after a level up: the rhythm comes back from the rest a step faster
		_event("SPEED UP!", SPEED_UP_COLOR, PRIO_RHYTHM)
		speed_up_hops = 3
		if director.introduced != "" and _learning():
			skill.mark_seen(director.introduced)
		_play("throw", 1.4 + 0.05 * speed_level, -3.0)
	if not was_best and best_score > 0 and score > best_score:
		_event("NEW BEST!", GOLD, PRIO_BEST)
		ghost.pass_by()
		_pop(best_label, 1.6)
		_play("perfect", 1.6, -4.0)
	# The run passes the map's level for the first time: one free word, like PERFECT (once per run)
	var new_level: int = progress.on_skips(skips)
	if new_level > 0:
		_event(Loc.f("LEVEL {n}!", {"n": new_level}), GOLD, PRIO_BEST)
		_play("perfect", 1.8, -4.0)
	_mission_tick()


## Real runs teach and update the skill profile; test runs (demo, autoplay) never touch it
func _learning() -> bool:
	return not (demo or autoplay) and skill != null


## The mechanics the hop in the air belongs to (for the skill profile); a pattern first, then its part
func _skill_mechs() -> Array:
	var m := []
	if cur_pattern:
		m.append("pattern")
	match cur_event:
		"break_long":
			m.append("long")
		"break_quick":
			m.append("quick")
		"tailwind", "headwind", "rush":
			m.append(cur_event)
	if speed_up_hops > 0:
		m.append("speed_up")
	return m


## A judged hop for the skill profile: grade 2 PERFECT, 1 EARLY/LATE, 0 sink; err in seconds (< 0 early)
func _skill_tap(grade: int, err: float) -> void:
	if not _learning():
		return
	skill.record(grade, err * 1000.0, _skill_mechs())
	if speed_up_hops > 0 and grade > 0:
		speed_up_hops -= 1


## In-run tension for the director: a PERFECT streak past this player's usual one and a filling FLY
## gauge add pressure; two slips in a row relax it for the rest of this wave and the next.
func _update_tension() -> void:
	var from: int = skill.streak_from() if _learning() else 10
	var t := clampf(float(combo - from) / 10.0, 0.0, 1.0)
	if energy >= e_show:
		t = maxf(t, 0.8 * float(energy - e_show) / float(e_full - e_show))
	director.tension = t
	if near_streak == 2:
		director.relax()


## Rhythm events (rhythm breaks, patterns, wind gusts, RUSH), scheduled by the event director.
## Returns the factor for the next hop's time. Events only start at calm moments:
## not while the stone is heavy, not on a long flight or the breather after it.
func _rhythm_events(launch: bool, perfect: bool) -> float:
	rhythm_break = 0
	# Hidden adaptive levers: event pressure for the director, RUSH power
	var pressure := float(adaptive.levers.get("pressure", 0.0)) if adaptive_on else 0.0
	var rush_lever := float(adaptive.levers.get("rush", 0.0)) if adaptive_on else 0.0
	director.test = rhythm_test
	if launch:
		if gust_left > 0:
			_end_gust()
		rush.abort()
		rushing = false
		_hide_rush_tag()
		# A long flight sails right over a pending obstacle: no break
		pending_break = 0
		pattern_due = 0
		pattern_armed = false
		break_obstacle = null
		events_busy = true
		director.advance(skips, cur_base_hop, true, pressure)
		return 1.0
	var calm := breather_left == 0 and near_streak < 2
	# RUSH: warning hop (orange streaks), up to 6 quicker skips worth double, then a short breather
	var r: Dictionary = rush.step(perfect, near_streak < 2, gust_left > 0 or breather_left > 0, skips, rush_lever)
	rushing = rush.active
	match String(r["event"]):
		"start":
			# The RUSH tag itself is the callout (no extra chip)
			_clear_event()
			_play("throw", 1.6, -4.0)
			rush_tag.left = rush.hops_left()
			rush_tag.visible = true
			rush_tag.modulate.a = 1.0
			rush_tag.scale = Vector2(0.4, 0.4)
			var tw := create_tween()
			tw.tween_property(rush_tag, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"escaped":
			var bonus: int = roundi(RushScript.ESCAPE_BONUS * mult * float(mix["points"]))
			score += bonus
			rush_clears += 1
			if String(mix["gold"]) == "rush":
				map_gold_count += 1
			_event("RUSH CLEAR!", SAVED_COLOR, PRIO_CLUTCH, Num.plus(bonus))
			_sparkles(Vector2(stone.position.x, WATER_Y))
			_play("perfect", 1.3, -3.0)
			_hide_rush_tag()
		"over":
			# The dots running out already say it: no message
			_hide_rush_tag()
	var factor := 1.0
	var running := false
	if pending_break != 0:
		# The break that was shown one skip ago (its obstacle is on screen now)
		rhythm_break = pending_break
		pending_break = 0
		if pattern_armed:
			# A pattern: one normal skip, then its second break (announced one skip ahead as usual)
			pattern_armed = false
			pattern_due = skips + 1
		factor = float(mix["long_f"]) if rhythm_break > 0 else 1.0
		running = true
	elif rush.busy():
		factor = float(r["factor"])
		running = true
	elif gust_left > 0:
		factor = _gust_step()
		running = true
	elif pattern_due > 0 and skips >= pattern_due:
		pattern_due = 0
		if calm:
			pending_break = pattern_kind
			_spawn_break_obstacle(pending_break)
		running = pending_break != 0
	elif force_break != 0 and calm:
		pending_break = force_break
		force_break = 0
		_spawn_break_obstacle(pending_break)
		running = true
	var busy := running or pattern_due > 0
	director.advance(skips, cur_base_hop, busy, pressure)
	if not busy:
		var w := {"break_long": 1.0, "break_quick": 1.0}
		if adaptive_on:
			# Hidden: the adaptive system may lean the type toward this player's fair challenges
			w = adaptive.event_weights()
		var qs := minf(0.85, quick_share(base_hop_time(skips + 1) * float(mix["tempo"])) * float(mix["qshare"]))
		var picked := "" if events_scripted else String(director.pick(calm, false, qs, speed_level, w, pressure))
		if events_scripted and force_event != "" and calm:
			picked = force_event
			force_event = ""
		if director.introduced != "" and _learning():
			skill.mark_seen(director.introduced)
		if picked == "pattern":
			pattern_breaks = 2
		match picked:
			"long":
				# Decided now for the NEXT hop: its obstacle shows up one skip ahead
				pending_break = 1
				_spawn_break_obstacle(pending_break)
			"quick":
				pending_break = -1
				_spawn_break_obstacle(pending_break)
			"pattern":
				# LONG, a normal skip, then QUICK (LONG again once QUICK no longer fits the tempo)
				pending_break = 1
				pattern_armed = true
				pattern_kind = -1 if quick_share(base_hop_time(skips + 3) * float(mix["tempo"])) > 0.1 else 1
				_spawn_break_obstacle(pending_break)
			"gust":
				_start_gust()
				factor = _gust_step()
			"rush":
				# The next hop is the warning hop (orange streaks), then the RUSH
				rush.request()
		busy = pending_break != 0 or gust_left > 0 or rush.busy() or factor != 1.0
	events_busy = busy
	return factor


## The time factor of the next gust hop (eases in and out)
func _gust_step() -> float:
	var n := int(mix["gust_hops"])
	var k := float(MapMix.gust_ramp(n)[n - gust_left])
	var amp := float(mix["gust_amp"])
	var f := lerpf(1.0, 1.0 + ((GUST_TAIL if gust_dir > 0 else GUST_HEAD) - 1.0) * amp, k)
	gust_left -= 1
	if gust_left == 0:
		if String(mix["gold"]) == "wind":
			# Ridden out to its end
			map_gold_count += 1
		_end_gust()
	return f


## Puts the obstacle for a break that comes on the NEXT hop into the world (one skip ahead).
## kind: 1 = LONG (on the water), -1 = QUICK (overhead). Its spot is set by _place_break_obstacle.
func _spawn_break_obstacle(kind: int) -> void:
	var k := "long" if kind > 0 else "quick"
	var bag: Array = obstacle_bags[k]
	var ids: Array = Obstacles.for_theme(String(theme_cfg["id"]), k)
	# Take turns through the map's obstacles (shuffled), never the same one twice in a row
	bag = bag.filter(func(i): return i in ids)
	if bag.is_empty():
		var last: String = obstacle_bags.get("last_" + k, "")
		bag = ids.duplicate()
		for i in range(bag.size() - 1, 0, -1):
			var j := fx_rng.randi_range(0, i)
			var tmp = bag[i]
			bag[i] = bag[j]
			bag[j] = tmp
		if bag.size() > 1 and bag[0] == last:
			bag.append(bag.pop_front())
	var id: String = bag.pop_front()
	obstacle_bags[k] = bag
	obstacle_bags["last_" + k] = id
	# The creature album picks which creature this break wears (presentation only, its own random
	# stream); the map's older list above stays as the fallback until the album art is in
	var pick := "" if album_off else album.pick(String(theme_cfg["id"]), k, score)
	if pick != "":
		id = pick
	if not force_skins.is_empty():
		id = force_skins.pop_front()
	var o := ObstacleScript.new()
	o.position = Vector2(stone.position.x + VIEW_W, WATER_Y)
	o.setup(id, fx_rng.randf() * TAU)
	o.stone = stone
	o.reacted.connect(_on_obstacle_reacted)
	world.add_child(o)
	# Behind the stone and its trail, above the water
	world.move_child(o, water.get_index() + 1)
	obstacles.append(o)
	break_obstacle = o


## Keeps the break obstacle at the middle of its hop. One skip ahead the hop is predicted (a clean
## skip); when the break hop starts, the spot is exact and the obstacle glides there.
func _place_break_obstacle() -> void:
	if not is_instance_valid(break_obstacle):
		return
	var x := 0.0
	if pending_break != 0:
		var n := skips + 1
		var t := base_hop_time(n) * float(mix["tempo"])
		if adaptive_on:
			t *= float(adaptive.levers["speed"])
		if director.teach:
			t *= DirectorScript.TEACH_SLOW
		var base := t
		t = t * float(mix["long_f"]) if pending_break > 0 else _quick_time(t, base)
		var speed := minf(MAX_SPEED, BASE_SPEED * (1.0 + 0.012 * n)) * float(mix["speed"])
		x = hop_to_x + speed * t * 0.5
	elif rhythm_break != 0:
		x = (hop_from.x + hop_to_x) * 0.5
		# Done with it: the next break gets its own
		break_obstacle.target_x = x
		break_obstacle = null
		return
	else:
		break_obstacle = null
		return
	break_obstacle.target_x = x
	if not break_obstacle.placed:
		break_obstacle.placed = true
		break_obstacle.position.x = x


func _on_obstacle_reacted(o: Node2D) -> void:
	if o.kind == "long":
		_ripple(Vector2(o.position.x, WATER_Y), 0.7, 2, true)


## Ropes reach the top of the screen; obstacles far behind the camera are freed
func _update_obstacles() -> void:
	if obstacles.is_empty():
		return
	var h := get_viewport().get_visible_rect().size.y
	var top := cam.position.y - h * 0.5 / cam.zoom.y - 40.0
	for o in obstacles.duplicate():
		if not is_instance_valid(o):
			obstacles.erase(o)
		elif o.position.x < cam.position.x - VIEW_W:
			obstacles.erase(o)
			if o == break_obstacle:
				break_obstacle = null
			o.queue_free()
		else:
			o.top_y = top


func _hide_rush_tag() -> void:
	if rush_tag.visible:
		var tw := create_tween()
		tw.tween_property(rush_tag, "modulate:a", 0.0, 0.35)
		tw.tween_callback(func(): rush_tag.visible = false)


func _start_gust() -> void:
	gust_dir = 1 if randf() < 0.5 else -1
	if adaptive_on:
		var w: Dictionary = adaptive.event_weights()
		var tw_w: float = float(w["tailwind"]) * (skill.weight("tailwind") if _learning() else 1.0)
		var hw_w: float = float(w["headwind"]) * (skill.weight("headwind") if _learning() else 1.0)
		gust_dir = 1 if randf() < tw_w / (tw_w + hw_w) else -1
	if force_gust_dir != 0:
		gust_dir = force_gust_dir
		force_gust_dir = 0
	if demo:
		# The demo shows both: a headwind first, then a tailwind
		gust_dir = -1 if demo_gusts % 2 == 0 else 1
		demo_gusts += 1
	gust_left = int(mix["gust_hops"])
	var tail := gust_dir > 0
	_play("throw", 0.6 if tail else 0.5, -6.0)
	gust_root.dir = gust_dir
	gust_root.total = gust_left
	gust_root.left = gust_left
	gust_root.visible = true
	gust_root.modulate.a = 1.0
	gust_root.scale = Vector2(0.4, 0.4)
	var tw := create_tween()
	tw.tween_property(gust_root, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _end_gust() -> void:
	gust_left = 0
	if gust_root.visible:
		var tw := create_tween()
		tw.tween_property(gust_root, "modulate:a", 0.0, 0.4)
		tw.tween_callback(func(): gust_root.visible = false)


func _start_flight(gained: int) -> void:
	if _learning():
		skill.flight()
	flying_long = true
	stone.flying_long = true
	flights += 1
	fly_ticks_left = FLY_TICKS
	fly_bonus_left = roundi(flight_bonus(speed_level, mult, int(mix["flight_bonus"])) * float(mix["points"]))
	if String(mix["gold"]) == "fly":
		map_gold_count += 1
	energy = 0
	breather_left = int(mix["breather"])
	flight_fx_t = 0.0
	stone.spin_speed = 45.0
	stone.on_liftoff()
	trail.width = 26.0
	# One number for the whole takeoff: this skip's points plus the flight bonus to come
	_grade("LIFTOFF!", ENERGY_COLOR, Num.plus(gained + fly_bonus_left), GOLD, 100)
	_pop(mult_badge, 1.5)
	_burst(ENERGY_COLOR)
	_start_slowmo(0.8, 0.3)
	flash_alpha = 0.45
	_shake(0.45)
	zoom_punch = 0.08
	_play("perfect", 0.8)
	_play("perfect", 1.6, -4.0)
	_play("throw", 0.7)
	Input.vibrate_handheld(90)
	energy_risk = false
	energy_saved = false
	var tw := create_tween()
	tw.tween_property(fly_meter, "scale", Vector2(1.5, 1.5), 0.12)
	tw.tween_property(fly_meter, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func():
		fly_meter.visible = false
		fly_meter.scale = Vector2.ONE
		fly_meter.modulate.a = 1.0
		energy_shown = false)


func _end_flight() -> void:
	_fly_flush()
	flying_long = false
	stone.flying_long = false
	stone.spin_speed = 26.0
	trail.width = 12.0
	if wings:
		wings.visible = false


func _energy_lost() -> void:
	energy_risk = false
	energy_saved = false
	if not energy_shown:
		return
	energy_shown = false
	var tw := create_tween()
	tw.tween_property(fly_meter, "rotation", 0.08, 0.06)
	tw.tween_property(fly_meter, "rotation", -0.08, 0.08)
	tw.tween_property(fly_meter, "rotation", 0.0, 0.06)
	tw.tween_property(fly_meter, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func():
		fly_meter.visible = false
		fly_meter.modulate.a = 1.0)


func _update_energy(_real_dt: float) -> void:
	var want := state == State.FLYING and not flying_long and energy >= e_show
	if want and not energy_shown:
		energy_shown = true
		fly_meter.visible = true
		_teach_chip("FLY")
		fly_meter.modulate.a = 1.0
		fly_meter.rotation = 0.0
		fly_meter.scale = Vector2(0.3, 0.3)
		var tw := create_tween()
		tw.tween_property(fly_meter, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not energy_shown:
		return
	# Every pip lit = the next PERFECT launches the flight
	var filled := clampi(energy - e_show + 1, 0, e_full - e_show)
	fly_meter.left = filled
	fly_meter.risk = energy_risk
	var ready: bool = filled >= int(fly_meter.total) and not energy_risk
	fly_meter.pulse = ready
	if not ready and fly_meter.scale.x > 0.99:
		fly_meter.scale = Vector2.ONE
	fly_meter.word = "AT RISK" if energy_risk else ("READY!" if ready else "FLY")
	fly_meter.tint = RED if energy_risk else (GOLD if ready else ENERGY_COLOR)


func _burst(color: Color) -> void:
	if burst == null:
		return
	burst.modulate = Color(color, 0.9)
	burst.scale = Vector2(0.3, 0.3)
	burst.rotation = 0.0
	var tw := create_tween()
	tw.tween_property(burst, "scale", Vector2(1.2, 1.2), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(burst, "rotation", 1.2, 1.0)
	tw.parallel().tween_property(burst, "modulate:a", 0.0, 0.7).set_delay(0.3)


func _mult_lost(old_mult: int) -> void:
	mult_badge.modulate = RED
	mult_badge.rotation = 0.2
	var tw := create_tween()
	tw.tween_property(mult_badge, "rotation", 0.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mult_badge, "modulate", Color.WHITE, 0.4)


func _sink(msg: String) -> void:
	fail_msg = msg
	state = State.SINKING
	ghost.active = false
	in_contact = false
	pending = Grade.NONE
	early_spent = false
	sink_timer = 1.4
	sink_vel = Vector2(hop_speed * 0.2, 70.0)
	stone.position.y = maxf(stone.position.y, WATER_Y)
	stone.z_index = -1
	stone.spin_speed = 2.0
	stone.airborne = false
	stone.on_sink()
	# The light streak behind the stone would hang in the air as a straight diagonal line where
	# it went under: fade it out at once
	var trail_tw := create_tween()
	trail_tw.tween_property(trail, "modulate:a", 0.0, 0.1)
	trail_tw.tween_callback(trail.clear_points)
	var at := Vector2(stone.position.x, WATER_Y)
	_sink_splash(at, float(feel["splash"]) * float(feel["sink_splash"]))
	_ripple(at, float(feel["ripple"]), 2, bool(feel["thin"]))
	_shake(0.55 * clampf(float(feel["shake"]), 0.7, 1.3))
	_start_slowmo(0.6, 0.35)
	_play_thr("sink")
	music.sink()
	Input.vibrate_handheld(80)
	if msg != "":
		_grade(msg, DANGER_FILL, "", Color.WHITE, 76, DANGER_RIM)
	_clear_event()
	combo = 0
	near_streak = 0
	cue.danger = false
	cue.special = Color(0, 0, 0, 0)
	rhythm_break = 0
	pending_break = 0
	break_obstacle = null
	rushing = false
	rush.abort()
	_hide_rush_tag()
	if gust_left > 0:
		_end_gust()
	energy = 0
	energy_shown = false
	energy_risk = false
	energy_saved = false
	fly_meter.visible = false
	if flying_long:
		_end_flight()
	if flight_trail:
		flight_trail.modulate.a = 0.0


func _update_sink(delta: float) -> void:
	sink_vel.x = move_toward(sink_vel.x, 0.0, 150.0 * delta)
	stone.position += sink_vel * delta
	# The stone draws its own way of going under (tilt, fade, floating...): see stone.gd
	if trail.get_point_count() > 0:
		trail.remove_point(0)
	if cont_active or revive_ad_busy:
		return
	sink_timer -= delta
	if sink_timer <= 0.0:
		if _revive_offer_ok():
			_offer_continue()
		else:
			_show_result()


# ================================================================= loop

func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	ui_time += real_dt
	_update_time_scale(real_dt)
	_pulse_unopened()
	if login_open and not login_claimed:
		for t in login_tiles.get_children():
			if t.has_meta("today"):
				(t as Control).scale = Vector2.ONE * (1.0 + 0.03 * sin(ui_time * 4.0))
	if cont_active and not paused:
		_update_continue(real_dt)
	if countdown_tween and countdown_tween.is_valid():
		countdown_tween.custom_step(minf(real_dt, COUNT_MAX_DT))
	if paused:
		return
	music.set_heavy(state == State.FLYING and near_streak >= 2)
	music.boost(state == State.FLYING and (rushing or flying_long))
	if demo:
		_demo_tick(real_dt)
	if autoplay and autoplay_taps and state == State.FLYING and pending == Grade.NONE:
		# Taps on the frame closest to touchdown (also works right after touchdown)
		var plan := _demo_grade() if demo else ("E" if autoplay_early else ("L" if autoplay_late else "P"))
		var lead := 0.08 if plan == "E" else (-0.08 if plan == "L" else delta * 0.5)
		if plan != "MISS" and _time_to_touchdown() <= lead:
			_on_tap(false)
	match state:
		State.FLYING:
			_update_flight(delta)
		State.SINKING:
			_update_sink(delta)
	frame_usec = Time.get_ticks_usec()
	ghost.player_pos = stone.position
	# The ghost only shows up when the best score is a few PERFECT skips away
	if state == State.FLYING and best_score > 0 and score <= best_score:
		var per := float(_perfect_points(speed_level, perfect_win) * _mult_for(combo + 1))
		ghost.skips_left = float(best_score - score + 1) / per
	else:
		ghost.skips_left = 99.0
	_update_cue()
	_update_camera(real_dt)
	_update_obstacles()
	_update_hud(real_dt)


## The demo's menu tour: one entry per step, [seconds to wait first, action]
func _demo_plan() -> Array:
	var plan := [[1.8, "menu"]]
	for i in Throwables.all().size():
		plan.append([0.6 if i > 0 else 1.4, "stone+"])
	plan.append([0.7, "stone-"])
	for i in Themes.all().size() + 1:
		plan.append([0.8 if i > 0 else 1.2, "theme+"])
	plan.append([1.4, "play"])
	plan.append([1.3, "throw"])
	return plan


func _demo_tick(real_dt: float) -> void:
	var plan := _demo_plan()
	if demo_step >= plan.size():
		# The run is playing; once the result has shown for a while, end the video.
		# Counted in game frames (not wall-clock time) so it matches a recorded movie.
		if state == State.RESULT:
			demo_end_t += real_dt
			if demo_end_t > 4.0:
				get_tree().quit()
		return
	# Each step waits its own time, counted from the last step
	demo_wait -= real_dt
	if demo_wait > 0.0:
		return
	var step: Array = plan[demo_step]
	demo_step += 1
	demo_wait = float(plan[demo_step][0]) if demo_step < plan.size() else 0.0
	match step[1]:
		"menu":
			_play("click")
			_show_screen("menu")
		"stone+", "stone-", "theme+":
			var b: Control = {"stone+": stone_next, "stone-": stone_prev, "theme+": btn_maps}[step[1]]
			_press(b)
			await get_tree().create_timer(0.15).timeout
			if step[1] == "theme+":
				_change_theme(1)
			else:
				_change_throwable(1 if step[1] == "stone+" else -1)
		"play":
			_press(btn_play)
			_play("throw", 1.3, -6.0)
			_show_screen("play")
		"throw":
			autoplay = true
			_throw()


## The demo's planned grade for the next skip: P = PERFECT, E = EARLY, L = LATE, MISS = no tap
func _demo_grade() -> String:
	var n := skips + 1
	if n >= 44:
		return "MISS"
	if n in [3, 23, 37]:
		return "E"
	if n in [4, 31]:
		return "L"
	return "P"


func _update_cue() -> void:
	var flying := state == State.FLYING
	cue.show_shadow = flying and not in_contact
	cue.shadow_x = stone.position.x
	cue.shadow_height = -stone.position.y
	var t := _time_to_touchdown()
	var lead := CUE_SHOW_TIME * (float(adaptive.levers["cue"]) if adaptive_on and flying else 1.0)
	cue.show_time = lead
	cue.active = flying and not in_contact and pending != Grade.DOOMED and (t <= lead or rhythm_break != 0)
	cue.time_left = t
	cue.perfect_window = _perfect_window() * _judge_scale()
	cue.tightness = clampf((PERFECT_WINDOW - perfect_win) / (PERFECT_WINDOW - PERFECT_WINDOW_MIN), 0.0, 1.0)
	cue.target = Vector2(hop_to_x, WATER_Y)
	cue.queue_redraw()


## Camera height that puts the water line at water_screen of the screen height
func _cam_base_y() -> float:
	var h := get_viewport().get_visible_rect().size.y
	return -(water_screen - 0.5) * h / BASE_ZOOM


func _update_camera(real_dt: float) -> void:
	var target_x := START_POS.x + VIEW_W * 0.25
	if state != State.READY:
		target_x = maxf(target_x, stone.position.x + VIEW_W * 0.15)
		# Look a little further ahead while an obstacle is coming, so it is on screen a skip early
		if is_instance_valid(break_obstacle) and pending_break != 0:
			var want: float = break_obstacle.target_x + break_obstacle.half_width() - VIEW_W * 0.5 + 30.0
			target_x = clampf(want, target_x, stone.position.x + VIEW_W * 0.27)
	cam.position.x = lerpf(cam.position.x, target_x, minf(1.0, 10.0 * real_dt))
	# Long flight: pull back to show the scenery, come back in before the landing tap
	var fk := 1.0 if flying_long and _time_to_touchdown() > 0.75 else 0.0
	flight_k = move_toward(flight_k, fk, real_dt * (1.2 if fk > flight_k else 2.2))
	var ease_k := flight_k * flight_k * (3.0 - 2.0 * flight_k)
	var base_y := _cam_base_y()
	cam.position.y = lerpf(base_y, base_y - 230.0, ease_k)
	# Wind streaks: strong on a long flight, softer during a gust
	gust_vis = move_toward(gust_vis, 1.0 if gust_left > 0 and state == State.FLYING else 0.0, real_dt * 2.0)
	# RUSH streaks: orange from the warning hop on
	rush_vis = move_toward(rush_vis, 1.0 if (rushing or rush.warn) and state == State.FLYING else 0.0, real_dt * 3.0)
	if event_look > 0:
		_update_event_look(ease_k)
	elif ease_k >= gust_vis * 0.55:
		# Long flight, or a RUSH: streaks fly past the way the stone travels
		wind.intensity = maxf(ease_k, rush_vis * float(mix["rush_vis"]))
		wind.use_rush = rush_vis > 0.01 and ease_k < 0.01
		wind.direction = 1.0 + rush_vis * 0.8
		# A RUSH (and its warning hop) streaks right across the stone's path
		wind.band_center = -1.0 if ease_k > 0.01 or rush_vis < 0.01 else (get_viewport().get_canvas_transform() * Vector2(stone.position.x, WATER_Y)).y - 170.0
		wind.tint = Color.WHITE.lerp(RUSH_COLOR, rush_vis * (1.0 - ease_k))
	else:
		# Gust: tinted streaks blow right across the stone's path
		wind.intensity = gust_vis * float(mix["gust_vis"])
		wind.direction = -1.6 if gust_dir > 0 else 1.6
		wind.use_rush = false
		wind.band_center = (get_viewport().get_canvas_transform() * Vector2(stone.position.x, WATER_Y)).y - 170.0
		wind.tint = gust_root.color()
	zoom_punch = move_toward(zoom_punch, 0.0, real_dt * 0.25)
	var z := lerpf(BASE_ZOOM, FLIGHT_ZOOM, ease_k) * (1.0 + zoom_punch)
	if event_look == 2 or event_look >= 4:
		# PREVIEW look 2: the camera tightens a little during a RUSH
		z *= 1.0 + 0.045 * rush_vis * (1.0 - ease_k)
	cam.zoom = Vector2(z, z)
	trauma = maxf(trauma - real_dt * 1.8, 0.0)
	var s := trauma * trauma
	cam.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 20.0 * s


## PREVIEW: drive the chosen gust / RUSH look (scripts/event_fx.gd, scripts/rush_trail.gd).
## Long flights keep their white streaks; gusts and RUSH get no streaks at all.
func _update_event_look(ease_k: float) -> void:
	wind.intensity = ease_k
	wind.use_rush = false
	wind.direction = 1.0
	wind.band_center = -1.0
	wind.tint = Color.WHITE
	var xf := get_viewport().get_canvas_transform()
	event_fx.look = event_look
	event_fx.gust_k = gust_vis * minf(1.0, float(mix["gust_vis"]) / 0.75) * (1.0 - ease_k)
	event_fx.gust_dir = gust_dir if gust_dir != 0 else 1
	event_fx.wind_tint = gust_root.color()
	event_fx.rush_k = rush_vis * (1.0 - ease_k)
	event_fx.rush_hops = rush.hops
	event_fx.map_id = String(theme_cfg.get("id", "lake_morning"))
	event_fx.surface_y = (xf * Vector2(stone.position.x, WATER_Y)).y
	event_fx.stone_pos = xf * stone.position
	rush_trail.style = {4: 2, 7: 0, 8: 6}.get(event_look, event_look)
	# Look 6: the stone itself warms up during a RUSH
	stone.self_modulate = Color.WHITE.lerp(Color("#ffc988"), 0.7 * rush_trail.k) if event_look in [6, 8] else Color.WHITE
	rush_trail.k = rush_vis * (1.0 - ease_k) if rushing or rush.warn or rush_vis > 0.01 else 0.0


func _update_hud(real_dt: float) -> void:
	var meters := int(maxf(0.0, stone.position.x - START_POS.x) / PX_PER_METER)
	shown_score = lerpf(shown_score, float(score), minf(1.0, 14.0 * real_dt))
	if absf(shown_score - score) < 0.5:
		shown_score = score
	score_label.text = Num.fmt(int(round(shown_score)))
	var in_run := state != State.READY
	best_label.visible = score_label.visible and best_score > 0
	var to_go := best_score - score
	if score > best_score:
		best_label.text = "NEW BEST!"
		best_label.add_theme_color_override("font_color", GOLD)
	elif in_run and to_go < maxi(10, best_score / 4):
		# Close to the record: show what is left instead
		best_label.text = Loc.f("{n} TO GO", {"n": Num.fmt(to_go + 1)})
		best_label.add_theme_color_override("font_color", MINT)
	else:
		best_label.text = Loc.f("BEST {n}", {"n": Num.fmt(best_score)})
		best_label.add_theme_color_override("font_color", GOLD)
	_place_cues()
	mult_badge.visible = in_run and state != State.RESULT
	mult_bar.visible = mult_badge.visible
	mult_label.text = Loc.f("COMBO x{n}", {"n": mult})
	mult_style.bg_color = MULT_COLORS[mult - 1]
	if mult_badge_img:
		var bt := Art.tex("ui_badge_x%d" % mult)
		if bt:
			mult_badge_img.texture = bt
	if heavy_icon:
		heavy_icon.visible = state == State.FLYING and near_streak >= 2
		if heavy_icon.visible:
			heavy_icon.rotation = sin(ui_time * 14.0) * 0.12 * (near_streak - 1)
			heavy_icon.scale = Vector2.ONE * (1.0 + 0.08 * sin(ui_time * 9.0))
	var frac := 1.0
	if mult <= MULT_STEPS.size():
		var lo := 0 if mult == 1 else int(MULT_STEPS[mult - 2])
		var hi := int(MULT_STEPS[mult - 1])
		frac = clampf(float(combo - lo) / float(hi - lo), 0.0, 1.0)
	var bw := 292.0 * frac
	mult_fill.size.x = lerpf(mult_fill.size.x, bw, minf(1.0, 12.0 * real_dt))
	mult_fill.color = MULT_COLORS[mini(mult, MULT_COLORS.size() - 1)]
	var danger := 0.0
	if state == State.FLYING:
		danger = [0.0, 0.0, 0.4, 0.65][near_streak]
	var pulse := 0.75 + 0.25 * sin(ui_time * (7.0 + 5.0 * near_streak))
	_update_energy(real_dt)
	danger_level = lerpf(danger_level, danger * pulse, minf(1.0, 8.0 * real_dt))
	danger_mat.set_shader_parameter("intensity", danger_level)
	# Full-screen overlays cost a pass every frame: only draw them while they show something
	danger_rect.visible = danger_level > 0.005
	if ready_root.visible:
		tap_label.scale = Vector2.ONE * (1.0 + 0.06 * sin(ui_time * 4.0))
		tap_label.modulate.a = 0.65 + 0.35 * sin(ui_time * 4.0)
		hint_label.scale = Vector2.ONE * (1.0 + 0.05 * sin(ui_time * 4.0))
		logo.position.y = 260.0 + sin(ui_time * 2.0) * 10.0
		menu_logo.rotation = sin(ui_time * 1.5) * 0.02
		btn_play.scale = Vector2.ONE * (1.0 + 0.03 * sin(ui_time * 3.0)) if btn_play.scale.x > 0.97 else btn_play.scale
		stone.position = START_POS + Vector2(0, sin(ui_time * 2.5) * 6.0)
	if flash_alpha > 0.0:
		flash_alpha = maxf(0.0, flash_alpha - real_dt * 1.5)
	flash_rect.color.a = flash_alpha
	flash_rect.visible = flash_alpha > 0.0


# ================================================================= effects

func _shake(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)


func _start_slowmo(duration: float, scale: float) -> void:
	slowmo_total = duration
	slowmo_left = duration
	slowmo_scale = scale


func _hitstop(duration: float) -> void:
	hitstop_left = maxf(hitstop_left, duration)


func _update_time_scale(real_dt: float) -> void:
	var ts := 1.0
	# Paused: the slow motion and hit stop wait too, so the run goes on exactly as it stopped
	if slowmo_left > 0.0 and not paused:
		slowmo_left -= real_dt
		var k := 1.0 - slowmo_left / slowmo_total
		ts = lerpf(slowmo_scale, 1.0, clampf((k - 0.3) / 0.7, 0.0, 1.0))
	# Learning assist: for new players the first few landings slow down a little
	if _assist_active() and pending == Grade.NONE:
		var t := _time_to_touchdown()
		if t > -NEAR_WINDOW and t < 0.35:
			ts = minf(ts, 0.55)
			# The very first run says when: TAP! as each slowed landing comes
			if first_game_cue != skips:
				first_game_cue = skips
				_event("TAP!", GOLD, PRIO_RHYTHM)
	if hitstop_left > 0.0 and not paused:
		hitstop_left -= real_dt
		ts = 0.05
	if paused:
		ts = 1.0
	Engine.time_scale = ts


func _play(sound: String, pitch := 1.0, volume_db := 0.0) -> void:
	for p in sfx_players:
		if not p.playing:
			p.stream = SFX[sound]
			p.pitch_scale = pitch
			p.volume_db = volume_db
			p.play()
			return


## Loads the current throwable's feel and its own sounds
func _load_thr_feel() -> void:
	var tid: String = thr["id"]
	feel = Throwables.feel(tid)
	music.set_throwable(tid)
	thr_sfx.clear()
	for kind in STONE_SFX:
		var spath := "res://audio/stones/%s_%s.wav" % [tid, STONE_SFX[kind]]
		if ResourceLoader.exists(spath):
			thr_sfx[kind] = load(spath)
	for kind in THR_SFX_KINDS:
		if thr_sfx.has(kind):
			continue
		var path := "res://audio/throwables/%s_%s.wav" % [tid, kind]
		if ResourceLoader.exists(path):
			thr_sfx[kind] = load(path)


## Plays the current throwable's own sound (or the general one if it has none)
func _play_thr(kind: String, pitch := 1.0, volume_db := 0.0) -> void:
	var stream: AudioStream = thr_sfx.get(kind)
	if stream == null:
		_play(THR_SFX_FALLBACK[kind], pitch, volume_db)
		return
	for p in sfx_players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = pitch
			p.volume_db = volume_db
			p.play()
			return


func _particles(pos: Vector2, tex: Texture2D) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.texture = tex
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = false
	p.z_index = 5
	return p


func _emit(p: CPUParticles2D) -> void:
	world.add_child(p)
	p.emitting = true
	get_tree().create_timer(p.lifetime + 0.6).timeout.connect(p.queue_free)


func _ramp(c: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(c, 1.0))
	g.set_color(1, Color(c.lightened(0.3), 0.0))
	return g


## The skip's only effect: a few small drops of the map's liquid, in its color. side: 1 = forward
## (EARLY), -1 = backward (LATE), 0 with both = PERFECT (a matching squirt to each side). The liquid
## sets how the drops move (biomes.gd "drops": count, speed, gravity, lifetime; float_up for goo
## in space): thin water is light and quick, lava and chocolate fewer, slower and heavier.
func _squirt(at: Vector2, side: float, both: bool) -> void:
	var d := [1.0, 1.0, 1400.0, 0.5]
	var up := false
	if biome and biome.active:
		d = biome.prof.get("drops", d)
		up = bool(biome.prof.get("float_up", false))
	var col: Color = Color(theme_cfg["splash"]).lightened(0.15)
	if biome and biome.active and biome.prof.has("squirt_col"):
		col = biome.prof["squirt_col"]
	if blob_tex == null:
		blob_tex = _make_blob_tex()
	# Thick liquids (lava, chocolate, syrup) rise lower and slower in fatter blobs; water is light
	var thick := float(d[0]) < 0.8
	var g := float(d[2])
	var rise := 46.0 if thick else 58.0
	# A map may splash bigger during a RUSH (Lava)
	var big := float(mix["rush_squirt"]) if rushing else 1.0
	rise *= big
	var v := sqrt(2.0 * g * rise)
	var life := clampf(2.0 * v / g, 0.4, 0.75 * sqrt(big))
	var fat := (1.3 if thick else 1.0) * sqrt(big)
	if up:
		# Weightless goo: the jet drifts up and slows, nothing falls back
		g = -30.0
		v = 200.0
		life = 0.7
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	ramp.colors = PackedColorArray([col, col, Color(col, 0.0)])
	var sides := [-1.0, 1.0] if both else [side]
	for sd in sides:
		# The jet: a few connected blobs leaning out to its side
		var jet := _particles(at + Vector2(sd * 14.0, -4.0), blob_tex)
		jet.amount = 7 if thick else 8
		jet.explosiveness = 0.75
		jet.lifetime = life
		jet.direction = Vector2(0.85 * sd, -1.0)
		jet.spread = 7.0
		jet.initial_velocity_min = v * 0.55
		jet.initial_velocity_max = v
		jet.gravity = Vector2(0, g)
		jet.damping_min = 60.0 if up else 0.0
		jet.damping_max = 90.0 if up else 0.0
		jet.scale_amount_min = 0.32 * fat
		jet.scale_amount_max = 0.5 * fat
		jet.color_ramp = ramp
		jet.z_index = 3
		_emit(jet)
		# A few loose droplets thrown wider
		var bits := _particles(at + Vector2(sd * 14.0, -4.0), blob_tex)
		bits.amount = 3 if thick else 5
		bits.lifetime = life
		bits.direction = Vector2(1.3 * sd, -1.0)
		bits.spread = 22.0
		bits.initial_velocity_min = v * 0.5
		bits.initial_velocity_max = v * 0.95
		bits.gravity = Vector2(0, g)
		bits.scale_amount_min = 0.16 * fat
		bits.scale_amount_max = 0.26 * fat
		bits.color_ramp = ramp
		bits.z_index = 3
		_emit(bits)


## The throwable goes under: only the map's own liquid answers, quietly. A low crown of a few
## drops to both sides, one small plop in the middle on water, then two or three bubbles that
## surface and pop where it went down. Thick liquids (lava, chocolate, syrup, bog) rise lower and
## move slower in fatter blobs; weightless goo drifts up. weight: the throwable's splash size.
func _sink_splash(at: Vector2, weight: float) -> void:
	var d := [1.0, 1.0, 1400.0, 0.5]
	var up := false
	if biome and biome.active:
		d = biome.prof.get("drops", d)
		up = bool(biome.prof.get("float_up", false))
	var col: Color = Color(theme_cfg["splash"]).lightened(0.15)
	if biome and biome.active and biome.prof.has("squirt_col"):
		col = biome.prof["squirt_col"]
	if blob_tex == null:
		blob_tex = _make_blob_tex()
	var w := clampf(weight, 0.5, 1.5)
	var thick := float(d[0]) < 0.8
	# Thick liquids: lower and slower (a weaker pull and a shorter rise give a lazy arc)
	var g := float(d[2]) * (0.5 if thick else 1.0)
	var rise := (40.0 if thick else 64.0) * lerpf(0.75, 1.2, w - 0.5)
	var v := sqrt(2.0 * g * rise)
	var fat := 1.3 if thick else 1.0
	if up:
		# Weightless goo: the drops drift up, slow down and fade, nothing falls back
		g = -25.0
		v = 150.0
	var per_side := (4 if thick else 6) + (1 if w > 1.2 else 0)
	for sd in [-1.0, 1.0]:
		for i in per_side:
			var ang := deg_to_rad(fx_rng.randf_range(22.0, 48.0))
			var sp := v * fx_rng.randf_range(0.55, 1.0)
			var vel := Vector2(sd * sin(ang), -cos(ang)) * sp
			_arc_blob(at + Vector2(sd * fx_rng.randf_range(6.0, 14.0), -2.0), vel, g,
					fx_rng.randf_range(0.34, 0.56) * fat, col, up, fx_rng.randf_range(0.0, 0.05))
	if not thick and not up:
		# Water closes over it and throws one small plop straight up
		for i in 2:
			_arc_blob(at + Vector2(fx_rng.randf_range(-3.0, 3.0), -2.0),
					Vector2(fx_rng.randf_range(-15.0, 15.0), -v * fx_rng.randf_range(0.95, 1.15)), g,
					fx_rng.randf_range(0.42, 0.5), col, false, 0.07 + 0.05 * i)
	# Air coming back up: a few small bubbles swell on the surface and pop (one slow fat glug on
	# thick liquids)
	var pops := [[0.35, -8.0, 0.5], [0.7, 12.0, 0.36]] if not thick else [[0.55, 4.0, 0.62]]
	if w > 1.2:
		pops.append([1.0, -16.0, 0.32])
	for b in pops:
		_sink_bubble(at + Vector2(float(b[1]) + sink_vel.x * float(b[0]) * 0.5, -2.0), float(b[0]), float(b[2]) * fat,
				col.lightened(0.25), thick)


## One drop of the sink crown: flies its own arc and slips back into the liquid where it lands
## (never drawn below the surface). Weightless drops drift up and fade instead.
func _arc_blob(at: Vector2, vel: Vector2, g: float, size: float, col: Color, up: bool, delay: float) -> void:
	var spr := Sprite2D.new()
	spr.texture = blob_tex
	spr.position = at
	spr.scale = Vector2(size, size)
	spr.modulate = Color(col, 0.0)
	spr.z_index = 3
	world.add_child(spr)
	var t_end := 0.75 if up else maxf(0.12, 2.0 * -vel.y / g)
	var fly := func(t: float) -> void:
		var damp := exp(-t * 2.5) if up else 1.0
		spr.position = at + vel * t * damp + Vector2(0, 0.5 * g * t * t)
		# A drop stretches a little along its fall
		var s := 1.0 + clampf(absf(vel.y + g * t) / 900.0, 0.0, 0.25)
		spr.scale = Vector2(size / s, size * s)
		if up:
			spr.modulate.a = 1.0 - pow(t / t_end, 2.0)
	var tw := spr.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(spr, "modulate:a", 1.0, 0.03)
	tw.parallel().tween_method(fly, 0.0, t_end, t_end)
	if not up:
		# Back in the liquid: it flattens into the surface
		tw.tween_property(spr, "scale", Vector2(size * 1.3, size * 0.25), 0.07)
		tw.parallel().tween_property(spr, "modulate:a", 0.0, 0.07)
	tw.tween_callback(spr.queue_free)


func _sink_bubble(at: Vector2, delay: float, size: float, col: Color, slow: bool) -> void:
	var spr := Sprite2D.new()
	spr.texture = blob_tex
	spr.position = at
	spr.scale = Vector2(size, size) * 0.2
	spr.modulate = Color(col, 0.0)
	spr.z_index = 2
	world.add_child(spr)
	var grow := 0.45 if slow else 0.22
	var tw := spr.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(spr, "modulate:a", 0.85, 0.05)
	tw.parallel().tween_property(spr, "scale", Vector2(size, size * 0.8), grow).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "scale", Vector2(size * 1.3, size * 0.5), 0.08)
	tw.parallel().tween_property(spr, "modulate:a", 0.0, 0.08)
	tw.tween_callback(spr.queue_free)


## A liquid blob for the skip squirt: a white fill (tinted by the liquid color) with a darker rim and
## a small highlight, so the drops read against their own liquid like the game's outlined art
func _make_blob_tex() -> Texture2D:
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var r := p.distance_to(c) / (n * 0.5)
			if r > 1.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var a := clampf((1.0 - r) * 10.0, 0.0, 1.0)
			var shade := 0.55 if r > 0.72 else 1.0
			if p.distance_to(c + Vector2(-5, -5)) < 3.5:
				shade = 1.0
			img.set_pixel(x, y, Color(shade, shade, shade, a))
	return ImageTexture.create_from_image(img)


## lean: 0 = under the stone, 1 = ahead of it (tapped EARLY), -1 = behind it (tapped LATE)
func _splash(at: Vector2, strength: float, lean := 0.0, drops_k := 1.0) -> void:
	at.x += lean * 46.0
	if biome and biome.splash(at, strength, drops_k):
		return
	var splash_col: Color = theme_cfg["splash"]
	if splash_tex:
		var spr := Sprite2D.new()
		spr.texture = splash_tex
		spr.hframes = 8
		var sc := 0.42 * strength + 0.18
		spr.scale = Vector2(sc, sc)
		spr.position = at + Vector2(0, -splash_tex.get_height() * sc * 0.42)
		spr.modulate = splash_col.lightened(0.25)
		spr.z_index = 4
		world.add_child(spr)
		var tw := create_tween()
		tw.tween_property(spr, "frame", 7, 0.38)
		tw.tween_callback(spr.queue_free)
	var drops := _particles(at, dot_tex)
	drops.amount = maxi(4, int((10 + 16 * strength) * drops_k))
	drops.lifetime = 0.7
	drops.direction = Vector2(0.25 + 0.7 * lean, -1.0)
	drops.spread = 40.0
	drops.initial_velocity_min = 160.0 * strength + 60.0
	drops.initial_velocity_max = 380.0 * strength + 120.0
	drops.gravity = Vector2(0, 1300)
	drops.scale_amount_min = 0.2
	drops.scale_amount_max = 0.5
	drops.color_ramp = _ramp(splash_col.lightened(0.35))
	_emit(drops)


## rings: how many rings; thin: light throwables use the thin ring art (if present) and fainter rings
func _ripple(at: Vector2, strength: float, rings := 2, thin := false) -> void:
	if ring_tex == null:
		return
	var tex := ring_tex
	var flat := 1.0
	if thin and thin_ring_tex:
		tex = thin_ring_tex
	for i in rings:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.position = at + Vector2(0, 3)
		spr.scale = Vector2(0.06, 0.06 * flat)
		# The map's own ring is colored art: drawn as it is
		spr.modulate = Color(Color.WHITE if flat < 1.0 else theme_cfg["foam"], 0.6 if thin and thin_ring_tex == null else 0.9)
		spr.z_index = 1
		world.add_child(spr)
		var tw := create_tween()
		var end := (0.3 + 0.2 * strength) * (1.0 - 0.3 * i)
		tw.tween_interval(0.08 * i)
		tw.tween_property(spr, "scale", Vector2(end, end * flat), 0.8).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(spr, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
		tw.tween_callback(spr.queue_free)


func _sparkles(at: Vector2) -> void:
	var p := _particles(at + Vector2(0, -20), sparkle_tex if sparkle_tex else dot_tex)
	p.amount = 10
	p.lifetime = 0.6
	p.direction = Vector2(0, -1)
	p.spread = 80.0
	p.initial_velocity_min = 160.0
	p.initial_velocity_max = 340.0
	p.gravity = Vector2(0, 500)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.28
	p.color_ramp = _ramp(GOLD)
	_emit(p)


func _bubbles(at: Vector2) -> void:
	var p := _particles(at + Vector2(0, 30), dot_tex)
	p.amount = 18
	p.lifetime = 1.2
	p.explosiveness = 0.4
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 90.0
	p.gravity = Vector2(0, -120)
	p.scale_amount_min = 0.15
	p.scale_amount_max = 0.35
	p.color_ramp = _ramp(Color(theme_cfg["foam"]))
	p.z_index = 0
	_emit(p)


func _puff(at: Vector2, size_k := 1.0) -> void:
	if puff_tex == null:
		return
	var spr := Sprite2D.new()
	spr.texture = puff_tex
	spr.position = at + Vector2(-30, 0)
	spr.scale = Vector2(0.15, 0.15)
	spr.flip_h = true
	world.add_child(spr)
	var tw := create_tween()
	tw.tween_property(spr, "scale", Vector2(0.4, 0.4) * size_k, 0.4).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(spr, "modulate:a", 0.0, 0.4)
	tw.tween_callback(spr.queue_free)


func _pop(c: Control, amount: float) -> void:
	c.scale = Vector2(amount, amount)
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## One payout of a long flight: its share of the bonus goes on the score (the score pops and clicks;
## the total was already shown next to LIFTOFF, so no number of its own)
func _fly_tick(_at: Vector2) -> void:
	var pay := fly_bonus_left / maxi(1, fly_ticks_left)
	fly_ticks_left -= 1
	fly_bonus_left -= pay
	score += pay
	_pop(score_label, 1.12)
	var done := FLY_TICKS - fly_ticks_left
	_play("click", 1.5 + 0.12 * done, -6.0)


## Flight bonus for a liftoff at this speed level and multiplier (the level does not change it)
static func flight_bonus(_level: int, m: int, base: int = FLIGHT_BONUS) -> int:
	return base * m


## Pays the ticks a flight has left at once (it ended before they all came), so the score always
## holds the whole flight bonus
func _fly_flush() -> void:
	score += fly_bonus_left
	fly_bonus_left = 0
	fly_ticks_left = 0


## A game over line's words in the player's language. The lines keep English labels (code compares
## them); the numbers inside "LEVEL 3 > 5", "MASTERY 2" and "WIND 120 m" stay as they are.
func result_line_text(label: String) -> String:
	var re := RegEx.create_from_string("^LEVEL (\\d+) > (\\d+)$")
	var m := re.search(label)
	if m:
		return Loc.f("LEVEL {a} > {b}", {"a": m.get_string(1), "b": m.get_string(2)})
	re = RegEx.create_from_string("^(LEVEL|MASTERY) (\\d+)$")
	m = re.search(label)
	if m:
		return Loc.f(m.get_string(1) + " {n}", {"n": m.get_string(2)})
	re = RegEx.create_from_string("^([A-Z ]+) (\\d+) m$")
	m = re.search(label)
	if m:
		return Loc.f("{what} {n} m", {"what": Loc.t(m.get_string(1)), "n": m.get_string(2)})
	return Loc.t(label)


## A rounded colored chip with dark text and a dark rim (same look as the multiplier badge)
func _chip(text: String, color: Color, font_size: int) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Optional art: ui_event_chip, a blank white 400x96 pill (48 px round ends), tinted per event
	var chip_tex := Art.tex("ui_event_chip")
	var sb: StyleBox
	if chip_tex:
		var st := StyleBoxTexture.new()
		st.texture = chip_tex
		st.texture_margin_left = 48.0
		st.texture_margin_right = 48.0
		st.modulate_color = color
		sb = st
	else:
		var sf := StyleBoxFlat.new()
		sf.bg_color = color
		sf.set_corner_radius_all(int(font_size * 0.9))
		sf.set_border_width_all(6)
		sf.border_color = TEXT_DARK
		sb = sf
	sb.content_margin_left = font_size * 0.6
	sb.content_margin_right = font_size * 0.6
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 2.0
	pc.add_theme_stylebox_override("panel", sb)
	var l := _label(font_size, TEXT_DARK, false)
	l.text = text
	pc.add_child(l)
	return pc


## The grade of a skip (PERFECT / EARLY / LATE...) with its points under it, popping above the
## stone. A new grade replaces the one before, so they never stack up.
func _grade(text: String, color: Color, points := "", points_color := Color.WHITE, font_size := 76, rim := TEXT_DARK) -> void:
	if is_instance_valid(grade_node):
		grade_node.queue_free()
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# English words sit on the baseline: a word that reaches lower (Ç, ¡, Й, 完) gets that much more
	# room above its points and goes up by as much, so the points stay where the English ones are
	var gap := _word_gap(text, font_size) if points != "" else 0
	box.add_theme_constant_override("separation", -14 + gap)
	var l := _label(font_size, color, true, rim)
	l.text = text
	l.set_meta("lift", gap)
	_keep_line_height(l, font_size)
	box.add_child(l)
	if points != "":
		var pl := _label(48, points_color)
		pl.text = points
		box.add_child(pl)
	var w := 900.0
	var h := 200.0
	var screen := get_viewport().get_visible_rect().size
	var sp := get_viewport().get_canvas_transform() * stone.position
	box.size = Vector2(w, h)
	box.position = Vector2(clampf(sp.x - w / 2.0, 20.0, screen.x - w - 20.0), clampf(sp.y - 330.0, 590.0, screen.y - 300.0) - gap)
	# A QUICK creature still to be passed flies right through this band: lift the word above it so
	# the creature (often a new album find) and its reaction stay visible
	var ct := get_viewport().get_canvas_transform()
	for o in obstacles:
		if is_instance_valid(o) and o.kind == "quick" and not o.reacted_once:
			var top_y: float = (ct * Vector2(o.position.x, o.position.y - o.quick_top() - 12.0)).y
			# The labels have no size before they enter the tree: estimate the text block's height
			var text_h := font_size * 1.2 + (44.0 if points != "" else 0.0)
			var lifted := minf(box.position.y, top_y - text_h)
			var fly_bottom := fly_meter.position.y + fly_meter.size.y + 8.0 if fly_meter.visible else -INF
			if lifted >= fly_bottom:
				box.position.y = lifted
			else:
				# The FLY gauge is above: keep the height and step aside to the right. The creature
				# is passed right above the stone, which the camera keeps at the same screen spot,
				# so the word goes past half a creature plus half the word right of the stone
				# The text is centered in a wide box: keep the word itself (about 400 px) on screen
				box.position.x = clampf(sp.x + 480.0 - w / 2.0, 20.0, screen.x - w / 2.0 - 230.0)
	box.pivot_offset = Vector2(w / 2.0, h / 2.0)
	box.scale = Vector2(0.4, 0.4)
	hud_root.add_child(box)
	grade_node = box
	var tw := box.create_tween()
	tw.tween_property(box, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "position:y", box.position.y - 70.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(box, "modulate:a", 0.0, 0.3).set_delay(0.25)
	tw.tween_callback(box.queue_free)


## A short event callout (HEAVY!, QUICK!, SAVED!...): one or two words of free lettering in the same
## style as the PERFECT grade (no box), just under the water line. Only one at a time; a less
## important event does not push out a more important one that just appeared.
func _event(text: String, color: Color, prio: int, points := "", rim := TEXT_DARK) -> void:
	if is_instance_valid(event_chip) and event_prio > prio and ui_time - event_born < 0.6:
		return
	_clear_event()
	var teach := _teach_line(text)
	if teach != "" and points == "":
		points = teach
	var chip := VBoxContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap := _word_gap(text, 60) if points != "" else 0
	chip.set_meta("gap", gap)
	chip.add_theme_constant_override("separation", -12 + gap)
	if text != "":
		var l := _label(60, color, true, rim)
		l.text = text
		l.set_meta("lift", gap)
		_keep_line_height(l, 60)
		chip.add_child(l)
	if (teach != "" and points == teach) or text == "":
		# A teaching line stays a little longer than a callout
		chip.set_meta("teach", true)
	if points != "":
		var pl := _label(40, Color.WHITE)
		pl.text = points
		chip.add_child(pl)
	chip.modulate.a = 0.0
	hud_root.add_child(chip)
	event_chip = chip
	event_prio = prio
	event_born = ui_time
	chip.scale = Vector2(0.4, 0.4)
	var tw := chip.create_tween()
	tw.tween_property(chip, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(chip, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.6 if chip.has_meta("teach") else 0.75)
	tw.tween_property(chip, "modulate:a", 0.0, 0.25)
	tw.tween_callback(chip.queue_free)


## A word over its points: when the word gets a little smaller to fit, its line keeps the height it
## had, so the points stay where they are
func _keep_line_height(l: Label, font_size: int) -> void:
	if Loc.lang != "en":
		l.custom_minimum_size.y = (load(Loc.GAME_FONT) as Font).get_height(font_size)


## The extra room between an in-run word and its points outside English (see _grade): as much as
## the word's ink reaches lower than English capitals do (Ç, ¡, Й, 完, Indic vowel signs)
func _word_gap(text: String, font_size: int) -> int:
	if Loc.lang == "en" or text == "":
		return 0
	return clampi(ceili(Loc.ink_below(tr(text), font_size) - 0.04 * font_size), 0, 32)


func _clear_event() -> void:
	if is_instance_valid(event_chip):
		event_chip.queue_free()
	event_chip = null
	event_prio = -1


## Fixed homes for the in-run cues, so they never pile up at the stone:
## - grade (PERFECT / EARLY / LATE + points): above the stone (see _grade)
## - FLY gauge: the sky band above the grade zone, centered
## - event chip (QUICK/LONG SKIP, HEAVY, NEW BEST...): one row in the near water
## - timed tag with dots (wind, RUSH): one row under that
## Variants B and C were tried for the screenshots (--layout=B / C).
func _place_cues() -> void:
	var screen := get_viewport().get_visible_rect().size
	var ct := get_viewport().get_canvas_transform()
	var water_y := (ct * Vector2(0, WATER_Y)).y
	var stone_x := (ct * stone.position).x
	var land_x := (ct * Vector2(hop_to_x, WATER_Y)).x
	# Fixed x (the screen center, just right of the stone): nothing jumps from skip to skip
	var chip_pos := Vector2(screen.x / 2.0, water_y + 95.0)
	var tag_pos := Vector2(screen.x / 2.0, water_y + 200.0)
	var fly_pos := Vector2(screen.x / 2.0, water_y - 720.0)
	match cue_layout:
		"D":
			# Less water: tags hug the water line, the FLY gauge has a fixed home high in the sky
			chip_pos = Vector2(screen.x / 2.0, water_y + 60.0)
			tag_pos = Vector2(screen.x / 2.0, water_y + 175.0)
			fly_pos = Vector2(screen.x / 2.0, water_y - fly_above)
		"B":
			# Everything centered on the screen, tags in the sky to the right
			chip_pos = Vector2(screen.x / 2.0, water_y + 95.0)
			tag_pos = Vector2(screen.x * 0.72, water_y - 560.0)
			fly_pos = Vector2(screen.x * 0.28, water_y - 560.0)
		"C":
			# Each cue under its own thing: chip under the landing ring, tag under the stone
			chip_pos = Vector2(land_x, water_y + 95.0)
			tag_pos = Vector2(stone_x, water_y + 200.0)
			fly_pos = Vector2(screen.x / 2.0, 520.0)
	# Never closer to the top HUD than this
	fly_pos.y = maxf(fly_pos.y, 670.0)
	if is_instance_valid(event_chip):
		var sz := event_chip.get_combined_minimum_size()
		event_chip.size = sz
		event_chip.pivot_offset = sz / 2.0
		event_chip.position = Vector2(clampf(chip_pos.x - sz.x / 2.0, 24.0, screen.x - sz.x - 24.0), chip_pos.y - int(event_chip.get_meta("gap", 0)))
	for tag in [gust_root, rush_tag, fly_meter]:
		if not tag.visible:
			continue
		var at: Vector2 = fly_pos if tag == fly_meter else tag_pos
		tag.position = Vector2(clampf(at.x - tag.size.x / 2.0, 24.0, screen.x - tag.size.x - 24.0), at.y)
	if gust_root.visible:
		gust_root.left = gust_left + (1 if state == State.FLYING and gust_left > 0 else 0)
	if rush_tag.visible and rush.active:
		rush_tag.left = rush.hops_left()


# ================================================================= result / reset

func _show_result() -> void:
	state = State.RESULT
	music.result()
	Engine.time_scale = 1.0
	slowmo_left = 0.0
	hitstop_left = 0.0
	pause_btn.visible = false
	result_ready_at = _now() + RESULT_OPEN_GUARD
	var old_best := best_score
	# NEW BEST is the one shared record (the best over all maps)
	var new_best := score > best_score
	var mid := String(theme_cfg["id"])
	if new_best:
		best_score = score
	best_skips = maxi(best_skips, skips)
	if not (demo or autoplay):
		best_meters = maxi(best_meters, int(maxf(0.0, stone.position.x - START_POS.x) / PX_PER_METER))
		# Per-map records are still kept in the save, but nothing shows them any more
		map_best[mid] = maxi(int(map_best.get(mid, 0)), score)
		map_meters[mid] = maxi(int(map_meters.get(mid, 0)), best_meters)
		overall_best = maxi(overall_best, best_score)
		album.end_run(mid, score)
	best_combo = maxi(best_combo, best_combo_run)
	# Test runs (demo, autoplay) never touch the player's real record or ghost
	var test_run := demo or autoplay
	if adaptive_on:
		adaptive.end_run(score, skips, _stage_for(skips), best_combo_run, fail_msg, Time.get_unix_time_from_system())
	if _learning():
		var killer := ""
		var mechs := _skill_mechs()
		if not mechs.is_empty():
			killer = {"tailwind": "gust", "headwind": "gust"}.get(mechs[0], mechs[0])
		skill.end_run(best_combo_run, killer)
		if adaptive_debug:
			print(skill.debug_line())
		if adaptive_debug:
			print("[adaptive] run ended: score %d skips %d %s" % [score, skips, fail_msg])
	# The first run ever has no RETRY: its result leads to the menu. The missions do not open by
	# themselves on that first day (the menu's pulsing button points at them instead).
	btn_retry.visible = not first_run
	if first_run and not test_run:
		missions.mark_auto_opened(_today())
	first_run = false
	result_new_best = new_best and score > 0
	if not test_run:
		ad_rules.note_game_over()
		latency.end_run()
		first_game_done = true
		rate.note_run(_today())
		rate.on_run_end(new_best and score > 0, Time.get_unix_time_from_system())
		assist = false
	ghost.finish(new_best and score > 0 and not test_run)
	# Gold for this run (test runs show it but never keep it)
	var lines := Gold.breakdown({"score": score, "new_best": new_best and score > 0})
	# The map's gold speciality (one line, only when it pays)
	var mcount := map_gold_count
	if String(mix["gold"]) == "distance":
		mcount = int(maxf(0.0, stone.position.x - START_POS.x) / PX_PER_METER)
	var mline := MapMix.gold_line(mix, mcount)
	if not mline.is_empty():
		lines.insert(1, mline)
	if not test_run:
		Analytics.log_event("run_end", {"map": mid, "stone": String(thr["id"]), "score": score,
			"skips": skips, "score_band": Analytics.score_band(score), "new_best": new_best,
			"revived": revived})
	# Map stars reached this run (kept only by real runs)
	lines.append_array(progress.end_run({"map": mid, "throwable": String(thr["id"]), "score": score, "skips": skips,
		"perfects": perfects, "flights": flights, "rush_clears": rush_clears}, not test_run))
	# Creatures found this run and any map set completed
	lines.append_array(album.reward_lines())
	# Daily missions finished by this run, the all-3 bonus and rank ups (kept only by real runs)
	lines.append_array(_mission_lines(missions.end_run(_mission_stats(), not test_run)))
	# Diamonds this run brought (a MASTER reached, legendary creatures): one line, its words naming
	# what paid, like the GOAL line
	var dwords := []
	var dn := 0
	for l in lines:
		if String(l["label"]) == Mastery.title(Mastery.MAX):
			dwords.append(Loc.t("MASTER"))
			dn += Diamonds.MASTER
	var legend := 0
	for id in album.run_found:
		if String(AlbumScript.entry(id).get("tier", "")) == "legendary":
			legend += 1
	if legend > 0:
		dwords.append(Loc.t("LEGENDARY") if legend == 1 else Loc.f("LEGENDARY x{n}", {"n": legend}))
		dn += Diamonds.LEGENDARY * legend
	if dn > 0:
		lines.append({"label": "  ".join(dwords), "count": 0, "gold": 0, "dia": dn})
		if not test_run:
			dia.add(dn)
	# x2 can double the SCORE line (the first line) once, ad only, a few times a day
	result_score_gold = int(lines[0]["gold"])
	_set_x2(false)
	x2_busy = false
	var earned := Gold.total(lines)
	result_earned = earned
	result_settled = false
	result_coins_flown = false
	shown_gold = gold
	gold_label.text = Num.fmt(gold)
	if not test_run:
		gold += earned
		_save()
	_fill_result_lines(lines)
	result_ribbon.visible = new_best and score > 0
	result_score.text = Num.fmt(score) if demo else "0"
	# The run's HUD hides behind the panel so the numbers show only once
	score_label.visible = false
	_clear_event()
	result_gold_end = float(gold) if not test_run else shown_gold + earned
	# Count the score up, then celebrate a new record
	if result_tween:
		result_tween.kill()
	var count := create_tween()
	result_tween = count
	count.tween_interval(0.2)
	if not demo:
		count.tween_method(func(v: float): result_score.text = Num.fmt(int(round(v))), 0.0, float(score), clampf(0.25 + score * 0.002, 0.3, 0.8))
	# Make sure the final number always lands, even if a frame of the count is skipped
	count.tween_callback(func(): result_score.text = Num.fmt(score))
	if new_best and score > 0:
		result_ribbon.scale = Vector2.ZERO
		count.tween_callback(func():
			_play("record", 1.0, -3.0)
			result_ribbon.scale = Vector2(1.4, 1.4))
		count.tween_property(result_ribbon, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Then the gold lines pop in one by one, the total counts up and coins fly to the counter
	for l in result_lines.get_children():
		count.tween_callback(func() -> void:
			l.modulate.a = 1.0
			l.scale = Vector2(1.15, 1.15)
			if l.get_meta("level_up", false):
				_play("level_up", 1.0, -5.0)
			else:
				_play("click", 1.4, -6.0))
		count.tween_property(l, "scale", Vector2.ONE, 0.09)
	count.tween_callback(func() -> void:
		result_total.modulate.a = 1.0
		result_total.pivot_offset = result_total.size / 2.0
		_pop(result_total, 1.25))
	count.tween_method(func(v: float) -> void: result_total_label.text = Num.plus(int(round(v))), 0.0, float(earned), clampf(0.15 + earned * 0.002, 0.25, 0.5))
	count.tween_callback(func() -> void:
		result_total_label.text = Num.plus(earned)
		_result_coins(0.3, 0.4))
	# The card counts as settled once the coins have reached the counter
	count.tween_interval(0.75)
	count.tween_callback(_finish_result)
	gold_root.visible = true
	result_root.visible = true
	result_panel.scale = Vector2(0.6, 0.6)
	result_root.modulate.a = 0.0
	var tw2 := create_tween()
	tw2.tween_property(result_panel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.parallel().tween_property(result_root, "modulate:a", 1.0, 0.2)


## Coins fly from the card's total into the counter, which then counts up to the new amount.
func _result_coins(delay: float, duration: float) -> void:
	if result_coins_flown:
		return
	result_coins_flown = true
	_fly_coins(result_earned, duration * 0.9)
	var from := shown_gold
	var to := result_gold_end
	if gold_tween:
		gold_tween.kill()
	gold_tween = create_tween()
	gold_tween.tween_interval(delay)
	gold_tween.tween_method(func(v: float) -> void: gold_label.text = Num.fmt(int(round(v))), from, to, duration)
	gold_tween.tween_callback(func() -> void:
		shown_gold = to
		gold_label.text = Num.fmt(int(round(to)))
		_pop(gold_coin, 1.3)
		if shown_dia != dia.count:
			_count_dia()
		_play("gold", 1.0, -8.0))


## Ends the game over count-up: every line, the score and the total land at once, the coins
## race to the counter if they had not gone yet. Gold itself was already saved in _show_result.
## After this a short guard passes, then the next tap closes the card.
func _finish_result() -> void:
	if result_settled or state != State.RESULT:
		return
	result_settled = true
	if result_tween:
		result_tween.kill()
		result_tween = null
	result_panel.scale = Vector2.ONE
	result_root.modulate.a = 1.0
	result_score.text = Num.fmt(score)
	if result_ribbon.visible and result_ribbon.scale != Vector2.ONE:
		if result_ribbon.scale == Vector2.ZERO:
			_play("record", 1.0, -3.0)
		result_ribbon.scale = Vector2.ONE
	for l in result_lines.get_children():
		(l as Control).modulate.a = 1.0
		(l as Control).scale = Vector2.ONE
	result_total.modulate.a = 1.0
	result_total.scale = Vector2.ONE
	result_total_label.text = Num.plus(result_earned)
	_result_coins(0.05, 0.2)
	result_ready_at = _now() + RESULT_CLOSE_GUARD
	_show_x2()
	_maybe_rate_prompt()


## True while the settled card still offers the player something to take (an unused x2, or one
## whose ad is running): then empty-space taps must not close the card
func _result_waiting() -> bool:
	return x2_busy or x2_btn.visible


func _show_x2() -> void:
	# x2 needs an ad ready to show (offline or none loaded: the card is as without x2)
	var ok := not (demo or autoplay) and dia.can_x2(_today(), result_score_gold) and Ads.rewarded_ready("double_gold")
	_set_x2(ok)
	if not ok:
		return
	x2_btn.scale = Vector2(0.4, 0.4)
	var tw := create_tween()
	tw.tween_property(x2_btn, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## x2 tapped: a rewarded ad (scripts/ads.gd), then the SCORE line doubles, the total counts up and
## the extra coins fly to the counter. Once per card.
func _use_x2() -> void:
	if x2_busy or not x2_btn.visible:
		return
	x2_busy = true
	_press(x2_btn)
	Ads.show_rewarded(get_tree(), "double_gold", func(ok: bool) -> void:
		if not ok or state != State.RESULT:
			x2_busy = false
			return
		dia.use_x2(_today())
		var extra := result_score_gold
		gold += extra
		_save()
		# The x2 goes; the card keeps its size until it closes (no jump). The card takes taps
		# again after the guard below (busy used to stay on, leaving HOME/RETRY dead)
		x2_btn.visible = false
		x2_busy = false
		if is_instance_valid(result_score_row):
			var gl := result_score_row.get_child(result_score_row.get_child_count() - 1) as Label
			if gl:
				gl.text = Num.plus(result_score_gold * 2)
				_pop(result_score_row, 1.15)
		var from_total := result_earned
		result_earned += extra
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void: result_total_label.text = Num.plus(int(round(v))), float(from_total), float(result_earned), 0.4)
		tw.tween_callback(func() -> void:
			result_total_label.text = Num.plus(result_earned)
			_pop(result_total, 1.2)
			_fly_coins(extra, 0.4)
			get_tree().create_timer(0.3).timeout.connect(func() -> void: _count_gold(0.5)))
		result_ready_at = _now() + RESULT_CLOSE_GUARD)


## The run's gold lines on the game over card, e.g. "SCORE ... +27". Hidden until the count reaches them.
func _fill_result_lines(lines: Array) -> void:
	for c in result_lines.get_children():
		result_lines.remove_child(c)
		c.queue_free()
	# The lines share a fixed area: up to RESULT_LINE_H each, tighter (with a smaller font) when
	# there are more lines than fit, so they never push into the score or the total
	var area := RESULT_LINES_Y.y - RESULT_LINES_Y.x
	var line_h := minf(RESULT_LINE_H, area / maxf(1.0, float(lines.size())))
	var font := int(round(minf(58.0, line_h * 0.78)))
	for l in lines:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.custom_minimum_size = Vector2(RESULT_LINES_W, line_h)
		row.pivot_offset = Vector2(RESULT_LINES_W, line_h) / 2.0
		var name_l := _label(font, TEXT_PANEL, false)
		name_l.set("ink_room", line_h)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# A line with pictures (NEW creatures) shows no count: the pictures are the count, and an
		# "x2" there would read like the x2 button under it
		var counted: bool = int(l["count"]) > 0 and not l.has("icons")
		name_l.text = result_line_text(String(l["label"])) + ("  x%d" % int(l["count"]) if counted else "")
		if l.has("icons"):
			# NEW creatures: the word, then a few of their pictures in a row
			name_l.size_flags_horizontal = Control.SIZE_FILL
			row.add_child(name_l)
			var icons := HBoxContainer.new()
			icons.add_theme_constant_override("separation", 4)
			icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			for id in (l["icons"] as Array).slice(0, 5):
				var ic := _image(Art.tex(id))
				ic.custom_minimum_size = Vector2(line_h * 1.25, line_h)
				icons.add_child(ic)
			row.add_child(icons)
		else:
			row.add_child(name_l)
		if l.has("dia"):
			# Diamonds: the gem, then the number in the diamond colour
			var dic := _diamond_icon(line_h * 0.8)
			dic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(dic)
			var dl := _label(font, DIA_TEXT, false)
			dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			dl.text = Num.plus(int(l["dia"]))
			row.add_child(dl)
		else:
			var gold_l := _label(font, GOLD_TEXT, false)
			gold_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			gold_l.text = "" if l.get("no_gold", false) else Num.plus(int(l["gold"]))
			row.add_child(gold_l)
		if result_lines.get_child_count() == 0:
			result_score_row = row
		# A mastery level reached has its own jingle when its line pops in
		row.set_meta("level_up", String(l["label"]).begins_with("MASTER"))
		row.modulate.a = 0.0
		result_lines.add_child(row)
	result_total_label.text = "+0"
	result_total.modulate.a = 0.0


## A few coins fly from the total on the card up into the gold counter.
func _fly_coins(amount: int, duration := 0.45, from_at = null) -> void:
	var n := clampi(2 + amount / 15, 3, 8)
	var from: Vector2 = from_at if from_at != null else result_coin.get_global_rect().get_center()
	var to := gold_coin.get_global_rect().get_center()
	var face_tex := Art.tex("ui_coin")
	var side_tex := Art.tex("ui_coin_side")
	for i in n:
		var c := _coin_icon(64)
		c.top_level = true
		hud_root.add_child(c)
		c.global_position = from - c.size / 2.0
		var mid := from.lerp(to, 0.5) + Vector2(fx_rng.randf_range(-160.0, 160.0), fx_rng.randf_range(-80.0, 80.0))
		var tw := create_tween()
		tw.tween_interval(i * duration * 0.11)
		tw.tween_method(func(t: float) -> void:
			var a := from.lerp(mid, t)
			var b := mid.lerp(to, t)
			c.global_position = a.lerp(b, t) - c.size / 2.0
			c.scale = Vector2.ONE * lerpf(1.0, 0.7, t)
			# Spins on the way: face, edge, face... (art pack 12: ui_coin_side)
			if c is TextureRect and side_tex:
				(c as TextureRect).texture = side_tex if int(t * 8.0 + i) % 2 == 1 else face_tex, 0.0, 1.0, duration).set_ease(Tween.EASE_IN)
		tw.tween_callback(c.queue_free)


func _reset() -> void:
	state = State.READY
	# A mastery level reached in the last run brings the new look to the next throw
	if stone and stone.art_id != _look(String(thr["id"])):
		_setup_look(stone, thr)
	if result_tween:
		result_tween.kill()
		result_tween = null
	music.menu()
	_cancel_countdown()
	paused = false
	Engine.time_scale = 1.0
	slowmo_left = 0.0
	hitstop_left = 0.0
	skips = 0
	first_game_cue = -1
	combo = 0
	best_combo_run = 0
	x5_skips = 0
	clean_start = 0
	creatures_run = 0
	score = 0
	shown_score = 0.0
	mult = 1
	top_mult_run = 1
	near_streak = 0
	cue.danger = false
	cue.special = Color(0, 0, 0, 0)
	rhythm_break = 0
	pending_break = 0
	break_obstacle = null
	for o in obstacles:
		if is_instance_valid(o):
			o.queue_free()
	obstacles.clear()
	pattern_kind = 0
	pattern_due = 0
	pattern_armed = false
	gust_left = 0
	gust_dir = 0
	director.reset()
	events_busy = false
	gust_vis = 0.0
	rushing = false
	rush_vis = 0.0
	rush.reset()
	rush_tag.visible = false
	gust_root.visible = false
	_clear_event()
	if is_instance_valid(grade_node):
		grade_node.queue_free()
	energy = 0
	breather_left = 0
	flight_k = 0.0
	flying_long = false
	energy_shown = false
	energy_risk = false
	energy_saved = false
	fly_meter.visible = false
	trail.width = 12.0
	if wings:
		wings.visible = false
	if flight_trail:
		flight_trail.modulate.a = 0.0
	perfects = 0
	rush_clears = 0
	flights = 0
	fly_ticks_left = 0
	fly_bonus_left = 0
	in_contact = false
	pending = Grade.NONE
	early_spent = false
	stone.position = START_POS
	stone.rotation = 0.0
	stone.scale = Vector2.ONE
	stone.modulate = Color.WHITE
	stone.z_index = 0
	stone.spin_speed = 4.0
	stone.reset_feel()
	stone.idle = true
	trail.clear_points()
	ghost.stop()
	cam.position = Vector2(START_POS.x + VIEW_W * 0.25, _cam_base_y())
	result_root.visible = false
	pause_root.visible = false
	pause_btn.visible = false
	ready_root.visible = true
	howto_root.visible = false
	speed_level = 1
	if gold_tween:
		gold_tween.kill()
	shown_gold = gold
	gold_label.text = Num.fmt(gold)
	gold_label.modulate = Color.WHITE
	shown_dia = dia.count
	dia_label.text = Num.fmt(dia.count)
	revived = false
	revive_ad_busy = false
	cont_active = false
	cont_root.visible = false
	_set_x2(false)
	x2_busy = false
	_refresh_lock()
	perfect_win = PERFECT_WINDOW
	tighten_count = 0
	contact_real = 0.0
	cue.perfect_window = _perfect_window()
	_show_screen(screen)
	world.process_mode = Node.PROCESS_MODE_INHERIT
