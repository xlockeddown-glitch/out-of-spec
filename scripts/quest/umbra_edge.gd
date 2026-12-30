class_name UmbraEdge
extends RefCounted
## The Shadow's Edge (slice 567): which passes count as measured, the flag, the ring at the flag, and
## the eclipse calendar's rows. The host judges. Words are in data/umbra.json, "edge".

const HINTS: Array[String] = ["", "near", "same_middle", "wrong_side"]


static func line(key: String) -> String:
	return str(DataManager.get_value(UmbraCase.TABLE, "edge/" + key, ""))


static func num(key: String) -> float:
	return DataManager.get_number(UmbraCase.TABLE, "edge/" + key, 0.0)


# --- Measured passes ----------------------------------------------------------------------

## Seconds between the two ten marks at `post`, or 0. A strip beats a thumb.
static func _bar(state: Dictionary, seed_value: int, k: int, post: int) -> float:
	var strips_only: Dictionary = state
	if k == state.now_pass and k in state.strips:
		strips_only = state.duplicate()
		strips_only.now_pass = -1
	var pair: Dictionary = UmbraQuests._pair(strips_only, seed_value, k, post, true)
	if pair.is_empty() and strips_only != state:
		pair = UmbraQuests._pair(state, seed_value, k, post, true)
	return 0.0 if pair.is_empty() else pair.up - pair.down


## Two bars one shadow could have cut. A slipped thumb gives two that none could.
static func fits(north: float, south: float) -> bool:
	if north <= 0.0 or south <= 0.0:
		return false
	var middle: float = UmbraSky.middle_from(north, south)
	for post: int in [UmbraSky.NORTH, UmbraSky.SOUTH]:
		var cut: float = UmbraSky.bar_seconds(UmbraSky._post(post, "north_km") - middle)
		if absf(cut - (north if post == UmbraSky.NORTH else south)) > num("fit_s"):
			return false
	return true


## The passes measured at North and South, the newest of each number, newest first:
## { k, pass, north, south, camp, middle }. `camp` is 0.0 without a bar there.
static func measured(book: Dictionary, seed_value: int, days: float) -> Array[Dictionary]:
	var state: Dictionary = UmbraMeters.kept(book, days)
	var found: Dictionary[int, Vector2] = {}
	for i: int in state.bar_passes.size():
		found[int(state.bar_passes[i])] = Vector2(state.bars[2 * i], state.bars[2 * i + 1])
	var windows: Array = state.strips.duplicate()
	if state.now_pass >= 0:
		windows.append(state.now_pass)
	for k: int in windows:
		var north: float = _bar(state, seed_value, k, UmbraSky.NORTH)
		var south: float = _bar(state, seed_value, k, UmbraSky.SOUTH)
		if fits(north, south):
			found[k] = Vector2(north, south)
	var order: Array = found.keys()
	order.sort()
	order.reverse()
	var out: Array[Dictionary] = []
	var numbers: Array[int] = []
	# One number always stays free to foretell, also beside a flag that stands.
	var most: int = UmbraCase.MAX_BARS - int(state.flag_pass > 0)
	for k: int in order:
		var pass_number: int = UmbraSky.pass_of(k)
		if pass_number in numbers or pass_number == state.flag_pass or out.size() == most:
			continue
		numbers.append(pass_number)
		var bars: Vector2 = found[k]
		out.append({"k": k, "pass": pass_number, "north": bars.x, "south": bars.y,
			"camp": _bar(state, seed_value, k, UmbraSky.CAMP), "middle": UmbraSky.middle_from(bars.x, bars.y)})
	return out


## The state with its measured passes written down, so that they outlast the strips. A copy.
static func noted(book: Dictionary, seed_value: int, days: float) -> Dictionary:
	var state: Dictionary = book.duplicate(true)
	var rows: Array[Dictionary] = measured(book, seed_value, days)
	rows.reverse()
	state.bar_passes = rows.map(func(row: Dictionary) -> int: return row.k)
	state.bars = []
	for row: Dictionary in rows:
		state.bars.append_array([row.north, row.south])
	return state


## The pass number the desk asks for, or 0 while fewer than two numbers are measured.
static func target(state: Dictionary, rows: Array[Dictionary]) -> int:
	var numbers: Array[int] = []
	for row: Dictionary in rows:
		numbers.append(row.pass)
	return UmbraCase.next_pass(numbers, int(state.flag_pass))


# --- The flag -----------------------------------------------------------------------------

static func is_set(farm: Node) -> bool:
	return int(farm.umbra_state.flag_pass) > 0


