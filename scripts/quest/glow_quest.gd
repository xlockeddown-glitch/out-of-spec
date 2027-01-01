class_name GlowQuest
extends SideRules

const ID := "thousand_year_glow"
const ZONE := Shuttle.OUTER_MOONS
const AT := Vector3(-10.98, 0, 11.33)
const STAGES: Array[String] = ["asked", "read", "clean", "halved", "lasts", "boxed"]
const PICKS: Array[String] = ["years", "half", "boots"]
const READINGS := 7
const HINT := 8
static var _last_farm: int
static var _last_ms: int = -1000

static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "glow")

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

static func brightness() -> int:
	return int(tune().lit_lux - tune().cap_lux)

static func half_years() -> float:
	return tune().age_years / log(tune().new_lux / brightness()) * log(2.0)

static func years_left() -> float:
	return half_years() * log(brightness() / tune().min_lux) / log(2.0)

static func words(key: String) -> String:
	var d := tune()
	return line(key).format({"new": SP811.integer(d.new_lux), "lit": SP811.integer(d.lit_lux),
		"cap": SP811.integer(d.cap_lux), "now": SP811.integer(brightness()), "min": SP811.integer(d.min_lux),
		"mid": SP811.integer(int(d.new_lux * 0.5)), "age": SP811.number(d.age_years, 1),
		"half": SP811.number(half_years(), 1), "left": SP811.number(years_left(), 1),
		"whole": SP811.integer(floori(years_left()))})

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["lasts", "boxed"] else ([] as Array[String])

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) \
		and QuestEngine.is_done(farm, FizzSurvey.ID) and farm.lab_gate_open("expedition_permit")

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or who in farm._in_transit or who in farm._beds().in_bed or farm._walkers().is_riding(who):
		return no
	if stage == "":
		var pose := FarStop.pose(farm, who, Shuttle.HULLABALOO, 0)
		if act != "step" or arg != "talk" or pose.is_empty():
			return no
		return "" if TownRounds.in_reach(Hullabaloo.FIZZ, Vector2(pose[0], pose[2]), HullabalooHub.NEAR_M + 0.5) else no
	if not FarStop.at(farm, who, ZONE, AT, 0, tune().reach_m):
		return line("near")
	var row: Dictionary = farm.side_state[ID]
	# A friend's right answer has already turned the page.
	if act == "answer" and _last_farm == farm.get_instance_id() and Time.get_ticks_msec() - _last_ms < 1000 and row.by != who:
		return line("together")
	# A friend may press for a reading that was just taken.
	if act == "read" and stage in ["asked", "read"]:
		var before: int = (1 << arg) - 1
		return "" if arg < 3 and (row.found & before) == before else no
	if stage == "lasts":
		return "" if act == "choose" and arg in PICKS else no
	if act != "answer" or stage not in ["read", "clean", "halved"]:
		return no
	return why(stage, arg) if row.found & HINT and row.value == arg else ""

