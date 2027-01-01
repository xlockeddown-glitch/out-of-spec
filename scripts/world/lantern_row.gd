class_name LanternRow
extends Node3D
## The fifteen paper lanterns behind the trapeze (slice 1034). They hang in one row that runs away from
## the front of the ring, so from there they are one line, and every wave shows. FifteenSwingsQuest says
## which of them hang, and on how much rope. This draws them and keeps the time since they were let go.

## Where the first lantern's rope is tied to the beam. The others are behind it.
const HOOK := Vector3(0, 9.3, -2.9)
const APART_M: float = 0.2
const LANTERN_R: float = 0.21
## How long they are held to one side before they are let go, and how long they take to hang still again.
const HELD_S: float = 1.6
const STILL_S: float = 2.0
## Every second lantern is red, so that the two lines after half the time are easy to see.
const PAPER: Array[Color] = [Color("#f0b43a"), CatchStage.RED, Color("#35a7a4"), CatchStage.RED]

## Seconds since they were let go. Before that it is below zero, and nobody swings when it is INF.
var time_s: float = INF
var begins_s: float = 0.0
## When this run is over. With a photo the lanterns stand still at that moment for a while.
var ends_s: float = 0.0
var photo: bool = false
var _hung: Dictionary[int, float] = {}
var _lanterns: Dictionary[int, Node3D] = {}
## How far over each of them was when the run ended, and how long ago that was.
var _rest_s: float = INF
var _last: Dictionary[int, float] = {}


func _init() -> void:
	name = "Lanterns"
	visible = false
	RoundKit.node(self, "Beam", "lantern_beam", _draw_beam, HOOK)
	for lantern: int in range(1, FifteenSwingsQuest.LANTERNS + 1):
		var hook := Node3D.new()
		hook.name = "Lantern%d" % lantern
		hook.position = hook_of(lantern)
		add_child(hook)
		RoundKit.node(hook, "Rope", "lantern_rope", _draw_rope)
		var shade: int = FifteenSwingsQuest.swings(lantern) % 4
		RoundKit.node(hook, "Paper", "lantern_paper_%d" % (1 if shade == 3 else shade), _draw_paper.bind(PAPER[shade]))
		_lanterns[lantern] = hook


static func hook_of(lantern: int) -> Vector3:
	return HOOK + Vector3(0, 0, -(lantern - 1) * APART_M)


## Hangs exactly these lanterns, each with its length of rope.
func hang(on: Dictionary[int, float]) -> void:
	_hung = on
	visible = not on.is_empty()
	for lantern: int in _lanterns:
		_lanterns[lantern].visible = on.has(lantern)
		if on.has(lantern):
			var rope := _lanterns[lantern].get_node(^"Rope") as Node3D
			rope.scale = Vector3(1, on[lantern] - LANTERN_R, 1)
			(_lanterns[lantern].get_node(^"Paper") as Node3D).position = Vector3.DOWN * on[lantern]
	if on.is_empty():
		still()


func go(from_s: float, to_s: float, with_photo: bool) -> void:
	time_s = from_s - HELD_S
	begins_s = from_s
	ends_s = to_s
	photo = with_photo
	_rest_s = INF


func still() -> void:
	time_s = INF
	_rest_s = INF


func running() -> bool:
	return time_s < INF


## Whether Flip's photo is being looked at now.
func in_photo() -> bool:
	return photo and running() and time_s >= ends_s


## How far over a lantern is, in radians.
func angle(lantern: int) -> float:
	var wide: float = deg_to_rad(TenSwingsQuest.tune().gentle_deg)
	if running():
		var from_s: float = ends_s if in_photo() else time_s
		# Before they are let go, somebody holds them all where the run begins.
		if from_s < begins_s:
			return wide * smoothstep(begins_s - HELD_S, begins_s - HELD_S * 0.4, from_s) * _part(lantern, begins_s)
		return wide * _part(lantern, from_s)
	if _rest_s < STILL_S:
		return _last.get(lantern, 0.0) * cos(TAU * _rest_s / _period(lantern)) * (1.0 - smoothstep(0.0, STILL_S, _rest_s))
	return 0.0


