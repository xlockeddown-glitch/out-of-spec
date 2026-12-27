class_name ShapeBar
extends RefCounted

# [PLACEHOLDER] Speed, brush times and scoring.
const ART := [
	"...#####......##...##.....#..##.#......#####....",
	"....#.#.......#.#.#.#......#####........###.....",
	".....##.......########......####.......##..##...",
	"..###........##.##...##......##.##........###...",
	".......###......#####......#####......##........",
	"....##.##.....##.....##...##.....##.....##.##...",
	".....##......##.#..#.##..#..####..#...##....##..",
	".....#.##......#.###......####.#.....##.#.......",
	"..######.....##.....##....#..##..#.....####.....",
	"....#####......#....##....##..##.#.....#####....",
	"....####.......#.#.#.#.....#..#..#......#####...",
	"...######......#....#......######.......####....",
]
const RARE_CELLS := 4
var brush := Vector2(5, 1)
var direction := Vector2i.RIGHT
var picture: Array[int] = []
var clean: Array[int] = []
var scuffs: Array[int] = []
var drift: Array[int] = []
var cracks: Dictionary[int, float] = {}
var band: int
var pace: float
var elapsed := 0.0
var puffs := 3
var lift := 0.0
var level := false
var finished := false
var _last := -1
var _press := 0.0
var _contact := 0.0

func _init(item: String, layer: int, mode: int) -> void:
	band = layer
	pace = MinigameSettings.speed_factor(mode)
	var art: String = ART[OldShapes.NOTES.keys().find(item)]
	for i: int in 48:
		if art[i] == "#":
			picture.append(i)
	if band in [1, 2]:
		drift = [picture[3], picture[4]]
	if band == 2:
		cracks = {picture[6]: -1.0, picture[10]: -1.0}
	if band == 3:
		puffs = 2
		picture = picture.slice(0, 6)
		brush = Vector2(picture[0] % 12, picture[0] / 12)

func stage() -> int:
	return 0 if band != 3 or elapsed < 3.5 else (1 if elapsed < 5 else 2)

func result() -> int:
	if band == 3:
		# Taps and a good lift alone never win it: most of the shape must be bare.
		return clampi(clean.size() * 50 + (2 - puffs) * 150 + int(level) * 400 - scuffs.size() * 60, 0, 1000 if clean.size() >= RARE_CELLS else 699)
	return maxi(0, roundi(1000.0 * clean.size() / picture.size()) - scuffs.size() * 60)

## A press and release that both came between two frames.
func tap(target: Vector2) -> void:
	for down: bool in [false, true, false]:
		step(0.001 if down else 0.0, target, down)

func step(delta: float, target: Vector2, down: bool) -> void:
	if finished:
		return
	elapsed += delta * pace
	var motion := target - brush
	if motion.length() > 0.05:
		direction = Vector2i(int(signf(motion.x)), 0) if absf(motion.x) > absf(motion.y) else Vector2i(0, int(signf(motion.y)))
	brush = brush.move_toward(target, delta * 7).clamp(Vector2.ZERO, Vector2(11, 3))
	var p := Vector2i(brush.round())
	var cell := p.y * 12 + p.x
	if stage() == 2:
		if down and not level:
			lift = pingpong((_press + delta) * pace * 0.85, 1.0)
		elif not down and _press > 0:
			level = absf(lift - 0.5) <= 0.13
	elif not down and _press > 0 and _press < 0.16 and puffs > 0 and band > 0:
		if stage() == 1 and (p.x <= 1 or p.x >= 10):
			puffs -= 1
		elif band != 3:
			puffs -= 1
			for i: int in 3:
				_clear(p + direction * i)
	elif down and stage() == 0:
		_contact = (_contact if cell == _last else 0.0) + delta
		if cell in clean and _contact * pace > 0.35 and cell not in scuffs:
			scuffs.append(cell)
		elif _contact >= 0.095 and cell not in clean and (cell not in drift or _press >= 0.16):
			if cell in drift:
				drift.erase(cell)
				var next := (p + direction).clamp(Vector2i.ZERO, Vector2i(11, 3))
				drift.append(next.y * 12 + next.x)
			else:
				_clear(p)
			# A second pass starts only after lifting or moving away.
			_contact = -INF if cell in cracks and cell not in clean else 0.0
	_last = cell if down else -1
	_press = _press + delta if down else 0.0
	finished = elapsed >= 7 if band == 3 else elapsed >= 12 or (elapsed >= 6 and clean.size() == picture.size())

func _clear(p: Vector2i) -> void:
	if not Rect2i(0, 0, 12, 4).has_point(p):
		return
	var i := p.y * 12 + p.x
	drift.erase(i)
	if i in cracks and cracks[i] < 0:
		cracks[i] = elapsed + 0.65
	elif i in picture and i not in clean and cracks.get(i, 0) <= elapsed:
		clean.append(i)
