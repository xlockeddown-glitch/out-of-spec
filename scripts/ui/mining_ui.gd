class_name MiningUI
extends GatherPanel

signal knock

const TITLES: Dictionary = {"steady": "Steady swing", "crack": "Follow the crack",
	"rhythm": "Rhythm", "pry": "Pry", "special": "Crack it open"}
const LESSONS: Dictionary = {"steady": "The bar swings both ways.", "crack": "Watch for the next split.",
	"rhythm": "The last two beats are quicker.", "pry": "A quick tap holds it for you.",
	"special": "Three hits will open it."}

var _scene: WalkAreaScene
var _node: Dictionary
var _bar: MiningBar
var _press: bool = false
var _release: bool = false
var _cue_played: bool = false


func _init() -> void:
	_cancel = &"mine_cancel"


func _stop_game() -> void:
	_bar = null


func start(scene: WalkAreaScene, node: Dictionary) -> void:
	_scene = scene
	_node = node
	if MinigameSettings.ask_before_quick() and MinigameSettings.mode() != MinigameSettings.Mode.OFF:
		var why: String = HandMining.problem(GameState, node, GameState.local_player_id)
		if why != "":
			close(why)
			return
		begin_ready("Mine deposit", "%s or click to swing." % Controls.prompt(&"interact"), _start_mine)
	else:
		_start_mine()


func _start_mine() -> void:
	if _closed:
		return
	_pending = true
	var mode: int = MinigameSettings.mode()
	var off: bool = mode == MinigameSettings.Mode.OFF
	_waiting = FarmCommands.guest
	var answer: Variant = await FarmCommands.request(&"mine_start", [_scene.area.id, _node.id, mode])
	if not _accepted(answer):
		return
	if answer.get("style") == "plain":
		_finish(0)
	elif not answer.get("style") is String or not TITLES.has(answer.style):
		close("Unknown swing.")
	elif off:
		_finish(MiningBar.OFF_SCORE)
	else:
		_begin(answer.style, mode)


func _begin(style: String, mode: int) -> void:
	_bar = MiningBar.new(style, mode)
	_title.text = TITLES[style]
	_key = Controls.prompt(&"interact")
	var key: String = "mining_" + style
	_lesson = "" if MinigameSettings.practiced(key) else "  " + str(LESSONS[style])
	MinigameSettings.mark_practiced(key)
	_cue()


func _finish(quality: int) -> void:
	_bar = null
	_hint.text = "Checking the pieces..."
	_waiting = FarmCommands.guest
	var answer: Variant = await FarmCommands.request(&"mine_finish", [quality])
	if not _accepted(answer):
		return
	if not answer.get("count") is int:
		close("No count from the host. Check your supplies.")
		return
	_pending = false
	var words: String = "Collected %d %s." % [int(answer.count), FabRules.material_name(_node.reward)]
	if quality >= 850:
		words += " Great swing!"
	words = (words + " " + str(answer.get("extra", ""))).strip_edges()
	close((words + " " + Winnings.xp_words(answer)).strip_edges())


func _input(event: InputEvent) -> void:
	if _closed or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		accept_event()
		close()
		return
	if handle_ready_input(event):
		return
	if event is InputEventJoypadMotion:
		accept_event()
		return
	if _bar == null or Pads.is_key_down(KEY_ALT):
		return
	if event is InputEventMouseButton:
		# CLOSE needs its own release. Only take one that began on the track.
		if event.button_index != MOUSE_BUTTON_LEFT or (not event.pressed and not _mouse) \
				or (event.pressed and not _track.get_global_rect().has_point(event.position)):
			return
		_mouse = event.pressed
	elif not _track.has_focus() or not (event.is_action(&"interact") or event.is_action(&"ui_accept")):
		return
	accept_event()
	if not event.is_echo():
		_track.grab_focus()
		_press = _press or (event.is_pressed() and not _held)
		_release = _release or (not event.is_pressed() and _held)
		_held = event.is_pressed()


func _process(delta: float) -> void:
	if _closed:
		return
	if _scene != null and (_scene._leaving or _scene._dist(_scene.area.cell_to_world(_node.cell)) > WalkAreaScene.REACH_M):
		close()
		return
	if tick_ready() or _bar == null:
		return
	var beat: int = _bar.index
	var gap: float = _bar.gap()
	_bar.step(delta, _press, _release)
	_press = false
	_release = false
	if beat != _bar.index:
		_cue_played = false
	elif not _cue_played and ((_bar.style == "rhythm" and gap > 0 and _bar.gap() <= 0) or (
			_bar.leaning and _bar.gap() <= _bar.window / 2)):
		_cue_played = true
		knock.emit()
	_track.queue_redraw()
	if _bar.finished:
		_finish(_bar.result())
	else:
		_cue()


