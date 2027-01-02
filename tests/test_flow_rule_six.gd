extends RefCounted
## Flow rule 6 of the map plan, slice 1254: no lone object. Anything made by people stands within 4 m of a path,
## a house or a work spot, or within 3 m of two other things that explain it.

const Tidy := preload("res://scripts/world/fill_tidy.gd")
const FootPaths := preload("res://scripts/world/foot_paths.gd")
const SEEDS: Array[int] = [1, 2, 357, 369, 777, 9001]


## A small scene counts as one thing: a stool is explained by its table, and the table needs the path.
func test_nothing_made_stands_alone() -> String:
	for world_seed: int in SEEDS:
		var pieces: Array[Dictionary] = MapFillNear.layout(world_seed)
		var scenes: Dictionary[StringName, Array] = {}
		for piece: Dictionary in pieces:
			if piece.place != &"":
				scenes.get_or_add(piece.place, []).append(piece)
		for place: StringName in scenes:
			# The star pictures are watched from this camp, far from the lamps on purpose.
			if String(place).begins_with("stars_"):
				continue
			# A scene made for one plaza or for the Old Colony Hab belongs to it.
			if Tidy.at_place(scenes[place]):
				continue
			if not scenes[place].any(func(piece: Dictionary) -> bool: return _explained(piece, pieces)):
				return "Seed %d: %s stands alone at %s" % [world_seed, place, scenes[place][0].at]
	return ""


func _explained(piece: Dictionary, pieces: Array[Dictionary]) -> bool:
	if Tidy.reason_gap(piece.at) - piece.radius <= 4.0:
		return true
	var others: int = 0
	for other: Dictionary in pieces:
		if other.place != &"" and other.place != piece.place and piece.at.distance_to(other.at) - piece.radius - other.radius <= 3.0:
			others += 1
	return others >= 2


func test_nothing_stands_on_a_trail() -> String:
	for world_seed: int in SEEDS:
		for piece: Dictionary in MapFillNear.layout(world_seed):
			if -FootPaths.trail_inset(piece.at) < piece.radius:
				return "Seed %d: %s lies on a trail at %s" % [world_seed, piece.kind, piece.at]
	return ""


## Tidying is a second look at a finished roll. The roll every find is dealt around stays as it was, the star
## camp stays put, and whatever moved or grew stands on ground that roll had already taken.
func test_tidying_moves_nothing_that_is_dealt() -> String:
	for world_seed: int in SEEDS:
		MapFillNear.reset()
		var rolled: int = str(MapFillNear.rolled_layout(world_seed)).hash()
		var bench: Vector2 = MapFillNear.telescope(world_seed)
		var dealt: Array[Dictionary] = MapFillNear.dealt_layout(world_seed)
		var drawn: Array[Dictionary] = MapFillNear.layout(world_seed)
		if str(MapFillNear.rolled_layout(world_seed)).hash() != rolled or MapFillNear.telescope(world_seed) != bench:
			return "Seed %d was rolled differently" % world_seed
		var camp: Callable = func(piece: Dictionary) -> bool: return String(piece.place).begins_with("stars_")
		if dealt.filter(camp) != drawn.filter(camp):
			return "Seed %d: the star camp moved" % world_seed
		var ground: Dictionary[Vector2i, bool] = {}
		for piece: Dictionary in MapFillNear.rolled_layout(world_seed) + dealt.filter(camp):
			for cell: Vector2i in MapFillNear._cells(piece.at, piece.radius):
				ground[cell] = true
		for piece: Dictionary in drawn:
			if not MapFillNear._cells(piece.at, piece.radius).all(func(cell: Vector2i) -> bool: return ground.has(cell)):
				return "Seed %d: %s took new ground at %s" % [world_seed, piece.kind, piece.at]
		if str(drawn) != str(MapFillNear.layout(world_seed)):
			return "Seed %d is tidied differently the second time" % world_seed
	return ""


## Bushes grow in groups, close together by the station and looser out in the wild.
func test_beds_are_fuller_near_the_station() -> String:
	var near := Vector2.ZERO
	var far := Vector2.ZERO
	for world_seed: int in SEEDS:
		var pieces: Array[Dictionary] = MapFillNear.layout(world_seed)
		for bed: Dictionary in pieces:
			if not bed.patch:
				continue
			var grows: int = 0
			for piece: Dictionary in pieces:
				if not piece.patch and piece.place == &"" and piece.at.distance_to(bed.at) < bed.radius:
					grows += 1
			var sum := Vector2(grows, PI * bed.radius * bed.radius)
			if bed.at.length() < Tidy.DENSE_M:
				near += sum
			elif Tidy.is_wild(bed.at):
				far += sum
	if near.y == 0.0 or far.y == 0.0:
		return "No beds to compare"
	var ratio: float = near.x / near.y / (far.x / far.y)
	return "" if ratio > 1.35 else "Beds near the station hold only %.2f times as much as those in the wild" % ratio
