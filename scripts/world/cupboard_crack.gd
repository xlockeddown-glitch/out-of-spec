class_name CupboardCrack
extends Node3D

const CENTER := Vector2(-100, -9)
const HALF := Vector2(6, 5)
const MOUTH := CENTER + Vector2(4.45, 0)
const ROPE := CENTER + Vector2(-4.45, 0)
const FRONT := MOUTH + Vector2.RIGHT * 1.35
const BACK := ROPE + Vector2.LEFT * 1.35
static var _foot := Rect2(CENTER - HALF, HALF * 2)
static var _cells: Dictionary[Vector2i, bool] = {}

static func footprint() -> Rect2:
	return _foot

static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"CupboardCrack": footprint()}

static func covers(at: Vector2, radius: float) -> bool:
	return at.distance_to(at.clamp(_foot.position, _foot.end)) <= radius

static func cells() -> Dictionary[Vector2i, bool]:
	if _cells.is_empty():
		SurfaceScatter._mark_box(_cells, _foot.get_center(), _foot.size * 0.5 - Vector2.ONE * 0.001)
	return _cells

static func on_footprint(cell: Vector2i) -> bool:
	return cells().has(cell)

const ROCK: Array[Color] = [Color("#905d53"), Color("#b47960"), Color("#d99c74"), Color("#c28469"), Color("#ebb484")]
const INK := Color("#372738")
const CORD := Color("#f1c477")
var _body := StaticBody3D.new()
var _drawn: MeshInstance3D
var _settle: int = UmbraCamp.SETTLE_FRAMES
var width: float = 0.0

static func build() -> CupboardCrack:
	var rock := CupboardCrack.new()
	rock.name = "CupboardCrack"
	rock.position = ClaimPatch.ground(CENTER)
	rock._body.name = "Solid"
	rock._body.collision_layer = 0
	rock.add_child(rock._body)
	rock.refresh()
	return rock

func _ready() -> void:
	GameState.groundfall_changed.connect(refresh)
	GameState.side_changed.connect(refresh)
	refresh()

func refresh() -> void:
	var gap: float = 1.35 if AiringCupboard.is_open(GameState) else (0.17 if VoteCase.stage_of(GameState) == "settled" else 0.035)
	if width == gap:
		return
	width = gap
	if _drawn:
		_drawn.free()
	for child: Node in _body.get_children():
		child.free()
	var st: SurfaceTool = UmbraCamp._begin()
	# Uneven beds pinch the fissure shut under the cap.
	for i: int in 5:
		var y: float = -0.08 + i * 0.8
		var depth: float = 6.9 - 0.45 * i
		var tilt: float = -0.048 + 0.009 * i
		_slab(st, Vector3(-0.5, y, 0), Vector3(5.3 - i * 0.21, 0.99, depth), ROCK[i], tilt)
		if i == 4:
			_slab(st, Vector3(2.13, y - 0.14, 0.18), Vector3(2.5, 0.77, 3.96), ROCK[i], tilt)
			continue
		var edge: float = depth * 0.345
		var seam: float = [0.0, 0.06, -0.08, 0.04][i]
		for side: int in [-1, 1]:
			var span: float = edge - gap * 0.5
			_slab(st, Vector3(3.17 - i * 0.19, y, seam + side * (edge - span * 0.5)), Vector3(2.48, 0.98, span), ROCK[i].lightened(0.05 * side), tilt)
		_slab(st, Vector3(3.45 - i * 0.19, y, seam), Vector3(1.76, 0.97, gap + 0.07), INK, tilt)
		_slab(st, Vector3(-3.56 + i * 0.14, y, 0), Vector3(1.76, 0.99, depth * 0.63), ROCK[i], tilt)
	# A dark lip and a knotted rope over the west ledge.
	UmbraCamp._tube(st, Vector3(-3.3, 2.78, 0), Vector3(-3.3, 2.82, 0), Vector2(0.51, 0.43), INK, 14)
	var cord: Array[Vector3] = [Vector3(-3.3, 2.79, 0), Vector3(-3.6, 2.94, 0), Vector3(-4.24, 2.86, 0), Vector3(-4.56, 1.97, 0.1), Vector3(-4.62, 0.5, 0.04)]
	for i: int in cord.size() - 1:
		UmbraCamp._tube(st, cord[i], cord[i + 1], Vector2.ONE * 0.054, CORD)
	UmbraCamp._tube(st, cord[-1], cord[-1] + Vector3.UP * 0.16, Vector2.ONE * 0.11, CORD)
	for i: int in 25:
		var offset: Vector2 = Vector2.from_angle(i * 2.4) * Vector2(4.95, 3.93)
		if absf(offset.y) > 1.0:
			var base: Vector3 = ClaimPatch.ground(CENTER + offset) - position
			_slab(st, base, Vector3(0.53, 0.23, 0.48) * (0.5 + 0.24 * (i % 4)), ROCK[i % 4], sin(i) * 0.3, false)
	_drawn = UmbraCamp._finish(self, st, "Strata")
	var paint: StandardMaterial3D = _drawn.material_override.duplicate()
	paint.cull_mode = BaseMaterial3D.CULL_BACK
	_drawn.material_override = OccluderFade.convert_material(paint)

func _slab(st: SurfaceTool, at: Vector3, size: Vector3, color: Color, tilt: float, solid: bool = true) -> void:
	var pose := Transform3D(Basis(Vector3.RIGHT, tilt), at)
	st.set_color(color)
	for vertex: Vector3 in CuteLook.box_mesh(size, 0.13).get_faces():
		st.add_vertex(pose * vertex)
	if solid:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.transform = pose
		_body.add_child(shape)

func _physics_process(_delta: float) -> void:
	_settle -= 1
	if _settle > 0:
		return
	# The farm walker is on layer zero, invisible to a shape query.
	for pose: Array in CoopWalkers.out.values():
		var at: Vector3 = CoopWalkers.spot(pose) - global_position
		if absf(at.x) < 4.75 and absf(at.z) < 3.8:
			return
	var ask := PhysicsShapeQueryParameters3D.new()
	for shape: CollisionShape3D in _body.get_children():
		ask.shape = shape.shape
		ask.transform = shape.global_transform
		for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(ask):
			if not hit.collider is StaticBody3D:
				return
	_body.collision_layer = 1
	set_physics_process(false)
