extends RefCounted
## Stone mastery: every throwable has 5 levels, reached by the PERFECTs landed with it over all runs
## (scripts/progress.gd counts them). Each level pays gold once; level 5 is MASTER.
##
## The throwable's look evolves with its level. An evolved look is a full set of pictures named
## <id>_m<level> (art/throwables/mastery/):
##   <id>_m<n>            side view, 512x512 (menu card, in-run fallback)
##   <id>_m<n>_spin       8-frame spin strip, 4096x512
##   <id>_m<n>_happy      PERFECT pose, 512x512
##   <id>_m<n>_rise / _glide / _dive   FLY poses, 512x512
##   <id>_m<n>_squash / _stretch        optional (else the code squashes the side view)
## A level shows the look of the highest level at or below it that has pictures (side + spin), so
## any set of looks works (for example only m1, m3 and m5) and nothing breaks while art is missing.
## Gameplay never looks at any of this: size, hit times and the PERFECT window stay the same.

const Art := preload("res://scripts/art.gd")

## PERFECTs with the throwable needed for levels 1..5
const LEVELS := [1000, 3000, 5000, 8000, 12000]
## Gold paid once for reaching levels 1..5
const GOLD := [50, 100, 200, 300, 500]
const MAX := 5


static func level(perfects: int) -> int:
	var n := 0
	for need in LEVELS:
		if perfects >= int(need):
			n += 1
	return n


## PERFECTs needed for the next level after `lv` (-1 at MASTER)
static func next_at(lv: int) -> int:
	return -1 if lv >= MAX else int(LEVELS[lv])


## Where the player stands between the current level and the next (0..1; 1 at MASTER)
static func frac(perfects: int) -> float:
	var lv := level(perfects)
	if lv >= MAX:
		return 1.0
	var lo := 0 if lv == 0 else int(LEVELS[lv - 1])
	var hi := int(LEVELS[lv])
	return clampf(float(perfects - lo) / float(hi - lo), 0.0, 1.0)


## Gold for going from level a to level b (levels a+1 .. b)
static func gold_between(a: int, b: int) -> int:
	var g := 0
	for i in range(maxi(0, a), mini(b, MAX)):
		g += int(GOLD[i])
	return g


## Whether level n (1..5) of a throwable has its own pictures
static func has_look(id: String, n: int) -> bool:
	return n >= 1 and Art.has("%s_m%d" % [id, n]) and Art.has("%s_m%d_spin" % [id, n])


## The level whose look a throwable shows at level lv (0 = the base look)
static func look_level(id: String, lv: int) -> int:
	for n in range(mini(lv, MAX), 0, -1):
		if has_look(id, n):
			return n
	return 0


## Art id prefix for a throwable at level lv: "<id>" or "<id>_m<n>"
static func art_id(id: String, lv: int) -> String:
	var n := look_level(id, lv)
	return id if n == 0 else "%s_m%d" % [id, n]


static func title(lv: int) -> String:
	return "MASTER" if lv >= MAX else "MASTERY %d" % lv
