extends Node3D

const Q := preload("res://scripts/quest/tune_quest.gd")
const Form := preload("res://scripts/world/gallery_form.gd")
const TUNE: Array[int] = [3, 4, 5, 4, 3, 2, 3, 1, 2, 3, 4, 3, 2, 3, 2, 1]
const BEAT: float = 0.625
var voice := AudioStreamPlayer.new()
var glow := TunnelLook.glow_mat(Color("#fff3cb"), 1.0, false)
var threads := MeshInstance3D.new()
var water := MeshInstance3D.new()
var bit: int
var wet: bool
## When the card last closed. A host's reply this soon after is for that card and stays silent;
## someone who never opened it still hears a friend's pour and note.
const CLOSED_QUIET_MS: int = 6000
var closed_ms: int = -CLOSED_QUIET_MS
var elapsed: float
var rate: float
var index: int = -1
## The evening tune is once a day for each farm, however often the gallery is built again.
static var evening: Array = []

class Strip extends Control:
	var rates: Array[float] = []

	func refresh() -> void:
		var row: Dictionary = GameState.side_state[Q.ID]
		var step: int = Q.STAGES.find(row.stage)
		var pair: int = clampi(step - 1, 0, 2)
		rates.assign([Q.ERRORS[pair]])
		if step > 0 and (step >= 4 or Q.heard(row)):
			rates.append(Q.wet_rate(pair, Q.low(GameState, pair)))
		custom_minimum_size.y = 52 * rates.size()
		queue_redraw()

	func curve(speed: float, y: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i: int in 501:
			var t: float = i * Q.SECONDS / 500.0
			points.append(Vector2(96 + (size.x - 108) * i / 500.0, y - 32 * Q.swell(speed, t)))
		return points

	func _draw() -> void:
		for i: int in rates.size():
			var y: float = 43 + i * 52
			var ink: Color = PaperTheme.TEAL_INK if i == 0 else PaperTheme.RUST_INK
			draw_string(get_theme_default_font(), Vector2(2, y - 8), Q.line("before" if i == 0 else "after_spoon"), HORIZONTAL_ALIGNMENT_LEFT, 92, 21, PaperTheme.INK)
			var points: PackedVector2Array = curve(rates[i], y)
			for second: int in Q.SECONDS + 1:
				var x: float = points[second * 100].x
				draw_line(Vector2(x, y - 38), Vector2(x, y + 4), Color(PaperTheme.INK, 0.38), 2)
			draw_polyline(points, ink, 4, true)

func open_card() -> void:
	if QuestsUI.other_panel_open(get_tree()):
		return
	var page := SideCardUI.new()
	page.quest = Q.ID
	page.describe = Q.card
	add_child(page)
	var strip := Strip.new()
	page._lines.get_parent().add_child(strip)
	page._lines.get_parent().move_child(strip, page._actions.get_index())
	GameState.side_changed.connect(strip.refresh)
	strip.refresh()
	page._again.pressed.connect(listen)
	page.tree_exiting.connect(hush)
	closed_ms = -CLOSED_QUIET_MS
	listen()

# One seamless cycle. The higher partials carry the swell on small speakers.
static func glass() -> AudioStreamWAV:
	var tone := AudioStreamWAV.new()
	var samples := PackedByteArray()
	samples.resize(512)
	for i: int in 256:
		var a: float = TAU * i / 256
		samples.encode_s16(i * 2, roundi(18000 * (sin(a) + 0.42 * sin(2 * a) + 0.22 * sin(3 * a) + 0.1 * sin(5 * a))))
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = roundi(256 * Q.note(Q.LENGTHS[0]))
	tone.data = samples
	tone.loop_end = 256
	tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return tone

func _ready() -> void:
	rotation.y = PI / 4
	add_child(voice)
	# One surface each for the light and the water, even with all three pairs full.
	threads.material_override = glow
	add_child(threads)
	_light(0)
	threads.hide()
	add_child(water)
	_refresh(true)
	GameState.side_changed.connect(_refresh)

func _refresh(initial: bool = false) -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	var previous: int = bit
	var poured: bool = wet
	bit = Q.STAGES.find(row.stage)
	wet = bit in range(4) and Q.heard(row)
	var count: int = clampi(bit - 1 + int(wet), 0, 3)
	water.visible = count > 0
	water.mesh = RoundKit.made("nana_water_%d" % maxi(1, count), func(art: RoundKit) -> void:
		for i: int in maxi(1, count):
			var base: Vector3 = Form.tube_base(2 * i + 1)
			art.can(0.083, 0.083, 0.12, MaybeYardProps.TEAL, base + Vector3.UP * 0.05, Vector3.ZERO, 8))
	if initial or (previous == bit and poured == wet):
		return
	voice.stop()
	index = -1
	threads.hide()
	if bit == 5:
		play_tune()
	elif Time.get_ticks_msec() - closed_ms < CLOSED_QUIET_MS:
		return  # The host can reply just after the card closed.
	elif wet or bit == 1:
		listen()
	elif bit in [2, 3, 4]:
		_sound(bit - 2, 0.0)

func listen() -> void:
	if bit not in range(4) or (bit == 0 and not wet):
		return
	var pair: int = maxi(0, bit - 1)
	_sound(pair, Q.wet_rate(pair, Q.low(GameState, pair)) if bit > 0 and wet else Q.ERRORS[pair])

## Leaving the card quiets a sounding pair. The goodnight tune plays on.
func hush() -> void:
	closed_ms = Time.get_ticks_msec()
	if index < 0:
		voice.stop()
		threads.hide()

func _sound(pair: int, speed: float) -> void:
	rate = speed
	elapsed = 0
	voice.stream = glass()
	voice.volume_linear = 0
	voice.pitch_scale = Q.note(Q.LENGTHS[pair]) / Q.note(Q.LENGTHS[0])
	voice.play()
	_light(pair)

func _light(pair: int) -> void:
	threads.mesh = RoundKit.made("nana_light_%d" % pair, func(art: RoundKit) -> void:
		for i: int in (2 if pair < 3 else 1):
			var foot: Vector3 = Form.tube_base(pair * 2 + i if pair < 3 else pair + 3)
			var at := Vector3(foot.x, (1.8 + foot.y) / 2, 0.083)
			art.ball(Vector3(0.052, 1.55 - foot.y, 0.035), Color.WHITE, at, Vector3.ZERO, 8))
	threads.show()

func play_tune() -> void:
	if index >= 0:
		return
	index = 0
	elapsed = 0
	voice.stream = SingingCaveSounds.CHIME
	_next()

func _next() -> void:
	var key: int = TUNE[index] - 1
	voice.pitch_scale = Q.note(Q.LENGTHS[key]) / Q.note(Q.LENGTHS[2])
	voice.volume_db = -21 if key < 3 else -24
	voice.play()
	_light(key)
	index += 1

func _process(delta: float) -> void:
	if bit == 5:
		var day: int = GameClock.get_day_index()
		var tonight: Array = [GameState.world_seed, day]
		if evening != tonight and GameClock.elapsed_days >= GameClock.elapsed_at_hour(day, 20) and GameClock.elapsed_days < GameClock.elapsed_at_hour(day, 21):
			evening = tonight
			play_tune()
	elapsed += delta
	if index >= 0:
		if elapsed < index * BEAT:
			return
		if index < TUNE.size():
			_next()
			return
		index = -1
	elif not threads.visible:
		return
	elif rate == 0 and bit in [2, 3] and elapsed >= 1.25:
		# Hold the tuned note before introducing the next pair.
		listen()
	elif elapsed < Q.SECONDS:
		var level: float = Q.swell(rate, elapsed) if rate > 0 else 1.0
		glow.emission_energy_multiplier = 1.1 if GameSettings.reduced_effects() else 0.8 + level * 0.6
		voice.volume_linear = db_to_linear(-24) * level * smoothstep(0, 0.12, minf(elapsed, (1.25 if rate == 0 and bit in [2, 3] else Q.SECONDS) - elapsed))
		return
	voice.stop()
	threads.hide()
