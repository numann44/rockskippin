extends RefCounted
## Hidden adaptive record system ("director").
##
## Reads a local player profile and decides, per player and per skip, one small invisible lever: how
## many rhythm events (LONG, QUICK, wind, patterns, RUSH) the event director places close to the record.
## Nothing here is ever shown to the player: no text, color, sound or effect depends on it.
## It never touches the PERFECT window, the EARLY/LATE window, the rhythm, the cue or RUSH because of
## the record (only the new-player warm-up below makes those a little easier).
##
## Decision flow (once per run, then eased per skip):
## 1. Natural chance: from the recent scores (log-normal fit) estimate the chance p_nat that the
##    player beats their record on the next run with no help or pressure.
## 2. Target pace: the plateau confidence (0 = still improving fast ... 1 = hard plateau, a continuous
##    value learned from record gains and pace) sets how many runs a record should take, so a per-run
##    target chance p_target (6 runs for new players up to 15 for mature, plateaued ones), and how many
##    near misses it should take (3 to 8, a real number).
##    The near-miss pressure P (drops with each near miss on this record) caps the intensity.
## 3. Only the difference is applied: intensity = min(P, ln(p_nat / p_target) / EFFECT), never below 0.
##    A player already under the target pace gets nothing. It is scaled by maturity, a per-run jitter
##    and a choke relief (players who tense up near the record get less). It is off for the first
##    NEW_RUNS runs and while the record is under MIN_BEST.
## 4. Where: a closeness ramp from ZONE_LO (85%) of the record shown on this map to the record itself,
##    so most of a run plays the same for everyone. A map with no record yet gets nothing.
## 5. Past the record nothing is added: the extra events fade out within FADE_PER_SKIP steps
##    (2-3 skips). Breaking a record is never punished.
## 6. The intensity (0..1) is the director's "pressure" lever times PRESSURE_MAX: at most x1.15 event
##    budget (director.gd: 1 + PRESSURE_BUDGET * 0.3), patterns and RUSH picked a little more often.
##    Only for players who handle events (EVENT_FAIR).
## New players' first runs get a forgiving warm-up (a slightly wider window, slower rhythm) that fades
## with maturity; it is separate from the record and only ever makes the game easier.
##
## All tuning lives in the constants below; tests/adaptive_sim.gd and tests/record_ease_sim.gd check
## them with simulated players. ENABLED = false turns the whole system off (for leaderboards or a
## daily challenge): the game then plays exactly as without it.

const ENABLED := true
const VERSION := 1
const SECTION := "profile"

# ------------------------------------------------------------------ profile
const RECENT := 20  # runs kept for recent form
const NEAR_MISS_SHARE := 0.8  # a run ending at/above this share of best without beating it is a near miss
const QUICK_RETRY_SEC := 4.0  # restart within this many seconds of the result card = quick retry
const AWAY_DAYS := 3  # days away that count as a break (softens the pressure)
const SESSION_GAP := 900.0  # seconds between runs that start a new session
const DECAY := 0.92  # per-run decay of the long-term timing stats (buckets, events)
## Rhythm buckets by base skip time (seconds): slow, medium, fast, floor
const RHYTHM_EDGES := [0.6, 0.45, 0.32]
const RHYTHM_NAMES := ["slow", "medium", "fast", "floor"]
const EVENT_NAMES := ["break_long", "break_quick", "tailwind", "headwind", "rush", "after_flight"]
const DEATH_EDGES := [0.5, 0.8, 0.95, 1.0]  # death map buckets as a share of best

# ------------------------------------------------------------------ maturity (0 = brand new, 1 = experienced)
const MATURE_RUNS := 40.0
const MATURE_DAYS := 4.0
const MATURE_SKIPS := 70.0
const MATURE_W_RUNS := 0.45
const MATURE_W_DAYS := 0.2
const MATURE_W_SKIPS := 0.35

# ------------------------------------------------------------------ warm-up (forgiving first runs)
const WARM_MAX := 0.5  # warm-up strength at maturity 0, fades with (1 - maturity)^2

