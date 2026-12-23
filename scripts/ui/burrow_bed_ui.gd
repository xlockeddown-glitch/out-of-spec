class_name BurrowBedUI
extends CanvasLayer
## Taddy Marrow's two pages in Burrow End (slice 511): her potting bench, where the leads are buried and
## read, and her beds, where a depth, water and pipe are chosen for each kind. Every change goes through
## FarmCommands; the rules are BurrowSoil's. Nothing here says whether a bed will fit before it is dug.
## Once all six beds are right (slice 512, BurrowHomes) each bay shows who could move in, or who lives there.
## Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"burrow_screen"
const BENCH: String = "bench"
const BAYS: String = "bays"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const BODY: int = 24
const SMALL: int = 22
const SOUND_DB: float = -8.0  # [PLACEHOLDER]
const SOUNDS: Dictionary[String, AudioStream] = {
	BurrowHomes.COMPANY_SOUND: preload("res://assets/sounds/door_wipe.wav"),
	"page": preload("res://assets/sounds/door_wipe.wav"),
	"good": preload("res://assets/sounds/door_better.wav"),
	"bad": preload("res://assets/sounds/door_unclear.wav"),
}
## Each dial's small and large nudges, and its ends. Water is in half liters.
const NUDGES: Dictionary[String, Array] = { "depth": [-10, -5, 5, 10], "water": [-4, -1, 1, 4], "pipe": [-5, -1, 1, 5] }
const ENDS: Dictionary[String, Vector2i] = {
	"depth": Vector2i(BurrowSoil.DEPTH_MIN, BurrowSoil.DEPTH_MAX), "water": Vector2i(0, BurrowSoil.WATER_MAX),
	"pipe": Vector2i(BurrowSoil.PIPE_MIN, BurrowSoil.PIPE_MAX),
}
## Where the dials of an undug bed start. Dry soil is right for no kind.
const START: Dictionary = { "depth": 5, "water": 0, "pipe": 26 }
const BENCH_DEPTH: int = 20

var station: String = BENCH
## The bed page's chosen bay.
var kind: String = BurrowSoil.KINDS[0]
var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _bench_dial: Dictionary = { "depth": BENCH_DEPTH }
## This player's dials for each bay. Nobody else's doing moves them.
var _dials: Dictionary[String, Dictionary] = {}
var _shade: ColorRect = ColorRect.new()
var _center: CenterContainer = CenterContainer.new()
var _panel: PanelContainer = PanelContainer.new()
var _buttons: Dictionary[String, Button] = {}
var _values: Dictionary[String, Label] = {}
var _leads: Array[Label] = []
var _hidden_until_probes: Control
var _before: Label
var _band: Label
var _records: Label
var _move_says: Label
var _says: Label
var _trees: Label
var _home_box: VBoxContainer
var _count_row: HBoxContainer
var _who: Label
var _ask_says: Label
var _count_says: Label
var _wait_says: Label
## Keep this player's choice even when somebody else changes the rack.
var _counts: Dictionary[String, int] = {}
## The count "Settle" was pressed for, or 0. "Yes, settle them" shows only then.
var _armed: int = 0
## The bay whose walk the host held back for company, or "".
var _company: String = ""
## Whether the chosen bay's group was out on its walk, and what they waited for, as last drawn.
var _walking: bool = false
var _waits_for: String = ""
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()
## The hours each lead has left, as last drawn.
var _hours: Array[int] = []
## The chosen bay's bed as last drawn, and the hint shown for it.
var _seen_bed: Dictionary = {}
var _hint: String = ""
## The leads as last seen, and which of them a friend has placed since: the next press on one only says so.
var _seen_leads: Array = []
var _by_friend: Array[bool] = [false, false, false]
## My newest bury, { lead, depth, answered }, until the farm shows it. A guest's farm can show it after the answer.
var _my_bury: Dictionary = {}


static func line(key: String) -> String:
	return BurrowCase.line("page/" + key)


static func reach_problem(where: String) -> String:
	return BurrowSoil.reach_problem(GameState, GameState.local_player_id, where)


