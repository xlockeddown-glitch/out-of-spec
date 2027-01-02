class_name ForageUI
extends GatherPanel

const NAMES: Dictionary = {"brush": "Brush off", "dig": "Dig around", "lift": "Lift gently", "glow": "Catch the glow"}
const LESSONS: Dictionary = {"brush": "The dust comes off in layers.", "dig": "Start on any side.",
	"lift": "Short taps work too.", "glow": "Three bright spots.", "lucky": "Brush, dig, then lift."}

## What to try after a poor round: the band's own hint, or this for its kind.
const MISSED: Dictionary = {"lift": "Try short taps to stay in the band next time.", "glow": "Try tapping when the star is brightest next time."}

var _bar: ForageBar
var _practice_bar: ForageBar
var _step_pause: float = 0.0
var _last_index: int = -1
var _find: Dictionary
var _day: int
var _ticket: int
var _choice: float = -1
var _finish_time: float = -1
var _odd: bool = false
var _stick: bool = false
var paid: bool = false
var words: String = ""


func _init() -> void:
	_cancel = &"forage_cancel"


func start(find: Dictionary, day: int, mastered: bool) -> void:
	_find = find
	_day = day
	if mastered:
		_choice = 0
		_panel.hide()
	else:
		_maybe_ready.call_deferred(false)


func _maybe_ready(play: bool) -> void:
	if _closed:
		return
	var level: int = GameState.skill_level("scavenging", GameState.local_player_id)
	var style: String = ForageBar.choose(GameState.world_seed, _day, str(_find.id), level, play, Forage.early_dew())
	var mode: int = MinigameSettings.mode()
	if style == "pick" or mode == MinigameSettings.Mode.OFF:
		_ask(play)
		return
	var key_id: String = "forage_" + style
	var need_practice: bool = not MinigameSettings.practiced(key_id)
	if not MinigameSettings.ask_before_quick() and not need_practice:
		_ask(play)
		return
	# A full pack is said now, not after the still page.
	var full: String = GameState.forage_room_problem(_find, GameState.local_player_id)
	if full != "":
		close(full)
		return
	_choice = -1
	_odd = style == "lucky"
	_key = Controls.prompt(&"interact")
	_practice_bar = ForageBar.new(style, MinigameSettings.Mode.RELAXED) if (need_practice or _odd) else null
	var kind_name: String = str(Forage.KINDS.get(_find.kind, {}).get("name", "Find"))
	var title_text: String = "Odd find" if _odd else "%s (%s)" % [kind_name, NAMES[style]]
	var cue: String = ready_cue(style, _key, _practice_bar != null)
	begin_ready(title_text, cue, func() -> void:
		_practice_bar = null
		_ask(play))


## The still page's one sentence: the real button and what to do. The odd find lists its three steps in order.
## `shown` when the track below shows the movement.
static func ready_cue(style: String, key: String, shown: bool) -> String:
	var cue: String
	if style == "lucky":
		cue = "Steps: 1. %s  2. %s  3. %s. %s or click." % [NAMES["brush"], NAMES["dig"], NAMES["lift"], key]
	else:
		cue = "%s or click. %s" % [key, {"brush": "Hold, then let go in the band.", "dig": "Pick a side, hold and let go in the band.",
			"lift": "Hold to move right. Release to move left. Stay in the band.", "glow": "Tap when the star crosses the center mark."}[style]]
	return "Watch first. " + cue if shown else cue


## The still page shows the movement slowly, over and over: hold to the band, let go, or
## tap in it. With reduced effects the marker rests on the good spot.
func _show_how(delta: float) -> void:
	var how: ForageBar = _practice_bar
	if GameSettings.reduced_effects():
		if _odd:
			how.step(delta * 0.45, false)
			if how.finished:
				how = ForageBar.new(how.style, MinigameSettings.Mode.RELAXED)
				_practice_bar = how
		if how.task() == "lift":
			how.target = 0.5
		how.marker = how.target
	else:
		var there: bool = how.marker >= how.target
		how.step(delta * 0.45, not there, there or how.task() != "glow", there)
	if how.finished:
		_practice_bar = ForageBar.new(how.style, MinigameSettings.Mode.RELAXED)
	_track.queue_redraw()


