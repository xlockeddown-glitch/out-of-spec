extends RefCounted
## The yardstick for how long a room may take to open: the Colony Ruin, measured in the same run. It is plain
## tunnels, so it changes less often than a furnished room such as the Singing Cave, which got quicker when redrawn.
## A first opening draws everything anew: forget() runs before every one. A later opening finds it all drawn.

const ROOM: String = ColonyRuin.ID
## Measured on 12-28, three runs of seven rooms: first openings 0.93 to 1.67 times the yardstick, later ones 0.88 to 1.21.
const FIRST_LIMIT: float = 2.0
const LATER_LIMIT: float = 1.4


## Empties every store of drawn things that opening one of these rooms fills. They all fill themselves again.
static func forget() -> void:
	for store: Dictionary in [RoundKit._made, CrawlGround._laid, CrawlGround._skins, CrawlWalls._pieces, CrawlWalls._skins, CrawlMarks._made,
			CaveProps._read, CuteLook._boxes, TunnelLook._flat_cache, TunnelLook._glow_cache, MaybeYardProps._drums, AiringCupboardProps._made, SilkStrip._made]:
		store.clear()
	CrawlGround._far.clear()
	MaybeYardRoom._pane = null
	MaybeYardRoom._scenery = null
	LowerGalleryRoom._scenery = null
	WinterGardenRoom._scenery = null
	NumberNoughtRoom._scenery = null


## First openings, then later ones. `open(id)` gives microseconds and must not empty anything itself.
static func problem(id: String, open: Callable) -> String:
	return first(id, open) + later(id, open)


static func first(id: String, open: Callable) -> String:
	return _compare("first", id, func(one: String) -> int:
		forget()
		return open.call(one), FIRST_LIMIT)


static func later(id: String, open: Callable) -> String:
	open.call(id)
	open.call(ROOM)
	return _compare("later", id, open, LATER_LIMIT)


## Takes the two rooms in turns and keeps the best of each, so a busy moment on the PC counts against neither.
static func _compare(which: String, id: String, open: Callable, limit: float) -> String:
	var best: Dictionary[String, int] = {id: 1 << 60, ROOM: 1 << 60}
	for turn: int in 8:
		for one: String in ([id, ROOM] if turn % 2 == 0 else [ROOM, id]):
			best[one] = mini(best[one], open.call(one))
	var said: String = "%s, %s opening: %.1f ms, the yardstick %.1f ms (%.2f times, limit %.1f)." % [id, which, best[id] / 1000.0, best[ROOM] / 1000.0, float(best[id]) / best[ROOM], limit]
	print(said)
	return "" if best[id] <= best[ROOM] * limit else " Slow opening: " + said
