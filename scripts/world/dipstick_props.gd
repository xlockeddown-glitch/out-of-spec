class_name DipstickProps
extends RefCounted

const D := preload("res://scripts/quest/dipstick_quest.gd")
const Art := preload("res://scripts/world/maybe_yard_props.gd")
const HONEY := Color("#ff962c")

static func rule(kit: RoundKit, count: int) -> void:
	kit.can(0.032, 0.032, 2.05, Art.CREAM)
	kit.can(0.046, 0.046, 0.09, Art.TEAL, Vector3.UP * 1.97)
	for i: int in range(1, count + 1):
		kit.can(0.054, 0.054, 0.034, Art.INK, Vector3.UP * (D.height(i) / 100 - 0.017), Vector3.ZERO, 10)

static func figure(parent: Node3D, where: String) -> NpcFigure:
	var edda := NpcFigure.make("edda")
	edda.name = "Edda"
	parent.add_child(edda)
	var stick := edda.find_child("Dipstick", true, false) as MeshInstance3D
	if where == "seat":
		Art.drum(parent, Vector3.UP * 0.08, 0.26, 0.16, Art.WOOD)
		Art.drum(parent, Vector3.UP * 0.16, 0.29, 0.08, Art.TEAL)
		edda.act("sit", true)
	if where == "patch": return edda
	# Keep the posed hand still so the rule stands upright beside the seat.
	edda.set_process(false)
	if stick == null: return edda
	var arm: Node3D = stick.get_parent()
	arm.rotation = Vector3.ZERO
	if where == "seat":
		stick.mesh = RoundKit.made("new_rule", rule.bind(D.MARKS))
		var grip: Vector3 = edda._body.transform * edda._upper.transform * arm.transform * stick.position
		stick.position.y += 0.04 - grip.y
	else:
		stick.hide()
	return edda

static func visitor(parent: Node3D, where: String) -> void:
	var edda := figure(parent, where)
	for part: MeshInstance3D in edda.find_children("*", "MeshInstance3D", true, false):
		if part.mesh is ArrayMesh: part.mesh = _cellar_mesh(part.mesh)
	edda.position = Vector3(-1.37, 0, 0.22)
	edda.rotation.y = -PI / 6
	if where != "jar":
		edda.position = Vector3(-1.57, 0, 0.34)
		edda.rotation.y = ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG)
		return
	var hand := edda.find_child("Dipstick", true, false) as Node3D
	if hand == null: return
	var arm: Node3D = hand.get_parent()
	arm.rotation.x = 1.48
	var grip: Vector3 = edda.transform * edda._body.transform * edda._upper.transform * arm.transform * hand.position
	var jar := Art._group(parent, "Jar", grip + Vector3.UP * 0.11)
	jar.rotation_degrees = Vector3(0, 32, -112)
	Art.drum(jar, Vector3.ZERO, 0.13, 0.31, HONEY)
	Art.drum(jar, Vector3.UP * 0.15, 0.11, 0.06, Art.CREAM)
	Art.drum(jar, Vector3.DOWN * 0.1, 0.135, 0.047, Art.TEAL)
	var stream := RoundKit.new()
	stream.rod(jar.transform * Vector3.UP * 0.17, HOLE, 0.035, HONEY)
	var wax := MeshInstance3D.new()
	wax.mesh = stream.mesh()
	parent.add_child(wax)

const HOLE := Vector3(-0.83, 1.41, 0)

static func tank(kit: RoundKit) -> void:
	var side := Vector3(0, 0, -90)
	var radius: float = D.TANK_CM / 200.0 + 0.02
	kit.can(radius, radius, 1.8, Art.STEEL, Vector3(-0.9, 0.76, 0), side, 24, 0.09)
	for sign_x: int in [-1, 1]:
		var x: float = sign_x * 0.59
		kit.box(Vector3(0.24, 0.25, 1.26), Art.WOOD, Vector3(x, 0.125, 0))
		for z: float in [-0.45, 0.45]:
			kit.box(Vector3(0.24, 0.46, 0.23), Art.WOOD, Vector3(x, 0.26, z), Vector3(30 * signf(z), 0, 0))
		kit.can(radius + 0.02, radius + 0.02, 0.09, Art.TEAL, Vector3(x - 0.045, 0.76, 0), side, 24)
		kit.ring(0.46, 0.035, Art.BRASS, Vector3(sign_x * 0.9, 0.76, 0), side)
	kit.can(0.14, 0.14, 0.16, Art.BRASS, HOLE - Vector3.UP * 0.15)
	kit.can(0.099, 0.099, 0.02, Art.INK, HOLE)
	var desk := Vector3(1.34, 0, -0.24)
	kit.can(0.3, 0.23, 0.11, Art.TEAL, desk)
	kit.can(0.07, 0.07, 0.86, Art.WOOD, desk)
	kit.box(Vector3(0.82, 0.09, 0.59), Art.RED, desk + Vector3.UP * 0.9)
	for s: int in [-1, 1]:
		var page := desk + Vector3(s * 0.18, 0.97, 0)
		kit.box(Vector3(0.36, 0.08, 0.5), Art.CREAM, page, Vector3(0, 0, 7 * s))
		for i: int in 4:
			kit.box(Vector3(0.22, 0.012, 0.021), Art.INK, page + Vector3(0, 0.041, 0.09 * i - 0.14), Vector3(0, 0, 7 * s))
		var can := Vector3(1.41 + 0.26 * s, 0, 0.38)
		kit.can(0.23, 0.23, 0.6, HONEY, can)
		kit.can(0.24, 0.24, 0.1, Art.CREAM, can + Vector3.UP * 0.32)
		kit.ring(0.14, 0.026, Art.INK, can + Vector3.UP * 0.55, Vector3(90, 0, 0))

# Use the imported distance meshes in the wide cellar view. Keep the farm model intact.
static var _far: Dictionary[Mesh, ArrayMesh] = {}

static func _cellar_mesh(mesh: ArrayMesh) -> ArrayMesh:
	if not _far.has(mesh):
		var surfaces: Array = mesh.get("_surfaces")
		for surface: Dictionary in surfaces:
			var lods: Array = surface.get("lods", [])
			if lods.is_empty(): continue
			var stride: int = surface.index_data.size() / surface.index_count
			surface.index_data = lods[1]
			surface.index_count = surface.index_data.size() / stride
			surface.lods = lods.slice(2)
		var small := ArrayMesh.new()
		small.set("_surfaces", surfaces)
		_far[mesh] = small
	return _far[mesh]
