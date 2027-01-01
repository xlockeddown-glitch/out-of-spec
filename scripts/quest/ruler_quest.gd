class_name RulerQuest
extends SideRules

const ID := "wendells_ruler"
const STAGES: Array[String] = ["asked", "looked", "worn", "counted", "sum", "height", "kept"]
const PICKS: Array[String] = ["ten", "hang", "give"]
const HINT := 1

static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "ruler")

static func count() -> int:
	return int(tune().whole) + 1

static func excess_mm() -> int:
	return count() * int(tune().worn_mm)

static func shown_cm() -> float:
	var d := tune()
	return d.whole * d.length_cm + d.last_cm

static func height_cm() -> float:
	return shown_cm() - excess_mm() / 10.0

## How many lengths are marked on the wall. Readings 1 to 6 stand for the lengths.
static func laid(found: int) -> int:
	var done := 0
	while found & (2 << done):
		done += 1
	return done

static func line(key: String) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if "{" not in words:
		return words
	var d := tune()
	return words.format({"age": SP811.integer(d.age), "years": SP811.integer(int(SticksCase.num("YEARS"))),
		"shown": SP811.number(shown_cm(), 1), "tape": SP811.number(d.tape_cm, 1), "worn": SP811.integer(d.worn_mm),
		"length": SP811.number(d.length_cm, 1), "actual": SP811.number(d.length_cm - d.worn_mm / 10.0, 1),
		"whole": SP811.integer(d.whole), "last": SP811.number(d.last_cm, 1), "count": SP811.integer(count()),
		"total": SP811.integer(excess_mm()), "height": SP811.number(height_cm(), 1), "start": SP811.integer(d.start_cm)})

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["height", "kept"] else ([] as Array[String])

## The party has its own words and places until its day ends, so the ruler waits for the next one.
static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) and QuestEngine.is_done(farm, BirthdayQuest.ID) \
		and not BirthdayQuest.is_below(farm, "wendell") and SticksCase.is_open(farm)

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or farm.is_camping(who) or farm._in_transit.has(who) or not FrostlineClockQuest._at_wendell(farm, who):
		return no
	match stage:
		"": return "" if act == "step" and arg == "talk" else no
		"asked": return "" if act == "step" and arg == "open" else no
		"looked", "counted", "sum":
			if act != "answer":
				return no
			var row: Dictionary = farm.side_state[ID]
			# An older save can hold a last answer that is the right one now.
			return hint(stage, arg) if row.found & HINT and row.value == arg and not judge(farm, row, arg).right else ""
		"worn":
			# A friend may mark the same length a moment later.
			return "" if act == "read" and arg >= 1 and arg <= laid(farm.side_state[ID].found) + 1 else no
		"height": return "" if act == "choose" and arg in PICKS else no
	return no

func step(_farm: Node, row: Dictionary, task: String) -> Dictionary:
	row.stage = "asked" if task == "talk" else "looked"
	return {"row": row, "line": line(row.stage)}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if thing == count():
		row.stage = "counted"
	return {"row": row, "line": marked(thing)}

static func marked(done: int) -> String:
	return line("marked").format({"done": SP811.integer(done)})

