class_name RiverSpeedQuest
extends SideRules
## "How Fast Is the River?" (slice 1212): somebody rows a boat down the West River and back up between two
## posts, one pull a second, and somebody else stands on the bank with the stopwatch. Both runs together
## give the speed of the boat and the speed of the river. Alone, Rick takes the part that nobody has.
##
## Numbers below zero are never answers. They are the START, LEFT, THERE, HELD and RICK_ROWS deeds, minus
## TIMED and the tenths of a second on a stopwatch, or minus LAP and the tenths of a ride for fun.
## None of them costs time. `wait_until` holds the day, with its fraction, when the run on the river began.
## Nobody waits for it: everybody's picture of the boat goes by it.

const ID := "how_fast_is_the_river"
const START := -1.0
const RICK_ROWS := -2.0
const LEFT := -3.0
const THERE := -4.0
const HELD := -5.0
const TIMED: int = 1000
const LAP: int = 3000
const MOST_TENTHS: int = 999
const RIGHT := 0.0
## Bits of `found`: the wrong answers on this page.
const SLIPS: Array[int] = [2, 4]
const ASKING: Array[String] = ["sums", "why"]
const RUNS: Array[String] = ["down", "up", "hold", "done"]
const NEXT: Dictionary[String, String] = {"down": "up", "up": "sums", "sums": "why", "why": "hold", "hold": "told"}
## While there is rowing to do, `value` counts the runs, and is odd when Rick rows. After the quest it holds
## the best time in tenths, whose it is, and the count of the rides, each in its own place.
const COUNTS: int = 8
const PLAYERS: int = 100
## Where the boat is taken, and where the stopwatch and the board for the best time stand.
const LANDING := Vector2(-40.7, 14.9)
const STAND := Vector2(-53.0, 32.6)
const BOARD := Vector2(-55.4, 34.4)
const REACH_M: float = 2.2
const LAG_M: float = 1.0  # A guest's last pose is a little old.
const LATE_S: float = 5.0  # How long after a run its end may still come in.
const NIGHT_S: float = 30.0  # No boat goes out this shortly before a morning that waits.

## The two speeds that this player is trying out on Rick's page, the boat's and the river's, in tenths.
static var tried := Vector2i(30, 0)
static var _line: PackedVector3Array = []  # x, z and half the width, and how far down the river in _far.
static var _far: PackedFloat32Array = []


func stages() -> Array[String]:
	return ["down", "up", "sums", "why", "hold", "told", "done"]


func costs(value: float) -> bool:
	return value >= 0.0


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "river_speed_tuning")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func row_of(farm: Node) -> Dictionary:
	return farm.side_state.get(ID, SideCase.EMPTY)


## Whether the boat lies at the landing for somebody to take.
static func has_boat(farm: Node) -> bool:
	var row: Dictionary = row_of(farm)
	return row.stage == "done" or (offered(farm) and row.stage in RUNS)


# --- The river and the boat -----------------------------------------------------

static func river_ms() -> float:
	return tune().river_ms


## How fast the boat goes past the bank: with the river, or against it.
static func down_ms() -> float:
	return tune().boat_ms + tune().river_ms


static func up_ms() -> float:
	return tune().boat_ms - tune().river_ms


static func course_m() -> float:
	return tune().post_2_m - tune().post_1_m


## What a good stopwatch shows from post to post.
static func post_s(at_stage: String) -> float:
	return course_m() / (up_ms() if at_stage == "up" else down_ms())


## When the boat passes the first of the two posts, counted from the start of the run.
static func first_post_s(at_stage: String) -> float:
	return tune().ready_s + ((tune().end_m - tune().post_2_m) / up_ms() if at_stage == "up" else (tune().post_1_m - tune().moor_m) / down_ms())


## How long a run takes, from the start to where the boat comes to rest.
static func run_s(at_stage: String) -> float:
	match at_stage:
		"down": return tune().ready_s + (tune().end_m - tune().moor_m) / down_ms()
		"up": return tune().ready_s + (tune().end_m - tune().moor_m) / up_ms()
		"hold": return tune().hold_run_s
	return tune().ride_s


