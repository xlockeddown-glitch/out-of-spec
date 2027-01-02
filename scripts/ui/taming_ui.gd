class_name TamingUI
extends Control

const TITLES: Dictionary = {"hen": "Sit still", "rabbit": "The slow hand", "goat": "Give and take",
	"cobalt_sentinel": "Answer the pattern", "pat": "A little pat", "play": "Fetch", "rare": "What's in there?"}
const LOST: String = "No reply from the host. Check your pets."

const WARNING_S: float = 2.4
const WARNING_TEXT: String = "Once the first cue starts, leaving costs the fee and today's try."

var _center: CenterContainer
var _panel: PanelContainer
var _title: Label
var _hint: Label
var _track: Control
var _back: Button
var _before: Control
var _blocked: bool
var _closed: bool
var _pending: bool
var _waiting: bool
## The key or pad button, and the mouse button: letting go of one keeps the other.
var _held: bool
var _mouse: bool
var _stick: int = 0
var _species: String
var _tap: int = -1
var _bar: TamingBar
var _warning: float = 0
var _result: float = -1
var _place: String
var _at: Vector2
var _key: String


static func open(parent: Node, species: String, activity: String) -> void:
	var page := TamingUI.new()
	parent.add_child(page)
	page.start(species, activity)


func _ready() -> void:
	_before = get_viewport().gui_get_focus_owner()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	add_to_group(QuestsUI.MODAL_GROUP)
	mouse_force_pass_scroll_events = false
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_center = CenterContainer.new()
	add_child(_center)
	_center.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_center.anchor_left = 0
	_center.grow_vertical = GROW_DIRECTION_BEGIN
	_center.offset_bottom = -116
	_panel = PanelContainer.new()
	_panel.theme_type_variation = ScopeTheme.SHELL
	_center.add_child(_panel)
	_fit()
	get_viewport().size_changed.connect(_fit)
	var stack: VBoxContainer = FieldPanel.stack(_panel, 8)
	var header := HBoxContainer.new()
	stack.add_child(header)
	_title = ScopeTheme.label("Meeting your friend...", ScopeTheme.CARD_INK, 24)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_title)
	PaperTheme.head(_title, &"care", PaperTheme.PEACH)
	_back = ScopeTheme.button("CLOSE", 20)
	var ring: StyleBoxFlat = PaperTheme.ring()
	ring.shadow_size = 0
	ring.draw_center = false
	_back.add_theme_stylebox_override(&"focus", ring)
	_back.pressed.connect(close)
	header.add_child(_back)
	_hint = ScopeTheme.label("", ScopeTheme.CARD_INK, 19)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_hint)
	_track = Control.new()
	_track.custom_minimum_size.y = 54
	_track.focus_mode = FOCUS_ALL
	_track.draw.connect(_draw_track)
	stack.add_child(_track)
	# An early left or right during the warning stays on the track.
	_track.focus_neighbor_left = ^"."
	_track.focus_neighbor_right = ^"."
	_track.grab_focus()
	# A stick already pushed when the page opens is no answer.
	for side: int in [-1, 1]:
		if Pads.leaning(JOY_AXIS_LEFT_X, side, DialUI.STICK_REST):
			_stick = side
	_key = Controls.prompt(&"interact")
	GameState.farm_loaded.connect(close)
	CoopSession.lost.connect(close)


## Beside the phone at any window and text size.
func _fit() -> void:
	var view: Vector2 = get_viewport_rect().size
	_center.anchor_right = FieldPhoneHUD.left_anchor(view)
	_panel.custom_minimum_size.x = minf(560, view.x * _center.anchor_right - 16)


func start(species: String, activity: String) -> void:
	_species = species if activity == "tame" else ""
	_place = GameState.place_of(GameState.local_player_id)
	var pos: Variant = GameState.standing_at(GameState.local_player_id)
	if pos is Vector3:
		_at = Vector2(pos.x, pos.z)
	var mode: int = MinigameSettings.mode()
	_pending = true
	_waiting = FarmCommands.guest
	var reply: Dictionary = await FarmCommands.request(&"tame_start", [species, activity, mode])
	if not _accepted(reply, true):
		return
	if not reply.get("style") is String or not TITLES.has(reply.style) or not reply.get("rich") is bool:
		_show_result(LOST, true)
		return
	_title.text = TITLES[reply.style]
	if activity == "tame" and mode != MinigameSettings.Mode.OFF:
		_hint.text = WARNING_TEXT
		_warning = WARNING_S
	_bar = TamingBar.new(reply.style, mode, reply.rich)
	# The stick may have moved to CLOSE during the wait.
	if not PlaytestNotes.is_typing():
		_track.grab_focus()
	if activity == "tame" and _warning == 0:
		# With no round to play, the score must not overtake the first step.
		_waiting = FarmCommands.guest
		await _first_step()
		_waiting = false
	if not _closed and _bar != null and (mode == MinigameSettings.Mode.OFF or reply.style == "pat"):
		_finish(MiningBar.OFF_SCORE)