static func open_for(from: Node, where: String) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem(where) != "":
		return false
	var panel := BurrowBedUI.new()
	panel.station = where
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(panel)
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_to_group(QuestsUI.MODAL_GROUP)
	_shade.theme = ScopeTheme.theme()
	_shade.color = Color(0.08, 0.05, 0.08, 0.68)
	add_child(_shade)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override(&"panel", style)
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(_center)
	_center.add_child(_panel)
	var column: VBoxContainer = _column(_panel, 8)
	_text(column, line(station), 32, ScopeTheme.INK)
	if station == BENCH:
		_build_bench(column)
	else:
		_build_bays(column)
	var footer: HBoxContainer = _row(column)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.custom_minimum_size = Vector2(700, 72)
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.burrow_end_changed.connect(_changed)
	GameState.pairing_changed.connect(_changed)
	_sound.volume_db = SOUND_DB
	add_child(_sound)
	_fit()
	_seen_leads = (GameState.burrow_end_state["probes"] as Array).duplicate(true)
	_show_hint()
	_refresh()


func _build_bench(parent: Control) -> void:
	_text(parent, line("bench_says") % [_num(BurrowSoil.MIDDLE_C), _num(BurrowSoil.TADDY_U)], SMALL, ScopeTheme.INK)
	_text(parent, "\"" + line("offsets") + "\"", SMALL, ScopeTheme.INK)
	var page: HBoxContainer = _row(parent)
	var left: VBoxContainer = _column(page, 8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dial_row(left, "depth")
	for lead: int in BurrowSoil.LEADS:
		var card: VBoxContainer = _card(left)
		_leads.append(_text(card, "", SMALL))
		var keys: HBoxContainer = _row(card)
		_button(keys, "bury_%d" % lead, "").pressed.connect(_bury.bind(lead))
		_button(keys, "read_%d" % lead, line("read")).pressed.connect(_read.bind(lead))
	_move_says = _text(left, line("move_says"), SMALL, ScopeTheme.INK)
	_readings(page)


func _build_bays(parent: Control) -> void:
	_says = _text(parent, line("bays_says"), SMALL, ScopeTheme.INK)
	_trees = _text(parent, line("tree_note"), SMALL, ScopeTheme.INK)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	parent.add_child(grid)
	for id: String in BurrowSoil.KINDS:
		var bay: Button = _button(grid, "bay_" + id, "", 52.0)
		bay.toggle_mode = true
		# The arrow keys move the focus without choosing, so the chosen kind has its own look.
		for state: StringName in [&"pressed", &"hover_pressed"]:
			bay.add_theme_stylebox_override(state, ScopeTheme.box(INK, ScopeTheme.AMBER, 4, 8, 8))
			bay.add_theme_color_override("font_%s_color" % state, ScopeTheme.INK)
		bay.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bay.pressed.connect(_choose.bind(id))
	_before = _text(parent, BurrowCase.line("bed/before"), BODY, ScopeTheme.INK)
	var page: HBoxContainer = _row(parent)
	var both: VBoxContainer = _column(page, 0)
	both.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var left: VBoxContainer = _column(both, 6)
	_hidden_until_probes = left
	var card: VBoxContainer = _card(left)
	_band = _text(card, "", SMALL)
	var points: PackedStringArray = []
	for depth: int in BurrowSoil.CARD_CM:
		points.append(line("card_at") % ["%.1f" % BurrowSoil.points_at(depth), depth])
	_text(card, line("card") % [roundi(BurrowSoil.DAMP_U_PCT), ", ".join(points), roundi(BurrowSoil.DRY_PCT)], SMALL)
	for dial: String in NUDGES:
		_dial_row(left, dial)
	_button(left, "dig", line("dig")).pressed.connect(_dig)
	_build_home(both)
	_readings(page)


## Instead of the dials once the beds are ready: who could move into this bay, or who lives there.
func _build_home(parent: Control) -> void:
	_home_box = _column(parent, 8)
	var card: VBoxContainer = _card(_home_box)
	# The box keeps its height over an answer and the card takes the slack, so no button slides under the pointer.
	_home_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(card.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	_who = _text(card, "", SMALL)
	_ask_says = _text(card, "", SMALL)
	# What can't be taken back stands in this row, never where the button before it was.
	_count_row = _row(_home_box)
	_count_row.custom_minimum_size.y = 48.0
	_button(_count_row, "fewer", line("fewer")).pressed.connect(_count_by.bind(-1))
	_count_says = _text(_count_row, "", BODY, ScopeTheme.INK)
	_count_says.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(_count_row, "more", line("more")).pressed.connect(_count_by.bind(1))
	_button(_count_row, "settle_yes", line("settle_yes")).pressed.connect(_settle)
	_button(_count_row, "begin", line("begin")).pressed.connect(_walk.bind(true))
	_wait_says = _text(_count_row, "", SMALL, ScopeTheme.INK)
	var keys: HBoxContainer = _row(_home_box)
	_button(keys, "settle", line("settle")).pressed.connect(_arm)
	_button(keys, "walk", line("walk")).pressed.connect(_walk.bind(false))
	_button(keys, "watch", line("watch")).pressed.connect(_watch)


func _readings(parent: Control) -> void:
	var card: VBoxContainer = _card(parent)
	_text(card, line("records"), BODY)
	_records = _text(card, "", SMALL)


## Two nudges down, what the dial says, two nudges up.
func _dial_row(parent: Control, dial: String) -> void:
	var row: HBoxContainer = _row(parent)
	row.add_theme_constant_override(&"separation", 6)
	var steps: Array = NUDGES[dial]
	for index: int in steps.size():
		if index == 2:
			_values[dial] = _text(row, "", BODY, ScopeTheme.INK)
			_values[dial].custom_minimum_size.x = 170.0
			_values[dial].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var by: int = steps[index]
		var said: String = _num(by * 0.5) if dial == "water" else str(by)
		_button(row, "%s_%d" % [dial, by], said if by < 0 else "+" + said, 46.0).pressed.connect(_nudge.bind(dial, by))


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(get_viewport().get_visible_rect().size.x, 1144.0) - 24.0


func _column(parent: Control, gap: int) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	parent.add_child(column)
	return column


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	return row


func _card(parent: Control) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 10))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	return _column(panel, 4)