static func hint(stage: String, value: float) -> String:
	if stage == "looked":
		return line("spaces")
	if stage == "counted":
		return line("once" if value == tune().worn_mm else "multiply")
	var added := shown_cm() + excess_mm() / 10.0
	return line("added" if is_equal_approx(value, added) else "convert")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var next := ""
	match row.stage:
		"looked":
			if absf(value - tune().worn_mm) <= tune().slip_mm:
				next = "worn"
		"counted":
			if absf(value - excess_mm()) <= tune().slip_mm:
				next = "sum"
		"sum":
			if absf(value - height_cm()) <= tune().slip_cm + 1e-9:
				next = "height"
	if next == "":
		return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}
	return {"right": true, "stage": next, "found": 0, "line": line(next)}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "kept"
	return {"row": row, "line": line("end_" + pick)}

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}}
	match row.stage:
		"":
			page.lines = [line("intro"), line("shrink")]
			page.action = &"side_step"
			page.choices["talk"] = line("ask")
		"asked":
			page.lines = [line("asked"), line("paper")]
			page.action = &"side_step"
			page.choices["open"] = line("compare")
		"looked", "counted", "sum":
			page.lines = [line(row.stage), line("question_" + row.stage)]
			page.unit = {"looked": "mm", "counted": "mm", "sum": "cm"}[row.stage]
			page.cost = true
			if row.found & HINT:
				if row.stage == "looked":
					page.lines.pop_front()  # Leave the picture, question and hint together.
				page.explanation = hint(row.stage, row.value)
				page.lines.append(page.explanation)
		"worn":
			var done := laid(row.found)
			page.lines = [line("lay"), line("worn") if done == 0 else marked(done)]
			page.bench = {"id": "lay%d" % done, "kind": "press", "key": line("lay_key"), "off_key": line("lay_off"), "read": done + 1,
				"low": line("low"), "high": line("high"), "art": HandPictures.wall.bind(done)}.merged(tune().lay)
		"height":
			page.lines = [line("height"), line("older"), line("keep")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"kept":
			page.lines = [line("end_" + row.pick)]
	return page

## The ends touch the same stop. Each small space on both scales is one millimeter.
class Comparison extends Control:
	func tick(mm: int, wood: bool) -> float:
		return 14 + (mm - (int(RulerQuest.tune().worn_mm) if wood else 0)) * (size.x - 40) / 30.0

	func _draw() -> void:
		var w := size.x - 12
		var ink := BShiftRoom.DARK
		draw_rect(Rect2(2, 2, w - 2, 40), BShiftProps.STEEL)
		draw_rect(Rect2(2, 5, w - 2, 6), BShiftProps.CREAM)
		draw_circle(Vector2(33, 79), 19, BShiftRoom.YELLOW)
		draw_rect(Rect2(33, 60, w - 33, 38), BShiftRoom.YELLOW)
		for i: int in 6:
			var at := Vector2(45 + i * (w - 126) / 5, 79 + i % 3 * 8)
			draw_line(at, at + Vector2(66, -2), BShiftProps.WOOD.lightened(0.2), 1.2, true)
		for wood: bool in [false, true]:
			var missing := int(RulerQuest.tune().worn_mm) if wood else 0
			for i: int in range(missing + int(wood), 31 + missing):
				var x := tick(i, wood)
				var start := Vector2(x, 60 if wood else 42)
				var length := 17 if i % 5 == 0 else 9
				draw_line(start, start + Vector2(0, length if wood else -length), ink, 2)
				if i % 10 == 0:
					draw_string(ScopeTheme.body_font(), Vector2(x - 12, 96 if wood else 22),
						SP811.number(i / 10.0, 0), HORIZONTAL_ALIGNMENT_CENTER, 24, 18, ink)
		for x: float in [tick(10, true), tick(10, false)]:
			draw_line(Vector2(x, 42), Vector2(x, 60), ScopeTheme.TEAL, 2)
		draw_line(Vector2(tick(10, true), 51), Vector2(tick(10, false), 51), ScopeTheme.TEAL, 3)

## A closer look at the pencil marks and Juniper's birds.
class Marks extends Control:
	var stage: String

	func _draw() -> void:
		var ink := BShiftRoom.INK
		draw_rect(Rect2(Vector2.ZERO, size), BShiftProps.CREAM)
		for i: int in 6:
			var p := Vector2(36 + (i % 3) * 11, 22 + i * 18)
			draw_line(p, p + Vector2(85 + i * 4, sin(i) * 4), ink, 3, true)
		for i: int in 2:
			var p := Vector2(size.x - 70 - i * 96, 47 + 46 * i)
			var color := BShiftProps.BLUE if i == 0 else BShiftProps.ROCK
			draw_circle(p, 16, color, true, -1, true)
			draw_circle(p + Vector2(14, -12), 12, color, true, -1, true)
			draw_colored_polygon([p, p + Vector2(-31, -13), p + Vector2(-15, 5)], color)
			draw_circle(p + Vector2(16, -15), 2.8, ink)
			draw_line(p + Vector2(25, -10), p + Vector2(34, -8), BShiftProps.MUSTARD, 5, true)
			draw_arc(p + Vector2(-3, -4), 10, 0, 2.9, 12, ink, 2, true)
		if stage != "":
			draw_string(FrostlineClock.HANDWRITING, Vector2(144, 29), SP811.number(RulerQuest.shown_cm(), 1) + " cm",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 28, ink)
		if stage == "kept":
			draw_line(Vector2(36, 32), Vector2(125, 32), BShiftProps.ROCK, 3)
			draw_string(FrostlineClock.HANDWRITING, Vector2(144, 56), SP811.number(RulerQuest.height_cm(), 1) + " cm",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 28, BShiftProps.ROCK)

class Page extends SideCardUI:
	var comparison := Comparison.new()
	var clock: Button
	var usual: Button

	func _refresh() -> void:
		super._refresh()
		if not usual:
			var columns := _lines.get_parent()
			var left := FieldPanel.stack(columns, 4)
			columns.move_child(left, 0)
			left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			left.add_child(comparison)
			comparison.custom_minimum_size.y = 100
			_lines.reparent(left)
			clock = _shell.key(RulerQuest.line("clock"), RulerQuest.switch.bind(self, FrostlineClockQuest.open_home))
			usual = _shell.key(FrostlineClockQuest.line("older"), RulerQuest.switch.bind(self, SticksUI.open_for.bind("wendell")))
			_shell.footer.move_child(_close, -1)
			_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
		if _shell.note.text in _said:
			_shell.note.text = ""
		var stage: String = GameState.side_state[quest].stage
		comparison.visible = stage == "looked"
		if stage in ["", "asked", "kept"] and not _actions.has_node("Marks"):
			var marks := Marks.new()
			marks.name = "Marks"
			marks.stage = stage
			marks.custom_minimum_size.y = 130
			_actions.add_child(marks)
			_actions.move_child(marks, 0)
		clock.visible = FrostlineClockQuest.offered(GameState) and GameState.side_state[FrostlineClockQuest.ID].stage in ["", "asked"]
		var ring := ScopeTheme.focus_box()
		ring.shadow_size = 0
		for key: Button in [clock, usual]:
			_stops.erase(key)
			if key.visible:
				_stops.append(key)
				key.custom_minimum_size.y = 62
				key.add_theme_stylebox_override("focus", ring)

	func _send(action: StringName, arg: Variant) -> void:
		await super(action, arg)
		if is_inside_tree() and _shell.note.text in _said:
			_shell.note.text = ""

static func switch(page: SideCardUI, open_page: Callable) -> void:
	if Time.get_ticks_msec() < page._hold_until or page._busy:
		return
	var scene := page.get_parent()
	page.queue_free()
	await page.tree_exited
	if is_instance_valid(scene):
		open_page.call(scene)

static func open(from: Node) -> bool:
	if not offered(GameState) or QuestsUI.other_panel_open(from.get_tree()):
		return false
	var page := Page.new()
	page.quest = ID
	page.describe = card
	from.add_child(page)
	return true