func _part(lantern: int, at_s: float) -> float:
	return cos(TAU * at_s / _period(lantern))


func _period(lantern: int) -> float:
	return StandUpQuest.period_s(_hung[lantern])


func tick(delta: float) -> void:
	if running():
		time_s += delta
		if time_s >= ends_s + (FifteenSwingsQuest.tune().photo_s if photo else 0.0):
			for lantern: int in _hung:
				_last[lantern] = angle(lantern)
			still()
			_rest_s = 0.0
	elif _rest_s < STILL_S:
		_rest_s += delta
	for lantern: int in _hung:
		_lanterns[lantern].rotation.z = angle(lantern)


## Where the middle of a lantern is now.
func middle(lantern: int) -> Vector3:
	return hook_of(lantern) + Basis(Vector3.BACK, angle(lantern)) * Vector3.DOWN * _hung[lantern]


# --- Drawing ---------------------------------------------------------------------

static func _draw_beam(kit: RoundKit) -> void:
	var long: float = (FifteenSwingsQuest.LANTERNS - 1) * APART_M
	var at := Vector3(0, 0.12, 0)
	kit.rod(at + Vector3(0, 0, 0.3), at + Vector3(0, 0, -long - 0.3), 0.1, CatchStage.WOOD, 12)
	for end: float in [0.3, -long - 0.3]:
		kit.ball(Vector3.ONE * 0.27, CatchStage.GOLD, at + Vector3(0, 0, end))
		kit.ring(0.11, 0.03, CatchStage.RED, at + Vector3(0, 0, end * 0.9), Vector3(90, 0, 0), 14)
		kit.rod(at + Vector3(0, 0.08, end * 0.8), at + Vector3(0, 3.1, end * 0.45 - 0.5), 0.018, CatchStage.STEEL, 6)
	for lantern: int in FifteenSwingsQuest.LANTERNS:
		kit.ring(0.035, 0.012, CatchStage.GOLD, Vector3(0, 0.01, -lantern * APART_M), Vector3(0, 0, 90), 10)


static func _draw_rope(kit: RoundKit) -> void:
	kit.rod(Vector3.ZERO, Vector3.DOWN, 0.014, CatchStage.CORD, 6)


## A round paper lantern with a wooden ring at each end, light through its ribs, and a tassel.
static func _draw_paper(kit: RoundKit, tint: Color) -> void:
	var side: Array[Vector2] = []
	var tints: Array[Color] = []
	var ribs: int = 7
	for i: int in ribs * 2 + 1:
		var up: float = lerpf(-0.8, 0.8, i / float(ribs * 2))
		var wide: float = sqrt(1.0 - up * up) * (1.0 if i % 2 == 0 else 0.93)
		side.append(Vector2(wide * LANTERN_R * 1.06, up * LANTERN_R))
		# Brightest in the middle, where the lamp is.
		tints.append(tint.lerp(Color("#fff0c4"), 0.22 * (1.0 - absf(up)) + (0.0 if i % 2 == 0 else 0.08)))
	kit.lathe(side, tints, Vector3.ZERO, Vector3.ZERO, 18, RoundKit.GLOW)
	for end: float in [-1.0, 1.0]:
		kit.can(0.125, 0.125, 0.045, CatchStage.WOOD, Vector3(0, end * LANTERN_R * 0.84 - 0.022, 0), Vector3.ZERO, 14)
	kit.ring(0.05, 0.012, CatchStage.GOLD, Vector3(0, LANTERN_R * 0.84 + 0.05, 0), Vector3(90, 0, 0), 12)
	kit.ball(Vector3.ONE * 0.05, CatchStage.GOLD, Vector3(0, -LANTERN_R * 0.84 - 0.05, 0))
	kit.can(0.018, 0.034, 0.13, tint.darkened(0.15), Vector3(0, -LANTERN_R * 0.84 - 0.2, 0), Vector3.ZERO, 10)
