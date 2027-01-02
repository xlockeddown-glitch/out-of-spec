extends RefCounted

const TREE := Vector2(29, 7)
## Where it stood before the dome grew (slice 1239). Ore and the night's lights are still drawn round it.
const FIRST_TREE := Vector2(25, 7)
const REACH: float = 1.6
const SHELF: float = 2.5
## No light comes nearer the tree than this.
const TREE_GAP_M: float = 6.0
const ALL: int = 31
const LIMIT: int = 10000000
const STEPS: Array[int] = [1, 10, 25, 50, 100]
const REFUSED: String = "That release wasn't saved."
const ALREADY: String = "Already safe in the tree."
const KINDS: Array[String] = [
	"Bean Beam. Fits in a pea.",
	"Glow Loaf. Rises twice.",
	"Wink Pickle. Keeps in a jar.",
	"Pocket Comet. Forgot its tail.",
	"Dim Sum. Counts on its feet.",
	"Flash Pants. All six legs match.",
	"Dust Bunny. Hops with its wings.",
	"Soup Star. Orbits a spoon.",
	"Lamp Chop. Bleats very quietly.",
	"Blink Biscuit. Leaves bright crumbs.",
	"Tiny Highness. Knights the cork.",
	"Moon Crumpet. Full of little windows.",
]

## The other side of the dome, where no boulder reaches and nothing can be built.
const OTHER_TREE := Vector2(13, 3)

# Old farms could build here, and on some farms a boulder was drawn here before the tree moved.
static func shelf(farm: Node) -> Vector2:
	return OTHER_TREE if under_boulder(farm.world_seed) or farm.forage_covered(TREE) else TREE

## Broken or not, so the tree never jumps away from somebody holding a jar. The seed alone decides
## it, so the host and every guest find the same tree.
static func under_boulder(world_seed: int) -> bool:
	for id: StringName in FarmBoulders.ROCKS:
		var at: Vector2 = FarmBoulders.position_of(id, world_seed)
		var half: Vector2 = FarmBoulders.half_size(id)
		if TREE.distance_to(TREE.clamp(at - half, at + half)) < REACH:
			return true
	return false

static func count(bits: int) -> int:
	var n: int = 0
	while bits > 0:
		bits &= bits - 1
		n += 1
	return n

static func stage(total: int) -> int:
	return STEPS.filter(func(step: int) -> bool: return total >= step).size()

# Each player draws from the same shuffled dozen. Skipping a night skips no kinds.
static func kind(world_seed: int, index: int) -> int:
	var deck: Array = range(12)
	var roll: int = ZoneDepth.stream(world_seed, "gnat", 0, 0)
	for i: int in index % 12:
		deck.remove_at(ZoneDepth.draw(roll, i, deck.size()))
	return deck[ZoneDepth.draw(roll, index % 12, deck.size())]

static var _terrain: FarmBorders.Taken
static var _walls: Array[Vector2i] = []
static var _walk: Dictionary[Vector2i, bool] = {}

# Use the same conservative routes as the lane checks, including the bridge.
static func reachable(farm: Node, ground: FarmBorders.Taken) -> Dictionary[Vector2i, bool]:
	var walls: Array[Vector2i] = NpcDetours.built_cells(farm.structures, farm.stone_pieces)
	walls.append_array(farm.dug.keys())
	if ground != _terrain or walls != _walls:
		var blocked: Dictionary[Vector2i, String] = LayoutSweep.fixed_cells(farm.world_seed).duplicate()
		for rock: Dictionary in BigScatter.props(farm.world_seed):
			LayoutSweep._box(blocked, rock.at, Vector2(rock.size.x, rock.size.z) * 0.5, "rock")
		for cell: Vector2i in walls:
			blocked[cell] = "built"
		_walk = LayoutSweep._reachable(blocked)
		_walls = walls
		_terrain = ground
	return _walk

# A night is about 270 s at 4 m/s, so the lights stay near the tree: first 45 m, then 60, 75, 100
# and last the whole farm for a crowded one. Lights found nearer stay, the missing ones are drawn from the same rolls, so
# host and guests always land on the same answer. Not cached: what it reads (plantings, stones,
# structures, digging, drawn paths, ground) has no single change mark to key on.
const RANGES: Array[float] = [45.0, 60.0, 75.0, 100.0, INF]

