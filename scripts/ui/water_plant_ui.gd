class_name WaterPlantUI
extends CanvasLayer
## The clean water plant's panel (slice 390): one screen with a page per spot on the pad. At the
## filter, its own pressure-drop gauge and the WD-1 check; at the control panel, the five 4-20 mA
## test points, the range and the balance run; at the clean tank, its level sensor, the dipstick
## and delivery. Everything shown comes from WaterPlant.view or a command's reply, so a guest sees
## what the host sees and never which instrument lies. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"water_plant_screen"
const INK := PaperTheme.INK
## A second paper, for a worksheet lying on a card.
const GOOD := PaperTheme.GOOD
const WARN := PaperTheme.WARN
## The screen stays open this far past a spot's own reach, so a step aside doesn't shut it.
const REACH_SLACK: float = RiverPumpUI.REACH_SLACK
const BODY: int = 24
const SMALL: int = 22
## The spots, in the order a tie goes. Each is a page.
const SPOTS: Array[String] = ["filter", "panel", "tank"]
## The delivery stepper, in liters. [PLACEHOLDER]
const LITERS_STEP: int = 10
const LITERS_START: int = 50

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _panel := PanelContainer.new()
var _header := VBoxContainer.new()
var _body := HBoxContainer.new()
var _message := PlanBoardUI._label("", WARN, SMALL)
## The buttons the pad steps through: the enabled ones, then Close.
var _stops: Array[Button] = []
## Every button on the page by its key, enabled or not, and why a locked one is locked.
var _buttons: Dictionary = {}
var _reasons: Dictionary = {}
var _close: Button
var _from: Node
## The page shown: "filter", "panel" or "tank".
var _page: String = "panel"
## The range the stepper will set (-1 until the first view gives the nameplate's).
var _urv: int = -1
var _liters: int = LITERS_START
## The last view shown (tests read it).
var shown: Dictionary = {}
## On a guest, the host's own view from its last answer. The answer comes before the farm it
## changed does, so this stands in until that arrives (_changed()).
var _ahead: Dictionary = {}
## The cistern room and WD-1 ownership the page was last drawn with (they change off river_changed).
var _watched: Array = []


static func line(key: String) -> String:
	return WaterPlant.line(key)


## Where a spot stands, or Vector2.INF for no spot.
static func spot_at(spot: String) -> Vector2:
	match spot:
		"filter":
			return WaterPlant.FILTER_AT
		"panel":
			return WaterPlant.PANEL_AT
		"tank":
			return WaterPlant.TANK_AT
	return Vector2.INF


## The plant spot nearest `at` ("filter", "panel" or "tank"; a tie goes in that order), or ""
## when none is within reach.
static func nearer_spot(at: Vector2) -> String:
	if not at.is_finite():
		return ""
	var best: String = ""
	var best_m: float = INF
	for spot: String in SPOTS:
		var metres: float = at.distance_to(spot_at(spot))
		# Within a millimetre is a tie, which goes to the spot listed first.
		if metres < best_m - 0.001:
			best = spot
			best_m = metres
	return best if best_m <= WaterPlant.REACH_M else ""


## "" when the local player stands on foot by a plant spot, or why not.
static func reach_problem() -> String:
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite():
		return line("on_foot")
	if nearer_spot(at) == "":
		return line("too_far")
	return ""


## Opens the panel on the page for the spot the local player stands at. True when it is open.
static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var screen := WaterPlantUI.new()
	screen._page = nearer_spot(ClaimCase.foot_of(GameState, GameState.local_player_id))
	screen._from = from
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(screen)
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = PaperTheme.theme()
	add_child(shade)
	_panel.theme_type_variation = ScopeTheme.SHELL
	shade.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	_header.add_theme_constant_override(&"separation", 8)
	column.add_child(_header)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 18)
	column.add_child(_body)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.set_meta(&"station_key", "close")
	PaperTheme.tint(_close, PaperTheme.PEACH)
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.river_changed.connect(_changed)
	GameState.downstream_changed.connect(_changed)
	_fit()
	_refresh()


func _wanted() -> Vector2:
	var extent := get_viewport().get_visible_rect().size
	return Vector2(minf(1400, extent.x - 24), minf(860, extent.y - 24))


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	_panel.size = _wanted()
	_panel.position = (extent - _panel.size) * 0.5


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


