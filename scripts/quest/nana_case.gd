class_name NanaCase
extends RefCounted
## Nana at Large, part 5 of The Second Opinion (slice 460). Nana Bea answers the radio at
## last. She is fine, she thinks everybody else is lost, and she is out in her rover. The
## ship's dish knows which way she is; how far is a ping, and every ping scatters.
##
## One choice, made once, and neither way is wrong or pays more:
##   "park"  She stops for one row of knitting. Each stitch is one more ping, and the average
##           of n pings scatters 1/sqrt(n) as much. Listen long enough, and stop before the
##           row ends: after that she drives on and every ping is of somewhere else.
##   "chase" She keeps driving. A quick fix is two pings, and by the time it is plotted she
##           has moved on. Three times over, the player says how far ahead of the fix to aim
##           (her speed times the time gone) and how wide a circle that deserves (the fix's
##           own scatter and the speed's give or take, grown by the time gone).
## Both roads end at the mouth of a cave that hums.
##
## Where she really is, how fast she really goes, how long her rows are and what the pings'
## scatter is worked from are host-only (`second_secret.nana`). Its steps live in
## `second_state.nana`, which every player has: a guest sees only pings already heard and
## places already found. Every number here is [PLACEHOLDER].

const TABLE: StringName = &"nana_at_large"
const QUEST_ID: String = "nana_at_large"
const QUESTS: Array[String] = [QUEST_ID]
const KEY: String = "nana"
const BEFORE: String = LiarCase.QUEST_ID

## The ship's radio and its dish, beside the ship on the ground the ship keeps.
const RADIO_AT: Vector2 = SecondCase.LANDING + Vector2(5.8, -1.0)
const REACH_M: float = SecondCase.REACH_M
## How near the next place shows in the hint line. [PLACEHOLDER]
const HINT_M: float = 160.0
## How near to stand to one of her places, or to the cave's mouth.
const SPOT_REACH_M: float = 3.2

const ROADS: Array[String] = ["park", "chase"]
## What Ballast owned up to in part 4: 11 m/s, give or take 3, at k = 2.
const SPEED_MPS: float = LiarCase.SMIDGE_MPS
const SPEED_GIVE_MPS: float = LiarCase.SMIDGE_GIVE_MPS
const COVERAGE_K: float = 2.0
## One ping's scatter (one standard deviation), and the most a ping is ever off, in those.
const PING_SD_M: float = 6.0
const NOISE_MAX: float = 2.6
const READ_STEP_M: float = 0.1
## The farthest a ping can say, for saves.
const READ_MAX_M: float = 400.0

# Parked: one ping a stitch, heard three stitches at a time.
const STITCH_PINGS: int = 3
const ROW_MIN: int = 30
const ROW_MAX: int = 36
## The search party wants her to this, at k = 2, before it sets off.
const PARK_GIVE_M: float = 2.5

# Chasing: a quick fix, then where she has got to since.
const QUICK_PINGS: int = 2
const FIXES: int = 3
## A hop this long or longer takes Pim a second more to plot.
const LONG_HOP_M: float = 78.0
const GONE_SHORT_S: int = 3
const GONE_LONG_S: int = 4
## The aim dial: so many meters ahead, in clicks of one second of her driving.
const AHEAD_STEP_M: int = 11
const AHEAD_MAX_M: int = 66
## The circle dial.
const GIVE_MIN_M: int = 4
const GIVE_MAX_M: int = 24
## A circle this near the honest one is taken.
const GIVE_WINDOW_M: float = 1.0

# Where she has been.
const PLACES: int = 4  ## Three odd places and the cave's mouth.
const CAVE: int = 3
const HOP_MIN_M: float = 62.0
const HOP_MAX_M: float = 96.0
## No place of hers is nearer the ship than this.
const FROM_SHIP_M: float = 45.0
const APART_M: float = 18.0
const PLACE_TRIES: int = 900
const WRONG_HOURS: float = 0.25
const MISSES: Array[String] = ["short", "gone", "ahead_short", "ahead_long", "give_small", "give_big"]
const STAGES: Array[String] = ["", "talk", "park", "chase", "cave", "done"]
const STEPS: Array[String] = ["call", "choose", "listen", "aim", "look", "cave", "done"]
const ODD: Array[String] = ["track", "wool", "tea"]
const AFTER_LINES: int = 3
## Lines that say how many of the three circles really held her.
const COUNTED: Array[String] = ["chase_ondine", "after_chase_2"]


static func clean() -> Dictionary:
	return { "called": false, "road": "", "row": 0, "reads": [], "left": 0, "gone": 0, "fixes": 0, "spots": [], "seen": 0, "held": 0,
		"done": false, "miss": "", "tries": 0 }


## This quest's part of `second_state`. A farm that has not got to it yet has none saved.
static func of(second: Dictionary) -> Dictionary:
	var held: Variant = second.get(KEY)
	return held if held is Dictionary else clean()


