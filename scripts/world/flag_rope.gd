extends MultiMeshInstance3D
## A single batch of rounded stitches and posts. No collision or find visibility rules.

const RED := Color("#D83445")
const GOLD := Color("#FFB327")
const PEACH := Color("#FF8050")
const CREAM := Color("#FFF1C7")
const WOOD := Color("#AC5E36")
const HOOD := Color("#2A1F2E")
const BERRY := Color("#99284F")
const FLAGS: Array[Color] = [GOLD, RED, PEACH, BERRY]
const UP := Vector3.UP
const HEIGHT := 1.65
const POST_GAP := 6.0
const SAG := 0.23
# Rope tops where it crosses the way in like a gate, and where it passes over a block of ice.
const GATE := 4.7
const OVER := 3.1
# Corners in hub cells, then a third number where the posts are taller. The rope keeps to one side
# of the way, so only the spiral that turns west has to cross it.
const TURNS := [
	[[12.28,13.6,GATE], [9.72,13.6,GATE], [9.72,12.28], [0.72,12.28], [0.72,0.72], [22.28,0.72], [22.28,8.28],
		[14.7,8.28], [13,8.28,OVER], [11,8.28,OVER], [9.3,8.28], [4.72,8.28], [4.72,3.72],
		[11.3,3.72], [13,3.72,OVER], [15,3.72,OVER], [16.5,4.75]],
	[[12.28,12.28], [22.28,12.28], [22.28,0.72], [0.72,0.72], [0.72,8.28],
		[8.3,8.28], [10,8.28,OVER], [12,8.28,OVER], [13.7,8.28], [18.28,8.28], [18.28,3.72],
		[11.7,3.72], [10,3.72,OVER], [8,3.72,OVER], [6.5,4.75]],
	[[12.28,12.28], [22.28,12.28], [22.28,4.72], [4.28,4.72], [4.28,2.28], [16.5,2.28]],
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

## `top` is where the rope is tied on.
func _post(top: Vector3, striped: bool) -> void:
	var at := Vector3(top.x, 0, top.z)
	var high := top.y - HEIGHT
	_oval(at + UP * (0.94 + high * 0.5), Vector3(0.43, 2.27 + high * 1.15, 0.43), WOOD)
	_oval(at + UP * 0.14, Vector3(0.73, 0.35, 0.71), PolarLook.SNOW_WHITE)
	at.y = high
	_oval(at + UP * 1.93, Vector3(0.43, 0.3, 0.43), WOOD.lightened(0.18))
	_oval(at + UP * 2.04, Vector3(0.44, 0.22, 0.43), PolarLook.SNOW_WHITE)
	for i: int in (7 if striped else 2):
		_oval(at + UP * (1.78 - i * 0.17), Vector3(0.5, 0.27, 0.5), RED if i % 2 == 0 else CREAM)

## The tops of the corner posts from the hatch to the rack.
static func _corners() -> Array[Vector3]:
	var hut := PolarCrawl.hub_position()
	# Pass behind the camp, so the tent and its door stay clear.
	var points: Array[Vector3] = [hut + Vector3(-2, HEIGHT, -1.9), hut + Vector3(0.6, HEIGHT, -4.3),
		hut + Vector3(0.4, HEIGHT, -9.5), FlagRopeQuest.post() + UP * HEIGHT]
	for cell: Array in TURNS[ZoneDepth.hub_variant(PolarDepth.ZONE, GameState.world_seed)]:
		points.append(TunnelRock.at_in(PolarDepth.hub_grid(), Vector2i.ZERO)
			+ Vector3(cell[0] * TunnelRock.CELL_M, cell[2] if cell.size() > 2 else HEIGHT, cell[1] * TunnelRock.CELL_M))
	return points

## What a player sees with the hood pulled low: a few steps around them, and the dark inside of the hood.
static func hood() -> CanvasLayer:
	var fade := Gradient.new()
	fade.set_color(0, Color(HOOD, 0))
	fade.set_color(1, HOOD)
	fade.set_offset(0, 0.1)
	fade.set_offset(1, 0.17)
	var round_hole := GradientTexture2D.new()
	round_hole.gradient = fade
	round_hole.width = 512
	round_hole.height = 512
	round_hole.fill = GradientTexture2D.FILL_RADIAL
	round_hole.fill_from = Vector2(0.5, 0.5)
	round_hole.fill_to = Vector2(1, 0.5)
	var rim := TextureRect.new()
	rim.texture = round_hole
	rim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new()
	layer.add_child(rim)
	return layer

## Keeps the opening around `who`, wherever the camera has them on the screen.
static func aim_hood(layer: CanvasLayer, who: Vector3) -> void:
	var view := layer.get_viewport()
	var rim: TextureRect = layer.get_child(0)
	rim.size = Vector2.ONE * view.get_visible_rect().size.x * 2.2  # Covers every edge, also while the camera catches up.
	rim.position = view.get_camera_3d().unproject_position(who + UP * 0.6) - rim.size / 2

## The second striped post, where the red stretch ends.
static func red_end() -> Vector3:
	var points := _corners()
	var left := FlagRopeQuest.span()
	for i: int in points.size() - 1:
		var long := points[i].distance_to(points[i + 1])
		if left <= long:
			var at := points[i].move_toward(points[i + 1], left)
			return Vector3(at.x, 0, at.z)
		left -= long
	return FlagRopeQuest.post()

static func _is_gate(a: Vector3, b: Vector3) -> bool:
	return minf(a.y, b.y) > OVER + 1

func _build(pick: String) -> void:
	var points := _corners()
	var start: Vector3 = points.pop_front()
	var slack: Vector3 = FlagRopeQuest.post() + UP * HEIGHT
	var left := FlagRopeQuest.span()
	var index := 0
	_post(start, false)
	for end: Vector3 in points:
		# A red binding marks the measured stretch. The rest of the flags lead on to the rack.
		var stops: Array[Vector3] = [end]
		if left > 0 and left < start.distance_to(end):
			stops.push_front(start.move_toward(end, left))
		for stop: Vector3 in stops:
			# Nothing stands under the gate.
			var count := 1 if _is_gate(start, stop) else ceili(start.distance_to(stop) / POST_GAP)
			for i: int in count:
				var a := start.lerp(stop, float(i) / count)
				var b := start.lerp(stop, float(i + 1) / count)
				if _shown != "asked":
					_span(a, b, index, left > 0, stop == slack, pick)
				left -= a.distance_to(b)
				if absf(left) < 0.001:
					left = 0
				_post(b, b.is_equal_approx(slack) or left == 0)
				index += 1
			start = stop

func _span(a: Vector3, b: Vector3, index: int, first: bool, slack: bool, pick: String) -> void:
	var along := a.direction_to(b)
	var side := along.cross(UP).normalized()
	var count := ceili(a.distance_to(b) / 0.12)
	var gate := _is_gate(a, b)
	var sag := 0.06 if gate else SAG
	if slack and pick == "":
		# How far this span droops when it has the extra rope that the ruler shows.
		sag = sqrt(SAG * SAG + 3 * a.distance_to(b) * FlagRopeQuest.shortage() / 1000 / 8)
	for i: int in count:
		var t := (i + 0.5) / count
		var p := a.lerp(b, t) - UP * 4 * sag * t * (1 - t)
		var tangent := b - a - UP * 4 * sag * (1 - 2 * t)
		for hand: int in [-1, 1]:
			_oval(p + side * hand * 0.043, Vector3(0.15, tangent.length() / count + 0.15, 0.14),
				(RED if hand == 1 else PEACH) if first else (GOLD if hand == 1 else PEACH), tangent.normalized() + side * hand * 0.55)
	if slack:
		_finish((a + b) * 0.5 - UP * sag, pick)
	elif gate:
		for i: int in 5:
			_flag(a.lerp(b, (i + 1) / 6.0) - UP * sag, along, FLAGS[i % 4])
	elif maxf(a.y, b.y) < HEIGHT + 0.1 and a.distance_to(b) > 1.5:
		_flag((a + b) * 0.5 - UP * sag, along, FLAGS[index % 4])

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
