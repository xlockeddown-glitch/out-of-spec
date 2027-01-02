class_name TunnelBenchSection
extends VBoxContainer
## The drawings use the same readings as the cards. Tape shapes are peaks from the clips.

const CLIP_PATH := "res://assets/sounds/%s.wav"
## A centimeter in the tanks, and a millimeter under the lens, in drawing units.
const CM_PX := 1.9
const LENS_PX := 64.0
const TANK := Vector2(84, 76)

var quest: String
var _view := Control.new()
var _keys: HBoxContainer
var _audio: AudioStreamPlayer
var _state: Dictionary = {}
var _flow: float = 0.0
var _playing: int = -1

func _ready() -> void:
	custom_minimum_size.x = 300.0
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_view.custom_minimum_size.y = 124.0 if quest == IceTapeTrialQuest.ID else 176.0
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
	_audio.finished.connect(_stopped)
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
		_playing = -1
		_state = state
	visible = not state.is_empty()
	set_process(float(state.get("speed", 0.0)) > 0.0 or _playing >= 0)
	_view.queue_redraw()

func _process(delta: float) -> void:
	_flow = fposmod(_flow + delta * float(_state.get("speed", 0.0)) * 30.0, 200.0)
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
	_playing = index
	set_process(true)

func _stopped() -> void:
	_playing = -1
	set_process(false)
	_view.queue_redraw()

func _draw_station() -> void:
	if _state.is_empty():
		return
	match quest:
		BaitSiphonQuest.ID:
			_block(Rect2(Vector2.ZERO, _view.size), TunnelBench.GLASS, 12)
			_draw_siphon(_view.size.x * 0.5)
		LiftCrackQuest.ID:
			_draw_gauge()
		IceTapeTrialQuest.ID:
			_draw_tapes()

func _block(at: Rect2, fill: Color, corner: int = 8, edge: int = 2) -> void:
	_view.draw_style_box(ScopeTheme.box(fill, TunnelBench.INK if edge > 2 else fill.darkened(0.28), edge, corner, 0), at)

