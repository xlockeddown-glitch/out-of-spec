class_name WeighGoatQuest
extends SideRules
## Weighing Asterisk (slice 1196). She is longer than a scale, so a plank lies across two of them. Each
## scale carries a share that changes as she walks, and only two dials read at the same moment add up.
## Each dial needs a reader of its own: a friend, or Mungo when nobody else is there or the friend is slow.

const ID := "weighing_asterisk"
const STAGES: Array[String] = ["asked", "checked", "laid", "noted", "weighed", "chosen"]
const PHOTOS: Array[String] = ["front", "middle"]
## Where it all stands in Ta-Dah, as (right, away), and how far each scale is from the middle.
const MIDDLE := Vector2(13.0, -5.8)
const HALF_M := 1.5
const MUNGO_AT := Vector2(9.4, -6.6)
const REACH := 3.2
## The bits of `found`: the crate on each scale, one scale tried alone, three moments, and one for each
## side that flips whenever somebody calls out there, so that the other player sees it.
const LEFT := 0
const RIGHT := 1
const TRIED := 2
const MOMENT := 3
const MOMENTS := 3
const CALLED := 6
const CALLS: Array[String] = ["open", "serve"]

## Whoever called out last, on the host only. Nothing of it is saved, and nobody waits for anybody.
static var _last_farm: int
static var _last_ms: int = -100000
static var _last_side: int
static var _last_who: String
static var _who: String


static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)).format({
		"crate": number(tuning("crate_kg")), "mark": number(tuning("crate_kg") / tuning("per_number")),
		"per": number(tuning("per_number")), "goat": number(goat_kg()), "empty": number(tuning("plank") / 2.0)})


static func tuning(key: String) -> Variant:
	return DataManager.get_value(&"side_quests", ID + "/" + key)


static func number(value: float) -> String:
	return str(int(value)) if value == floorf(value) else "%.1f" % value


static func goat_kg() -> float:
	return tuning("goat") * tuning("per_number")


## What the two dials say at one of the three moments.
static func dials(moment: int) -> Vector2:
	var left: float = tuning("moments")[moment]
	return Vector2(left, tuning("goat") + tuning("plank") - left)


static func moments(found: int) -> int:
	var count := 0
	while count < MOMENTS and found & (1 << (MOMENT + count)):
		count += 1
	return count


## Today's thing on the plank, once the quest is over.
static func today(day: int) -> Dictionary:
	var things: Array = tuning("things")
	return things[posmod(day, things.size())]


static func today_line(day: int) -> String:
	var thing := today(day)
	var kg: float = (thing.left + thing.right - tuning("plank")) * tuning("per_number")
	return line("today").format({"what": thing.what, "left": number(thing.left), "right": number(thing.right), "kg": number(kg)})


func stages() -> Array[String]:
	return STAGES


func picks(stage: String) -> Array[String]:
	if stage in ["weighed", "chosen"]:
		return PHOTOS
	return []


static func side_at(side: int) -> Vector2:
	return MIDDLE + Vector2(HALF_M if side else -HALF_M, 0)


static func _near(here: Vector2, at: Vector2, reach: float = REACH) -> bool:
	var spot := HullabalooTown.spot(at)
	return here.distance_to(Vector2(spot.x, spot.z)) <= reach + 0.5


static func _by_plank(here: Vector2) -> bool:
	return _near(here, side_at(LEFT)) or _near(here, side_at(RIGHT))


static func _here(farm: Node, who: String) -> Vector2:
	var pose: Array = farm._walkers().moon_poses(Shuttle.HULLABALOO).get(who, [])
	if pose.size() < 3 or not pose[0] is float or not pose[2] is float:
		return Vector2.INF
	return Vector2(pose[0], pose[2])


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if HullabalooCase._guard(farm, who) != "" or not farm.quest_state.has(ID) or not QuestEngine.is_done(farm, FizzSurvey.ID):
		return no
	var here := _here(farm, who)
	if not here.is_finite():
		return no
	var by_plank := _by_plank(here)
	# A friend's right answer has already turned the page.
	if act == "answer" and by_plank and ((stage == "checked" and arg == tuning("per_number")) or (stage == "weighed" and arg == goat_kg())):
		return line(stage)
	if QuestEngine.is_done(farm, ID):
		return no
	var fits := false
	match stage:
		"":
			return "" if act == "step" and arg == "talk" and _near(here, MUNGO_AT) else no
		"weighed":
			return "" if act == "choose" and arg in PHOTOS and _near(here, MUNGO_AT) else no
		"asked":
			fits = (act == "read" and arg in [LEFT, RIGHT]) or (act == "answer" and farm.side_state[ID].found & 3 == 3)
		"checked":
			fits = (act == "read" and arg == TRIED) or (act == "step" and arg == "play")
		"laid":
			fits = act == "step" and arg in CALLS and _near(here, side_at(CALLS.find(arg)))
			_who = who
		"noted":
			fits = act == "answer"
	return "" if fits and by_plank else no


