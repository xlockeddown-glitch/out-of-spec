class_name KnockStones
extends RefCounted

const COUNT := 4
const RADIUS_M := 0.8
const FINDS := [
	["Pale quartz", "common", Color("fff4dd"), "Hollow, but in a good way."],
	["Berry spikes", "common", Color("ee8292"), "A whole bunch. No stems."],
	["Mint cubes", "common", Color("8fe3be"), "All those corners in a round stone."],
	["Honey fan", "common", Color("ffbf55"), "Rings true. Within a wobble."],
	["Layered shell", "uncommon", Color("ffae89"), "The stone has been keeping this to itself."],
	["Blue buttons", "uncommon", Color("86cafa"), "One short of a coat."],
	["Violet crown", "uncommon", Color("caa6fa"), "Fits a very small head."],
	["Sun drop", "rare", Color("ffe66a"), "Tapped, matched, opened. Quality has no notes."],
	["Pool star", "rare", Color("58edda"), "A little bit of sky got in."],
	["Little knock", "legendary", Color("ffd5a2"), "It wanted to do one too."]]
static var _paths: Dictionary[Vector2i, bool] = {}
static var _key: Array = []
static var _spots: Array[Vector2] = []

static func find_index(world: int, day: int, slot: int) -> int:
	var roll := ZoneDepth.stream(world, "hollow", slot, day)
	var face := ZoneDepth.draw(roll, 0, 100)
	for tier: Array in [[0, 4], [4, 3], [7, 2]]:
		face -= int(Fishing.rarity_weight(FINDS[tier[0]][1]))
		if face < 0:
			return tier[0] + ZoneDepth.draw(roll, 1, tier[1])
	return 9

# Deal the mains first, then two rounds of spares. Never reserve this ground.
static func spots(world: int, day: int) -> Array[Vector2]:
	if _key == [world, day]:
		return _spots
	var kept := [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]
	Forage._sites = Forage._sites.duplicate()
	var ground := FarmBorders.open_ground(world)
	var layout := Forage.layout(world, day)
	var finds: Array[Dictionary] = layout.finds + Forage.layout(world, day, true).finds
	var sand := OldShapes.sites(world, day)
	Forage._ground = kept[0]
	Forage._morning = kept[1]
	Forage._sites = kept[2]
	Forage._pearls = kept[3]
	# Filter all twelve choices, including the spares, before dealing.
	if _key.is_empty() or _key[0] != world:
		var blocked := LayoutSweep.fixed_cells().duplicate()
		for prop: Dictionary in BigScatter.props(world):
			LayoutSweep._box(blocked, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
		_paths = LayoutSweep._reachable(blocked)
	var roll := ZoneDepth.stream(world, "knock", 0, day)
	var cells := Forage.WIDTH * Forage.WIDTH
	_spots = []
	for i: int in cells:
		var at := Forage._candidate((roll + i * 1931) % cells, 0, false)
		if Terrain.cell_at(at) not in _paths or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0:
			continue
		if not ground.is_free(at, RADIUS_M, {Terrain.cell_at(at): true}) or not Forage._free(at, ground, finds, layout.homes):
			continue
		if sand.any(func(p: Vector2) -> bool: return p.distance_to(at) < 3):
			continue
		if _spots.any(func(p: Vector2) -> bool: return p.distance_to(at) < 15):
			continue
		_spots.append(at)
		if _spots.size() == COUNT * 3:
			break
	_spots.make_read_only()
	_key = [world, day]
	return _spots

static func place(farm: Node, slot: int, day: int) -> Vector2:
	var sites := spots(farm.world_seed, day)
	var nails := SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	for i: int in range(slot, sites.size(), COUNT):
		var at := sites[i]
		if OldShapes.open(farm, at) and Terrain.cell_at(at) in paths and not nails.any(func(p: Vector2) -> bool: return p.distance_to(at) <= 2.5):
			return at
	return Vector2.INF

static func today(book: Dictionary, day: int) -> Dictionary:
	return book if book.is_empty() or book.day == day else {"day": day, "done": {}}

static func valid(book: Variant, players: Array) -> bool:
	if not book is Dictionary or book.is_empty():
		return book is Dictionary
	if book.size() != 2 or not book.get("day") is int or book.day < 0 or book.day > SurveyNails.LIMIT \
			or not book.get("done") is Dictionary or book.done.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return false
	for who: Variant in book.done:
		var slots: Variant = book.done[who]
		if not who is String or who not in players or not slots is Array or slots.size() > COUNT:
			return false
		for slot: Variant in slots:
			if not slot is int or slot < 0 or slot >= COUNT or slots.count(slot) != 1:
				return false
	return true
