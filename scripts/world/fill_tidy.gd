extends RefCounted

## Slice 1254 tidies what MapFillNear rolled before it is drawn. It is a second look at a finished roll:
## whatever is dealt over the farm still reads the roll itself, so no find, stand or crop moves.
##
## 1. Anything lying on a country trail goes, and a soil patch that reached onto one shrinks back.
## 2. Each small scene needs a reason to be there: a path, a trail or a building close by. One without moves
##    whole onto a plant bed that has a reason, and if no such bed has room it is left out. A scene made
##    for one place, such as a cafe at its plaza, never leaves that place: with no better spot there, it stays
##    where it was, or a step or two beside that.
## 3. Beds near the station fill up with bushes. Beds far out in the wild keep only their larger plants.
##
## 4. Round the station square, plants make room for the street pieces of StreetKit. A small scene does not:
##    there the street piece gives way.
##
## A moved scene and a new bush stand only on ground the roll had already taken, where nothing is ever dealt.

const Posts := preload("res://scripts/world/drawn_posts.gd")
const FootPaths := preload("res://scripts/world/foot_paths.gd")

## Rule 6 of the map plan: made things stand this close to a path, a house or a work spot.
const REASON_M: float = 4.0
## Room between a trail's edge and a made thing, and between it and a plant.
const SCENE_OFF_M: float = 0.7
const PLANT_OFF_M: float = 0.1
## The smallest soil patch that still looks like a bed.
const LEAST_BED_M: float = 1.3
## How far a scene may move. Further away it would belong to another place.
const MOVE_M: float = 60.0
## The fewest things that still make a scene, when the whole of it finds no room.
const LEAST_THINGS: int = 3
const TURNS: int = 12
## A scene made for a plaza or for the Old Colony Hab stands this far from the middle of it at most.
const PLACE_M: float = 17.0
## How far such a scene may move.
const OWN_MOVE_M: float = 20.0
## Other scenes that belong to one spot: the hives and the young orchard between the south forks.
const LOCAL: Array[String] = ["apiary", "orchard"]
## Beds this close to the middle of the station are full, and beds this far out are sparse [PLACEHOLDER].
const DENSE_M: float = 50.0
const WILD_M: float = 85.0
const WILD_LOSS: float = 0.35
const TOWN_M: float = 24.0
const MORE_BUSHES: int = 4
const MIXED: float = 0.5
const BUSHES: Array[StringName] = [&"bush_a", &"bush_b", &"flower_mound", &"bush_a"]

static var _work: Array[Rect2] = []
## The ground under the street pieces round the station square.
static var _street: Array[Rect2] = []
## Where the slate of the star camp stands. It is no piece of the fill, but nothing may be set down on it.
static var _slate: Vector2 = Vector2.INF
## What the last run did with each scene, for the tests and for anyone asking: place -> "kept", "moved" or "left out".
static var fate: Dictionary[StringName, String] = {}


## Metres from the nearest path, trail or building. Zero or less means on it.
static func reason_gap(at: Vector2) -> float:
	if _work.is_empty():
		_work = Posts._solid_boxes()
	var best: float = minf(-DrawnPaths.inset_at(at), -FootPaths.trail_inset(at))
	for box: Rect2 in _work:
		best = minf(best, at.distance_to(at.clamp(box.position, box.end)))
	return best


static func _off_trails(piece: Dictionary, room: float) -> bool:
	return -FootPaths.trail_inset(piece.at) >= piece.radius + room


static func _has_reason(group: Array) -> bool:
	return group.any(func(piece: Dictionary) -> bool: return reason_gap(piece.at) - piece.radius <= REASON_M)


static func _own(theme: String) -> bool:
	return theme == "cafe" or theme in MapFillNear.ONCE or theme in LOCAL


## Far from the center and from every plaza. The planting round a far plaza stays full: people live there too.
static func is_wild(at: Vector2) -> bool:
	return at.length() > WILD_M and not StationLayout.plazas().any(func(plaza: Dictionary) -> bool:
		return at.distance_to(StationLayout.point(plaza.at)) < TOWN_M)


## Whether a scene made for one place still stands there. The place explains it, even past the 4 m.
static func at_place(group: Array) -> bool:
	if not _own(_theme(group[0].place)):
		return false
	var middles: Array = StationLayout.plazas().map(func(plaza: Dictionary) -> Vector2: return StationLayout.point(plaza.at))
	if _theme(group[0].place) != "cafe":
		middles.append(ColonyRuin.FOOTPRINT_AT)
	return group.all(func(piece: Dictionary) -> bool:
		return middles.any(func(middle: Vector2) -> bool: return piece.at.distance_to(middle) <= PLACE_M))


static func _on_street(plant: Dictionary) -> bool:
	if _street.is_empty():
		var square: Vector2 = StationLayout.point(StationLayout.plazas()[0].at)
		for row: Dictionary in StreetKit.rows():
			if square.distance_to(row.at) < TOWN_M:
				_street.append(StreetKit.footprint(row))
		_street.append_array(TownFronts.boxes())
	var foot: Rect2 = LandmarkDressing.footprint(plant.at, Vector2.ONE * plant.radius)
	return _street.any(func(box: Rect2) -> bool: return box.intersects(foot))


