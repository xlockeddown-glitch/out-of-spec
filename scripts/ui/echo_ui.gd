class_name EchoUI
extends CanvasLayer
## The singing cave's screens (slice 462). At a stone: one tap's pings as peaks along time,
## tall for loud, and a small plan of the cave that lights whichever curtain a ping points at.
## At a curtain: the three marks side by side, and the lace to pull. Then tea, and the walk
## home, a page at a time. Everything shown comes from the synced echo book, so a guest sees
## what the host sees, and nobody is told which pings are echoes. Sizes and colors are [PLACEHOLDER].

const GROUP: StringName = &"echo_screen"
const PAPER := Color("#fff1d3")
const MINT := Color("#d6efdc")
const BLUSH := Color("#f6dcd3")
const INK := ScopeTheme.CARD_INK
const GREEN := Color("#126056")
const RUST := Color("#943e2b")
const NAVY := Color("#2f3d6b")
const ROCK := Color("#9a7a78")
const CRYSTAL := Color("#8d6fc4")
const LAMP := Color("#f2b83c")
## The screen stays open this far past the thing's own reach, so a step aside doesn't shut it.
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const SCROLL_PX: int = 120
const WIDTH: float = 1120.0
## The header, the keys and the shell's own edges: what the cards can't have of the screen.
const FRAME_PX: float = 250.0
const CELL_PX: float = 24.0
const CHART_FOOT: float = 34.0
const STICK_PUSH: float = 0.6
const STICK_REST: float = 0.3
## "Slowly" is this many times slower than the cave was.
const SLOWED: float = 10.0
const LINES_A_PAGE: int = 2

var mode: String = "stone"  ## stone, nook or home
var index: int = 0  ## which stone, or which curtain
var _from: Node
var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _pushed: Dictionary[int, int] = {}  # stick axis -> the way it is held: -1, 0 or 1
var _panel: PanelContainer
var _title: Label
var _message: Label
var _stops: Array[Button] = []
var _close: Button
var _side: ScrollContainer
var _shown: String = ""
var _peak: int = -1  ## the ping being looked at; -1 until a stone has been heard
var _page: int = 0
var _said: Label
var _home_today: Label
var _points: Label
var _chart: Control
var _map: Control
var _play_ms: float = -1.0  ## how far into the slow replay it is, or -1


static func line(key: String) -> String:
	return EchoCase.line(key)


static func _book() -> Dictionary:
	return EchoCase.of(GameState.second_state)


## E at a stone. Once she is found nobody is tapping, and the stone only hums.
static func open_stone(from: Node, stone: int) -> bool:
	if EchoCase.step(_book()) not in ["stones", "curtains"]:
		var sounds: SingingCaveSounds = _sounds_of(from)
		if sounds != null:
			sounds.chime(stone, 1.0)
		if from.has_method(&"_toast"):
			from.call(&"_toast", line("quiet_stone"))
		return false
	return _open(from, "stone", stone)


static func open_nook(from: Node, nook: int) -> bool:
	return _open(from, "nook", nook)


static func open_home(from: Node) -> bool:
	return _open(from, "home", 0)


static func _open(from: Node, what: String, which: int) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem(from, what, which) != "":
		return false
	var screen := EchoUI.new()
	screen.mode = what
	screen.index = which
	screen._from = from
	(tree.current_scene if tree.current_scene != null else from).add_child(screen)
	return true


## "" when the local player stands by what the screen is about, or why it stays shut.
static func reach_problem(from: Node, what: String, which: int, slack: float = 0.0) -> String:
	if not EchoCase.open(GameState):
		return line("not_asked")
	if what == "home":
		var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
		if not at.is_finite():
			return line("on_foot")
		return "" if at.distance_to(EchoCase.NANA_AT) <= EchoCase.REACH_M + slack else line("too_far_nana")
	var cave := from as WalkAreaScene
	if cave == null or cave.area == null or cave.area.id != SingingCave.ID:
		return line("not_inside")
	var where: Vector3 = cave.area.cell_to_world(SingingCave.STONES[which] if what == "stone" else SingingCave.front(which))
	return "" if Vector2(cave.walker.position.x - where.x, cave.walker.position.z - where.z).length() <= WalkArea.REACH_M + slack else line("too_far")