## Shuts the screen past the page's reach and slack, and turns to the page of the spot the
## player walks up to.
func _process(_delta: float) -> void:
	# Labels that are still narrow ask for a very tall panel, and it stays that tall once they are wide.
	if _panel.size.y > maxf(_wanted().y, _panel.get_combined_minimum_size().y) + 1.0:
		_fit()
	# The rows inside keep their old height too, until they are laid out again.
	var column := _body.get_parent() as Container
	if column.size.y > _panel.size.y or _body.position.y + _body.size.y > column.size.y + 1.0:
		_panel.queue_sort()
		column.queue_sort()
	if _closing:
		return
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite() or at.distance_to(spot_at(_page)) > WaterPlant.REACH_M + REACH_SLACK:
		close()
		return
	var near: String = nearer_spot(at)
	if near != "" and near != _page and not _busy:
		_page = near
		_refresh()
		return
	# Room in the cistern and owning the WD-1 change outside river_changed: keep the buttons true.
	var watched: Array = [WaterPlant.farm_room_l(GameState), RiverPump.owns_wd1(GameState)]
	if watched != _watched and not _busy:
		# Remembered only once drawn: a change that lands while busy is caught on the next frame.
		_watched = watched
		_refresh()


func _view() -> Dictionary:
	return WaterPlant.view(GameState) if _ahead.is_empty() else _ahead


## Keeps what a host's answer says about the plant, when this farm has not caught up with it.
func _take(answer: Variant) -> void:
	_message.text = PlayerText.glue(said_by(answer))
	var told: Variant = (answer as Dictionary).get("view") if answer is Dictionary else null
	var here: Variant = (GameState.river_state as Dictionary).get("plant")
	_ahead = told if FarmCommands.guest and told is Dictionary and told.get("plant") != here else {}


func _changed() -> void:
	_ahead = {}
	if not _busy:
		_refresh()


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = focused.get_meta(&"station_key", "") if focused != null else ""
	var index := PadPlace.button_index(_stops, focused)
	_clear(_header)
	_clear(_body)
	_stops.clear()
	_buttons.clear()
	_reasons.clear()
	var view: Dictionary = _view()
	shown = view
	if _urv < 0:
		_urv = _range_clamped(roundi(float(view.get("range_hi_lpm", 60.0))), view)
	var title_key: String = "ui_panel_title"
	var picture: StringName = &"meter"
	var color: Color = PaperTheme.HONEY
	match _page:
		"filter":
			title_key = "ui_filter_title"
			picture = &"dial"
			color = PaperTheme.MINT
		"tank":
			title_key = "ui_tank_title"
			picture = &"drop"
			color = PaperTheme.BLUE
	var title := ScopeTheme.label(line(title_key), PaperTheme.TITLE_INK)
	title.theme_type_variation = ScopeTheme.TITLE
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_header.add_child(title)
	PaperTheme.dress_title(title, picture, color)
	_summary(view)
	match _page:
		"filter":
			_filter_page(view)
		"tank":
			_tank_page(view)
		_:
			_panel_page(view)
	var target: Button = _close
	if focused != _close and not _stops.is_empty():
		target = _stops[clampi(index, 0, _stops.size() - 1)]
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			target = button
	_stops.append(_close)
	target.grab_focus()


func _card(parent: Control, color: Color = PaperTheme.HONEY) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = 10
	panel.add_theme_stylebox_override(&"panel", PaperTheme.pastel_box(color))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	panel.add_child(column)
	return column


func _text(parent: Control, said: String, size: int = BODY, color: Color = INK) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


## One cell of a table: short, so it keeps to one line.
func _cell(parent: Control, said: String, color: Color = INK) -> Label:
	var label := _text(parent, said, SMALL, color)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_FILL
	return label


## A button; a locked one is left out of the pad's stops and says why beneath it.
func _button(parent: Control, key: String, caption: String, action: Callable, locked: bool = false, reason: String = "") -> Button:
	var button := PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 52
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", PaperTheme.MUTED)
	button.set_meta(&"station_key", key)
	button.disabled = locked
	_buttons[key] = button
	if locked and reason != "":
		var holder := VBoxContainer.new()
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		holder.add_theme_constant_override(&"separation", 2)
		parent.add_child(holder)
		holder.add_child(button)
		_text(holder, reason, SMALL, PaperTheme.BAD)
		button.tooltip_text = PlayerText.glue(reason)
		_reasons[key] = reason
	else:
		parent.add_child(button)
	if not locked:
		_stops.append(button)
		button.pressed.connect(action)
	return button


## A button by its key, enabled or locked (tests press them), or null.
func button_for(key: String) -> Button:
	if _buttons.has(key):
		return _buttons[key] as Button
	if _close != null and key == "close":
		return _close
	return null