static func _clear_of(piece: Dictionary, others: Array[Dictionary]) -> bool:
	for other: Dictionary in others:
		if piece.at.distance_to(other.at) < piece.radius + other.radius:
			return false
	return piece.at.distance_to(_slate) >= piece.radius + StarBoard.DISK


static func tidy(world_seed: int, dealt: Array[Dictionary]) -> Array[Dictionary]:
	fate.clear()
	_slate = StarBoard.site(world_seed)
	var beds: Array[Dictionary] = []
	var plants: Array[Dictionary] = []
	var scenes: Dictionary[StringName, Array] = {}
	for piece: Dictionary in dealt:
		if piece.place != &"":
			scenes.get_or_add(piece.place, []).append(piece)
		elif piece.patch:
			var room: float = -FootPaths.trail_inset(piece.at) - PLANT_OFF_M
			if room >= piece.radius:
				beds.append(piece)
			elif room >= LEAST_BED_M:
				var small: Dictionary = piece.duplicate()
				small.radius = room
				beds.append(small)
		else:
			plants.append(piece)
	var made: Array[Dictionary] = _scenes(world_seed, scenes, beds)
	plants = plants.filter(func(plant: Dictionary) -> bool:
		return _off_trails(plant, PLANT_OFF_M) and _clear_of(plant, made) and not _on_street(plant))
	return _planted(beds, plants, made)


## Every scene that stays, where it now stands.
static func _scenes(world_seed: int, scenes: Dictionary[StringName, Array], beds: Array[Dictionary]) -> Array[Dictionary]:
	var made: Array[Dictionary] = []
	var lost: Array[StringName] = []
	for place: StringName in scenes:
		var group: Array = scenes[place]
		# The star camp is where the star pictures are watched from, so it stays exactly as it is.
		var fixed: bool = String(place).begins_with("stars_")
		if fixed or (_has_reason(group) and group.all(func(piece: Dictionary) -> bool: return _off_trails(piece, 0.1))):
			made.append_array(group)
			fate[place] = "kept"
		else:
			lost.append(place)
	if lost.is_empty():
		return made
	var ground: Dictionary[Vector2i, bool] = {}
	for piece: Dictionary in MapFillNear.rolled_layout(world_seed):
		for cell: Vector2i in MapFillNear._cells(piece.at, piece.radius):
			ground[cell] = true
	var homes: Array[Dictionary] = beds.filter(func(bed: Dictionary) -> bool:
		return bed.radius > 1.8 and reason_gap(bed.at) < bed.radius + REASON_M)
	# The cafes choose first, because every plaza should keep one.
	lost.sort_custom(func(a: StringName, b: StringName) -> bool:
		var first: bool = _theme(a) == "cafe"
		return first if first != (_theme(b) == "cafe") else String(a) < String(b))
	for place: StringName in lost:
		var wanted: Array = scenes[place].duplicate()
		var group: Array[Dictionary] = _moved(wanted, homes, ground, made, world_seed)
		# A scene with no room for all of it leaves its outermost thing behind and tries again. A cafe stays whole.
		while group.is_empty() and wanted.size() > LEAST_THINGS and _theme(place) != "cafe":
			wanted.erase(_outermost(wanted))
			group = _moved(wanted, homes, ground, made, world_seed)
		if group.is_empty() and _own(_theme(place)):
			wanted = scenes[place]
			var steps: Array[Dictionary] = [{"at": _heart(wanted), "radius": 0.0}]
			for step: int in 128:
				steps.append({"at": _heart(wanted) + Vector2.from_angle(TAU * step / 16.0) * (1.0 + 1.5 * (step / 16)), "radius": 0.0})
			group = _moved(wanted, steps, ground, made, world_seed)
		made.append_array(group)
		fate[place] = "left out" if group.is_empty() else "moved"
	return made


static func _heart(group: Array) -> Vector2:
	var heart: Vector2 = Vector2.ZERO
	for piece: Dictionary in group:
		heart += piece.at / group.size()
	return heart


static func _outermost(group: Array) -> Dictionary:
	var heart: Vector2 = _heart(group)
	var out: Dictionary = group[0]
	for piece: Dictionary in group:
		if piece.at.distance_to(heart) + piece.radius > out.at.distance_to(heart) + out.radius:
			out = piece
	return out


