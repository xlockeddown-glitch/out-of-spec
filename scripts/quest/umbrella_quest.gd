class_name UmbrellaQuest
extends SideRules
## "The Flapping Umbrellas" (slice 1131): a switch with one mark and a reading that shakes. Dr. Tibby's
## three dust umbrellas open at 50 and shut below 50, and her needle jumps by 12 even in still air, so
## they flap 32 times a day and knock the lunch off the tables. Two marks further apart than the needle
## jumps stop that. The dust is the same every day, so a day can be replayed on the strip.
##
## The two marks are one number, `open * 100 + shut`, in `value`, and stay there when the quest is over.

const ID := "the_flapping_umbrellas"
const PICKS: Array[String] = ["square", "market", "lamps"]
const HINT: int = 1
const STEPS: Dictionary[String, Array] = {"": ["talk", "strip"], "strip": ["open", "shake"], "fit": ["play", "home"]}
## Steps done at the dust meter. All the others are done with Nettie.
const AT_METER: Array[String] = ["strip", "fit"]
## The umbrellas stand here. With "market", the last one moves to Market Square.
const SPOTS: Array[Vector2] = [Vector2(11.0, 23.2), Vector2(15.4, 30.6), Vector2(10.0, 39.6)]
const MARKET_SPOT := Vector2(-14.0, 93.8)
const METER := Vector2(13.6, 24.2)
const REACH_M: float = 1.8
const LAG_M: float = 0.8
## The strip has a reading every five minutes, so this many in a day.
const READINGS: int = 288
const TOP: int = 80

static var _strip: PackedInt32Array = []
## Every pair of marks asked for so far, as the umbrellas look at theirs all the time.
static var _replays: Dictionary[Vector2i, Array] = {}


func stages() -> Array[String]:
	return ["strip", "shake", "marks", "fit", "home", "chosen"]


func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["home", "chosen"] else ([] as Array[String])


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "umbrella_tuning")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func row_of(farm: Node) -> Dictionary:
	return farm.side_state.get(ID, SideCase.EMPTY)


## Whether the umbrellas are up at all: from the day Nettie asks about them.
static func are_up(farm: Node) -> bool:
	return farm.quest_state.has(ID) or row_of(farm).stage != ""


# --- The strip ---------------------------------------------------------------------

## What the needle shows through one day, every five minutes from midnight.
static func strip() -> PackedInt32Array:
	if _strip.is_empty():
		var shakes: Array = tune().shakes
		for i: int in READINGS:
			_strip.append(roundi(dust(i * GameClock.HOURS_PER_DAY / READINGS) + shakes[i % shakes.size()]))
	return _strip


## The dust that is really in the air at `hour`.
static func dust(hour: float) -> float:
	var curve: Array = tune().dust
	for i: int in curve.size() - 1:
		if hour <= curve[i + 1][0]:
			return remap(hour, curve[i][0], curve[i + 1][0], curve[i][1], curve[i + 1][1])
	return curve[-1][1]


## The lowest and the highest reading of the night, when the air stays the same.
static func night() -> Vector2i:
	var readings: PackedInt32Array = strip().slice(0, _index(tune().night_h))
	var out := Vector2i(readings[0], readings[0])
	for reading: int in readings:
		out = Vector2i(mini(out.x, reading), maxi(out.y, reading))
	return out


static func shake() -> int:
	return night().y - night().x


static func _index(hour: float) -> int:
	return clampi(floori(hour / GameClock.HOURS_PER_DAY * READINGS), 0, READINGS - 1)


## Where the umbrellas open and shut, as [index, open] pairs: open at
## `marks.x` or more, shut at `marks.y` or less. With both the same, shut below it.
static func replay(marks: Vector2i) -> Array[Vector2i]:
	if not _replays.has(marks):
		_replays[marks] = _turns(marks)
	return _replays[marks]


