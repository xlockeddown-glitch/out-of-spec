class_name LotsPage
extends LongListPage
## The page LOTS of Kestrel's Long List: three small moons, and the jar the farm saves up in. The rocks
## and the jar are on the left, what is picked turns on the stand on the right over a plate that takes
## its name while it is typed. With a full jar the host names it and signs, in two presses; the second
## can't be taken back and the page says so before it. Then a bill of sale takes the left side.
## Everybody may put in and take out until then. The words are in data/own_moon.json [PLACEHOLDER].

## [PLACEHOLDER] sizes, px. All of it fits 1280 by 720 at the largest text size.
const LIST_WIDTH: float = 400.0
const VIEW_SIZE := Vector2i(480, 250)
const TURN_RAD_S: float = 0.35
const ROCK_ACROSS: float = 1.5
const STAND_UP: float = 0.42
const DROP_S: float = 0.35
const DROP_FROM: float = 1.1
const STAMP_S: float = 0.22
const STAMP_DEG: float = -11.0
const COIN_SOUND: AudioStream = preload("res://assets/sounds/farm_spool.wav")
const STAMP_SOUND: AudioStream = preload("res://assets/sounds/farm_stamp.wav")

var rock: String = ""
var _rows: Dictionary[String, Button] = {}
var _shop: VBoxContainer
var _bar: Panel
var _fill: Panel
var _jar_text: Label
var _in: Button
var _out: Button
var _jar_note: Label
var _sign_box: VBoxContainer
var _name: LineEdit
var _keys: Button
var _sign: Button
var _deed: PanelContainer
var _deed_lines: Dictionary[String, Label] = {}
var _blurb: Label
var _note: Label
var _keyboard: PadKeyboard
var _turntable: Node3D
var _jar_at: Node3D
var _jar: Node3D
var _plate: Label3D
var _stamp: PanelContainer
var _voice: AudioStreamPlayer
var _drawn_rock: String = ""
var _drawn_coins: int = -1
var _drop_s: float = INF
var _stamp_s: float = INF
## SIGN has been pressed once.
var _armed: bool = false
var _waiting: bool = false


func _ready() -> void:
	name = "Lots"
	add_theme_constant_override(&"separation", 8)
	add_child(ScopeTheme.label(OwnMoon.line("intro"), PaperTheme.MUTED, 16))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override(&"separation", 16)
	add_child(sides)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LIST_WIDTH
	sides.add_child(left)
	_build_shop(left)
	_build_deed(left)
	_build_stand(sides)
	_voice = AudioStreamPlayer.new()
	_voice.volume_db = -8.0
	add_child(_voice)
	_keyboard = PadKeyboard.new()
	_keyboard.top_level = true
	_keyboard.text_changed.connect(func(text: String) -> void:
		_name.text = text
		_on_typed(text))
	_keyboard.finished.connect(func(_text: String) -> void: _name.grab_focus())
	_keyboard.cancelled.connect(func() -> void: _name.grab_focus())
	add_child(_keyboard)
	GameState.own_moon_changed.connect(refresh)