## What the hand does at this moment of the showing.
func _show_words(task: String, there: bool) -> String:
	var hand: String = {"lift": "Hold to move right, release to move left", "glow": "Tap now" if there else "Wait"}.get(task, "Let go" if there else "Hold")
	return "%d. %s: %s" % [_practice_bar.index + 1, NAMES[task], hand.to_lower()] if _odd else hand


func _ask(play: bool) -> void:
	if _closed:
		return
	_choice = -1
	_practice_bar = null
	_panel.show()
	_track.grab_focus()
	_pending = true
	_waiting = FarmCommands.guest
	var mode: int = MinigameSettings.mode()
	var reply: Variant = await FarmCommands.request(&"forage_start", [_find.id, _day, mode, play])
	if not _accepted(reply):
		return
	if not reply.get("ticket") is int or not reply.get("style") is String or not ForageBar.BEATS.has(reply.style):
		close("That game is missing.")
		return
	_ticket = reply.ticket
	_odd = reply.style == "lucky"
	if mode == MinigameSettings.Mode.OFF:
		_finish(MiningBar.OFF_SCORE)
		return
	_bar = ForageBar.new(reply.style, mode)
	_last_index = _bar.index
	_step_pause = ForageBar.STEP_PAUSE_MS / 1000.0 if _odd else 0.0
	_stick = absf(Pads.left_stick().x) > DialUI.STICK_REST
	_key = Controls.prompt(&"interact")
	var key: String = "forage_" + str(reply.style)
	_lesson = "" if MinigameSettings.practiced(key) else LESSONS[reply.style]
	MinigameSettings.mark_practiced(key)
	_cue()


func _quick() -> void:
	_choice = -1
	_panel.show()
	_track.grab_focus()
	_waiting = FarmCommands.guest
	var reply: String = await FarmCommands.request(&"take_forage", [_find.id, _day])
	if not _closed:
		_waiting = false
		paid = reply in ["", GameState.SHARP_EYES]
		if reply == GameState.SHARP_EYES:
			words = sharp_pickup(_find.kind)
		close("" if paid else reply)


static func sharp_pickup(kind: String) -> String:
	return "Picked up 2 %s. %s" % [TradeRules.good_name(Forage.good(kind)), GameState.SHARP_EYES]


func _finish(quality: int) -> void:
	var style: String = _bar.style if _bar != null else ""
	_bar = null
	_track.queue_redraw()
	_hint.text = "Checking the find..."
	_waiting = FarmCommands.guest
	var reply: Variant = await FarmCommands.request(&"forage_finish", [_ticket, quality])
	if not _accepted(reply):
		return
	if not reply.get("count") is int or reply.count not in [1, 2]:
		close("No count from the host. Check your supplies.")
		return
	_pending = false
	paid = true
	words = "Picked up %d %s." % [reply.count, TradeRules.good_name(Forage.good(_find.kind))]
	if reply.count == 2 and not (_odd and quality >= 700):
		words = sharp_pickup(_find.kind)
	if quality >= 850:
		words += " Great work!"
	elif quality < 400:
		words += " " + str(MISSED.get(style, "Try letting go closer to the center mark next time."))
	words = (words + " " + Winnings.xp_words(reply)).strip_edges()
	if not _odd:
		close()
		return
	if quality < 700:
		words += " A tricky one. You still got it!"
	elif reply.count == 1:
		words += " No room for a second one."
	_title.text = "Lucky find!"
	_hint.text = words
	_finish_time = 0
	_track.queue_redraw()


