class_name TortoiseSpots
extends RefCounted

const FarmSpots := preload("res://scripts/world/farm_spots.gd")
const COUNT := 3
# The last step reaches 0.51 m from center, plus 0.40 m to the nose.
const RADIUS_M := 1.0
static var _key: Array = []
static var _spots: Array[Vector2] = []

static func spots(world: int, day: int) -> Array[Vector2]:
	if _key != [world, day]:
		var ground := FarmBorders.open_ground(world)
		var big := BigScatter.props(world)
		var deck := FarmSpots.shuffled("tortoise", world, day)
		# Only the places the deal asks about are measured: this runs as the day turns.
		var fits := func(at: Vector2) -> bool:
			return at.distance_to(Vector2(-20, 88)) >= 25 and ground.is_free(at, RADIUS_M, {}) \
				and _level(at, {}, true) and _clear(world, at, big)
		_spots = FarmSpots.deal(&"tortoise", world, day, deck, COUNT * 3, 8, FarmSpots.APART_M, fits)
		_spots.make_read_only()
		_key = [world, day]
	return _spots

# The small recipes give the full width in sixteenths. Allow for any yaw.
static func _clear(world: int, at: Vector2, big: Array[Dictionary]) -> bool:
	for prop: Dictionary in big:
		var size: Vector3 = prop.size
		if at.distance_to(prop.at) < RADIUS_M + Vector2(size.x, size.z).length() * 0.5:
			return false
	var cell := Vector2i((at / SurfaceScatter.CELL_M).floor())
	for x: int in range(cell.x - 1, cell.x + 2):
		for z: int in range(cell.y - 1, cell.y + 2):
			for prop: Dictionary in SurfaceScatter.cell_props(world, x, z):
				var size: Vector3i = SurfaceScatter.SMALL[prop.kind][1]
				if at.distance_to(prop.at) < RADIUS_M + Vector2(size.x, size.z).length() * float(prop.scale) / 32:
					return false
	return true

static func _level(at: Vector2, dug: Dictionary[Vector2i, int], natural: bool) -> bool:
	var center := Terrain.height(at, dug, natural)
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			if absf(Terrain.height(at + Vector2(x, z), dug, natural) - center) > 0.1:
				return false
	return true

static func place(farm: Node, slot: int, day: int) -> Vector2:
	return KeptSpots.today(farm, "tortoise_days", slot, day, _pick)

static func _pick(farm: Node, slot: int, day: int) -> Vector2:
	var sites := spots(farm.world_seed, day)
	var nails := SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	for i: int in range(slot, sites.size(), COUNT):
		var at: Vector2 = sites[i]
		if Terrain.cell_at(at) in paths and OldShapes.open(farm, at) and _uncovered(farm, at) and _level(at, farm.dug, false) and not FarmSpots.near(nails, at, 4):
			return at
	return Vector2.INF

# Anything built or planted in a cell the drawing reaches would clip it.
static func _uncovered(farm: Node, at: Vector2) -> bool:
	var last := Terrain.cell_at(at + Vector2.ONE * RADIUS_M)
	# One more on the low sides: a cell that only touches the edge counts too.
	var first := Terrain.cell_at(at - Vector2.ONE * RADIUS_M) - Vector2i.ONE
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			var corner := Vector2(x, z) * Terrain.CELL_M
			if at.distance_to(at.clamp(corner, corner + Vector2.ONE * Terrain.CELL_M)) <= RADIUS_M \
					and farm.forage_covered(corner + Vector2.ONE * Terrain.CELL_M * 0.5):
				return false
	return true

# A joiner may see the lid before the first list of walkers.
static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._tortoise_turns:
		var turn: Dictionary = walkers.farm._tortoise_turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, "tortoise", str(KnockStones.grid_id(turn.at)), "aim", turn.answer.mode, player)