## Why the button with this key is locked ("" when it is not, or there is none).
func reason_for(key: String) -> String:
	return str(_reasons.get(key, ""))


## The chip for a check: not done yet, checked out, or not.
func _chip(parent: Control, tried: bool, ok: bool) -> void:
	var said: String = line("ui_chip_unchecked")
	var color: Color = PaperTheme.MUTED
	if tried:
		said = line("ui_chip_ok") if ok else line("ui_chip_bad")
		color = GOOD if ok else PaperTheme.BAD
	var chip := _text(parent, said, SMALL, color)
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


static func _plant_of(view: Dictionary) -> Dictionary:
	return view.get("plant", {}) as Dictionary


static func _part(view: Dictionary, key: String) -> Dictionary:
	return _plant_of(view).get(key, {}) as Dictionary


static func _legal(view: Dictionary, key: String) -> bool:
	return bool((view.get("legal", {}) as Dictionary).get(key, false))


static func _hours(view: Dictionary, job: String) -> String:
	return Shuttle.span_text(float((view.get("hours", {}) as Dictionary).get(job, 0.0)))


## The plant's own summary, on every page: running or not and what its instruments say.
func _summary(view: Dictionary) -> void:
	var plant: Dictionary = _plant_of(view)
	var card := _card(_header, PaperTheme.GREEN if bool(view.get("running", false)) else PaperTheme.PEACH)
	var running: bool = bool(view.get("running", false))
	_text(card, line("ui_running") if running else line("ui_idle"), BODY, GOOD if running else WARN)
	_text(card, line("ui_summary") % [SP811.number(float(plant.get("made", 0.0)), 0), str(int(plant.get("eff", 0))),
		SP811.number(float(view.get("level_shown", 0.0)), 1), SP811.number(float(view.get("tank_cap_l", 0.0)), 0),
		SP811.number(float(plant.get("sent", 0.0)), 0), SP811.number(float(plant.get("sold", 0.0)), 0)], SMALL)
	# Slice 391: alone on the farm, Rick reads the panel out while you work at the filter or the tank.
	var read_out: String = DownstreamCase.solo_line(GameState) if _page != "panel" else ""
	if read_out != "":
		_text(card, read_out, SMALL)


# --- At the filter ----------------------------------------------------------------

