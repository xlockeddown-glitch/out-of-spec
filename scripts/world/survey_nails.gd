class_name SurveyNails
extends RefCounted

# [PLACEHOLDER] Daily count, spacing, reach and thread milestones.
const COUNT: int = 3
const GAP: float = 14.0
const REACH: float = 1.2
const STEPS: Array[int] = [1, 6, 15, 30, 60]
const POST := Vector2(11.5, 19)
const BOARD := Vector2(14.9, 18.75)
const SITE := Rect2i(5, 9, 4, 1)
const KEEP: String = "Leave the survey post and board standing."
const DONE: String = "You found all three nails today."
const ALREADY: String = "You already found that nail."
const LIMIT: int = 1000000000
# Retain recent receipts for retries and clock changes. Totals include older days.
const HISTORY: int = 128
const NOTES: Array[String] = [
	"The map starts here. Has anyone seen it?",
	"Level. The bubble disagrees.",
	"Allow for the width of a thumb. Whose?",
	"North again. We must be getting close.",
	"Moved two boots left to miss a beetle.",
	"Spare nail. Do not use.",
	"Straight, unlike Derek.",
	"Hammer missing. Check under lunch.",
	"Measured twice. Got three answers.",
	"Leave room for a very small station.",
	"Please return this hole when finished.",
	"Good soil. Swallowed the pencil.",
	"This marks where we stopped for biscuits.",
	"Lost the line. Still have both ends.",
	"Filed the map somewhere safe. Oh dear."
]

static var _fixed: Dictionary[Vector2i, String] = {}
static var _last: Array = []
static var _reachable: Dictionary[Vector2i, bool] = {}


static func number(world_seed: int, index: int) -> int:
	var order: Array = range(1, NOTES.size() + 1)
	order.sort_custom(func(a: int, b: int) -> bool:
		return ZoneDepth.stream(world_seed, "nail", a, 0) < ZoneDepth.stream(world_seed, "nail", b, 0))
	return order[index % NOTES.size()]


static func stage(total: int) -> int:
	return STEPS.filter(func(n: int) -> bool: return total >= n).size()