static func _mine(farm: Node) -> Dictionary:
	return (farm.second_state as Dictionary).get_or_add(KEY, clean())


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func open(farm: Node) -> bool:
	return (farm.quest_state as Dictionary).has(QUEST_ID)


static func done(farm: Node) -> bool:
	return bool(of(farm.second_state).done)


## How many places a road shows before the cave: where she parked, or the three she left.
static func stops(road: String) -> int:
	return 1 if road == "park" else FIXES


static func cave_shown(state: Dictionary) -> bool:
	return str(state.road) != "" and (state.spots as Array).size() > stops(str(state.road))


## For the quest's steps: it only ever moves on.
static func stage(second: Dictionary) -> String:
	var state: Dictionary = of(second)
	if bool(state.done):
		return "done"
	if cave_shown(state):
		return "cave"
	if str(state.road) != "":
		return str(state.road)
	return "talk" if bool(state.called) else ""


## The one thing to do next: one of STEPS.
static func step(state: Dictionary) -> String:
	if bool(state.done):
		return "done"
	if not bool(state.called):
		return "call"
	if str(state.road) == "":
		return "choose"
	if cave_shown(state):
		return "cave"
	if int(state.seen) < int(state.fixes):
		return "look"
	if str(state.road) == "park":
		return "listen"
	return "listen" if (state.reads as Array).is_empty() else "aim"


static func _at(row: Variant) -> Vector2:
	return Vector2(float(row[0]), float(row[1])) if row is Array and (row as Array).size() >= 2 else Vector2.INF


static func spot(state: Dictionary, index: int) -> Vector2:
	var spots: Array = state.spots
	return _at(spots[index]) if index >= 0 and index < spots.size() else Vector2.INF


## Where the cave's mouth is, once anybody knows.
static func cave_at(state: Dictionary) -> Vector2:
	return spot(state, (state.spots as Array).size() - 1) if cave_shown(state) else Vector2.INF