func _filter_page(view: Dictionary) -> void:
	var filter: Dictionary = _part(view, "filter")
	var ref: float = float(filter.get("ref", -1.0))
	var left := _card(_body, PaperTheme.BLUE)
	var heading := _text(left, line("ui_filter_gauge"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var reading := _text(left, line("ui_kpa") % SP811.number(float(filter.get("gauge", 0.0)), 1), 44)
	reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(left, line("ui_filter_limit") % SP811.number(float(view.get("dp_limit_kpa", 0.0)), 0), SMALL)
	_text(left, line("ui_filter_ref") % SP811.number(ref, 1) if ref >= 0.0 else line("ui_filter_ref_none"))
	_chip(left, ref >= 0.0, bool(filter.get("ok", false)))
	_text(left, line("ui_swaps") % str(int(filter.get("swaps", 0))), SMALL)
	var right := _card(_body)
	right.add_theme_constant_override(&"separation", 12)
	var check_why: String = line("no_wd1") if not bool(view.get("owns_wd1", false)) else line("no_flow")
	_button(right, "filter_check", line("ui_filter_check") % _hours(view, "filter_check"), _filter_check,
		not _legal(view, "plant_filter_check"), check_why)
	var service_why: String = line("check_first") if ref < 0.0 else line("filter_fine")
	_button(right, "filter_service", line("ui_filter_service") % _hours(view, "filter_service"), _filter_service,
		not _legal(view, "plant_filter_service"), service_why)


# --- At the control panel -----------------------------------------------------------

func _panel_page(view: Dictionary) -> void:
	var panel: Dictionary = _part(view, "panel")
	var points: Dictionary = panel.get("points", {}) as Dictionary
	var mas: Array = view.get("mas", WaterPlant.MAS) as Array
	var hi: float = float(view.get("range_hi_lpm", 0.0))
	var left := _card(_body, PaperTheme.BLUE)
	_text(left, line("ui_nameplate") % SP811.number(hi, 0), SMALL)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 4)
	left.add_child(grid)
	for heading: String in [line("ui_col_ma"), line("ui_col_shown"), line("ui_col_expected"), line("ui_col_diff"), ""]:
		_cell(grid, heading, PaperTheme.MUTED)
	for each: Variant in mas:
		var ma: int = int(each)
		var expected: float = float(ma - 4) / 16.0 * hi
		_cell(grid, line("ui_ma") % str(ma))
		if points.has(str(ma)):
			var got: float = float(points[str(ma)])
			_cell(grid, line("ui_lpm") % SP811.number(got, 1))
			_cell(grid, line("ui_lpm") % SP811.number(expected, 1))
			_cell(grid, SP811.number(got - expected, 1))
		else:
			_cell(grid, line("ui_not_fed"), PaperTheme.MUTED)
			_cell(grid, line("ui_lpm") % SP811.number(expected, 1))
			_cell(grid, "")
		var feed := _button(grid, "feed_%d" % ma, line("ui_feed") % [str(ma), _hours(view, "feed")], _feed.bind(ma),
			not _legal(view, "plant_feed"))
		feed.add_theme_font_size_override(&"font_size", SMALL)
		feed.autowrap_mode = TextServer.AUTOWRAP_OFF
		feed.custom_minimum_size.y = 44
	_chip(left, points.size() >= mas.size(), bool(panel.get("ok", false)))
	var right := _card(_body)
	right.add_theme_constant_override(&"separation", 10)
	_text(right, line("ui_range") % str(_urv))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	right.add_child(row)
	_button(row, "range_down", line("ui_minus"), _step_range.bind(-1), _urv <= roundi(float(view.get("urv_min", 0.0))), line("ui_range_end"))
	_button(row, "range_up", line("ui_plus"), _step_range.bind(1), _urv >= roundi(float(view.get("urv_max", 0.0))), line("ui_range_end"))
	_button(right, "set_range", line("ui_set_range") % [str(_urv), _hours(view, "set_range")], _set_range,
		not _legal(view, "plant_set_range"))
	_text(right, line("ui_balance_word"), SMALL)
	_button(right, "balance", line("ui_balance") % _hours(view, "balance"), _balance, not _legal(view, "plant_balance"), line("not_ready"))
	_balance_sheet(right, _part(view, "balance"))


func _balance_sheet(parent: Control, run: Dictionary) -> void:
	if run.is_empty():
		_text(parent, line("ui_bal_none"), SMALL, PaperTheme.MUTED)
		return
	var card := _card(parent, PaperTheme.LILAC)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 16)
	grid.add_theme_constant_override(&"v_separation", 2)
	card.add_child(grid)
	_text(grid, line("ui_bal_in") % SP811.number(float(run.get("in", 0.0)), 1), SMALL)
	_text(grid, line("ui_bal_clean") % SP811.number(float(run.get("clean", 0.0)), 1), SMALL)
	_text(grid, line("ui_bal_waste") % SP811.number(float(run.get("waste", 0.0)), 1), SMALL)
	_text(grid, line("ui_bal_gap") % SP811.number(float(run.get("gap", 0.0)), 1), SMALL)
	var ok: bool = bool(run.get("ok", false))
	_text(card, line("ui_bal_ok") if ok else line("ui_bal_bad"), BODY, GOOD if ok else PaperTheme.BAD)


func _range_clamped(urv: int, view: Dictionary) -> int:
	var step: int = maxi(roundi(float(view.get("urv_step", 1.0))), 1)
	var low: int = roundi(float(view.get("urv_min", 0.0)))
	var high: int = roundi(float(view.get("urv_max", 0.0)))
	return clampi(low + roundi(float(urv - low) / step) * step, low, high)


func _step_range(by: int) -> void:
	if _busy or _closing:
		return
	var step: int = maxi(roundi(float(shown.get("urv_step", 1.0))), 1)
	_urv = _range_clamped(_urv + by * step, shown)
	_refresh()


# --- At the clean tank --------------------------------------------------------------

