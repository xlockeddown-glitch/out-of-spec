extends Control
## The beanbags (slice 1121). While the tape is out: the peg, each bag at its true width and every reading
## so far. In the daily round: the throw from the side, in real time, and where the bag lands.
const PEG_X := 14.0
const CM := 3.0
const METER := 40.0
const THROW_X := 16.0
const GROUND := 158.0

var _day := -1
var _throws := -1
var _landed := -1
var _push := 0
var _seconds := 0.0
var _motion: Tween


func _ready() -> void:
	custom_minimum_size = Vector2(238, 196)
	mouse_filter = MOUSE_FILTER_IGNORE
	GameState.side_changed.connect(_refresh)
	# The peg moves in the morning. A guest gets no day_started.
	GameClock.day_started.connect(_new_day.unbind(1))
	GameClock.guest_time_shown.connect(_new_day)
	_day = GameClock.get_day_index()
	_refresh()


func _new_day() -> void:
	if _day != GameClock.get_day_index():
		_day = GameClock.get_day_index()
		_refresh()


func _refresh() -> void:
	var row: Dictionary = GameState.side_state[BeanbagQuest.ID]
	if row.stage == "chosen":
		var throws: int = BeanbagQuest.thrown(row)
		if throws == 0:
			_landed = -1
		elif _throws >= 0 and throws > _throws:
			_throw(BeanbagQuest.push_of(row))
		_throws = throws
	queue_redraw()


func _throw(push: int) -> void:
	_landed = push
	if _motion:
		_motion.kill()
	var takes: float = BeanbagQuest.flies_s(push)
	if GameSettings.reduced_effects():
		_fly(takes)
		return
	_motion = create_tween()
	_motion.tween_method(_fly, 0.0, takes, takes)


func _fly(seconds: float) -> void:
	_seconds = seconds
	queue_redraw()


func _draw() -> void:
	var row: Dictionary = GameState.side_state[BeanbagQuest.ID]
	draw_set_transform(Vector2((size.x - 238) * 0.5, (size.y - 196) * 0.5))
	match row.stage:
		"", "asked", "taped":
			_tape(46.0, "ferro_edge", int(row.found))
			_tape(156.0, "dov_edge", int(row.found))
		"depends", "told":
			_one_round(row.stage == "told")
		"chosen":
			_court()


func _text(at: Vector2, words: String, tint: Color = PaperTheme.INK) -> void:
	draw_string(get_theme_default_font(), at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tint)


func _peg(y: float) -> void:
	draw_line(Vector2(PEG_X, y - 26), Vector2(PEG_X, y + 26), PaperTheme.RUST_INK, 6)
	draw_circle(Vector2(PEG_X, y - 26), 5, PaperTheme.RUST_INK)


func _bag(at: Vector2, wide: float, tint: Color) -> void:
	draw_circle(at, wide * 0.5, tint)
	draw_arc(at, maxf(2.0, wide * 0.5 - 4.0), 0, TAU, 28, PaperTheme.INK, 1.5)


## A tape from the peg to `cm`, with what it reads. The reading to the middle goes under the bag, which is
## `wide` pixels across.
func _reading(y: float, cm: int, above: bool, wide := 0.0) -> void:
	var x := PEG_X + cm * CM
	var way := -1.0 if above else 1.0
	draw_line(Vector2(PEG_X, y + way * 3), Vector2(x, y + way * 3), PaperTheme.TEAL_INK, 3)
	draw_line(Vector2(x, y), Vector2(x, y + (-27.0 if above else wide * 0.5 + 4)), PaperTheme.TEAL_INK, 2)
	_text(Vector2(x - 46, y - 30) if above else Vector2(x - 24, y + wide * 0.5 + 21), SP811.integer(cm) + " cm", PaperTheme.TEAL_INK)


func _tape(y: float, edge: String, found: int) -> void:
	var first: int = BeanbagQuest.PAIRS.find(edge)
	var wide: float = BeanbagQuest.wide_cm(edge) * CM
	_peg(y)
	_bag(Vector2(PEG_X + BeanbagQuest.taped_cm(BeanbagQuest.PAIRS[first + 1]) * CM, y), wide,
		PaperTheme.HONEY.darkened(0.12) if first == 0 else PaperTheme.MINT.darkened(0.12))
	for i: int in 2:
		if found & (1 << (first + i)):
			_reading(y, BeanbagQuest.taped_cm(BeanbagQuest.PAIRS[first + i]), i == 0, wide)


func _one_round(known: bool) -> void:
	var y := 98.0
	_peg(y)
	var wide: float = BeanbagQuest.wide_cm("ferro_edge") * CM
	_bag(Vector2(PEG_X + BeanbagQuest.middle_cm() * CM, y), wide, PaperTheme.HONEY.darkened(0.12))
	_reading(y, BeanbagQuest.tune().round_edge_cm, true)
	if known:
		_reading(y, BeanbagQuest.middle_cm(), false, wide)


## One meter between the posts, the peg where it is today, and the bag on its way.
func _court() -> void:
	draw_line(Vector2(2, GROUND), Vector2(236, GROUND), PaperTheme.MUTED, 3)
	for i: int in range(1, 6):
		var x := THROW_X + i * METER
		draw_line(Vector2(x, GROUND), Vector2(x, GROUND + 7), PaperTheme.MUTED, 2)
		_text(Vector2(x - 12, GROUND + 26), SP811.integer(i) + " m", PaperTheme.MUTED)
	draw_circle(Vector2(THROW_X, GROUND - 36), 7, PaperTheme.INK)
	draw_line(Vector2(THROW_X, GROUND - 30), Vector2(THROW_X, GROUND - 2), PaperTheme.INK, 6)
	var peg := THROW_X + BeanbagQuest.peg_m(GameState) * METER
	draw_line(Vector2(peg, GROUND - 24), Vector2(peg, GROUND), PaperTheme.RUST_INK, 5)
	draw_circle(Vector2(peg, GROUND - 26), 5, PaperTheme.RUST_INK)
	if _landed < 0:
		return
	var far: float = BeanbagQuest.flies_m(_landed)
	var part: float = clampf(_seconds / BeanbagQuest.flies_s(_landed), 0.0, 1.0)
	for i: int in 24:
		if i / 24.0 <= part:
			draw_circle(_arc(far, i / 24.0), 1.6, PaperTheme.MUTED)
	draw_circle(_arc(far, part), 6, PaperTheme.TEAL_INK)


## Thrown up at 45 degrees, it goes a quarter as high as it goes far.
func _arc(far: float, part: float) -> Vector2:
	return Vector2(THROW_X + far * part * METER, GROUND - 5 - far * part * (1.0 - part) * METER)
