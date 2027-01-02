class_name PingCase
extends RefCounted
## Three Rings (slice 455), part 3 of The Second Opinion. Nana Bea's supply pod answers the
## radio but can't say where it is. Captain Quill lends a ping set: a case of four small posts.
## A post put down anywhere calls the pod and times the answer, there and back, and that time
## is a distance: one ring on the map.
##
## The catch: the pod takes a moment to answer. Its plate gives that moment, and the plate is
## out of date, so every ring is too big by the same distance and three rings leave a gap
## between them. Calling again can't help, because it isn't scatter. One knob takes the pod's
## delay off every ring at once, and at one setting they all cross at one point. A fourth post
## then checks it: the map says what it should read before it is called.
##
## Rules only: PingWorld stands the things up, PingUI is the map. The numbers here are
## [PLACEHOLDER]; the lines are in the table. The state rides in `second_state` under KEY and
## the host's draw in `second_secret` under the same key, so an older save loads as it is.

const TABLE: StringName = &"three_rings"
const QUEST_ID: String = "three_rings"
const QUESTS: Array[String] = [QUEST_ID]
const KEY: String = "rings"

## The case of posts, open on the ground beside the ship's south-west corner.
const CASE_AT: Vector2 = SecondCase.LANDING + Vector2(-4.6, 6.4)
const REACH_M: float = 2.6
const LOOK_REACH_M: float = 4.0
const POD_REACH_M: float = 3.2
const POSTS: int = 4
const NEEDED: int = 3
## What `slot` is for a post that hasn't been put down yet.
const NEXT: int = -1

## Light in a microsecond, in meters. A call goes there and back, so a post is half of this
## away for every microsecond the answer takes.
const C_M_PER_US: float = 299.792458
## The set's clock: one reading (the mean of five calls) as one standard deviation. That is
## 1.5 m of ring, and 3 m at k = 2.
const READ_U_US: float = 0.01
const COVERAGE_K: float = 2.0
## What a reading's scatter is drawn with. A little better than stated, as a good set is.
const NOISE_US: float = 0.006
const NOISE_MAX_US: float = 0.012

## What the pod's plate says it takes to answer, and what it really takes on top.
const PLATE_US: float = 0.50
const EXTRA_MIN_US: float = 0.10
const EXTRA_MAX_US: float = 0.26
const KNOB_MAX_US: float = 0.90
const KNOB_STEP_US: float = 0.01
## How fast a call goes in the aerial's cable, against light in the open.
const CABLE_SPEED: float = 0.66

## A mark is good to its own give-or-take, but never held to less than NEAR_M, and past WIDE_M
## it is more ground than anybody can look over.
const NEAR_M: float = 6.0
const WIDE_M: float = 12.0
## Rings that pass this near one point meet there, as far as their thickness can tell.
const MEET_M: float = 3.5
## A mark further than this off one of the rings is not where they cross.
const OFF_RING_M: float = 6.0
## Posts whose narrow spread is under this part of their long one are as good as in a line.
const LINE_RATIO: float = 0.2
const POSTS_APART_M: float = 10.0

const POD_FROM_FARM_M: float = 45.0
const POD_FROM_SHIP_M: float = 40.0
const POD_EDGE_M: float = 88.0
## Nothing west of this: the river runs there, and the pod is on the farm's side of it.
const POD_WEST_M: float = -30.0
const POD_TRIES: int = 600
const WRONG_HOURS: float = 0.5
const SAND_KEPT: int = 5
const MISSES: Array[String] = ["plate", "off", "knob", "line", "wide", "else"]
const STAGES: Array[String] = ["", "lent", "rings", "marked", "found", "done"]


static func clean() -> Dictionary:
	return { "lent": false, "posts": [], "delay": PLATE_US, "mark": [], "told": 0.0, "sand": [], "miss": "", "tries": 0,
		"found": [], "done": false }


## This quest's part of `second_state`. A farm that has not got to it yet has none saved.
static func of(second: Dictionary) -> Dictionary:
	var held: Variant = second.get(KEY)
	return held if held is Dictionary else clean()


static func _mine(farm: Node) -> Dictionary:
	return (farm.second_state as Dictionary).get_or_add(KEY, clean())


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func stage(second: Dictionary) -> String:
	var state: Dictionary = of(second)
	if bool(state.done):
		return "done"
	if not (state.found as Array).is_empty():
		return "found"
	if not (state.mark as Array).is_empty():
		return "marked"
	if (state.posts as Array).size() >= NEEDED:
		return "rings"
	return "lent" if bool(state.lent) else ""


static func open(farm: Node) -> bool:
	return (farm.quest_state as Dictionary).has(QUEST_ID)


static func done(farm: Node) -> bool:
	return bool(of(farm.second_state).done)