func _text(parent: Control, said: String = "", size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, height: float = 48.0) -> Button:
	var button: Button = PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = height
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	parent.add_child(button)
	_buttons[key] = button
	return button


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(_delta: float) -> void:
	if reach_problem(station) != "":
		close()
	elif not _busy and (_hours_now() != _hours if station == BENCH else _walking_now() != _walking or _waits_now() != _waits_for):
		_refresh()


func _changed() -> void:
	if _busy:
		return
	# A friend dug the bay I look at: the old bed's hint goes, any other answer stays unless there is a new hint.
	if station == BAYS and _bed_there() != _seen_bed and (_hint_there() != "" or _message.text == _hint):
		_show_hint()
	_see_leads()
	# The host sends in order, so whatever comes after its answer has my bury in it.
	if _my_bury.get("answered", false):
		_my_bury = {}
	_refresh()


## Marks each lead that somebody else has put in or moved.
func _see_leads() -> void:
	var probes: Array = GameState.burrow_end_state["probes"]
	for lead: int in BurrowSoil.LEADS:
		var probe: Dictionary = probes[lead]
		if probe == _seen_leads[lead]:
			continue
		_seen_leads[lead] = probe.duplicate()
		var mine: bool = _my_bury.get("lead", -1) == lead and _my_bury["depth"] == probe.get("depth")
		_by_friend[lead] = not probe.is_empty() and not mine
		if mine:
			_my_bury = {}


func _bed_there() -> Dictionary:
	return GameState.burrow_end_state["bays"].get(kind, {})