static func _sounds_of(from: Node) -> SingingCaveSounds:
	return from.get_node_or_null(^"SingingCaveRoom/CaveSounds") as SingingCaveSounds if is_instance_valid(from) else null


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(host)
	var shell: FieldPanel = FieldPanel.build(host, _heading(), WIDTH, true, &"echo", PaperTheme.LILAC)
	PaperTheme.paint(shell.body, PaperTheme.LILAC)
	_panel = shell.panel
	_title = shell.title
	_side = ScrollContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shell.body.add_child(_side)
	_message = shell.note
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_close = shell.close_key(line("ui_close"), close)
	_close.set_meta(&"station_key", "close")
	get_viewport().size_changed.connect(_fit)
	GameState.second_changed.connect(_changed)
	if mode == "home":
		GuestMorning.watch(self, _show_home_today)
	if mode == "stone" and not (_book().heard[index] as Array).is_empty():
		_peak = maxi(0, int(_book().marks[index]))
	_fit()
	_refresh()


## The panel is as tall as what it shows, and scrolls only when the screen is too short.
func _fit() -> void:
	if _closing or not is_inside_tree() or _side.get_child_count() == 0:
		return
	var extent := get_viewport().get_visible_rect().size
	_panel.custom_minimum_size.x = minf(WIDTH, extent.x - 24.0)
	var notes: Control = _side.get_child(_side.get_child_count() - 1)
	_side.custom_minimum_size.y = minf(notes.get_combined_minimum_size().y, maxf(120.0, extent.y - FRAME_PX))


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(delta: float) -> void:
	if not is_instance_valid(_from) or reach_problem(_from, mode, index, REACH_SLACK) != "":
		close()
		return
	if _play_ms >= 0.0:
		_play_on(delta * 1000.0 / SLOWED)


func _changed() -> void:
	# Rebuilt only when what it would show is different, so a held button keeps its focus.
	if not _busy and _shown != _stamp():
		_refresh()


func _show_home_today() -> void:
	if _home_today != null:
		_home_today.text = PlayerText.glue(EchoCase.said_today(GameClock.get_day_index()))


func _stamp() -> String:
	return str([_book(), _page])


func _heading() -> String:
	var now: String = EchoCase.step(_book())
	if mode == "home":
		return line("ui_title_home")
	if mode == "stone":
		return line("ui_title_stone")
	return line("ui_title_tea" if int(_book().found) == index and now in ["tea", "home", "done"] else "ui_title_curtain")


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	_shown = _stamp()
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = focused.get_meta(&"station_key", "") if focused != null else ""
	var at := PadPlace.button_index(_stops, focused)
	var scrolled: int = _side.scroll_vertical
	for child: Node in _side.get_children():
		if child is VBoxContainer:
			_side.remove_child(child)
			child.queue_free()
	_stops.clear()
	_said = null
	_home_today = null
	_points = null
	_chart = null
	_map = null
	_title.text = _heading()
	var notes := VBoxContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override(&"separation", 8)
	_side.add_child(notes)
	notes.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)
	var state: Dictionary = _book()
	var now: String = EchoCase.step(state)
	if mode == "home":
		if now == "home":
			_pages(notes, EchoCase.home_pages(), "ui_home_end", FarmCommands.request.bind(&"echo_home", []))
		else:
			_text(_card(notes, MINT), line("home_done"), BODY, GREEN)
			_home_today = _text(_card(notes), EchoCase.said_today(GameClock.get_day_index()), BODY)
	elif mode == "stone":
		_stone(notes, state)
	elif int(state.found) == index:
		if now == "tea":
			_pages(notes, EchoCase.tea_pages(state), "ui_tea_end", FarmCommands.request.bind(&"echo_tea", []))
		else:
			_text(_card(notes, MINT), line("table_note"), BODY, GREEN)
	elif int(state.found) >= 0 and not _opened(state, index):
		_text(_card(notes), line("ui_laced"), BODY)
	else:
		_curtain(notes, state)
	var target: Button = _close
	if focused != _close and not _stops.is_empty():
		target = _stops[clampi(at, 0, _stops.size() - 1)]
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			target = button
	_stops.append(_close)
	target.grab_focus()
	_side.set_deferred(&"scroll_vertical", scrolled)
	_fit.call_deferred()