# ------------------------------------------------------------------ record pressure
## Everything below blends with the plateau confidence c (0..1), no steps:
## pressure right after a record, intended near misses per record, intended runs per record
const BASE_LO := 0.5
const BASE_HI := 1.0
const ATTEMPTS_LO := 3.0
const ATTEMPTS_HI := 8.0
const RUNS_LO := 6.0
const RUNS_HI := 15.0
## Strictness = maturity * (STRICT_BASE + (1 - STRICT_BASE) * plateau): sets the runs and near misses per record
const STRICT_BASE := 0.5
## On a record, c moves by PLATEAU_RATE * (PLATEAU_GAIN - gain) / PLATEAU_GAIN (clamped to ±1 before
## the rate), scaled by maturity: a small gain raises it, a big gain lowers it
const PLATEAU_GAIN := 0.12
const PLATEAU_RATE := 0.18
const CHEAP_RATE := 0.08  # record came with fewer near misses than intended: c up by this per missing one
const CHEAP_RUNS_RATE := 0.12  # a record that came in fewer runs than intended raises c by up to this
const RECORDS_PER_DAY := 3  # from this many records in one day each further one raises c ...
const BUSY_DAY_RATE := 0.06  # ... by this
const AWAY_PLATEAU := 0.15  # back after a break: c down by this
## Intensity 1 cuts the chance of beating the record by about e^EFFECT
const EFFECT := 0.5
## Natural chance estimate: minimum log-score spread and runs needed
const P_NAT_MIN_SD := 0.12
const P_NAT_MIN_RUNS := 5
const NEW_RUNS := 5  # no record pressure at all in a player's first runs
const MIN_BEST := 30  # ... nor while the record on this map is below this
const ZONE_LO := 0.85  # the pressure starts at this share of the record ...
const ZONE_FULL := 1.0  # ... and is at full strength at the record itself
const RUN_JITTER := 0.15  # per-run random strength (±)
const SOFT_FLOOR := 0.15  # softening signals alone never push the pressure below this
const SOFT_STEP_MAX := 0.15  # most the soft signals move the pressure in one run
const SOFT_DECLINE := 0.03  # skill trend declining
const SOFT_QUIT_AFTER_NEAR := 0.06  # left for the menu right after a near miss
const SOFT_STUCK_RUNS := 12  # runs without a record before each further run softens ...
const SOFT_STUCK := 0.04  # ... by this much
const COLD_RUNS := 5  # this many runs in a row ...
const COLD_SHARE := 0.4  # ... under this share of best soften by one near-miss step
const UP_ENGAGED := 0.04  # quick retry after a near miss that got closer
const UP_IMPROVING := 0.03  # skill trend improving
const BIAS_MAX := 0.15  # most the up signals add on top of the base pressure
const CHOKE_RELIEF := 0.5  # share of pressure removed for a player whose spread near the record is 50%+ worse
const ASSIST_AFTER := 1  # (kept for the profile) near misses beyond the intended number
const ASSIST_STEP := 0.35

# ------------------------------------------------------------------ levers
const EASE_PER_SKIP := 0.25  # intensity rise per skip while closing in on the record
const FADE_PER_SKIP := 0.4  # intensity drop per skip past the record (or away from it): gone in 2-3 skips
## Event pressure for the director at intensity 1 (scripts/director.gd: budget x(1 + 0.5 * this) = x1.15;
## it stays under the director's PRESSED_AT, so the calm gap after events never shrinks)
const PRESSURE_MAX := 0.3
const EVENT_FAIR := 0.6  # average event survival needed before events are used at all
## Warm-up levers at full strength (WARM_MAX)
const PERFECT_GAIN := 0.5  # raises the player's own PERFECT chance by up to this share
const WINDOW_WIDEN_MAX := 0.010  # seconds
const WINDOW_FLOOR := 0.022
const NEAR_WIDEN := 0.12
const SLOW_DOWN := 0.06
const DEFAULT_ERR_SD := 30.0  # timing model (ms) before the profile has data

## The profile, saved with the game
var d := {}
## Session (not saved)
var session_started := false
var last_result_unix := 0.0
var last_run_near_miss := false
var last_run_closer := false
var pending_soft := 0.0
## Current run
var active := false
var run_best := 0  # the record this run is paced against: the current map's best
var zone_lo := ZONE_LO
var jitter := 1.0
var pre_cap := 0.0  # record intensity decided for this run (before the closeness ramp)
var warm := 0.0  # new-player warm-up for this run (0..WARM_MAX)
var post_record := false  # past the record in this run
var intensity := 0.0
var levers := {"window": 0.0, "near": 1.0, "speed": 1.0, "pressure": 0.0, "cue": 1.0, "rush": 0.0}
var events_w := 1.0  # 1 = this player handles events, 0 = the pressure lever stays off
var run_peak_window := 0.0
var run_peak_help := 0.0
var run_peak_speed := 0.0
var run_start_unix := 0.0
var _taps := []  # [err ms, grade, rhythm bucket, event name, near record]
var _first_near := false
var _recovered := 0
var _cache_key := -999
var _cache_window := 0.0
var _cache_base := -1.0