## Why the bed that stands in the chosen bay is wrong, or "". Digging it paid for this. Never asked of the dials.
func _hint_there() -> String:
	var bed: Dictionary = _bed_there()
	if station != BAYS or bed.is_empty() or BurrowSoil.is_right(GameState, kind):
		return ""
	return PlayerText.glue(BurrowCase.line("bed/" + BurrowSoil.miss(kind, bed["depth"], bed["water"], bed["pipe"])))


func _show_hint() -> void:
	_seen_bed = _bed_there().duplicate()
	_hint = _hint_there()
	_message.text = _hint


## True while the chosen bay's group is out on its walk.
func _walking_now() -> bool:
	var home: Dictionary = GameState.burrow_end_state["homes"].get(kind, {})
	if home.is_empty():
		return false
	var gone: float = BurrowHomes.progress(home)
	return gone >= 0.0 and gone < 1.0


## Why the chosen bay's group can't walk out yet, or "".
func _waits_now() -> String:
	var home: Dictionary = GameState.burrow_end_state["homes"].get(kind, {})
	return "" if home.is_empty() else BurrowHomes.waits_for(kind, home)


func _hours_now() -> Array[int]:
	var hours: Array[int] = []
	for probe: Dictionary in GameState.burrow_end_state["probes"]:
		hours.append(-1 if probe.is_empty() else BurrowSoil.hours_left(probe))
	return hours


