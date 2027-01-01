class_name PlanBoardUI
extends Control
## The dome plan board (upgradeable lab, Ryan, 2026-11-22): grow the lab to
## the next size (credits + crystal ore, a few days), fit a free space out for
## a discipline, or clear a space to change the layout (a cost and downtime).
## Each discipline's spaces are how many of its jobs fit at once; the
## biggest jobs need a large area. Built in code; numbers come from
## data/economy.json ([PLACEHOLDER]).

signal closed

const TEAL: Color = PaperTheme.GOOD
const AMBER: Color = PaperTheme.WARN
## The picture and the strip's colour of each discipline's row.
const PICTURES: Dictionary = {
	"angle": [&"angle", PaperTheme.LILAC],
	"electrical": [&"meter", PaperTheme.HONEY],
	"humidity": [&"drop", PaperTheme.BLUE],
	"pressure": [&"dial", PaperTheme.MINT],
	"soil moisture": [&"soil", PaperTheme.GREEN],
	"temperature": [&"thermometer", PaperTheme.PEACH],
}
## Both words of the fit-out key are as wide as each other, so the row's chips stand in one line [PLACEHOLDER].
const FIT_WIDE: float = 184.0

var _size_label: Label
var _build_label: Label
var _grow_button: Button
var _areas_box: VBoxContainer
## The prices of the rows' two keys, in sight: a controller cannot hover over them.
var _prices_label: Label
var _column: VBoxContainer
var _shell: DomeShell
var _build_chip: PanelContainer
var _close_button: Button
var _result_label: Label
## What the area rows were built from: money that comes in leaves them alone.
var _shown_areas: Array = []


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	_build()
	hide()
	GameState.lab_changed.connect(_on_lab_changed)
	GameState.one_use_changed.connect(_on_lab_changed)
	GameState.jobs_changed.connect(_on_lab_changed)
	GameState.credits_changed.connect(_refresh_if_open.unbind(1))
	GameState.ore_changed.connect(_refresh_if_open.unbind(1))
	GameState.lab_xp_changed.connect(_refresh_if_open)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed(&"swap_scene"):
		get_viewport().set_input_as_handled()


func open() -> void:
	_result_label.text = ""
	_shell.fit()
	_refresh()
	show()
	# Keyboard and gamepad players start on the first button they can use.
	var first: Button = _first_usable_button()
	if first != null:
		first.grab_focus()


func _first_usable_button() -> Button:
	if not _grow_button.disabled:
		return _grow_button
	for row: Node in _areas_box.get_children():
		for child: Node in row.get_children():
			if child is Button and not (child as Button).disabled:
				return child as Button
	return null


func close() -> void:
	hide()
	closed.emit()


func _build() -> void:
	_shell = DomeShell.new(self, "DOME PLAN BOARD", DomeShell.WIDE, &"house", PaperTheme.BLUE)
	_shell.close.pressed.connect(close)
	_close_button = _shell.close
	_column = _shell.body

	var lab: VBoxContainer = DomeShell.card(_column, PaperTheme.BLUE)
	_size_label = ScopeTheme.label("", PaperTheme.INK, 22)
	_build_chip = DomeShell.chip("BUILDING", DomeShell.CARE)
	lab.add_child(DomeShell.row(_size_label, [_build_chip]))
	_build_label = ScopeTheme.label("", AMBER, 20)
	lab.add_child(_build_label)
	_grow_button = DomeShell.primary(ScopeTheme.button(""))
	_grow_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grow_button.pressed.connect(_on_grow_pressed)
	PadPlace.tag(_grow_button, "grow", true)
	lab.add_child(_grow_button)
	var areas: VBoxContainer = DomeShell.card(_column)
	areas.add_child(ScopeTheme.label("AREAS: each space takes one job at a time. The biggest jobs need a large area.", PaperTheme.MUTED, 18))
	_prices_label = ScopeTheme.label("", PaperTheme.INK, 18)
	_prices_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	areas.add_child(_prices_label)
	# The largest lab has more areas than a big text size leaves room for, so they scroll there.
	_areas_box = _shell.list(areas, 0.46, 0.0)
	_result_label = ScopeTheme.label("", AMBER, 20)
	_column.add_child(_result_label)


## The layout or the jobs changed (a build finished, a job ended, or the
## player acted): an old answer
## on the board no longer holds. The player's own action sets its answer
## right after this.
func _on_lab_changed() -> void:
	if _result_label != null:
		_result_label.text = ""
	_refresh_if_open()


