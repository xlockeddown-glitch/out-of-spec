class_name EchoCase
extends RefCounted
## The Singing Cave (slice 462), part 6 of The Second Opinion: finding Nana Bea inside the
## cave that hums. She taps a cup, her radio blinks at the same moment, and at three
## listening stones the player hears that one tap arrive several times: straight, and off the
## crystal walls (SingingCave does that arithmetic). An echo went the long way, so it only
## ever adds distance, and it is often louder than the straight ping. The first to arrive is
## the one to believe, unless rock is in the way: at one stone everything is an echo, and the
## honest answer there is "too far". Marks that light a curtain can be checked by unlacing it.
## A wrong one costs a little game time and says which mark led there.
## `second_state.echo` is synced and saved: only pings already heard. Which nook she is in and
## which stone is blocked are `second_secret.echo` (host only, saved) until she is found.
## Every number here is [PLACEHOLDER].

const TABLE: StringName = &"singing_cave"
const QUEST_ID: String = "singing_cave"
const QUESTS: Array[String] = [QUEST_ID]
const KEY: String = "echo"
const BEFORE: String = NanaCase.QUEST_ID

## Where she sits and knits afterward, at the ship's side.
const NANA: String = "nana"
const NANA_AT: Vector2 = SecondCase.LANDING + Vector2(-5.6, 1.0)
const REACH_M: float = SecondCase.REACH_M
const MOUTH_REACH_M: float = NanaCase.SPOT_REACH_M
## The host hears of a walker's steps a moment late.
const INSIDE_REACH_M: float = WalkArea.REACH_M + 1.0
const HINT_M: float = NanaCase.HINT_M

const STEPS: Array[String] = ["door", "stones", "curtains", "tea", "home", "done"]
## A stone's mark: nothing yet, "they all went round", or which ping (0 is the first).
const UNMARKED: int = -2
const TOO_FAR: int = -1
const STONES: int = 3
const NOOKS: int = 6
const PINGS_MAX: int = 8
const MS_MAX: int = 1000
const MISSES: Array[String] = ["round", "loud", "long", "shy", "twin"]
const WRONG_HOURS: float = 0.25
## How often one of the two honest stones hears the straight ping loudest.
const PLAIN_CHANCE: float = 0.25
const DAY_LINES: int = 5

const COZIES: Array[Color] = [Color("#b8413a"), Color("#4f8a5b"), Color("#d8a437")]
const BAD: String = "'second_state' has a bad echo book."
const ORDER: String = "'second_state' has an echo book out of order."


static func clean() -> Dictionary:
	return { "entered": false, "heard": [[], [], []], "marks": [UNMARKED, UNMARKED, UNMARKED], "looked": [],
		"miss": "", "miss_at": -1, "found": -1, "round": -1, "met": false, "home": false }


## The echo book in `second`, or a blank one: older saves have none.
static func of(second: Dictionary) -> Dictionary:
	var held: Variant = second.get(KEY)
	return held if held is Dictionary else clean()


static func _mine(farm: Node) -> Dictionary:
	return (farm.second_state as Dictionary).get_or_add(KEY, clean())


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func lines(key: String) -> Array[String]:
	var out: Array[String] = []
	out.assign(DataManager.get_value(TABLE, key, []))
	return out


static func open(farm: Node) -> bool:
	return (farm.quest_state as Dictionary).has(QUEST_ID)


static func step(state: Dictionary) -> String:
	if not bool(state.entered):
		return "door"
	if int(state.found) < 0:
		return "stones" if marked(state) < STONES else "curtains"
	if not bool(state.met):
		return "tea"
	return "done" if bool(state.home) else "home"


static func stage(second: Dictionary) -> String:
	return step(of(second))


static func marked(state: Dictionary) -> int:
	return (state.marks as Array).filter(func(mark: Variant) -> bool: return int(mark) != UNMARKED).size()


## Nana Bea is out of the cave and sitting by the ship.
static func by_ship(second: Dictionary) -> bool:
	return bool(of(second).met)