func _card(parent: Control, color: Color = PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(color, color.darkened(0.14), 2, 16, 14))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	return column


func _text(parent: Control, said: String, size: int = BODY, color: Color = INK, wraps: bool = true) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(said), color, size)
	if not wraps:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


# --- At a stone -------------------------------------------------------------------

func _stone(notes: Control, state: Dictionary) -> void:
	var heard: Array = state.heard[index]
	var card := _card(notes)
	_text(card, _capital(EchoCase.stone_name(index)), 26, GREEN, false)
	if heard.is_empty():
		_text(card, line("ui_how"), BODY)
		_plan(card, state)
		_button(_card(notes, BLUSH), "listen", line("ui_listen"), _listen)
		return
	_peak = clampi(_peak, 0, heard.size() - 1)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	card.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	_chart = Control.new()
	_chart.name = "Peaks"
	_chart.custom_minimum_size = Vector2(400, SingingCave.SIZE.y * CELL_PX - 34.0)
	_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chart.draw.connect(_draw_peaks.bind(_chart))
	left.add_child(_chart)
	_text(left, line("ui_axis"), SMALL).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_plan(row, state)
	_said = _text(card, "", BODY, NAVY)
	_points = _text(card, "", BODY, NAVY)
	var act := _card(notes, BLUSH)
	_dial(act, "pick", func() -> String: return line("ui_pick") % SP811.integer(_peak + 1), _pick)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override(&"separation", 8)
	act.add_child(pair)
	_button(pair, "believe", "", _believe).set_meta(&"caption", func() -> String:
		return line("ui_believed" if int(_book().marks[index]) == _peak else "ui_believe"))
	_button(pair, "far", line("ui_far_on" if int(state.marks[index]) == EchoCase.TOO_FAR else "ui_far"),
			_ask.bind(FarmCommands.request.bind(&"echo_mark", [index, EchoCase.TOO_FAR])))
	_button(act, "play", line("ui_play"), _play)
	if EchoCase.marked(state) == EchoCase.STONES:
		_text(act, line("ui_all_marked"), SMALL, GREEN)
	_retitle()


static func _capital(said: String) -> String:
	return said.left(1).to_upper() + said.substr(1)


func _listen() -> void:
	await _ask(FarmCommands.request.bind(&"echo_listen", [index]))
	if not _closing and is_inside_tree() and _chart != null:
		_play()


func _believe() -> void:
	_ask(FarmCommands.request.bind(&"echo_mark", [index, _peak]))


func _pick(direction: int) -> void:
	_peak = clampi(_peak + direction, 0, (_book().heard[index] as Array).size() - 1)
	_retitle()


## The tap again, ten times slower: the marker crosses the chart and each ping chimes as loud
## as it came.
func _play() -> void:
	_play_ms = 0.0


func _play_on(more_ms: float) -> void:
	var heard: Array = _book().heard[index]
	var sounds: SingingCaveSounds = _sounds_of(_from)
	for at: int in heard.size():
		if int(heard[at][0]) > _play_ms and int(heard[at][0]) <= _play_ms + more_ms and sounds != null:
			sounds.chime(3, int(heard[at][1]) / 100.0)
	_play_ms += more_ms
	if _play_ms > _span_ms(heard):
		_play_ms = -1.0
	if is_instance_valid(_chart):
		_chart.queue_redraw()


static func _span_ms(heard: Array) -> float:
	return ceilf((int((heard.back() as Array)[0]) + 8) / 20.0) * 20.0


