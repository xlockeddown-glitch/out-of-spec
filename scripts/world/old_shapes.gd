class_name OldShapes
extends RefCounted

# [PLACEHOLDER] Layer thresholds, spacing, odds, timing and XP.
const BED := Vector2(83.5, 12)
const MASTER := [10, 18, 30]
const VERBS := ["Brush off the dust", "Puff the drift", "Soften the crust", "Something curled up here"]
const NOTES := {
	"Curly Stone": "It curls around four times and stops in the middle.",
	"Ribbed Fan": "It looks like a seashell with ribs.",
	"Button Star": "It's a little star with five arms.",
	"Long Wiggle": "It could be a worm, or a very small river.",
	"Leaf Print": "It's a leaf, but nobody knows from which tree.",
	"Tiny Steps": "Something tiny walked here in a circle.",
	"Bubble Row": "These bubbles were trapped in old mud.",
	"Folded Fern": "It looks like a fern folded in half.",
	"Big Swirl": "It's bigger than a dinner plate.",
	"Curled Sleeper": "It curled up to sleep here a long time ago.",
	"Round Friend": "It's round, and it looks like it's smiling.",
	"Lost Boot Heel": "This one isn't old at all. It's from a size nine boot."}
static var _key: Array = []
static var _sites: Array[Vector2] = []
static var side: int

static func sites(world: int, day: int) -> Array[Vector2]:
	if _key == [world, day]:
		return _sites
	_key = [world, day]
	var ground := FarmBorders.open_ground(world)
	var kept: Array = [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]
	Forage._sites = Forage._sites.duplicate()
	var layout := Forage.layout(world, day)
	var finds: Array[Dictionary] = layout.finds + Forage.layout(world, day, true).finds
	Forage._ground = kept[0]
	Forage._morning = kept[1]
	Forage._sites = kept[2]
	Forage._pearls = kept[3]
	var roll := ZoneDepth.stream(world, "sand", 0, day)
	var cells := Forage.WIDTH * Forage.BAND
	_sites = []
	for turn: int in 4:
		side = (ZoneDepth.draw(roll, 0, 4) + turn) % 4
		_sites.clear()
		for i: int in cells:
			var at := Forage._candidate((roll + i * 1931) % cells, side, true)
			if _sites.any(func(p: Vector2) -> bool: return p.distance_to(at) < 12 or p.distance_to(at) > 45):
				continue
			if at.distance_to(BED) < 5 or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0:
				continue
			if ground.is_free(at, 0.8, {Terrain.cell_at(at): true}) and Forage._free(at, ground, finds, layout.homes):
				_sites.append(at)
				if _sites.size() == 3:
					_sites.make_read_only()
					return _sites
	_sites.clear()
	return _sites

static func layer(world: int, day: int, slot: int, level: int, ordinary: bool = false, rare_rate: float = 1.0) -> int:
	var roll := ZoneDepth.stream(world, "brush", 0, day)
	var rank := (slot + ZoneDepth.draw(roll, 0, 3)) % 3
	# Keep the original two winning faces (0 and 3). The perk adds a third.
	var face: int = ZoneDepth.draw(roll, 1, 6)
	var rank_of_face: int = (face % 3) * 2 + int(face >= 3)
	# A rate that is no whole number of faces wins the next face on some days only, so each
	# better rate keeps every rare patch of the one before.
	var faces: int = floori(2.0 * rare_rate + 0.001)
	var part: int = roundi((2.0 * rare_rate - faces) * 100.0)
	if rank_of_face == faces and ZoneDepth.draw(roll, 2, 100) < part:
		faces += 1
	if not ordinary and rank == 2 and rank_of_face < faces:
		return 3
	return maxi(0, int(level >= 5) + int(level >= 12) - rank)

static func choose(world: int, day: int, slot: int, band: int, found: Array, done: Array) -> String:
	var ids := NOTES.keys().slice([0, 4, 7, 9][band], [4, 7, 9, 12][band])
	var start := ZoneDepth.stream(world, "shape", band, 0 if band == 3 else day)
	for i: int in ids.size():
		var item: String = ids[(start + i + (0 if band == 3 else slot)) % ids.size()]
		if item not in found:
			return item
	# Read backwards once full, skipping the newest entries that may have just been added.
	var old := found.filter(func(item: String) -> bool: return item in ids)
	return old[(start + day) % 3] if band == 3 else old[-1 - mini(done.size(), old.size() - 1)]

## The day's record. One dated later than the clock keeps its finds and loses only its day,
## or nobody could brush until that day came.
static func today(book: Dictionary, day: int) -> Dictionary:
	return book if book.is_empty() or book.day == day else {"day": day, "done": {}, "found": book.found}

static func valid(book: Variant, players: Array) -> bool:
	if not book is Dictionary or book.is_empty():
		return book is Dictionary
	if book.size() != 3 or not book.get("day") is int or book.day < 0 or book.day > SurveyNails.LIMIT \
			or not book.get("found") is Array or book.found.size() > 12 or not book.get("done") is Dictionary or book.done.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	for item: Variant in book.found:
		if not item is String or item not in NOTES or book.found.count(item) != 1:
			return false
	for who: Variant in book.done:
		var slots: Variant = book.done[who]
		if not who is String or who not in players or not slots is Array or slots.size() > 3:
			return false
		for slot: Variant in slots:
			if not slot is int or slot not in [0, 1, 2] or slots.count(slot) != 1:
				return false
	return true

static func near(farm: Node, who: String, at: Vector2, reach_m: float = Forage.REACH_M) -> bool:
	var walkers: Node = farm._walkers()
	return farm.place_of(who) == ZonePresence.FARM and walkers.is_out_on_farm(who) and not walkers.is_in_area(who) \
		and not walkers.is_riding(who) and who not in farm._beds().in_bed and ClaimCase.foot_of(farm, who).distance_to(at) <= reach_m

## Flat ground with nothing on it, out of the way of the lab dome.
static func open(farm: Node, at: Vector2) -> bool:
	return bare_ground(farm, at) and (farm.has_meta(&"first_dome") or not FirstDome.in_the_way(at, 0.9))


static func bare_ground(farm: Node, at: Vector2) -> bool:
	return Terrain.cell_at(at) not in farm.dug and not farm.forage_covered(at)