static func _turns(marks: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var is_open: bool = false
	for i: int in READINGS:
		var reading: int = strip()[i]
		if reading >= marks.x if not is_open else (reading <= marks.y and reading < marks.x):
			is_open = not is_open
			out.append(Vector2i(i, int(is_open)))
	return out


static func times_open(marks: Vector2i) -> int:
	return replay(marks).filter(func(turn: Vector2i) -> bool: return turn.y == 1).size()


static func hour_of(index: int) -> float:
	return index * GameClock.HOURS_PER_DAY / READINGS


## What comes of two marks: "right", or which of the lines says why not.
static func verdict(marks: Vector2i) -> String:
	var turns: Array[Vector2i] = replay(marks)
	if turns.is_empty():
		return "never"
	if hour_of(turns[0].x) < tune().day_h:
		return "early"
	if turns.size() > 2:
		return "flaps"
	if turns.size() == 1:
		return "stuck"
	if hour_of(turns[0].x) > tune().lunch_h:
		return "late"
	return "right"


static func marks_of(value: float) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(int(value) / 100, int(value) % 100) if value > 0.0 else Vector2i.ONE * int(tune().one_mark)


static func value_of(marks: Vector2i) -> float:
	return marks.x * 100 + marks.y


## Two marks that can be set: on the pegs' holes, and the one to shut at never above the other.
static func can_set(marks: Vector2i) -> bool:
	var step: int = tune().step
	return marks.x % step == 0 and marks.y % step == 0 and marks.y >= 0 and marks.y <= marks.x and marks.x < TOP and marks.x > 0


## The marks on the meter now. Until the player sets two, there is only Tibby's one.
static func marks_now(farm: Node) -> Vector2i:
	var row: Dictionary = row_of(farm)
	return marks_of(row.value if row.stage in ["home", "chosen"] else 0.0)


static func is_calm(farm: Node) -> bool:
	return row_of(farm).stage in ["home", "chosen"] and not ButtonQuest.all_on(farm)


## Whether the umbrellas are open at `hour`.
static func is_open(marks: Vector2i, hour: float) -> bool:
	var out: bool = false
	for turn: Vector2i in replay(marks):
		if turn.x > _index(hour):
			break
		out = turn.y == 1
	return out


static func spot(nth: int, pick: String) -> Vector2:
	return MARKET_SPOT if pick == "market" and nth == SPOTS.size() - 1 else SPOTS[nth]


# --- The rules --------------------------------------------------------------------

func costs(value: float) -> bool:
	return value < 100.0


static func is_at_meter(farm: Node, who: String) -> bool:
	return TryoutCorner.standing(farm, who).distance_to(METER) <= REACH_M + LAG_M


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or not (is_at_meter(farm, who) if stage in AT_METER else TryoutCorner.is_at(farm, who)):
		return no
	if act == "step":
		return "" if STEPS.has(stage) and STEPS[stage][0] == arg else no
	if act == "choose":
		return "" if stage == "home" and arg in PICKS else no
	if act != "answer" or stage not in ["shake", "marks"]:
		return no
	var row: Dictionary = farm.side_state[ID]
	if stage == "marks":
		return "" if arg == floorf(arg) and arg > 0.0 and can_set(marks_of(arg)) else no
	# 100 and more are marks, and they take no time. The needle never goes that high.
	if arg >= 100.0:
		return line("off_strip")
	if arg <= 0.0:
		return no
	return hint(arg) if row.found & HINT and row.value == arg else ""


func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	var old: String = row.stage
	row.stage = STEPS[old][1]
	row.found = 0
	if action != "play":
		row.value = 0.0
	return {"row": row, "line": {"": line("go"), "strip": line("took"), "fit": line("fitted")}[old]}


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "marks":
		var right: bool = verdict(marks_of(value)) == "right"
		if right:
			return {"right": true, "found": 0, "value": value, "stage": "fit", "line": said_of(marks_of(value))}
		# A replay that goes wrong is no wrong answer: it takes no time, and the page stays.
		return {"right": true, "found": HINT, "value": value, "stage": "marks", "line": said_of(marks_of(value))}
	if absf(value - shake()) <= tune().off:
		return {"right": true, "found": 0, "value": 0.0, "stage": "marks", "line": line("shake_right", _numbers())}
	return {"right": false, "line": "", "hint": hint(value), "hint_bit": HINT}


static func _numbers() -> Dictionary:
	return {"low": SP811.integer(night().x), "high": SP811.integer(night().y), "shake": SP811.integer(shake()), "one": SP811.integer(tune().one_mark),
		"times": SP811.integer(times_open(marks_of(0.0))), "lunch": CoffeeTruck.clock_text(tune().lunch_h)}


static func hint(value: float) -> String:
	for wrong: Array in tune().wrong:
		if absf(value - wrong[0]) <= tune().off:
			return line(wrong[1], _numbers())
	return line("wrong_other", _numbers())


## What a replay with these marks shows, in words.
static func said_of(marks: Vector2i) -> String:
	var turns: Array[Vector2i] = replay(marks)
	var with: Dictionary = _numbers().merged({"open": SP811.integer(marks.x), "shut": SP811.integer(marks.y), "n": SP811.integer(times_open(marks))})
	if not turns.is_empty():
		with.from = CoffeeTruck.clock_text(hour_of(turns[0].x))
		with.to = CoffeeTruck.clock_text(hour_of(turns[-1].x))
	return line("marks_" + verdict(marks), with)


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	return {"row": row, "line": line("end_" + pick)}


# --- The page ---------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step", "cost": row.stage == "shake"}
	var with: Dictionary = _numbers()
	match row.stage:
		"":
			page.lines = [line("intro"), line("tried", with), line("ask")]
			page.choices = {"talk": line("start")}
		"strip":
			page.lines = [line("fetch"), line("where")]
		"shake":
			page.lines = [line("same_air"), line("question_shake")]
			page.unit = line("unit")
			if row.found & HINT:
				page.explanation = hint(row.value)
				page.lines.push_front(page.explanation)
		"marks":
			page.lines = [line("one_mark", with), line("two_marks"), line("question_marks", with)]
			if row.found & HINT:
				page.explanation = said_of(marks_of(row.value))
				page.lines.push_front(page.explanation)
			page.extra = {line("replay"): func(ui: SideCardUI) -> void: ui._send(&"side_answer", ui._drawn.value())}
		"fit":
			page.lines = [said_of(marks_of(row.value)), line("wider", with), line("set_them")]
		"home":
			page.lines = [line("calm"), line("note"), line("decide")]
			page.action = &"side_choose"
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			page.lines = [line("end_" + row.pick)]
	return page
