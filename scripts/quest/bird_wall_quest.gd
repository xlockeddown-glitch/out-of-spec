class_name BirdWallQuest
extends SideRules
## Juniper's Bird in the Wall (slice 1197). A loud fan hides a small chirp somewhere along a pipe. Somebody
## holds the fan's switch down while somebody else listens, and Wendell holds it for a player who is alone.

const ID := "bird_in_the_wall"
const STAGES: Array[String] = ["asked", "fan", "found", "kept"]
const NAMES: Array[String] = ["pip", "peaches"]
const PLACES := 5
const ALL := 31
## The bits of `found` after the five places: a player has the switch, Wendell has it, a wrong number.
const PLAYER := 5
const WENDELL := 6
const HINT := 128
## The two places to stand, far enough apart that one player can't do both.
const SWITCH_CELL := Vector2i(4, 4)
const PIPE_CELL := Vector2i(7, 4)

## Whoever holds the switch, on the host only. After a load nobody does, and the switch is free again.
static var _last_farm: int
static var _last_ms: int
static var _holder: String
static var _who: String


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "bird_wall")


static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)).format({
		"fan": SP811.integer(tune().fan_at), "bird": SP811.integer(tune().bird_at), "pump": SP811.integer(loudest()[1]),
		"rest": "%02d:00" % int(tune().rest_from), "wake": "%02d:00" % int(tune().rest_to)})


## The number with the steady noise, and how loud it is.
static func loudest() -> Array[int]:
	var best: Array[int] = [0, 0]
	for place: int in PLACES:
		var low: int = tune().quiet[place][0]
		if low > best[1]:
			best = [place + 1, low]
	return best


## The lowest and the highest number the needle shows at one place.
static func needle(place: int, quiet: bool) -> Vector2i:
	if quiet:
		return Vector2i(tune().quiet[place][0], tune().quiet[place][1])
	return Vector2i.ONE * int(tune().loud[place])


static func heard(place: int, quiet: bool) -> String:
	var span := needle(place, quiet)
	return line("steady" if span.x == span.y else "jumps").format({"place": SP811.integer(place + 1),
		"low": SP811.integer(span.x), "high": SP811.integer(span.y)})


func stages() -> Array[String]:
	return STAGES


func picks(stage: String) -> Array[String]:
	return NAMES if stage in ["found", "kept"] else ([] as Array[String])


## Juniper and Wendell stay below for as long as this is open.
static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) and QuestEngine.is_done(farm, RulerQuest.ID) \
		and not BirthdayQuest.is_below(farm, "wendell") and SticksCase.is_open(farm)


static func _at(farm: Node, who: String, cell: Vector2i) -> bool:
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who, BShift.ID) or farm.is_camping(who) or farm._in_transit.has(who):
		return false
	var poses: Dictionary = walkers.area_poses(BShift.ID)
	if not poses.has(who):
		return false
	var away: float = walkers.spot(poses[who]).distance_to(WalkArea.get_area(BShift.ID).cell_to_world(cell))
	return is_finite(away) and away <= WalkArea.REACH_M + 0.5


## True while the player who pressed the switch is still standing at it.
static func is_held(farm: Node) -> bool:
	return _holder != "" and _last_farm == farm.get_instance_id() and farm.players_present().has(_holder) and _at(farm, _holder, SWITCH_CELL)


## On the host, all the time. The switch comes up when whoever held it has walked off or gone home, or when
## the save is from a moment when somebody held it.
static func spring_back(farm: Node) -> void:
	var row: Dictionary = farm.side_state[ID]
	if row.stage != "fan" or not row.found & (1 << PLAYER) or is_held(farm):
		return
	farm.side_state[ID] = row.merged({"found": row.found & ~(1 << PLAYER)}, true)
	_holder = ""
	farm.side_changed.emit()