func _refresh_if_open() -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	# The rows are rebuilt, so the button that had keyboard focus gets it back (PadPlace).
	var place: Dictionary = PadPlace.note(_column)
	var spaces: int = GameState.lab_spaces()
	var free_spaces: int = GameState.lab_free_spaces()
	_size_label.text = "%s: %s space%s, %s free.   You have %s CR and %s crystal ore." % [
		GameState.lab_size_name(), SP811.integer(spaces), "" if spaces == 1 else "s", SP811.integer(free_spaces),
		SP811.integer(GameState.credits), SP811.integer(GameState.crystal_ore)]
	_build_label.text = GameState.lab_build_text()
	_build_label.visible = _build_label.text != ""
	_build_chip.visible = _build_label.visible
	var next: Dictionary = GameState.lab_next_size()
	if next.is_empty():
		_grow_button.text = "The lab is at its largest."
		_grow_button.disabled = true
	elif not GameState.lab_build.is_empty():
		_grow_button.text = "One build at a time: wait for this one to finish."
		_grow_button.disabled = true
	elif GameState.lab_gate_note(GameState.lab_size_gate_id(next)) != "":
		_grow_button.text = "GROW TO %s: %s" % [str(next.get("name", "?")).to_upper(),
			GameState.lab_gate_note(GameState.lab_size_gate_id(next))]
		_grow_button.disabled = true
	else:
		var days: int = int(next.get("build_days", 1))
		_grow_button.text = "GROW TO %s: %s spaces  (%s, %s day%s)" % [str(next.get("name", "?")).to_upper(),
			SP811.integer(int(next.get("areas", 0))),
			GameState.lab_cost_text(int(next.get("credits", 0)), int(next.get("ore", 0))),
			SP811.integer(days), "" if days == 1 else "s"]
		_grow_button.disabled = false
	_prices_label.text = "FIT OUT costs nothing. CLEAR ONE costs %s." % GameState.lab_refit_text()
	var areas: Array = _areas()
	if areas != _shown_areas or _areas_box.get_child_count() == 0:
		_shown_areas = areas
		for child: Node in _areas_box.get_children():
			_areas_box.remove_child(child)
			child.queue_free()
		for area: Array in areas:
			_areas_box.add_child(_area_row(area[0], area[1], area[2]))
	PadPlace.put_back(_column, place, _close_button)


## Every discipline with its spaces, its jobs and what clearing a space costs now.
func _areas() -> Array:
	var disciplines: Array = GameState.job_disciplines().keys()
	disciplines.sort()
	return disciplines.map(func(discipline: Variant) -> Array:
		return [str(discipline), GameState.lab_space(str(discipline)), GameState.jobs_in_progress(str(discipline)), GameState.lab_refit_text()])


func _area_row(discipline: String, spaces: int, busy: int) -> HBoxContainer:
	var text: String = "%s: no area" % discipline
	if spaces > 0:
		text = "%s: %s area, %s space%s, %s job%s in progress" % [discipline,
			GameState.lab_area_size(spaces).to_upper(), SP811.integer(spaces), "" if spaces == 1 else "s",
			SP811.integer(busy), "" if busy == 1 else "s"]
	var look: Array = PICTURES.get(discipline, [&"tag", PaperTheme.LILAC])
	var name_label: Label = DomeShell.words(text, look[0], look[1])
	var state: PanelContainer = DomeShell.chip("NO AREA", DomeShell.OFF)
	if spaces > 0:
		state = DomeShell.chip("READY" if busy == 0 else "IN USE" if busy < spaces else "FULL", DomeShell.GOOD if busy < spaces else DomeShell.CARE)
	var fit: Button = DomeShell.key("FIT OUT ONE MORE" if spaces > 0 else "FIT OUT")
	fit.custom_minimum_size.x = FIT_WIDE
	fit.tooltip_text = "Give a free space to %s (free of charge)." % discipline
	PadPlace.tag(fit, "fit:" + discipline)
	fit.pressed.connect(_on_fit_pressed.bind(discipline))
	var clear: Button = DomeShell.key("CLEAR ONE")
	clear.tooltip_text = "Clear one %s space to fit out again: %s." % [discipline, GameState.lab_refit_text()]
	clear.disabled = spaces <= 0
	PadPlace.tag(clear, "clear:" + discipline, true)
	clear.pressed.connect(_on_clear_pressed.bind(discipline))
	return DomeShell.strip(DomeShell.row(name_label, [state, fit, clear]), look[1])


func _on_grow_pressed() -> void:
	_show_result(await FarmCommands.request(&"start_lab_grow"), "Building started. Your areas keep working meanwhile.")


func _on_fit_pressed(discipline: String) -> void:
	_show_result(await FarmCommands.request(&"fit_lab_area", [discipline]), "The %s area has one more space." % discipline)


func _on_clear_pressed(discipline: String) -> void:
	var cost: String = GameState.lab_refit_text()  # before a free refit is used up
	_show_result(await FarmCommands.request(&"clear_lab_area", [discipline]), "Clearing one %s space: %s." % [discipline, cost])


func _show_result(problem: String, done_text: String) -> void:
	_result_label.text = problem if problem != "" else done_text
	_result_label.add_theme_color_override(&"font_color", AMBER if problem != "" else TEAL)
	_refresh()


static func _label(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_font_size_override(&"font_size", font_size)
	return label


static func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override(&"font_size", 20)
	return button


static func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.065, 0.98)
	style.border_color = Color(0.3, 0.45, 0.33, 1)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(30)
	return style