func _build_shop(left: Control) -> void:
	_shop = VBoxContainer.new()
	_shop.add_theme_constant_override(&"separation", 6)
	left.add_child(_shop)
	for id: String in OwnMoon.rocks():
		var row: Button = ScopeTheme.button(str(OwnMoon.rock_row(id)["name"]), 18)
		row.name = id.to_pascal_case()
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.focus_entered.connect(pick.bind(id))
		row.pressed.connect(pick.bind(id))
		PadPlace.tag(row, id)
		_rows[id] = row
		_shop.add_child(row)
	_jar_text = ScopeTheme.label("", PaperTheme.INK, 18)
	_shop.add_child(_jar_text)
	# Honey, not teal: how full a jar is is no reading.
	_bar = Panel.new()
	_bar.custom_minimum_size.y = 18.0
	_bar.add_theme_stylebox_override(&"panel", ScopeTheme.box(NotebookPaper.PAPER_EDGE, NotebookPaper.PAPER_EDGE.darkened(0.3), 2, 8, 0))
	_shop.add_child(_bar)
	_fill = Panel.new()
	_fill.add_theme_stylebox_override(&"panel", ScopeTheme.box(PaperTheme.HONEY.darkened(0.45), PaperTheme.HONEY, 0, 6, 0))
	_bar.add_child(_fill)
	var hands := HBoxContainer.new()
	hands.add_theme_constant_override(&"separation", 8)
	_shop.add_child(hands)
	_in = _careful("", "coin in", _on_put_in)
	_out = _careful("", "coin out", _on_take_out)
	for key: Button in [_in, _out]:
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hands.add_child(key)
	_jar_note = ScopeTheme.label("", PaperTheme.MUTED, 16)
	_shop.add_child(_jar_note)
	_sign_box = VBoxContainer.new()
	_sign_box.add_theme_constant_override(&"separation", 6)
	_shop.add_child(_sign_box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	_sign_box.add_child(line)
	_name = LineEdit.new()
	_name.name = &"MoonName"
	_name.max_length = Loadout.MAX_NAME
	_name.placeholder_text = OwnMoon.line("name_hint")
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.add_theme_font_size_override(&"font_size", 20)
	_name.text_changed.connect(_on_typed)
	_name.text_submitted.connect(func(_text: String) -> void:
		if not _sign.disabled:
			_sign.grab_focus())
	_name.gui_input.connect(_on_name_input)
	PadPlace.tag(_name, "moon name")
	line.add_child(_name)
	_keys = ScopeTheme.button("KEYS", 16)  # [PLACEHOLDER]
	_keys.pressed.connect(_open_keys)
	PadPlace.tag(_keys, "moon keys")
	line.add_child(_keys)
	_sign = _careful("", "sign", _on_sign)
	FieldPanel.set_primary(_sign)
	_sign_box.add_child(_sign)


func _careful(words: String, key: String, on_press: Callable) -> Button:
	var made: Button = ScopeTheme.button(words, 18)
	made.pressed.connect(on_press)
	PadPlace.tag(made, key, true)
	return made


## The bill of sale, on paper.
func _build_deed(left: Control) -> void:
	_deed = PanelContainer.new()
	_deed.name = &"Deed"
	_deed.add_theme_stylebox_override(&"panel", PaperTheme.pastel_box(PaperTheme.HONEY))
	left.add_child(_deed)
	var paper := VBoxContainer.new()
	paper.add_theme_constant_override(&"separation", 8)
	_deed.add_child(paper)
	for row: Array in [["title", 24], ["item", 16], ["name", 46], ["by", 18], ["comes", 18], ["landing", 18], ["more", 16]]:
		var words: Label = ScopeTheme.label("", PaperTheme.INK if row[0] != "more" else PaperTheme.MUTED, row[1])
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if row[0] in ["title", "name"]:
			words.add_theme_font_override(&"font", NotebookUI.hand_font())
			words.add_theme_color_override(&"font_color", PaperTheme.TITLE_INK)
		_deed_lines[row[0]] = words
		paper.add_child(words)
	_deed_lines["title"].text = OwnMoon.line("deed_title")
	_deed_lines["item"].text = OwnMoon.line("deed_item")


## The right side: the stand with the rock, its plate and the jar, then what the rock is, and a note.
func _build_stand(sides: Control) -> void:
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override(&"separation", 6)
	sides.add_child(side)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.custom_minimum_size = Vector2(VIEW_SIZE)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(holder)
	var view := SubViewport.new()
	view.size = VIEW_SIZE
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	holder.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = PaperTheme.LILAC.lerp(Color.WHITE, 0.4)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ScopeTheme.ENAMEL_TOP
	env.ambient_light_energy = 0.45
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, 50.0, 0.0)
	sun.light_energy = 1.2
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 28.0
	view.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.55, 5.2), Vector3(0.0, 0.93, 0.0), Vector3.UP)
	var stand := Node3D.new()
	view.add_child(stand)
	OwnMoonModel._drum(stand, Vector3(0.0, STAND_UP * 0.5, 0.0), 0.62, STAND_UP, ScopeTheme.ENAMEL_LIP)
	OwnMoonModel._box(stand, Vector3(0.0, STAND_UP * 0.5 + 0.02, 0.62), Vector3(1.9, 0.34, 0.08), OwnMoonModel.BRASS)
	_plate = Label3D.new()
	_plate.name = "Plate"
	_plate.font = ScopeTheme.display_font()
	_plate.font_size = 64
	_plate.outline_size = 0
	_plate.modulate = ScopeTheme.CARD_INK
	_plate.position = Vector3(0.0, STAND_UP * 0.5 + 0.02, 0.67)
	stand.add_child(_plate)
	_turntable = Node3D.new()
	_turntable.position.y = STAND_UP + 0.12 + ROCK_ACROSS * 0.5
	stand.add_child(_turntable)
	_jar_at = Node3D.new()
	_jar_at.position = Vector3(-1.5, 0.0, 0.5)
	stand.add_child(_jar_at)
	_stamp = PanelContainer.new()
	_stamp.name = &"Stamp"
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color(ScopeTheme.ENAMEL_TOP, 0.92), ScopeTheme.TERRA_DARK, 5, 6, 8))
	var sold: Label = ScopeTheme.label("SOLD", ScopeTheme.TERRA_DARK, 58)  # [PLACEHOLDER]
	sold.autowrap_mode = TextServer.AUTOWRAP_OFF
	sold.add_theme_font_override(&"font", ScopeTheme.display_font())
	_stamp.add_child(sold)
	_stamp.top_level = true
	_stamp.hide()
	holder.add_child(_stamp)
	_blurb = ScopeTheme.label("", PaperTheme.MUTED, 16)
	side.add_child(_blurb)
	_note = ScopeTheme.label("", PaperTheme.INK, 16)
	_note.name = &"Note"
	side.add_child(_note)


