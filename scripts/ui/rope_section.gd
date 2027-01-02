extends FieldSection
## The rope of "Who Pulls Harder" (slice 1264): hold the key to lean into it and let go to ease off. The bar at
## the top is the player's own scale. In the daily game the green part moves.
const Q := preload("res://scripts/quest/rope_scale_quest.gd")
const TOP_N := 400.0
const BAR := Rect2(16, 30, 308, 20)
## How fast the pull grows and drops, in newtons a second.
const GROWS := 190.0
const DROPS := 170.0
## How long the needle may be out of the green before the day's game is over.
const SLACK_S := 0.5

var pull: float = 0.0
## Seconds in the green so far, and since the needle was last there.
var steady: float = 0.0
var _out: float = 0.0
var _running: bool = false
var _stage: String = "?"
var _sent: bool = false
## The day that the daily game was started on.
var _day: int = 0
var _pull: Button


func quest() -> String:
	return Q.ID


func _make_keys() -> void:
	_pull = add_key(Q.line("pull"), Callable())
	let_hold(_pull)


func hold_key() -> Button:
	return _pull if _pull.visible else null


func _pulling() -> bool:
	return _stage in ["asked", "post", "chosen"]


func _changed() -> void:
	if row().stage != _stage:
		_stage = row().stage
		_start_over()
	_pull.visible = _pulling()
	super()


func _not_taken() -> void:
	# The daily game starts over by itself, once the rope is slack.
	if _stage != "chosen":
		_start_over()


func _start_over() -> void:
	_day = FieldDay.today()
	pull = 0.0
	steady = 0.0
	_out = 0.0
	_running = false
	_sent = false
	_holding = false


func green() -> float:
	return Q.green_at(GameState, steady) if _stage == "chosen" else float(Q.pull_n())


func half() -> float:
	return Q.half_at(steady) if _stage == "chosen" else float(Q.tune().green_half)


func tick(delta: float) -> void:
	if not _pulling():
		return
	if _stage == "chosen" and not _sent and _day != FieldDay.today():
		_start_over()  # The green moves in another way from now on.
	pull = clampf(pull + (GROWS if _holding else -DROPS) * delta, 0.0, TOP_N)
	_paper.queue_redraw()
	if _sent:
		if _stage == "chosen" and pull == 0.0 and _outbox.is_empty():
			_start_over()  # Ready for the next try.
		return
	var inside: bool = absf(pull - green()) <= half()
	if inside:
		_running = true
		_out = 0.0
		steady += delta
	elif _running:
		_out += delta
	if _stage == "chosen":
		if _running and (_out >= SLACK_S or steady * 10.0 >= Q.LONGEST):
			_sent = true
			send(Q.result(mini(int(steady * 10.0), Q.LONGEST)))
	elif steady >= Q.tune().hold_s:
		_sent = true
		send(Q.HELD if _stage == "asked" else Q.HELD_POST)


# --- Drawing ----------------------------------------------------------------------------

func _x(newtons: float) -> float:
	return BAR.position.x + BAR.size.x * clampf(newtons / TOP_N, 0.0, 1.0)


func _draw_paper() -> void:
	sheet()
	dust(122)
	if _stage in ["teams", "told"]:
		_draw_teams()
		return
	var shown: float = pull if _pulling() else float(Q.pull_n()) if _stage == "guess" else 0.0
	if _pulling():
		_draw_bar()
	# Both lean back further the harder they pull.
	var lean: float = 0.12 + 0.5 * shown / TOP_N
	var rope_y: float = 103.0
	var post: bool = _stage == "post"
	line(Vector2(58, rope_y), Vector2(282, rope_y), CREAM.darkened(0.25), 5)
	for i: int in 22:
		_paper.draw_line(Vector2(62 + i * 10, rope_y - 2), Vector2(66 + i * 10, rope_y + 2), DARK, 1.2, true)
	person(Vector2(44, 138), 2, TEAL, 1.0, -lean)
	line(Vector2(44 - lean * 20, 116), Vector2(62, rope_y), TEAL.darkened(0.15), 7)
	dot(Vector2(64, rope_y), 6, SKIN[2])
	if post:
		box(Rect2(284, 66, 18, 72), WOOD, 8)
		dot(Vector2(293, 66), 11, GOLD)
		line(Vector2(284, rope_y), Vector2(302, rope_y - 3), CREAM.darkened(0.2), 5)
	else:
		person(Vector2(298, 138), 1, TERRACOTTA, -1.0, lean)
		line(Vector2(298 + lean * 20, 116), Vector2(280, rope_y), TERRACOTTA.darkened(0.15), 7)
		dot(Vector2(278, rope_y), 6, SKIN[1])
	_scale_at(Vector2(104, rope_y), shown)
	if _stage in ["post", "chosen"]:
		_scale_at(Vector2(171, rope_y), shown)
	else:
		_mitten(Vector2(171, rope_y))
	if not post:
		_scale_at(Vector2(238, rope_y), shown)
	if _stage == "guess":
		for x: float in [104.0, 238.0]:
			write(Vector2(x - 40, rope_y - 26), FieldDay.n(shown), INK, 20, 80)
		write(Vector2(131, rope_y - 30), "?", PaperTheme.RUST_INK, 30, 80)


