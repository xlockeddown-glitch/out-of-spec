extends RefCounted
## The yardstick for how long a room may take to open: the Colony Ruin, measured in the same run. It is plain
## tunnels, so it changes less often than a furnished room such as the Singing Cave, which got quicker when redrawn.
## A first opening draws everything anew: forget() runs before every one. A later opening finds it all drawn.

const ROOM: String = ColonyRuin.ID
const FIRST_LIMIT: float = 2.0
const LATER_LIMIT: float = 1.4
## One visit in four that stalls is a stutter the middle visit never shows.
const STALL_LIMIT: float = 2.0
const SAMPLES: int = 12


## Empties every store of drawn things that opening one of these rooms fills. They all fill themselves again.
static func forget() -> void:
	for store: Dictionary in [RoundKit._made, CrawlGround._laid, CrawlGround._skins, CrawlWalls._pieces, CrawlWalls._skins, CrawlMarks._made,
			CaveProps._read, CaveProps._finishes, CuteLook._boxes, TunnelLook._flat_cache, TunnelLook._glow_cache,
			MaybeYardProps._drums, AiringCupboardProps._made, SilkStrip._made, DipstickProps._far,
			OperatorArt._parts, CastArt._parts, StoryPeople._made, PlushLooks._looks, PlushLooks._built]:
		store.clear()
	RoundKit._materials.clear()
	# The banded post keeps one of the materials just cleared; the hall draws it anew.
	CuteNearLook._meshes.erase(&"cute_banded_post")
	CrawlGround._far.clear()
	CrawlGround._pebble = null
	GroundRelief._picture = null
	CrawlWater._mat = null
	CrawlWater._wear = null
	# MoonKit._paint stays: meshes cached elsewhere keep this one material, and later tests compare it.
	CuteLook._blob = null
	StoryClay._matte = null
	StoryClay._shiny = null
	StoryClay._glass = null
	PlushSpider._material = null
	PlushSpider._binds = null
	JoinedParts._painted = null
	StormCloud._storm_look = null
	MaybeYardProps._sphere = null
	MaybeYardProps._small = null
	MaybeYardProps._small_sphere = null
	MaybeYardRoom._pane = null
	MaybeYardRoom._scenery = null
	LowerGalleryRoom._scenery = null
	WinterGardenRoom._scenery = null
	NumberNoughtRoom._scenery = null
	HairbreadthRoom._scenery = null
	TowerTopRoom._scenery = null
	HairbreadthArt._molds.clear()
	NearlyRoom._scenery = null


## First openings, then later ones. `open(id)` gives microseconds and must not empty anything itself.
static func problem(id: String, open: Callable) -> String:
	return first(id, open) + later(id, open)


static func first(id: String, open: Callable, limit: float = FIRST_LIMIT) -> String:
	return _compare("first", id, func(one: String) -> int:
		forget()
		return open.call(one), limit)


static func later(id: String, open: Callable) -> String:
	open.call(id)
	open.call(ROOM)
	return _compare("later", id, open, LATER_LIMIT)


static func _median(times: Array[int]) -> float:
	times.sort()
	var middle: int = times.size() / 2
	return (times[(times.size() - 1) / 2] + times[middle]) * 0.5


## Alternate who goes first. A lucky visit or a busy moment shouldn't decide either room's time.
static func _compare(which: String, id: String, open: Callable, limit: float) -> String:
	var visits: Array[int] = []
	var ruin: Array[int] = []
	for turn: int in SAMPLES:
		for one: String in ([id, ROOM] if turn % 2 == 0 else [ROOM, id]):
			var times: Array[int] = visits if one == id else ruin
			times.append(open.call(one))
	var room_us: float = _median(visits)
	var ruin_us: float = _median(ruin)
	var said: String = "%s, %s opening: %.1f ms, the yardstick %.1f ms (%.2f times, limit %.1f)." % [id, which, room_us / 1000.0, ruin_us / 1000.0, room_us / ruin_us, limit]
	print(said)
	if room_us > ruin_us * limit:
		return " Slow opening: " + said
	# Both are sorted by now. The same place in each: a busy PC slows both.
	var slow: int = SAMPLES * 3 / 4
	if which == "later" and visits[slow] > ruin[slow] * STALL_LIMIT:
		return " %s stalls on some later openings: %.1f ms, the yardstick %.1f ms." % [id, visits[slow] / 1000.0, ruin[slow] / 1000.0]
	return ""