## The ground her places stand on, for the looks that dress bare ground to keep off.
static func kept_cells(state: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for index: int in (state.spots as Array).size():
		var cell: Vector2i = Terrain.cell_at(spot(state, index))
		var reach: int = 2 if index >= stops(str(state.road)) else 1
		for x: int in range(-reach, reach + 1):
			for z: int in range(-reach, reach + 1):
				out.append(cell + Vector2i(x, z))
	return out


## Where the next thing is done: the radio, the place to look at, or the place the hand set
## listens from.
static func here(state: Dictionary) -> Vector2:
	match step(state):
		"look":
			return spot(state, int(state.seen))
		"cave":
			return cave_at(state)
		"listen", "aim":
			return RADIO_AT if int(state.fixes) == 0 else spot(state, int(state.fixes) - 1)
	return RADIO_AT


## Whether she has driven off in the middle of the listening.
static func gone(state: Dictionary) -> bool:
	return int(state.left) > 0 and (state.reads as Array).size() > int(state.left)


# --- The arithmetic -------------------------------------------------------------

static func mean_m(reads: Array) -> float:
	var sum: float = 0.0
	for value: Variant in reads:
		sum += float(value)
	return sum / float(reads.size()) if not reads.is_empty() else 0.0


## The give or take, at k = 2, of the average of `pings` pings of somebody sitting still.
static func fix_give(pings: int) -> float:
	return COVERAGE_K * PING_SD_M / sqrt(float(maxi(1, pings)))


## The fewest pings whose average is good to PARK_GIVE_M.
static func park_min() -> int:
	var fewest: int = ceili(pow(COVERAGE_K * PING_SD_M / PARK_GIVE_M, 2.0))
	return ceili(float(fewest) / STITCH_PINGS) * STITCH_PINGS


## The most that can be heard of a row of `row` stitches without hearing her leave.
static func park_most(row: int) -> int:
	@warning_ignore("integer_division")
	return (row / STITCH_PINGS) * STITCH_PINGS


## How far out the average of the first `pings` pings is expected to be, squared, when she
## drives off after `row` of them: scatter that shrinks, then a pull that only grows.
static func park_error2(pings: int, row: int) -> float:
	var pull: float = 0.0
	for index: int in range(row, pings):
		pull += SPEED_MPS * float(index + 1 - row)
	pull /= float(maxi(1, pings))
	return PING_SD_M * PING_SD_M / float(maxi(1, pings)) + pull * pull


static func speed_sd() -> float:
	return SPEED_GIVE_MPS / COVERAGE_K


## How long she has been driving since a fix of `pings` pings, when a quick one takes `gone_s`:
## every ping more is a second more.
static func gone_after(pings: int, gone_s: int) -> float:
	return float(gone_s + pings - QUICK_PINGS)


## How far out the aim is expected to be, squared, for a fix of `pings` pings.
static func chase_error2(pings: int, gone_s: int) -> float:
	var drift: float = speed_sd() * gone_after(pings, gone_s)
	return PING_SD_M * PING_SD_M / float(maxi(1, pings)) + drift * drift


## The circle a quick fix deserves once `gone_s` seconds have gone, at k = 2.
static func right_give(gone_s: int) -> float:
	return COVERAGE_K * sqrt(chase_error2(QUICK_PINGS, gone_s))


static func give_ok(give_m: float, gone_s: int) -> bool:
	return absf(give_m - right_give(gone_s)) <= GIVE_WINDOW_M + 0.0001


static func right_ahead(gone_s: int) -> int:
	return roundi(SPEED_MPS * gone_s)


## Abramowitz and Stegun 7.1.26: near enough for a line on a screen.
static func _erf(x: float) -> float:
	var t: float = 1.0 / (1.0 + 0.3275911 * absf(x))
	var poly: float = ((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t
	return signf(x) * (1.0 - poly * exp(-x * x))


## The part of the time a circle of `give_m` holds her, `gone_s` seconds after a quick fix.
static func holds(give_m: float, gone_s: int) -> float:
	return _erf(give_m / (sqrt(chase_error2(QUICK_PINGS, gone_s)) * sqrt(2.0)))


static func gone_for(hop_m: float) -> int:
	return GONE_LONG_S if hop_m >= LONG_HOP_M else GONE_SHORT_S


# --- What only the host knows ---------------------------------------------------

static func _place_ok(at: Vector2, from: Vector2, others: Array[Vector2], longest: float) -> bool:
	var hop: float = at.distance_to(from)
	if not PingCase._pod_place(at) or hop < HOP_MIN_M + 1.0 or hop > longest or at.distance_to(RADIO_AT) < FROM_SHIP_M:
		return false
	for other: Vector2 in others:
		if at.distance_to(other) < APART_M:
			return false
	return true


## Bare ground with bare ground all round it, off the roads, out of the water and off
## everything that is kept.
static func _fits(farm: Node, cell: Vector2i, clutter: Dictionary[Vector2i, bool]) -> bool:
	if not PingCase._deal_fits(farm, cell, clutter):
		return false
	for x: int in [-1, 0, 1]:
		for z: int in [-1, 0, 1]:
			if Terrain.is_near_water(cell + Vector2i(x, z)) or farm.dig_problem(cell + Vector2i(x, z)) != "":
				return false
	return true


static func _draw_place(farm: Node, rng: RandomNumberGenerator, clutter: Dictionary[Vector2i, bool], from: Vector2, others: Array[Vector2]) -> Vector2:
	for _try: int in PLACE_TRIES:
		var out: Vector2 = from + Vector2.from_angle(rng.randf_range(0.0, TAU)) * rng.randf_range(HOP_MIN_M + 2.0, HOP_MAX_M - 2.0)
		var cell: Vector2i = Terrain.cell_at(out)
		if _place_ok(PingCase._centre(cell), from, others, HOP_MAX_M) and _fits(farm, cell, clutter):
			return PingCase._centre(cell)
	# A farm built over almost everywhere: the nearest bare patch that is far enough.
	var best: Vector2 = Vector2.INF
	@warning_ignore("integer_division")
	var edge: int = int(PingCase.POD_EDGE_M) / Terrain.CELL_M
	for z: int in range(-edge, edge + 1):
		for x: int in range(-edge, edge + 1):
			var at: Vector2 = PingCase._centre(Vector2i(x, z))
			if (not best.is_finite() or at.distance_to(from) < best.distance_to(from)) and _place_ok(at, from, others, INF) \
					and _fits(farm, Vector2i(x, z), clutter):
				best = at
	if best.is_finite():
		return best
	var away: Vector2 = (Vector2(PingCase.POD_FROM_FARM_M + 10.0, PingCase.POD_FROM_FARM_M) - from).normalized()
	return PingCase._centre(Terrain.cell_at(from + away * (HOP_MIN_M + 4.0)))


## Her three odd places and the cave's mouth, each a drive on from the one before. `known`
## are the first of them, when they have been found already.
static func draw_places(farm: Node, seed_value: int, known: Array[Vector2] = []) -> Array[Vector2]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:nana" % seed_value)
	var clutter: Dictionary[Vector2i, bool] = PingCase._clutter(int(farm.world_seed))
	# The roads are no place to leave a ball of wool.
	for cell: Vector2i in BigScatter.lane_cells():
		clutter[cell] = true
	for cell: Vector2i in BigScatter.branch_cells():
		clutter[cell] = true
	var keep_off: Array[Vector2] = []
	var pod: Vector2 = PingCase._at(PingCase.of(farm.second_state).found)
	if pod.is_finite():
		keep_off.append(pod)
	var out: Array[Vector2] = []
	for at: Vector2 in known.slice(0, PLACES):
		out.append(at)
	while out.size() < PLACES:
		var others: Array[Vector2] = keep_off.duplicate()
		others.append_array(out)
		out.append(_draw_place(farm, rng, clutter, RADIO_AT if out.is_empty() else out[-1], others))
	return out


## { places: [[x, z] x 4], speeds: [m/s x 3], row, salt }: where she goes, how fast she really
## drives each leg, how many stitches her rows are, and what the pings' scatter is worked from.
static func draw_secret(farm: Node, seed_value: int, known: Array[Vector2] = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:large" % seed_value)
	var places: Array = []
	for at: Vector2 in draw_places(farm, seed_value, known):
		places.append([at.x, at.y])
	var speeds: Array = []
	for _leg: int in FIXES:
		speeds.append(snappedf(SPEED_MPS + clampf(rng.randfn(0.0, 1.0), -NOISE_MAX, NOISE_MAX) * speed_sd(), 0.01))
	return { "places": places, "speeds": speeds, "row": rng.randi_range(ROW_MIN, ROW_MAX), "salt": rng.randi_range(1, 1 << 30) }


## The host draws it when the radio is answered. A guest never has one.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	var all: Dictionary = SecondCase.ensure_secret(farm)
	if not all.get(KEY) is Dictionary:
		# Lost since: every place anybody has seen stays where it is, and so does a row's length.
		var state: Dictionary = of(farm.second_state)
		var known: Array[Vector2] = []
		for index: int in mini((state.spots as Array).size(), stops(str(state.road))):
			known.append(spot(state, index))
		var secret: Dictionary = draw_secret(farm, ClaimCase.host_salted(farm.world_seed), known)
		if cave_shown(state):
			var cave: Vector2 = cave_at(state)
			secret.places[CAVE] = [cave.x, cave.y]
		if int(state.left) > 0:
			secret.row = clampi(int(state.left), ROW_MIN, ROW_MAX)
		all[KEY] = secret
	return all[KEY]


## Host only: a damaged save can hold pings and no secret. The pings drawn next are of
## somewhere else, so the old ones would point at nothing: they are heard again. Whether it
## did anything.
static func mend(farm: Node) -> bool:
	if FarmCommands.guest or (farm.second_secret as Dictionary).get(KEY) is Dictionary:
		return false
	var state: Dictionary = of(farm.second_state)
	if (state.reads as Array).is_empty():
		return false
	(state.reads as Array).clear()
	state.gone = 0
	state.miss = ""  # every hint is about pings, and there are none now
	farm.post_phone(line("pim_again"))
	farm.second_changed.emit()
	return true


static func _noise(secret: Dictionary, tag: String, first: int, second: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s:%d:%d" % [int(secret.salt), tag, first, second])
	return clampf(rng.randfn(0.0, 1.0), -NOISE_MAX, NOISE_MAX) * PING_SD_M


## Host only: where the `index`th listening is done from, and how far it really is to where
## she will be found.
static func hop_m(farm: Node, secret: Dictionary, index: int) -> float:
	return listened_from(farm, secret, index).distance_to(place_now(farm, secret, index))


## Host only: where place `index` goes on the map today: her own ground, or the nearest bare
## ground when somebody has built or dug there since.
static func place_now(farm: Node, secret: Dictionary, index: int) -> Vector2:
	return PingCase._clear_place(farm, _at(secret.places[index]))


## Where listening `index` is done from: the radio, then the place before as it stands on
## everybody's map (which may have been moved off something built).
static func listened_from(farm: Node, secret: Dictionary, index: int) -> Vector2:
	if index == 0:
		return RADIO_AT
	var state: Dictionary = of(farm.second_state)
	return spot(state, index - 1) if (state.spots as Array).size() >= index else place_now(farm, secret, index - 1)


## Host only: whether the circle sent really has her in it. The middle is the quick fix's
## average moved `ahead_m` on; she is where the next place really is.
static func circle_holds(farm: Node, secret: Dictionary, state: Dictionary, ahead_m: int, give_m: int) -> bool:
	return absf(mean_m(state.reads) + float(ahead_m) - hop_m(farm, secret, int(state.fixes))) <= float(give_m)


## Host only: what stitch `index` of row `row` pings, in meters from the radio. After the
## row's last stitch she is driving away.
static func park_reading(farm: Node, secret: Dictionary, row: int, index: int) -> float:
	var driven: float = float(secret.speeds[0]) * float(maxi(0, index + 1 - int(secret.row)))
	return snappedf(hop_m(farm, secret, 0) + driven + _noise(secret, "park", row, index), READ_STEP_M)


## Host only: ping `index` of quick fix `fix`. She was this far off when it was taken, and has
## driven on at her own speed for the time gone since.
static func chase_reading(farm: Node, secret: Dictionary, fix: int, index: int) -> float:
	var hop: float = hop_m(farm, secret, fix)
	return snappedf(hop - float(secret.speeds[fix]) * gone_for(hop) + _noise(secret, "chase", fix, index), READ_STEP_M)


# --- Words ----------------------------------------------------------------------

static func _n(value: float, decimals: int = 1) -> String:
	return SP811.number(value, decimals)


static func miss_line(state: Dictionary) -> String:
	var reads: Array = state.reads
	match str(state.miss):
		"short":
			return line("miss_short") % [SP811.integer(reads.size()), _n(fix_give(reads.size())), _n(PARK_GIVE_M)]
		"gone":
			return line("miss_gone") % SP811.integer(int(state.left))
		"ahead_short", "ahead_long":
			return line("miss_" + str(state.miss)) % [_n(SPEED_MPS, 0), SP811.integer(int(state.gone))]
		"give_small", "give_big":
			return line("miss_" + str(state.miss)) % [_n(fix_give(QUICK_PINGS)), _n(SPEED_GIVE_MPS, 0), SP811.integer(int(state.gone)),
				_n(SPEED_GIVE_MPS * int(state.gone), 0)]
	return ""


static func name_of(index: int, road: String) -> String:
	if index >= stops(road):
		return line("name_cave")
	return line("name_post") if road == "park" else line("name_" + ODD[index])


## What is said when it is over, by the road taken.
## Some lines count the circles she was really in: those come in four, `key_0` to `key_3`.
static func _counted(state: Dictionary, key: String) -> String:
	return "%s_%d" % [key, int(state.held)] if key in COUNTED else key


static func done_lines(state: Dictionary) -> Array[String]:
	var out: Array[String] = [line("nana_cave"), line("nana_kettle")]
	for who: String in ["ondine", "pim", "ballast"]:
		out.append(line(_counted(state, "%s_%s" % [str(state.road), who])))
	out.append(line("ondine_cave"))
	return out


## What the radio says today, once it is over: a different line each day, by the road taken.
static func said_after(state: Dictionary, day: int) -> String:
	return line(_counted(state, "after_%s_%d" % [str(state.road), posmod(day, AFTER_LINES)]))


## What is written on what stays: the scarf's post, a wool flag, or the cave's mouth.
static func stays_line(state: Dictionary, index: int) -> String:
	if index >= stops(str(state.road)):
		return line("sign_cave")
	return line("sign_post") if str(state.road) == "park" else line("sign_" + ODD[index])


## Everything the screen draws. It reads only what every player has.
static func view(farm: Node) -> Dictionary:
	var state: Dictionary = of(farm.second_state)
	var reads: Array = state.reads
	var now: String = step(state)
	var heard: int = reads.size()
	# The average is of the stitches she sat still for: what came after she left is only shown.
	var still: Array = reads.slice(0, int(state.left)) if gone(state) else reads
	var out: Dictionary = { "step": now, "road": str(state.road), "reads": reads.duplicate(), "still": still.size(), "mean": mean_m(still),
		"give": fix_give(still.size()) if not still.is_empty() else 0.0, "left": int(state.left), "is_gone": gone(state),
		"gone": int(state.gone), "fixes": int(state.fixes), "seen": int(state.seen), "miss": miss_line(state),
		"can_fix": now == "listen" and str(state.road) == "park" and heard > 0 and not gone(state),
		"today": said_after(state, GameClock.get_day_index()) if now == "done" else "", "head": "", "lines": [] }
	var lines: Array[String] = []
	match now:
		"listen" when str(state.road) == "park":
			out.head = line("ui_park_head")
			lines.append(line("ui_park_how") % [_n(PARK_GIVE_M), _n(COVERAGE_K * PING_SD_M, 0)])
			if heard == 0:
				lines.append(line("ui_park_none") if int(state.left) == 0 else line("ui_park_row") % SP811.integer(int(state.left)))
			elif gone(state):
				lines.append(line("ui_park_gone") % SP811.integer(int(state.left)))
			else:
				var row_line: String = line("ui_park_heard") % SP811.integer(heard)
				if int(state.left) > 0:
					row_line = line("ui_park_heard_of") % [SP811.integer(heard), SP811.integer(int(state.left))]
				lines.append(row_line)
				lines.append(line("ui_park_mean") % [_n(mean_m(reads)), _n(fix_give(heard))])
		"listen":
			out.head = line("ui_chase_head") % [SP811.integer(int(state.fixes) + 1), SP811.integer(FIXES)]
			lines.append(line("ui_chase_how") % SP811.integer(QUICK_PINGS))
		"aim":
			out.head = line("ui_chase_head") % [SP811.integer(int(state.fixes) + 1), SP811.integer(FIXES)]
			lines.append(line("ui_aim_fix") % [_n(mean_m(reads)), _n(fix_give(heard))])
			lines.append(line("ui_aim_gone") % [SP811.integer(int(state.gone)), _n(SPEED_MPS, 0), _n(SPEED_GIVE_MPS, 0)])
		"look":
			out.head = line("ui_look_head")
			lines.append(line("ui_look") % name_of(int(state.seen), str(state.road)))
		"cave":
			out.head = line("ui_look_head")
			lines.append(line("ui_cave"))
	out.lines = lines
	return out


## What E does at `at`, on foot: { nana, at, verb }, or {}. `nana` is "radio" (the screen),
## "look" (a place nobody has looked at yet, or the cave's mouth) or "sign" (what stays).
static func use_at(second: Dictionary, at: Vector2) -> Dictionary:
	if not at.is_finite():
		return {}
	var state: Dictionary = of(second)
	var now: String = step(state)
	var best: Dictionary = {}
	var nearest: float = INF
	var spots: Array = state.spots
	for index: int in spots.size():
		var where: Vector2 = _at(spots[index])
		var away: float = at.distance_to(where)
		if away > SPOT_REACH_M or away >= nearest:
			continue
		nearest = away
		if now in ["look", "cave"] and where == here(state):
			best = { "nana": "look", "at": where, "verb": line("verb_cave" if now == "cave" else "verb_look") }
		elif now in ["listen", "aim"] and where == here(state):
			best = { "nana": "radio", "at": where, "verb": line("verb_set") }
		else:
			best = { "nana": "sign", "at": where, "verb": line("verb_cave" if index >= stops(str(state.road)) else "verb_sign"), "index": index }
	if best.is_empty() and at.distance_to(RADIO_AT) <= REACH_M:
		best = { "nana": "radio", "at": RADIO_AT, "verb": line("verb_answer" if now == "call" else "verb_radio") }
	return best


## Where to go next, for the hint line: { name, at }, or {}.
static func next_spot(second: Dictionary) -> Dictionary:
	var state: Dictionary = of(second)
	var now: String = step(state)
	if now == "done":
		return {}
	var at: Vector2 = here(state)
	if at == RADIO_AT:
		return { "name": line("name_radio"), "at": at }
	var index: int = (state.spots as Array).find([at.x, at.y])
	return { "name": name_of(index, str(state.road)), "at": at }


# --- What a player does ---------------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


## "" when `who` may do one of `needed` (STEPS) now, standing where it is done.
static func _guard(farm: Node, who: String, needed: Array[String]) -> String:
	if FarmCommands.guest:
		return line("not_host")
	mend(farm)
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	if not open(farm):
		return line("not_asked")
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	var state: Dictionary = of(farm.second_state)
	var now: String = step(state)
	if now not in needed:
		return line("done_already") if STEPS.find(now) > STEPS.find(needed[-1]) and now != "look" else line("not_yet")
	var where: Vector2 = here(state)
	if where == RADIO_AT:
		return "" if at.distance_to(where) <= REACH_M else line("too_far")
	return "" if at.distance_to(where) <= SPOT_REACH_M else line("too_far_spot")


static func _changed(farm: Node) -> void:
	farm.second_changed.emit()
	if not FarmCommands.guest and QuestEngine.update(farm, farm.players_present(), true, {}, QUESTS):
		farm.quests_changed.emit()


static func _wrong(farm: Node, state: Dictionary, miss: String) -> Dictionary:
	state.miss = miss
	state.tries = int(state.tries) + 1
	GameClock.advance(WRONG_HOURS / GameClock.HOURS_PER_DAY)
	_changed(farm)
	return _reply(true, miss_line(state))


## The place found next goes on everybody's map: her own, or the nearest bare ground when
## somebody has built or dug there since.
static func _reveal(farm: Node, state: Dictionary, index: int) -> void:
	var at: Vector2 = place_now(farm, ensure_secret(farm), index)
	(state.spots as Array).append([at.x, at.y])


## Answers the radio: Nana Bea, at last.
static func call_her(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, ["call"])
	if why != "":
		return _reply(false, why)
	ensure_secret(farm)
	_mine(farm).called = true
	for key: String in ["nana_hello", "nana_where", "pim_dish", "ondine_ask"]:
		farm.post_phone(line(key))
	_changed(farm)
	return _reply(true, line("called"))


## The choice, made once, by whoever answers: ask her to park, or chase her as she goes.
static func choose(farm: Node, pick: String, who: String) -> Dictionary:
	var why: String = _guard(farm, who, ["choose"])
	if why == "" and pick not in ROADS:
		why = line("no_such_choice")
	if why != "":
		return _reply(false, why)
	_mine(farm).road = pick
	for key: String in ["%s_nana", "%s_pim"]:
		farm.post_phone(line(key % ("chose_" + pick)))
	_changed(farm)
	return _reply(true, line("chosen_" + pick))


## Parked: three more stitches, three more pings. Chasing: the quick fix, once.
static func listen(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, ["listen", "aim"])
	var state: Dictionary = of(farm.second_state)
	if why == "" and step(state) == "aim":
		why = line("heard_already")
	if why != "":
		return _reply(false, why)
	var secret: Dictionary = ensure_secret(farm)
	var reads: Array = state.reads
	if str(state.road) == "chase":
		var fix: int = int(state.fixes)
		for index: int in QUICK_PINGS:
			reads.append(chase_reading(farm, secret, fix, index))
		state.gone = gone_for(hop_m(farm, secret, fix))
		state.miss = ""
		_changed(farm)
		return _reply(true, line("heard_quick") % SP811.integer(int(state.gone)))
	if gone(state):
		# She comes back for another row: the same scarf, the same number of stitches.
		reads.clear()
		state.row = int(state.row) + 1
	var heard: int = reads.size()
	for index: int in range(heard, heard + STITCH_PINGS):
		reads.append(park_reading(farm, secret, int(state.row), index))
	if heard + STITCH_PINGS > int(secret.row):
		state.left = int(secret.row)
		farm.post_phone(line("nana_off"))
		return _wrong(farm, state, "gone")
	state.miss = ""
	_changed(farm)
	return _reply(true, line("heard") % [SP811.integer(reads.size()), _n(fix_give(reads.size()))])


## Parked: calls the fix with what has been heard.
static func call_fix(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, ["listen"])
	var state: Dictionary = of(farm.second_state)
	if why == "" and str(state.road) != "park":
		why = line("not_yet")
	if why == "" and (state.reads as Array).is_empty():
		why = line("listen_first")
	if why == "" and gone(state):
		why = line("gone_listen")
	if why != "":
		return _reply(false, why)
	if (state.reads as Array).size() < park_min():
		return _wrong(farm, state, "short")
	var give: String = _n(fix_give((state.reads as Array).size()))
	(state.reads as Array).clear()
	state.miss = ""
	state.fixes = 1
	_reveal(farm, state, 0)
	for key: String in ["park_fixed_pim", "park_fixed_nana"]:
		farm.post_phone(line(key))
	_changed(farm)
	return _reply(true, line("fixed_park") % give)


## Chasing: aims `ahead_m` past the quick fix, with a circle of `give_m`.
static func aim(farm: Node, ahead_m: int, give_m: int, who: String) -> Dictionary:
	var why: String = _guard(farm, who, ["listen", "aim"])
	var state: Dictionary = of(farm.second_state)
	if why == "" and step(state) != "aim":
		why = line("listen_first")
	if why == "" and (ahead_m < 0 or ahead_m > AHEAD_MAX_M or ahead_m % AHEAD_STEP_M != 0 or give_m < GIVE_MIN_M or give_m > GIVE_MAX_M):
		why = line("aim_range")
	if why != "":
		return _reply(false, why)
	var gone_s: int = int(state.gone)
	if ahead_m != right_ahead(gone_s):
		return _wrong(farm, state, "ahead_short" if ahead_m < right_ahead(gone_s) else "ahead_long")
	if not give_ok(float(give_m), gone_s):
		return _wrong(farm, state, "give_small" if float(give_m) < right_give(gone_s) else "give_big")
	var fix: int = int(state.fixes)
	# The dials were right, so the circle is an honest one. Whether she was in it is another
	# matter: about one honest circle in twenty misses, and that is nobody's mistake.
	var holds_her: bool = circle_holds(farm, ensure_secret(farm), state, ahead_m, give_m)
	(state.reads as Array).clear()
	state.gone = 0
	state.miss = ""
	state.fixes = fix + 1
	if holds_her:
		state.held = int(state.held) + 1
	else:
		farm.post_phone(line("chase_out_ballast"))
	_reveal(farm, state, fix)
	farm.post_phone(line("chase_fixed_%d" % fix))
	_changed(farm)
	return _reply(true, line("fixed_chase" if holds_her else "fixed_chase_out") % name_of(fix, "chase"))


## Looks at the place just found, or into the cave's mouth.
static func look(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, ["look", "cave"])
	if why != "":
		return _reply(false, why)
	var state: Dictionary = of(farm.second_state)
	var road: String = str(state.road)
	if step(state) == "cave":
		state.done = true
		for said: String in done_lines(state):
			farm.post_phone(said)
		_changed(farm)
		return _reply(true, line("found_cave"))
	var index: int = int(state.seen)
	state.seen = index + 1
	farm.post_phone(line("seen_post" if road == "park" else "seen_" + ODD[index]))
	if int(state.seen) == stops(road):
		_reveal(farm, state, CAVE)
		farm.post_phone(line("nana_echo"))
	_changed(farm)
	return _reply(true, line("looked_post" if road == "park" else "looked_" + ODD[index]))


# --- Saves ----------------------------------------------------------------------

const BAD: String = "'second_state' has a bad radio log."
const ORDER: String = "'second_state' has a radio log out of order."


static func _whole(value: Variant, most: float) -> bool:
	return ClaimCase._num(value) and is_finite(float(value)) and float(value) == floorf(float(value)) and float(value) >= 0.0 and float(value) <= most


static func _pair_ok(raw: Variant) -> bool:
	if not raw is Array or (raw as Array).size() != 2:
		return false
	for value: Variant in raw:
		if not ClaimCase._num(value) or not is_finite(float(value)) or absf(float(value)) > PingCase.POD_EDGE_M + 8.0:
			return false
	return true


## "" or why a saved `second_state.nana` can't be: wrong keys, or steps out of order.
static func problem(raw: Variant) -> String:
	var blank: Dictionary = clean()
	if not raw is Dictionary or (raw as Dictionary).size() != blank.size():
		return BAD
	for key: String in blank:
		var value: Variant = (raw as Dictionary).get(key)
		if key in ["row", "left", "gone", "fixes", "seen", "held", "tries"]:
			if not _whole(value, 1.0e9):
				return BAD
		elif typeof(value) != typeof(blank[key]):
			return BAD
	var state: Dictionary = raw
	var road: String = str(state.road)
	var reads: Array = state.reads
	var spots: Array = state.spots
	var left: int = int(state.left)
	var fixes: int = int(state.fixes)
	var seen: int = int(state.seen)
	if road not in [""] + ROADS or str(state.miss) not in [""] + MISSES:
		return BAD
	if left != 0 and (left < ROW_MIN or left > ROW_MAX) or int(state.gone) not in [0, GONE_SHORT_S, GONE_LONG_S]:
		return BAD
	if reads.size() > ROW_MAX + STITCH_PINGS or spots.size() > PLACES or not spots.all(_pair_ok):
		return BAD
	for value: Variant in reads:
		if not ClaimCase._num(value) or not is_finite(float(value)) or float(value) < -READ_MAX_M or float(value) > READ_MAX_M:
			return BAD
	if not bool(state.called) and (road != "" or int(state.tries) > 0 or str(state.miss) != "" or bool(state.done)):
		return ORDER
	if road == "" and (int(state.row) > 0 or not reads.is_empty() or left > 0 or int(state.gone) > 0 or fixes > 0 or not spots.is_empty()
			or seen > 0 or int(state.held) > 0 or bool(state.done) or str(state.miss) != "" or int(state.tries) > 0):
		return ORDER
	if road == "":
		return ""
	var most: int = stops(road)
	if int(state.held) > (fixes if road == "chase" else 0):
		return ORDER
	if fixes > most or seen > fixes or spots.size() != fixes + (1 if seen == most else 0):
		return ORDER
	if bool(state.done) and seen < most:
		return ORDER
	var miss: String = str(state.miss)
	if miss != "" and int(state.tries) < 1:
		return ORDER
	if road == "park":
		if int(state.gone) != 0 or miss not in ["", "short", "gone"] or left == 0 and int(state.row) > 0:
			return ORDER
		if left == 0 and (reads.size() > ROW_MAX or miss == "gone") or left > 0 and reads.size() > left + STITCH_PINGS:
			return ORDER
		if reads.size() % STITCH_PINGS != 0 or fixes > 0 and (not reads.is_empty() or miss != ""):
			return ORDER
		if miss == "short" and (reads.is_empty() or reads.size() >= park_min()) or miss == "gone" and not gone(state):
			return ORDER
		return ""
	if int(state.row) != 0 or left != 0 or miss in ["short", "gone"]:
		return ORDER
	if reads.size() not in [0, QUICK_PINGS] or reads.is_empty() != (int(state.gone) == 0):
		return ORDER
	if not reads.is_empty() and (seen < fixes or fixes >= most) or miss != "" and reads.is_empty():
		return ORDER
	return ""


static func secret_problem(raw: Variant) -> String:
	var bad: String = "'second_secret' has a bad radio log."
	if not raw is Dictionary or (raw as Dictionary).size() != 4:
		return bad
	var secret: Dictionary = raw
	if not secret.get("places") is Array or not secret.get("speeds") is Array or not _whole(secret.get("row"), ROW_MAX) or not _whole(secret.get("salt"), float(1 << 30)):
		return bad
	if (secret.places as Array).size() != PLACES or not (secret.places as Array).all(_pair_ok) or (secret.speeds as Array).size() != FIXES:
		return bad
	for speed: Variant in secret.speeds:
		if not ClaimCase._num(speed) or not is_finite(float(speed)) or absf(float(speed) - SPEED_MPS) > NOISE_MAX * speed_sd() + 0.011:
			return bad
	return "" if int(secret.row) >= ROW_MIN and int(secret.salt) >= 1 else bad