## Where the cave's mouth is, or Vector2.INF while nobody has found it.
static func mouth(second: Dictionary) -> Vector2:
	return NanaCase.cave_at(NanaCase.of(second))


# --- What the marks mean, for anybody ---------------------------------------------

## How far a stone's `peak`th ping says she is.
static func said_m(state: Dictionary, stone: int, peak: int) -> float:
	return SingingCave.meters_for(int(state.heard[stone][peak][0]))


## The curtains one ping points at.
static func lit_by(state: Dictionary, stone: int, peak: int) -> Array[int]:
	return SingingCave.points_at(stone, said_m(state, stone, peak)) if peak >= 0 else [] as Array[int]


## The stones whose mark points at `nook`.
static func fits(state: Dictionary, nook: int) -> Array[int]:
	var out: Array[int] = []
	for stone: int in STONES:
		if nook in lit_by(state, stone, int(state.marks[stone])):
			out.append(stone)
	return out


static func loudest(heard: Array) -> int:
	var best: int = 0
	for index: int in heard.size():
		if int(heard[index][1]) > int(heard[best][1]):
			best = index
	return best


# --- The secret (host only) -------------------------------------------------------

static func draw_secret(seed_value: int, empty: Array = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:singing_cave" % seed_value)
	var left: Array[int] = SingingCave.homes().filter(func(nook: int) -> bool: return nook not in empty)
	return { "home": left[rng.randi_range(0, left.size() - 1)], "salt": rng.randi_range(1, 1 << 30) }


static func _empty(state: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for nook: Variant in state.looked:
		out.append(int(nook))
	return out


static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	var all: Dictionary = SecondCase.ensure_secret(farm)
	var state: Dictionary = of(farm.second_state)
	var held: Variant = all.get(KEY)
	var found: int = int(state.found)
	var good: bool = held is Dictionary and (int(held.home) == found if found >= 0 \
			else int(held.home) in SingingCave.homes() and int(held.home) not in _empty(state))
	if not good:
		# Lost, or damaged: she is where she was found, or behind a curtain nobody has opened.
		var secret: Dictionary = draw_secret(ClaimCase.host_salted(farm.world_seed), _empty(state) if found < 0 else [])
		if found >= 0:
			secret.home = found
		all[KEY] = secret
	return all[KEY]


## What a stone hears: [ms after the blink, how loud out of 100], the first first.
static func peaks(secret: Dictionary, stone: int) -> Array:
	var home: int = int(secret.home)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:loud" % int(secret.salt))
	var shut: int = SingingCave.round_stone(home)
	var honest: Array = range(STONES).filter(func(at: int) -> bool: return at != shut)
	var plain: int = honest[rng.randi_range(0, honest.size() - 1)] if rng.randf() < PLAIN_CHANCE else -1
	rng.seed = hash("%d:stone:%d" % [int(secret.salt), stone])
	var out: Array = []
	for ms: int in SingingCave.arrivals(home, stone):
		out.append([ms, rng.randi_range(25, 75)])
	var first_echo: int = 0 if stone == shut else 1
	if first_echo == 1:
		out[0][1] = rng.randi_range(35, 60)
	out[0 if stone == plain else rng.randi_range(first_echo, out.size() - 1)][1] = rng.randi_range(90, 100)
	return out


static func _same(first: Array, second: Array) -> bool:
	if first.size() != second.size():
		return false
	for index: int in first.size():
		if int(first[index][0]) != int(second[index][0]) or int(first[index][1]) != int(second[index][1]):
			return false
	return true


## Host only: a damaged save can hold pings that aren't of where she is now. Then the stones
## are listened to again. Whether it did anything.
static func mend(farm: Node) -> bool:
	if FarmCommands.guest:
		return false
	var state: Dictionary = of(farm.second_state)
	if int(state.found) >= 0 or (state.heard as Array).all(func(heard: Array) -> bool: return heard.is_empty()):
		return false
	var secret: Dictionary = ensure_secret(farm)
	var good: bool = true
	for stone: int in STONES:
		var heard: Array = state.heard[stone]
		good = good and (heard.is_empty() or _same(heard, peaks(secret, stone)))
	if good:
		return false
	var blank: Dictionary = clean()
	for key: String in ["heard", "marks", "miss", "miss_at"]:
		state[key] = blank[key]
	farm.post_phone(line("again"))
	farm.second_changed.emit()
	return true


# --- Words ------------------------------------------------------------------------

static func stone_name(stone: int) -> String:
	return line("stone_%d" % stone)


static func nook_name(nook: int) -> String:
	return line("nook_%d" % nook)


static func nook_label(nook: int) -> String:
	return line("label_%d" % nook)


static func miss_line(state: Dictionary) -> String:
	if str(state.miss) == "":
		return ""
	return line("miss_" + str(state.miss)) % stone_name(int(state.miss_at))


## What is behind the last curtain that was wrong.
static func find_line(nook: int) -> String:
	return line("find_%d" % nook)


## What she says when she is found, a page at a time.
static func tea_pages(state: Dictionary) -> Array[String]:
	var out: Array[String] = lines("tea")
	var looks: int = (state.looked as Array).size()
	out.insert(1, line("tea_first") if looks == 0 else line("tea_after") % (line("one_wall") if looks == 1 else line("some_walls") % SP811.integer(looks)))
	out.insert(3, line("tea_fib") % stone_name(int(state.round)))
	return out


static func home_pages() -> Array[String]:
	return lines("home")


## What she says about her knitting today.
static func said_today(day: int) -> String:
	return line("day_%d" % posmod(day, DAY_LINES))


# --- Where things are used on the farm ----------------------------------------------

## What the use key does for somebody standing at `at`: { echo, at, verb }, or {}.
## `asked` is whether the quest is on.
static func use_at(second: Dictionary, asked: bool, at: Vector2) -> Dictionary:
	if not asked or not at.is_finite():
		return {}
	var way_in: Vector2 = mouth(second)
	if at.distance_to(way_in) <= MOUTH_REACH_M:
		return { "echo": "door", "at": way_in, "verb": line("verb_door") }
	var now: String = stage(second)
	if now in ["home", "done"] and at.distance_to(NANA_AT) <= REACH_M:
		return { "echo": "home" if now == "home" else "talk", "at": NANA_AT, "verb": line("verb_home" if now == "home" else "verb_talk") }
	return {}


## Where to walk to next on the farm, for the hint line: { name, at }, or {}.
static func next_spot(second: Dictionary) -> Dictionary:
	match stage(second):
		"done":
			return {}
		"home":
			return { "name": line("name_nana"), "at": NANA_AT }
	return { "name": line("name_cave"), "at": mouth(second) }


## "" when this player may chat with Nana Bea: she is home, and they stand by her.
static func talk_problem(farm: Node, who: String) -> String:
	if who == farm.MANAGER_ID or farm.robots.has(who):
		return line("players_only")
	if not open(farm) or stage(farm.second_state) != "done":
		return line("talk_later")
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	return "" if at.distance_to(NANA_AT) <= REACH_M else line("too_far_nana")


# --- What a player does -----------------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


static func _player_problem(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	mend(farm)
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	return "" if open(farm) else line("not_asked")


static func _outside_problem(farm: Node, who: String, where: Vector2, reach: float, far: String) -> String:
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	return "" if at.distance_to(where) <= reach else line(far)


## Whether `who` stands by `cell` inside the cave.
static func _inside_problem(farm: Node, who: String, cell: Vector2i) -> String:
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who, SingingCave.ID):
		return line("not_inside")
	var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
	var where: Vector3 = WalkArea.get_area(SingingCave.ID).cell_to_world(cell)
	return "" if Vector2(at.x, at.z).distance_to(Vector2(where.x, where.z)) <= INSIDE_REACH_M else line("too_far")


static func _changed(farm: Node) -> void:
	farm.second_changed.emit()
	if not FarmCommands.guest and QuestEngine.update(farm, farm.players_present(), true, {}, QUESTS):
		farm.quests_changed.emit()


## Through the mouth. Open for good once the quest is on.
static func enter(farm: Node, who: String) -> Dictionary:
	var why: String = _player_problem(farm, who)
	if why == "":
		why = _outside_problem(farm, who, mouth(farm.second_state), MOUTH_REACH_M, "too_far_door")
	if why != "":
		return _reply(false, why)
	farm._walkers().open_cave_door(who)
	if not bool(of(farm.second_state).entered):
		_mine(farm).entered = true
		_changed(farm)
	return _reply(true, line("enter"))


static func listen(farm: Node, stone: int, who: String) -> Dictionary:
	var why: String = _player_problem(farm, who)
	if why == "" and (stone < 0 or stone >= STONES):
		why = line("no_such_stone")
	if why == "":
		why = _inside_problem(farm, who, SingingCave.STONES[stone])
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	if step(state) not in ["stones", "curtains"]:
		return _reply(false, line("quiet_stone"))
	if (state.heard[stone] as Array).is_empty():
		state.heard[stone] = peaks(ensure_secret(farm), stone)
		_changed(farm)
	return _reply(true, line("heard"))


## Believe one ping, or none of them (TOO_FAR). A mark can be changed until she is found.
static func mark(farm: Node, stone: int, peak: int, who: String) -> Dictionary:
	var why: String = _player_problem(farm, who)
	if why == "" and (stone < 0 or stone >= STONES):
		why = line("no_such_stone")
	if why == "":
		why = _inside_problem(farm, who, SingingCave.STONES[stone])
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	if step(state) not in ["stones", "curtains"]:
		return _reply(false, line("quiet_stone"))
	var heard: Array = state.heard[stone]
	if heard.is_empty():
		return _reply(false, line("listen_first"))
	if peak < TOO_FAR or peak >= heard.size():
		return _reply(false, line("no_such_ping"))
	if int(state.marks[stone]) != peak:
		state.marks[stone] = peak
		if int(state.miss_at) == stone:
			state.miss = ""
			state.miss_at = -1
		_changed(farm)
	return _reply(true, line("marked_far") if peak == TOO_FAR else line("marked"))


## Why a wrong curtain was wrong, and at which stone: the mark that led there.
static func _why_wrong(state: Dictionary, home: int, nook: int) -> Array:
	var shut: int = SingingCave.round_stone(home)
	var led: Array[int] = fits(state, nook)
	if shut in led:
		return ["round", shut]
	for stone: int in led:
		var peak: int = int(state.marks[stone])
		if peak > 0:
			return ["loud" if peak == loudest(state.heard[stone]) else "long", stone]
	for stone: int in STONES:
		if stone != shut and int(state.marks[stone]) == TOO_FAR:
			return ["shy", stone]
	return ["twin", led[0]]


static func look(farm: Node, nook: int, who: String) -> Dictionary:
	var why: String = _player_problem(farm, who)
	if why == "" and (nook < 0 or nook >= NOOKS):
		why = line("no_such_nook")
	if why == "":
		why = _inside_problem(farm, who, SingingCave.front(nook))
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	var now: String = step(state)
	if now == "stones":
		return _reply(false, line("mark_first"))
	if now != "curtains":
		return _reply(false, line("done_already"))
	if nook in _empty(state):
		return _reply(false, find_line(nook))
	var led: Array[int] = fits(state, nook)
	if led.is_empty():
		return _reply(false, line("no_mark_fits"))
	var home: int = int(ensure_secret(farm).home)
	if nook == home:
		state.found = nook
		state.round = SingingCave.round_stone(nook)
		state.miss = ""
		state.miss_at = -1
		_changed(farm)
		return _reply(true, line("found"))
	var wrong: Array = _why_wrong(state, home, nook)
	state.looked.append(nook)
	state.miss = wrong[0]
	state.miss_at = wrong[1]
	GameClock.advance(WRONG_HOURS / GameClock.HOURS_PER_DAY)
	_changed(farm)
	return _reply(true, find_line(nook))


## Tea is drunk, and she comes out.
static func tea(farm: Node, who: String) -> Dictionary:
	var why: String = _player_problem(farm, who)
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	if step(state) != "tea":
		return _reply(false, line("done_already" if bool(state.met) else "not_yet"))
	why = _inside_problem(farm, who, SingingCave.front(int(state.found)))
	if why != "":
		return _reply(false, why)
	state.met = true
	_changed(farm)
	return _reply(true, line("tea_done"))


static func home(farm: Node, who: String) -> Dictionary:
	var why: String = _player_problem(farm, who)
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	if step(state) != "home":
		return _reply(false, line("done_already" if bool(state.home) else "not_yet"))
	why = _outside_problem(farm, who, NANA_AT, REACH_M, "too_far_nana")
	if why != "":
		return _reply(false, why)
	state.home = true
	_changed(farm)
	return _reply(true, line("home_done"))


# --- Saves ------------------------------------------------------------------------

static func _int_in(value: Variant, least: int, most: int) -> bool:
	return ClaimCase._num(value) and is_finite(float(value)) and float(value) == floorf(float(value)) and float(value) >= least and float(value) <= most


static func _heard_ok(raw: Variant) -> bool:
	if not raw is Array or (raw as Array).size() > PINGS_MAX or (raw as Array).size() == 1:
		return false
	var before: int = 0
	for row: Variant in raw:
		if not row is Array or (row as Array).size() != 2 or not _int_in(row[0], before + 1, MS_MAX) or not _int_in(row[1], 1, 100):
			return false
		before = int(row[0])
	return true


static func problem(raw: Variant) -> String:
	var blank: Dictionary = clean()
	if not raw is Dictionary or (raw as Dictionary).size() != blank.size():
		return BAD
	for key: String in blank:
		var value: Variant = (raw as Dictionary).get(key)
		if key == "miss_at" or key == "round":
			if not _int_in(value, -1, STONES - 1):
				return BAD
		elif key == "found":
			if not _int_in(value, -1, NOOKS - 1):
				return BAD
		elif typeof(value) != typeof(blank[key]):
			return BAD
	var state: Dictionary = raw
	if str(state.miss) not in [""] + MISSES or (state.heard as Array).size() != STONES or (state.marks as Array).size() != STONES:
		return BAD
	var any: bool = false
	for stone: int in STONES:
		if not _heard_ok(state.heard[stone]) or not _int_in(state.marks[stone], UNMARKED, PINGS_MAX - 1):
			return BAD
		var size: int = (state.heard[stone] as Array).size()
		any = any or size > 0
		if int(state.marks[stone]) >= size or size == 0 and int(state.marks[stone]) != UNMARKED:
			return ORDER
	var looked: Array[int] = []
	for nook: Variant in state.looked:
		if not _int_in(nook, 0, NOOKS - 1) or int(nook) in looked:
			return BAD
		looked.append(int(nook))
	var found: int = int(state.found)
	if not bool(state.entered) and (any or not looked.is_empty() or found >= 0):
		return ORDER
	if (str(state.miss) == "") != (int(state.miss_at) == -1) or str(state.miss) != "" and looked.is_empty():
		return ORDER
	if SingingCave.homes().all(func(nook: int) -> bool: return nook in looked):
		return ORDER  # she is behind one of them
	if found >= 0 and (found in looked or marked(state) < STONES or str(state.miss) != ""):
		return ORDER
	if (int(state.round) >= 0) != (found >= 0) or bool(state.met) and found < 0 or bool(state.home) and not bool(state.met):
		return ORDER
	return ""


static func secret_problem(raw: Variant) -> String:
	var bad: String = "'second_secret' has a bad echo book."
	if not raw is Dictionary or (raw as Dictionary).size() != 2:
		return bad
	var secret: Dictionary = raw
	return "" if _int_in(secret.get("home"), 0, NOOKS - 1) and _int_in(secret.get("salt"), 1, 1 << 30) else bad