## Every ping as a peak: along for when, up for how loud. The numbers match the dial.
func _draw_peaks(chart: Control) -> void:
	var state: Dictionary = _book()
	var heard: Array = state.heard[index]
	if heard.is_empty():
		return
	var font: Font = chart.get_theme_default_font()
	var span: float = _span_ms(heard)
	var per_ms: float = (chart.size.x - 40.0) / span
	var floor_y: float = chart.size.y - CHART_FOOT
	var tall: float = floor_y - 34.0
	chart.draw_line(Vector2(0, floor_y), Vector2(chart.size.x, floor_y), Color(INK, 0.6), 2.0)
	for tick: int in range(0, int(span) + 1, 20):
		var x: float = 10.0 + tick * per_ms
		chart.draw_line(Vector2(x, floor_y), Vector2(x, floor_y + 7.0), Color(INK, 0.6), 2.0)
		if int(span) <= 160 or tick % 40 == 0:
			chart.draw_string(font, Vector2(x - 30.0, floor_y + 28.0), SP811.integer(tick), HORIZONTAL_ALIGNMENT_CENTER, 60.0, 20, INK)
	var mark: int = int(state.marks[index])
	for at: int in heard.size():
		var x: float = 10.0 + int(heard[at][0]) * per_ms
		var top: float = floor_y - tall * int(heard[at][1]) / 100.0
		var tint: Color = GREEN if at == mark else NAVY
		chart.draw_colored_polygon(PackedVector2Array([Vector2(x - 9.0, floor_y), Vector2(x, top), Vector2(x + 9.0, floor_y)]), tint if at == _peak or at == mark else Color(tint, 0.55))
		if at == _peak:
			chart.draw_polyline(PackedVector2Array([Vector2(x - 13.0, floor_y), Vector2(x, top - 6.0), Vector2(x + 13.0, floor_y)]), RUST, 3.0)
		chart.draw_string(font, Vector2(x - 20.0, top - 10.0), SP811.integer(at + 1), HORIZONTAL_ALIGNMENT_CENTER, 40.0, 22, RUST if at == _peak else INK)
	if _play_ms >= 0.0:
		var x: float = 10.0 + _play_ms * per_ms
		chart.draw_line(Vector2(x, 0), Vector2(x, floor_y), LAMP, 4.0)


# --- The plan of the cave ----------------------------------------------------------

func _plan(parent: Control, state: Dictionary) -> void:
	_map = Control.new()
	_map.name = "Plan"
	_map.custom_minimum_size = Vector2(SingingCave.SIZE) * CELL_PX
	_map.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_map.draw.connect(_draw_plan.bind(_map, state))
	parent.add_child(_map)


static func _opened(state: Dictionary, nook: int) -> bool:
	return (state.looked as Array).any(func(at: Variant) -> bool: return int(at) == nook)


## How many marks point at a curtain; at a stone, the ping being looked at counts instead of
## that stone's own mark.
func _lights(state: Dictionary, nook: int) -> int:
	if mode == "stone":
		return int(_peak >= 0 and not (state.heard[index] as Array).is_empty() and nook in EchoCase.lit_by(state, index, _peak))
	return EchoCase.fits(state, nook).size()


func _draw_plan(map: Control, state: Dictionary) -> void:
	var font: Font = map.get_theme_default_font()
	var whole := Vector2(SingingCave.SIZE) * CELL_PX
	map.draw_rect(Rect2(Vector2.ZERO, whole), ROCK)
	map.draw_rect(Rect2(Vector2.ONE * CELL_PX, whole - Vector2.ONE * CELL_PX * 2.0), Color("#fbe6cf"))
	for pillar: Rect2i in SingingCave.PILLARS:
		map.draw_rect(Rect2(Vector2(pillar.position) * CELL_PX, Vector2(pillar.size) * CELL_PX), ROCK)
	for face: Dictionary in SingingCave.crystals():
		var way := Vector2(face.way)
		var along: Vector2 = Vector2(way.y, way.x).abs()
		var first: Vector2 = (Vector2(face.from) + Vector2.ONE * 0.5 + way * 0.5 - along * 0.5) * CELL_PX
		var last: Vector2 = (Vector2(face.to) + Vector2.ONE * 0.5 + way * 0.5 + along * 0.5) * CELL_PX
		map.draw_line(first, last, CRYSTAL, 5.0)
	var door := Vector2(SingingCave.HATCH.x, SingingCave.SIZE.y - 1) * CELL_PX
	map.draw_rect(Rect2(door, Vector2.ONE * CELL_PX), Color("#fbe6cf"))
	for nook: int in SingingCave.NOOKS.size():
		var box := Rect2(Vector2(SingingCave.NOOKS[nook]) * CELL_PX, Vector2.ONE * CELL_PX).grow(-1.0)
		var lights: int = _lights(state, nook)
		map.draw_rect(box, Color("#5a4250") if _opened(state, nook) else SingingCaveRoom.CLOTHS[nook])
		if lights > 0:
			map.draw_rect(box.grow(4.0), LAMP, false, 5.0)
		if mode == "nook" and nook == index:
			map.draw_rect(box.grow(8.0), RUST, false, 3.0)
		var said: String = EchoCase.nook_label(nook)
		var tint: Color = RUST if lights > 0 else INK
		if SingingCave.NOOKS[nook].y == 0:
			map.draw_string(font, Vector2(box.get_center().x - 60.0, CELL_PX * 2.05), said, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 20, tint)
		else:
			map.draw_string(font, Vector2(CELL_PX * 1.5, box.get_center().y + 7.0), said, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20, tint)
	for stone: int in SingingCave.STONES.size():
		var at: Vector2 = (Vector2(SingingCave.STONES[stone]) + Vector2.ONE * 0.5) * CELL_PX
		map.draw_circle(at, 10.0, INK)
		map.draw_circle(at, 8.0, EchoCase.COZIES[stone])
		var here: bool = mode == "stone" and stone == index
		map.draw_string(font, at + Vector2(-60.0, 27.0), line("ui_map_you" if here else "stone_label_%d" % stone), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 20, RUST if here else INK)


