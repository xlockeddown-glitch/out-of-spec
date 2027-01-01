class_name LabVisitUI
extends CanvasLayer
## The page of a lab visit (LabVisits): the small lab as a picture, and next to it the papers of one
## instrument at a time. Look at your half, compare the two lists, sign. Afterwards the owner says
## what was wrong, and the same page can be read again until the next lab asks. Everything that
## counts is asked of the host; closing the page puts the clipboard down.

const GROUP: StringName = &"lab_visit_ui"
const EDGE: float = 24.0
## How often a signed page looks whether the other player is still here.
const ASK_AGAIN_S: float = 2.0
const PAPERS: Array[String] = ["sticker", "cert", "book", "use"]
const ICONS: Dictionary = { "sticker": &"tag", "cert": &"badge", "book": &"paper", "use": &"hand" }

var stage: String = "start"
var unit: int = 0
## The row of the answer that is open: 0 is how it went, the last one is goodbye.
var row: int = 0
## The two certificates picked while the numbers are compared, left and right.
var picked: Array[int] = [-1, -1]
var room := LabVisitRoom.new()

var _place: Dictionary
var _n: int = 0
var _made: Dictionary = {}
var _answer: Dictionary = {}
var _said: String = ""
## The list this player's name went under. -1 while there is none.
var _signed_rev: int = -1
## Somebody changed the list after that, so the name is gone and this player has to sign again.
var _sign_again: bool = false
var _busy: bool = false
var _closing: bool = false
var _back_to_lists: bool = false
var _small: bool = false
var _blocked_before: bool = false
var _focus_before: Control
var _held: Dictionary = {}
var _first: Control
var _shade := ColorRect.new()
var _page: PaperPanel
var _steps := HBoxContainer.new()
var _picture := SubViewportContainer.new()
var _side := VBoxContainer.new()
var _message: RichTextLabel
var _keys := HBoxContainer.new()
var _today: Label
var _close: Button
var _clink := AudioStreamPlayer.new()


static func ui(key: String) -> String:
	return LabVisits.text("lines/ui/" + key)


## Opens the page at the door of `place_id`. False when nobody there has asked for anything.
static func open_for(from: Node, place_id: String) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree):
		return false
	var visit: Dictionary = LabVisits.open_visit(GameState)
	if visit.get("place") != place_id:
		visit = LabVisits.last_visit(GameState)
	if visit.get("place") != place_id:
		return false
	var page := LabVisitUI.new()
	page._place = LabVisits.place(place_id)
	page._n = visit.n
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(page)
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	_shade.color = PaperPanel.SHADE
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.theme = PaperTheme.theme()
	_shade.set_meta(PhoneZoom.OWN_FIT, true)
	_shade.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(_shade)
	_picture.stretch = true
	_picture.gui_input.connect(_picture_input)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_picture.add_child(viewport)
	viewport.add_child(room)
	room.build(_place)
	_clink.stream = QuestSounds.SOUNDS[&"cups"][0]
	_clink.volume_db = -21.0
	add_child(_clink)
	var again := Timer.new()
	again.timeout.connect(_ask_again)
	add_child(again)
	again.start(ASK_AGAIN_S)
	for pad: int in Pads.connected():  # A stick already pushed counts only after it was let go.
		for axis: int in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			if absf(Pads.axis_value(pad, axis)) >= DialUI.STICK_REST:
				_held[axis] = int(signf(Pads.axis_value(pad, axis)))
	get_viewport().size_changed.connect(_lay_out)
	GameState.lab_visits_changed.connect(_changed)
	GameState.farm_loaded.connect(close)
	CoopSession.lost.connect(close)
	_catch_up()
	_lay_out()