## km north of the camp where the flag ends up: the Society walks it the last bit, on to the middle.
static func flag_middle() -> float:
	var pass_number: int = int(GameState.umbra_state.flag_pass)
	return UmbraSky.middle_km(pass_number) if pass_number > 0 else INF


## The flag's pass has gone by since it was set, and nobody can report its ring any more.
static func missed(state: Dictionary, days: float) -> bool:
	if state.flag_pass == 0:
		return false
	var k: int = next_window(int(state.flag_pass), state.flag_at)
	return k >= 0 and days > UmbraMeters._middle(k) + _skew() + UmbraMeters._days(num("ring_s") + num("retry_for_s"))


## "4.5 km north", "3 km south".
static func side(km: float) -> String:
	return line("north" if km >= 0.0 else "south").format({"km": SP811.number(absf(km), 1)})


## The first window with `pass_number` whose middle has not gone by.
static func next_window(pass_number: int, days: float) -> int:
	for k: int in range(maxi(0, UmbraMeters._nearest(days)), UmbraCase.MAX_K):
		if UmbraSky.pass_of(k) == pass_number and UmbraMeters._middle(k) >= days:
			return k
	return -1


## { day, hour } of window `k`, as the board says them.
static func when(k: int) -> Dictionary:
	var at: float = UmbraMeters._middle(k)
	var hour: int = roundi(GameClock.DAY_START_HOUR + fmod(at, 1.0) * GameClock.HOURS_PER_DAY) % int(GameClock.HOURS_PER_DAY)
	return {"day": SP811.integer(floori(at) + 1), "hour": "%02d" % hour}


static func _flag_words(state: Dictionary, days: float) -> Dictionary:
	var words: Dictionary = when(next_window(int(state.flag_pass), days))
	words.merge({"pass": SP811.integer(int(state.flag_pass)), "side": side(UmbraSky.middle_km(int(state.flag_pass)))})
	return words


## What is said wherever a flag stands: where, when, and to take the rover.
static func ride(state: Dictionary, days: float) -> String:
	return line("ride").format(_flag_words(state, days))


## Why the card can't be drawn on yet, or "".
static func need(state: Dictionary, rows: Array[Dictionary]) -> String:
	if rows.size() >= 2:
		return ""
	if rows.is_empty():
		return line("another" if state.flag_pass > 0 else "need")
	return line("one").format({"pass": SP811.integer(rows[0].pass)})


## Hester's own words while the quest is open, and after it.
static func say(farm: Node) -> String:
	var state: Dictionary = farm.umbra_state
	if state.stage != "timed":
		return line("after")
	if state.flag_pass > 0:
		return ride(state, GameClock.elapsed_days)
	var why: String = need(state, measured(state, farm.world_seed, GameClock.elapsed_days))
	return line("ready") if why == "" else why


static func last_hint(state: Dictionary) -> String:
	return UmbraCase.hint(HINTS[clampi(int(state.seen), 0, HINTS.size() - 1)])


static func set_flag(farm: Node, who: String, km: float, pass_number: int) -> Dictionary:
	var why: String = UmbraQuests._problem(farm, who, UmbraQuests.FLAG)
	if why != "":
		return UmbraQuests._reply(false, why)
	if not is_finite(km):
		return UmbraQuests._reply(false, UmbraQuests.words("unknown"))
	if UmbraQuests.question(farm) != UmbraQuests.FLAG:
		return UmbraQuests._reply(false, UmbraQuests.words("told" if UmbraMeters.stage_index(farm.umbra_state) > UmbraCase.ORDER.find("timed") else "closed"))
	var now: float = GameClock.elapsed_days
	# A flag stands until its pass was missed, and then too while somebody is out at it.
	if is_set(farm) and not missed(farm.umbra_state, now):
		return UmbraQuests._reply(false, ride(farm.umbra_state, now))
	if is_set(farm) and farm._walkers().is_bound_for(UmbraStone.id_of(UmbraSky.FLAG)):
		return UmbraQuests._reply(false, line("occupied"))
	var rows: Array[Dictionary] = measured(farm.umbra_state, farm.world_seed, now)
	var asked: int = target(farm.umbra_state, rows)
	if asked == 0:
		return UmbraQuests._reply(false, need(farm.umbra_state, rows))
	if pass_number != asked:
		if pass_number == farm.umbra_state.flag_pass:
			return UmbraQuests._reply(false, UmbraQuests.words("told"))
		return UmbraQuests._reply(false, line("asks").format({"pass": SP811.integer(asked)}))
	if UmbraQuests.waiting(farm.umbra_state):
		return UmbraQuests._reply(false, UmbraQuests._not_yet(farm.umbra_state, who))
	if GameClock.waits_within(UmbraCase.MAX_WAIT_DAYS):
		return UmbraQuests._reply(false, GameState.NO_TIME_TONIGHT)
	var state: Dictionary = noted(farm.umbra_state, farm.world_seed, now)
	var slip: String = UmbraCase.judge_flag(km, pass_number, rows.map(func(row: Dictionary) -> float: return row.middle))
	if slip != "":
		if state.flag_pass == 0:
			state.by = [who]
		state.seen = HINTS.find(slip)
		state.wait_until = now + UmbraCase.MAX_WAIT_DAYS
		return UmbraQuests._write(farm, state, last_hint(state) + " " + UmbraQuests._wait(state), false)
	state.seen = 0
	state.wait_until = 0.0
	state.flag = km
	state.flag_pass = pass_number
	state.flag_at = maxf(now, 0.0)
	state.by = [who]
	for player: String in farm.players_present():
		var foot: Vector2 = ClaimCase.foot_of(farm, player)
		if player != who and state.by.size() < UmbraCase.MAX_PLAYERS and foot.is_finite() and UmbraCamp.covers(foot):
			state.by.append(player)
	return UmbraQuests._write(farm, state, line("accepted").format(_flag_words(state, now)))


