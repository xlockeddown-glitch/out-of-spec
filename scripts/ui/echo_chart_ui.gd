class_name EchoChartUI
extends Control

const INK := Color("#241d35")
const ROCK := Color("#67475e")
const STEP := 0.32
const HALF := Vector2(480, 345)
const ACTIONS := [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_cancel"]
const SHOUT := 4
const CLOSE := 5

# A reply belongs to the press, even if the player has left the room.
class Chart:
	signal answered
	var day := GameClock.get_day_index()
	var world := GameState.world_seed
	var who := GameState.local_player_id
	var mask: int
	var total: int
	var which: int
	var busy: bool
	var retry: bool
	var saved: bool
	var note: String = ""
	var hole: EchoHoles

	func _init() -> void:
		var row: Dictionary = GameState.echo_charts.get(who, {})
		mask = row.mask if row.get("day") == day else 0
		total = row.get("total", 0)
		advance()

	func advance() -> void:
		while which < 2 and mask & (1 << which):
			which += 1
		hole = EchoHoles.new(world, day, which)
		# The host never reopens an older day after a clock set back, so say why instead.
		var stale: bool = GameState.echo_charts.get(who, {}).get("day", 0) > day
		saved = mask == 7 or stale
		if stale:
			mask = 7
		note = EchoHoles.OTHER_DAY if stale else "All three charted!" if saved else "Shout, then pick the hole that answers."

	func send() -> void:
		busy = true
		note = "Saving..."
		var reply: String = await FarmCommands.request(&"chart_echo", [day, which, hole.right])
		receive(reply)

	func receive(reply: String) -> void:
		busy = false
		retry = false
		var row: Dictionary = GameState.echo_charts.get(who, {})
		if reply in ["", EchoHoles.ALREADY] or (row.get("day") == day and row.mask & (1 << which)):
			mask |= 1 << which
			total += 1
			saved = true
			note = "All three charted!" if mask == 7 else "Chart saved!"
		elif reply in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
			retry = true
			note = "Still waiting. Send again?" if reply == FarmCommands.WAITING_TEXT else "No word yet. Send again?"
		else:
			note = "That chart wasn't saved. " + reply
		answered.emit()

static var last: Chart
var chart: Chart
var scene: WalkAreaScene
var voice := AudioStreamPlayer.new()
var _title := PaperTheme.heading("Shout into the hole", &"echo", PaperTheme.MINT)
var crossed: Array[int] = []
var cursor: int = SHOUT
var held: Dictionary[StringName, bool] = {}
var elapsed: float = -1
var landed: int
var origin: Vector3
var swing: float

func _init(crawl: WalkAreaScene) -> void:
	scene = crawl
	process_mode = PROCESS_MODE_ALWAYS
	name = "EchoChart"

static func forget() -> void:
	last = null

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_to_group(QuestsUI.MODAL_GROUP)
	origin = scene.walker.global_position
	if last == null or last.day != GameClock.get_day_index() or last.world != GameState.world_seed or last.who != GameState.local_player_id:
		last = Chart.new()
	chart = last
	chart.answered.connect(queue_redraw)
	if not GameState.farm_loaded.is_connected(forget):
		GameState.farm_loaded.connect(forget)
	CoopSession.lost.connect(queue_free)
	GameState.farm_loaded.connect(queue_free)
	_title.add_theme_font_size_override(&"font_size", 42)
	PaperTheme.heading_picture(_title, 44)
	add_child(_title)
	add_child(voice)
	voice.stream = hoo()
	for action: StringName in ACTIONS:
		held[action] = Input.is_action_pressed(action)
	for i: int in 4:
		var axis: JoyAxis = JOY_AXIS_LEFT_Y if i < 2 else JOY_AXIS_LEFT_X
		held[ACTIONS[i]] = held[ACTIONS[i]] or Pads.leaning(axis, 1 if i % 2 else -1, DialUI.STICK_REST)
	if chart.retry or chart.busy or chart.saved:
		landed = chart.hole.strip.size()

func _gone() -> bool:
	var who := chart.who
	return not scene.echo_near() or scene.walker.global_position.distance_to(origin) > 0.5 or RoverController.input_blocked \
		or not CoopWalkers.is_in_area(who, LavaCrawl.ID) or CoopWalkers.is_riding(who) or who in CoopBeds.in_bed \
		or GameState.place_of(who) != LavaHub.ZONE or GameState.depth_of(GameState.local_player_id) != 0 or QuestsUI.other_panel_open(get_tree(), self)

func _process(delta: float) -> void:
	if chart.day != GameClock.get_day_index():
		scene._toast("New day! Yesterday's chart may have saved. Check On Foot." if chart.busy or chart.retry else "New day, fresh echoes!")
		queue_free()
	elif _gone():
		queue_free()
	elif swing > 0:
		swing = maxf(0, swing - delta * 3)
		queue_redraw()
	elif elapsed >= 0:
		elapsed += delta
		if landed < chart.hole.strip.size():
			var ledge: Vector2i = chart.hole.strip[landed]
			if elapsed >= STEP * ledge.x:
				_play(-12 if ledge.y else -22)
				landed += 1
		elif elapsed >= STEP * chart.hole.strip[-1].x + voice.stream.get_length():
			elapsed = -1
		queue_redraw()

func _exit_tree() -> void:
	voice.stop()

# A breathy attack and a rising vowel, then a short fall.
static func hoo() -> AudioStreamWAV:
	var tone := AudioStreamWAV.new()
	tone.mix_rate = 22050
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	samples.resize(11024)
	var phase: float = 0
	for i: int in 5512:
		var t: float = i / 5512.0
		phase += TAU * (283 + 115 * sin(PI * t)) / tone.mix_rate
		var wave := sin(phase) + 0.32 * sin(2 * phase) + 0.08 * sin(phase * 9.7) * (1 - t)
		samples.encode_s16(2 * i, roundi(21000 * wave * sin(PI * t)))
	tone.data = samples
	return tone

func _play(db: float) -> void:
	voice.volume_db = db
	voice.play()

func pick(index: int) -> void:
	if is_queued_for_deletion() or _gone() or chart.day != GameClock.get_day_index():
		return
	if index == CLOSE:
		queue_free()
		return
	if chart.busy or swing > 0:
		return
	queue_redraw()
	if index == SHOUT:
		cursor = SHOUT
		if chart.retry:
			chart.send()
		elif chart.saved and chart.mask != 7:
			chart.advance()
			swing = 0 if GameSettings.reduced_effects() else 1
			crossed.clear()
			landed = 0
			elapsed = -1
		else:
			_play(-8)
			elapsed = 0
			landed = 0
	elif not chart.saved and not chart.retry and landed == chart.hole.strip.size() and elapsed < 0:
		chart.note = chart.hole.clue(index)
		if chart.note == "":
			cursor = SHOUT
			chart.send()
		elif index not in crossed:
			crossed.append(index)

func _input(event: InputEvent) -> void:
	if is_queued_for_deletion() or PlaytestNotes.is_typing() or QuestsUI.other_panel_open(get_tree(), self):
		return
	if event is InputEventKey and (event.keycode == KEY_F11 or event.physical_keycode == KEY_F11):
		return
	var push: int = -1
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		var base: int = 2 if event.axis == JOY_AXIS_LEFT_X else 0
		if absf(event.axis_value) < DialUI.STICK_REST:
			held[ACTIONS[base]] = false
			held[ACTIONS[base + 1]] = false
		if absf(event.axis_value) >= DialUI.STICK_PUSH:
			push = base + int(event.axis_value > 0)
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var i: int = _hit(event.position)
			if i >= 0:
				pick(i)
		return
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		for i: int in ACTIONS.size():
			if event.is_action_released(ACTIONS[i]):
				held[ACTIONS[i]] = false
			elif event.is_action_pressed(ACTIONS[i]):
				push = i
		if not event.is_pressed():
			return
	else:
		return
	get_viewport().set_input_as_handled()
	if push < 0 or held[ACTIONS[push]] or event.is_echo():
		return
	held[ACTIONS[push]] = true
	if push >= 4:
		pick(CLOSE if push == 5 else cursor)
	elif push < 2:
		cursor = 0 if cursor >= SHOUT else SHOUT
	else:
		cursor = clampi(cursor + (1 if push == 3 else -1), 0, CLOSE)
	queue_redraw()

func _zoom() -> float:
	return PhoneZoom.page_scale(HALF * 2, size)

func _box(i: int) -> Rect2:
	return Rect2(36 + i * 225, 244, 213, 288) if i < SHOUT else Rect2(180 + (i - SHOUT) * 320, 604, 280, 60)

## Where a tap counts. On a small screen the two keys reach to the foot of the page.
func _tap(i: int) -> Rect2:
	return _box(i).grow_individual(0, 7, 0, 26) if i >= SHOUT and PhoneZoom.is_small() else _box(i)

## The drawing or key under a place on the screen, or -1.
func _hit(place: Vector2) -> int:
	var at: Vector2 = (place - size / 2) / _zoom() + HALF
	for i: int in 6:
		if _tap(i).has_point(at):
			return i
	return -1

func _pill(rect: Rect2, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(22)
	draw_style_box(style, rect)

func _text(x: float, y: float, words: String, px: int = 25, color: Color = PaperTheme.INK) -> void:
	px = PhoneZoom.drawn(self, px, _zoom())
	draw_string(ScopeTheme.body_font(), Vector2(x - 450, y + px * 0.34), words, HORIZONTAL_ALIGNMENT_CENTER, 900, px, color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.77))
	var corner := size / 2 - HALF * _zoom()
	PhoneZoom.lay(self, corner, _zoom())
	draw_style_box(PaperTheme.sheet(), Rect2(Vector2.ZERO, HALF * 2))
	_title.position = corner + Vector2(302, 10) * _zoom()
	_title.scale = Vector2.ONE * _zoom()
	draw_style_box(PaperTheme.tag_box(PaperTheme.MINT), Rect2(733, 21, 178, 42))
	_text(822, 41, "%d of 3" % (chart.which + 1))
	# Swing the same funnel between the three mouths.
	for i: int in 3:
		draw_circle(Vector2(60 + i * 50, 41), 19, ROCK)
		draw_circle(Vector2(60 + i * 50, 41), 14, INK)
	var tip := Vector2(60 + 50 * (chart.which - smoothstep(0, 1, swing)), 41 - 16 * sin(PI * swing))
	draw_line(tip, tip + Vector2(14, 0), PaperTheme.RUST_INK, 8)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(31, -16), tip + Vector2(31, 16)]), EchoWall.TIN)
	draw_line(tip + Vector2(31, -16), tip + Vector2(31, 16), PaperTheme.RUST_INK, 6)
	_text(480, 85, "Near ledges answer early. Wide ledges make big rings.")
	draw_style_box(PaperTheme.pastel_box(PaperTheme.MINT), Rect2(36, 109, 888, 120))
	draw_line(Vector2(89, 154), Vector2(871, 154), NotebookSticker.PENCIL, 6)
	for step: int in 8:
		var x: int = 116 + step * 104
		draw_circle(Vector2(x, 154), 5, INK)
		_text(x, 207, str(step + 1), 22)
	for i: int in landed:
		var ledge: Vector2i = chart.hole.strip[i]
		var r: float = 31 if ledge.y else 15
		if elapsed >= 0 and not GameSettings.reduced_effects():
			r *= smoothstep(0, 0.13, elapsed - STEP * ledge.x)
		draw_circle(Vector2(12 + ledge.x * 104, 154), r, PaperTheme.GOOD, false, 6, true)
	for i: int in 4:
		var tile := _box(i)
		var x := tile.get_center().x
		draw_style_box(PaperTheme.pastel_box(PaperTheme.BLUE), tile)
		draw_style_box(PaperTheme.card_box(NotebookPaper.PAPER), Rect2(x - 78, 248, 166, 238))
		for step: int in 8:
			var y: int = 263 + step * 29
			_text(x - 91, y, str(step + 1), 19)
			draw_dashed_line(Vector2(x - 74, y), Vector2(x + 74, y), NotebookSticker.PENCIL, 2)
		for p: Vector2i in chart.hole.drawings[i]:
			_pill(Rect2(x - 78, 225 + p.x * 29, 110 if p.y else 46, 18), PaperTheme.GOOD)
		_text(x, 514, "ABCD"[i], 24)
		if i in crossed:
			for d: int in [-1, 1]:
				draw_line(Vector2(x - 49 * d, 341), Vector2(x + 49 * d, 427), PaperTheme.BAD, 12, true)
	var label: String = "Send again" if chart.retry else ("Next hole" if chart.saved and chart.mask != 7 else "Shout")
	for i: int in [SHOUT, CLOSE]:
		var kind: StringName = ScopeTheme.MAIN_KEY if i == SHOUT else &"Button"
		draw_style_box(PaperTheme.theme().get_stylebox(&"normal", kind), _box(i))
		_text(_box(i).get_center().x, 634, label if i == SHOUT else "Close")
	draw_style_box(PaperTheme.ring(), _box(cursor))
	var odd: String = "   " + EchoHoles.answer(chart.world, chart.total - 1) if chart.saved and elapsed < 0 else ""
	var px: int = PhoneZoom.drawn(self, 22, _zoom())
	draw_multiline_string(ScopeTheme.body_font(), Vector2(30, 560), chart.note + odd, HORIZONTAL_ALIGNMENT_CENTER, 900, px, 2, PaperTheme.TITLE_INK)
