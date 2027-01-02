class_name StarPicturesUI
extends CanvasLayer
## The pencil stays here. Only a finished picture's id goes to the host.

signal sky_closed(reason: String)

const GOLD := Color("#ffd589")
const PAPER := Color("#fff0ca")
const BLUE := Color("#233866")
const NIGHT := Color("#101c42")
var game: StarPictures
var cursor: int
var _sky := Control.new()
var _title := PaperTheme.heading("", &"moon", PaperTheme.BLUE)
var _words := ScopeTheme.label("", PaperTheme.INK, 25)
var _next := ScopeTheme.button("Next picture", 24)
var _close := ScopeTheme.button("Close", 24)
var _day: int
var _guest: bool
var _blocked: bool
var _focus: Control
var _deck: Array[String]
var _index: int
var _centre: Vector2
var _radius: float
var _card: Rect2
var _guide: Rect2
var _wrong: int = -1
var _spark: float = 0
var _fade: float = 0
var _busy: bool
var _unsaved: bool
var _pushed: Dictionary[int, int] = {}


func _ready() -> void:
	name = "Eyepiece"
	layer = 90
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus = get_viewport().gui_get_focus_owner()
	get_viewport().gui_release_focus()
	_guest = FarmCommands.guest
	_day = GameClock.get_day_index()
	_deck = StarPictures.tonight(GameState.world_seed)
	if _deck.is_empty():
		queue_free()
		return
	for id: String in _deck:
		if id not in StarPictures.done(GameState, GameState.local_player_id):
			_index = _deck.find(id)
			break
	_sky.theme = PaperTheme.theme()
	_sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(_sky)
	for item: Control in [_title, _words, _next, _close]:
		_sky.add_child(item)
		item.focus_mode = Control.FOCUS_NONE
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_constant_override(&"line_spacing", 0)
	FieldPanel.set_primary(_next)
	PaperTheme.tint(_next, PaperTheme.GREEN, 6, 6)
	PaperTheme.tint(_close, PaperTheme.BLUE, 6, 6)
	_sky.draw.connect(_draw)
	_sky.gui_input.connect(_click)
	_sky.resized.connect(_fit)
	get_window().size_changed.connect(_fit)  # another size of the same shape
	_next.pressed.connect(_advance)
	_close.pressed.connect(queue_free)
	GameState.farm_loaded.connect(queue_free)
	CoopSession.lost.connect(queue_free)
	CoopSync.stopped.connect(queue_free.unbind(1))
	_fit()
	_start()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked
	if is_instance_valid(_focus) and _focus.is_visible_in_tree():
		_focus.grab_focus()


func _fit() -> void:
	var extent: Vector2 = _sky.size
	_radius = minf(extent.y * 0.445, extent.x * 0.29)
	_centre = Vector2(extent.x * 0.32, extent.y * 0.5)
	var small: bool = PhoneZoom.is_small()
	var compact: bool = extent.y < 480 or extent.x < 1000
	var pad: float = 10 if compact else 20
	var key_high: float = maxf(48 if compact else 56, PhoneZoom.key_height())
	var h: float = minf(extent.y - pad * 2, extent.y if small or compact else 650.0)
	var left: float = extent.x * (0.61 if compact else 0.645)
	_card = Rect2(left, (extent.y - h) / 2, extent.x - left - pad, h)
	var inside := _card.grow(-pad)
	_title.add_theme_font_size_override(&"font_size", 22 if compact else (50 if small else 40))
	PaperTheme.heading_picture(_title, 32 if compact else (60 if small else 44))
	_title.position = inside.position
	_title.size = Vector2(inside.size.x, 42 if compact else 68)
	for key: Button in [_next, _close]:
		key.add_theme_font_size_override(&"font_size", 14 if compact else (40 if small else 24))
	var key_width: float = (inside.size.x - pad) * 0.64
	_next.position = Vector2(inside.position.x, inside.end.y - key_high)
	_next.size = Vector2(key_width, key_high)
	_close.position = _next.position + Vector2(key_width + pad, 0)
	_close.size = Vector2(inside.end.x - _close.position.x, key_high)
	_say(_words.text)
	_sky.queue_redraw()