## Whether the set is out and the pod still to be found.
static func looking(farm: Node) -> bool:
	return open(farm) and stage(farm.second_state) in ["lent", "rings", "marked"]


static func _at(row: Array) -> Vector2:
	return Vector2(float(row[0]), float(row[1])) if row.size() >= 2 else Vector2.INF


# --- What only the host knows ---------------------------------------------------

## Whether the pod can have come down on `cell`: bare ground nobody has built on or dug, with
## bare ground all round it.
static func _pod_fits(farm: Node, cell: Vector2i, clutter: Dictionary[Vector2i, bool] = {}) -> bool:
	for x: int in [-1, 0, 1]:
		for z: int in [-1, 0, 1]:
			if clutter.has(cell + Vector2i(x, z)) or Structures._cell_problem(cell + Vector2i(x, z), farm.structures, farm.stone_pieces, farm.dug, int(farm.world_seed), Structures.NO_ORIGIN) != "":
				return false
	return true


## Whether something hidden can be dealt to `cell`. It also keeps off every shop front's plot
## (TownFronts), standing or not, so the same seed gives the same place on any day.
static func _deal_fits(farm: Node, cell: Vector2i, clutter: Dictionary[Vector2i, bool] = {}) -> bool:
	for x: int in [-1, 0, 1]:
		for z: int in [-1, 0, 1]:
			if TownFronts.plot_at(cell + Vector2i(x, z)) >= 0:
				return false
	return _pod_fits(farm, cell, clutter)


## The roads, and the ground stones, bushes and other dressing stand on. The pod keeps off it. The near
## dressing is laid out first if nothing has asked for it yet, so that a draw never depends on what
## was built before it.
static func _clutter(world_seed: int) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = EnvScatter.reserved_cells(world_seed).duplicate()
	for prop: Dictionary in SurfaceScatter.props(world_seed) + BigScatter.props(world_seed):
		for cell: Vector2i in prop.cells:
			out[cell] = true
	MapFillNear.layout(world_seed)
	out.merge(MapFillNear.laid_out(world_seed))
	out.merge(BigScatter.lane_cells())
	out.merge(BigScatter.branch_cells())
	# The hill's rocks, with room to get past them.
	for rock: Vector2i in HillDressing.rocks():
		var half: Vector2 = HillDressing.rock_half_m(rock) + Vector2.ONE * BigScatter.ROVER_HALF_M
		var last: Vector2i = Terrain.cell_at(Vector2(rock) + half)
		var first: Vector2i = Terrain.cell_at(Vector2(rock) - half)
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				out[Vector2i(x, z)] = true
	return out