func _init() -> void:
	d = _fresh()


static func _fresh() -> Dictionary:
	var rhythm := {}
	for n in RHYTHM_NAMES:
		rhythm[n] = [0.0, 0.0, 0.0]  # decayed count, sum, sum of squares (ms)
	var events := {}
	for n in EVENT_NAMES:
		events[n] = [0.0, 0.0]  # decayed attempts, survivals
	return {
		"version": VERSION,
		# lifetime
		"install_unix": 0.0, "days_played": 0, "last_day": -1, "streak_days": 0, "last_play_unix": 0.0,
		"total_runs": 0, "total_time": 0.0, "total_skips": 0,
		"total_perfect": 0, "total_early": 0, "total_late": 0,
		# record
		"best_score": 0, "best_skips": 0, "best_stage": 0, "last_record_unix": 0.0,
		"runs_since_record": 0, "near_misses_since_record": 0, "closest_miss": 0.0,
		"records_ever": 0, "record_gains": [], "records_today": 0, "records_day": -1,
		"record_history": [],  # last 10: [unix, score, runs taken, near misses taken]
		# recent form: one dictionary per run
		"recent": [],
		# detailed skill
		"rhythm": rhythm, "events": events,
		"choke": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0],  # near record: n, sum, sumsq; elsewhere: n, sum, sumsq
		"recover": [0.0, 0.0],  # after a first EARLY/LATE: recovered with a PERFECT, spiraled into TOO HEAVY
		"death_map": [0, 0, 0, 0, 0],  # runs ending at <50%, 50-80, 80-95, 95-100% of best, beyond
		"death_causes": {},  # "bucket:cause" -> count
		"fatigue": [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0]],  # run 1-3, 4-8, 9+ in a session: runs, sum of score/best
		# engagement
		"sessions": 0, "session_runs": 0, "session_start": 0.0, "runs_today": 0, "today": -1,
		"gap_avg": 0.0, "hours": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
		"retries": 0, "quick_retries": 0, "quits_after_near_miss": 0,
		# skill
		"skill": 0.0, "skill_hist": [],
		# director state
		"plateau": 0.0, "pressure": BASE_LO, "assist": 0.0, "soft": 0.0, "cold_runs": 0,
	}


# ================================================================= persistence

func load_from(cf: ConfigFile, best_score: int, best_skips: int) -> void:
	d = _fresh()
	if cf.has_section(SECTION):
		for k in cf.get_section_keys(SECTION):
			if d.has(k) and typeof(cf.get_value(SECTION, k)) == typeof(d[k]):
				d[k] = cf.get_value(SECTION, k)
	# Older saves had no profile: start it from the saved record
	d["best_score"] = maxi(int(d["best_score"]), best_score)
	d["best_skips"] = maxi(int(d["best_skips"]), best_skips)
	d["version"] = VERSION


func save_to(cf: ConfigFile) -> void:
	if cf.has_section(SECTION):
		cf.erase_section(SECTION)
	for k in d:
		cf.set_value(SECTION, k, d[k])


# ================================================================= derived stats

static func day_of(unix: float) -> int:
	var bias := float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0
	return int(floor((unix + bias) / 86400.0))


static func rhythm_bucket(hop: float) -> String:
	for i in RHYTHM_EDGES.size():
		if hop >= float(RHYTHM_EDGES[i]):
			return RHYTHM_NAMES[i]
	return RHYTHM_NAMES[RHYTHM_NAMES.size() - 1]


func maturity() -> float:
	var m := MATURE_W_RUNS * minf(1.0, float(d["total_runs"]) / MATURE_RUNS)
	m += MATURE_W_DAYS * minf(1.0, float(d["days_played"]) / MATURE_DAYS)
	m += MATURE_W_SKIPS * minf(1.0, float(d["best_skips"]) / MATURE_SKIPS)
	return clampf(m, 0.0, 1.0)