static func evening(hour: float) -> bool:
	return hour >= tune().rest_from or hour < tune().rest_to


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm):
		return no
	_who = who
	var row: Dictionary = farm.side_state[ID]
	var found: int = row.found
	if stage in ["", "found"]:
		if stage == "found" and act == "answer" and arg == tune().bird_at and _at(farm, who, PIPE_CELL):
			return line("found")  # A friend answered a moment earlier.
		if not _at(farm, who, BShift.CELLS.juniper):
			return no
		return "" if (act == "step" and arg == "talk") == (stage == "") and act in ["step", "choose"] else no
	if act == "step" and stage == "fan" and arg in ["serve", "play", "open"]:
		if not _at(farm, who, SWITCH_CELL):
			return no
		if found & (1 << WENDELL):
			return line("wendell_has_it")
		if arg == "serve" and is_held(farm) and _holder != who:
			return line("friend_has_it")
		if arg == "open" and is_held(farm) and _holder != who:
			return no
		return ""
	if not _at(farm, who, PIPE_CELL):
		return no
	match act:
		"read":
			if arg >= PLACES:
				return no
			if stage == "fan" and not found & (1 << WENDELL) and not found & (1 << arg):
				if not is_held(farm):
					return line("sprung" if found & (1 << PLAYER) else "too_loud")
				if _holder == who:
					return line("sprung")
			return ""
		"step":
			return "" if stage == "asked" and arg == "open" and found & ALL == ALL else no
		"answer":
			if stage != "fan" or found & ALL != ALL:
				return no
			return hint(arg) if found & HINT and row.value == arg else ""
	return no


func step(farm: Node, row: Dictionary, task: String) -> Dictionary:
	match row.stage:
		"":
			row.stage = "asked"
			return {"row": row, "line": line("asked")}
		"asked":
			row.stage = "fan"
			row.found = 0
			_holder = ""
			return {"row": row, "line": line("fan")}
	row.found &= ~(1 << PLAYER)
	_holder = ""
	match task:
		"serve":
			row.found |= 1 << PLAYER
			_holder = _who
			_last_farm = farm.get_instance_id()
			return {"row": row, "line": line("held" if farm.players_present().size() > 1 else "held_alone")}
		"play":
			row.found |= 1 << WENDELL
			return {"row": row, "line": line("wendell_holds")}
	return {"row": row, "line": line("let_go")}


func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	return {"row": row, "line": heard(thing, row.stage == "fan")}


static func hint(value: float) -> String:
	if value == tune().fan_at:
		return line("hint_fan")
	if value == loudest()[0]:
		return line("hint_pump")
	return line("hint_less" if value in [2.0, 3.0] else "hint_number")


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage != "fan":
		return {}
	if value != tune().bird_at:
		return {"right": false, "line": "", "hint": hint(value), "hint_bit": HINT}
	_holder = ""
	return {"right": true, "stage": "found", "found": 0, "line": line("found")}


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "kept"
	return {"row": row, "line": line("end_" + pick)}


static func juniper_card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}}
	match row.stage:
		"":
			page.lines = [line("intro"), line("know")]
			page.action = &"side_step"
			page.choices["talk"] = line("help")
		"asked":
			page.lines = [line("asked"), line("juniper_asked")]
		"fan":
			page.lines = [line("juniper_fan"), line("juniper_switch")]
		"found":
			page.lines = [line("juniper_found"), line("ask_name")]
			for pick: String in NAMES:
				page.choices[pick] = line(pick)
		"kept":
			page.lines = [line("end_" + row.pick)]
	return page