func step(_farm: Node, row: Dictionary, _verb: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": line("away")}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if row.found == READINGS:
		row.stage = "read"
	return {"row": row, "line": words(["stamp", "beside", "covered"][thing])}

static func why(stage: String, value: float) -> String:
	if stage == "read":
		return line("total" if value == tune().lit_lux else "subtract")
	if stage == "clean":
		return words("age" if value == tune().age_years else "divide")
	return words("count")

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()
	match row.stage:
		"read":
			if value == brightness():
				return {"right": true, "stage": "clean", "found": READINGS, "line": words("lamp")}
		"clean":
			if absf(value - half_years()) <= tune().half_slip + 1e-9:
				return {"right": true, "stage": "halved", "found": READINGS, "line": words("rate")}
		"halved":
			if absf(value - years_left()) <= tune().lasts_slip + 1e-9:
				return {"right": true, "stage": "lasts", "found": READINGS, "line": words("box")}
	return {"right": false, "line": "", "hint": why(row.stage, value), "hint_bit": HINT}

static func ending(pick: String) -> String:
	return words("end_%s" % pick)

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "boxed"
	return {"row": row, "line": ending(pick)}

static func card(row: Dictionary, at_base: bool) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "again": line("again"), "choices": {}}
	if row.stage == "":
		page.lines = [line("intro"), line("claim")]
		page.action = &"side_step"
		page.choices["talk"] = line("ask")
	elif not at_base:
		page.lines = [line("tube"), line("away")]
	elif row.stage == "asked":
		page.action = &"side_read"
		match row.found:
			0:
				page.lines = [line("arrive")]
				page.choices[0] = line("date")
			1:
				page.lines = [words("stamp"), line("stock")]
				page.choices[1] = line("meter")
			3:
				page.lines = [words("stamp"), words("beside")]
				page.choices[2] = line("cap")
	elif row.stage == "lasts":
		page.lines = [words("box")]
		for pick: String in PICKS:
			page.choices[pick] = words(pick)
	elif row.stage == "boxed":
		page.lines = [words(row.pick), ending(row.pick)]
	else:
		match row.stage:
			"read": page.lines = [words("beside"), words("covered"), line("clean")]
			"clean": page.lines = [words("lamp"), line("halved")]
			"halved": page.lines = [words("rate"), words("lasts")]
		page.unit = line("unit_lux" if row.stage == "read" else "unit_years")
		page.cost = true
		if row.found & HINT:
			page.lines.append(why(row.stage, row.value))
	return page

class Bars extends Control:
	func _draw() -> void:
		var light := GlowQuest.brightness()
		var width := size.x / (roundi(GlowQuest.years_left() / GlowQuest.half_years()) + 1)
		var x := 0.0
		while light >= GlowQuest.tune().min_lux:
			var height := (size.y - 6) * light / GlowQuest.brightness()
			draw_rect(Rect2(x + width * 0.16, size.y - height, width * 0.22, height), ScopeTheme.TEAL)
			draw_string(ScopeTheme.body_font(), Vector2(x + width * 0.43, size.y - 6),
				SP811.integer(light) + " " + GlowQuest.line("unit_lux"), HORIZONTAL_ALIGNMENT_LEFT, -1, PhoneZoom.drawn(self, roundi(size.y * 0.43)), ScopeTheme.INK)
			x += width
			light >>= 1

class Page extends SideCardUI:
	func _refresh() -> void:
		super._refresh()
		if is_instance_valid(_number) and _shown[0] == "halved" and not _actions.get_child(0) is Bars:
			var bars := Bars.new()
			_actions.add_child(bars)
			_actions.move_child(bars, 0)
		_fit()

	func _fit() -> void:
		super._fit()
		var window := get_tree().root
		var view := window.get_visible_rect().size
		var scale := minf(window.size.x / view.x, window.size.y / view.y)
		var key := ceilf(48 / scale)
		var font := ceili(14 / scale)
		var pad := is_instance_valid(_number)
		var room := view.x * _phone_right() - PHONE_GAP - 16
		_shell.panel.custom_minimum_size.x = minf(room, maxf(1100, key * (15 if pad else 12) + 120))
		var height := maxf(480, key * 5.6) if pad else key * (4.6 if _stops.size() > 3 else 3.2)
		_scroll.custom_minimum_size.y = minf(view.y - 320, height)
		for label: Label in _lines.get_children():
			label.add_theme_font_size_override("font_size", font)
		_shell.note.add_theme_font_size_override("font_size", font)
		var ring := ScopeTheme.focus_box()
		ring.shadow_size = 0
		for stop: Control in _stops:
			stop.custom_minimum_size = Vector2(key, key)
			stop.add_theme_font_size_override("font_size", ceili(16 / scale))
			stop.add_theme_stylebox_override("focus", ring)
			if stop.get_parent() is HFlowContainer:
				stop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if pad:
			_number.get_parent().get_child(1).add_theme_font_size_override("font_size", font)
			if _actions.get_child(0) is Bars:
				_actions.get_child(0).custom_minimum_size.y = font * 2

static func open(from: Node, at_base: bool) -> void:
	if QuestsUI.other_panel_open(from.get_tree()):
		return
	var page := Page.new()
	page.quest = ID
	page.describe = card.bind(at_base)
	from.add_child(page)
