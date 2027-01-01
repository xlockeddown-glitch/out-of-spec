class_name IceEchoQuest
extends SideRules

const ID := "how_thick_is_the_ice"
const ZONE := Shuttle.OUTER_MOONS
const STAGES: Array[String] = ["asked", "tapped", "speed", "thick", "why", "mapped"]
const PICKS: Array[String] = ["ice", "fish", "robot"]
const READINGS := 7
const HINT := 8
const BOTH := -1.0
const SLOW := -2.0
const TWO := -3.0

static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "ice_echo")

static func flag() -> Vector3:
	var at: Array = tune().flag_m
	return Vector3(at[0], 0, at[1])

static func speed() -> float:
	return 2 * tune().hole_m * 1000.0 / tune().hole_ms

static func thickness() -> float:
	return speed() * tune().flag_ms / 2000.0

static func line(key: String) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"):
		return words
	var d := tune()
	return words.format({"hole": SP811.number(d.hole_m, 1), "both": SP811.number(d.hole_m * 2, 1),
		"first": SP811.number(d.hole_ms, 1), "second": SP811.number(d.flag_ms, 1),
		"seconds": SP811.number(d.hole_ms / 1000, 3), "time": SP811.number(d.flag_ms / 1000, 3),
		"speed": SP811.number(speed(), 0), "trip": SP811.number(thickness() * 2, 0), "thick": SP811.number(thickness(), 0)})

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["why", "mapped"] else ([] as Array[String])

# Pim asks these two himself, so he takes the answers at the ship as well as by radio.
const TALKS: Array[String] = ["thick", "why"]

static func can_ask(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) \
		and (farm.side_state[ID].stage == "" or farm.side_state[ID].stage in TALKS)

static func _by_pim(farm: Node, who: String) -> bool:
	if farm.place_of(who) != ZonePresence.FARM or farm._walkers().is_in_area(who) or GalleryQuests.pim_in_gallery(farm) \
			or farm.is_camping(who) or who in farm._in_transit:
		return false
	return ClaimCase.foot_of(farm, who).distance_to(SecondCase.spot("pim")) <= SecondCase.REACH_M

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not farm.quest_state.has(ID) or QuestEngine.is_done(farm, ID) or not QuestEngine.is_done(farm, PimMapQuest.ID) \
			or not QuestEngine.is_done(farm, GalleryQuests.ID) or not farm.lab_gate_open("expedition_permit") \
			or who in farm._beds().in_bed or farm._walkers().is_riding(who):
		return no
	if stage == "":
		return "" if act == "step" and arg == "talk" and _by_pim(farm, who) else no
	if not (stage in TALKS and _by_pim(farm, who)) and not FarStop.at(farm, who, ZONE, flag(), 0, tune().reach_m):
		return line("near")
	var row: Dictionary = farm.side_state[ID]
	if act == "read" and stage in ["asked", "tapped"] and arg in range(3):
		var prior: int = (1 << arg) - 1
		return "" if row.found & prior == prior else no
	if stage == "why":
		return "" if act == "choose" and arg in PICKS else no
	if act != "answer" or stage not in ["tapped", "speed", "thick"]:
		return no
	# A second copy of the speed must not count as a guess at the thickness.
	if stage == "speed" and absf(arg - speed()) <= tune().speed_slip:
		return line("rate")
	if stage == "thick" and arg not in [BOTH, SLOW, TWO]:
		return no
	return hint(stage, arg) if row.found & HINT and row.value == arg else ""

func step(_farm: Node, row: Dictionary, _verb: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": line("away")}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if row.found == READINGS:
		row.stage = "tapped"
	return {"row": row, "line": line(["depth", "first", "second"][thing])}

static func hint(stage: String, value: float) -> String:
	match stage:
		"tapped": return line("one_way" if is_equal_approx(value * 2, speed()) else "divide")
		"speed": return line("whole" if is_equal_approx(value, thickness() * 2) else "halve")
	return line("same" if value == SLOW else "once")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var right := false
	match row.stage:
		"tapped": right = absf(value - speed()) <= tune().speed_slip
		"speed": right = absf(value - thickness()) <= tune().thick_slip + 1e-9
		"thick": right = value == BOTH
	if not right:
		return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}
	return {"right": true, "stage": STAGES[STAGES.find(row.stage) + 1], "found": READINGS,
		"line": line({"tapped": "rate", "speed": "why", "thick": "draw"}[row.stage])}

static func ending(pick: String) -> String:
	return line("end_%s" % pick)

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "mapped"
	return {"row": row, "line": ending(pick)}