static func pipe_card(row: Dictionary) -> Dictionary:
	var page := {"title": line("pipe_title"), "lines": [], "choices": {}}
	var found: int = row.found & ALL
	match row.stage:
		"":
			page.lines = [line("pipe_idle")]
		"asked":
			page.lines = [line("cup") if found != ALL else line("loud_one")]
			page.action = &"side_step" if found == ALL else &"side_read"
			if found == ALL:
				page.choices["open"] = line("look_behind")
		"fan":
			if found == ALL:
				page.lines = [line("compare")]
				page.action = &"side_answer"
				page.cost = true
				for place: int in PLACES:
					page.choices[place + 1.0] = SP811.integer(place + 1)
				if row.found & HINT:
					page.explanation = hint(row.value)
					page.lines = [page.explanation]
			else:
				page.action = &"side_read"
				var quiet: bool = row.found & (1 << PLAYER | 1 << WENDELL) != 0
				page.lines = [line("quiet" if quiet else "fan_on")]
		"found":
			page.lines = [line("found"), line("tell_her")]
		"kept":
			page.lines = [line("singing" if evening(GameClock.get_hour()) else "resting").format({"name": line("name_" + row.pick)})]
	if page.get("action") == &"side_read":
		for place: int in PLACES:
			if not found & (1 << place):
				page.choices[place] = SP811.integer(place + 1)
	return page


## `mine`: whether the player who reads this is the one holding the switch.
static func switch_card(row: Dictionary, mine: bool) -> Dictionary:
	var page := {"title": line("switch_title"), "lines": [], "choices": {}, "action": &"side_step"}
	if row.stage != "fan":
		page.lines = [line("switch_idle")]
		page.erase("action")
	elif row.found & (1 << WENDELL):
		page.lines = [line("wendell_holds")]
	elif row.found & (1 << PLAYER) and not mine:
		page.lines = [line("friend_has_it")]
		page.choices = {"play": line("ask_wendell")}
	elif row.found & (1 << PLAYER):
		page.lines = [line("held"), line("listening").format({"done": SP811.integer(heard_count(row.found))})] \
			if GameState.players_present().size() > 1 else [line("held_alone"), line("wendell_offer")]
		page.choices = {"open": line("release"), "play": line("ask_wendell")}
	else:
		page.lines = [line("switch"), line("wendell_offer")]
		page.choices = {"serve": line("hold"), "play": line("ask_wendell")}
	return page


static func heard_count(found: int) -> int:
	var count := 0
	for place: int in PLACES:
		count += found >> place & 1
	return count


## The pipe with a dial over every number. A dial that nobody has read yet is blank.
class Dials extends Control:
	var row: Dictionary = SideCase.EMPTY
	var _time := 0.0

	func _ready() -> void:
		custom_minimum_size.y = 118
		GameSettings.bus().reduced_effects_changed.connect(_calm)
		_calm(GameSettings.reduced_effects())

	func _calm(on: bool) -> void:
		_time = 0.0
		set_process(not on)
		queue_redraw()

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	## The needle rests, jumps with the drip and sinks back.
	static func at(span: Vector2i, time: float) -> float:
		var since := fmod(time, 1.6)
		return lerpf(span.x, span.y, exp(-3.5 * since))

	func _draw() -> void:
		var wide := size.x / PLACES
		var pipe := BShiftProps.STEEL_DARK
		draw_rect(Rect2(0, 78, size.x, 34), pipe)
		draw_rect(Rect2(0, 82, size.x, 8), BShiftProps.STEEL)
		var font := ScopeTheme.body_font()
		var round := minf(39.0, wide * 0.44)
		for place: int in PLACES:
			var mid := Vector2(wide * (place + 0.5), 48)
			draw_circle(mid, round + 4, BShiftProps.MUSTARD, true, -1, true)
			draw_circle(mid, round, BShiftProps.CREAM, true, -1, true)
			for mark: int in 11:
				var way := Vector2.from_angle(PI + PI * mark / 10.0)
				draw_line(mid + way * (round - 8), mid + way * (round - 2), BShiftRoom.INK, 1.5, true)
			if row.found & (1 << place):
				var span := BirdWallQuest.needle(place, row.stage == "fan")
				if span.x != span.y:
					draw_arc(mid, round - 12, PI + PI * span.x / 10.0, PI + PI * span.y / 10.0, 16, BShiftProps.TERRACOTTA, 7, true)
				var shown: float = span.y if GameSettings.reduced_effects() else at(span, _time)
				draw_line(mid, mid + Vector2.from_angle(PI + PI * shown / 10.0) * (round - 7), BShiftRoom.INK, 3.5, true)
				draw_circle(mid, 5, BShiftRoom.INK, true, -1, true)
				var text := SP811.integer(span.x) if span.x == span.y else "%d to %d" % [span.x, span.y]
				draw_string(font, mid + Vector2(-round, 23), text, HORIZONTAL_ALIGNMENT_CENTER, round * 2, 18, BShiftRoom.INK)
			else:
				draw_string(font, mid + Vector2(-round, 10), "?", HORIZONTAL_ALIGNMENT_CENTER, round * 2, 28, BShiftRoom.INK)
			draw_circle(Vector2(mid.x, 98), 14, BShiftProps.CREAM, true, -1, true)
			draw_string(font, Vector2(mid.x - 14, 105), str(place + 1), HORIZONTAL_ALIGNMENT_CENTER, 28, 20, BShiftRoom.INK)


