extends "res://tests/economy_sim.gd"
## Stone mastery pacing: PERFECTs per run for each kind of player on today's rules, and how many
## runs with one stone each mastery level takes, for a stone played from the first run and for one
## bought later (from run 100). Candidate thresholds in CANDIDATES.
##
## Run: godot --headless --path . -s tests/mastery_sim.gd -- [--players=40] [--runs=800]

const CANDIDATES := {
	"before": [50, 200, 500, 1000, 2000],
	"now": [250, 1000, 2500, 5500, 11000],
}


func _own_main() -> bool:
	return false


func _init() -> void:
	var players := 40
	var runs := 800
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--players="):
			players = int(a.get_slice("=", 1))
		elif a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
	for kind in KINDS:
		var per_run := []
		per_run.resize(runs)
		per_run.fill(0.0)
		var careers := []
		var gold_t := 0.0
		for i in players:
			var p := _make_player(kind, i)
			var res := _play(p, runs, 7 + i * 7919)
			var pf := []
			for r_i in res.size():
				pf.append(int(res[r_i]["perfects"]))
				per_run[r_i] += float(res[r_i]["perfects"])
				gold_t += float(Gold.for_score(int(res[r_i]["score"])))
			careers.append(pf)
		var spans := [[0, 10], [10, 50], [50, 100], [100, 300], [300, runs]]
		var line := "== %s  PERFECT/run:" % kind
		for s in spans:
			var t := 0.0
			for r_i in range(s[0], s[1]):
				t += per_run[r_i]
			line += "  %d-%d %.1f" % [s[0] + 1, s[1], t / players / (s[1] - s[0])]
		print(line + "  | score gold/run %.0f" % (gold_t / players / runs))
		for start in [0, 100]:
			for cname in CANDIDATES:
				var th: Array = CANDIDATES[cname]
				var out := "   %s from run %d:" % [cname, start]
				for lv in th.size():
					var need := int(th[lv])
					var ns := []
					for pf in careers:
						var c := 0
						var n := runs + 1
						for r_i in range(start, runs):
							c += int(pf[r_i])
							if c >= need:
								n = r_i - start + 1
								break
						ns.append(n)
					ns.sort()
					var m: int = ns[ns.size() / 2]
					out += "  L%d %d=%s" % [lv + 1, need, str(m) if m <= runs else ">%d" % (runs - start)]
				print(out)
	quit()