## Pooled timing error of recent runs: (mean ms, < 0 early; spread ms)
func timing() -> Vector2:
	var n := 0.0
	var s := 0.0
	var s2 := 0.0
	for r in d["recent"]:
		var k := float(r.get("taps", 0))
		if k <= 0.0:
			continue
		var mu := float(r["err_mean"])
		var sd := float(r["err_sd"])
		n += k
		s += mu * k
		s2 += (sd * sd + mu * mu) * k
	if n < 10.0:
		return Vector2(0.0, DEFAULT_ERR_SD)
	var mean := s / n
	return Vector2(mean, sqrt(maxf(1.0, s2 / n - mean * mean)))


static func _spread(acc: Array, i0: int) -> float:
	var n := float(acc[i0])
	if n < 8.0:
		return -1.0
	var m := float(acc[i0 + 1]) / n
	return sqrt(maxf(1.0, float(acc[i0 + 2]) / n - m * m))


## Spread (ms) at one rhythm bucket, -1 if unknown
func rhythm_spread(bucket: String) -> float:
	return _spread(d["rhythm"][bucket], 0)


## Survival rate on an event type, -1 if unknown
func event_rate(name: String) -> float:
	var e: Array = d["events"][name]
	return float(e[1]) / float(e[0]) if float(e[0]) >= 4.0 else -1.0


## Spread near the record / spread elsewhere (1 = calm, > 1 = tenses up)
func choke() -> float:
	var near := _spread(d["choke"], 0)
	var other := _spread(d["choke"], 3)
	if near < 0.0 or other < 0.0:
		return 1.0
	return near / other


## Share of first EARLY/LATE taps that were followed by a recovery rather than a spiral
func recovery() -> float:
	var r: Array = d["recover"]
	var n := float(r[0]) + float(r[1])
	return float(r[0]) / n if n >= 4.0 else 0.8


func recent_scores(count: int) -> Array:
	var out := []
	var rec: Array = d["recent"]
	for i in range(maxi(0, rec.size() - count), rec.size()):
		out.append(int(rec[i]["score"]))
	return out