func step(farm: Node, row: Dictionary, verb: String) -> Dictionary:
	if verb == "talk":
		row.stage = "asked"
		return {"row": row, "line": line("asked")}
	if verb == "play":
		row.stage = "laid"
		return {"row": row, "line": line("laid")}
	return call_out(farm, row, CALLS.find(verb), Time.get_ticks_msec())


## Somebody at one scale says "now" and reads the dial there.
static func call_out(farm: Node, row: Dictionary, side: int, now: int) -> Dictionary:
	var known := _last_farm == farm.get_instance_id() and _last_who != ""
	var other := known and _last_who != _who and _last_side != side
	var friend: bool = other and now - _last_ms <= tuning("window_ms")
	row.found ^= 1 << (CALLED + side)
	# Calling twice, or two friends at the same dial: nobody is at the other one, so Mungo reads it.
	var unanswered := known and (_last_who == _who or _last_side == side)
	if not friend and not unanswered and _friend_by_plank(farm):
		_last_farm = farm.get_instance_id()
		_last_ms = now
		_last_side = side
		_last_who = _who
		return {"row": row, "line": line("late" if other else "wait")}
	_last_who = ""
	var moment := moments(row.found)
	row.found |= 1 << (MOMENT + moment)
	if moment == MOMENTS - 1:
		row.stage = "noted"
	return {"row": row, "line": said(moment, -1 if friend else side)}


## What a pair of dials said. With `side`, Mungo read the other one.
static func said(moment: int, side: int = -1) -> String:
	var both := dials(moment)
	return line("pair" if side < 0 else "with_mungo").format({"left": number(both.x), "right": number(both.y),
		"yours": number(both[maxi(side, 0)]), "his": number(both[1 - maxi(side, 0)])})


static func _friend_by_plank(farm: Node) -> bool:
	for who: String in farm.players_present():
		if who != _who and HullabalooCase._guard(farm, who) == "" and _by_plank(_here(farm, who)):
			return true
	return false


func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	return {"row": row, "line": line("tried" if thing == TRIED else "crate_on")}


static func hint(stage: String, value: float) -> String:
	var per: float = tuning("per_number")
	var goat: float = tuning("goat")
	var plank: float = tuning("plank")
	if stage == "asked":
		return line("hint_split" if value in [tuning("crate_kg"), tuning("crate_kg") / per] else "hint_crate")
	if is_equal_approx(value, (goat + plank) * per):
		return line("hint_plank")
	if is_equal_approx(value, (goat + plank / 2.0) * per):
		return line("hint_half")
	if value in [goat, goat + plank]:
		return line("hint_numbers")
	return line("hint_goat")


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var first: bool = row.stage == "asked"
	if is_equal_approx(value, tuning("per_number") if first else goat_kg()):
		var next := "checked" if first else "weighed"
		return {"right": true, "stage": next, "line": line(next), "value": 0.0}
	return {"right": false, "line": "", "hint": hint(row.stage, value)}


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	return {"row": row, "line": line("chosen_" + pick)}


static func card(row: Dictionary, side: int) -> Dictionary:
	var lines: Array[String] = []
	var page := {"title": line("title"), "lines": lines, "again": line("again")}
	match row.stage:
		"asked":
			lines.append(line("scales"))
			for i: int in 2:
				if row.found & (1 << i):
					lines.append(line("crate_left" if i == LEFT else "crate_right"))
			if row.found & 3 == 3:
				lines.append(line("ask_per"))
				page.unit = line("unit_per")
			elif not row.found & (1 << side):
				page.action = &"side_read"
				page.choices = {side: line("put")}
			else:
				lines.append(line("other_scale"))
		"checked":
			lines.append(line("per"))
			lines.append(line("tried" if row.found & (1 << TRIED) else "long"))
			if row.found & (1 << TRIED):
				page.action = &"side_step"
				page.choices = {"play": line("lay")}
			else:
				page.action = &"side_read"
				page.choices = {TRIED: line("try")}
		"noted":
			lines.append(line("per"))
			lines.append(line("empty"))
			for i: int in MOMENTS:
				var both := dials(i)
				lines.append(line("noted").format({"left": number(both.x), "right": number(both.y)}))
			lines.append(line("ask_goat"))
			page.unit = line("unit_goat")
		"weighed":
			lines.append(line("weighed"))
		"chosen":
			lines.append(today_line(GameClock.get_day_index()))
	if page.has("unit"):
		page.cost = true
		if row.value != 0.0:
			lines.append(hint(row.stage, row.value))
	return page


static func mungo_card(row: Dictionary) -> Dictionary:
	var lines: Array[String] = []
	var page := {"title": line("title"), "lines": lines, "again": line("again")}
	match row.stage:
		"":
			lines.append(line("hello"))
			page.action = &"side_step"
			page.choices = {"talk": line("help")}
		"weighed":
			lines.append(line("form"))
			lines.append(line("ask_photo"))
			page.choices = {"front": line("front"), "middle": line("middle")}
		"chosen":
			lines.append(line("leaving"))
		_:
			lines.append(line("mungo_" + row.stage))
	return page