func _draw_bar() -> void:
	box(BAR.grow(4), DARK, 12)
	box(BAR, CREAM, 9)
	var from: float = _x(green() - half())
	box(Rect2(from, BAR.position.y, _x(green() + half()) - from, BAR.size.y), FieldDayPaint.GREEN, 6)
	for i: int in range(0, 5):
		write(Vector2(_x(i * 100) - 24 + (8 if i == 0 else -10 if i == 4 else 0), 72), FieldDay.n(i * 100), INK, 15, 48)
	var at: float = _x(pull)
	_paper.draw_colored_polygon(PackedVector2Array([Vector2(at - 9, 18), Vector2(at + 9, 18), Vector2(at, 34)]), PaperTheme.RUST_INK)
	line(Vector2(at, 30), Vector2(at, 50), PaperTheme.RUST_INK, 3)
	write(Vector2(70, 19), Q.line("clock", {"s": SP811.number(steady, 1)}), INK, 17, 200)


func _scale_at(at: Vector2, shown: float) -> void:
	dot(at, 19, DARK)
	dot(at, 16, CREAM)
	_paper.draw_arc(at, 12.5, PI * 0.75, PI * 2.25, 20, TEAL, 2.5, true)
	var way := Vector2.from_angle(lerpf(PI * 0.75, PI * 2.25, shown / TOP_N))
	line(at, at + way * 11, PaperTheme.RUST_INK, 2.5)
	dot(at, 3, DARK)


func _mitten(at: Vector2) -> void:
	oval(at + Vector2(15, 1), Vector2(8, 11), BLUE.darkened(0.12), -0.5)
	box(Rect2(at - Vector2(17, 22), Vector2(33, 37)), BLUE, 15)
	box(Rect2(at + Vector2(-19, 12), Vector2(37, 12)), CREAM, 6)
	for i: int in 3:
		dot(at + Vector2(-9 + i * 9, -6), 2.5, CREAM)


## Everybody on the rope, and the ribbon in the middle. When it tears, they all sit down.
func _draw_teams() -> void:
	var each: int = int(row().value) if _stage == "teams" else Q.fits_each()
	var torn: bool = each >= Q.MOST
	var on: int = maxi(each, 1)
	var mid := _paper.size.x * 0.5
	var y: float = 103
	if each > 0:
		write(Vector2(mid - 100, 30), Q.line("newtons", {"n": FieldDay.n(Q.team_n(each))}), PaperTheme.RUST_INK if torn else INK, 22, 200)
	if not torn:
		line(Vector2(mid - 30 - on * 31, y), Vector2(mid + 30 + on * 31, y), CREAM.darkened(0.25), 5)
	for side: float in [-1.0, 1.0]:
		for i: int in on:
			var at := Vector2(mid + side * (46 + i * 32), 138 + (i % 2) * 5)
			var shirt: Color = [TEAL, GOLD, BLUE, TERRACOTTA][(i + (1 if side > 0 else 0)) % 4]
			person(at, i + (2 if side > 0 else 0), shirt, -side, side * (0.1 if torn else 0.3), torn, 0.95)
			if not torn:
				line(at + Vector2(side * 2, -24), Vector2(at.x - side * 9, y), shirt.darkened(0.15), 6)
			else:
				for puff: int in 3:
					dot(at + Vector2(side * (8 + puff * 5), -2 - puff * 3), 5 - puff, Color(CREAM, 0.8))
	# The ribbon, whole or in two halves.
	var gap: float = 26.0 if torn else 0.0
	for side: float in [-1.0, 1.0]:
		var at := Vector2(mid + side * (gap + 7), y + (26 if torn else 0))
		box(Rect2(at - Vector2(9, 6), Vector2(18, 12)), TERRACOTTA, 4, side * (0.6 if torn else 0.0))
	if not torn:
		oval(Vector2(mid - 9, y - 9), Vector2(8, 6), TERRACOTTA.lightened(0.15), 0.5)
		oval(Vector2(mid + 9, y - 9), Vector2(8, 6), TERRACOTTA.lightened(0.15), -0.5)
		dot(Vector2(mid, y - 5), 5, GOLD)