static func _apart(picks: Array[Vector2], at: Vector2) -> bool:
	for p: Vector2 in picks:
		if p.distance_squared_to(at) < 144.0:
			return false
	return true

static func spots(farm: Node, day: int) -> Array[Vector2]:
	return KeptSpots.today_list(farm, KeptSpots.GLOW, day, _pick)

static func _pick(farm: Node, day: int) -> Array[Vector2]:
	var ground := FarmBorders.open_ground(farm.world_seed)
	var walk := reachable(farm, ground)
	var layout := Forage.layout(farm.world_seed, day)
	# Dealt round the tree's first place, so no night's lights moved when the tree did.
	var home: Vector2 = OTHER_TREE if farm.forage_covered(FIRST_TREE) else FIRST_TREE
	var tree: Vector2 = shelf(farm)
	# No light on one of Lin's stands: two prompts would share one ring.
	var stands := LinsDisplay.spots(farm.world_seed, day)
	var roll: int = ZoneDepth.stream(farm.world_seed, "glow", 0, day)
	const CELLS: int = 116 * 116
	# 0 not looked at, 1 fine, 2 no. The ground checks do not depend on the other lights.
	var seen := PackedByteArray()
	seen.resize(CELLS)
	var picks: Array[Vector2] = []
	var find := func(slot: int, limit: float, others: Array[Vector2], clear: Vector2) -> Vector2:
		var start: int = ZoneDepth.draw(roll, slot, CELLS)
		for attempt: int in CELLS:
			var index: int = (start + attempt * 1931) % CELLS
			var at := Vector2(index % 116 * 2 - 115, index / 116 * 2 - 115)
			var away: float = at.distance_to(home)
			if away < TREE_GAP_M or away > limit or seen[index] == 2 or not _apart(others, at) or at.distance_to(clear) < TREE_GAP_M \
					or stands.any(func(p: Vector2) -> bool: return p.distance_to(at) < REACH):
				continue
			if seen[index] == 0:
				var fine: bool = Terrain.cell_at(at) in walk and Forage._free(at, ground, layout.finds, layout.homes) \
					and not farm.forage_covered(at) and not DrawnPaths.on_dealt_path(at, 1)
				seen[index] = 1 if fine else 2
				if not fine:
					continue
			return at
		return Vector2.INF
	for limit: float in RANGES:
		# Lights already found nearer stay; only the missing ones look farther out.
		for slot: int in range(picks.size(), 5):
			var at: Vector2 = find.call(slot, limit, picks, home)
			if not at.is_finite():
				break
			picks.append(at)
		if picks.size() == 5:
			break
	# Only a light the tree now stands beside looks for another place. The others keep theirs.
	for slot: int in picks.size():
		if picks[slot].distance_to(tree) >= TREE_GAP_M:
			continue
		for limit: float in RANGES:
			var at: Vector2 = find.call(slot, limit, picks, tree)
			if at.is_finite():
				picks[slot] = at
				break
	return picks

static func done(farm: Node, who: String, day: int) -> int:
	var row: Dictionary = farm.gnat_books.get(who, {})
	return row.mask if row.get("day") == day else 0

# Deal the remaining kinds in slot order. With fewer than five left, the last
# few lights can look alike. Redeal those when one goes into the jar.
static func next_kind(farm: Node, who: String, slot: int) -> int:
	var jar: Dictionary = farm.gnat_jars.get(who, {})
	var seen: int = jar.get("seen", farm.gnat_books.get(who, {}).get("seen", 0))
	var used: int = jar.get("mask", 0) | done(farm, who, GameClock.get_day_index())
	var rank: int = (slot - count(used & ((1 << slot) - 1))) % (12 - count(seen))
	for i: int in 12:
		var id: int = kind(farm.world_seed, i)
		if not (seen & (1 << id)):
			if rank == 0:
				return id
			rank -= 1
	return 0

static func outside(farm: Node, who: String) -> bool:
	var w: Node = farm._walkers()
	return farm.place_of(who) == ZonePresence.FARM and who not in CoopBeds.in_bed \
		and w.is_out_on_farm(who) and not w.is_in_zone(who) and not w.is_riding(who) and not w.is_in_area(who) and w.is_pose(w.out[who])

