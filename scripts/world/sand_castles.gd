extends RefCounted

const SHAPES := ["Round tower", "Square keep", "Star"]
const FINDS := ["Smooth pebble", "Tiny shell fossil", "Shy sand crab"]
const FLAGS := ["Pennant", "Square", "Fork", "Diamond", "Cross", "Heart"]
const HELP := ["Wall", "Tower"]
const LIMIT := 1000000000


static func surprise(world: int, day: int, slot: int) -> int:
	var roll := ZoneDepth.stream(world, "castle", slot, day)
	return ZoneDepth.draw(roll, 1, 3) if ZoneDepth.draw(roll, 0, 10) == 0 else -1


static func _number(value: Variant, top: int) -> bool:
	return value is int and value >= 0 and value <= top


static func _table(value: Variant, limit: int) -> bool:
	return value is Dictionary and not value.is_typed() and value.size() <= limit


static func _player(who: Variant, guests: Array) -> bool:
	return who is String and who.length() <= 26 and (who == GameState.HOST_PLAYER_ID or who in guests)


static func stamps(parts: Variant) -> bool:
	return parts is String and parts.length() == 3 and parts.replace("0", "").replace("1", "").replace("2", "") == ""


static func valid(book: Variant, guests: Array, day: int) -> bool:
	if not _table(book, 3):
		return false
	if book.is_empty():
		return true
	if not _table(book.get("plots"), 4) or not _table(book.get("players"), GameState.MAX_KNOWN_GUESTS + 1):
		return false
	if not book.get("turns") is PackedInt32Array or book.turns.size() != 4:
		return false
	for turn: int in book.turns:
		if not _number(turn, LIMIT):
			return false
	for who: Variant in book.players:
		# Last paid day, XP today and nine sticker bits.
		var tally: Variant = book.players[who]
		if not _player(who, guests) or not tally is PackedInt32Array or tally.size() != 3:
			return false
		if not _number(tally[0], day) or not _number(tally[1], 3) or not _number(tally[2], 511):
			return false
	for slot: Variant in book.plots:
		var row: Variant = book.plots[slot]
		if not _number(slot, 3) or not _table(row, 8) or not _player(row.get("maker"), guests):
			return false
		if not _number(row.get("born"), day) or not _number(row.get("through"), day) or not _number(row.get("age"), 2):
			return false
		var span: int = row.through - row.born
		if row.through != day or row.age < span or row.age > 2 * span:
			return false
		if not _number(row.get("shape"), 2) or not stamps(row.get("parts")) or not _number(row.get("flag"), 5):
			return false
		if not book.players.has(row.maker) or not _table(row.get("friends"), 3):
			return false
		for friend: Variant in row.friends:
			if not _player(friend, guests) or not book.players.has(friend) or friend == row.maker or not _number(row.friends[friend], 11):
				return false
	return true


static func forget(farm: Node, who: String) -> void:
	var book: Dictionary = farm.sand_castles
	if book.is_empty():
		return
	var changed: bool = book.players.erase(who)
	for slot: int in book.plots.keys():
		var row: Dictionary = book.plots[slot]
		if row.maker == who:
			book.plots.erase(slot)
			changed = true
		elif row.friends.erase(who):
			changed = true
	if changed:
		farm.castles_changed.emit()


static func dawn(farm: Node, day: int, rough: bool) -> void:
	var plots: Dictionary = farm.sand_castles.get("plots", {})
	var changed := false
	for slot: int in plots.keys():
		var row: Dictionary = plots[slot]
		if day <= row.through:
			continue
		row.age += day - row.through + int(rough)
		row.through = day
		if row.age >= 3:
			plots.erase(slot)
		changed = true
	if changed:
		if rough:
			farm.post_phone("The storm softened the sand castles by an extra day.")
		farm.castles_changed.emit()


# Sweep 1 m samples over the whole 6 m square on the reachable side. The first
# shelf rises 0.14 m at most. The others lie well apart on the river and its lake,
# so that even the widest building can only close one of them before the farm keeps one.
const SITES := [Vector2(-44, -22), Vector2(-62, -32), Vector2(-70, 80), Vector2(-82, 46)]
const HALF := 3.0
static var _seed: int
static var _sites: Array[Vector2] = []


## Picked once for a farm and then kept (KeptSpots): digging or building nearby never moves the castles.
static func site(farm: Node) -> Vector2:
	if not Terrain.river_cut:
		return Vector2.INF
	var kept := KeptSpots.lasting(farm, KeptSpots.CASTLE)
	if kept in SITES:
		return kept
	if _seed != farm.world_seed or _sites.is_empty():
		_seed = farm.world_seed
		_sites.clear()
		var anchors := FarmEdges.anchors(_seed, [])
		var poles := EnvScatter.reserved_cells(_seed)
		for at: Vector2 in SITES:
			var box := Rect2(at, Vector2.ZERO).grow(HALF + 2)
			if anchors.any(func(p: Dictionary) -> bool: return box.intersects(Rect2(p.at - p.half * 1.2, p.half * 2.4))):
				continue
			if not poles.keys().any(func(c: Vector2i) -> bool: return box.intersects(Rect2(Vector2(c * 2), Vector2.ONE * 2))):
				_sites.append(at)
	for at: Vector2 in _sites:
		if _clear(farm, at):
			return at
	return Vector2.INF