static func median(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	var m := b.size() / 2
	return float(b[m]) if b.size() % 2 == 1 else (float(b[m - 1]) + float(b[m])) / 2.0


## 1 = improving, 0 = flat, -1 = declining (skill now vs 5 runs ago)
func trend() -> int:
	var h: Array = d["skill_hist"]
	if h.size() < 6:
		return 0
	var now := float(h[h.size() - 1])
	var then := float(h[h.size() - 6])
	if then <= 0.0:
		return 0
	var r := now / then
	return 1 if r > 1.08 else (-1 if r < 0.92 else 0)


## Chance to beat the record on the next run with no intervention (log-normal fit of recent scores,
## the newest runs weighted more)
func p_natural() -> float:
	var best := int(d["best_score"])
	var sc := recent_scores(RECENT)
	if best <= 0 or sc.size() < P_NAT_MIN_RUNS:
		return 1.0
	var w := 0.0
	var s := 0.0
	var s2 := 0.0
	for i in sc.size():
		var wi := pow(0.9, sc.size() - 1 - i)
		var x := log(float(sc[i]) + 1.0)
		w += wi
		s += wi * x
		s2 += wi * x * x
	var mu := s / w
	var sd := maxf(P_NAT_MIN_SD, sqrt(maxf(0.0, s2 / w - mu * mu)))
	return 1.0 - _phi((log(float(best) + 1.0) - mu) / sd)


## How strict the target pace is (0..1): new players near 0, mature plateaued players near 1
func strictness() -> float:
	return maturity() * (STRICT_BASE + (1.0 - STRICT_BASE) * float(d["plateau"]))


## Intended runs per record
func target_runs() -> float:
	return lerpf(RUNS_LO, RUNS_HI, strictness())


func attempts() -> float:
	return lerpf(ATTEMPTS_LO, ATTEMPTS_HI, strictness())


func base_pressure() -> float:
	return lerpf(BASE_LO, BASE_HI, float(d["plateau"]))


func p_target() -> float:
	return 1.0 / target_runs()


# ================================================================= session hooks

## Called when a run starts
func session_tick(now_unix: float) -> void:
	if float(d["install_unix"]) <= 0.0:
		d["install_unix"] = now_unix
	var last := float(d["last_play_unix"])
	if not session_started or (last > 0.0 and now_unix - last > SESSION_GAP):
		session_started = true
		d["sessions"] = int(d["sessions"]) + 1
		d["session_runs"] = 0
		d["session_start"] = now_unix
		if last > 0.0 and (now_unix - last) / 86400.0 >= AWAY_DAYS:
			# Back after a break: soften (half the pressure, less plateau), never a reset
			d["plateau"] = maxf(0.0, float(d["plateau"]) - AWAY_PLATEAU)
			pending_soft -= float(d["pressure"]) * 0.5
	if last > 0.0:
		d["gap_avg"] = lerpf(float(d["gap_avg"]), minf(now_unix - last, 86400.0), 0.2)


## The player restarted from the result card
func on_retry(now_unix: float) -> void:
	d["retries"] = int(d["retries"]) + 1
	if last_result_unix > 0.0 and now_unix - last_result_unix <= QUICK_RETRY_SEC:
		d["quick_retries"] = int(d["quick_retries"]) + 1
		if last_run_near_miss and last_run_closer:
			pending_soft += UP_ENGAGED  # engaged and closing in: keep the pressure up a little


## The player went back to the menu from the result card
func on_quit() -> void:
	if last_run_near_miss:
		d["quits_after_near_miss"] = int(d["quits_after_near_miss"]) + 1
		pending_soft -= SOFT_QUIT_AFTER_NEAR
		last_run_near_miss = false


# ================================================================= in-run

## enabled = false records nothing special: the run plays exactly as without the system.
## record = the best score on the map being played (the record the player sees); -1 = the profile's best.
func begin_run(rng: RandomNumberGenerator, now_unix: float, enabled := true, record := -1) -> void:
	session_tick(now_unix)
	run_start_unix = now_unix
	active = enabled and ENABLED
	run_best = record if record >= 0 else int(d["best_score"])
	zone_lo = ZONE_LO
	jitter = 1.0 + rng.randf_range(-RUN_JITTER, RUN_JITTER)
	intensity = 0.0
	levers = {"window": 0.0, "near": 1.0, "speed": 1.0, "pressure": 0.0, "cue": 1.0, "rush": 0.0}
	run_peak_window = 0.0
	run_peak_help = 0.0
	run_peak_speed = 0.0
	_taps = []
	_first_near = false
	_recovered = 0
	_cache_key = -999
	post_record = false
	var m := maturity()
	warm = WARM_MAX * (1.0 - m) * (1.0 - m)
	# Record intensity for this run: only the gap between the natural chance and the target pace,
	# capped by the near-miss pressure. Never negative: the record never makes a run easier.
	pre_cap = 0.0
	if int(d["total_runs"]) >= NEW_RUNS and run_best >= MIN_BEST:
		var need := log(maxf(p_natural(), 1e-4) / p_target()) / EFFECT
		if need > 0.0:
			var relief := clampf((choke() - 1.0) / 0.5, 0.0, 1.0) * CHOKE_RELIEF
			pre_cap = minf(float(d["pressure"]), need) * m * (1.0 - relief)
	_split()
	if active:
		_set_levers(0.04)


## Whether this player handles events well enough for the pressure lever to be used at all
func _split() -> void:
	var ev := 0.0
	var n := 0
	for name in EVENT_NAMES:
		var r := event_rate(name)
		if r >= 0.0:
			ev += r
			n += 1
	events_w = 0.0 if n > 0 and ev / n < EVENT_FAIR else 1.0


## Record intensity at a score (0..1): a ramp from ZONE_LO of the record to the record, nothing past it
func _target(score: int) -> float:
	if run_best <= 0:
		return 0.0
	var frac := float(score) / float(run_best)
	post_record = frac > 1.0
	if post_record:
		return 0.0
	return clampf(pre_cap * smoothstep(ZONE_LO, ZONE_FULL, frac) * jitter, 0.0, 1.0)


## Call after every skip with the new score and the current PERFECT window (seconds)
func step(score: int, base_window: float) -> void:
	if not active:
		return
	var t := _target(score)
	intensity = move_toward(intensity, t, EASE_PER_SKIP if t > intensity else FADE_PER_SKIP)
	_set_levers(base_window)


func _set_levers(base_window: float) -> void:
	# The record only adds events; the warm-up only makes timing easier
	levers["pressure"] = clampf(intensity * events_w, 0.0, 1.0) * PRESSURE_MAX
	levers["window"] = _window_delta(warm, base_window)
	levers["near"] = 1.0 + NEAR_WIDEN * warm
	levers["speed"] = 1.0 + SLOW_DOWN * warm  # factor on skip time
	levers["cue"] = 1.0
	levers["rush"] = 0.0
	run_peak_window = minf(run_peak_window, float(levers["window"]))
	run_peak_help = maxf(run_peak_help, float(levers["window"]))
	run_peak_speed = maxf(run_peak_speed, 1.0 - float(levers["speed"]))


## Warm-up PERFECT window widening (seconds) that raises this player's own PERFECT chance by up to
## PERFECT_GAIN * w (w = 0..1)
func _window_delta(w: float, base_window: float) -> float:
	var key := roundi(clampf(w, 0.0, 1.0) * 40.0)
	if key == _cache_key and is_equal_approx(base_window, _cache_base):
		return _cache_window
	_cache_key = key
	_cache_base = base_window
	_cache_window = 0.0
	if key == 0:
		return 0.0
	var tm := timing()
	var mu := tm.x / 1000.0
	var sd := maxf(0.003, tm.y / 1000.0)
	var k := float(key) / 40.0
	var target := minf(0.999, p_perfect(base_window, mu, sd) * (1.0 + PERFECT_GAIN * k))
	var lo := base_window
	var hi := base_window + WINDOW_WIDEN_MAX * k
	if p_perfect(hi, mu, sd) <= target:
		_cache_window = hi - base_window
	else:
		for n in 16:
			var c := (lo + hi) * 0.5
			if p_perfect(c, mu, sd) < target:
				lo = c
			else:
				hi = c
		_cache_window = (lo + hi) * 0.5 - base_window
	return _cache_window


static func p_perfect(w: float, mu: float, sd: float) -> float:
	return _phi((w - mu) / sd) - _phi((-w - mu) / sd)


static func _phi(x: float) -> float:
	return 0.5 * (1.0 + _erf(x / sqrt(2.0)))


static func _erf(x: float) -> float:
	var s := signf(x)
	x = absf(x)
	var t := 1.0 / (1.0 + 0.3275911 * x)
	var y := 1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-x * x)
	return s * y


