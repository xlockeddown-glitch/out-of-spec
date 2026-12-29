extends RefCounted
## The yardstick for how long a room may take to open: the Colony Ruin, measured in the same run. It is plain
## tunnels, so it changes less often than a furnished room such as the Singing Cave, which got quicker when redrawn.
## First openings measure 0.8 to 1.65 times the Ruin's from run to run, so 2.0 leaves room for a busy PC.

const ROOM: String = ColonyRuin.ID
const LIMIT: float = 2.0
## With everything drawn already, rooms measure 0.6 to 1.1 times the Ruin.
const WARM_LIMIT: float = 1.4


## Opens both rooms in turns with `open(id) -> microseconds` and keeps the best of each, so a busy moment on
## the PC does not count against either. Says what is wrong, or nothing.
static func problem(id: String, open: Callable, limit: float = LIMIT, turns: int = 8) -> String:
	var best: Dictionary[String, int] = {id: 1 << 60, ROOM: 1 << 60}
	for turn: int in turns:
		for one: String in ([id, ROOM] if turn % 2 == 0 else [ROOM, id]):
			best[one] = mini(best[one], open.call(one))
	var said: String = "%s opens in %.1f ms, the yardstick in %.1f ms (limit %.1f times)." % [id, best[id] / 1000.0, best[ROOM] / 1000.0, limit]
	print(said)
	return "" if best[id] <= best[ROOM] * limit else " Slow opening: " + said
