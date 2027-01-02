class_name SurveyNails
extends RefCounted

# [PLACEHOLDER] Daily count, spacing, reach and thread milestones.
const COUNT: int = 3
const BAND_GAP_M: float = 14.0  # [PLACEHOLDER] least distance between two slots' bands
const FIND_GAP_M: float = 6.0  # [PLACEHOLDER] a nail keeps this far from the day's finds
const SPARE_GAP_M: float = 3.0  # [PLACEHOLDER] but may come this near when its band is built over
const DOME_GAP_M: float = 0.4  # room for one beside the lab dome's wall
const REACH: float = 1.2
const STEPS: Array[int] = [1, 6, 15, 30, 60]
const POST := Vector2(11.6, 18.4)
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
static var _routes: Dictionary = {}
static var _first_of: Dictionary[Vector2i, String] = {}
static var _first_paths: Dictionary[Vector2i, bool] = {}
static var _spots_key: Array = []
static var _spots: Array[Vector2] = []
static var _bands_key: Array = []
static var _bands: Array = []
static var _cuts := Vector2i.ZERO
static var _swap: bool = false
static var _spares: Array = []


static func number(world_seed: int, index: int) -> int:
	var order: Array = range(1, NOTES.size() + 1)
	order.sort_custom(func(a: int, b: int) -> bool:
		return ZoneDepth.stream(world_seed, "nail", a, 0) < ZoneDepth.stream(world_seed, "nail", b, 0))
	return order[index % NOTES.size()]


static func stage(total: int) -> int:
	return STEPS.filter(func(n: int) -> bool: return total >= n).size()


# Use the farm route sweep, including player-built enclosures. Flood only on changes.
static func paths(farm: Node) -> Dictionary[Vector2i, bool]:
	if farm.has_meta(&"first_dome"):
		var fixed: Dictionary[Vector2i, String] = LayoutSweep.first_cells(farm.world_seed)
		if _first_paths.is_empty() or not is_same(fixed, _first_of):
			_first_of = fixed
			_first_paths = _flood(farm, false, fixed)
		return _first_paths
	return _paths(farm, false)


## A walker can cross a path tile even though a nail or stone cannot go there.
static func walking_paths(farm: Node) -> Dictionary[Vector2i, bool]:
	return _paths(farm, true)


static func _paths(farm: Node, walking: bool) -> Dictionary[Vector2i, bool]:
	var key: Array = [farm.world_seed, farm.structures, farm.stone_pieces, farm.dug]
	if key != _last:
		_last = key.duplicate(true)
		_routes.clear()
	if not _routes.has(walking):
		_fixed = LayoutSweep.fixed_cells(farm.world_seed)  # This farm's rocks, not the last one's.
		_routes[walking] = _flood(farm, walking, _fixed)
	return _routes[walking]


