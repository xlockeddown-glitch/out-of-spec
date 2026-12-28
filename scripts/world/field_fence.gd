extends Node3D
## A drawing only. The path network and the yard's collision stay as they were.

const HALF_M: float = 9.0
const OPEN_M: float = 5.0
const PASS_M: float = 1.5
const POST_RADIUS_M: float = 0.165
const GATE_RADIUS_M: float = 0.2
const BAY_M: float = 2.0
const LEADS: Array[String] = ["gate_west", "gate_south", "works_gate", "gate_north"]


class Piece:
	var a: Vector2
	var b: Vector2
	var pose: Transform3D
	var batch: MultiMesh
	var index: int
	var down: float = 0.0
	var occupied: bool = false

	func near(at: Vector2, reach: float) -> bool:
		var closest: Vector2 = a if a == b else Geometry2D.get_closest_point_to_segment(at, a, b)
		return at.distance_squared_to(closest) <= reach * reach

	func show_at(depth: float) -> void:
		down = depth
		batch.set_instance_transform(index, pose.translated(Vector3.DOWN * smoothstep(0.0, 1.0, depth) * 1.9))


var walkers: FarmWalkers
var people: NpcView
## Player -> PetFollower. The farm's own list, so a pet that comes or goes is seen here too.
var pets: Dictionary = {}
var animals: WildAnimals
var pieces: Array[Piece] = []
var _bays := MultiMesh.new()
var _posts := MultiMesh.new()
var _leaves := MultiMesh.new()
## The same leaf hinged on its other end. A batch can't mirror one, so it has its own mesh.
var _leaves_left := MultiMesh.new()
var _moving: bool = false


func _ready() -> void:
	name = "FieldFence"
	var strips := PackedVector4Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_piece(_posts, corner * HALF_M, corner * HALF_M, Basis.from_scale(Vector3.ONE * 1.12), corner * HALF_M)
	for i: int in FieldSoil.GATES.size():
		var gate: Vector2 = FieldSoil.GATES[i]
		var road: Vector2 = DrawnPaths.target("farm", LEADS[i]).at
		strips.append(Vector4(road.x, road.y, gate.x, gate.y))
		_side(gate)
	strips.append(Vector4(4.5, 12.0, 5.0, 9.0))
	var ground := walkers.rover.ground.material as ShaderMaterial
	ground.set_shader_parameter("gate_strips", strips)
	# Low sun draws thin rails out into long dark streaks over the soil. The posts' shade keeps the fence on the ground.
	_batch(_bays, RiverLook.mesh_of("cute_field_bay"), false)
	_batch(_posts, RiverLook.mesh_of("cute_field_post"), true)
	var leaf: Mesh = RiverLook.mesh_of("cute_field_gate")
	_batch(_leaves, leaf, false)
	_batch(_leaves_left, _mirrored(leaf), false)
	GameState.crops_changed.connect(_crops)
	GameState.farm_loaded.connect(_reload)
	_reload()


func _batch(batch: MultiMesh, mesh: Mesh, shade: bool) -> void:
	var view := MultiMeshInstance3D.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	var index: int = 0
	for piece: Piece in pieces:
		if piece.batch == batch:
			piece.index = index
			index += 1
	batch.instance_count = index
	view.multimesh = batch
	if not shade:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)