func _stop_game() -> void:
	_bar = null
	if _pending or _finish_time >= 0:
		CoopWalkers.gathering.erase(GameState.local_player_id)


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
		if event.axis == JOY_AXIS_LEFT_X:
			if absf(event.axis_value) < DialUI.STICK_REST:
				_stick = false
			elif not _stick and absf(event.axis_value) > DialUI.STICK_PUSH:
				_stick = true
				if _bar != null and _bar.style == "dig" and _track.has_focus():
					var move: int = 1 if event.axis_value > 0 else -1
					_bar.select(_bar.side + move, move)
		accept_event()
		return
	if _choice >= 0:
		if event.is_action_released(&"interact") or (event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			accept_event()
			_quick()
		return
	if Pads.is_key_down(KEY_ALT):
		return
	var dig: bool = _bar != null and _bar.style == "dig"
	if event is InputEventMouseButton:
		# CLOSE needs its own release. Only take one that began on the track.
		if event.button_index != MOUSE_BUTTON_LEFT or (not event.pressed and not _mouse) \
				or (event.pressed and not _track.get_global_rect().has_point(event.position)):
			return
		_mouse = event.pressed
		if event.pressed and dig:
			_bar.select(clampi(floori(4 * (event.position.x - _track.global_position.x) / _track.size.x), 0, 3))
	elif dig and _track.has_focus() and (event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right")):
		var direction: int = 1 if event.is_action_pressed(&"ui_right") else -1
		_bar.select(_bar.side + direction, direction)
		accept_event()
		return
	elif not (_track.has_focus() or _held) or not (event.is_action(&"interact") or event.is_action(&"ui_accept")):
		return
	accept_event()
	if event.is_echo() or _held == event.is_pressed():
		return
	_track.grab_focus()
	_held = event.is_pressed()
	if _finish_time >= 1 and _held:
		close()
	elif _bar != null:
		_bar.step(0, _held, _held, not _held)


func _process(delta: float) -> void:
	if _closed or _find.is_empty():
		return
	var who: String = GameState.local_player_id
	if GameState.place_of(who) != ZonePresence.FARM or not CoopWalkers.is_out_on_farm(who) or CoopWalkers.is_riding(who) \
			or ClaimCase.foot_of(GameState, who).distance_to(_find.at) > Forage.REACH_M:
		close()
	elif _choice >= 0:
		_choice += delta
		if _choice >= 0.38:
			_maybe_ready(true)
	elif tick_ready():
		if _practice_bar != null:
			_show_how(delta)
	elif _bar != null:
		if _odd and _bar.index != _last_index:
			_last_index = _bar.index
			_step_pause = ForageBar.STEP_PAUSE_MS / 1000.0
			_cue()
			return
		if _step_pause > 0.0:
			_step_pause = maxf(0.0, _step_pause - delta)
			_cue()
			return
		_bar.step(delta, _held)
		if _bar.finished:
			_finish(_bar.result())
		else:
			_cue()
	elif _finish_time >= 0:
		_finish_time += delta
		if _finish_time >= 2.3:
			close()


func _cue() -> void:
	var task: String = _bar.task()
	var cue: String = {"brush": "Hold, then let go in the band.", "dig": "Pick a side. Hold and let go in the band.",
		"lift": "Hold or release to keep the dot in the moving band.", "glow": "Tap when the star crosses the center mark."}[task]
	_title.text = ("Odd find   /   " if _odd else "") + str(NAMES[task])
	_hint.text = "%s or click. %s %s" % [_key, cue, _lesson]
	_track.queue_redraw()


func _draw_track() -> void:
	var rect := Rect2(Vector2.ZERO, _track.size)
	_track.draw_rect(rect, ScopeTheme.GLASS_DEEP)
	if _track.has_focus():
		_track.draw_rect(rect.grow(3), ScopeTheme.TEAL, false, 2)
	var shown_bar: ForageBar = _bar if _bar != null else _practice_bar
	if shown_bar == null:
		if _finish_time >= 0:
			_star(rect.get_center(), 30, ScopeTheme.GOLD)
		return
	var w: float = rect.size.x
	var dig: bool = shown_bar.style == "dig"
	var span: float = w / 4 if dig else w
	var task: String = shown_bar.task()
	var gap: float = absf(shown_bar.target - shown_bar.marker) / shown_bar.width
	var ink: Color = ScopeTheme.TEAL if gap <= 1 else (ScopeTheme.AMBER if gap < 1.5 else ScopeTheme.RED)
	for i: int in (4 if dig else 1):
		var x: float = span * i + 16
		var length: float = span - 32
		var target: float = 0.31 + 0.15 * i if dig else shown_bar.target
		var reverse: bool = task == "brush" and shown_bar.index == 1
		if reverse:
			target = 1 - target
		var y: float = 40 if dig else 29
		if dig:
			_track.draw_string(ScopeTheme.body_font(), Vector2(i * span, 20), ["Left", "Top", "Right", "Bottom"][i], HORIZONTAL_ALIGNMENT_CENTER, span, 17, ScopeTheme.INK)
		if i in shown_bar.dug:
			continue
		_track.draw_rect(Rect2(x, y - 10, length, 20), ScopeTheme.GLASS_LINE)
		_track.draw_rect(Rect2(x + (target - shown_bar.width) * length, y - 10, 2 * shown_bar.width * length, 20), ScopeTheme.TEAL.darkened(0.35))
		_track.draw_line(Vector2(x + target * length, y - 10), Vector2(x + target * length, y + 10), ScopeTheme.INK, 2)
		if dig and i != shown_bar.side:
			continue
		var point := Vector2(x + length * (1 - shown_bar.marker if reverse else shown_bar.marker), y)
		if task == "brush":
			for dust: int in 3 - shown_bar.index:
				_track.draw_circle(Vector2(w / 2 + dust * 13, 48), 5, ScopeTheme.TERRA)
			_track.draw_line(point, point + Vector2(10, -21), ScopeTheme.ENAMEL, 6)
		if task == "glow":
			var bright: float = clampf(1 - gap * 0.4, 0, 1)
			_star(point, 13 + 12 * bright, ScopeTheme.GOLD if GameSettings.reduced_effects() else ScopeTheme.INK_DIM.lerp(ScopeTheme.GOLD, bright))
		_track.draw_circle(point, 9, ink)
		_track.draw_circle(point, 9, ScopeTheme.INK, false, 2)
		if gap <= 1:
			_track.draw_circle(point, 4, ScopeTheme.GLASS_DEEP)
	if _bar == null:  # Only a showing: no beats to score and no clock.
		_track.draw_string(ScopeTheme.body_font(), Vector2(0, 74), _show_words(task, gap <= 1), HORIZONTAL_ALIGNMENT_CENTER, w, 17, ScopeTheme.INK)
		return
	var beats: int = ForageBar.BEATS[shown_bar.style].size()
	for step: int in beats:
		var pos := Vector2(w * (step + 0.5) / beats, 65)
		var mark: String = FishingUI.step_mark(shown_bar.scores, step)
		if mark == "cross":
			for side: int in [-1, 1]:
				var offset := Vector2(5, 5 * side)
				_track.draw_line(pos - offset, pos + offset, ScopeTheme.RED, 3)
		else:
			_track.draw_circle(pos, 6, ScopeTheme.TEAL, mark == "tick", -1 if mark == "tick" else 2)
	_track.draw_rect(Rect2(0, 76, w * shown_bar.elapsed / shown_bar.duration(), 3), ScopeTheme.INK_MUTED)


func _star(center: Vector2, radius: float, ink: Color) -> void:
	var star := PackedVector2Array()
	for i: int in 10:
		star.append(center + Vector2.UP.rotated(PI * i / 5) * radius * (1 if i % 2 == 0 else 0.5))
	_track.draw_colored_polygon(star, ink)