func _cue() -> void:
	var words: String = "Press %s or click when the mark is in the band." % _key
	match _bar.style:
		"crack":
			var spot: String = ["Left", "Middle", "Right"][roundi((_bar.spots[_bar.index] - 0.2) / 0.3)]
			words = "%s split. Press %s or click as the mark crosses." % [spot, _key]
		"rhythm":
			words = ("Quicker now! " if _bar.index >= 2 else "") + "Tap %s or click on the beat." % _key
		"pry":
			words = "Hold %s or click and hold. Let go at the creak." % _key
			if _bar.leaning:
				words = "Creak! Let go or tap." if absf(_bar.gap()) <= _bar.window / 2 else "Leaning. Let go or tap in the band."
		"special":
			words = ["Find the soft spot. Match the rings with %s or a click." % _key,
				"Follow the crack. " + words, "One last big swing! " + words][_bar.index]
	_hint.text = words + _lesson


func _draw_track() -> void:
	var rect := Rect2(Vector2.ZERO, _track.size)
	_track.draw_rect(rect, ScopeTheme.GLASS_DEEP)
	if _track.has_focus():
		_track.draw_rect(rect.grow(4), ScopeTheme.TEAL, false, 3)
	if _bar == null or _bar.finished:
		return
	var w: float = rect.size.x
	var i: int = _bar.index
	var gap: float = _bar.gap()
	var tight: bool = absf(gap) <= _bar.window / 2
	var aim := Vector2(w / 2, 30)
	if _bar.style == "special" and i == 0:
		_track.draw_circle(aim, 18, ScopeTheme.TEAL, false, 32 * _bar.window)
		_track.draw_circle(aim, clampf(18 + 32 * minf(gap, 0.24 + gap * 0.08), 2, 29), ScopeTheme.INK, false, 3)
	else:
		var speed: float = 0.36 if _bar.style == "special" else 0.43
		if _bar.style == "crack" or (_bar.style == "special" and i == 1):
			aim.x = w * _bar.spots[i]
			for spot: float in _bar.spots:
				_track.draw_circle(Vector2(w * spot, 30), 11, ScopeTheme.INK_DIM, false, 3)
			speed = 0.34
		elif _bar.style == "pry":
			aim.x = w * 0.78
			speed = 1 / _bar.duration()
			gap = gap if _bar.leaning else _bar.target()
			_track.draw_rect(Rect2(0, 12, aim.x - gap * speed * w, 36), ScopeTheme.INK_DIM)
		var half: float = speed * w * _bar.window / 2
		_track.draw_rect(Rect2(aim.x - half, 7, half * 2, 46), ScopeTheme.TEAL.darkened(0.25))
		if _bar.style == "crack" or (_bar.style == "special" and i == 1):
			_track.draw_polyline(PackedVector2Array([aim + Vector2(-4, -22), aim + Vector2(5, -5), aim + Vector2(-6, 5), aim + Vector2(3, 22)]), ScopeTheme.GLASS_DEEP, 4)
		else:
			_track.draw_line(aim + Vector2.UP * 22, aim + Vector2.DOWN * 22, ScopeTheme.GLASS_DEEP, 3)
		var reverse: bool = (i % 2 == 1 and _bar.style == "steady") or aim.x < w / 2
		var x: float = aim.x - gap * speed * w * (-1 if reverse else 1)
		if _bar.style == "steady" and gap < -0.3:
			var follow: float = inverse_lerp(0.3, _bar.duration() - _bar.target(), -gap)
			x = lerpf(x, w * (0.02 if reverse else 0.98), follow)
		var marker := Vector2(pingpong(x, w), 30)
		_track.draw_line(marker + Vector2.UP * 23, marker + Vector2.DOWN * 23, ScopeTheme.INK, 5)
		if _bar.style == "rhythm":
			var radius: float = 8 + 18 * minf(1, absf(gap) * 2)
			_track.draw_circle(aim, radius, ScopeTheme.AMBER, false, 3)
		if tight:
			_track.draw_circle(marker, 9, ScopeTheme.INK)
	var beats: int = MiningBar.BEATS[_bar.style].size()
	for step: int in beats:
		var mid := Vector2(w * (step + 0.5) / beats, 68)
		var mark: String = FishingUI.step_mark(_bar.scores, step)
		if mark == "cross":
			_track.draw_line(mid - Vector2(6, 6), mid + Vector2(6, 6), ScopeTheme.RED, 3)
			_track.draw_line(mid - Vector2(6, -6), mid + Vector2(6, -6), ScopeTheme.RED, 3)
		else:
			_track.draw_circle(mid, 7, ScopeTheme.TEAL, mark == "tick", -1 if mark == "tick" else 2)