## Where the boat is after so many seconds of a run, in meters down the river.
static func at_m(at_stage: String, seconds: float) -> float:
	var t: float = seconds - tune().ready_s
	match at_stage:
		"down": return clampf(tune().moor_m + maxf(t, 0.0) * down_ms(), tune().moor_m, tune().end_m)
		"up": return clampf(tune().end_m - maxf(t, 0.0) * up_ms(), tune().moor_m, tune().end_m)
		"hold": return tune().post_1_m
	# A friend out for fun is shown going down and back at an easy pace.
	var gone: float = fposmod(seconds, post_s("down") + post_s("up"))
	return tune().post_1_m + gone * down_ms() if gone < post_s("down") else tune().post_2_m - (gone - post_s("down")) * up_ms()


## Which way the bow points: 1 down the river, -1 up.
static func heading(at_stage: String, seconds: float) -> int:
	return -1 if at_stage in ["up", "hold"] or (at_stage == "done" and fposmod(seconds, post_s("down") + post_s("up")) >= post_s("down")) else 1


## How far the run has come, by the farm's clock, or INF when nobody is rowing.
static func under_way_s(row: Dictionary) -> float:
	if row.wait_until <= 0.0 or row.stage not in RUNS:
		return INF
	var out: float = (GameClock.elapsed_days - row.wait_until) * GameClock.seconds_per_day
	return out if out >= 0.0 and out < run_s(row.stage) + LATE_S else INF


static func rick_rows(row: Dictionary) -> bool:
	return row.stage != "done" and bool(int(row.value) % 2)


## The run's number, so that everybody sees when a new one begins.
static func count(row: Dictionary) -> int:
	return int(row.value) % COUNTS


## The middle of the river this far down it, with half its width as the third number.
static func river(meters: float) -> Vector3:
	if _line.is_empty():
		for point: Vector3 in WestRiver.line_points():
			if point.y >= 7.5:
				_far.append(0.0 if _line.is_empty() else _far[-1] + Vector2(point.x, point.y).distance_to(Vector2(_line[-1].x, _line[-1].y)))
				_line.append(point)
	var i: int = clampi(_far.bsearch(meters) - 1, 0, _line.size() - 2)
	return _line[i].lerp(_line[i + 1], (meters - _far[i]) / (_far[i + 1] - _far[i]))


static func river_at(meters: float) -> Vector2:
	var at: Vector3 = river(meters)
	return Vector2(at.x, at.y)


## Straight down the river there.
static func flow(meters: float) -> Vector2:
	return (river_at(meters + 0.6) - river_at(meters - 0.6)).normalized()


# --- The best time ---------------------------------------------------------------

## The best time on the board and who has it, or Rick's.
static func best(row: Dictionary) -> Dictionary:
	var packed: int = int(row.value) / COUNTS if row.stage == "done" else 0
	if packed < PLAYERS:
		return {"s": float(tune().rick_s), "who": ""}
	return {"s": packed / PLAYERS / 10.0, "who": "player_%d" % (packed % PLAYERS)}


static func best_name(row: Dictionary) -> String:
	var who: String = best(row).who
	return "Rick" if who == "" else CoopUI.player_name(who)


static func seconds_text(seconds: float) -> String:
	return SP811.number(seconds, 1)


# --- The rules -------------------------------------------------------------------

static func is_near(farm: Node, who: String, spots: Array, reach: float) -> bool:
	var walkers: Node = farm._walkers()
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if not foot.is_finite() or farm.place_of(who) != ZonePresence.FARM or walkers.is_in_area(who) or walkers.is_riding(who) \
			or farm.is_camping(who) or farm._in_transit.has(who):
		return false
	return spots.any(func(spot: Vector2) -> bool: return foot.distance_to(spot) <= reach)


func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not (offered(farm) or at_stage == "done"):
		return no
	var row: Dictionary = farm.side_state[ID]
	if act == "step":
		return "" if arg == {"": "talk", "told": "serve"}.get(at_stage) and is_near(farm, who, [DownstreamCase.RILL_AT], DownstreamCase.TALK_M + LAG_M) else no
	if act != "answer":
		return no
	if arg < 0.0:
		# Whoever rows can hand the boat back from anywhere, also after a save from the middle of a run.
		if arg == LEFT and row.by == who:
			return _deed_problem(farm, row, who, arg)
		if at_stage not in RUNS or not is_near(farm, who, [LANDING, STAND], REACH_M + LAG_M):
			return no
		return _deed_problem(farm, row, who, arg)
	if at_stage not in ASKING or not is_near(farm, who, [DownstreamCase.RILL_AT], DownstreamCase.TALK_M + LAG_M):
		return no
	if at_stage == "why" and arg not in [RIGHT, 1.0, 2.0]:
		return no
	if at_stage == "sums" and (arg != floorf(arg) or int(arg) / 100 > int(tune().most_boat) or int(arg) % 100 > int(tune().most_river)):
		return no
	var slip: int = _slip(at_stage, arg)
	return line(_hint(at_stage, slip)) if slip >= 0 and row.found & SLIPS[slip] else ""