## The page itself, made for this window: a phone gets larger words and keys.
func _lay_out() -> void:
	_small = PhoneZoom.is_small()
	for node: Node in [_picture, _side, _steps, _keys]:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
	if _page != null:
		_page.free()
	_page = PaperPanel.new(LabVisits.line("title"))
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(EDGE * 0.5 if _small else EDGE))
	_shade.add_child(_page)
	_page.header.add_theme_constant_override(&"separation", 14)
	_page.title.add_theme_font_size_override(&"font_size", _size(36))
	_page.title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_page.title.text = str(_place.lab).left(1).to_upper() + str(_place.lab).substr(1)
	_page.title.clip_text = true
	_steps.add_theme_constant_override(&"separation", 8)
	_page.header.add_child(_steps)
	_today = _tag("", PaperTheme.BLUE, _page.header)
	_close = _key("close", ui("close"), close, PaperTheme.PEACH)
	_close.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close.custom_minimum_size.x = 250 if _small else 150
	_page.header.add_child(_close)
	var body := HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.body.add_child(body)
	_picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_picture)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_constant_override(&"separation", 10)
	body.add_child(_side)
	_message = _rich("", _size(24))
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_page.footer.add_child(_message)
	_keys.add_theme_constant_override(&"separation", 12)
	_page.footer.add_child(_keys)
	refresh(true)


# --- Parts of the page ----------------------------------------------------------------------------

func _size(units: int) -> int:
	return maxi(roundi(units * 1.42), 34) if _small else units


func _high() -> float:
	return maxf(PhoneZoom.key_height(), 60.0)


func _key(key: String, words: String, pressed: Callable, face: Color = PaperPanel.BUTTON, careful: bool = false) -> Button:
	var made: Button = PaperPanel.button(words, pressed, face)
	made.add_theme_font_size_override(&"font_size", _size(24))
	made.custom_minimum_size.y = _high()
	PadPlace.tag(made, key, careful)
	return made


## A key of the last row. An off one says on itself what is missing.
func _foot(key: String, words: String, pressed: Callable, face: Color = PaperPanel.BUTTON, why: String = "", careful: bool = false) -> Button:
	var made: Button = _key(key, words if why == "" else why, pressed, face, careful)
	made.disabled = why != ""
	made.autowrap_mode = TextServer.AUTOWRAP_OFF
	var wide: float = made.get_theme_font(&"font").get_string_size(made.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(24)).x
	made.custom_minimum_size.x = maxf(wide + 56.0, 420 if _small else 270)
	_keys.add_child(made)
	return made


## A whole card that is one key. `fill` puts the words in it.
func _card_key(key: String, pressed: Callable, face: Color, parent: Control) -> Array:
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(holder)
	var made: Button = _key(key, "", pressed, face.lerp(PaperPanel.PAPER, 0.45))
	holder.add_child(made)
	var inside := MarginContainer.new()
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: String in ["left", "right"]:
		inside.add_theme_constant_override("margin_" + edge, 16)
	for edge: String in ["top", "bottom"]:
		inside.add_theme_constant_override("margin_" + edge, 5 if _small else 8)
	holder.add_child(inside)
	return [made, inside, holder]


func _label(words: String, units: int, parent: Control, ink: Color = PaperPanel.INK) -> Label:
	var made: Label = PaperPanel.label(PlayerText.glue(words), _size(units), ink)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(made)
	return made


func _rich(words: String, font_size: int) -> RichTextLabel:
	var made := RichTextLabel.new()
	made.bbcode_enabled = true
	made.fit_content = true
	made.scroll_active = false
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_font_override(&"normal_font", ScopeTheme.body_font())
	made.add_theme_font_size_override(&"normal_font_size", font_size)
	made.add_theme_color_override(&"default_color", PaperPanel.INK)
	made.text = words
	return made


func _tag(words: String, face: Color, parent: Control) -> Label:
	var holder := PanelContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.add_theme_stylebox_override(&"panel", PaperTheme.tag_box(face))
	parent.add_child(holder)
	var made: Label = _label(words, 22, holder)
	made.autowrap_mode = TextServer.AUTOWRAP_OFF
	return made


func _note(parent: Control, face: Color) -> VBoxContainer:
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override(&"panel", PaperTheme.pastel_box(face))
	parent.add_child(holder)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override(&"separation", 6)
	holder.add_child(inside)
	return inside


func _mark_tag(mark: String, parent: Control) -> void:
	var words: String = ui("not_yet") if mark == "" else LabVisits.text("parts/" + mark)
	_tag(words, PaperPanel.PAPER if mark == "" else PaperTheme.MINT if mark == "ok" else PaperTheme.PEACH, parent)


# --- What the page knows --------------------------------------------------------------------------

func _visit() -> Dictionary:
	var visit: Dictionary = LabVisits.open_visit(GameState)
	return visit if visit.get("n") == _n else {}