class Page extends SideCardUI:
	var station: String
	var usual: Button
	var pipe: BirdPipe
	var _dials: Dials
	var _asking := false
	var _evening := false

	func _ready() -> void:
		_evening = BirdWallQuest.evening(GameClock.get_hour())
		super()
		GameClock.time_advanced.connect(_new_day.unbind(1))

	## The fan also goes off and on again during the day.
	func _new_day() -> void:
		super()
		if _evening != BirdWallQuest.evening(GameClock.get_hour()):
			_evening = not _evening
			_refresh()

	func switch_words(row: Dictionary) -> Dictionary:
		return BirdWallQuest.switch_card(row, _asking or (pipe != null and pipe.holding))

	func _refresh() -> void:
		super()
		var row: Dictionary = GameState.side_state[quest]
		if station == "juniper":
			if not usual:
				usual = _shell.key(BirdWallQuest.line("older"), RulerQuest.switch.bind(self, SticksUI.open_for.bind("juniper")))
				_shell.footer.move_child(_close, -1)
				_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
			if usual not in _stops:
				_stops.append(usual)
			usual.custom_minimum_size.y = 62
		elif station == "pipe":
			if not _dials:
				_dials = Dials.new()
				_shell.body.add_child(_dials)
				_shell.body.move_child(_dials, _scroll.get_index())
			_dials.row = row
			_dials.visible = row.stage in ["asked", "fan"]
			_line_up()
			_fit()
		if _shell.note.text in _said:
			_shell.note.text = ""

	## The numbers stand in one row, like the dials above them.
	func _line_up() -> void:
		var numbers: Array = _actions.get_children().filter(func(key: Node) -> bool: return key is Button and key.text.is_valid_int())
		if numbers.is_empty():
			return
		var held := get_viewport().gui_get_focus_owner()
		var beside := FieldPanel.side_by_side(_actions)
		for key: Button in numbers:
			key.reparent(beside)
			key.custom_minimum_size = Vector2(62, 62)
			key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if held in numbers:
			held.grab_focus()

	## The dials take their room from the words below them.
	func _fit() -> void:
		super()
		if _dials and _dials.visible:
			_scroll.custom_minimum_size.y -= _dials.custom_minimum_size.y + 8

	func _send(action: StringName, arg: Variant) -> void:
		if not _busy:
			_asking = station == "switch" and arg == "serve"
		await super(action, arg)
		if not is_inside_tree() or _busy:
			return
		_asking = false
		_refresh()


static func open(from: Node, station: String) -> bool:
	if station == "juniper" and not offered(GameState):
		return false
	if QuestsUI.other_panel_open(from.get_tree()):
		return false
	var page := Page.new()
	page.station = station
	page.quest = ID
	page.describe = {"juniper": juniper_card, "pipe": pipe_card, "switch": page.switch_words}[station]
	page.pipe = from.find_child("BirdPipe", true, false)
	if station == "switch" and page.pipe:
		page.pipe.page = page
	from.add_child(page)
	return true