static func present(farm: Node, who: String, day: int) -> bool:
	return not FarmCommands.guest and day >= 0 and day <= LIMIT and day == GameClock.get_day_index() \
		and not who.is_empty() and who.length() <= CoopSession.MAX_TEXT and who in farm.players_present() and (who == GameState.HOST_PLAYER_ID or who in farm.guest_ids.values()) \
		and outside(farm, who) and farm.forage_night()

static func near(farm: Node, who: String, at: Vector2, reach: float) -> bool:
	var slack: float = CoopWalkers.AREA_SLACK_M if who != farm.local_player_id else 0.0
	return ClaimCase.foot_of(farm, who).distance_to(at) <= reach + slack

const TAKE: int = -1
const RETURN: int = -2

static func hold(farm: Node, who: String, day: int, slot: int) -> String:
	if not present(farm, who, day) or slot < RETURN or slot >= 5:
		return "Walk out after dark."
	var jar: Dictionary = farm.gnat_jars.get(who, {})
	if slot < 0:
		if not near(farm, who, shelf(farm), SHELF):
			return "Come back to the tree."
		if slot == RETURN:
			farm.gnat_jars.erase(who)
		elif jar.is_empty() and farm.gnat_jars.size() < CoopSession.MAX_PLAYERS:
			farm.gnat_jars[who] = {"day": day, "mask": 0, "seen": farm.gnat_books.get(who, {}).get("seen", 0)}
	else:
		if jar.get("day") != day or (jar.mask | done(farm, who, day)) & (1 << slot):
			return "Check your jar."
		var places := spots(farm, day)
		if slot >= places.size() or not near(farm, who, places[slot], REACH):
			return "A little closer."
		jar.seen |= 1 << next_kind(farm, who, slot)
		if jar.seen == 4095:
			jar.seen = 0
		jar.mask |= 1 << slot
	farm.gnats_changed.emit()
	return ""

# Even a trail of reported positions cannot prove the walk. Pay only one XP per light.
static func release(farm: Node, who: String, day: int, mask: int) -> String:
	if mask <= 0 or mask > ALL or not present(farm, who, day) or not near(farm, who, shelf(farm), SHELF):
		return REFUSED
	var row: Dictionary = farm.gnat_books.get(who, {})
	var paid: int = done(farm, who, day)
	if (mask & paid) == mask:
		return ALREADY
	var jar: Dictionary = farm.gnat_jars.get(who, {})
	var n: int = count(mask)
	if (who not in farm.gnat_books and farm.gnat_books.size() >= GameState.MAX_KNOWN_GUESTS + 1) \
			or paid & mask or jar.get("day") != day or jar.mask != mask or day < row.get("day", 0) \
			or farm.gnat_total > LIMIT - n:
		return REFUSED
	farm.gnat_books[who] = {"day": day, "mask": paid | mask, "seen": jar.seen,
		"total": row.get("total", 0) + n, "full": row.get("full", 0) + int((paid | mask) == ALL)}
	farm.gnat_total += n
	jar.mask = 0
	farm._award_xp("glow_gnat", who, n)
	farm.gnats_changed.emit()
	return ""

static func valid(rows: Variant, total: Variant, guests: Variant, jars: bool = false) -> bool:
	if not rows is Dictionary or rows.is_typed() or not guests is Dictionary or not total is int or total < 0 or total > LIMIT:
		return false
	if rows.size() > (CoopSession.MAX_PLAYERS if jars else GameState.MAX_KNOWN_GUESTS + 1):
		return false
	for who: Variant in rows:
		var row: Variant = rows[who]
		if not who is String or who.is_empty() or who.length() > CoopSession.MAX_TEXT or (who != GameState.HOST_PLAYER_ID and who not in guests.values()):
			return false
		if not row is Dictionary or row.is_typed() or row.size() != (3 if jars else 5):
			return false
		for field: String in ["day", "mask", "seen"] if jars else ["day", "mask", "seen", "total", "full"]:
			if not row.get(field) is int or row[field] < 0 or row[field] > LIMIT:
				return false
		if row.mask > ALL or row.seen >= 4095:
			return false
		if not jars:
			total -= row.total
			var prev: int = row.full - int(row.mask == ALL)
			if not row.mask or prev < 0 or count(row.seen) != row.total % 12 or row.total < prev * 5 + count(row.mask):
				return false
	return total >= 0