func _sides() -> Array[String]:
	var out: Array[String] = []
	var visit: Dictionary = _visit()
	for side: String in LabVisits.SIDES:
		if not visit.is_empty() and visit.hold[side] == GameState.local_player_id:
			out.append(side)
	return out


func _mine(i: int) -> bool:
	return LabVisits.SIDES[int(i >= LabVisits.HALF)] in _sides()


func _of(side: String) -> Array:
	return range(LabVisits.HALF) if side == "left" else range(LabVisits.HALF, LabVisits.UNITS)


func _my_units() -> Array:
	return range(LabVisits.UNITS).filter(_mine)


func _looked(side: String) -> int:
	var marks: Array = _visit().marks
	return _of(side).filter(func(i: int) -> bool: return marks[i] != "").size()


## Takes what the host's record says: which stage this page can be on at all.
func _catch_up() -> void:
	var visit: Dictionary = _visit()
	if visit.is_empty():
		var last: Dictionary = LabVisits.last_visit(GameState)
		if last.get("n") != _n:
			close.call_deferred()
			return
		if _answer.is_empty():
			_answer = LabVisits.answer(GameState.world_seed, last)
			stage = "result"
			row = 0
			_make_room(last.day)
		return
	if _made.is_empty() or visit.day != _made.day:
		_make_room(visit.day if visit.day > 0 else GameClock.get_day_index())
	if _sides().is_empty():
		stage = "start"
	elif stage == "start":
		stage = "compare" if LabVisits.is_looked_over(visit) else "room"
	elif stage in ["compare", "numbers"] and not LabVisits.is_looked_over(visit):
		stage = "room"
	elif stage == "unit" and not _mine(unit) and not LabVisits.is_looked_over(visit):
		stage = "room"


func _make_room(day: int) -> void:
	if _made.get("day") == day:
		return
	_made = LabVisits.room(GameState.world_seed, _n, _place.id, day)
	room.show_units(_made)


func _changed() -> void:
	if _busy or _closing:
		return
	var before: String = stage
	_catch_up()
	if stage != before:
		_said = ""
	_look_at_names()
	refresh(stage != before)


## "You signed" may not stay on the page once the host has taken the name off a changed list.
func _look_at_names() -> void:
	var visit: Dictionary = _visit()
	if visit.is_empty():
		return
	if GameState.local_player_id in visit.signed:
		_signed_rev = visit.rev
		_sign_again = false
	elif _signed_rev >= 0 and visit.rev != _signed_rev:
		_signed_rev = -1
		_sign_again = true
		_said = ""


# --- Drawing it -----------------------------------------------------------------------------------

static func _empty(parent: Node) -> void:
	for node: Node in parent.get_children():
		parent.remove_child(node)
		node.queue_free()


## Everything again. With `fresh` the focus goes to the first key of the stage.
func refresh(fresh: bool = false) -> void:
	if _closing or _page == null or _made.is_empty():
		return
	var place: Dictionary = {} if fresh else PadPlace.note(_page)
	for parent: Node in [_side, _keys, _steps]:
		_empty(parent)
	_first = null
	_side.alignment = BoxContainer.ALIGNMENT_BEGIN
	_picture.visible = not _small or stage not in ["compare", "numbers"]
	_picture.size_flags_stretch_ratio = 0.95 if not _small else 0.36 if stage == "unit" else 0.56  # Four papers need the room.
	_today.text = ui("today").format({ "day": SP811.integer(_made.day) })
	(_today.get_parent() as Control).visible = stage != "result"
	_draw_steps()
	var visit: Dictionary = _visit()
	for side: String in LabVisits.SIDES:
		(room.boards[side] as Node3D).visible = not visit.is_empty() and visit.hold[side] == ""
	_message.text = _said
	match stage:
		"start": _draw_start(visit)
		"room": _draw_room(visit)
		"unit": _draw_unit(visit)
		"compare": _draw_lists(visit)
		"numbers": _draw_numbers(visit)
		"result": _draw_result()
	_look()
	if _first == null:
		_first = _close
	if fresh:
		_first.grab_focus()
	else:
		PadPlace.put_back(_page, place, _first, _busy)