## What stands in the way of a deed on the river, or "".
static func _deed_problem(farm: Node, row: Dictionary, who: String, arg: float) -> String:
	var no := SideCase.words("refused")
	var gone: float = under_way_s(row)
	if arg in [START, RICK_ROWS]:
		if arg == RICK_ROWS and row.stage == "done":
			return no
		# Late at night the day can wait for somebody who isn't in bed, and the boat's clock with it.
		if GameClock.waits_within(NIGHT_S / GameClock.seconds_per_day):
			return line("too_late")
		# A friend who left the farm in the middle of a run keeps nobody from the boat.
		return "" if gone == INF or row.by not in farm.players_present() else line("busy")
	if gone == INF:
		return line("run_over")
	# Only who rows says where the boat is. When Rick rows, that is whoever asked him.
	var rows: bool = row.by == who
	if arg == LEFT:
		return "" if rows else no
	if arg == THERE:
		return "" if rows and row.stage in ["down", "up"] and gone >= run_s(row.stage) - 0.5 else no
	if arg == HELD:
		return "" if rows and row.stage == "hold" and gone >= tune().hold_s - 0.5 else no
	var tenths: int = int(-arg) % 1000
	if arg != floorf(arg) or tenths < 1:
		return no
	if int(-arg) / 1000 == TIMED / 1000:
		return "" if row.stage in ["down", "up"] and gone >= tenths / 10.0 - 0.5 and gone >= first_post_s(row.stage) else no
	return "" if int(-arg) / 1000 == LAP / 1000 and rows and row.stage == "done" and tenths >= tune().least_tenths and gone >= tenths / 10.0 - 0.5 else no


func step(_farm: Node, row: Dictionary, _action: String) -> Dictionary:
	row.stage = "down" if row.stage == "" else "done"
	row.found = 0
	row.value = 0.0
	row.wait_until = 0.0
	return {"row": row, "line": card(row).lines[0]}


## Which slip an answer is, or -1 for the right one.
static func _slip(at_stage: String, value: float) -> int:
	if at_stage == "why":
		return int(value) - 1
	var speeds := Vector2(int(value) / 100, int(value) % 100) / 10.0
	return -1 if fits("down", speeds) and fits("up", speeds) else 0 if not fits("down", speeds) else 1


static func _hint(at_stage: String, slip: int) -> String:
	return "%s_wrong_%d" % [at_stage, slip + 1]


## How long the run would take with these two speeds, the boat's and the river's, or INF if it never gets there.
static func would_take_s(at_stage: String, speeds: Vector2) -> float:
	var ms: float = speeds.x - speeds.y if at_stage == "up" else speeds.x + speeds.y
	return course_m() / ms if ms > 0.05 else INF


static func fits(at_stage: String, speeds: Vector2) -> bool:
	return absf(would_take_s(at_stage, speeds) - post_s(at_stage)) <= tune().fits_s


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var out: Dictionary = {"right": true, "found": row.found, "value": row.value, "stage": row.stage, "line": "", "wait_until": 0.0}
	if value >= 0.0:
		var slip: int = _slip(row.stage, value)
		if slip >= 0:
			return {"right": false, "line": "", "hint": line(_hint(row.stage, slip)), "hint_bit": SLIPS[slip], "value": row.value}
		_next(row, out, line("right_" + row.stage))
	elif value in [START, RICK_ROWS]:
		out.wait_until = GameClock.elapsed_days
		out.line = line("off")
		if row.stage == "done":
			out.value = float(int(row.value) - count(row) + (count(row) + 1) % COUNTS)
		else:
			out.value = float((count(row) - count(row) % 2 + 2 + int(value == RICK_ROWS)) % COUNTS)
	elif value == LEFT:
		out.line = line("back")
	elif value == THERE:
		_next(row, out, line("rick_timed", {"n": SP811.integer(roundi(post_s(row.stage)))}))
	elif value == HELD:
		_next(row, out, line("held"))
	elif -value >= LAP:
		_lap(row, int(-value) - LAP, out)
	else:
		_timed(row, (-value - TIMED) / 10.0, out)
	return out