# Use the farm route sweep, including player-built enclosures. Flood only on changes.
static func paths(farm: Node) -> Dictionary[Vector2i, bool]:
	var key: Array = [farm.world_seed, farm.structures, farm.stone_pieces, farm.dug]
	if key != _last:
		if _fixed.is_empty():
			_fixed = LayoutSweep.lane_context().fixed
		var blocked: Dictionary[Vector2i, String] = _fixed.duplicate()
		for prop: Dictionary in BigScatter.props(farm.world_seed):
			LayoutSweep._box(blocked, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
		for origin: Vector2i in farm.structures:
			var row: Dictionary = farm.structures[origin]
			for cell: Vector2i in Structures.footprint(origin, row.kind, row.get("rot", 0)):
				blocked[cell] = "building"
		for cell: Vector2i in farm.stone_pieces.keys() + farm.dug.keys():
			blocked[cell] = "works"
		_last = key.duplicate(true)
		# Start on the approach to the hook. The farm centre can have a shed on it.
		_reachable = LayoutSweep._reachable(blocked, Terrain.cell_at(POST + Vector2.DOWN * 2))
		if _reachable.is_empty():
			_reachable = LayoutSweep._reachable(blocked)
	return _reachable


# Each slot has its own full permutation. Skip covered sites in the same order on each peer.
static func spots(farm: Node, day: int) -> Array[Vector2]:
	var world_seed: int = farm.world_seed
	var ground := FarmBorders.open_ground(world_seed)
	var layout := Forage.layout(world_seed, day)
	var finds: Array[Dictionary] = layout.finds + Forage.layout(world_seed, day, true).finds
	var open := paths(farm)
	var result: Array[Vector2] = []
	var cells: int = Forage.WIDTH * Forage.WIDTH
	for slot: int in COUNT:
		var start := ZoneDepth.draw(ZoneDepth.stream(world_seed, "nails", slot, day), 0, cells)
		for attempt: int in cells:
			var at := Forage._candidate((start + attempt * 1931) % cells, 0, false)
			var cell := Terrain.cell_at(at)
			if not open.has(cell) or at.distance_to(POST) < 6.0 or at.distance_to(BOARD) < 6.0 or SITE.has_point(cell) or not Forage._free(at, ground, finds, layout.homes):
				continue
			if result.any(func(other: Vector2) -> bool: return at.distance_to(other) < GAP):
				continue
			if farm.forage_covered(at) or Terrain.water_depth_m(at, true) > 0 or BiomeData.on_road(at):
				continue
			result.append(at)
			break
	return result


# Keep the day's slots in find order so rewinding the clock cannot pay for them twice.
static func problem(rows: Variant, total: Variant, players: Array) -> String:
	if not rows is Dictionary or rows.size() > GameState.MAX_KNOWN_GUESTS + 1 or not total is int or total < 0 or total > LIMIT:
		return "Invalid survey count."
	var remaining: int = total
	for who: Variant in rows:
		var row: Variant = rows[who]
		if not who is String or who not in players or not row is Dictionary or row.size() != 3:
			return "Unknown surveyor."
		if not row.get("total") is int or not row.get("complete") is int or not row.get("days") is Dictionary or row.days.size() > HISTORY or row.total < 1 or row.total > LIMIT or row.complete < 0 or row.complete > row.total / COUNT:
			return "Invalid survey record."
		var complete: int = 0
		var count: int = 0
		for day: Variant in row.days:
			var ids: Variant = row.days[day]
			if not day is int or day < 0 or day > LIMIT or not ids is String or ids.length() not in [1, 2, 3]:
				return "Invalid survey day."
			for id: String in ids:
				if id not in "012" or ids.count(id) != 1:
					return "Invalid nail number."
			count += ids.length()
			complete += int(ids.length() == COUNT)
		remaining -= row.total
		# Each earlier incomplete day contributed one or two. Never trust a future clock.
		var earlier: int = row.days.keys().min() if row.days.size() == HISTORY else 0
		var full: int = row.complete - complete
		var loose: int = row.total - count - full * COUNT
		if full < 0 or loose < 0 or loose > 2 * (earlier - full) or count == 0 or remaining < 0:
			return "Invalid survey totals."
	return ""


static func dig(farm: Node, slot: int, day: int, who: String) -> String:
	var walkers: Node = farm._walkers()
	if FarmCommands.guest or farm.place_of(who) != ZonePresence.FARM or not walkers.is_out_on_farm(who) or walkers.is_riding(who) or who in CoopBeds.in_bed:
		return "Walk over to the nail."
	if who != GameState.HOST_PLAYER_ID and who not in farm.guest_ids.values():
		return "Unknown surveyor."
	if who == farm.local_player_id and not walkers.finders.has(who):
		return "Take the finder first."
	if day != GameClock.get_day_index() or day < 0 or day > LIMIT or slot < 0 or slot >= COUNT:
		return "That nail is not on today's map."
	var row: Dictionary = farm.survey_rows.get(who, {"days": {}, "total": 0, "complete": 0})
	var ids: String = row.days.get(day, "")
	if str(slot) in ids:
		return ALREADY
	if farm.survey_total >= LIMIT or (not farm.survey_rows.has(who) and farm.survey_rows.size() >= GameState.MAX_KNOWN_GUESTS + 1):
		return "The survey book is full."
	var oldest: int = row.days.keys().min() if row.days.size() == HISTORY else -1
	if day < oldest:
		return "That survey day has closed."
	var sites := spots(farm, day)
	if not walkers.is_pose(walkers.out[who]):
		return "Stand over the nail."
	var at := ClaimCase.foot_of(farm, who)
	var slack: float = 0.0 if who == farm.local_player_id else CoopWalkers.AREA_SLACK_M
	if slot >= sites.size() or not at.is_finite() or at.distance_to(sites[slot]) > REACH + slack:
		return "Stand over the nail."
	if oldest >= 0 and ids.is_empty():
		row.days.erase(oldest)
	row.days[day] = ids + str(slot)
	row.total += 1
	row.complete += int(ids.length() + 1 == COUNT)
	farm.survey_rows[who] = row
	farm.survey_total += 1
	farm._award_xp("survey_nail", who)
	farm.nails_changed.emit()
	return ""