## A long retry message can borrow room from the sketch. The lens and the keys stay put.
func _say(text: String) -> void:
	var width: float = _title.size.x
	var compact: bool = _card.size.y < 480
	var gap: float = 6 if compact else 12
	var top: float = _title.get_rect().end.y + gap
	var bottom: float = _next.position.y - gap
	var room: float = bottom - top - gap
	var font: Font = _words.get_theme_font(&"font")
	var small: bool = PhoneZoom.is_small()
	var px: int = 16 if compact else (42 if small else 25)
	var least: int = 12 if compact else (ceili(PhoneZoom.WORDS / PhoneZoom.pixels()) if small else 16)
	var height: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, px).y
	while height > room * 0.56 and px > least:
		px -= 1
		height = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, px).y
	height = maxf(height, room * 0.44)
	_words.add_theme_font_size_override(&"font_size", px)
	_words.text = text
	_words.position = Vector2(_title.position.x, bottom - height)
	_words.size = Vector2(width, height)
	_guide = Rect2(_title.position.x, top, width, room - height)


func _start() -> void:
	game = StarPictures.new(_deck[_index], GameState.world_seed, _day)
	_title.text = "Picture %d of %d" % [_index + 1, _deck.size()]
	_say("Join the stars along the outline. Start anywhere.\n%s  Choose" % Controls.short_prompt(&"ui_accept"))
	_unsaved = false
	_wrong = -1
	_fade = 0
	_next.hide()
	# Start near the middle without giving away whether this is a picture star.
	cursor = 0
	for i: int in game.stars.size():
		if game.stars[i].length_squared() < game.stars[cursor].length_squared():
			cursor = i
	_sky.queue_redraw()


func _advance() -> void:
	if _next.visible and not _deck.is_empty():
		_index = (_index + 1) % _deck.size()
		_start()


func _process(delta: float) -> void:
	var why: String = StarPictures.sky(GameState)
	if _guest != FarmCommands.guest or GameClock.get_day_index() != _day or why != "" or not StarPictures.near(GameState, GameState.local_player_id):
		if why != "" and not is_queued_for_deletion():
			sky_closed.emit(why)
		queue_free()
		return
	if _spark > 0 or (_next.visible and _fade < 1):
		_spark = maxf(0, _spark - delta * 2)
		_fade = minf(1, _fade + delta * 1.6) if _next.visible else 0.0
		_sky.queue_redraw()


func _pick() -> void:
	if _busy or is_queued_for_deletion():
		return
	if _next.visible:
		_advance()
		return
	if _unsaved:
		_save()
		return
	_wrong = -1
	if not game.choose(cursor) and cursor not in game.chosen:
		_wrong = cursor
		_spark = 0 if GameSettings.reduced_effects() else 1
		_say("Try another star. Your lines are safe.")
	else:
		var text: String = "%d of %d stars joined" % [game.chosen.size(), game.edges.size()]
		if game.chosen.size() == 1:
			text += "\nJoin either neighbor."
		_say(text)
	_sky.queue_redraw()
	if game.chosen.size() == game.edges.size():
		_save()


## The host keeps the record. A refusal leaves the picture unfinished, so it can be sent again.
func _save() -> void:
	_busy = true
	var reply: String = ""
	if game.row.id not in StarPictures.done(GameState, GameState.local_player_id):
		reply = await FarmCommands.request(&"star_picture", [game.row.id])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if reply != "":
		_unsaved = true
		_say(_unsaved_words(reply))
		_sky.queue_redraw()
		return
	_unsaved = false
	_title.text = game.row.title
	_say(game.row.line)
	_fade = 1 if GameSettings.reduced_effects() else 0
	_next.show()
	_sky.queue_redraw()


## No answer isn't a no: the host may have saved it.
static func _unsaved_words(reply: String) -> String:
	var unsure: bool = reply in [FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT, ZonePresence.NO_ANSWER]
	return "%s\nPress %s to try again, or Close." % [reply if unsure else "Not saved: " + reply, Controls.short_prompt(&"ui_accept")]


func _click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not _next.visible:
		var near: int = -1
		var best: float = _radius * 0.098
		for i: int in game.stars.size():
			var gap: float = event.position.distance_to(_centre + game.stars[i] * _radius / 10)
			if gap < best:
				best = gap
				near = i
		if near >= 0:
			cursor = near
			_pick()


