extends Control
## Share the on-foot throw key with the beach. Interact stays with the world.

const ACTION := &"rover_till"
const FILL := 1.25
const WORDS := 21
var world: PhoneWorldView
var floor_at: Callable  ## What the hint line and the lake caption take at the foot of the view.
var beach_busy: Callable
var _held: InputEvent
var _power: float
var _kind: String
var _owner: String
var _number: int
var _generation: int
var _waiting: bool
var _label := Label.new()
var _band: float
var _marker: float


func _ready() -> void:
	name = "FetchRound"
	hide()
	theme = ScopeTheme.theme()
	mouse_force_pass_scroll_events = false
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", WORDS)
	add_child(_label)
	for changed: Signal in [GameState.farm_loaded, CoopSession.lost, CoopWalkers.forgotten]:
		changed.connect(cancel)


func cancel() -> void:
	_generation += 1
	_waiting = false
	_held = null
	_owner = ""
	remove_from_group(FarmToolbar.BUSY_GROUP)
	hide()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and not _waiting:
		cancel()


func _free() -> bool:
	return not RoverController.input_blocked and not VerbPrompt.screen_held(get_tree()) and not PlaytestNotes.is_typing() \
		and not (beach_busy.is_valid() and beach_busy.call())


func _process(delta: float) -> void:
	var me := GameState.local_player_id
	var pet := GameState.active_pet(me)
	var ours := PetFetch.ready(GameState, me, pet)
	if (not ours and GameState.fetch_runs.is_empty()) or not _free() or (_held != null and (_kind != pet or not ours)):
		if visible:  # A sent throw or catch is hidden, and still gets its answer.
			cancel()
		return
	_owner = ""
	_band = 0
	var words := ""
	if _held != null:
		_power = minf(1, _power + delta / FILL)
		words = "Face a clear spot. Let go to throw."
	elif not _waiting:
		for who: String in GameState.fetch_runs:
			var run: Dictionary = GameState.fetch_runs[who]
			var left: float = PetFetch.toss(run) - run.age
			if run.caught != "" or me in run.tried or run.mode == PetFetch.OFF or left > 1.4 or left < -PetFetch.width(run) or not PetFetch.near(GameState, me, run):
				continue
			_owner = who
			_number = run.number
			_band = PetFetch.width(run)
			_marker = 1.0 - left
			words = VerbPrompt.text_for("Catch now!" if absf(left) <= _band else "Catch between the posts", ACTION)
			if who == me:
				break
		if words == "" and ours and not GameState.fetch_runs.has(me):
			_kind = pet
			words = ("Hold " if MinigameSettings.mode() != PetFetch.OFF else "") + VerbPrompt.text_for("Throw a toy for %s" % Pets.species(pet).name, ACTION)
	visible = words != ""
	if visible:
		var room := world.clear_rect().size if world != null else get_viewport_rect().size
		scale = Vector2.ONE * PhoneZoom.words_scale(WORDS)
		var bar: bool = _held != null or _band > 0
		size = Vector2(minf(540, (room.x - 16) / scale.x), 84.0 if bar else maxf(50, PhoneZoom.key_height() / scale.y))
		position = Vector2((room.x - size.x * scale.x) * 0.5, room.y - (float(floor_at.call()) if floor_at.is_valid() else 0.0) - VerbPrompt.EDGE_PX - size.y * scale.y)
		_label.text = words
		_label.size = Vector2(size.x, 46.0 if bar else size.y - 4)
		queue_redraw()


func _draw() -> void:
	draw_style_box(ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.GLASS_LINE, 2, 14, 0), Rect2(Vector2.ZERO, size))
	if _held == null and _band == 0:
		return
	var span := size.x - 48
	draw_line(Vector2(24, 61), Vector2(size.x - 24, 61), ScopeTheme.INK, 3)
	var start := 24.0 if _band == 0 else 24 + span * (1 - _band) * 0.5
	var end := 24 + span * _power if _band == 0 else size.x - start
	draw_rect(Rect2(start, 54, end - start, 14), ScopeTheme.TEAL)
	for x: float in [start, end]:
		draw_line(Vector2(x, 47), Vector2(x, 75), ScopeTheme.INK, 4)
	draw_circle(Vector2(end if _band == 0 else 24 + span * maxf(0, _marker) * 0.5, 61), 10, ScopeTheme.AMBER)


func _input(event: InputEvent) -> void:
	if not visible or _waiting or not _free():
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if _held != null:
		if event.is_action_pressed(&"ui_cancel") or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			cancel()
			accept_event()
		elif not event.is_pressed() and event.device == _held.device and _held.is_match(event, false):
			accept_event()
			_throw()
	elif event.is_action_pressed(ACTION) or click and event.pressed and get_global_rect().has_point(event.position):
		accept_event()
		if _owner != "":
			_send(&"fetch_catch", [_owner, _number])
		elif MinigameSettings.mode() == PetFetch.OFF:
			_throw()
		else:
			_held = event
			_power = 0
			add_to_group(FarmToolbar.BUSY_GROUP)


func _throw() -> void:
	var book: Dictionary = GameState.fetch_books.get(GameState.local_player_id, {})
	_send(&"fetch_throw", [_kind, book.get("total", 0) + 1, _power, MinigameSettings.mode()])


func _send(action: StringName, args: Array) -> void:
	cancel()
	_waiting = true
	var token := _generation
	var reply: String = await FarmCommands.request(action, args)
	if token == _generation and is_inside_tree():
		_waiting = false
		if reply != "":
			GameState.phone_message.emit(reply)
