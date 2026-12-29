class_name StarPictures
extends RefCounted
## The day index turns at 06:00, after dawn. Both sides of midnight share a deal.

const TABLE: StringName = &"star_pictures"
const REACH: float = 3.0
const BAD: String = "The star pictures have a damaged record."


static func pictures() -> Array[Dictionary]:
	return DataManager.get_records(TABLE, "pictures")


static func picture(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, id, "pictures")


static func tonight(world_seed: int) -> Array[String]:
	return deal(world_seed, GameClock.get_day_index())


# Shuffle four nights at a time. One fixed column keeps adjacent deals distinct.
static func deal(world_seed: int, day: int) -> Array[String]:
	var deck: Array[String] = []
	for row: Dictionary in pictures():
		deck.append(row.id)
	if deck.size() < 3:
		return deck
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "eyepiece"])
	for i: int in range(deck.size() - 1, 0, -1):
		var other: int = rng.randi_range(0, i)
		var held: String = deck[i]
		deck[i] = deck[other]
		deck[other] = held
	var out: Array[String] = []
	var block: int = floori(day / 4.0)
	for column: int in 3:
		var index: int = 4 * column + posmod(day + block * column, 4)
		if index < deck.size():
			out.append(deck[index])
	for id: String in deck:
		if out.size() < 3 and id not in out:
			out.append(id)
	return out


static func near(farm: Node, who: String) -> bool:
	return reachable_telescope(farm, who).is_finite()


static func reachable_telescope(farm: Node, who: String) -> Vector2:
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	# The distance first: whether something covers the telescope takes a look at every building.
	if not foot.is_finite() or farm.place_of(who) != ZonePresence.FARM \
			or foot.distance_to(MapFillNear.telescope(farm.world_seed)) > REACH:
		return Vector2.INF
	return MapFillNear.usable_telescope(farm.world_seed, farm)


static func sky(farm: Node) -> String:
	var why: String = StarCase.sky_problem(farm)
	return "The stars are hiding behind the dust." if why == StarCase.line("storm") else why


static func done(farm: Node, who: String) -> Array:
	return farm.star_night.done.get(who, []) if farm.star_night.get("day") == GameClock.get_day_index() else []


static func report(farm: Node, who: String, id: String) -> String:
	if FarmCommands.guest or who not in farm.players_present() or who == farm.MANAGER_ID or farm.robots.has(who):
		return "Walk over to the telescope first."
	if not ClaimCase.foot_of(farm, who).is_finite():
		return ClaimCase.line("on_foot")
	if not near(farm, who):
		return "Walk over to the telescope first."
	var why: String = sky(farm)
	if why != "":
		return why
	if id not in tonight(farm.world_seed):
		return "That picture isn't up just now."
	if id in done(farm, who) or done(farm, who).size() >= 3:
		return "That one is already in your notebook."
	var day: int = GameClock.get_day_index()
	if farm.star_night.get("day") != day:
		farm.star_night = {"day": day, "done": {}}
	farm.star_night.done.get_or_add(who, []).append(id)
	var mine: Array = farm.star_finds.get_or_add(who, [])
	var first: bool = id not in mine
	if first:
		mine.append(id)
	if id not in farm.star_board:
		farm.star_board.append(id)
	var source: Dictionary = DataManager.get_record(&"skills", "star_picture", "xp_sources")
	farm._award_xp("star_picture", who, float(source.first_scale) if first else 1.0)
	farm.star_pictures_changed.emit()
	return ""


# A well-formed old id may have left the catalogue. Discard it when installing the save.
static func _valid(ids: Variant, limit: int) -> bool:
	if not ids is Array or ids.size() > limit:
		return false
	for id: Variant in ids:
		if not id is String or id.length() > 32 or not id.is_valid_ascii_identifier() or ids.count(id) != 1:
			return false
	return true


static func problem(data: Dictionary) -> String:
	var night: Variant = data.get("star_night", {})
	var guests: Variant = data.get("guest_ids", {})
	if not night is Dictionary or not guests is Dictionary:
		return BAD
	if not night.is_empty() and (night.size() != 2 or not night.get("day") is int or night.day < 0 \
			or night.day > 2147483647 or not night.get("done") is Dictionary):
		return BAD
	var most: int = pictures().size()
	if not _valid(data.get("star_board", []), most):
		return BAD
	for limit: int in [3, most]:
		var records: Variant = night.get("done", {}) if limit == 3 else data.get("star_finds", {})
		if not records is Dictionary or records.size() > GameState.MAX_KNOWN_GUESTS + 1:
			return BAD
		for who: Variant in records:
			if not who is String or who not in [GameState.HOST_PLAYER_ID] + guests.values() or not _valid(records[who], limit):
				return BAD
	return ""


static func current(ids: Array) -> Array:
	return ids.filter(func(id: String) -> bool: return not picture(id).is_empty())


# The outline is a closed path. Either end of the part already traced can grow.
var row: Dictionary
var turn: float
var stars: Array[Vector2] = []
var edges: Array[Vector2i] = []
var chosen: Array[int] = []
var moves: Array[Array] = []
const DIRECTIONS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]


func _init(id: String, world_seed: int, day: int) -> void:
	row = picture(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, day, id])
	turn = rng.randf_range(-1.15, 1.15)
	for point: Array in row.stars:
		stars.append(Vector2(point[0], point[1]).rotated(turn))
	for i: int in stars.size():
		edges.append(Vector2i(i, 0 if i + 1 == stars.size() else i + 1))
	var outline: PackedVector2Array = PackedVector2Array(stars)
	# Decoys stay inside the bezel with their cursor ring, and clear of every outline edge.
	for attempt: int in 600:
		var at: Vector2 = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 8.6
		if stars.all(func(p: Vector2) -> bool: return at.distance_to(p) >= 2.0) and edges.all(func(e: Vector2i) -> bool:
				return Geometry2D.get_closest_point_to_segment(at, outline[e.x], outline[e.y]).distance_to(at) >= 1.5):
			stars.append(at)
		if stars.size() == edges.size() + 14:
			break
	_navigation()


func choose(index: int) -> bool:
	if index < 0 or index >= edges.size() or index in chosen:
		return false
	if chosen.is_empty() or edges[index].y in chosen or edges[index - 1].x in chosen:
		chosen.append(index)
		return true
	return false


func _navigation() -> void:
	for i: int in stars.size():
		var neighbours: Array[int] = []
		for direction: Vector2 in DIRECTIONS:
			var best: float = INF
			var target: int = i
			for j: int in stars.size():
				var offset: Vector2 = stars[j] - stars[i]
				var forward: float = direction.dot(offset)
				if forward > 0 and offset.length_squared() / forward < best:
					best = offset.length_squared() / forward
					target = j
			neighbours.append(target)
		moves.append(neighbours)
	# A crowded cluster can hide a star in every direction. Keep vertical steps
	# nearest, but link horizontal steps in x order if the graph has any traps.
	for start: int in stars.size():
		var reached: Array[int] = [start]
		for cursor: int in stars.size():
			if cursor == reached.size():
				var order: Array[int] = []
				order.assign(range(stars.size()))
				order.sort_custom(func(a: int, b: int) -> bool: return stars[a].x < stars[b].x)
				for k: int in order.size() - 1:
					moves[order[k]][1] = order[k + 1]
					moves[order[k + 1]][0] = order[k]
				return
			for next: int in moves[reached[cursor]]:
				if next not in reached:
					reached.append(next)