## The lens hides the farm, so no other pressed key or pad button reaches it. Releases, the
## right stick, F11 and a note being typed go on.
func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		if motion.axis != JOY_AXIS_LEFT_X and motion.axis != JOY_AXIS_LEFT_Y:
			return
		var held: int = _pushed.get(motion.axis, 0)
		if absf(motion.axis_value) < DialUI.STICK_REST:
			_pushed[motion.axis] = 0
		if absf(motion.axis_value) < DialUI.STICK_PUSH or held == signf(motion.axis_value):
			return
		_pushed[motion.axis] = int(signf(motion.axis_value))
	var actions: Array[StringName] = [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]
	if not [&"ui_cancel", &"ui_accept"].any(func(action: StringName) -> bool: return event.is_action_pressed(action)) \
			and not actions.any(func(action: StringName) -> bool: return event.is_action_pressed(action)):
		var key := event as InputEventKey
		if (key != null and key.pressed and key.physical_keycode != KEY_F11 and key.keycode != KEY_F11) \
				or (event is InputEventJoypadButton and event.is_pressed()):
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
	elif event.is_action_pressed(&"ui_accept"):
		_pick()
	else:
		for i: int in actions.size():
			if event.is_action_pressed(actions[i]):
				cursor = game.moves[cursor][i]
				_sky.queue_redraw()
				return


func _star(at: Vector2, r: float, tint: Color) -> void:
	_sky.draw_circle(at, r * 1.7, Color(tint, 0.09), true, -1, true)
	_sky.draw_circle(at, r * 0.58, tint, true, -1, true)
	for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		_sky.draw_line(at - axis * r, at + axis * r, tint, r * 0.35, true)


func _draw() -> void:
	_sky.draw_rect(Rect2(Vector2.ZERO, _sky.size), PaperTheme.BLUE)
	for band: Array in [[1.045,BLUE],[1.027,GOLD],[1.013,NIGHT],[1.0,BLUE],[0.96,Color("#192c57")],[0.85,NIGHT]]:
		_sky.draw_circle(_centre, _radius * band[0], band[1], true, -1, true)
	for i: int in 48:
		var ray: Vector2 = Vector2.from_angle(i * TAU / 48)
		_sky.draw_line(_centre + ray * _radius * 0.965, _centre + ray * _radius * (1 if i % 4 == 0 else 0.98), Color(GOLD, 0.55), 2, true)
	_sky.draw_style_box(PaperTheme.sheet(), _card)
	_sky.draw_style_box(PaperTheme.pastel_box(PaperTheme.BLUE), _guide)
	var scale: float = _radius / 10
	var guide: Vector2 = _guide.get_center()
	var small: float = minf(_guide.size.y, _guide.size.x) / 20.0
	for edge: Vector2i in game.edges:
		var a: Vector2 = game.stars[edge.x]
		var b: Vector2 = game.stars[edge.y]
		_sky.draw_line(guide + a * small, guide + b * small, BLUE, minf(3, small * 0.5), true)
		if edge.x in game.chosen and edge.y in game.chosen:
			_sky.draw_line(_centre + a * scale, _centre + b * scale, Color(GOLD, 0.16), 10, true)
			var middle: Vector2 = (a + b) * 0.5 + (b - a).orthogonal() * 0.012
			_sky.draw_polyline(PackedVector2Array([_centre + a * scale, _centre + middle * scale, _centre + b * scale]), GOLD, 3, true)
	for point: Vector2 in game.stars.slice(0, game.edges.size()):
		_star(guide + point * small, minf(8, small), PaperTheme.TITLE_INK)
	if _fade > 0:
		var outline := PackedVector2Array()
		for i: int in game.edges.size():
			outline.append(_centre + game.stars[i] * scale)
		_sky.draw_colored_polygon(outline, Color(GOLD, _fade * 0.18))
		for stroke: Array in game.row.ink:
			var path := PackedVector2Array()
			for p: Array in stroke:
				path.append(_centre + Vector2(p[0], p[1]).rotated(game.turn) * scale)
			_sky.draw_polyline(path, Color(PAPER, _fade), 4, true)
	for i: int in game.stars.size():
		var at: Vector2 = _centre + game.stars[i] * scale
		var r: float = scale * (0.38 if i % 3 == 0 else (0.28 if i % 3 == 1 else 0.2))
		_star(at, r, GOLD if i in game.chosen else PAPER)
		if i in game.chosen:
			_sky.draw_circle(at, scale * 0.51, GOLD, false, 3, true)
		if i == cursor and not _next.visible:
			_sky.draw_arc(at, scale * 0.83, 0, TAU, 36, PAPER, 3, true)
		if i == _wrong:
			for axis: Vector2 in [Vector2(1,1), Vector2(1,-1)]:
				var ray: Vector2 = axis * scale * (0.37 + sin(_spark * PI) * 0.3)
				_sky.draw_line(at - ray, at + ray, Color("#ffae94"), 4, true)
