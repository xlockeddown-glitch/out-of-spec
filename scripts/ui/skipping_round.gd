extends Control
## Space and the right stick are free on foot. Leave Interact and its prompt alone.

const View: GDScript = preload("res://scripts/world/skipping_view.gd")
const Rules: GDScript = preload("res://scripts/world/skipping_stones.gd")
const ACTION: StringName = &"rover_till"
const WORDS: int = 22
var beach: View
var world: PhoneWorldView
var slot: int = -1
var day: int
var elapsed: float
var _held: InputEvent
var _caption := Label.new()
var _waiting: bool = false


func _can_take() -> bool:
	return slot < 0 and not _waiting and _available()


func _ready() -> void:
	hide()
	beach.usable = _can_take
	theme = ScopeTheme.theme()
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_caption.add_theme_font_size_override(&"font_size", WORDS)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_caption)
	for changed: Signal in [GameState.farm_loaded, GameState.pucker_changed, CoopSession.lost, CoopWalkers.forgotten]:
		changed.connect(cancel)
	GameClock.day_started.connect(cancel.unbind(1))


func cancel() -> void:
	slot = -1
	_held = null
	remove_from_group(FarmToolbar.BUSY_GROUP)
	hide()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		cancel()


func _available() -> bool:
	return not VerbPrompt.screen_held(get_tree()) and not PlaytestNotes.is_typing() and beach.get_parent().opening() == null


func _valid() -> bool:
	return _available() and day == GameClock.get_day_index() and Rules.open(GameState) and Rules.at_edge(GameState, GameState.local_player_id) \
		and Rules.slots(GameState).get(slot) == [GameState.local_player_id]


func _process(delta: float) -> void:
	if _waiting or beach.sites.is_empty() or not _available():
		cancel()
		return
	if slot >= 0:
		elapsed += delta
		if elapsed >= Rules.SECONDS or not _valid():
			cancel()
			return
		_caption.text = "Release between the posts"
	else:
		var use := beach.target()
		if use.is_empty():
			hide()
			return
		_caption.text = use.verb if use.has("hint") else ("Hold " if use.has("throw") else "") + VerbPrompt.text_for(use.verb, ACTION)
	var room := world.clear_rect().size
	scale = Vector2.ONE * PhoneZoom.words_scale(WORDS)
	size = Vector2(minf(380, (room.x - 24) / scale.x), 84.0 if slot >= 0 else maxf(46, PhoneZoom.key_height() / scale.y))
	position = Vector2((room.x - size.x * scale.x) * 0.5, room.y - FarmToolbar.height() - 8 - size.y * scale.y)
	_caption.size = Vector2(size.x, 44.0 if slot >= 0 else size.y - 2)
	show()
	queue_redraw()


func _draw() -> void:
	draw_style_box(ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.GLASS_LINE, 2, 14, 0), Rect2(Vector2.ZERO, size))
	if slot < 0:
		return
	var span := size.x - 40
	draw_line(Vector2(20, 60), Vector2(size.x - 20, 60), ScopeTheme.INK, 3)
	var center := 20 + span * Rules.MIDDLE
	var half := span * Rules.HALF_BAND
	draw_rect(Rect2(center - half, 53, half * 2, 14), ScopeTheme.TEAL)
	for x: float in [center - half, center + half]:
		draw_line(Vector2(x, 46), Vector2(x, 74), Color.WHITE, 4)
	draw_circle(Vector2(center, 60), 4, ScopeTheme.GLASS_DEEP)
	var at := Vector2(20 + span * elapsed / Rules.SECONDS, 60)
	draw_circle(at, 11, Color.BLACK)
	draw_circle(at, 8, View.HONEY)


func _input(event: InputEvent) -> void:
	if not visible or _waiting:
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if slot >= 0:
		if event.is_action_pressed(&"ui_cancel") or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			cancel()
			accept_event()
		elif not event.is_pressed() and _held.is_match(event, false) and event.device == _held.device:
			accept_event()
			var send := _valid()
			var use := slot
			cancel()
			if send:
				_waiting = true
				var answer: String = await FarmCommands.request(&"skip_stone", [use, day, elapsed / Rules.SECONDS])
				_done(answer)
	elif (event.is_action_pressed(ACTION) or click and event.pressed and get_global_rect().has_point(event.position)) and _available():
		var use := beach.target()
		if use.is_empty() or use.has("hint"):
			return
		accept_event()
		day = beach.day
		if use.has("throw"):
			slot = use.slot
			add_to_group(FarmToolbar.BUSY_GROUP)
			_held = event
			elapsed = 0.0
		elif use.has("slot"):
			_waiting = true
			var answer: String = await FarmCommands.request(&"take_flat_stone", [use.slot, day])
			_done(answer if answer != "" else "Flat stone pocketed.")
		else:
			var record: Dictionary = GameState.skip_records
			_done("%s   %d %s" % [record.name, record.hops, "hop" if record.hops == 1 else "hops"])


func _done(line: String) -> void:
	_waiting = false
	if is_inside_tree() and line != "":
		GameState.phone_message.emit(line)