static func card(row: Dictionary, at_base: bool) -> Dictionary:
	var page := {"title": line("title"), "again": line("again"), "lines": [], "choices": {}}
	page.in_person = not at_base
	if row.stage == "":
		page.lines = [line("intro"), line("ask")]
		page.action = &"side_step"
		page.choices["talk"] = line("help")
	elif not at_base and row.stage != "mapped" and row.stage not in TALKS:
		page.lines = [line("gear"), line("away")]
	elif row.stage == "asked":
		page.action = &"side_read"
		match row.found:
			0:
				page.lines = [line("arrive")]
				page.choices[0] = line("tag")
			1:
				page.lines = [line("depth")]
				page.choices[1] = line("hole_tap")
			3:
				page.lines = [line("depth"), line("first")]
				page.choices[2] = line("flag_tap")
	elif row.stage == "why":
		page.lines = [line("draw")]
		for pick: String in PICKS:
			page.choices[pick] = line(pick)
	elif row.stage == "mapped":
		page.lines = [ending(row.pick)]
	else:
		match row.stage:
			"tapped":
				page.lines = [line("second"), line("speed")]
				page.unit = "m/s"
			"speed":
				page.lines = [line("rate"), line("thick")]
				page.unit = "m"
			"thick":
				page.lines = [line("why")]
				page.action = &"side_answer"
				page.choices = {SLOW: line("slow"), BOTH: line("twice"), TWO: line("two")}
		page.cost = true
		if row.found & HINT:
			page.lines.append(hint(row.stage, row.value))
	return page

class Sketch extends Control:
	const MapArt := preload("res://scripts/world/ice_map.gd")

	func _draw() -> void:
		var w := size.x
		draw_rect(Rect2(Vector2.ZERO, size), MapArt.PAPER)
		for i: int in 4:
			var y := 35 + i * 8
			draw_polyline(PackedVector2Array([Vector2(14, y), Vector2(w * 0.3, y - 4), Vector2(w * 0.7, y + 4),
				Vector2(w - 14, y)]), MapArt.INK if i == 3 else MapArt.BLUE, 5, true)
		draw_polyline(PackedVector2Array([Vector2(84, 32), Vector2(82, 7), Vector2(116, 18), Vector2(83, 22)]), MapArt.RED, 4, true)
		draw_string(FrostlineClock.HANDWRITING, Vector2(0, 114), IceEchoQuest.mark(true), HORIZONTAL_ALIGNMENT_CENTER, w, 48, MapArt.RED.darkened(0.2))

static func mark(draft: bool) -> String:
	return PlayerText.glue(SP811.number(thickness() * (2 if draft else 1), 0) + (" m???" if draft else " m"))

class Trace extends Control:
	var gap: float

	func _draw() -> void:
		var y := size.y * 0.68
		draw_line(Vector2(0, y), Vector2(size.x, y), ScopeTheme.INK_MUTED, 2)
		for i: int in 2:
			var x := size.x * (0.12 + i * 0.76 * gap)
			var ink := ScopeTheme.AMBER if i == 0 else ScopeTheme.TEAL
			var wave := PackedVector2Array()
			for j: int in range(-30, 31):
				var t := j / 30.0
				wave.append(Vector2(x + 26 * t, y - 18 * cos(t * 11) * (1 - absf(t))))
			draw_polyline(wave, ink, 3, true)
			draw_string(ScopeTheme.body_font(), Vector2(x - 30, 18), IceEchoQuest.line("tap" if i == 0 else "echo"),
				HORIZONTAL_ALIGNMENT_CENTER, 60, 18, ink)

class Page extends SideCardUI:
	var trace := Trace.new()
	var at_base: bool

	func _refresh() -> void:
		super._refresh()
		if not trace.is_inside_tree():
			var columns := _lines.get_parent()
			var left := FieldPanel.stack(columns, 4)
			columns.move_child(left, 0)
			left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_lines.reparent(left)
			left.add_child(trace)
			trace.custom_minimum_size.y = 66
		var row: Dictionary = GameState.side_state[quest]
		if row.stage == "" and _actions.get_child_count() == 1:
			var sketch := Sketch.new()
			sketch.custom_minimum_size.y = 132
			_actions.add_child(sketch)
			_actions.move_child(sketch, 0)
		trace.visible = at_base and (row.stage == "asked" and row.found == 3 or row.stage in ["tapped", "speed"])
		trace.gap = IceEchoQuest.tune().hole_ms / IceEchoQuest.tune().flag_ms if row.stage in ["asked", "tapped"] else 1.0
		trace.queue_redraw()
		if row.found & HINT and (at_base or row.stage in TALKS):
			_lines.get_child(-1).add_theme_color_override("font_color", ScopeTheme.AMBER)

static func open(from: Node, at_base: bool) -> void:
	if QuestsUI.other_panel_open(from.get_tree()):
		return
	var page := Page.new()
	page.quest = ID
	page.at_base = at_base
	page.describe = card.bind(at_base)
	from.add_child(page)