## Weights for which rhythm event to place (break_long, break_quick, tailwind, headwind). The record
## system no longer leans the type: always the game's normal splits (the skill profile in skill.gd
## adds its own mild tilt).
func event_weights() -> Dictionary:
	return {"break_long": 1.0, "break_quick": 1.0, "tailwind": 1.0, "headwind": 1.0}


## A judged tap. err in real seconds (< 0 early); grade 2 = PERFECT, 1 = EARLY/LATE, 0 = too early;
## hop = base skip time (seconds); event = one of EVENT_NAMES or ""; score = score before the tap.
func record_tap(err: float, grade: int, hop: float, event: String, score: int) -> void:
	if _taps.size() < 600:
		var near_rec := run_best > 0 and float(score) >= NEAR_MISS_SHARE * float(run_best)
		_taps.append([err * 1000.0, grade, rhythm_bucket(hop), event, near_rec])
	if grade == 2 and _first_near:
		_first_near = false
		_recovered += 1
	elif grade == 1 and not _first_near:
		_first_near = true


# ================================================================= end of run

## Updates the profile and the pressure. cause: "SPLASH!", "SUNK!" or "TOO HEAVY!". Returns true for a new record.
func end_run(score: int, skips: int, stage: int, longest_streak: int, cause: String, now_unix: float) -> bool:
	var play_time := maxf(0.0, now_unix - run_start_unix)
	var day := day_of(now_unix)
	if int(d["last_day"]) != day:
		d["streak_days"] = int(d["streak_days"]) + 1 if int(d["last_day"]) == day - 1 else 1
		d["days_played"] = int(d["days_played"]) + 1
		d["last_day"] = day
	if int(d["today"]) != day:
		d["today"] = day
		d["runs_today"] = 0
	d["runs_today"] = int(d["runs_today"]) + 1
	d["session_runs"] = int(d["session_runs"]) + 1
	var hours: Array = d["hours"]
	var hour := int(posmod(int((now_unix + float(Time.get_time_zone_from_system().get("bias", 0)) * 60.0) / 3600.0), 24))
	hours[hour] = int(hours[hour]) + 1
	d["last_play_unix"] = now_unix
	d["total_runs"] = int(d["total_runs"]) + 1
	d["total_time"] = float(d["total_time"]) + play_time
	d["total_skips"] = int(d["total_skips"]) + skips

	# Taps: timing stats, rhythm buckets, events, choke
	var rhythm: Dictionary = d["rhythm"]
	for b in rhythm:
		var acc: Array = rhythm[b]
		for i in 3:
			acc[i] = float(acc[i]) * DECAY
	var events: Dictionary = d["events"]
	for e in events:
		var acc: Array = events[e]
		acc[0] = float(acc[0]) * DECAY
		acc[1] = float(acc[1]) * DECAY
	var ch: Array = d["choke"]
	for i in 6:
		ch[i] = float(ch[i]) * DECAY
	var n := 0
	var mean := 0.0
	var m2 := 0.0
	var perf := 0
	var early := 0
	var late := 0
	for t in _taps:
		var e := float(t[0])
		var g := int(t[1])
		if g == 2:
			perf += 1
		elif g == 1:
			if e < 0.0:
				early += 1
			else:
				late += 1
		if g > 0:
			n += 1
			mean += e
			m2 += e * e
			var acc: Array = rhythm[t[2]]
			acc[0] = float(acc[0]) + 1.0
			acc[1] = float(acc[1]) + e
			acc[2] = float(acc[2]) + e * e
			var o := 0 if bool(t[4]) else 3
			ch[o] = float(ch[o]) + 1.0
			ch[o + 1] = float(ch[o + 1]) + e
			ch[o + 2] = float(ch[o + 2]) + e * e
		if String(t[3]) != "" and events.has(t[3]):
			var ea: Array = events[t[3]]
			ea[0] = float(ea[0]) + 1.0
			if g > 0:
				ea[1] = float(ea[1]) + 1.0
	var sd := 0.0
	if n > 0:
		mean /= n
		sd = sqrt(maxf(0.0, m2 / n - mean * mean))
	d["total_perfect"] = int(d["total_perfect"]) + perf
	d["total_early"] = int(d["total_early"]) + early
	d["total_late"] = int(d["total_late"]) + late
	var rv: Array = d["recover"]
	rv[0] = float(rv[0]) * DECAY + _recovered
	rv[1] = float(rv[1]) * DECAY + (1.0 if cause == "TOO HEAVY!" else 0.0)

	var rec: Array = d["recent"]
	rec.append({
		"score": score, "skips": skips, "taps": n, "err_mean": mean, "err_sd": sd,
		"perfect_rate": float(perf) / maxf(1.0, float(perf + early + late)),
		"early_late": float(early - late) / maxf(1.0, float(early + late)),
		"streak": longest_streak, "cause": cause, "death_skip": skips,
	})
	while rec.size() > RECENT:
		rec.pop_front()

	# Death map and fatigue
	var best := int(d["best_score"])
	var frac := float(score) / float(best) if best > 0 else 1.0
	var bucket := DEATH_EDGES.size()
	for i in DEATH_EDGES.size():
		if frac < float(DEATH_EDGES[i]):
			bucket = i
			break
	var dm: Array = d["death_map"]
	dm[bucket] = int(dm[bucket]) + 1
	var dc: Dictionary = d["death_causes"]
	var key := "%d:%s" % [bucket, cause]
	dc[key] = int(dc.get(key, 0)) + 1
	var sr := int(d["session_runs"])
	var fb := 0 if sr <= 3 else (1 if sr <= 8 else 2)
	var fat: Array = d["fatigue"]
	fat[fb] = [float(fat[fb][0]) + 1.0, float(fat[fb][1]) + minf(frac, 2.0)]

	# Skill: median recent score, weighted by timing spread, smoothed
	var spread := timing().y
	var raw := median(recent_scores(10)) * clampf(25.0 / maxf(spread, 5.0), 0.5, 2.0)
	d["skill"] = raw if float(d["skill"]) <= 0.0 else lerpf(float(d["skill"]), raw, 0.25)
	var hist: Array = d["skill_hist"]
	hist.append(d["skill"])
	while hist.size() > 10:
		hist.pop_front()

	var record := score > best
	d["best_skips"] = maxi(int(d["best_skips"]), skips)
	d["best_stage"] = maxi(int(d["best_stage"]), stage)
	last_result_unix = now_unix
	if record:
		_on_record(score, best, day, now_unix)
	else:
		_on_miss(score, best)
	pending_soft = 0.0
	return record


