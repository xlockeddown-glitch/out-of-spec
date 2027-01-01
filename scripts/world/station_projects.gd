class_name StationProjects
extends RefCounted
## Station projects: the players fix up one old place together. The rules; the host decides all of it.
##
## `GameState.station_projects` is saved, inside gem_state (KEY): {} or {"open": id or "", "stage": 0 to 2, "brought": {item: n},
## "done": {id: day}, "day": n, "today": {id: [who]}}. `today` is for `day` only.
## `GameState.project_hold` is for this visit only: {"id", "stage", "by", "at"}, the player who holds one
## end now. A friend takes the other end, or after a few seconds a prop does.
##
## A stage may end with another kind of work (its "act"), and then the hold also has "work" and "mate":
##  pegs: four pegs to knock in, one at each corner. "work" is the knocks each has had.
##  pump: a bellows to keep the fire in the green. "work" is [the heat at "at", ms spent in the green so far];
##        the "mate" holds the damper, and the fire cools more slowly.

## Its place in `gem_state`, where it is saved and synced, for the list of saved fields may not grow.
const KEY: String = "station_projects"
const TABLE: StringName = &"station_projects"
const FOOTBRIDGE: String = "footbridge"
const LAMP_LINE: String = "lamp_line"
const KETTLE_ROOM: String = "kettle_room"
const PICNIC_SPOT: String = "picnic_spot"
const LIFT: String = "lift"
const PEGS: String = "pegs"
const PUMP: String = "pump"
const PARTS: Array[String] = ["open", "stage", "brought", "done", "day", "today"]


static func ids() -> Array[String]:
	var out: Array[String] = []
	for id: Variant in DataManager.get_ids(TABLE, "projects"):
		out.append(str(id))
	return out


static func row(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, StringName(id), "projects")


static func word(key: String) -> String:
	return str(DataManager.get_value(TABLE, "words", {})[key])


static func number(part: String, key: String) -> float:
	return float(DataManager.get_value(TABLE, part, {})[key])


static func item(id: String) -> Dictionary:
	return DataManager.get_value(TABLE, "items", {}).get(id, {})


static func board_at() -> Vector2:
	return _spot(DataManager.get_value(TABLE, "board", {})["at"])


## Where the work on `id` is, or where its small daily thing is once it is `done`.
## The canyon has more than one outline, so the picnic spot counts from that outline's own open corner.
static func site_at(id: String, done: bool = false) -> Vector2:
	var at: Vector2 = _spot(row(id)["daily"]["at"] if done else row(id)["at"])
	return at + VallesDepth.picnic_at() if id == PICNIC_SPOT else at


static func _spot(at: Array) -> Vector2:
	return Vector2(at[0], at[1])


static func stages(id: String) -> Array:
	return row(id).get("stages", [])


static func needs(id: String, stage: int) -> Array:
	return stages(id)[stage]["needs"]


## The work that ends `stage`: LIFT, PEGS or PUMP.
static func act(id: String, stage: int) -> String:
	return stages(id)[stage].get("act", LIFT)


## The act of the stage that is open now.
static func act_now(farm: Node) -> String:
	return act(open_id(farm), int(kept(farm).stage))


# --- What is kept -----------------------------------------------------------------

static func fresh() -> Dictionary:
	return {"open": "", "stage": 0, "brought": {}, "done": {}, "day": 0, "today": {}}


static func kept(farm: Node) -> Dictionary:
	return fresh() if farm.station_projects.is_empty() else farm.station_projects


static func open_id(farm: Node) -> String:
	return kept(farm).open


static func is_done(farm: Node, id: String) -> bool:
	return kept(farm).done.has(id)


## How many stages of `id` are finished, 0 to 3. Its place is drawn from this.
static func built(farm: Node, id: String) -> int:
	return built_in(farm.station_projects, id)


static func built_in(state: Dictionary, id: String) -> int:
	if state.get("done", {}).has(id):
		return stages(id).size()
	return int(state.stage) if state.get("open", "") == id else 0


static func brought(farm: Node, item_id: String) -> int:
	return int(kept(farm).brought.get(item_id, 0))