## The cells a found pod stands on, for whatever is drawn there.
static func pod_cells(state: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not (state.found as Array).is_empty():
		var cell: Vector2i = Terrain.cell_at(_at(state.found))
		for x: int in [-1, 0, 1]:
			for z: int in [-1, 0, 1]:
				out.append(cell + Vector2i(x, z))
	return out


static func _centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M


## Whether `at` is far enough from everything people already look at, and on the farm's side
## of the river.
static func _pod_place(at: Vector2) -> bool:
	return absf(at.x) <= POD_EDGE_M and absf(at.y) <= POD_EDGE_M and at.length() >= POD_FROM_FARM_M \
		and at.distance_to(SecondCase.LANDING) >= POD_FROM_SHIP_M and at.distance_to(SecondCase.DATUM) >= POD_FROM_SHIP_M \
		and at.x > POD_WEST_M


static func draw_place(farm: Node, seed_value: int) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:pod" % seed_value)
	var clutter: Dictionary[Vector2i, bool] = _clutter(int(farm.world_seed))
	for _try: int in POD_TRIES:
		var cell: Vector2i = Terrain.cell_at(Vector2(rng.randf_range(-POD_EDGE_M, POD_EDGE_M), rng.randf_range(-POD_EDGE_M, POD_EDGE_M)))
		if _pod_place(_centre(cell)) and _deal_fits(farm, cell, clutter):
			return _centre(cell)
	# A farm built over almost everywhere: the first bare patch there is, or beside the ship's field.
	@warning_ignore("integer_division")
	var edge: int = int(POD_EDGE_M) / Terrain.CELL_M
	for z: int in range(edge, -edge, -1):
		for x: int in range(edge, -edge, -1):
			if _pod_place(_centre(Vector2i(x, z))) and _deal_fits(farm, Vector2i(x, z)):
				return _centre(Vector2i(x, z))
	return _centre(Terrain.cell_at(Vector2(POD_FROM_FARM_M + 10.0, POD_FROM_FARM_M)))


## { pod: [x, z], delay, salt }: where it is, how long it really takes to answer, and what the
## readings' scatter is worked from.
static func draw_secret(farm: Node, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:rings" % seed_value)
	var pod: Vector2 = draw_place(farm, seed_value)
	return { "pod": [pod.x, pod.y], "delay": snappedf(PLATE_US + rng.randf_range(EXTRA_MIN_US, EXTRA_MAX_US), 0.001),
		"salt": rng.randi_range(1, 1 << 30) }


## The host draws it when the set is lent. A guest never has one.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	var all: Dictionary = SecondCase.ensure_secret(farm)
	if not all.get(KEY) is Dictionary:
		var secret: Dictionary = draw_secret(farm, ClaimCase.host_salted(farm.world_seed))
		var state: Dictionary = of(farm.second_state)
		# Found already, and the secret lost since: the pod stays where everybody saw it.
		if not (state.found as Array).is_empty():
			secret.pod = (state.found as Array).duplicate()
			secret.delay = clampf(float(state.delay), PLATE_US + EXTRA_MIN_US, PLATE_US + EXTRA_MAX_US)
		all[KEY] = secret
	return all[KEY]


## Host only: a damaged save can hold posts and no secret. The pod drawn next is somewhere else,
## so the old times would point at nothing: the posts come up again, and the set stays lent.
## Whether it did anything.
static func mend(farm: Node) -> bool:
	if FarmCommands.guest or (farm.second_secret as Dictionary).get(KEY) is Dictionary:
		return false
	var state: Dictionary = of(farm.second_state)
	if (state.posts as Array).is_empty() or not (state.found as Array).is_empty():
		return false
	farm.second_state[KEY] = clean()
	farm.second_state[KEY].lent = true
	var entry: Variant = (farm.quest_state as Dictionary).get(QUEST_ID)
	if entry is Dictionary:
		for step: String in ["posts", "mark"]:
			(entry.steps_done as Array).erase(step)
	farm.post_phone(line("pim_again"))
	farm.second_changed.emit()
	return true


## Host only: what a post at `at` reads, in microseconds. The same spot always reads the same,
## so calling again and again tells nobody anything new.
static func reading(secret: Dictionary, at: Vector2) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d:%d" % [int(secret.salt), roundi(at.x * 10.0), roundi(at.y * 10.0)])
	var scatter: float = clampf(rng.randfn(0.0, NOISE_US), -NOISE_MAX_US, NOISE_MAX_US)
	return snappedf(time_us(at.distance_to(_at(secret.pod)), float(secret.delay)) + scatter, READ_U_US)


# --- The arithmetic -------------------------------------------------------------

## How long a call to something `away_m` off takes, there and back, with the answerer's delay.
static func time_us(away_m: float, delay_us: float) -> float:
	return 2.0 * away_m / C_M_PER_US + delay_us


## How big a ring a reading makes once `delay_us` is taken off it.
static func ring_m(reading_us: float, delay_us: float) -> float:
	return maxf(0.0, C_M_PER_US * (reading_us - delay_us) / 2.0)


## One ring's give-or-take, k = 2.
static func ring_u_m() -> float:
	return COVERAGE_K * C_M_PER_US * READ_U_US / 2.0


## How far `at` is off the ring it is furthest from.
static func off_m(posts: Array, delay_us: float, at: Vector2) -> float:
	var worst: float = 0.0
	for row: Array in posts:
		worst = maxf(worst, absf(at.distance_to(_at(row)) - ring_m(float(row[2]), delay_us)))
	return worst


## The point that comes nearest to being on every ring, and how far it still is off the one
## it is furthest from: { at, off }. A coarse look over the whole map, then steps downhill.
static func crossing(posts: Array, delay_us: float) -> Dictionary:
	var spots: PackedVector2Array = []
	var rings: PackedFloat64Array = []
	for row: Array in posts:
		spots.append(_at(row))
		rings.append(ring_m(float(row[2]), delay_us))
	var count: int = spots.size()
	var best: Vector2 = Vector2.ZERO
	var least: float = INF
	for z: int in range(-112, 113, 16):
		for x: int in range(-112, 113, 16):
			var at := Vector2(x, z)
			var sum: float = 0.0
			for i: int in count:
				var off: float = at.distance_to(spots[i]) - rings[i]
				sum += off * off
			if sum < least:
				least = sum
				best = at
	# Least squares, held back whenever a step would make it worse.
	var hold: float = 0.1
	for _turn: int in 40:
		var xx: float = hold
		var yy: float = hold
		var xy: float = 0.0
		var gx: float = 0.0
		var gy: float = 0.0
		for i: int in count:
			var way: Vector2 = spots[i].direction_to(best)
			var off: float = best.distance_to(spots[i]) - rings[i]
			xx += way.x * way.x
			yy += way.y * way.y
			xy += way.x * way.y
			gx += way.x * off
			gy += way.y * off
		var size: float = xx * yy - xy * xy
		var to: Vector2 = best - Vector2(yy * gx - xy * gy, xx * gy - xy * gx) / size
		var sum: float = 0.0
		for i: int in count:
			var off: float = to.distance_to(spots[i]) - rings[i]
			sum += off * off
		if sum < least:
			var gained: float = least - sum
			best = to
			least = sum
			hold *= 0.3
			if gained < 1.0e-9:
				break
		else:
			hold *= 4.0
			if hold > 1.0e5:
				break
	return { "at": best, "off": off_m(posts, delay_us, best) }


## Whether the rings miss by less at this delay than one click either way: the smallest miss.
## Three posts are three unknowns (two of place and the delay), so rings nearly meet over
## several clicks, and only the smallest miss says which click is right.
static func _smallest(posts: Array, delay_us: float, off: float) -> bool:
	for turn: float in [-KNOB_STEP_US, KNOB_STEP_US]:
		var other: float = snappedf(delay_us + turn, KNOB_STEP_US)
		if other >= PLATE_US - 0.0001 and other <= KNOB_MAX_US + 0.0001 and float(crossing(posts, other).off) < off:
			return false
	return true


## Whether some other place, further than `far` from `at`, fits the posts as well with a delay
## of its own. Three equations can have two answers.
static func _second_place(posts: Array, at: Vector2, far: float) -> bool:
	var spots: PackedVector2Array = []
	var times: PackedFloat64Array = []
	for row: Array in posts:
		spots.append(_at(row))
		times.append(float(row[2]))
	var count: int = spots.size()
	const STEP: int = 4
	@warning_ignore("integer_division")
	var side: int = 2 * Terrain.HALF_M / STEP + 1
	var misses: PackedFloat64Array = []
	misses.resize(side * side)
	var away: PackedFloat64Array = []
	away.resize(count)
	for z: int in side:
		for x: int in side:
			var spot := Vector2(x * STEP - Terrain.HALF_M, z * STEP - Terrain.HALF_M)
			# The delay that suits this spot best is the mean of what each ring has left over.
			var delay: float = 0.0
			for i: int in count:
				away[i] = spot.distance_to(spots[i])
				delay += (times[i] - 2.0 * away[i] / C_M_PER_US) / count
			delay = clampf(delay, PLATE_US, KNOB_MAX_US)
			var sum: float = 0.0
			for i: int in count:
				var off: float = away[i] - maxf(0.0, C_M_PER_US * (times[i] - delay) / 2.0)
				sum += off * off
			misses[z * side + x] = sum / count
	for z: int in side:
		for x: int in side:
			var here: float = misses[z * side + x]
			if here >= MEET_M * MEET_M or at.distance_to(Vector2(x * STEP - Terrain.HALF_M, z * STEP - Terrain.HALF_M)) <= far:
				continue
			var lowest: bool = true
			for dz: int in range(maxi(z - 1, 0), mini(z + 2, side)):
				for dx: int in range(maxi(x - 1, 0), mini(x + 2, side)):
					lowest = lowest and misses[dz * side + dx] >= here
			if lowest:
				return true
	return false


## What the posts can tell at this delay: { off, give, says }. `off` is the miss the panel
## shows. `says` is "gap" (turn the knob on), "slant" (the posts can't tell), "second" (another
## place fits as well) or "meet": the one click with the smallest miss, and one place for it.
static func fit(posts: Array, delay_us: float) -> Dictionary:
	if posts.size() < NEEDED:
		return { "off": INF, "give": INF, "says": "gap" }
	var best: Dictionary = crossing(posts, delay_us)
	var off: float = best.off
	var give: float = give_m(posts, best.at)
	var says: String = "meet"
	if off > MEET_M:
		says = "gap"
	elif give > WIDE_M:
		says = "slant"
	elif not _smallest(posts, delay_us, off):
		says = "gap"
	elif _second_place(posts, best.at, WIDE_M):
		says = "second"
	return { "off": off, "give": give, "says": says }


## Whether the rings meet at one point at this delay, and at no other.
static func meet(posts: Array, delay_us: float) -> bool:
	return fit(posts, delay_us).says == "meet"


## How well the posts pin down a spot, with the pod's delay worked out from the same rings, so
## what is left of the delay's own error is in it: the give-or-take in meters at k = 2, or INF
## when they can't tell. It holds at the smallest miss.
static func give_m(posts: Array, at: Vector2) -> float:
	if posts.size() < NEEDED:
		return INF
	# Each ring says how far; the ways to the posts say which errors look alike.
	var x := Vector3.ZERO
	var y := Vector3.ZERO
	var z := Vector3.ZERO
	for row: Array in posts:
		var way: Vector2 = _at(row).direction_to(at)
		var a := Vector3(way.x, way.y, 1.0)
		x += a * a.x
		y += a * a.y
		z += a * a.z
	var normal := Basis(x, y, z)
	if absf(normal.determinant()) < 1.0e-5:
		return INF
	var back: Basis = normal.inverse()
	return ring_u_m() * sqrt(maxf(0.0, back.x.x + back.y.y))


## The line the posts stand along, { from, way }, when they are as good as in one: every ring
## then says the same thing on both sides of it. {} when they are spread well enough.
static func in_line(posts: Array) -> Dictionary:
	if posts.size() < 2:
		return {}
	var mean := Vector2.ZERO
	for row: Array in posts:
		mean += _at(row) / posts.size()
	var xx: float = 0.0
	var yy: float = 0.0
	var xy: float = 0.0
	for row: Array in posts:
		var d: Vector2 = _at(row) - mean
		xx += d.x * d.x
		yy += d.y * d.y
		xy += d.x * d.y
	var half: float = (xx + yy) / 2.0
	var gap: float = sqrt(pow((xx - yy) / 2.0, 2.0) + xy * xy)
	if sqrt(maxf(0.0, half - gap)) >= LINE_RATIO * sqrt(half + gap):
		return {}
	return { "from": mean, "way": Vector2.from_angle(0.5 * atan2(2.0 * xy, xx - yy)) }


## The same spot on the other side of the posts' line.
static func mirror(posts: Array, at: Vector2) -> Vector2:
	var along: Dictionary = in_line(posts)
	if along.is_empty():
		return Vector2.INF
	var from: Vector2 = along.from
	var way: Vector2 = along.way
	return from + 2.0 * way * (at - from).dot(way) - (at - from)


## How far apart the two posts furthest from each other are.
static func spread_m(posts: Array) -> float:
	var out: float = 0.0
	for a: Array in posts:
		for b: Array in posts:
			out = maxf(out, _at(a).distance_to(_at(b)))
	return out


## How much cable the extra delay is worth: a call goes through it twice.
static func cable_m(delay_us: float) -> float:
	return maxf(0.0, delay_us - PLATE_US) * CABLE_SPEED * C_M_PER_US / 2.0


# --- What everybody may see -----------------------------------------------------

static func _n(value: float, decimals: int = 0) -> String:
	return SP811.number(snappedf(absf(value), pow(10.0, -decimals)), decimals)


static func post_line(state: Dictionary, index: int) -> String:
	var row: Array = state.posts[index]
	return line("post") % [SP811.integer(index + 1), _n(float(row[2]), 2), _n(ring_m(float(row[2]), float(state.delay)))]


## Whether the three rings meet, in words, for anybody who can't tell from the map. From three
## posts on it always says how far they miss.
static func rings_line(state: Dictionary, told: Dictionary = {}) -> String:
	var posts: Array = state.posts
	match posts.size():
		0:
			return line("rings_none")
		1:
			return line("rings_one")
		2:
			return line("rings_two")
	if spread_m(posts) < POSTS_APART_M:
		return line("rings_close")
	var now: Dictionary = told if not told.is_empty() else fit(posts, float(state.delay))
	var said: String = line("rings_miss") % _n(float(now.off), 1) + " "
	match str(now.says):
		"meet":
			return said + line("rings_meet")
		"slant":
			return said + line("rings_slant")
		"second":
			return said + line("rings_second") + " " + _settle(posts)
	return said + line("rings_plate" if is_equal_approx(float(state.delay), PLATE_US) else "rings_gap")


## What settles it: the fourth post, or moving one when they are all out.
static func _settle(posts: Array) -> String:
	return line("settle_fourth" if posts.size() < POSTS else "settle_move")


static func line_line(state: Dictionary) -> String:
	return line("in_line") if (state.posts as Array).size() >= NEEDED and not in_line(state.posts).is_empty() else ""


## What the mark is worth, stated only where the knob makes it true.
static func mark_line(state: Dictionary, told: Dictionary = {}) -> String:
	var posts: Array = state.posts
	if posts.size() < NEEDED:
		return ""
	if (state.mark as Array).is_empty():
		return line("mark_none")
	var now: Dictionary = told if not told.is_empty() else fit(posts, float(state.delay))
	var give: float = give_m(posts, _at(state.mark))
	if give > WIDE_M:
		return line("mark_wide") + " " + _settle(posts)
	if now.says == "second":
		return line("mark_second") + " " + _settle(posts)
	if now.says != "meet":
		return line("mark_knob")
	# Rounded up, so the panel never states less than it has.
	var said: String = line("mark_give") % _n(ceilf(maxf(give, 1.0)))
	return said + " " + line("mark_fourth") if posts.size() < POSTS else said


## The fourth post: what the map said it would read, and what it read. "" before it.
static func check_line(state: Dictionary) -> String:
	if float(state.told) <= 0.0 or (state.posts as Array).size() < POSTS:
		return ""
	var read: float = float(state.posts[POSTS - 1][2])
	var said: Array = [_n(float(state.told), 2), _n(read, 2)]
	# Two readings and a mark all have some give in them.
	if absf(read - float(state.told)) <= 0.0401:
		return line("check_good") % said
	return line("check_bad") % (said + [_n(absf(read - float(state.told)) * C_M_PER_US / 2.0)])


static func miss_line(miss: String) -> String:
	return line("miss_" + miss) if miss in MISSES else ""


## Why there was only sand at `at`, from what everybody can see on the map. It never says where
## the pod is.
static func why_missed(state: Dictionary, at: Vector2) -> String:
	if is_equal_approx(float(state.delay), PLATE_US):
		return "plate"
	if off_m(state.posts, float(state.delay), at) > OFF_RING_M:
		return "off"
	if not _smallest(state.posts, float(state.delay), float(crossing(state.posts, float(state.delay)).off)):
		return "knob"
	if not in_line(state.posts).is_empty():
		return "line"
	return "wide" if give_m(state.posts, at) > WIDE_M else "else"


static func note_line(state: Dictionary) -> String:
	return line("note_read")


## Pim's numbers are the pod's real delay, from the host: a pod can be found with the knob off it.
static func said_after(delay_us: float) -> Array[String]:
	return [line("after_pim"), line("after_ondine"),
		line("after_cable") % [_n(delay_us - PLATE_US, 2), _n(cable_m(delay_us))], line("after_ballast")]


## Everything the map's screen draws. It reads only what every player has.
static func view(farm: Node) -> Dictionary:
	var state: Dictionary = of(farm.second_state)
	var lines: Array[String] = []
	for i: int in (state.posts as Array).size():
		lines.append(post_line(state, i))
	var told: Dictionary = fit(state.posts, float(state.delay))
	return { "stage": stage(farm.second_state), "posts": (state.posts as Array).duplicate(true), "post_lines": lines, "delay": float(state.delay),
		"delay_text": line("ui_delay") % _n(float(state.delay), 2), "rings": rings_line(state, told), "meets": told.says == "meet", "line": line_line(state),
		"mark": (state.mark as Array).duplicate(), "mark_line": mark_line(state, told), "check": check_line(state),
		"miss": miss_line(str(state.miss)), "sand": (state.sand as Array).duplicate(true), "found": (state.found as Array).duplicate() }


## What E does at `at`, on foot: { ping, at, verb }, or {}. `ping` is "borrow" (the case by the
## ship), "look" (the spot marked on the map) or "note" (the pod). The host checks the reaches.
static func use_at(second: Dictionary, at: Vector2) -> Dictionary:
	var state: Dictionary = of(second)
	if not at.is_finite():
		return {}
	match stage(second):
		"":
			if at.distance_to(CASE_AT) <= REACH_M:
				return { "ping": "borrow", "at": CASE_AT, "verb": line("verb_borrow") }
		"marked":
			if at.distance_to(_at(state.mark)) <= LOOK_REACH_M:
				return { "ping": "look", "at": _at(state.mark), "verb": line("verb_look") }
		"found", "done":
			if at.distance_to(_at(state.found)) <= POD_REACH_M:
				return { "ping": "note", "at": _at(state.found), "verb": line("verb_again" if bool(state.done) else "verb_note") }
	return {}


## Where to walk next, for the hint line: { name, at }, or {}. Where the posts go is up to the player.
static func next_spot(second: Dictionary) -> Dictionary:
	var state: Dictionary = of(second)
	match stage(second):
		"":
			return { "name": line("name_case"), "at": CASE_AT }
		"marked":
			return { "name": line("name_mark"), "at": _at(state.mark) }
		"found":
			return { "name": line("name_pod"), "at": _at(state.found) }
	return {}


# --- What a player does ---------------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	mend(farm)
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	if not open(farm):
		return line("not_asked")
	if not ClaimCase.foot_of(farm, who).is_finite():
		return line("on_foot")
	return ""


## The same, for what is done with the set while the pod is still to be found.
static func _set_problem(farm: Node, who: String) -> String:
	var why: String = _guard(farm, who)
	if why == "" and not bool(of(farm.second_state).lent):
		why = line("borrow_first")
	if why == "" and not looking(farm):
		why = line("found_already")
	return why


static func _changed(farm: Node) -> void:
	farm.second_changed.emit()
	if not FarmCommands.guest and QuestEngine.update(farm, farm.players_present(), true, {}, QUESTS):
		farm.quests_changed.emit()


## Takes the ping set out of its case beside the ship.
static func borrow(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and bool(of(farm.second_state).lent):
		why = line("lent_already")
	if why == "" and ClaimCase.foot_of(farm, who).distance_to(CASE_AT) > REACH_M:
		why = line("too_far")
	if why != "":
		return _reply(false, why)
	ensure_secret(farm)
	_mine(farm).lent = true
	for key: String in ["ondine_lend", "pim_plate"]:
		farm.post_phone(line(key))
	_changed(farm)
	return _reply(true, line("lent"))


## Puts a post down where the player stands and calls the pod. `slot` NEXT is a new post, and
## 0 to 3 moves the one that is already out. It costs nothing.
static func post(farm: Node, slot: int, who: String) -> Dictionary:
	var why: String = _set_problem(farm, who)
	var count: int = (of(farm.second_state).posts as Array).size()
	if why == "" and slot == NEXT and count >= POSTS:
		why = line("all_out")
	if why == "" and slot != NEXT and (slot < 0 or slot >= count):
		why = line("no_such_post")
	if why != "":
		return _reply(false, why)
	var at: Vector2 = ClaimCase.foot_of(farm, who).snappedf(0.1)
	var secret: Dictionary = ensure_secret(farm)
	var state: Dictionary = _mine(farm)
	var index: int = count if slot == NEXT else slot
	# The check: what the map says this post should read, written down before it is called.
	state.told = snappedf(time_us(at.distance_to(_at(state.mark)), float(state.delay)), READ_U_US) \
		if index == POSTS - 1 and not (state.mark as Array).is_empty() else 0.0
	var row: Array = [at.x, at.y, reading(secret, at)]
	if slot == NEXT:
		(state.posts as Array).append(row)
	else:
		state.posts[slot] = row
	state.miss = ""
	if slot == NEXT and count == 0:
		farm.post_phone(line("pod_here"))
	elif slot == NEXT and count == NEEDED - 1:
		farm.post_phone(line("ballast_gap"))
	_changed(farm)
	return _reply(true, post_line(state, index))


## Turns the one knob: how long the pod is thought to take to answer.
static func knob(farm: Node, delay_us: float, who: String) -> Dictionary:
	var why: String = _set_problem(farm, who)
	if why == "" and (not is_finite(delay_us) or delay_us < PLATE_US - 0.0001 or delay_us > KNOB_MAX_US + 0.0001):
		why = line("knob_end")
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	state.delay = snappedf(delay_us, KNOB_STEP_US)
	state.told = 0.0
	state.miss = ""
	_changed(farm)
	return _reply(true, line("ui_delay") % _n(float(state.delay), 2))


## Marks where the rings cross.
static func mark(farm: Node, x: float, z: float, who: String) -> Dictionary:
	var why: String = _set_problem(farm, who)
	if why == "" and (of(farm.second_state).posts as Array).size() < NEEDED:
		why = line("need_three")
	if why == "" and (not is_finite(x) or not is_finite(z) or absf(x) > Terrain.HALF_M or absf(z) > Terrain.HALF_M):
		why = line("off_map")
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	state.mark = [snappedf(x, 0.1), snappedf(z, 0.1)]
	state.told = 0.0
	state.miss = ""
	_changed(farm)
	return _reply(true, line("marked"))


## Looks round the marked spot. Sand costs half an hour, and the map says what to try next.
static func look(farm: Node, who: String) -> Dictionary:
	var why: String = _set_problem(farm, who)
	var state: Dictionary = of(farm.second_state)
	if why == "" and (state.mark as Array).is_empty():
		why = line("mark_first")
	if why == "" and ClaimCase.foot_of(farm, who).distance_to(_at(state.mark)) > LOOK_REACH_M:
		why = line("too_far_mark")
	# Asked of a right mark too: a refusal must not say which it is.
	if why == "" and GameClock.waits_within(WRONG_HOURS / GameClock.HOURS_PER_DAY):
		why = GameState.NO_TIME_TONIGHT
	if why != "":
		return _reply(false, why)
	var secret: Dictionary = ensure_secret(farm)
	var at: Vector2 = _at(state.mark)
	state.tries = int(state.tries) + 1
	if at.distance_to(_at(secret.pod)) > clampf(give_m(state.posts, at), NEAR_M, WIDE_M):
		state.miss = why_missed(state, at)
		state.mark = []
		state.told = 0.0
		(state.sand as Array).append([at.x, at.y])
		while (state.sand as Array).size() > SAND_KEPT:
			(state.sand as Array).pop_front()
		GameClock.advance(WRONG_HOURS / GameClock.HOURS_PER_DAY)
		_changed(farm)
		return _reply(true, line("sand") + " " + miss_line(str(state.miss)))
	state.miss = ""
	var pod: Vector2 = _clear_place(farm, _at(secret.pod))
	state.found = [pod.x, pod.y]
	farm.post_phone(line("pim_found"))
	_changed(farm)
	return _reply(true, line("found"))


## Where the pod stands once it is found: its own place, or the nearest bare one when somebody
## has built or dug there since.
static func _clear_place(farm: Node, pod: Vector2) -> Vector2:
	var cell: Vector2i = Terrain.cell_at(pod)
	var best: Vector2 = pod
	var nearest: float = INF
	for x: int in range(-4, 5):
		for z: int in range(-4, 5):
			var at: Vector2 = _centre(cell + Vector2i(x, z))
			if at.distance_to(pod) < nearest and _pod_fits(farm, cell + Vector2i(x, z)):
				nearest = at.distance_to(pod)
				best = at
	return best


## Reads the note on the pod's door. That is the end of it.
static func note(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	var state: Dictionary = of(farm.second_state)
	if why == "" and (state.found as Array).is_empty():
		why = line("not_found")
	if why == "" and ClaimCase.foot_of(farm, who).distance_to(_at(state.found)) > POD_REACH_M:
		why = line("too_far_pod")
	if why != "":
		return _reply(false, why)
	if bool(state.done):
		return _reply(true, note_line(state))
	state.done = true
	for said: String in said_after(float(ensure_secret(farm).delay)):
		farm.post_phone(said)
	_changed(farm)
	return _reply(true, note_line(state))


# --- Saves ----------------------------------------------------------------------

const BAD: String = "'second_state' has bad rings."
const ORDER: String = "'second_state' has rings out of order."


static func _spot_ok(raw: Variant, size: int = 2) -> bool:
	if not raw is Array or (raw as Array).size() != size:
		return false
	for value: Variant in raw:
		if not ClaimCase._num(value) or not is_finite(float(value)):
			return false
	return absf(float(raw[0])) <= Terrain.HALF_M and absf(float(raw[1])) <= Terrain.HALF_M


## "" or why a saved `second_state.rings` can't be: wrong keys, or steps out of order.
static func problem(raw: Variant) -> String:
	var blank: Dictionary = clean()
	if not raw is Dictionary or (raw as Dictionary).size() != blank.size():
		return BAD
	for key: String in blank:
		var value: Variant = (raw as Dictionary).get(key)
		if key in ["tries", "delay", "told"]:
			if not ClaimCase._num(value) or not is_finite(float(value)) or float(value) < 0.0:
				return BAD
		elif typeof(value) != typeof(blank[key]):
			return BAD
	var state: Dictionary = raw
	var most: float = time_us(Terrain.HALF_M * 2.0 * sqrt(2.0), KNOB_MAX_US) + NOISE_MAX_US
	if float(state.tries) != floorf(float(state.tries)) or float(state.delay) < PLATE_US - 0.0001 or float(state.delay) > KNOB_MAX_US + 0.0001 \
			or float(state.told) > most:
		return BAD
	if (state.posts as Array).size() > POSTS or (state.sand as Array).size() > SAND_KEPT:
		return BAD
	for row: Variant in state.posts:
		if not _spot_ok(row, 3) or float(row[2]) < PLATE_US or float(row[2]) > most:
			return BAD
	for row: Variant in state.sand:
		if not _spot_ok(row):
			return BAD
	for key: String in ["mark", "found"]:
		if not (state[key] as Array).is_empty() and not _spot_ok(state[key]):
			return BAD
	if str(state.miss) not in [""] + MISSES:
		return BAD
	var ready: bool = (state.posts as Array).size() >= NEEDED
	var marked: bool = not (state.mark as Array).is_empty()
	var found: bool = not (state.found as Array).is_empty()
	if not bool(state.lent) and (not (state.posts as Array).is_empty() or int(state.tries) > 0 or not is_equal_approx(float(state.delay), PLATE_US)):
		return ORDER
	if not ready and (marked or int(state.tries) > 0) or found and not marked or bool(state.done) and not found:
		return ORDER
	if float(state.told) > 0.0 and ((state.posts as Array).size() < POSTS or not marked):
		return ORDER
	# Every look but the one that found it left sand, and a hint until something was changed.
	if int(state.tries) < (state.sand as Array).size() + (1 if found else 0) or str(state.miss) != "" and ((state.sand as Array).is_empty() or marked):
		return ORDER
	return ""


static func secret_problem(raw: Variant) -> String:
	var bad: String = "'second_secret' has a bad supply pod."
	if not raw is Dictionary or (raw as Dictionary).size() != 3:
		return bad
	var secret: Dictionary = raw
	if not _spot_ok(secret.get("pod")) or not ClaimCase._num(secret.get("delay")) or not ClaimCase._num(secret.get("salt")):
		return bad
	var extra: float = float(secret.delay) - PLATE_US
	if not (extra >= EXTRA_MIN_US - 0.001 and extra <= EXTRA_MAX_US + 0.001):
		return bad
	return "" if float(secret.salt) >= 1.0 and float(secret.salt) <= float(1 << 30) else bad