static func _flood(farm: Node, walking: bool, fixed: Dictionary[Vector2i, String]) -> Dictionary[Vector2i, bool]:
	var blocked: Dictionary[Vector2i, String] = fixed.duplicate()
	for prop: Dictionary in BigScatter.props(farm.world_seed):
		if prop.cells.any(SnowBank.on_footprint) or prop.cells.any(func(cell: Vector2i) -> bool: return cell in SnowPlay.cells()):
			continue
		LayoutSweep._box(blocked, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
	for origin: Vector2i in farm.structures:
		var row: Dictionary = farm.structures[origin]
		if not Structures.blocks(row.kind):
			continue
		for cell: Vector2i in Structures.footprint(origin, row.kind, row.get("rot", 0)):
			blocked[cell] = "building"
	# A walker steps over pads, channels and dug ground. Only a wall stops them.
	for cell: Vector2i in farm.stone_pieces:
		if not walking or farm.stone_pieces[cell] == StonePieces.WALL:
			blocked[cell] = "works"
	if not walking:
		for cell: Vector2i in farm.dug:
			blocked[cell] = "works"
	# Start on the approach to the hook. The farm centre can have a shed on it.
	var reachable := LayoutSweep._reachable(blocked, Terrain.cell_at(POST + Vector2.DOWN * 2))
	return LayoutSweep._reachable(blocked) if reachable.is_empty() else reachable


# Each slot keeps to its own band of the farm's free ground, with BAND_GAP_M between bands, so covering one
# nail can never move another. The bands hold the same count of free sites whatever is built, so a
# slot always has somewhere to go. When all of them are built over, a spare site of the same band, nearer to
# the day's finds or 1 m off the grid, takes the nail. They swap sides and order each day. A slot with no site is Vector2.INF.
# One layout change is worked out once, for the dig and for every screen.
static func spots(farm: Node, day: int) -> Array[Vector2]:
	return KeptSpots.today_list(farm, KeptSpots.NAILS, day, _pick)


static func _pick(farm: Node, day: int) -> Array[Vector2]:
	var key: Array = [day, farm.world_seed, farm.structures, farm.stone_pieces, farm.dug, farm.plantings.keys(), farm.well_state, farm.has_meta(&"first_dome")]
	if key == _spots_key:
		return _spots
	var open := paths(farm)
	var bands := _bands_for(farm.world_seed, day)
	var shift: int = ZoneDepth.draw(ZoneDepth.stream(farm.world_seed, "nails", COUNT, day), 0, COUNT)
	var result: Array[Vector2] = []
	for slot: int in COUNT:
		var found := Vector2.INF
		var which: int = (slot + shift) % COUNT
		for spare: bool in [false, true]:
			var band: Array = _spares_for(farm.world_seed, day)[which] if spare else bands[which]
			var start: int = ZoneDepth.draw(ZoneDepth.stream(farm.world_seed, "nails", slot, day), 0, maxi(band.size(), 1))
			for attempt: int in band.size():
				var at: Vector2 = band[(start + attempt) % band.size()]
				var cell := Terrain.cell_at(at)
				if open.has(cell) and not farm.forage_covered(at) and (farm.has_meta(&"first_dome") or not FirstDome.at_the_dome(at, DOME_GAP_M)) and not WellRig.on_pad(farm.well_state, cell):
					found = at
					break
			if found.is_finite():
				break
		result.append(found)
	_spots_key = key.duplicate(true)
	result.make_read_only()  # every caller shares it
	_spots = result
	return _spots


# Free sites for the seed and day, whatever is built, in three bands across the farm.
static func _bands_for(world_seed: int, day: int) -> Array:
	if _bands_key == [world_seed, day]:
		return _bands
	var turn := ZoneDepth.stream(world_seed, "nails", COUNT, day)
	var swap: bool = ZoneDepth.draw(turn, 1, 2) == 1
	var free: Array[Vector2] = _sites(world_seed, day, FIND_GAP_M, Vector2.ZERO)
	# Rows of 2 m along the swapped or plain axis; cut where the thinnest band is thickest.
	var rows: int = Forage.WIDTH
	var per_row: Array[int] = []
	per_row.resize(rows)
	per_row.fill(0)
	for at: Vector2 in free:
		per_row[roundi(_row(at, swap))] += 1
	var upto: Array[int] = [0]
	for row: int in rows:
		upto.append(upto[row] + per_row[row])
	var gap: int = int(ceilf(BAND_GAP_M / 2.0))
	var best: int = -1
	var cuts := Vector2i.ZERO
	for first: int in rows - 2 * gap:
		for second: int in range(first + gap, rows - gap):
			var thin: int = mini(upto[first + 1], mini(upto[second + 1] - upto[first + gap], upto[rows] - upto[second + gap]))
			if thin > best:
				best = thin
				cuts = Vector2i(first, second)
	_bands_key = [world_seed, day]
	_bands = _split(free, cuts, swap)
	_cuts = cuts
	_swap = swap
	_spares = []
	return _bands


# The spare sites of the same three bands. Worked out only when a whole band is built over.
static func _spares_for(world_seed: int, day: int) -> Array:
	_bands_for(world_seed, day)
	if _spares.is_empty():
		# The grid is 2 m wide, so these four steps look at every metre.
		var sites: Array[Vector2] = []
		for step: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
			sites.append_array(_sites(world_seed, day, SPARE_GAP_M, step))
		_spares = _split(sites, _cuts, _swap)
	return _spares


# Forage's grid of places, moved by `step`, that are free and at least `find_gap_m` from the day's finds.
static func _sites(world_seed: int, day: int, find_gap_m: float, step: Vector2) -> Array[Vector2]:
	var ground := FarmBorders.open_ground(world_seed)
	# Forage keeps only the days around the one last asked for. Put today's back after another day.
	Forage.current(world_seed)
	var kept: Array = [Forage._morning, Forage._sites.duplicate(), Forage._pearls]
	var layout := Forage.layout(world_seed, day)
	var finds: Array[Dictionary] = layout.finds + Forage.layout(world_seed, day, true).finds
	Forage._morning = kept[0]
	Forage._sites = kept[1]
	Forage._pearls = kept[2]
	var out: Array[Vector2] = []
	for index: int in Forage.WIDTH * Forage.WIDTH:
		var at := Forage._candidate(index, 0, false) + step
		var cell := Terrain.cell_at(at)
		if at.distance_to(POST) < 6.0 or at.distance_to(BOARD) < 6.0 or SITE.has_point(cell) or not Forage._free(at, ground, [], layout.homes):
			continue
		if Terrain.water_depth_m(at, true) > 0 or BiomeData.on_road(at):
			continue
		if not finds.any(func(find: Dictionary) -> bool: return at.distance_squared_to(find.at) < find_gap_m * find_gap_m):
			out.append(at)
	return out


# Which 2 m row a site stands in. A site 1 m off the grid is half way between two rows.
static func _row(at: Vector2, swap: bool) -> float:
	return ((at.x if swap else at.y) + 77.0) / 2.0


static func _split(sites: Array[Vector2], cuts: Vector2i, swap: bool) -> Array:
	var gap: int = int(ceilf(BAND_GAP_M / 2.0))
	var bands: Array = [[], [], []]
	for at: Vector2 in sites:
		var row: float = _row(at, swap)
		if row <= cuts.x:
			bands[0].append(at)
		elif row >= cuts.x + gap and row <= cuts.y:
			bands[1].append(at)
		elif row >= cuts.y + gap:
			bands[2].append(at)
	return bands


# Keep the day's slots in find order so rewinding the clock cannot pay for them twice.
static func problem(rows: Variant, total: Variant, players: Array) -> String:
	if not rows is Dictionary or rows.size() > GameState.MAX_KNOWN_GUESTS + 1 or not total is int or total < 0 or total > LIMIT:
		return "Invalid survey count."
	var remaining: int = total
	for who: Variant in rows:
		var row: Variant = rows[who]
		if not who is String or who not in players or not row is Dictionary or row.size() != 3 + int(row.has("sites")):
			return "Unknown surveyor."
		if not row.get("total") is int or not row.get("complete") is int or not row.get("days") is Dictionary or row.days.size() > HISTORY or row.total < 1 or row.total > LIMIT or row.complete < 0 or row.complete > row.total / COUNT:
			return "Invalid survey record."
		var sites: Variant = row.get("sites", {})
		if not sites is Dictionary or sites.size() > row.days.size():
			return "Invalid nail sites."
		for day: Variant in sites:
			if not day is int or not row.days.get(day) is String or not sites[day] is Dictionary or sites[day].size() > COUNT:
				return "Invalid nail day."
			for slot: Variant in sites[day]:
				var at: Variant = sites[day][slot]
				if not slot is int or slot < 0 or slot >= COUNT or str(slot) not in row.days[day] \
						or not at is Vector2 or not at.is_finite() or absf(at.x) > 78 or absf(at.y) > 78:
					return "Invalid nail site."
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
	# Only today's markers need their exact positions. Keep the dig history in days.
	var today: Dictionary = row.get("sites", {}).get(day, {})
	today[slot] = sites[slot]
	row.sites = {day: today}
	row.days[day] = ids + str(slot)
	row.total += 1
	row.complete += int(ids.length() + 1 == COUNT)
	farm.survey_rows[who] = row
	farm.survey_total += 1
	farm._award_xp("survey_nail", who)
	farm.nails_changed.emit()
	return ""