## What the open stage still needs: [{"item", "n"}].
static func missing(farm: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var now: Dictionary = kept(farm)
	if now.open == "":
		return out
	for need: Dictionary in needs(now.open, int(now.stage)):
		var left: int = int(need.n) - brought(farm, need.item)
		if left > 0:
			out.append({"item": need.item, "n": left})
	return out


static func missing_text(farm: Node) -> String:
	var out: PackedStringArray = []
	for need: Dictionary in missing(farm):
		out.append("%s %s" % [SP811.integer(need.n), item(need.item)["one"] if need.n == 1 else _plain(need.item)])
	return " and ".join(out)


static func _plain(item_id: String) -> String:
	var called: String = item(item_id)["name"]
	return called if item(item_id)["from"] == "the fields" else called.to_lower()


## Who has been at `id`'s daily thing today, in the order they came.
static func today(farm: Node, id: String) -> Array:
	var now: Dictionary = kept(farm)
	return now.today.get(id, []) if int(now.day) == GameClock.get_day_index() else []


static func saved_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "is not a table"
	if raw.is_empty():
		return ""
	if raw.size() != PARTS.size() or not raw.has_all(PARTS) or not raw.open is String or not _whole(raw.stage, 0, 2) \
			or not raw.brought is Dictionary or not raw.done is Dictionary or not _whole(raw.day, 0, 1 << 30) or not raw.today is Dictionary:
		return "has the wrong parts"
	for id: Variant in raw.brought:
		if not id is String or not _whole(raw.brought[id], 0, 100000):
			return "has a bad delivery"
	for id: Variant in raw.done:
		if not id is String or not _whole(raw.done[id], 0, 1 << 30):
			return "has a bad finished project"
	for id: Variant in raw.today:
		if not id is String or not raw.today[id] is Array or not raw.today[id].all(func(who: Variant) -> bool: return who is String):
			return "has a bad list for today"
	return ""


static func _whole(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value == floorf(value) and value >= low and value <= high


## A save that passed saved_problem, with whole numbers, and without what this version doesn't know.
static func clean(raw: Dictionary) -> Dictionary:
	if raw.is_empty():
		return {}
	var known: Array[String] = ids()
	var out: Dictionary = fresh()
	out.day = int(raw.day)
	for id: String in raw.done:
		if id in known:
			out.done[id] = int(raw.done[id])
	for id: String in raw.today:
		if id in known:
			out.today[id] = raw.today[id].duplicate()
	if raw.open in known and not out.done.has(raw.open):
		out.open = raw.open
		out.stage = int(raw.stage)
		for need: Dictionary in needs(out.open, out.stage):
			var n: int = mini(int(raw.brought.get(need.item, 0)), int(need.n))
			if n > 0:
				out.brought[need.item] = n
	return out


static func hold_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "is not a table"
	if raw.is_empty():
		return ""
	if not raw.get("id") is String or raw.id not in ids() or not _whole(raw.get("stage"), 0, 2) \
			or not raw.get("by") is String or not _whole(raw.get("at"), 0, 1 << 52):
		return "has the wrong parts"
	var kind: String = act(raw.id, int(raw.stage))
	if raw.size() != (4 if kind == LIFT else 6):
		return "has the wrong parts"
	if kind == LIFT:
		return ""
	var work: Variant = raw.get("work")
	if not raw.get("mate") is String or not work is Array:
		return "has no work in it"
	if kind == PEGS:
		return "" if work.size() == peg_spots().size() and work.all(func(n: Variant) -> bool: return _whole(n, 0, int(number(PEGS, "knocks")))) else "has bad pegs"
	if work.size() != 2 or not (work[0] is float or work[0] is int) or not is_finite(work[0]) or work[0] < 0.0 or work[0] > 100.0 or not _whole(work[1], 0, 1 << 20):
		return "has a bad fire"
	return ""


## A player who left the farm for good comes off today's lists.
static func forget(farm: Node, who: String) -> bool:
	var now: Dictionary = farm.station_projects.duplicate(true)
	for id: String in now.get("today", {}):
		now.today[id].erase(who)
	if now == farm.station_projects:
		return false
	farm.station_projects = now
	return true


# --- Where the players are --------------------------------------------------------

static func by_board(farm: Node, who: String) -> bool:
	return _on_foot_near(farm, who, board_at(), number("board", "reach_m"))


static func by_site(farm: Node, who: String, id: String, slack_m: float = 0.0) -> bool:
	var at: Vector2 = site_at(id, is_done(farm, id))
	var reach: float = number("hold", "reach_m") + slack_m
	var zone: String = row(id)["zone"]
	if zone == ZonePresence.FARM:
		return _on_foot_near(farm, who, at, reach)
	var stands: Variant = _in_zone(farm, who, zone)
	if stands == null:
		return false
	return stands.distance_to(at) <= (reach if is_flown_to(zone) else maxf(reach, ZoneDepth.REACH_M) + slack_m) + _late_step_m(farm, who)


## Whether people get to `zone` by shuttle and walk about there.
static func is_flown_to(zone: String) -> bool:
	return zone in Shuttle.MOONS or zone in Shuttle.HAULS


## On the host a friend's last step may arrive after the press. The friend's own screen keeps the plain reach.
static func _late_step_m(farm: Node, who: String) -> float:
	return 0.0 if FarmCommands.guest or who == farm.local_player_id else CoopWalkers.AREA_SLACK_M


## Where `who` is in `zone`, away from the farm, or null when they aren't up and about there.
static func _in_zone(farm: Node, who: String, zone: String) -> Variant:
	if farm.place_of(who) != zone or farm.depth_of(who) != 0:
		return null
	if not is_flown_to(zone):
		var actor: Variant = farm.tunnel_actor(who) if farm.rover_depth == 0 else null
		return null if actor == null else Vector2(actor.x, actor.z)
	# A hub out there: everybody is on foot, and a flight that is over has taken them home.
	var walkers: Node = farm._walkers()
	var trip: Dictionary = farm.shuttle_trips.get(who, {})
	if walkers.is_riding(who) or trip.get("moon") != zone or trip.get("ends_at", 0.0) <= GameClock.elapsed_days:
		return null
	var mine: bool = who == farm.local_player_id and walkers.my_room.get("moon", "") == zone
	var pose: Array = walkers.my_room.pose if mine else walkers.moon_poses(zone).get(who, [])
	if not walkers.is_pose(pose):
		return null
	var at: Vector3 = walkers.spot(pose)
	return Vector2(at.x, at.z)


static func _on_foot_near(farm: Node, who: String, at: Vector2, reach: float) -> bool:
	var walkers: Node = farm._walkers()
	return farm.place_of(who) == ZonePresence.FARM and walkers.is_out_on_farm(who) and not walkers.is_in_area(who) \
		and not walkers.is_riding(who) and who not in farm._beds().in_bed and ClaimCase.foot_of(farm, who).distance_to(at) <= reach


## Everyone playing on this farm now.
static func here(farm: Node) -> Array[String]:
	var out: Array[String] = [farm.local_player_id]
	var session: Node = farm._walkers().session
	if session != null:
		for who: String in session.players:
			if who not in out:
				out.append(who)
	return out


# --- The board --------------------------------------------------------------------

## Why `id` can't be started now, or "".
static func start_problem(farm: Node, id: String) -> String:
	if id not in ids() or is_done(farm, id):
		return word("late")
	if open_id(farm) != "":
		return word("one_open")
	var zone: String = row(id)["needs_zone"]
	if is_flown_to(zone):
		return "" if farm.has_reached(zone) else word("not_been") % row(id)["needs_name"]
	if zone != "" and not farm.zones_unlocked.has(zone):
		return word("closed") % row(id)["needs_name"]
	return ""


## Host: `who` picks `id` at the board.
static func start(farm: Node, who: String, id: String) -> String:
	if FarmCommands.guest or not by_board(farm, who):
		return word("far_board")
	var problem: String = start_problem(farm, id)
	if problem != "":
		return problem
	var now: Dictionary = kept(farm).duplicate(true)
	now.open = id
	now.stage = 0
	now.brought = {}
	_keep(farm, now)
	farm.post_phone(word("started") % row(id)["name"])
	return ""


## How many of `item_id` the farm can give now.
static func stock(farm: Node, item_id: String) -> int:
	match item_id:
		"stone":
			return farm.stone
		"crystal_ore":
			return farm.crystal_ore
		"silk":
			return farm.optical_silk_spools
		"ice_core":
			return farm.ice_cores_held
	return farm.harvest_bin.reduce(func(sum: int, entry: Dictionary) -> int: return sum + int(is_loose(entry, item_id)), 0)


## A gift, or a crop already sold ahead, stays in the bin.
static func is_loose(entry: Dictionary, crop_id: String) -> bool:
	return str(entry.crop_id) == crop_id and not entry.has("gift_id") and int(entry.get("advance", 0)) == 0


## How many a press brings: what is still needed, or all the farm has.
static func can_bring(farm: Node, item_id: String) -> int:
	for need: Dictionary in missing(farm):
		if need.item == item_id:
			return mini(need.n, stock(farm, item_id))
	return 0


## Host: brings what the farm has of `item_id`. `seen` is how many were at the board on the presser's page,
## so a second press, or a friend's at the same moment, doesn't bring more.
static func bring(farm: Node, who: String, id: String, stage: int, item_id: String, seen: int) -> String:
	if FarmCommands.guest or not by_board(farm, who):
		return word("far_board")
	var now: Dictionary = kept(farm)
	if now.open != id or int(now.stage) != stage:
		return word("late")
	if seen != brought(farm, item_id) or not missing(farm).any(func(need: Dictionary) -> bool: return need.item == item_id):
		return word("changed")
	var n: int = can_bring(farm, item_id)
	if n <= 0:
		return word("short")
	_take(farm, item_id, n)
	now = now.duplicate(true)
	now.brought[item_id] = seen + n
	_keep(farm, now)
	return ""


static func _take(farm: Node, item_id: String, n: int) -> void:
	match item_id:
		"stone":
			farm.stone -= n
			farm.stone_changed.emit()
		"crystal_ore":
			farm.take_project_ore(n)
		"silk":
			farm.take_project_silk(n)
		"ice_core":
			farm.take_project_ice(n)
		_:
			farm.take_project_crops(item_id, n)


# --- The two ends -----------------------------------------------------------------

## Whether the open stage has everything and waits for its last act at `id`.
static func is_ready(farm: Node, id: String) -> bool:
	return open_id(farm) == id and missing(farm).is_empty()


## Host: `who` takes an end. The first one holds; the second one finishes the stage. Where the stage ends with
## other work, this is one knock on a peg, one push on the bellows, or a hand on the damper.
static func hold(farm: Node, who: String, id: String, stage: int, now_ms: int) -> String:
	if FarmCommands.guest or id not in ids() or not by_site(farm, who, id):
		return word("far_site")
	var now: Dictionary = kept(farm)
	if now.open != id or int(now.stage) != stage:
		return word("late")
	if not missing(farm).is_empty():
		return word("still") % missing_text(farm)
	var held: Dictionary = farm.project_hold
	if held.get("id", "") != id or int(held.get("stage", -1)) != stage:
		held = {}
	match act(id, stage):
		PEGS:
			return _knock(farm, who, held, now_ms)
		PUMP:
			return _push(farm, who, held, now_ms)
	if held.is_empty() or not _still_holds(farm, held):
		_set_hold(farm, {"id": id, "stage": stage, "by": who, "at": now_ms})
		return ""
	if held.by == who:
		return word("held")
	_finish_stage(farm, [held.by, who])
	return ""


static func _set_hold(farm: Node, held: Dictionary) -> void:
	farm.project_hold = held
	farm.project_hold_changed.emit()


static func _still_holds(farm: Node, held: Dictionary, who: String = held.by) -> bool:
	return who in here(farm) and by_site(farm, who, held.id, number("hold", "slack_m"))


## Host, every frame: lets go for a player who walked off or left, and sets the prop once the wait is over.
static func tidy(farm: Node, now_ms: int) -> void:
	var held: Dictionary = farm.project_hold
	if held.is_empty():
		return
	if not is_ready(farm, held.id) or int(kept(farm).stage) != int(held.stage):
		_set_hold(farm, {})
		return
	match act(held.id, int(held.stage)):
		PEGS:
			return  # A peg that is in stays in, whoever walks off.
		PUMP:
			_tend(farm, held, now_ms)
			return
	if not _still_holds(farm, held):
		let_go(farm, held.by)
	elif now_ms - int(held.at) >= number("hold", "alone_s") * 1000.0:
		_finish_stage(farm, [held.by])


static func let_go(farm: Node, who: String) -> void:
	var held: Dictionary = farm.project_hold
	if held.is_empty() or who not in [held.by, held.get("mate", "")]:
		return
	var kind: String = act(held.id, int(held.stage))
	if kind == PEGS:
		return
	if kind == PUMP and held.mate != "":
		# The one who stays keeps the fire.
		held = held.duplicate()
		held.by = held.mate if held.by == who else held.by
		held.mate = ""
		_set_hold(farm, held)
		return
	_set_hold(farm, {})


# --- The pegs ---------------------------------------------------------------------

## Where the four pegs are, counted from the site.
static func peg_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for at: Array in DataManager.get_value(TABLE, PEGS, {})["at"]:
		out.append(_spot(at))
	return out


## How many knocks each peg at `id` has had.
static func knocks(farm: Node, id: String) -> Array:
	var none: Array = []
	none.resize(peg_spots().size())
	none.fill(0)
	return farm.project_hold.get("work", none) if farm.project_hold.get("id", "") == id else none


static func pegs_in(farm: Node, id: String) -> int:
	return knocks(farm, id).count(int(number(PEGS, "knocks")))


## The nearest peg that `who` can reach and that isn't in yet, or -1.
static func peg_by(farm: Node, who: String, id: String) -> int:
	var stands: Variant = _in_zone(farm, who, row(id)["zone"])
	if stands == null:
		return -1
	var out: int = -1
	var best: float = number(PEGS, "reach_m") + _late_step_m(farm, who)
	var had: Array = knocks(farm, id)
	var spots: Array[Vector2] = peg_spots()
	for i: int in spots.size():
		var away: float = stands.distance_to(site_at(id) + spots[i])
		if int(had[i]) < int(number(PEGS, "knocks")) and away <= best:
			best = away
			out = i
	return out


static func _knock(farm: Node, who: String, held: Dictionary, now_ms: int) -> String:
	var id: String = open_id(farm)
	var peg: int = peg_by(farm, who, id)
	if peg < 0:
		return word("peg_far")
	var next: Dictionary = {"id": id, "stage": int(kept(farm).stage), "by": held.get("by", who), "at": now_ms,
		"work": knocks(farm, id).duplicate(), "mate": held.get("mate", "")}
	next.work[peg] = int(next.work[peg]) + 1
	if who != next.by:
		next.mate = who
	if next.work.all(func(n: int) -> bool: return n >= int(number(PEGS, "knocks"))):
		_finish_stage(farm, [next.by, next.mate] if next.mate != "" else [next.by])
	else:
		_set_hold(farm, next)
	return ""


# --- The bellows ------------------------------------------------------------------

## The fire `dt_s` after `work` was written: x is its heat (0 to 100), y the seconds it has been in the green.
static func fire_at(work: Array, dt_s: float, damped: bool) -> Vector2:
	var falls: float = number(PUMP, "fall_per_s") * (number(PUMP, "damped") if damped else 1.0)
	var heat: float = work[0]
	var into: float = maxf((heat - number(PUMP, "high")) / falls, 0.0)
	var out_of: float = maxf((heat - number(PUMP, "low")) / falls, 0.0)
	return Vector2(maxf(heat - falls * dt_s, 0.0), int(work[1]) / 1000.0 + maxf(minf(dt_s, out_of) - into, 0.0))


static func _fire_now(held: Dictionary, now_ms: int) -> Vector2:
	return fire_at(held.work, maxf(now_ms - int(held.at), 0.0) / 1000.0, held.mate != "")


static func _push(farm: Node, who: String, held: Dictionary, now_ms: int) -> String:
	var next: Dictionary = {"id": open_id(farm), "stage": int(kept(farm).stage), "by": who, "at": now_ms, "work": [0.0, 0], "mate": ""}
	if not held.is_empty():
		var fire: Vector2 = _fire_now(held, now_ms)
		if fire.y >= number(PUMP, "good_s"):
			_finish_stage(farm, [held.by, held.mate] if held.mate != "" else [held.by])
			return ""
		if who != held.by and held.mate not in ["", who]:
			return word("pump_full")
		next.by = held.by
		next.mate = held.mate if who == held.by else who
		next.work = [snappedf(fire.x, 0.01), int(fire.y * 1000.0)]
		if who != held.by:
			_set_hold(farm, next)
			return ""
	next.work[0] += number(PUMP, "push")
	if next.work[0] > 100.0:
		next.work[0] = number(PUMP, "spilled")
	_set_hold(farm, next)
	return ""


## Host, every frame while somebody works the bellows.
static func _tend(farm: Node, held: Dictionary, now_ms: int) -> void:
	var fire: Vector2 = _fire_now(held, now_ms)
	if fire.y >= number(PUMP, "good_s"):
		_finish_stage(farm, [held.by, held.mate] if held.mate != "" else [held.by])
		return
	for who: String in [held.mate, held.by]:
		if who != "" and not _still_holds(farm, held, who):
			# The damper opens again from now on, and not from the last push.
			farm.project_hold = held.merged({"at": now_ms, "work": [snappedf(fire.x, 0.01), int(fire.y * 1000.0)]}, true)
			let_go(farm, who)
			return
	if fire.x <= 0.0 and now_ms - int(held.at) >= number(PUMP, "idle_s") * 1000.0:
		_set_hold(farm, {})


static func _finish_stage(farm: Node, hands: Array) -> void:
	var now: Dictionary = kept(farm).duplicate(true)
	var id: String = now.open
	var stage: Dictionary = stages(id)[int(now.stage)]
	now.brought = {}
	now.stage = int(now.stage) + 1
	if now.stage >= stages(id).size():
		now.open = ""
		now.stage = 0
		now.done[id] = GameClock.get_day_index()
	farm.project_hold = {}
	_keep(farm, now)
	farm.project_hold_changed.emit()
	for who: String in here(farm):
		farm._award_xp(str(DataManager.get_value(TABLE, "xp", {})["stage"]), who)
	var names: Array = hands.map(func(who: String) -> String: return CoopUI.player_name(who, farm))
	var kind: String = act(id, int(stages(id).find(stage)))
	var ended: String = "" if kind == LIFT else "_" + kind
	var by: String = word("both" + ended) % names if hands.size() > 1 else word("alone" + ended) % names[0]
	farm.post_phone(word("stage_done") % [stage.name, stage.done, by])


# --- At the site ------------------------------------------------------------------

## What `who` can do at `id` now: "" (nothing, or not there), "ruin", "missing", "hold", "holding", "help",
## "visit" or "again". With pegs to knock in: "peg" beside one, else "corner". At the bellows: "pump", "damper",
## "damping" for who holds it, or "full".
static func site_state(farm: Node, who: String, id: String) -> String:
	if not by_site(farm, who, id):
		return ""
	if is_done(farm, id):
		return "again" if who in today(farm, id) else "visit"
	if open_id(farm) != id:
		return "ruin"
	if not missing(farm).is_empty():
		return "missing"
	var held: Dictionary = farm.project_hold if farm.project_hold.get("id", "") == id else {}
	match act_now(farm):
		PEGS:
			return "peg" if peg_by(farm, who, id) >= 0 else "corner"
		PUMP:
			if held.get("by", who) == who:
				return "pump"
			return "damper" if held.mate == "" else "damping" if held.mate == who else "full"
	if held.is_empty():
		return "hold"
	return "holding" if held.by == who else "help"


## The words beside the key at `id` in that state, or "" when a press does nothing new.
static func site_verb(farm: Node, id: String, state: String) -> String:
	match state:
		"ruin":
			return word("verb_ruin")
		"missing":
			return word("verb_look")
		"hold":
			return word("verb_hold") % stages(id)[int(kept(farm).stage)]["hold"]
		"help", "corner", "peg", "pump", "damper":
			return word("verb_" + state)
		"visit":
			var daily: Dictionary = row(id)["daily"]
			return daily["verb"] if today(farm, id).is_empty() else daily.get("verb_after_friend", daily["verb"])
	return ""


## Those words as they start a prompt.
static func prompt(verb: String) -> String:
	return verb.left(1).to_upper() + verb.substr(1)


## Presses the key at `id` for this PC's player, and returns what to tell them, or "".
static func press_site(farm: Node, id: String) -> String:
	var me: String = farm.local_player_id
	var state: String = site_state(farm, me, id)
	match state:
		"ruin":
			return word("ruin") % row(id)["about"]
		"missing":
			return word("still") % missing_text(farm)
		"holding":
			return word("held")
		"corner":
			return word("corner") % [SP811.integer(pegs_in(farm, id)), SP811.integer(peg_spots().size())]
		"damping", "full":
			return word("pump_" + state)
		"peg", "pump", "damper":
			# The first press says how it works. After that the peg and the needle show it.
			var first: bool = farm.project_hold.is_empty() or state == "damper"
			var no: String = await FarmCommands.request(&"hold_station_project", [id, int(kept(farm).stage)])
			return no if no != "" or not first else word({"peg": "peg_first", "pump": "pump_first", "damper": "pump_damping"}[state])
		"hold", "help":
			var stage: int = int(kept(farm).stage)
			var problem: String = await FarmCommands.request(&"hold_station_project", [id, stage])
			# The stage is up when a friend, unseen on this screen, held the other end already.
			if problem != "" or not holds(farm, me, id):
				return problem
			return word("holding") % [stages(id)[stage]["hold"], SP811.integer(int(number("hold", "alone_s")))]
		"visit":
			var late: String = await FarmCommands.request(&"visit_station_project", [id, GameClock.get_day_index()])
			if late != "":
				return late
			var pressed: String = row(id)["daily"]["pressed"]
			return pressed if pressed != "" else visit_text(farm, me, id, false)
		"again":
			return visit_text(farm, me, id)
	return ""


## Whether `who` holds the part at `id` now.
static func holds(farm: Node, who: String, id: String) -> bool:
	return farm.project_hold.get("id", "") == id and farm.project_hold.by == who


## For this PC's player, who held the part at `id` and doesn't any more: what to tell them when that is because
## they walked off, or "". A guest hears that the hold ended a moment before hearing that the stage is up.
static func dropped_text(farm: Node, id: String) -> String:
	if not is_ready(farm, id) or by_site(farm, farm.local_player_id, id, number("hold", "slack_m")):
		return ""
	if act_now(farm) != LIFT:
		return word("pump_left") if act_now(farm) == PUMP else ""
	return word("let_go") % stages(id)[int(kept(farm).stage)]["hold"]


# --- The small thing for each day -------------------------------------------------

## How long `who`'s twig is under the bridge on `day`.
static func twig_s(world_seed: int, day: int, who: String) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("twig:%d:%d:%s" % [world_seed, day, who])
	var daily: Dictionary = row(FOOTBRIDGE)["daily"]
	return snappedf(rng.randf_range(daily.low_s, daily.high_s), 0.1)


## Host: `who` does the daily thing at the finished place `id`.
static func visit(farm: Node, who: String, id: String, day: int) -> String:
	if FarmCommands.guest or id not in ids() or not is_done(farm, id) or not by_site(farm, who, id):
		return word("far_site")
	if day != GameClock.get_day_index() or who in today(farm, id):
		return visit_text(farm, who, id)
	var now: Dictionary = kept(farm).duplicate(true)
	if int(now.day) != day:
		now.day = day
		now.today = {}
	now.today[id] = now.today.get(id, []) + [who]
	_keep(farm, now)
	farm._award_xp(str(DataManager.get_value(TABLE, "xp", {})["daily"]), who)
	return ""


## What `who` is told after a visit today, or when they have been already.
static func visit_text(farm: Node, who: String, id: String, again: bool = true) -> String:
	var daily: Dictionary = row(id)["daily"]
	var day: int = GameClock.get_day_index()
	var friends: Array = today(farm, id).filter(func(other: String) -> bool: return other != who)
	if id == FOOTBRIDGE:
		var took: String = SP811.number(twig_s(farm.world_seed, day, who), 1)
		var out: String = str(daily["again" if again else "said"]) % took
		if not friends.is_empty() and not again:
			out += " " + str(daily.friend) % [CoopUI.player_name(friends[0], farm), SP811.number(twig_s(farm.world_seed, day, friends[0]), 1)]
		return out
	if again:
		return daily.again
	return daily.said if friends.is_empty() else str(daily.friend) % CoopUI.player_name(friends[0], farm)


static func _keep(farm: Node, now: Dictionary) -> void:
	farm.station_projects = now
	farm.gem_pouch_changed.emit()
