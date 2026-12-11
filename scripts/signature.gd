extends RefCounted
## Map signature events: one short rhythm phrase per map that only that map has (Lake has none: it
## is the plain, classic map). Shared by the game (main.gd), the event director and the simulations.
##
## A signature event never adds events: the director turns about SHARE of its wind/LONG/QUICK picks on
## that map into the map's event (never the first event of a run, never in onboarding runs), so the
## event count, the budget and the calm gaps stay as they are. It is picked one skip ahead: the next
## landing spot shows it, then "hops" gives the time factor of each hop of the phrase (x the normal
## hop time). Each phrase mixes slower and quicker hops so a map's runs score like today's
## (tests/map_stone_sim.gd). Points and gold are the same as any skip.

## Share of the director's wind/LONG/QUICK picks that become the map's event
const SHARE := 0.45

const EVENTS := {
	"tropical_beach": {"word": "SURF!", "hops": [1.15, 1.3, 0.8], "color": Color("#4fd1c5")},
}


static func for_map(map_id: String) -> Dictionary:
	return EVENTS.get(map_id, {})