static func _next(row: Dictionary, out: Dictionary, words: String) -> void:
	out.stage = NEXT[row.stage]
	out.value = 0.0
	out.found = 0
	out.line = words


## Somebody on the bank stopped the watch. A time that is off ends the run, or Rick's would count after all.
static func _timed(row: Dictionary, seconds: float, out: Dictionary) -> void:
	var good: float = post_s(row.stage)
	if absf(seconds - good) <= tune().watch_off_s:
		_next(row, out, line("timed", {"s": seconds_text(seconds), "n": SP811.integer(roundi(good))}))
	else:
		out.line = line("timed_short" if seconds < good else "timed_long", {"s": seconds_text(seconds)})


static func _lap(row: Dictionary, tenths: int, out: Dictionary) -> void:
	var old: float = best(row).s
	out.wait_until = row.wait_until  # The boat stays out.
	var with: Dictionary = {"s": seconds_text(tenths / 10.0), "best": seconds_text(old), "who": best_name(row)}
	out.line = line("lap", with)
	if tenths / 10.0 < old - 0.01:
		var number: int = clampi(row.by.get_slice("_", 1).to_int(), 0, PLAYERS - 1)
		out.value = float((tenths * PLAYERS + number) * COUNTS + count(row))
		out.line = line("lap_best", with)


## What Rick's panel says about the river, or "". It is right once the boat has stayed in one place.
static func screen_line(farm: Node) -> String:
	if not farm.quest_state.has(ID):
		return ""
	var right: bool = row_of(farm).stage in ["told", "done"]
	return line("screen", {"v": seconds_text(tune().river_ms if right else tune().panel_ms)})


# --- Rick's page -----------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step", "cost": row.stage in ASKING}
	match row.stage:
		"":
			page.lines = [line("intro"), line("leaf")]
			page.choices = {"talk": line("start")}
		"down":
			page.lines = [line("down"), line("who"), line("where")]
		"up":
			page.lines = [line("up"), line("who"), line("where")]
		"sums":
			page.lines = [line("both"), line("question_sums")]
			page.choices[float(tried.x * 100 + tried.y)] = line("answer_sums")
		"why":
			page.lines = [line("shortcut"), line("question_why")]
			for pick: int in tune().order_why:
				if pick == 0 or not row.found & SLIPS[pick - 1]:
					page.choices[float(pick)] = line("why_pick_%d" % pick)
		"hold":
			page.lines = [line("hold"), line("hold_how"), line("where")]
		"told":
			page.lines = [line("panel"), line("mistake"), line("stays")]
			page.choices = {"serve": line("say")}
		"done":
			page.lines = [line("thanks")]
	if page.cost:
		page.action = &"side_answer"
		# A wrong answer leaves its reason on the page.
		for i: int in SLIPS.size():
			if row.found & SLIPS[i]:
				page.explanation = line(_hint(row.stage, i))
				page.lines.append(page.explanation)
	return page


## Rick's page, when this quest has something to say. Talking about other things stays one press away.
static func open_rick(from: Node) -> bool:
	var row: Dictionary = row_of(GameState)
	if not offered(GameState) or GameState.npc_reach_problem("rill", GameState.local_player_id) != "":
		return false
	if row.stage == "done" or QuestsUI.other_panel_open(from.get_tree()):
		return false
	var page := preload("res://scripts/ui/river_page.gd").new()
	page.from = from
	from.add_child(page)
	return true


static func nudge(boat: int, river_by: int) -> void:
	tried = (tried + Vector2i(boat, river_by)).clamp(Vector2i.ZERO, Vector2i(tune().most_boat, tune().most_river))


static func chat(page: Node, from: Node) -> void:
	page.tree_exited.connect(_talk.bind(from), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	page.queue_free()


static func _talk(from: Variant) -> void:
	if is_instance_valid(from) and from.is_inside_tree() and not QuestsUI.other_panel_open(from.get_tree()):
		ConversationUI.open_for(from, "rill")
