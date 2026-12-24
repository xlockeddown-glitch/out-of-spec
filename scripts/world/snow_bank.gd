class_name SnowBank
extends Node3D

const CENTER := Vector2(28, -106)
const HALF := Vector2(4, 4)
const MOUTH := CENTER + Vector2(0, 1.2)
const FRONT := MOUTH + Vector2.DOWN * 1.6
## The kept ground. Tests move it away to see what the seeds put out without it.
static var _foot := Rect2(CENTER - HALF, HALF * 2)
static var _cells: Dictionary[Vector2i, bool] = {}


static func footprint() -> Rect2:
	return _foot


static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"SnowBank": footprint()}


static func covers(at: Vector2, radius: float) -> bool:
	return at.distance_to(at.clamp(_foot.position, _foot.end)) <= radius


static func cells() -> Dictionary[Vector2i, bool]:
	if _cells.is_empty():
		SurfaceScatter._mark_box(_cells, _foot.get_center(), _foot.size * 0.5 - Vector2.ONE * 0.001)
	return _cells


static func on_footprint(cell: Vector2i) -> bool:
	return cells().has(cell)


# Width, height and depth of each sweep. The lip curls back over the hollow.
const PROFILE: Array[Vector3] = [
	Vector3(1.12, -0.36, 1.08), Vector3(1, 0.15, 1), Vector3(0.95, 0.68, 0.94),
	Vector3(0.82, 1.42, 0.82), Vector3(0.77, 1.86, 0.85), Vector3(0.79, 2.02, 1),
	Vector3(0.66, 2.23, 0.78), Vector3(0.36, 2.38, 0.44), Vector3(0, 2.44, 0)]
const SIDES: int = 64
var _body := StaticBody3D.new()
var _drawn: MeshInstance3D
var _waiting := PhysicsShapeQueryParameters3D.new()
var _plan: PackedVector2Array
var _settle: int = UmbraCamp.SETTLE_FRAMES


static func _rim(level: int) -> PackedVector3Array:
	var row := PackedVector3Array()
	var p: Vector3 = PROFILE[level]
	for i: int in SIDES:
		var a: float = i * TAU / SIDES
		var x: float = cos(a) * p.x * (2.7 + 0.18 * sin(a * 3))
		var z: float = sin(a) * p.z * (2.18 + 0.16 * cos(a * 5)) - 0.5 + p.y * 0.18
		if z > 0 and level < 5:
			z -= (1.0 - smoothstep(0.55, 1.16, absf(x))) * minf(z, 1.27 - p.y * 0.33)
		var y: float = Terrain.height(CENTER + Vector2(x, z), GameState.dug) - ClaimPatch.ground(CENTER).y
		row.append(Vector3(x, y + p.y * (1 + 0.07 * x + 0.09 * z), z))
	return row


static func plan() -> PackedVector2Array:
	var out := PackedVector2Array()
	for point: Vector3 in _rim(0) + _rim(5):
		out.append(CENTER + Vector2(point.x, point.z))
	return Geometry2D.convex_hull(out)


static func build() -> SnowBank:
	var bank := SnowBank.new()
	bank.name = "SnowBank"
	bank.position = ClaimPatch.ground(CENTER)
	bank._body.collision_layer = 0
	bank.add_child(bank._body)
	var st: SurfaceTool = UmbraCamp._begin()
	var low: PackedVector3Array = _rim(0)
	for level: int in range(1, PROFILE.size()):
		var high: PackedVector3Array = _rim(level)
		for i: int in SIDES:
			var j: int = (i + 1) % SIDES
			var tint := Color("#d6eaf9")
			if i >= 11 and i < 21 and level <= 5:
				tint = Color("#305077") if level < 5 else Color("#82b0da")
			elif level == 6 and i % 7 < 5:
				tint = Color("#fffdf4")
			elif level <= 2:
				tint = Color("#accae7")
			UmbraCamp._tri(st, low[i], low[j], high[j], tint)
			if level < PROFILE.size() - 1:
				UmbraCamp._tri(st, low[i], high[j], high[i], tint)
		low = high
	bank._drawn = UmbraCamp._finish(bank, st, "Cornice")
	var paint: StandardMaterial3D = bank._drawn.material_override.duplicate()
	paint.cull_mode = BaseMaterial3D.CULL_BACK
	bank._drawn.material_override = OccluderFade.convert_material(paint)
	var solid := CollisionShape3D.new()
	solid.shape = bank._drawn.mesh.create_trimesh_shape()
	bank._body.add_child(solid)
	bank._waiting.shape = bank._drawn.mesh.create_convex_shape()
	bank._plan = plan()
	return bank


func _physics_process(_delta: float) -> void:
	_settle -= 1
	if _settle > 0:
		return
	for pose: Array in CoopWalkers.out.values():
		if CoopWalkers.is_pose(pose) and RiverSave._touches(_plan, Vector2(pose[0], pose[2]), 0.2, null):
			return
	_waiting.transform = global_transform
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(_waiting):
		if not hit.collider is StaticBody3D:
			return
	_body.collision_layer = 1
	set_physics_process(false)
