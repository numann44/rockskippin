## The one number format for every number the player reads (counters, prices, rewards, scores,
## PERFECT counts): plain digits with no thousands separator, 1500 and 12000, the same in every
## language (user, 2026-12-17, like most arcade games). Every screen goes through here so they
## cannot drift apart.


## 1500 -> "1500", -12000 -> "-12000"
static func fmt(n: int) -> String:
	return str(n)


## A reward: 1500 -> "+1500"
static func plus(n: int) -> String:
	return "+" + fmt(n)