func _draw_steps() -> void:
	if stage == "result":
		return
	var at: int = { "start": 0, "room": 0, "unit": 0 if not _back_to_lists else 1, "compare": 1, "numbers": 1 }[stage]
	if stage == "compare" and _visit().pair != "":
		at = 2
	var names: Array = DataManager.get_value(LabVisits.TABLE, "lines/ui/steps", ["", "", ""])
	for i: int in 3:
		if _small and i != at:
			continue
		var step: Label = _tag("%d  %s" % [i + 1, names[i]],
				PaperTheme.HONEY if i == at else PaperPanel.PAPER, _steps)
		if i != at:
			step.add_theme_color_override(&"font_color", PaperTheme.MUTED)


func _look() -> void:
	match stage:
		"unit":
			room.look_at_unit(unit)
		"room":
			var sides: Array[String] = _sides()
			if sides.size() == 1:
				room.look_at_half(sides[0])
			else:
				room.look_at_all()
		"result":
			var rows: Array = _answer.rows
			if row > 0 and row <= rows.size() and rows[row - 1].unit >= 0:
				room.look_at_unit(rows[row - 1].unit)
			else:
				room.look_at_all()
		_:
			room.look_at_all()


func _speech(said: String) -> void:
	var inside: VBoxContainer = _note(_side, PaperTheme.LILAC)
	_label(_place.owner, 22, inside, PaperTheme.TITLE_INK).add_theme_font_override(&"font", NotebookUI.hand_font())
	_label(said, 26, inside)


func _draw_start(visit: Dictionary) -> void:
	_side.alignment = BoxContainer.ALIGNMENT_CENTER
	_speech(_place.open)
	var how: VBoxContainer = _note(_side, PaperTheme.HONEY)
	for words: String in DataManager.get_value(LabVisits.TABLE, "lines/how", []):
		_label(words, 24, how)
	if GameState.players_present().size() < 2:
		_label(LabVisits.line("how_alone"), 24, how)
	for side: String in LabVisits.SIDES:
		var theirs: bool = visit.hold[side] != "" and visit.hold[side] in GameState.players_present()
		var key: Button = _foot("take_" + side, ui(side), _take.bind(side), PaperTheme.GREEN, ui(side + "_taken") if theirs else "")
		if _first == null and not theirs:
			_first = key