func _words(text: String, middle: Vector2, size_px: int, color: Color = TunnelBench.INK) -> void:
	var font := _view.get_theme_default_font()
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	_view.draw_string(font, middle + Vector2(-wide * 0.5, size_px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

## Both tanks have the same width, so the drawing shows the same heights as the arithmetic.
func _draw_siphon(middle: float) -> void:
	var bases: Array[Vector2] = [Vector2(middle - 116.0, 140.0), Vector2(middle + 26.0, 140.0 - _state.offset * CM_PX)]
	_block(Rect2(bases[0] + Vector2(-8, 1), Vector2(TANK.x + 16.0, _view.size.y - 145.0)), TunnelBench.WOOD_LIGHT, 5)
	_block(Rect2(bases[1] + Vector2(-8, 1), Vector2(TANK.x + 16.0, 9)), TunnelBench.WOOD_LIGHT, 4)
	var tops: Array[float] = []
	for i: int in 2:
		var base := bases[i]
		var liters: float = _state.bait if i == 0 else _state.spare
		var height: float = liters * CM_PX / BaitSiphonQuest.tune().l_per_cm
		tops.append(base.y - height)
		_block(Rect2(base - Vector2(0, TANK.y), TANK), NotebookPaper.PAPER, 9, 3)
		_block(Rect2(base + Vector2(4, -height), Vector2(TANK.x - 8.0, height - 3.0)), TunnelBench.WATER, 6, 0)
		_view.draw_line(base + Vector2(8, -height + 2.0), base + Vector2(TANK.x - 8.0, -height + 2.0), TunnelBench.GLASS, 4, true)
	_shrimp(bases[0] + Vector2(26, -14))
	_block(Rect2(bases[0] + Vector2(-5, -TANK.y - 7.0), Vector2(TANK.x + 10.0, 13)), TunnelBench.CORAL, 6)
	_block(Rect2(bases[1] + Vector2(-5, -TANK.y - 3.0), Vector2(TANK.x + 10.0, 8)), TunnelBench.HONEY, 4)
	if _state.get("settled", false):
		_view.draw_dashed_line(Vector2(bases[0].x + TANK.x + 4.0, tops[0]), Vector2(bases[1].x - 4.0, tops[1]), TunnelBench.INK, 2, 6)
	var from := bases[0] + Vector2(TANK.x - 22.0, -9)
	var to := bases[1] + Vector2(24, -9)
	var high := minf(from.y, to.y) - TANK.y - 8.0
	var bend := Curve2D.new()
	bend.add_point(from)
	bend.add_point(Vector2(from.x, from.y - TANK.y), Vector2.ZERO, Vector2(0, high - from.y + TANK.y - 6.0))
	bend.add_point(Vector2(to.x, to.y - TANK.y), Vector2(0, high - to.y + TANK.y - 6.0), Vector2.ZERO)
	bend.add_point(to)
	var hose := bend.get_baked_points()
	_view.draw_polyline(hose, TunnelBench.INK, 13, true)
	_view.draw_polyline(hose, TunnelBench.MINT, 9, true)
	_view.draw_polyline(hose, TunnelBench.WATER.darkened(0.2) if _state.wet else NotebookPaper.PAPER, 4, true)
	if float(_state.speed) > 0.0:
		var along := fposmod(_flow, 20.0)
		while along < bend.get_baked_length():
			_view.draw_circle(bend.sample_baked(along), 2.6, NotebookPaper.PAPER)
			along += 20.0

func _shrimp(at: Vector2) -> void:
	_view.draw_arc(at + Vector2(3, 3), 9.0, PI * 1.02, TAU, 12, TunnelBench.SHRIMP, 8, true)
	_view.draw_circle(at + Vector2(-6, 2), 5.5, TunnelBench.SHRIMP)
	_view.draw_line(at + Vector2(12, 3), at + Vector2(17, 7), TunnelBench.SHRIMP, 5, true)
	_view.draw_circle(at + Vector2(-8, 0), 1.7, TunnelBench.INK)

## The crack lies under the scales at its real width. The lens makes one pair of marks big enough to judge.
func _draw_gauge() -> void:
	var lens := int(_state.mark) >= 0
	var wide := _view.size.x
	var pitch := (wide - 28.0) / 14.0
	var zero := 14.0
	var crack: float = _state.reading / 10.0
	_block(Rect2(0, 0, wide, 94.0 if lens else _view.size.y), TunnelBench.ROCK_LIGHT, 12)
	var gap := PackedVector2Array()
	var deep := 88.0 if lens else _view.size.y - 6.0
	for i: int in 7:
		gap.append(Vector2(zero + (0.0 if i % 2 == 0 else -4.0), 6.0 + (deep - 6.0) * i / 6.0))
	for i: int in range(6, -1, -1):
		gap.append(Vector2(zero + crack * pitch + (0.0 if i % 2 == 0 else 4.0), 6.0 + (deep - 6.0) * i / 6.0))
	_view.draw_colored_polygon(gap, TunnelBench.INK)
	var top := 14.0 if lens else 50.0
	_block(Rect2(zero - 8.0, top, wide - 12.0, 35), TunnelBench.HONEY, 7)
	for i: int in 14:
		var x := zero + i * pitch
		_view.draw_line(Vector2(x, top + 34.0), Vector2(x, top + 23.0), TunnelBench.INK, 2)
		if i <= 12:
			_words(SP811.integer(i), Vector2(x, top + 12.0), 14)
	var start: float = zero + (crack if _state.slid else 0.0) * pitch
	_block(Rect2(start - 2.0, top + 36.0, pitch * 9.0 + 9.0, 26), TunnelBench.LILAC, 7)
	for i: int in 11:
		var x := start + i * 0.9 * pitch
		_view.draw_line(Vector2(x, top + 37.0), Vector2(x, top + (51.0 if i % 5 == 0 else 46.0)), TunnelBench.INK, 2)
	if lens:
		_draw_lens(int(_state.mark), start + int(_state.mark) * 0.9 * pitch, top + 36.0)

func _draw_lens(mark: int, from_x: float, from_y: float) -> void:
	var glass := Rect2(0, 100, _view.size.x, _view.size.y - 100.0)
	var middle := glass.size.x * 0.5
	var seam := glass.position.y + glass.size.y * 0.5
	_view.draw_line(Vector2(from_x, from_y - 12.0), Vector2(from_x, from_y + 20.0), TunnelBench.CORAL, 4, true)
	_view.draw_line(Vector2(from_x, from_y + 20.0), Vector2(middle, glass.position.y + 2.0), TunnelBench.CORAL, 3, true)
	_block(glass, TunnelBench.LILAC, 12)
	_block(Rect2(glass.position, Vector2(glass.size.x, glass.size.y * 0.5)), TunnelBench.HONEY, 12)
	var here := LiftCrackQuest.marks(_state.reading, mark).y
	for mm: int in range(0, 15):
		var x := middle + (mm - here) * LENS_PX
		if x > 8.0 and x < glass.size.x - 8.0:
			_view.draw_line(Vector2(x, seam), Vector2(x, seam - 15.0), TunnelBench.INK, 3)
			_words(SP811.integer(mm), Vector2(x, seam - 25.0), 15)
	for i: int in 11:
		var x := middle + (i - mark) * 0.9 * LENS_PX
		if x > 8.0 and x < glass.size.x - 8.0:
			_view.draw_line(Vector2(x, seam), Vector2(x, seam + 15.0), TunnelBench.CORAL if i == mark else TunnelBench.INK, 5 if i == mark else 3)
			_words(SP811.integer(i), Vector2(x, seam + 25.0), 15)

## Each card has the color of its own key. The line across it follows the clip while it plays.
func _draw_tapes() -> void:
	var bands: Array = IceTapeTrialQuest.tune().waveforms
	var width := _view.size.x / IceTapeTrialQuest.TAPE_COUNT
	var middle := _view.size.y * 0.5 + 9.0
	for i: int in IceTapeTrialQuest.TAPE_COUNT:
		var wave: Array = bands[_state.clips[i]]
		var playing := i == _playing
		_block(Rect2(i * width + 2.0, 0, width - 4.0, _view.size.y), SideCardUI.KEY_FACES[i], 12, 3 if playing else 2)
		_words(SP811.integer(i + 1), Vector2((i + 0.5) * width, 15), 18)
		var start := i * width + 13.0
		var across := width - 26.0
		for j: int in wave.size():
			var x := start + across * j / (wave.size() - 1.0)
			var height: float = maxf(1.0, (_view.size.y * 0.5 - 20.0) * wave[j])
			_view.draw_line(Vector2(x, middle - height), Vector2(x, middle + height), TunnelBench.INK, 2.4, true)
		if playing:
			var x := start + across * clampf(_audio.get_playback_position() / _audio.stream.get_length(), 0.0, 1.0)
			_view.draw_line(Vector2(x, 28), Vector2(x, _view.size.y - 8.0), TunnelBench.CORAL, 4, true)