# --- What the Long List asks of a page -------------------------------------------

func tab() -> String:
	return OwnMoon.line("tab")


func picture() -> StringName:
	return &"moon"


func is_there() -> bool:
	return GameState.shuttle_licensed or OwnMoon.is_signed(GameState.own_moon)


func open_page() -> void:
	_armed = false
	_waiting = false
	_note.text = ""
	_drop_s = INF
	_stamp_s = INF
	if not _rows.has(rock):
		rock = OwnMoon.rocks()[0]
	_refresh()


func close_page() -> void:
	_keyboard.close()
	_armed = false
	_show_rock("")


## A rock, or BACK once the shop has closed: a deed has nothing to press.
func first_focus() -> Control:
	return _rows[rock] if _shop.visible else find_next_valid_focus()


## Esc and BACK. True when there was something here to take back.
func step_back() -> bool:
	if not _armed:
		return false
	_armed = false
	_refresh()
	_name.grab_focus()
	return true


# --- Using it --------------------------------------------------------------------

## Puts a rock on the stand. Another one takes back a half pressed SIGN.
func pick(id: String) -> void:
	if id == rock or not is_visible_in_tree() or OwnMoon.is_signed(GameState.own_moon):
		return
	rock = id
	_armed = false
	_note.text = ""
	_refresh()


func _on_put_in() -> void:
	if _waiting:
		return
	_armed = false
	_waiting = true
	_coin_answer(await FarmCommands.request(&"put_in_moon_jar"), true)


func _on_take_out() -> void:
	if _waiting:
		return
	_armed = false
	_waiting = true
	_coin_answer(await FarmCommands.request(&"take_from_moon_jar"), false)


func _coin_answer(answer: Variant, put_in: bool) -> void:
	_waiting = false
	if not is_inside_tree() or not is_visible_in_tree():
		return
	_note.text = str(answer)
	if answer is String and answer == "":
		_play(COIN_SOUND, 1.5 if put_in else 1.15)
		_drop_s = 0.0 if put_in else INF
	_refresh()
	if _in.has_focus() and _in.disabled and _sign_box.visible:
		_name.grab_focus()  # the jar has just been filled: the name comes next
	else:
		_off_grey()