func _unit_key(i: int, visit: Dictionary, parent: Control, paper: bool) -> Button:
	var card: Array = _card_key("unit_%d" % i, _open_unit.bind(i), PaperTheme.BLUE if i < LabVisits.HALF else PaperTheme.LILAC, parent)
	(card[2] as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override(&"separation", 12)
	(card[1] as Control).add_child(line)
	var words: VBoxContainer = VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override(&"separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	var it: Dictionary = _made.units[i]
	_label("%s  %s" % [it.no, it.name], 24, words)
	if paper:
		_label(ui("cert_no").format({ "number": it.cert.number }) if not it.cert.is_empty() else LabVisits.text("parts/cert") + ": –", 22, words, PaperTheme.MUTED)
	_mark_tag(visit.marks[i], line)
	return card[0]


func _draw_room(visit: Dictionary) -> void:
	var sides: Array[String] = _sides()
	_label(ui("yours_all") if sides.size() == 2 else ui("yours"), 28, _side, PaperTheme.TITLE_INK).add_theme_font_override(&"font", NotebookUI.hand_font())
	_label(ui("choose"), 24, _side)
	var grid := GridContainer.new()
	grid.columns = 2 if sides.size() == 2 else 1
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for gap: StringName in [&"h_separation", &"v_separation"]:
		grid.add_theme_constant_override(gap, 10)
	_side.add_child(grid)
	var order: Array = _my_units()
	if sides.size() == 2:  # Left half in the left column.
		order = [0, 4, 1, 5, 2, 6, 3, 7]
	var todo: Array = order.filter(func(i: int) -> bool: return visit.marks[i] == "")
	var wait: Button = null
	for i: int in order:
		var key: Button = _unit_key(i, visit, grid, false)
		if i == todo.min():
			wait = key
	var why: String = ""
	if not todo.is_empty():
		why = ui("compare_wait")
	if sides.size() == 1:
		var other: String = LabVisits.SIDES[1 - LabVisits.SIDES.find(sides[0])]
		var looked: int = _looked(other)
		var free: bool = visit.hold[other] == "" or visit.hold[other] not in GameState.players_present()
		if _said == "":
			_message.text = ui("partner_done") if looked == LabVisits.HALF else ui("nobody") if free else ui("partner").format({ "n": looked })
		if why == "" and looked < LabVisits.HALF:
			why = ui("compare_nobody") if free else ui("compare_partner")
		if free and looked < LabVisits.HALF:
			var more: Button = _foot("take_other", ui("other"), _take.bind(other), PaperTheme.HONEY)
			if wait == null:
				wait = more
	var compare: Button = _foot("compare", ui("compare"), _go.bind("compare"), PaperTheme.GREEN, why)
	_first = compare if why == "" else wait


func _paper_words(part: String, it: Dictionary) -> String:
	match part:
		"sticker":
			if it.sticker.is_empty():
				return ui("s_none")
			return ui("s_no").format({ "no": it.sticker.no }) + "\n" + ui("s_due").format({ "due": SP811.integer(it.sticker.due) })
		"cert":
			if it.cert.is_empty():
				return ui("c_none")
			return "\n".join([ui("c_no").format(it.cert), ui("c_one" if it.lo == it.hi else "c_span").format(it.cert),
				ui("c_give_none") if it.cert.give == "" else ui("c_give").format(it.cert)])
		"book":
			var words: String = it.book.words
			if it.book.blot:
				words = "[bgcolor=#%s][color=#%s]%s[/color][/bgcolor]  %s" % [PaperPanel.INK.to_html(false), PaperPanel.INK.to_html(false), "00000", words]
			elif it.book.old != "":
				words = "%s  %s" % [it.book.old, words]
			var out: String = ui("b_line").format({ "day": SP811.integer(it.book.day), "words": words }) + "\n" + (ui("b_by_none") if it.book.by == "" else ui("b_by").format(it.book))
			if it.book.blot or it.book.old != "":
				out += "\n" + ui("b_blot" if it.book.blot else "b_struck")
			return out
	return it.used.how + "\n" + it.used.where


## One line through the old number. The engine's own strike is a faint hair, which nobody sees on a phone.
func _strike(on: RichTextLabel, before: String, old: String) -> void:
	var font: Font = ScopeTheme.body_font()
	var tall: int = on.get_theme_font_size(&"normal_font_size")
	var from: float = font.get_string_size(before, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	var wide: float = font.get_string_size(old, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	var y: float = font.get_ascent(tall) - tall * 0.3
	on.draw_line(Vector2(from - 3, y), Vector2(from + wide + 3, y), PaperPanel.INK, maxf(2.5, tall * 0.1))


func _draw_unit(visit: Dictionary) -> void:
	var it: Dictionary = _made.units[unit]
	var head := HBoxContainer.new()
	_side.add_child(head)
	var title: Label = _label("%s  %s" % [it.no, it.name], 28, head, PaperTheme.TITLE_INK)
	title.add_theme_font_override(&"font", NotebookUI.hand_font())
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mark_tag(visit.marks[unit], head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for gap: StringName in [&"h_separation", &"v_separation"]:
		grid.add_theme_constant_override(gap, 8 if _small else 12)
	_side.add_child(grid)
	var faces: Array[Color] = [PaperTheme.GREEN, PaperTheme.HONEY, PaperTheme.BLUE, PaperTheme.LILAC]
	for i: int in PAPERS.size():
		var part: String = PAPERS[i]
		var card: Array = _card_key(part, _mark.bind(part), faces[i], grid)
		(card[2] as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
		var words := VBoxContainer.new()
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_theme_constant_override(&"separation", 4)
		(card[1] as Control).add_child(words)
		var name_row := HBoxContainer.new()
		name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_theme_constant_override(&"separation", 10)
		words.add_child(name_row)
		if not _small:
			var sticker := PaperSticker.new(ICONS[part], faces[i], 40.0)
			sticker.mouse_filter = Control.MOUSE_FILTER_IGNORE
			name_row.add_child(sticker)
		var title_of: Label = _label(LabVisits.text("parts/" + part), 26, name_row, PaperTheme.TITLE_INK)
		title_of.add_theme_font_override(&"font", NotebookUI.hand_font())
		title_of.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var written: RichTextLabel = _rich(PlayerText.glue(_paper_words(part, it)), _size(24))
		if part == "book" and it.book.old != "":
			written.draw.connect(_strike.bind(written, ui("b_line").format({ "day": SP811.integer(it.book.day), "words": "" }), it.book.old))
		words.add_child(written)
		var room_left := Control.new()
		room_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
		room_left.size_flags_vertical = Control.SIZE_EXPAND_FILL
		words.add_child(room_left)
		_label(LabVisits.text("asks/" + part), 22, words, PaperTheme.MUTED)
		if visit.marks[unit] == part:
			_first = card[0]
	if _said == "":
		_message.text = ui("pick")
	_foot("back", ui("back"), _step_back)
	var fine: Button = _foot("ok", ui("all_fine"), _mark.bind("ok"), PaperTheme.MINT)
	if _first == null:
		_first = fine if visit.marks[unit] == "ok" else _find_key("sticker")


func _pair_words(visit: Dictionary) -> String:
	if visit.pair == "":
		return ui("numbers_open")
	if visit.pair == LabVisits.NONE:
		return ui("numbers_none")
	var two: Array[int] = LabVisits.pair_of(visit.pair)
	return ui("numbers_two").format({ "a": _made.units[two[0]].no, "b": _made.units[two[1]].no })


func _two_lists() -> Array[VBoxContainer]:
	var both := HBoxContainer.new()
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	both.add_theme_constant_override(&"separation", 16)
	_side.add_child(both)
	var out: Array[VBoxContainer] = []
	for side: String in LabVisits.SIDES:
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override(&"separation", 8)
		both.add_child(list)
		if not _small:
			_label(ui(side + "_list"), 24, list, PaperTheme.TITLE_INK).add_theme_font_override(&"font", NotebookUI.hand_font())
		out.append(list)
	return out


func _draw_lists(visit: Dictionary) -> void:
	if _said == "":
		_message.text = ui("sign_again" if _sign_again else "both")
	var lists: Array[VBoxContainer] = _two_lists()
	for i: int in LabVisits.UNITS:
		_unit_key(i, visit, lists[int(i >= LabVisits.HALF)], true)
	var numbers: Button = _key("numbers", "%s: %s" % [ui("numbers"), _pair_words(visit)], _open_numbers, PaperTheme.HONEY)
	_side.add_child(numbers)
	var signed: bool = GameState.local_player_id in visit.signed
	if not visit.signed.is_empty() and not signed and not _sign_again:
		_message.text = ui("partner_signed")
	var why: String = ui("sign_wait") if visit.pair == "" else ui("sign_done") if signed else ""
	var sign_key: Button = _foot("sign", ui("sign"), _sign, PaperTheme.GREEN, why, true)
	_first = sign_key if why == "" else numbers


func _draw_numbers(_record: Dictionary) -> void:
	_label(ui("numbers_ask"), 24, _side)
	var lists: Array[VBoxContainer] = _two_lists()
	for i: int in LabVisits.UNITS:
		var it: Dictionary = _made.units[i]
		var at: int = int(i >= LabVisits.HALF)
		var words: String = "%s   %s" % [it.no, it.cert.get("number", "–")]
		var key: Button = _key("number_%d" % i, words, _pick.bind(i), PaperTheme.BLUE if at == 0 else PaperTheme.LILAC)
		key.size_flags_vertical = Control.SIZE_EXPAND_FILL
		key.disabled = it.cert.is_empty()
		if picked[at] == i:
			PaperPanel.style(key, PaperTheme.HONEY)
			key.text = "> %s <" % words
		lists[at].add_child(key)
		if _first == null and not key.disabled:
			_first = key
	if _said == "":
		_message.text = ui("numbers_pick")
	_foot("back", ui("back"), _step_back)
	_foot("none", ui("numbers_none"), _pair.bind(LabVisits.NONE), PaperTheme.MINT)
	_foot("same", ui("numbers_same"), _pair_picked, PaperTheme.GREEN, ui("numbers_wait") if -1 in picked else "")


func _draw_result() -> void:
	var rows: Array = _answer.rows
	var last: Dictionary = LabVisits.last_visit(GameState)
	_side.alignment = BoxContainer.ALIGNMENT_CENTER
	if row == 0:
		var inside: VBoxContainer = _note(_side, PaperTheme.HONEY)
		_label(ui("score").format(_answer), 32, inside, PaperTheme.TITLE_INK).add_theme_font_override(&"font", NotebookUI.hand_font())
		_label(LabVisits.line("pay").format({ "cr": SP811.integer(last.get("paid", 0)), "xp": SP811.integer(last.get("xp", 0)) }), 26, inside)
	elif row > rows.size():
		_speech(_place["close_all" if _answer.found == _answer.faults else "close_some" if _answer.found > 0 else "close_none"])
	else:
		var it: Dictionary = rows[row - 1]
		_label("%s  %s" % [_made.units[it.unit].no, _made.units[it.unit].name] if it.unit >= 0 else ui("numbers"), 30, _side, PaperTheme.TITLE_INK).add_theme_font_override(&"font", NotebookUI.hand_font())
		var inside: VBoxContainer = _note(_side, PaperTheme.GREEN if it.verdict == "found" else PaperTheme.HONEY)
		for words: String in [it.fact, LabVisits.line(it.verdict) if it.unit >= 0 or it.verdict != "false" else "", it.extra]:
			if words != "":
				_label(words, 26, inside)
		if it.says != "":
			_speech(it.says)
		_message.text = ui("of").format({ "i": row, "n": rows.size() })
	if row > 0:
		_foot("before", ui("back"), _turn.bind(-1))
	if row <= rows.size():
		_first = _foot("after", ui("next"), _turn.bind(1), PaperTheme.GREEN)
	else:
		_first = _foot("done", ui("close").capitalize(), close, PaperTheme.GREEN)


# --- What the keys do -----------------------------------------------------------------------------

func _find_key(key: String) -> Button:
	for button: Button in stops():
		if button.get_meta(PadPlace.KEY, "") == key:
			return button
	return null


## Every key on the page, from the top.
func stops() -> Array[Button]:
	var out: Array[Button] = []
	for node: Node in _page.find_children("*", "Button", true, false):
		if (node as Button).is_visible_in_tree() and not node.is_queued_for_deletion():
			out.append(node)
	return out


func _go(to: String) -> void:
	if _busy:
		return
	stage = to
	_said = ""
	_back_to_lists = false
	refresh(true)


func _open_unit(i: int) -> void:
	if _busy:
		return
	_back_to_lists = stage == "compare"
	unit = i
	stage = "unit"
	_said = ""
	_clink.play()
	refresh(true)


func _open_numbers() -> void:
	var two: Array[int] = LabVisits.pair_of(_visit().get("pair", ""))
	picked.assign(two if not two.is_empty() else [-1, -1])
	_go("numbers")


func _pick(i: int) -> void:
	if _busy:
		return
	var at: int = int(i >= LabVisits.HALF)
	picked[at] = -1 if picked[at] == i else i
	_said = ""
	refresh()


func _step_back() -> void:
	if stage == "unit" and not _back_to_lists:
		var key: String = "unit_%d" % unit
		_go("room")
		var on: Button = _find_key(key)
		if on != null:
			on.grab_focus()
	else:
		_go("compare")


func _turn(way: int) -> void:
	row = clampi(row + way, 0, _answer.rows.size() + 1)
	_clink.play()
	refresh(true)


## Asks the host. True when it said yes and this page is still open.
func _ask(job: String, at: int = 0, pick: String = "") -> bool:
	if _busy or _closing:
		return false
	_busy = true
	var answer: Variant = await FarmCommands.request(&"lab_visit_step", [job, _n, at, pick])
	if _closing or not is_inside_tree():
		return false
	_busy = false
	_said = PlayerText.glue(WellUI.said_by(answer))
	return answer is Dictionary and bool(answer.get("ok", false))


func _after(fresh: bool) -> void:
	if _closing or _busy or not is_inside_tree():
		return
	var before: String = stage
	_catch_up()
	_look_at_names()
	refresh(fresh or stage != before)


func _take(side: String) -> void:
	var ok: bool = await _ask("take", 0, side)
	if ok:
		_said = ""
	_after(ok)


func _mark(part: String) -> void:
	var i: int = unit
	var ok: bool = await _ask("mark", i, part)
	if ok and stage == "unit" and not _closing:
		_clink.play()
		if _back_to_lists:
			stage = "compare"
			_back_to_lists = false
		else:
			var visit: Dictionary = _visit()
			var todo: Array = _my_units().filter(func(j: int) -> bool: return not visit.is_empty() and visit.marks[j] == "" and j != i)
			stage = "room" if todo.is_empty() else "unit"
			if not todo.is_empty():
				var on: Array = todo.filter(func(j: int) -> bool: return j > i)
				unit = on[0] if not on.is_empty() else todo[0]
	_after(ok)


func _pair(words: String) -> void:
	var ok: bool = await _ask("pair", 0, words)
	if ok and stage == "numbers":
		stage = "compare"
	_after(ok)


func _pair_picked() -> void:
	await _pair("%d-%d" % picked)


## Signs the list as it reads on this page. When somebody changed it meanwhile the host says so.
func _sign() -> void:
	var rev: int = _visit().get("rev", 0)
	var ok: bool = await _ask("sign", rev)
	if ok:
		_signed_rev = rev
		_sign_again = false
		_clink.play()
	_after(ok)


## A partner who lost the connection never puts the clipboard down. Signing again changes nothing
## while they are here, and ends the wait once they are gone.
func _ask_again() -> void:
	var visit: Dictionary = _visit()
	if not _busy and not _closing and GameState.local_player_id in visit.get("signed", []):
		FarmCommands.request(&"lab_visit_step", ["sign", _n, visit.rev, ""])


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


## Closing the page puts the clipboard down, however it closes. An answer still on its way may be
## the clipboard itself, so the host is told then too.
func _exit_tree() -> void:
	_closing = true
	if _n > 0 and GameState.local_player_id != "" and (_busy or not _sides().is_empty()):
		FarmCommands.request(&"lab_visit_step", ["leave", _n, 0, ""])
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


# --- Mouse, keys and pad --------------------------------------------------------------------------

func _picture_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or stage not in ["room", "unit"] or _busy:
		return
	var at: int = room.unit_at(click.position)
	if at >= 0 and _mine(at) and (stage == "room" or at != unit):
		_open_unit(at)


## The nearest key that way, on this page only.
func _next_key(from: Control, way: Vector2) -> Control:
	var here: Rect2 = from.get_global_rect()
	var best: Control = null
	var least: float = INF
	for key: Button in stops():
		if key == from or key.disabled:
			continue
		var there: Rect2 = key.get_global_rect()
		var off: Vector2 = there.get_center() - here.get_center()
		var ahead: float = off.dot(way)
		var gap: float = (there.position - here.end).dot(way) if way.x + way.y > 0.0 else (here.position - there.end).dot(-way)
		if ahead <= 1.0 or gap < -2.0:
			continue
		var across: Vector2 = way.orthogonal().abs()
		var aside: float = maxf(0.0, absf(off.dot(across)) - (here.size + there.size).dot(across) * 0.5)
		var far: float = maxf(gap, 0.0) + aside * 2.0 + absf(off.dot(across)) * 0.05
		if far < least:
			least = far
			best = key
	return best


func _move(way: Vector2) -> void:
	var from: Control = get_viewport().gui_get_focus_owner()
	if from == null or not _page.is_ancestor_of(from):
		(_first if is_instance_valid(_first) else _close).grab_focus()
		return
	var to: Control = _next_key(from, way)
	if to != null:
		to.grab_focus()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event) or _closing:
		return
	if QuestsUI.other_panel_open(get_tree(), _shade):
		return
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		get_viewport().set_input_as_handled()
		var way: int = int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_REST:
			_held.erase(event.axis)
		elif absf(event.axis_value) >= DialUI.STICK_PUSH and _held.get(event.axis) != way:
			_held[event.axis] = way
			_move(Vector2(way, 0) if event.axis == JOY_AXIS_LEFT_X else Vector2(0, way))
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel"):
		if stage in ["unit", "numbers"] and not _busy:
			_step_back()
		else:
			close()
		return
	for pair: Array in [[&"ui_left", Vector2.LEFT], [&"ui_right", Vector2.RIGHT], [&"ui_up", Vector2.UP], [&"ui_down", Vector2.DOWN]]:
		if event.is_action_pressed(pair[0]):
			_move(pair[1])
			return
	var step: int = int(event.is_action_pressed(&"ui_focus_next")) - int(event.is_action_pressed(&"ui_focus_prev"))
	var on: Array[Button] = stops().filter(func(key: Button) -> bool: return not key.disabled)
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	if step != 0 and not on.is_empty():
		on[posmod(on.find(focused) + step, on.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in on:
		focused.pressed.emit()