## A whole number without a point, or one place.
static func _num(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value


## The readings, shallowest first.
static func records_text(records: Dictionary) -> String:
	if records.is_empty():
		return line("none")
	var depths: Array = records.keys().map(func(key: String) -> int: return int(key))
	depths.sort()
	var rows: PackedStringArray = []
	for depth: int in depths:
		var row: Dictionary = records[str(depth)]
		if row["sure"]:
			rows.append(line("row") % [depth, "%.1f" % row["low"], "%.1f" % row["high"],
				BurrowSoil.clock_text(row["hour"]), _num(row["u"])])
		else:
			rows.append(line("row_unsure") % [depth, _num(row["u"])])
	return "\n".join(rows)


## This player's dials for the chosen bay: from what stood in it when first looked at.
func dials() -> Dictionary:
	if not _dials.has(kind):
		_dials[kind] = (GameState.burrow_end_state["bays"].get(kind, START) as Dictionary).duplicate()
	return dials_of(kind)


func dials_of(id: String) -> Dictionary:
	return _dials.get(id, {})


func bench_depth() -> int:
	return _bench_dial["depth"]


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	# Asked before drawing: a button that gets hidden loses the focus at once.
	var focused: Control = get_viewport().gui_get_focus_owner()
	for button: Button in _buttons.values():
		button.disabled = false
	_records.text = PlayerText.glue(records_text(GameState.burrow_end_state["records"]))
	if station == BENCH:
		_refresh_bench()
	else:
		_refresh_bays()
	_stops.clear()
	for button: Button in _buttons.values():
		if button.is_visible_in_tree() and not button.disabled:
			_stops.append(button)
	_stops.append(_close)
	if focused not in _stops:
		_neighbor(focused).grab_focus()


## Where the focus goes when its button is gone: to one that a second press does no harm on.
func _neighbor(gone: Control) -> Button:
	var key: String = str(_buttons.find_key(gone))
	if key.begins_with("read_"):
		return _buttons["bury_" + key.trim_prefix("read_")]
	return _buttons["bay_" + kind] if station == BAYS and _buttons.values().has(gone) else _stops[0]


func _refresh_bench() -> void:
	_hours = _hours_now()
	_values["depth"].text = PlayerText.glue("%s: %d cm" % [line("depth"), _bench_dial["depth"]])
	var probes: Array = GameState.burrow_end_state["probes"]
	for lead: int in BurrowSoil.LEADS:
		var probe: Dictionary = probes[lead]
		var where: String = line("out")
		if not probe.is_empty():
			where = line("ready") % probe["depth"] if _hours[lead] == 0 else line("buried") % [probe["depth"], _hours[lead]]
		_leads[lead].text = PlayerText.glue(line("lead") % [lead + 1, line("farm" if lead == BurrowSoil.FARM_LEAD else "taddy"), where])
		_buttons["bury_%d" % lead].text = line("bury" if probe.is_empty() else "move")
		_buttons["read_%d" % lead].visible = not probe.is_empty()
	_move_says.visible = _hours.any(func(hours: int) -> bool: return hours >= 0)


func _refresh_bays() -> void:
	var bays: Dictionary = GameState.burrow_end_state["bays"]
	for index: int in BurrowSoil.KINDS.size():
		var id: String = BurrowSoil.KINDS[index]
		var state: String = "bare"
		if bays.has(id):
			state = "right" if BurrowSoil.is_right(GameState, id) else "tried"
		var button: Button = _buttons["bay_" + id]
		button.text = PlayerText.glue("%d %s: %s" % [index + 1, Substrates.species_name(id), line(state)])
		button.set_pressed_no_signal(id == kind)
	var stage: int = BurrowCase.ORDER.find(GameState.burrow_end_stage)
	var probed: bool = stage >= BurrowCase.ORDER.find("probes")
	var settling: bool = stage >= BurrowCase.ORDER.find("beds")
	var right: bool = BurrowSoil.is_right(GameState, kind)
	_before.visible = not probed
	_says.visible = not right
	_trees.visible = right
	_hidden_until_probes.visible = probed and not right
	_home_box.visible = right
	if right:
		_refresh_home(settling)
	if not probed or right:
		return
	var temp: Array[float] = Pairing.species_band(kind, Pairing.TEMPERATURE)
	var damp: Array[float] = Pairing.species_band(kind, Pairing.HUMIDITY)
	_band.text = PlayerText.glue(line("band") % [Substrates.species_name(kind), _num(temp[0]), _num(temp[1]), _num(damp[0]), _num(damp[1])])
	var set_to: Dictionary = dials()
	_values["depth"].text = PlayerText.glue("%s: %d cm" % [line("depth"), set_to["depth"]])
	_values["water"].text = PlayerText.glue("%s: %s L" % [line("water"), _num(set_to["water"] * 0.5)])
	_values["pipe"].text = PlayerText.glue("%s: %d °C" % [line("pipe"), set_to["pipe"]])
	# A bed that stands there already waits for a dial to move.
	_buttons["dig"].disabled = bays.get(kind, {}) == set_to


func _refresh_home(settling: bool) -> void:
	var home: Dictionary = GameState.burrow_end_state["homes"].get(kind, {})
	var rack: int = int(GameState.pairing_state["slings"].get(kind, 0))
	_walking = _walking_now()
	_who.text = PlayerText.glue(_home_text(home, rack))
	var open_bay: bool = settling and home.is_empty() and rack > 0
	if not open_bay or rack < _armed:
		_armed = 0
	_ask_says.visible = open_bay or not settling
	if not settling:
		_ask_says.text = PlayerText.glue(BurrowCase.line("home/before"))
	for part: Control in [_buttons["fewer"], _count_says, _buttons["more"]]:
		part.visible = open_bay and _armed == 0
	_buttons["settle"].visible = open_bay
	if open_bay:
		var count: int = _count()
		_ask_says.text = PlayerText.glue(BurrowCase.line("home/ask") % [count, Substrates.species_name(kind), Pairing.sling_credits(kind)])
		_count_says.text = PlayerText.glue(line("count") % count)
		_buttons["settle"].text = PlayerText.glue(line("settle" if _armed == 0 else "settle_no"))
		_buttons["settle"].disabled = count > rack
		_buttons["fewer"].disabled = count <= 1
		_buttons["more"].disabled = count >= mini(BurrowHomes.MAX_COUNT, rack)
	var waiting: bool = not home.is_empty() and home["walk"] < 0.0
	_buttons["settle_yes"].visible = _armed > 0
	_count_row.visible = open_bay or waiting
	_waits_for = _waits_now()
	_wait_says.text = PlayerText.glue(_waits_for)
	_wait_says.visible = waiting and _company != kind
	_buttons["walk"].visible = waiting
	_buttons["begin"].visible = waiting and _company == kind
	_buttons["watch"].visible = not home.is_empty()


func _home_text(home: Dictionary, rack: int) -> String:
	var species: String = Substrates.species_name(kind)
	if home.is_empty():
		return line("rack_row") % [species, rack] if rack > 0 else line("empty_row") % species
	var key: String = "walked_row" if home["walk"] >= 0.0 else "settled_row"
	return line("walking_row" if _walking else key) % [species, home["count"], home["day"]]


## The group this player would settle in the chosen bay: at first the most that can go.
func _count() -> int:
	var most: int = mini(BurrowHomes.MAX_COUNT, int(GameState.pairing_state["slings"].get(kind, 0)))
	if not _counts.has(kind):
		_counts[kind] = most
	return _counts[kind]


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button in _stops and not button.disabled else null


func _choose(id: String) -> void:
	if _closing:
		return
	# The chosen bay pressed again keeps what was said.
	if id != kind:
		kind = id
		_armed = 0
		_company = ""
		_home_box.custom_minimum_size.y = 0.0
		_show_hint()
	_refresh()


func _nudge(dial: String, by: int) -> void:
	var set_to: Dictionary = _bench_dial if station == BENCH else dials()
	set_to[dial] = clampi(set_to[dial] + by, ENDS[dial].x, ENDS[dial].y)
	_refresh()


func _bury(lead: int) -> void:
	if _busy or _closing:
		return
	if _by_friend[lead]:
		_by_friend[lead] = false
		_message.text = PlayerText.glue(line("friends_lead"))
		return
	_my_bury = { "lead": lead, "depth": _bench_dial["depth"], "answered": false }
	_ask(FarmCommands.request.bind(&"burrow_probe", ["bury", lead, _bench_dial["depth"]]))


func _read(lead: int) -> void:
	_ask(FarmCommands.request.bind(&"burrow_probe", ["read", lead, 0]))


func _dig() -> void:
	var set_to: Dictionary = dials()
	_ask(FarmCommands.request.bind(&"burrow_bed", [kind, set_to["depth"], set_to["water"], set_to["pipe"]]))


func _count_by(by: int) -> void:
	_counts[kind] = clampi(_count() + by, 1, BurrowHomes.MAX_COUNT)
	_refresh()


## "Settle" only brings out the yes, and takes it away again: a second press here moves nobody in.
func _arm() -> void:
	_armed = _count() if _armed == 0 else 0
	_refresh()


func _settle() -> void:
	var count: int = _armed
	_armed = 0
	_ask(FarmCommands.request.bind(&"burrow_settle", [kind, count]))


func _walk(go_ahead: bool) -> void:
	_ask(FarmCommands.request.bind(&"burrow_walk", [kind, go_ahead]))


func _watch() -> void:
	var room := get_tree().get_first_node_in_group(BurrowEndRoom.GROUP) as BurrowEndRoom
	close()
	if room != null:
		room.watch(kind)


## The buttons wait while the host answers.
func _ask(request: Callable) -> void:
	if _busy or _closing:
		return
	_busy = true
	if station == BAYS:
		_home_box.custom_minimum_size.y = _home_box.size.y
	for button: Button in _buttons.values():
		button.disabled = true
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	_company = kind if answer is Dictionary and answer.get("sound") == BurrowHomes.COMPANY_SOUND else ""
	var said: String = WellUI.said_by(answer)
	_message.text = PlayerText.glue(said)
	_see_leads()
	if not _my_bury.is_empty():
		# With no answer from the host, the bury may still show up later.
		_my_bury["answered"] = said not in [FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]
		if answer is Dictionary and answer.get("ok", false):
			# The farm still shows what was there before mine.
			_by_friend[_my_bury["lead"]] = false
	_seen_bed = _bed_there().duplicate()
	_hint = _hint_there()
	if answer is Dictionary and SOUNDS.has(answer.get("sound", "")):
		_sound.stream = SOUNDS[answer.sound]
		_sound.play()
	_refresh()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var direction: int = 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