func _on_record(score: int, old_best: int, day: int, now_unix: float) -> void:
	var gain := float(score - old_best) / float(old_best) if old_best > 0 else 1.0
	var hist: Array = d["record_history"]
	hist.append([now_unix, score, int(d["runs_since_record"]) + 1, int(d["near_misses_since_record"])])
	while hist.size() > 10:
		hist.pop_front()
	d["best_score"] = score
	d["records_ever"] = int(d["records_ever"]) + 1
	var gains: Array = d["record_gains"]
	gains.append(gain)
	while gains.size() > 5:
		gains.pop_front()
	d["last_record_unix"] = now_unix
	if int(d["records_day"]) != day:
		d["records_day"] = day
		d["records_today"] = 0
	d["records_today"] = int(d["records_today"]) + 1
	# Tier: how hard the next record should be
	# Plateau confidence: how hard the next record should be (all by degree)
	var c := float(d["plateau"])
	if old_best > 0:
		var m := maturity()
		var nm := float(d["near_misses_since_record"])
		c += PLATEAU_RATE * clampf((PLATEAU_GAIN - gain) / PLATEAU_GAIN, -1.0, 1.0) * m
		c += CHEAP_RATE * maxf(0.0, attempts() - 1.0 - nm) * m * float(d["pressure"] > 0.0)
		c += CHEAP_RUNS_RATE * clampf(1.0 - float(d["runs_since_record"] + 1) / target_runs(), 0.0, 1.0) * m
		c += BUSY_DAY_RATE * maxi(0, int(d["records_today"]) - RECORDS_PER_DAY + 1) * m
	d["plateau"] = clampf(c, 0.0, 1.0)
	d["runs_since_record"] = 0
	d["near_misses_since_record"] = 0
	d["closest_miss"] = 0.0
	d["soft"] = 0.0
	d["assist"] = 0.0
	d["cold_runs"] = 0
	d["pressure"] = base_pressure()
	last_run_near_miss = false
	last_run_closer = false


