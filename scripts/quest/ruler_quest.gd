class_name RulerQuest
extends SideRules

const ID := "wendells_ruler"
const STAGES: Array[String] = ["asked", "looked", "counted", "sum", "height", "kept"]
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

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) \
		and QuestEngine.is_done(farm, BirthdayQuest.ID) and SticksCase.is_open(farm)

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
			return hint(stage, arg) if row.found & HINT and row.value == arg else ""
		"height": return "" if act == "choose" and arg in PICKS else no
	return no

func step(_farm: Node, row: Dictionary, task: String) -> Dictionary:
	row.stage = "asked" if task == "talk" else "looked"
	return {"row": row, "line": line(row.stage)}

static func hint(stage: String, value: float) -> String:
	if stage == "looked":
		return line("five" if value == tune().whole else "pieces")
	if stage == "counted":
		return line("once" if value == tune().worn_mm else "multiply")
	var added := shown_cm() + excess_mm() / 10.0
	return line("added" if is_equal_approx(value, added) else "convert")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var next := ""
	match row.stage:
		"looked":
			if value == count():
				next = "counted"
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
			page.choices.talk = line("ask")
		"asked":
			page.lines = [line("asked"), line("marks")]
			page.action = &"side_step"
			page.choices.open = line("compare")
		"looked", "counted", "sum":
			page.lines = [line(row.stage), line("question_" + row.stage)]
			page.unit = {"looked": line("unit"), "counted": "mm", "sum": "cm"}[row.stage]
			if row.found & HINT:
				page.explanation = hint(row.stage, row.value)
				page.lines.append(page.explanation)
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
		return 14 + (mm - (int(RulerQuest.tune().worn_mm) if wood else 0)) * (size.x - 28) / 30.0

	func _draw() -> void:
		var w := size.x - 12
		var ink := BShiftRoom.DARK
		draw_rect(Rect2(10, 2, w - 10, 40), BShiftProps.STEEL)
		draw_rect(Rect2(10, 5, w - 10, 6), BShiftProps.CREAM)
		draw_circle(Vector2(33, 79), 19, BShiftRoom.YELLOW)
		draw_rect(Rect2(33, 60, w - 33, 38), BShiftRoom.YELLOW)
		for i: int in 6:
			var at := Vector2(48 + i * 43, 87 + i % 3 * 3)
			draw_line(at, at + Vector2(66, -2), BShiftProps.WOOD, 1.5, true)
		for wood: bool in [false, true]:
			for i: int in range(4 if wood else 0, 34 if wood else 31):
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
		comparison.visible = GameState.side_state[quest].stage == "looked"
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