# --- The ring -----------------------------------------------------------------------------

## How far a guest's clock may be off the host's, in days.
static func _skew() -> float:
	return UmbraCase.num("line_test/skew_minutes") / 1440.0 + UmbraCase.TIME_SLACK


## The window whose ring a player at the flag may have just seen whole, by a clock up to the clock
## allowance off the host's, or -1.
static func ring_window(state: Dictionary, days: float) -> int:
	var k: int = UmbraMeters._nearest(days)
	var off: float = days - UmbraMeters._middle(k)
	var skew: float = _skew()
	var late: float = UmbraMeters._days(num("ring_s") + num("retry_for_s"))
	return k if state.flag_pass > 0 and UmbraSky.pass_of(k) == state.flag_pass and off >= -skew and off <= skew + late else -1


## A player at the flag saw the ring whole. The host looks at its own clock, where they are, and since when.
static func see_ring(farm: Node, who: String) -> Dictionary:
	var why: String = UmbraMeters._guard(farm, who)
	if why != "":
		return UmbraQuests._reply(false, why)
	var state: Dictionary = farm.umbra_state.duplicate(true)
	if UmbraMeters.stage_index(state) > UmbraCase.ORDER.find("timed"):
		return UmbraQuests._reply(true, line("lovely"))
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who) or walkers.in_area[who].area != UmbraStone.id_of(UmbraSky.FLAG):
		return UmbraQuests._reply(false, line("not_there"))
	var k: int = ring_window(state, GameClock.elapsed_days)
	# Who came after the ring has seen nothing, however soon they say so.
	if UmbraQuests.question(farm) != UmbraQuests.FLAG or k < 0 or walkers.area_since.get(who, INF) > UmbraMeters._middle(k) + UmbraMeters._days(num("ring_s")) + _skew():
		return UmbraQuests._reply(false, line("no_ring"))
	state.stage = "centered"
	state.seen = 0
	state.wait_until = 0.0
	return UmbraQuests._write(farm, state, line("lovely"))


# --- The calendar -------------------------------------------------------------------------

static func has_calendar(farm: Node) -> bool:
	return UmbraMeters.stage_index(farm.umbra_state) >= UmbraCase.ORDER.find("centered")


## The next `count` passes: { k, day, hour, pass, side }.
static func calendar(days: float, count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: int in range(maxi(0, UmbraMeters._nearest(days)), UmbraCase.MAX_K):
		var pass_number: int = UmbraSky.pass_of(k)
		if pass_number == 0 or UmbraMeters._middle(k) < days:
			continue
		var row: Dictionary = when(k)
		row.merge({"k": k, "pass": pass_number, "side": side(UmbraSky.middle_km(pass_number))})
		out.append(row)
		if out.size() == count:
			break
	return out


## "worked out by Ryo and Mika". Somebody this farm has no name for is a friend.
static func signed_by(farm: Node) -> String:
	var names: Array[String] = []
	var friends: int = 0
	for id: String in farm.umbra_state.by:
		if CoopUI._chosen_name(id, farm) != "" or id in farm.players_present():
			names.append(CoopUI.player_name(id, farm))
		else:
			friends += 1
	if friends > 0 or names.is_empty():
		names.append(line("friend" if friends < 2 else "friends"))
	var last: String = names.pop_back()
	return line("signed").format({"names": last if names.is_empty() else line("and").format({"first": ", ".join(names), "last": last})})