func _on_typed(_text: String) -> void:
	_armed = false
	_refresh()


func _on_name_input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if pad != null and pad.pressed and pad.button_index == JOY_BUTTON_A:
		accept_event()
		_open_keys()


func _open_keys() -> void:
	_keyboard.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_keyboard.size = get_viewport_rect().size
	_keyboard.open(_name.text, Loadout.MAX_NAME)


func _on_sign() -> void:
	if _waiting:
		return
	if not _armed:
		_armed = true
		_note.text = ""
		_refresh()
		return
	_armed = false
	_waiting = true
	var answer: Variant = await FarmCommands.request(&"sign_moon", [rock, _named()])
	_waiting = false
	if not is_inside_tree() or not is_visible_in_tree():
		return
	_note.text = str(answer)
	_refresh()
	if OwnMoon.is_signed(GameState.own_moon):
		_play(STAMP_SOUND, 0.8)
		_stamp_s = 0.0
		first_focus().grab_focus()


func _named() -> String:
	return Loadout.clean_name(_name.text)


func _play(stream: AudioStream, pitch: float) -> void:
	_voice.stream = stream
	_voice.pitch_scale = pitch
	_voice.play()


func _off_grey() -> void:
	if _shop.visible:
		PadPlace.off_grey(_shop, _rows[rock])


# --- Showing it ------------------------------------------------------------------

## The wallet, the jar or the farm has changed.
func refresh() -> void:
	if not is_visible_in_tree():
		return
	var signed_before: bool = not _shop.visible
	_refresh()
	if not signed_before and not _shop.visible and not _waiting:
		_stamp_s = 0.0  # a friend sees the host sign
		_play(STAMP_SOUND, 0.8)
		first_focus().grab_focus()
	elif not _waiting:
		_off_grey()


func _refresh() -> void:
	var record: Dictionary = GameState.own_moon
	var signed: bool = OwnMoon.is_signed(record)
	_shop.visible = not signed
	_deed.visible = signed
	if signed:
		_keyboard.close()
		_show_deed(record)
	else:
		_show_shop(record)
	_blurb.text = str(OwnMoon.rock_row(_drawn_rock)["blurb"])
	_show_jar(record)


func _show_shop(record: Dictionary) -> void:
	var jar: int = OwnMoon.jar_of(record)
	var full: bool = OwnMoon.next_in(record) == 0
	var host: bool = GameState.local_player_id == GameState.HOST_PLAYER_ID
	_jar_text.text = OwnMoon.line("jar") % [SP811.integer(jar), SP811.integer(OwnMoon.price())]
	_fill.anchor_bottom = 1.0
	_fill.anchor_right = minf(float(jar) / OwnMoon.price(), 1.0)
	_fill.visible = jar > 0
	var coin: int = OwnMoon.next_in(record)
	_in.text = "PUT IN %s" % SP811.integer(coin if coin > 0 else OwnMoon.step())  # [PLACEHOLDER]
	_in.disabled = OwnMoon.in_problem(record, GameState.credits) != ""
	_out.text = "TAKE OUT %s" % SP811.integer(maxi(OwnMoon.next_out(record), 1) if jar > 0 else OwnMoon.step())  # [PLACEHOLDER]
	_out.disabled = OwnMoon.out_problem(record) != ""
	_sign_box.visible = full and host
	_armed = _armed and _sign_box.visible
	if _armed:
		_jar_note.text = OwnMoon.line("last_word") % _named()
	elif full:
		_jar_note.text = OwnMoon.line("sign_hint" if host else "wait_host")
	else:
		_jar_note.text = OwnMoon.line("jar_note")
	_jar_note.add_theme_color_override(&"font_color", PaperTheme.INK if full else PaperTheme.MUTED)
	_sign.text = "PRESS AGAIN TO SIGN FOR GOOD" if _armed else "SIGN"  # [PLACEHOLDER]
	_sign.disabled = _named() == ""
	for id: String in _rows:
		_rows[id].text = str(OwnMoon.rock_row(id)["name"]) + ("   on the stand" if id == rock else "")  # [PLACEHOLDER]
	mark_rows(_rows, rock)
	_show_rock(rock)
	_set_plate(_named() if full and _named() != "" else str(OwnMoon.rock_row(rock)["name"]))