func _tank_page(view: Dictionary) -> void:
	var level: Dictionary = _part(view, "level")
	var dip: float = float(level.get("dip", -1.0))
	var left := _card(_body, PaperTheme.BLUE)
	left.add_theme_constant_override(&"separation", 10)
	var heading := _text(left, line("ui_tank_word"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var reading := _text(left, line("ui_level") % [SP811.number(float(level.get("shown", 0.0)), 1),
		SP811.number(float(view.get("tank_cap_l", 0.0)), 0)], 32)
	reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(left, line("ui_dip") % SP811.number(dip, 0) if dip >= 0.0 else line("ui_dip_none"))
	_chip(left, dip >= 0.0, bool(level.get("ok", false)))
	_button(left, "dip", line("ui_dip_button") % _hours(view, "dip"), _dip, not _legal(view, "plant_dip"))
	var zero_why: String = line("dip_first") if dip < 0.0 else line("level_fine")
	_button(left, "zero_level", line("ui_zero") % _hours(view, "zero_level"), _zero_level, not _legal(view, "plant_zero_level"), zero_why)
	var right := _card(_body)
	right.add_theme_constant_override(&"separation", 10)
	_text(right, line("ui_deliver_word"))
	_text(right, line("ui_liters") % str(_liters))
	var cap: int = roundi(float(view.get("tank_cap_l", 0.0)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	right.add_child(row)
	_button(row, "liters_down", line("ui_minus"), _step_liters.bind(-1), _liters <= LITERS_STEP, line("ui_liters_end"))
	_button(row, "liters_up", line("ui_plus"), _step_liters.bind(1), _liters >= cap, line("ui_liters_end"))
	var price: float = float(view.get("price_cr_per_l", 0.0))
	_text(right, line("ui_price") % [SP811.number(price, 1), SP811.integer(floori(_liters * price)), str(_liters)], SMALL)
	_text(right, line("ui_farm_room") % SP811.number(float(view.get("farm_room_l", 0.0)), 0), SMALL)
	var running: bool = bool(view.get("running", false))
	var farm_why: String = line("cistern_full") if running else line("not_running")
	_button(right, "send_farm", line("ui_send_farm"), _deliver.bind("farm"), not _legal(view, "plant_deliver_farm"), farm_why)
	_button(right, "sell_colony", line("ui_sell_colony"), _deliver.bind("colony"), not _legal(view, "plant_deliver_colony"), line("not_running"))


func _step_liters(by: int) -> void:
	if _busy or _closing:
		return
	var cap: int = maxi(roundi(float(shown.get("tank_cap_l", 0.0))), LITERS_STEP)
	_liters = clampi(_liters + by * LITERS_STEP, LITERS_STEP, cap)
	_refresh()


# --- Asking the host ----------------------------------------------------------------

## What a reply says: the host's line, or a refusal's reason.
static func said_by(answer: Variant) -> String:
	return RiverPumpUI.said_by(answer)


## Locks the buttons while the host answers. False when a job is already out or the screen is closing.
func _begin() -> bool:
	if _busy or _closing:
		return false
	_busy = true
	for button: Button in _buttons.values():
		button.disabled = true
	_message.text = PlayerText.glue(line("ui_busy"))
	return true


## Shows the host's reply and puts the buttons back to what is legal now.
func _settle(answer: Variant) -> void:
	if _closing or not is_inside_tree():
		return
	_busy = false
	_take(answer)
	_refresh()


func _filter_check() -> void:
	if not _begin():
		return
	_settle(await FarmCommands.request(&"plant_filter_check", []))


func _filter_service() -> void:
	if not _begin():
		return
	_settle(await FarmCommands.request(&"plant_filter_service", []))


func _feed(ma: int) -> void:
	if not _begin():
		return
	_settle(await FarmCommands.request(&"plant_feed", [ma]))


func _set_range() -> void:
	if not _begin():
		return
	_settle(await FarmCommands.request(&"plant_set_range", [_urv]))


func _balance() -> void:
	if not _begin():
		return
	_settle(await FarmCommands.request(&"plant_balance", []))


func _dip() -> void:
	if not _begin():
		return
	_settle(await FarmCommands.request(&"plant_dip", []))


func _zero_level() -> void:
	if not _begin():
		return
	_settle(await FarmCommands.request(&"plant_zero_level", []))


func _deliver(dest: String) -> void:
	if not _begin():
		return
	var got: Variant = await FarmCommands.request(&"plant_deliver", [dest, _liters])
	# The phone stops sending the player here until something they can see has changed.
	if got is Dictionary and got.get("line") == WaterPlant.line("tank_heel"):
		GameState._tank_refused = WhatNow.tank_mark(GameState)
	_settle(got)


# --- Keys and pad -----------------------------------------------------------------

var _stick_push := Controls.Stick.new()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _stick_push.repeat(event):
		return
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	for side: StringName in [&"ui_left", &"ui_right"]:
		if event.is_action_pressed(side) and _page != "filter":
			var by: int = -1 if side == &"ui_left" else 1
			if _page == "panel":
				_step_range(by)
			else:
				_step_liters(by)
			return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var direction := 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