# --- At a curtain ------------------------------------------------------------------

func _curtain(notes: Control, state: Dictionary) -> void:
	var opened: bool = _opened(state, index)
	if opened:
		var found := _card(notes, BLUSH)
		_text(found, EchoCase.find_line(index), BODY, RUST)
		if str(state.miss) != "" and int((state.looked as Array).back()) == index:
			_text(found, EchoCase.miss_line(state), BODY, NAVY)
	var card := _card(notes)
	_text(card, line("ui_marks") if opened else _capital(EchoCase.nook_name(index)), 26, GREEN, false)
	if not opened:
		_text(card, line("ui_laced"), BODY)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	card.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override(&"separation", 10)
	row.add_child(left)
	if not opened:
		_text(left, line("ui_marks"), BODY, GREEN, false)
	for stone: int in EchoCase.STONES:
		_text(left, _mark_line(state, stone), BODY, NAVY)
	if not opened and EchoCase.marked(state) == EchoCase.STONES:
		var fits: int = EchoCase.fits(state, index).size()
		_text(left, line("ui_fits_two") if fits == 2 else line("ui_fits") % SP811.integer(fits), BODY, RUST)
	_plan(row, state)
	if not opened:
		_button(_card(notes, BLUSH), "unlace", line("ui_unlace"), _ask.bind(FarmCommands.request.bind(&"echo_look", [index])))


static func _mark_line(state: Dictionary, stone: int) -> String:
	var who: String = _capital(EchoCase.stone_name(stone))
	var mark: int = int(state.marks[stone])
	if mark == EchoCase.UNMARKED:
		return line("ui_mark_none") % who
	if mark == EchoCase.TOO_FAR:
		return line("ui_mark_far") % who
	var meters: String = SP811.number(EchoCase.said_m(state, stone, mark), 1)
	var lit: Array[int] = EchoCase.lit_by(state, stone, mark)
	return line("ui_mark_wall") % [who, meters] if lit.is_empty() else line("ui_mark_at") % [who, meters, _names(lit)]


static func _names(nooks: Array[int]) -> String:
	var said: String = EchoCase.nook_name(nooks[0])
	for at: int in range(1, nooks.size()):
		said = line("ui_and") % [said, EchoCase.nook_name(nooks[at])]
	return said


# --- Tea, and home -----------------------------------------------------------------

func _pages(notes: Control, said: Array[String], last: String, request: Callable) -> void:
	var pages: int = ceili(said.size() / float(LINES_A_PAGE))
	_page = clampi(_page, 0, pages - 1)
	for at: int in range(_page * LINES_A_PAGE, mini(said.size(), (_page + 1) * LINES_A_PAGE)):
		var nana: bool = said[at].begins_with("NANA BEA")
		_text(_card(notes, BLUSH if nana else PAPER), said[at], BODY + 2, RUST if nana else INK)
	var foot: VBoxContainer = _card(notes)
	_text(foot, line("ui_page") % [SP811.integer(_page + 1), SP811.integer(pages)], SMALL).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _page < pages - 1:
		_button(foot, "next", line("ui_next"), _turn_page)
	else:
		_button(foot, "next", line(last), _ask.bind(request))


