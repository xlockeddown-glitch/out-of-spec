class_name TunnelBenchSection
extends VBoxContainer
## The drawings use the same readings as the cards. Tape shapes are peaks from the clips.

const CLIP_PATH := "res://assets/sounds/%s.wav"
const WATER := TunnelBench.TEAL
const PLATE := PaperTheme.HONEY

var quest: String
var _view := Control.new()
var _keys: HBoxContainer
var _audio: AudioStreamPlayer
var _state: Dictionary = {}
var _flow: float = 0.0

func _ready() -> void:
	custom_minimum_size.x = 238.0
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_view.custom_minimum_size.y = 132.0
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	_view.draw.connect(_draw_station)
	add_child(_view)
	if quest != IceTapeTrialQuest.ID:
		return
	_keys = HBoxContainer.new()
	_audio = AudioStreamPlayer.new()
	add_child(_keys)
	add_child(_audio)
	for i: int in IceTapeTrialQuest.TAPE_COUNT:
		var label := IceTapeTrialQuest.line("play", {"n": SP811.integer(i + 1)})
		var button := ScopeTheme.button(label, 18)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_play.bind(i))
		_keys.add_child(button)

func update(state: Dictionary) -> void:
	if state != _state:
		if _audio and _audio.playing:
			_audio.stop()
		_state = state
	visible = not state.is_empty()
	set_process(float(state.get("speed", 0.0)) > 0.0)
	_view.queue_redraw()

func _process(delta: float) -> void:
	_flow = fposmod(_flow + delta * float(_state.speed) * 30.0, 200.0)
	_view.queue_redraw()

func stops() -> Array[Control]:
	var keys: Array[Control] = []
	if visible and _keys:
		for key: Control in _keys.get_children():
			keys.append(key)
	return keys

func _play(index: int) -> void:
	var d := IceTapeTrialQuest.tune()
	var clip: int = _state.clips[index]
	var key: String = d.sources[clip] if clip < d.sources.size() else d.boot
	_audio.stream = load(CLIP_PATH % key)
	_audio.play()

func _draw_station() -> void:
	if _state.is_empty():
		return
	var face := Rect2(Vector2.ZERO, _view.size)
	_view.draw_style_box(PaperTheme.tag_box(NotebookPaper.PAPER), face)
	var center := _view.size * 0.5
	match quest:
		BaitSiphonQuest.ID:
			_draw_siphon(center)
		LiftCrackQuest.ID:
			_draw_gauge(center)
		IceTapeTrialQuest.ID:
			_draw_tapes()

func _draw_siphon(center: Vector2) -> void:
	var left := center + Vector2(-80.0, 38.0)
	var right := center + Vector2(28.0, 38.0 - _state.offset * 1.3)
	for i: int in 2:
		var base := left if i == 0 else right
		var liters: float = _state.bait if i == 0 else _state.spare
		var height: float = liters * 1.3 / BaitSiphonQuest.tune().l_per_cm
		_view.draw_rect(Rect2(base + Vector2(0, -58), Vector2(54, 58)), TunnelBench.INK, false, 3)
		_view.draw_rect(Rect2(base + Vector2(2, -height), Vector2(50, height)), WATER)
		_view.draw_line(base + Vector2(-4, -58), base + Vector2(58, -58), TunnelBench.INK, 5, true)
	var hose := PackedVector2Array([left + Vector2(27, -12), left + Vector2(27, -61),
		left + Vector2(40, -70), Vector2(center.x, minf(left.y, right.y) - 60.0),
		right + Vector2(15, -66), right + Vector2(27, -60), right + Vector2(27, -9)])
	_view.draw_polyline(hose, TunnelBench.INK, 7, true)
	_view.draw_polyline(hose, WATER if _state.wet else PLATE, 3, true)
	if float(_state.speed) > 0.0:
		var distance := 0.0
		for i: int in hose.size() - 1:
			var from := hose[i]
			var to := hose[i + 1]
			var length := from.distance_to(to)
			var dot_at := fposmod(_flow - distance, 20.0)
			while dot_at < length:
				_view.draw_circle(from.lerp(to, dot_at / length), 2.1, NotebookPaper.PAPER)
				dot_at += 20.0
			distance += length

func _draw_gauge(center: Vector2) -> void:
	var width := _view.size.x - 24.0
	var pitch := width / 13.0
	var zero := center.x - width * 0.5
	var format := ThemeDB.fallback_font
	var text_size := 13
	_view.draw_rect(Rect2(zero, 30, width, 32), PLATE)
	for i: int in 14:
		var x := zero + i * pitch
		_view.draw_line(Vector2(x, 62), Vector2(x, 50), TunnelBench.INK, 2)
		if i <= 10:
			_view.draw_string(format, Vector2(x - 4, 47), SP811.integer(i), HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, TunnelBench.INK)
	var start: float = zero + (_state.reading / 10.0 if _state.slid else 1.0) * pitch
	_view.draw_rect(Rect2(start, 67, pitch * 8.2, 27), PaperTheme.LILAC)
	for i: int in 10:
		var fraction: float = LiftCrackQuest.marks(_state.reading, i).y - _state.reading / 10.0
		var x := start + fraction * pitch
		_view.draw_line(Vector2(x, 67), Vector2(x, 80), TunnelBench.INK, 2)
		if i == int(_state.mark):
			_view.draw_line(Vector2(x, 49), Vector2(x, 94), TunnelBench.TEAL, 3)
			_view.draw_string(format, Vector2(x - 4, 113), SP811.integer(i), HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, TunnelBench.INK)

func _draw_tapes() -> void:
	var bands: Array = IceTapeTrialQuest.tune().waveforms
	var width := _view.size.x / IceTapeTrialQuest.TAPE_COUNT
	var middle := _view.size.y * 0.5
	for i: int in IceTapeTrialQuest.TAPE_COUNT:
		var wave: Array = bands[_state.clips[i]]
		var start := i * width + 8.0
		_view.draw_line(Vector2(start, middle), Vector2(start + width - 16.0, middle), TunnelBench.INK, 1.0)
		for j: int in wave.size():
			var x := start + (width - 16.0) * j / (wave.size() - 1.0)
			var height: float = 38.0 * wave[j]
			_view.draw_line(Vector2(x, middle - height), Vector2(x, middle + height), WATER, 2.0)