func _show_deed(record: Dictionary) -> void:
	var here: bool = OwnMoon.is_here(record, GameClock.get_day_index())
	_deed_lines["name"].text = record["name"]
	_deed_lines["by"].text = OwnMoon.signed_text(GameState, record)
	_deed_lines["comes"].text = OwnMoon.line("deed_here" if here else "deed_comes") % SP811.integer(int(record["arrives_day"]))
	var first: Dictionary = OwnMoon.first_landing(record)
	_deed_lines["landing"].visible = not first.is_empty()
	_deed_lines["landing"].text = OwnMoon.line("deed_landing") % SP811.integer(int(first.get("day", 0)))
	_deed_lines["more"].text = OwnMoon.line("deed_when") % OwnMoon.clock_text(OwnMoon.overhead_hour(false)) if here else OwnMoon.line("deed_wait")
	_show_rock(record["rock"])
	_set_plate(record["name"])


func _show_rock(id: String) -> void:
	if id == _drawn_rock:
		return
	_drawn_rock = id
	for child: Node in _turntable.get_children():
		child.free()
	if id != "":
		_turntable.add_child(OwnMoonModel.rock(id, ROCK_ACROSS))
		_turntable.rotation = Vector3(0.25, 0.3, 0.0)


## As large as the plate takes it.
func _set_plate(words: String) -> void:
	_plate.text = words
	_plate.pixel_size = 0.01
	var wide: float = _plate.font.get_string_size(words, HORIZONTAL_ALIGNMENT_CENTER, -1, _plate.font_size).x * _plate.pixel_size
	_plate.pixel_size *= minf(0.42, 1.7 / maxf(wide, 0.01))


func _show_jar(record: Dictionary) -> void:
	_jar_at.visible = not OwnMoon.is_signed(record)
	var most: int = ceili(float(OwnMoon.price()) / OwnMoon.step())
	var coins: int = ceili(float(OwnMoon.jar_of(record)) / OwnMoon.step())
	if coins == _drawn_coins:
		return
	_drawn_coins = coins
	for child: Node in _jar_at.get_children():
		child.free()
	_jar = OwnMoonModel.jar(float(coins) / most, most)
	_jar_at.add_child(_jar)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var calm: bool = GameSettings.reduced_effects()
	if not calm:
		_turntable.rotation.y += TURN_RAD_S * delta
	_drop_s += delta
	var top: Node3D = _jar.get_node_or_null("Coin%d" % (_drawn_coins - 1)) if _jar != null else null
	if top != null:
		if not top.has_meta(&"rest"):
			top.set_meta(&"rest", top.position.y)
		var left: float = 0.0 if calm else clampf(1.0 - _drop_s / DROP_S, 0.0, 1.0)
		top.position.y = float(top.get_meta(&"rest")) + DROP_FROM * left * left
	_show_stamp(delta, calm)


## Comes down on the picture's corner, and stays while the deed is new.
func _show_stamp(delta: float, calm: bool) -> void:
	_stamp.visible = OwnMoon.is_signed(GameState.own_moon) and not OwnMoon.is_here(GameState.own_moon, GameClock.get_day_index())
	if not _stamp.visible:
		return
	_stamp_s += delta
	var down: float = 1.0 if calm else clampf(_stamp_s / STAMP_S, 0.0, 1.0)
	var frame: Rect2 = (_stamp.get_parent() as Control).get_global_rect()
	_stamp.reset_size()
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.rotation_degrees = STAMP_DEG
	_stamp.scale = Vector2.ONE * lerpf(2.4, 1.0, down * down)
	_stamp.modulate.a = down
	_stamp.global_position = frame.position + Vector2(frame.size.x * 0.82, frame.size.y * 0.30) - _stamp.size * 0.5