func _on_miss(score: int, best: int) -> void:
	d["runs_since_record"] = int(d["runs_since_record"]) + 1
	var frac := float(score) / float(best) if best > 0 else 0.0
	var near := best > 0 and frac >= minf(NEAR_MISS_SHARE, zone_lo)
	last_run_closer = near and frac > float(d["closest_miss"])
	last_run_near_miss = near
	if near:
		d["near_misses_since_record"] = int(d["near_misses_since_record"]) + 1
		d["closest_miss"] = maxf(float(d["closest_miss"]), frac)
	var nm := int(d["near_misses_since_record"])
	var n_att := attempts()
	var nmf := float(nm)
	var base := base_pressure()
	var core := base * maxf(0.0, 1.0 - nmf / n_att)
	# Soft signals (both ways), at most SOFT_STEP_MAX per run
	var soft := pending_soft
	var tr := trend()
	if tr < 0:
		soft -= SOFT_DECLINE
	elif tr > 0:
		soft += UP_IMPROVING
	if int(d["runs_since_record"]) > SOFT_STUCK_RUNS:
		soft -= SOFT_STUCK
	if frac < COLD_SHARE:
		d["cold_runs"] = int(d["cold_runs"]) + 1
		if int(d["cold_runs"]) % COLD_RUNS == 0:
			soft -= base / n_att
	else:
		d["cold_runs"] = 0
	soft = clampf(soft, -SOFT_STEP_MAX, SOFT_STEP_MAX)
	d["soft"] = clampf(float(d["soft"]) + soft, -1.0, BIAS_MAX)
	var p := core + float(d["soft"])
	if nmf < n_att:
		p = maxf(p, minf(core, SOFT_FLOOR))  # softening alone never goes below the floor
	else:
		p = 0.0
	d["pressure"] = clampf(p, 0.0, 1.0)
	d["assist"] = clampf((nmf - n_att - ASSIST_AFTER + 1.0) * ASSIST_STEP, 0.0, 1.0)


func debug_line() -> String:
	var tm := timing()
	return "[adaptive] maturity %.2f plateau %.2f pressure %.2f assist %.1f soft %+.2f p_nat %.3f p_target %.3f pre %.2f | runs %d since record %d near misses %d closest %.0f%% | best %d skill %.0f trend %d choke %.2f recovery %.2f | timing %+.0f/%.0f ms | intensity %+.2f window %+.1f ms speed x%.3f pressure %.2f" % [
		maturity(), float(d["plateau"]), float(d["pressure"]), float(d["assist"]), float(d["soft"]), p_natural(), p_target(), pre_cap,
		int(d["total_runs"]), int(d["runs_since_record"]), int(d["near_misses_since_record"]), float(d["closest_miss"]) * 100.0,
		int(d["best_score"]), float(d["skill"]), trend(), choke(), recovery(), tm.x, tm.y,
		intensity, float(levers["window"]) * 1000.0, float(levers["speed"]), float(levers["pressure"])]
