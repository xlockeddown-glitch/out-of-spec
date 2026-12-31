extends MultiMeshInstance3D
## A single batch of rounded stitches and posts. No collision or find visibility rules.

const RED := Color("#D83445")
const GOLD := Color("#FFB327")
const PEACH := Color("#FF8050")
const CREAM := Color("#FFF1C7")
const WOOD := Color("#AC5E36")
const BERRY := Color("#99284F")
const UP := Vector3.UP
const HEIGHT := 1.65
# Follow the open edges of the three spirals, leaving room for the existing ice and signs.
const TURNS := [
	[[10,12.2], [1,12.2], [1,1], [22,1], [22,7], [5,7], [5,4], [7,4], [10,5.25], [16.5,5.25]],
	[[10,12.2], [22,12.2], [22,1], [1,1], [1,7], [18,7], [18,4], [16,4], [13,5.25], [6.5,5.25]],
	[[10,12], [16,12], [18,11], [21,11], [21,6], [10,6], [9,5], [3,5], [3,1], [9,1], [11,2], [16.5,2]],
]
var _poses: Array[Transform3D] = []
var _colors := PackedColorArray()
var _shown: String = ""

func _ready() -> void:
	name = "FlagRope"
	GameState.side_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[FlagRopeQuest.ID]
	var look: String = row.stage if row.stage in ["", "asked"] else row.pick if row.pick != "" else "loose"
	if look == _shown:
		return
	_shown = look
	if look == "":
		multimesh = null
		return
	_build(row.pick)
	var wool := StandardMaterial3D.new()
	wool.vertex_color_use_as_albedo = true
	wool.roughness = 1
	wool.disable_fog = true
	var stitch := SphereMesh.new()
	stitch.radial_segments = 8
	stitch.rings = 4
	stitch.material = wool
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = stitch
	batch.instance_count = _poses.size()
	for i: int in _poses.size():
		batch.set_instance_transform(i, _poses[i])
		batch.set_instance_color(i, _colors[i])
	multimesh = batch
	_poses.clear()
	_colors.clear()

func _oval(p: Vector3, size: Vector3, color: Color, axis: Vector3 = UP) -> void:
	var basis := Basis(Quaternion(UP, axis.normalized())) * Basis.from_scale(size)
	_poses.append(Transform3D(basis, p))
	_colors.append(color)

func _post(at: Vector3, striped: bool) -> void:
	_oval(at + UP * 0.94, Vector3(0.43, 2.27, 0.43), WOOD)
	_oval(at + UP * 0.14, Vector3(0.73, 0.35, 0.71), PolarLook.SNOW_WHITE)
	_oval(at + UP * 1.93, Vector3(0.43, 0.3, 0.43), WOOD.lightened(0.18))
	_oval(at + UP * 2.04, Vector3(0.44, 0.22, 0.43), PolarLook.SNOW_WHITE)
	for i: int in (7 if striped else 2):
		_oval(at + UP * (1.78 - i * 0.17), Vector3(0.5, 0.27, 0.5), RED if i % 2 == 0 else CREAM)

func _build(pick: String) -> void:
	var start: Vector3 = PolarCrawl.hub_position() + Vector3(-2, 0, -1.9)
	var points: Array[Vector3] = [FlagRopeQuest.post()]
	for cell: Array in TURNS[ZoneDepth.hub_variant(PolarDepth.ZONE, GameState.world_seed)]:
		points.append(TunnelRock.at_in(PolarDepth.hub_grid(), Vector2i.ZERO) + Vector3(cell[0], 0, cell[1]) * TunnelRock.CELL_M)
	var left := FlagRopeQuest.span()
	var index := 0
	_post(start, false)
	for end: Vector3 in points:
		# A red binding marks the measured stretch. The rest of the flags lead on to the rack.
		var stops: Array[Vector3] = [end]
		if left > 0 and left < start.distance_to(end):
			stops.push_front(start.move_toward(end, left))
		for stop: Vector3 in stops:
			var count := ceili(start.distance_to(stop) / 5.5)
			for i: int in count:
				var a := start.lerp(stop, float(i) / count)
				var b := start.lerp(stop, float(i + 1) / count)
				if _shown != "asked":
					_span(a + UP * HEIGHT, b + UP * HEIGHT, index, left > 0, pick)
				left -= a.distance_to(b)
				if absf(left) < 0.001:
					left = 0
				_post(b, b.is_equal_approx(points[0]) or left == 0)
				index += 1
			start = stop

func _span(a: Vector3, b: Vector3, index: int, first: bool, pick: String) -> void:
	var along := a.direction_to(b)
	var side := along.cross(UP)
	var count := ceili(a.distance_to(b) / 0.12)
	var sag := 1.57 if index == 1 and pick == "" else 0.23
	for i: int in count:
		var t := (i + 0.5) / count
		var p := a.lerp(b, t) - UP * 4 * sag * t * (1 - t)
		var tangent := b - a - UP * 4 * sag * (1 - 2 * t)
		for hand: int in [-1, 1]:
			_oval(p + side * hand * 0.043, Vector3(0.15, tangent.length() / count + 0.15, 0.14),
				(RED if hand == 1 else PEACH) if first else (GOLD if hand == 1 else PEACH), tangent.normalized() + side * hand * 0.55)
	var middle := (a + b) * 0.5 - UP * sag
	if index == 1:
		_finish(middle, pick)
	elif a.distance_to(b) > 1.5:
		_flag(middle, along, [GOLD, RED, PEACH, BERRY][index % 4])

func _flag(at: Vector3, along: Vector3, color: Color) -> void:
	for row: int in 5:
		for x: int in range(row - 4, 5 - row, 2):
			var p := at + along * x * 0.093 - UP * (0.12 + row * 0.155)
			for hand: int in [-1, 1]:
				_oval(p + along * hand * 0.047, Vector3(0.138, 0.25, 0.12),
					CREAM if row == 1 else color, UP + along * hand * 0.48)
	_oval(at - UP * 0.88, Vector3.ONE * 0.2, CREAM)

func _finish(p: Vector3, pick: String) -> void:
	match pick:
		"knot":
			for i: int in 3:
				_oval(p + Vector3(i - 1, 0, 0) * 0.16, Vector3(0.35, 0.7, 0.6), RED if i != 1 else GOLD, UP + Vector3.RIGHT * 0.5)
		"pompom":
			for i: int in 36:
				var r := Vector3.RIGHT.rotated(Vector3.FORWARD, i * 2.4).rotated(UP, i * 0.73)
				_oval(p - UP * 0.41 + r * 0.19, Vector3(0.26, 0.56, 0.27), [GOLD, PEACH, RED][i % 3], r)
		"pocket":
			for i: int in [-1, 1]:
				_oval(p + Vector3(i * 0.2, 0.1, 0), Vector3(0.32, 0.52, 0.25), GOLD)
				_oval(p + Vector3(i * 0.36, 0.04, 0), Vector3(0.16, 0.25, 0.17), GOLD)
			_oval(p - UP * 0.41, Vector3(1.05, 0.89, 0.45), BERRY)
			_oval(p - UP * 0.17, Vector3(1.1, 0.28, 0.52), CREAM)
			for x: int in range(-3, 4):
				var stitch := p + Vector3(0.114 * x, -0.42, 0.21 - 0.007 * x * x)
				_oval(stitch, Vector3(0.12, 0.22, 0.1), PEACH if x % 2 else CREAM, UP + Vector3.RIGHT * 0.4)