## Reliable commands travel in order. Keep playing if the cue's answer goes missing.
func _first_step() -> void:
	var why: String = await FarmCommands.request(&"tame_step")
	if not _closed and _bar != null and why not in ["", ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		_show_result(why, true)


func _accepted(reply: Dictionary, starting: bool) -> bool:
	_waiting = false
	if _closed or not is_inside_tree():
		return false
	if reply.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		_show_result(LOST, true)
	elif not is_same(reply.get("ok"), true):
		_pending = not starting
		_show_result(str(reply.get("reason", LOST)), true)
	else:
		return true
	return false


func _finish(score: int) -> void:
	_bar = null
	_hint.text = "Checking in..."
	_waiting = FarmCommands.guest
	var reply: Dictionary = await FarmCommands.request(&"tame_finish", [score])
	# The first cue may have taken longer to reach the host than the score did.
	if not _closed and reply.get("wait_ms") is int and reply.wait_ms > 0:
		_waiting = false
		await get_tree().create_timer(reply.wait_ms / 1000.0).timeout
		if _closed:
			return
		_waiting = FarmCommands.guest
		reply = await FarmCommands.request(&"tame_finish", [score])
	if _accepted(reply, false):
		_pending = false
		_show_result((str(reply.get("words", LOST)) + " " + Winnings.xp_words(reply)).strip_edges(), false)


func _show_result(words: String, failed: bool) -> void:
	_bar = null
	if _pending:
		FarmCommands.request(&"tame_cancel")
		_pending = false
	if failed:
		_title.text = "That didn't work"
	else:
		EverydaySounds.ask(&"harvest")
	_result = 0
	_track.hide()
	_hint.text = words
	_back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not _closed and not Controls.for_notes(event) and (event.is_action(&"ui_accept") or event.is_action(&"interact")):
		accept_event()


func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
		return
	if event is InputEventJoypadMotion:
		if _bar != null:
			accept_event()
			_push_stick(event)
		return
	if _bar == null or _waiting or _warning > 0 or Pads.is_key_down(KEY_ALT):
		return
	var choice: int = 0
	var was: bool = _mouse
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		var rect: Rect2 = _track.get_global_rect()
		if not (rect.has_point(event.position) if event.pressed else _mouse):
			return
		_mouse = event.pressed
		choice = int(event.position.x >= rect.get_center().x)
	elif not _track.has_focus():
		return
	elif _bar.style == "cobalt_sentinel":
		if not (event.is_action(&"ui_left") or event.is_action(&"ui_right")):
			return
		choice = int(event.is_action(&"ui_right"))
	elif not (event.is_action(&"interact") or event.is_action(&"ui_accept")):
		return
	accept_event()
	if not event.is_echo():
		_track.grab_focus()
		if event.is_pressed() and (_bar.style == "cobalt_sentinel" or not (was or _held)):
			_tap = choice
		if not event is InputEventMouseButton:
			_held = event.is_pressed()


## One answer a push: the stick must come back near the middle before the next.
func _push_stick(event: InputEventJoypadMotion) -> void:
	if event.axis != JOY_AXIS_LEFT_X:
		return
	var lean: float = absf(event.axis_value)
	if lean < DialUI.STICK_REST:
		_stick = 0
	elif lean >= DialUI.STICK_PUSH and _stick == 0:
		_stick = 1 if event.axis_value > 0 else -1
		if _bar.style == "cobalt_sentinel" and not _waiting and _warning <= 0 and _track.has_focus() and not Pads.is_key_down(KEY_ALT):
			_tap = int(_stick > 0)


func _process(delta: float) -> void:
	if _closed:
		return
	var who: String = GameState.local_player_id
	if _place != "":
		var pos: Variant = GameState.standing_at(GameState.local_player_id)
		var away: bool = _place == ZonePresence.FARM and (not pos is Vector3 or Vector2(pos.x, pos.z).distance_to(_at) > WildAnimals.INTERACT_REACH_M)
		if _place == ZonePresence.FARM and _species in ["hen", "goat", "rabbit"]:
			away = not Pets.near_wild_group("dome_" + _species, pos, GameState)
		if GameState.place_of(GameState.local_player_id) != _place or not GameState.pet_home_allowed(GameState.local_player_id) or CoopWalkers.is_riding(who) or away:
			close()
			return
	if _result >= 0:
		_result += delta
		if _result >= 3.2:
			close()
		return
	if _bar == null or _waiting:
		return
	if _warning > 0:
		_warning -= delta
		if _warning <= 0:
			_hint.text = _cue()
			_first_step()
		return
	if CoopWalkers.pet_poses.has(who):
		CoopWalkers.pet_poses[who].bar = _bar
	# A release never arrives here while Alt, a note or another control has the keys.
	if PlaytestNotes.is_typing() or Pads.is_key_down(KEY_ALT) or not _track.has_focus():
		_held = false
		_mouse = false
	var beat: int = _bar.step_id
	_bar.step(delta, _held or _mouse, _tap)
	_tap = -1
	if beat != _bar.step_id:
		EverydaySounds.ask(&"plant")
	_track.queue_redraw()
	if _bar.finished:
		_finish(_bar.result())
	else:
		_hint.text = _cue()


func _cue() -> String:
	var i: int = _bar.step_id
	var hold: String = "Hold %s or click and hold." % _key
	match _bar.style:
		"hen":
			if i % 2 == 0:
				return "Pecking. " + hold
			return "A chick looks up! Let go." if i == 3 and _bar.rich else "She looks up. Let go."
		"goat":
			if i % 2 == 0:
				return "Pull a little. " + hold
			return "A bow! Let go." if i == 5 and _bar.rich else "Tug! Let go."
		"rabbit":
			if _bar.thump():
				return "Thump! Tap back." if _bar.hits.is_empty() else "Two ears up!"
			return ("Hop back! " if _bar.back > 0 else "") + "Hold %s or click to move. Stay in the band." % _key
		"cobalt_sentinel":
			var count: int = 3 if i < 6 else 4
			var what: String = "Watch" if _bar.showing() else "Repeat"
			if i == 6 and _bar.rich:
				what = "A nod! Watch"
			return "%s %d of %d. Left or right key, pad or click." % [what, i % count + 1 if i < 6 else (i - 6) % count + 1, count]
		"rare":
			if i < 0:
				return "Tail up. What's under that spot?"
	var act: String = ["Follow that look", "Dig together", "Catch it"][i] if _bar.style == "rare" else ["Throw", "Catch"][i]
	return "%s! Press %s or click in the band." % [act, _key]


func _draw_track() -> void:
	var w: float = _track.size.x
	_track.draw_rect(Rect2(Vector2.ZERO, _track.size), ScopeTheme.GLASS_DEEP)
	if _bar == null or _warning > 0 or _bar.style == "pat":
		return
	if _bar.style == "cobalt_sentinel":
		for side: int in 2:
			var at := Vector2(w * (0.25 + 0.5 * side), 27)
			var lit: bool = _bar.showing() and _bar.marker < 0.84 and _bar.pattern[_bar.signal_index()] == side
			var ink: Color = [ScopeTheme.TEAL, ScopeTheme.AMBER][side] if lit else ScopeTheme.INK_MUTED
			if side == 0:
				_track.draw_circle(at, 16, ink, lit, -1 if lit else 2)
			else:
				_track.draw_rect(Rect2(at - Vector2.ONE * 15, Vector2.ONE * 30), ink, lit, -1 if lit else 2)
		_track.draw_line(Vector2(w / 2, 0), Vector2(w / 2, 54), ScopeTheme.INK_DIM, 2)
	else:
		var gap: float = absf(_bar.marker - _bar.target) / _bar.width
		var color: Color = ScopeTheme.TEAL if gap <= 1 else (ScopeTheme.AMBER if gap < 1.45 else ScopeTheme.RED)
		_track.draw_rect(Rect2((_bar.target - _bar.width) * w, 7, _bar.width * 2 * w, 36), ScopeTheme.TEAL.darkened(0.4))
		var mark := Vector2(clampf(w * _bar.marker, 10, w - 10), 25)
		_track.draw_line(mark + Vector2.UP * 20, mark + Vector2.DOWN * 20, ScopeTheme.INK, 4)
		_track.draw_circle(mark, 9, color, gap <= 1, -1 if gap <= 1 else 3)
	for index: int in _bar.hits.size():
		var dot := Vector2(14 + 16 * index, 12)
		if _bar.hits[index]:
			_track.draw_circle(dot, 5, ScopeTheme.TEAL)
		else:
			_track.draw_line(dot - Vector2.ONE * 4, dot + Vector2.ONE * 4, ScopeTheme.RED, 3)
	_track.draw_rect(Rect2(0, 50, w * _bar.elapsed / TamingBar.SECONDS[_bar.style], 4), ScopeTheme.INK_MUTED)


func close() -> void:
	if _closed:
		return
	_closed = true
	_held = false
	_mouse = false
	_bar = null
	hide()
	if _waiting:
		FarmCommands.cancel_wait()
	if _pending or (_result >= 1 and CoopWalkers.pet_poses.has(GameState.local_player_id)):
		FarmCommands.request(&"tame_cancel")
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()
	queue_free()


func _exit_tree() -> void:
	close()