## `mesh` with its front and back swapped.
static func _mirrored(mesh: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for surface: int in mesh.get_surface_count():
		var from: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
		var faces: PackedInt32Array = from[Mesh.ARRAY_INDEX]
		for i: int in points.size():
			points[i].z = -points[i].z
			normals[i].z = -normals[i].z
		faces.reverse()
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = faces
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(surface, mesh.surface_get_material(surface))
	return out


func _piece(batch: MultiMesh, a: Vector2, b: Vector2, frame: Basis, at: Vector2) -> void:
	var piece := Piece.new()
	piece.a = a
	piece.b = b
	piece.pose = Transform3D(frame, Vector3(at.x, 0.0, at.y))
	piece.batch = batch
	pieces.append(piece)


func _side(gate: Vector2) -> void:
	var along := Vector2.RIGHT if absf(gate.y) == HALF_M else Vector2.DOWN
	var frame := Basis(Vector3.UP, -along.angle())
	var middle: Vector2 = gate - along * gate.dot(along)
	var outward: Vector2 = middle / HALF_M
	for sign_i: int in [-1, 1]:
		var way: Vector2 = along * sign_i
		var hinge: Vector2 = gate + way * (OPEN_M * 0.5 + GATE_RADIUS_M)
		var end: Vector2 = middle + way * HALF_M
		var thick: float = GATE_RADIUS_M / POST_RADIUS_M
		_piece(_posts, hinge, hinge, frame.scaled(Vector3(thick, 1.28, thick)), hinge)
		if gate.dot(way) < 0.0:
			var leaf: Basis = frame * Basis(Vector3.UP, PI if sign_i > 0 else 0.0)
			# The leaf lies outside the rails, folded onto the longer run.
			var batch: MultiMesh = _leaves if way.orthogonal().dot(outward) > 0.0 else _leaves_left
			_piece(batch, hinge, hinge + way * 2.31, leaf, hinge + way * 1.13 + outward * 0.24)
		var count: int = maxi(1, roundi(hinge.distance_to(end) / BAY_M))
		var step: Vector2 = (end - hinge) / count
		for i: int in count:
			var a: Vector2 = hinge + step * i
			var b: Vector2 = a + step
			var height: float = 1.0 - 0.025 * (i % 3)
			var rails: Basis = frame * Basis.from_scale(Vector3(step.length() / BAY_M, height, 1.0))
			_piece(_bays, a, b, rails, (a + b) * 0.5)
			if i > 0:
				_piece(_posts, a, a, frame.scaled(Vector3(1.0, height, 1.0)), a)


func _reload() -> void:
	_moving = true
	_crops()
	for piece: Piece in pieces:
		piece.show_at(1.0 if piece.occupied else 0.0)


func _crops() -> void:
	_moving = true
	for piece: Piece in pieces:
		piece.occupied = false
	for cell: Vector3i in GameState.plantings:
		if GameState.field_problem(cell) == "":
			continue
		var at := Vector2(cell.x * 2 + 1, cell.z * 2 + 1)
		for piece: Piece in pieces:
			if piece.near(at, 1.0):
				piece.occupied = true
				piece.show_at(1.0)


func _process(delta: float) -> void:
	var passing := PackedVector2Array()
	_watch(passing, walkers.rover)
	for rover: RoverController in walkers.other_rovers.call():
		_watch(passing, rover)
	_watch(passing, walkers._own)
	for friend: WalkerModel in walkers._friends.values():
		_watch(passing, friend)
	for id: String in people.shown_ids():
		_watch(passing, people.figure(id))
	for cart: GolfCart in CoopWalkers.cart_nodes.values():
		_watch(passing, cart)
	for player: String in pets:
		_watch(passing, pets[player])
	if animals != null:
		for group: Dictionary in animals._groups.values():
			for animal: Dictionary in group.animals:
				_watch(passing, animal.node)
	if passing.is_empty() and not _moving:
		return
	_moving = false
	var reduced: bool = GameSettings.reduced_effects()
	for piece: Piece in pieces:
		if piece.occupied:
			continue
		var target: float = 0.0
		for at: Vector2 in passing:
			if piece.near(at, PASS_M):
				target = 1.0
				break
		if piece.down != target:
			var speed: float = 10.0 if target > 0.0 else 4.0
			piece.show_at(target if reduced else move_toward(piece.down, target, delta * speed))
		_moving = _moving or piece.down > 0.0


func _watch(passing: PackedVector2Array, body: Node3D) -> void:
	if not is_instance_valid(body) or not body.is_inside_tree():
		return
	var place: Vector3 = body.global_position
	var at := Vector2(place.x, place.z)
	# At road speed give the front wheels time to clear the top rail.
	var gap: float = absf(maxf(absf(at.x), absf(at.y)) - HALF_M)
	if gap > PASS_M + 0.64 or not body.is_visible_in_tree():
		return
	if body is RoverController:
		var motion: Vector3 = (body as RoverController).velocity
		passing.append(at + Vector2(motion.x, motion.z).limit_length(8.0) * 0.08)
	if gap <= PASS_M:
		passing.append(at)
