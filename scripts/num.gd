## The one number format for every number the player reads (counters, prices, rewards, scores,
## PERFECT counts): thousands get a comma, 1,500 and 12,000. Every screen goes through here so they
## cannot drift apart again (user, 2026-12-16: album/shop showed 1,500 while the menu showed 1200).


## 1500 -> "1,500", -12000 -> "-12,000"
static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## A reward: 1500 -> "+1,500"
static func plus(n: int) -> String:
	return "+" + fmt(n)