static func _clear(farm: Node, at: Vector2) -> bool:
	for cell: Vector2i in cells(at):
		if farm.dug.has(cell):
			return false
	var margin := cells(at, 2.0)
	for cell: Vector2i in margin:
		if farm.stone_pieces.has(cell) or farm.plantings.has(Vector3i(cell.x, 0, cell.y)):
			return false
	# A building can start up to two cells outside the margin and reach into it.
	for origin: Vector2i in cells(at, 6.0):
		if farm.structures.has(origin):
			var row: Dictionary = farm.structures[origin]
			for cell: Vector2i in Structures.footprint(origin, row.kind, row.get("rot", 0)):
				if margin.has(cell):
					return false
	return true


# Include adjoining cells sharing a height sample. Only hide decorative rolls
# after placement so their neighbors keep their original positions.
static func cells(at: Vector2, extra: float = 0.1) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	if at.is_finite():
		SurfaceScatter._mark_box(out, at, Vector2.ONE * (HALF + extra))
	return out


static func clearing() -> Dictionary[Vector2i, bool]:
	return cells(site(GameState), 2.0)


static func by_sand(at: Vector2, reach: float = Forage.RADIUS_M) -> bool:
	for center: Vector2 in SITES:
		if Rect2(center, Vector2.ZERO).grow(HALF + 2 + reach).has_point(at):
			return true
	return false


static func near(farm: Node, who: String, at: Vector2) -> bool:
	if not at.is_finite() or farm.place_of(who) != ZonePresence.FARM:
		return false
	var walkers: Node = farm._walkers()
	var foot := ClaimCase.foot_of(farm, who)
	return foot.is_finite() and walkers.out.has(who) and walkers.spot(walkers.out[who]).is_finite() \
			and not walkers.driving.has(who) and not walkers.rolling.has(who) and not walkers.is_in_area(who) and not walkers.is_in_zone(who) and not walkers.is_riding(who) and not walkers.on_moon.has(who) \
			and Rect2(at - Vector2.ONE * 3.2, Vector2.ONE * 6.4).has_point(foot) and WestRiver.shore_m(foot) >= 0


static func can_help(row: Dictionary, who: String, day: int) -> bool:
	return row.born == day and row.maker != who and not row.friends.has(who) and row.friends.size() < 3


static func turn(book: Dictionary, slot: int) -> int:
	return 0 if book.is_empty() else book.turns[slot]


static func next_free(book: Dictionary) -> String:
	var oldest := 0
	for row: Dictionary in book.get("plots", {}).values():
		oldest = maxi(oldest, row.age)
	return "Next plot opens tomorrow" if oldest == 2 else "Next plot opens in %d days" % (3 - oldest)


# Only planting the flag takes the plot. Until then the whole draft belongs to the
# screen. A turn survives smoothing, so even a very late duplicate cannot rebuild.
static func stamp(farm: Node, who: String, slot: int, day: int, expected: int, design: String) -> String:
	if FarmCommands.guest or not _number(slot, 3) or not _player(who, farm.guest_ids.values()) \
			or not is_finite(GameClock.elapsed_days) or day != GameClock.get_day_index() or not _number(day, PuckerCase.MAX_DAY):
		return "Check the plot and the day."
	if not near(farm, who, site(farm)):
		return "Stand on the sand by the bucket."
	var book: Dictionary = farm.sand_castles
	if book.is_empty():
		book = {"plots": {}, "players": {}, "turns": PackedInt32Array([0, 0, 0, 0])}
	if expected != turn(book, slot) or expected >= LIMIT:
		return "That plot changed. Take another look."
	var row: Dictionary = book.plots.get(slot, {})
	var bits := 0
	if design == "smooth" and row.get("maker") == who:
		book.plots.erase(slot)
	elif not row.is_empty() and design.length() == 2 and design[0] in "01" and design[1] in "012345":
		if not can_help(row, who, day):
			return "Each friend gets one turn. Three friends fit."
		row.friends[who] = int(design[0]) * 6 + int(design[1])
		bits = 1 << 3
		var maker: PackedInt32Array = book.players[row.maker]
		maker[2] |= bits
		book.players[row.maker] = maker
	elif row.is_empty() and design.length() == 5 and design[0] in "012" and stamps(design.substr(1, 3)) and design[4] in "012345":
		var shape := int(design[0])
		var parts := design.substr(1, 3)
		book.plots[slot] = {"maker": who, "born": day, "through": day, "age": 0, "shape": shape,
				"parts": parts, "flag": int(design[4]), "friends": {}}
		bits = 1 << shape
		if parts == "111":
			bits |= 1 << 4
		elif not "1" in parts:
			bits |= 1 << 5
		var found := surprise(farm.world_seed, day, slot)
		if found >= 0:
			bits |= 1 << (6 + found)
	else:
		return "Pick a free plot or check the bucket."
	# Friends can both add to the same castle from the same snapshot.
	if design.length() != 2:
		book.turns[slot] += 1
	farm.sand_castles = book
	if bits:
		var tally: PackedInt32Array = book.players.get(who, PackedInt32Array([day, 0, 0]))
		if tally[0] != day:
			tally[0] = day
			tally[1] = 0
		tally[2] |= bits
		var pay: bool = tally[1] < 3
		tally[1] += int(pay)
		book.players[who] = tally
		if pay:
			farm.give_skill_xp("earthworks", 1, who)
	farm.castles_changed.emit()
	return ""