func _turn_page() -> void:
	_page += 1
	_refresh()


# --- Buttons -----------------------------------------------------------------------

func _button(parent: Control, key: String, caption: String, action: Callable, stops: bool = true) -> Button:
	var button := PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 52
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	button.pressed.connect(action)
	if stops:
		_stops.append(button)
	else:
		button.focus_mode = Control.FOCUS_NONE  # for a mouse: the pad turns the dial with left and right
	return button


## A dial: left and right change the number, accept goes on to the next thing. Earlier
## and Later are for a mouse.
func _dial(card: Control, key: String, caption: Callable, step: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	card.add_child(row)
	var less := _button(row, key + "_less", line("ui_less"), step.bind(-1), false)
	var main := _button(row, key, caption.call(), _onward)
	var more := _button(row, key + "_more", line("ui_more"), step.bind(1), false)
	for side: Button in [less, more]:
		side.size_flags_horizontal = Control.SIZE_FILL
		side.custom_minimum_size.x = 150
	main.set_meta(&"dial", step)
	main.set_meta(&"caption", caption)


func _onward() -> void:
	var focused := get_viewport().gui_get_focus_owner() as Button
	if focused in _stops:
		_go_to(_stops[posmod(_stops.find(focused) + 1, _stops.size())])


func _turn(button: Button, direction: int) -> void:
	if _busy or button == null or not button.has_meta(&"dial"):
		return
	(button.get_meta(&"dial") as Callable).call(direction)


func _retitle() -> void:
	for button: Button in _stops:
		if button.has_meta(&"caption"):
			button.text = (button.get_meta(&"caption") as Callable).call()
	var state: Dictionary = _book()
	var heard: Array = state.heard[index] if mode == "stone" else []
	if _peak >= 0 and _peak < heard.size() and is_instance_valid(_said):
		_said.text = PlayerText.glue(line("ui_ping") % [SP811.integer(_peak + 1), SP811.integer(heard.size()), SP811.integer(int(heard[_peak][0])),
				SP811.integer(roundi(SingingCave.SOUND_MPS)), SP811.number(EchoCase.said_m(state, index, _peak), 1)])
		var lit: Array[int] = EchoCase.lit_by(state, index, _peak)
		_points.text = PlayerText.glue(line("ui_points_none") if lit.is_empty() else line("ui_points_one") % _names(lit))
	for drawn: Control in [_chart, _map]:
		if is_instance_valid(drawn):
			drawn.queue_redraw()


func _ask(request: Callable) -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	_refresh()


# --- Keys and pad -----------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event is InputEventJoypadMotion and not _fresh_push(event as InputEventJoypadMotion):
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var turn := 0
	if focused != null and focused.has_meta(&"dial") and not _busy:
		turn = int(event.is_action_pressed(&"ui_right", true)) - int(event.is_action_pressed(&"ui_left", true))
	if turn != 0:
		_turn(focused, turn)
		return
	var direction := 0
	if event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down", true) or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()  # The only button that works until the answer comes.
	elif direction != 0 and _stops.size() == 1:
		_side.scroll_vertical += direction * SCROLL_PX  # nothing to step through: only read
	elif direction != 0:
		_go_to(_stops[posmod(_stops.find(focused) + direction, _stops.size())])
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


## A stick sends a run of events on its way out and back. Only the first one past
## STICK_PUSH counts, and the stick must come back inside STICK_REST before it counts again:
## one push is one click of a dial or one step along the buttons.
func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	var way: int = held
	if absf(motion.axis_value) < STICK_REST:
		way = 0
	elif absf(motion.axis_value) >= STICK_PUSH:
		way = signi(int(signf(motion.axis_value)))
	_pushed[motion.axis] = way
	return way != 0 and way != held


## Moves on to a button and brings it into sight. The first one shows the top of the notes and
## Close shows the end, so nothing on the screen needs a mouse to be read.
func _go_to(button: Button) -> void:
	button.grab_focus()
	if button == _stops[0] and button != _close:
		_side.scroll_vertical = 0
	elif button == _close:
		_side.scroll_vertical = int(_side.get_v_scroll_bar().max_value)
	else:
		_side.ensure_control_visible(button)


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
