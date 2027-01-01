class_name StationProjects
extends RefCounted
## Station projects: the players fix up one old place together. The rules; the host decides all of it.
##
## `GameState.station_projects` is saved, inside gem_state (KEY): {} or {"open": id or "", "stage": 0 to 2, "brought": {item: n},
## "done": {id: day}, "day": n, "today": {id: [who]}}. `today` is for `day` only.
## `GameState.project_hold` is for this visit only: {"id", "stage", "by", "at"}, the player who holds one
## end now. A friend takes the other end, or after a few seconds a prop does.

## Its place in `gem_state`, where it is saved and synced, for the list of saved fields may not grow.
const KEY: String = "station_projects"
const TABLE: StringName = &"station_projects"
const FOOTBRIDGE: String = "footbridge"
const LAMP_LINE: String = "lamp_line"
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
static func site_at(id: String, done: bool = false) -> Vector2:
	return _spot(row(id)["daily"]["at"] if done else row(id)["at"])


static func _spot(at: Array) -> Vector2:
	return Vector2(at[0], at[1])


static func stages(id: String) -> Array:
	return row(id).get("stages", [])


static func needs(id: String, stage: int) -> Array:
	return stages(id)[stage]["needs"]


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
	if raw.size() != 4 or not raw.get("id") is String or raw.id not in ids() or not _whole(raw.get("stage"), 0, 2) \
			or not raw.get("by") is String or not _whole(raw.get("at"), 0, 1 << 52):
		return "has the wrong parts"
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
	if farm.place_of(who) != zone or farm.depth_of(who) != 0 or farm.rover_depth != 0:
		return false
	var actor: Variant = farm.tunnel_actor(who)
	return actor != null and Vector2(actor.x, actor.z).distance_to(at) <= maxf(reach, ZoneDepth.REACH_M) + slack_m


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
	if zone != "" and not farm.zones_unlocked.has(zone):
		return word("closed") % ZoneData.zone(StringName(zone)).get("name", zone)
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


## Host: `who` takes an end. The first one holds; the second one finishes the stage.
static func hold(farm: Node, who: String, id: String, stage: int, now_ms: int) -> String:
	if FarmCommands.guest or id not in ids() or not by_site(farm, who, id):
		return word("far_site")
	var now: Dictionary = kept(farm)
	if now.open != id or int(now.stage) != stage:
		return word("late")
	if not missing(farm).is_empty():
		return word("still") % missing_text(farm)
	var held: Dictionary = farm.project_hold
	if held.is_empty() or held.id != id or int(held.stage) != stage or not _still_holds(farm, held):
		farm.project_hold = {"id": id, "stage": stage, "by": who, "at": now_ms}
		farm.project_hold_changed.emit()
		return ""
	if held.by == who:
		return word("held")
	_finish_stage(farm, [held.by, who])
	return ""


static func _still_holds(farm: Node, held: Dictionary) -> bool:
	return held.by in here(farm) and by_site(farm, held.by, held.id, number("hold", "slack_m"))


## Host, every frame: lets go for a player who walked off or left, and sets the prop once the wait is over.
static func tidy(farm: Node, now_ms: int) -> void:
	var held: Dictionary = farm.project_hold
	if held.is_empty():
		return
	if not is_ready(farm, held.id) or int(kept(farm).stage) != int(held.stage) or not _still_holds(farm, held):
		let_go(farm, held.by)
	elif now_ms - int(held.at) >= number("hold", "alone_s") * 1000.0:
		_finish_stage(farm, [held.by])


static func let_go(farm: Node, who: String) -> void:
	if farm.project_hold.get("by", "") == who:
		farm.project_hold = {}
		farm.project_hold_changed.emit()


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
	var by: String = word("both") % names if hands.size() > 1 else word("alone") % names[0]
	farm.post_phone(word("stage_done") % [stage.name, stage.done, by])


# --- At the site ------------------------------------------------------------------

## What `who` can do at `id` now: "" (nothing, or not there), "ruin", "missing", "hold", "holding", "help",
## "visit" or "again".
static func site_state(farm: Node, who: String, id: String) -> String:
	if not by_site(farm, who, id):
		return ""
	if is_done(farm, id):
		return "again" if who in today(farm, id) else "visit"
	if open_id(farm) != id:
		return "ruin"
	if not missing(farm).is_empty():
		return "missing"
	if farm.project_hold.get("id", "") != id:
		return "hold"
	return "holding" if farm.project_hold.by == who else "help"


## The words beside the key at `id` in that state, or "" when a press does nothing new.
static func site_verb(farm: Node, id: String, state: String) -> String:
	match state:
		"ruin":
			return word("verb_ruin")
		"missing":
			return word("verb_look")
		"hold":
			return word("verb_hold") % stages(id)[int(kept(farm).stage)]["hold"]
		"help":
			return word("verb_help")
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