## The whole scene, turned and set down on the nearest bed that takes it. Empty if none does.
static func _moved(group: Array, homes: Array[Dictionary], ground: Dictionary[Vector2i, bool], made: Array[Dictionary],
		world_seed: int) -> Array[Dictionary]:
	var heart: Vector2 = _heart(group)
	var theme: String = _theme(group[0].place)
	var near: Array[Dictionary] = homes.filter(func(bed: Dictionary) -> bool: return bed.at.distance_to(heart) < (OWN_MOVE_M if _own(theme) else MOVE_M))
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.at.distance_squared_to(heart) < b.at.distance_squared_to(heart))
	# Largest first: what doesn't fit fails at once.
	var order: Array = range(group.size())
	order.sort_custom(func(a: int, b: int) -> bool: return group[a].radius > group[b].radius)
	for bed: Dictionary in near:
		if made.any(func(other: Dictionary) -> bool:
				return other.at.distance_to(bed.at) < (MapFillNear.REPEAT_GAP + 3.0 if _theme(other.place) == theme else 5.0)):
			continue
		for spot: int in (7 if bed.radius > 0.0 else 1):
			var middle: Vector2 = bed.at + (Vector2.ZERO if spot == 0 else Vector2.from_angle(TAU * spot / 6.0) * bed.radius * 0.35)
			for step: int in TURNS:
				var turn: float = TAU * step / TURNS
				var out: Array[Dictionary] = []
				for i: int in order:
					var piece: Dictionary = group[i].duplicate()
					piece.at = (middle + (group[i].at - heart).rotated(-turn)).snapped(Vector2.ONE / 1024)
					piece.turn = group[i].turn + turn
					if not MapFillNear._cells(piece.at, piece.radius).all(func(cell: Vector2i) -> bool: return ground.has(cell)) or not _off_trails(piece, SCENE_OFF_M if bed.radius > 0.0 else 0.1) \
							or not _clear_of(piece, made) or MapFillNear.problem(piece, world_seed) != "" \
							or not MapFillNear._visible_site(piece) or not MapFillNear._seats_well(piece):
						break
					out.append(piece)
				if out.size() == group.size() and (_has_reason(out) or bed.radius == 0.0 and at_place(out)) \
						and (theme != "cafe" or at_place(out)):
					return out
	return []


static func _theme(place: StringName) -> String:
	return String(place).get_slice("_", 0)


## Beds with what grows in them: fuller near the station, sparser in the wild, and no plant without its bed.
static func _planted(beds: Array[Dictionary], plants: Array[Dictionary], made: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = made.duplicate()
	var used: Dictionary[int, bool] = {}
	var near: Dictionary[Vector2i, Array] = {}
	for i: int in plants.size():
		near.get_or_add(Vector2i((plants[i].at / 8.0).floor()), []).append(i)
	for bed: Dictionary in beds:
		var mine: Array[int] = []
		var around: Array[Dictionary] = []
		var home := Vector2i((bed.at / 8.0).floor())
		for x: int in range(-1, 2):
			for z: int in range(-1, 2):
				for i: int in near.get(home + Vector2i(x, z), []):
					var plant: Dictionary = plants[i]
					var gap: float = plant.at.distance_to(bed.at)
					if gap < bed.radius + plant.radius:
						around.append(plant)
					if gap + plant.radius <= bed.radius + 0.001 and not used.has(i):
						mine.append(i)
		var wild: bool = is_wild(bed.at)
		for i: int in mine:
			var plant: Dictionary = plants[i]
			# A few small plants fewer make the same bed look thin and windblown.
			if wild and plant.kind in MapFillNear.SMALL_KINDS and MapFillNear._roll(roundi(plant.at.x * 16), roundi(plant.at.y * 16), 3741) < WILD_LOSS:
				continue
			used[i] = true
			out.append(plant)
		if bed.at.length() < DENSE_M:
			_more(bed, around, made, out)
		# Soil with nothing left on it goes. A scene may have taken the whole bed: then the soil is the scene's.
		if not around.is_empty() or made.any(func(piece: Dictionary) -> bool: return piece.at.distance_to(bed.at) < bed.radius):
			out.append(bed)
	return out


static func _more(bed: Dictionary, around: Array[Dictionary], made: Array[Dictionary], out: Array[Dictionary]) -> void:
	var count: int = 0
	var i: int = roundi(bed.at.x * 16)
	var k: int = roundi(bed.at.y * 16)
	var turn: float = TAU * MapFillNear._roll(i, k, 3742)
	for j: int in 30:
		if count >= MORE_BUSHES:
			break
		var at: Vector2 = bed.at + Vector2.from_angle(j * 2.39996 + turn) * sqrt((j + 0.5) / 30.0) * bed.radius
		var key: StringName = BUSHES[int(MapFillNear._roll(i + j, k, 3743) * BUSHES.size())]
		var bush: Dictionary = MapFillNear._piece(key, at.snapped(Vector2.ONE / 64), TAU * MapFillNear._roll(i, k + j, 3744),
			0.85 + 0.35 * MapFillNear._roll(i + j, k + j, 3745))
		if at.distance_to(bed.at) + bush.radius > bed.radius or not _off_trails(bush, PLANT_OFF_M) or not _clear_of(bush, made) or _on_street(bush) \
				or not MapFillNear._visible_site(bush):
			continue
		if around.any(func(plant: Dictionary) -> bool:
				return plant.at.distance_to(bush.at) < (plant.radius + bush.radius) * MIXED):
			continue
		around.append(bush)
		out.append(bush)
		count += 1
