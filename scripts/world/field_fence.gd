extends Node3D
## A drawing only. The path network and the yard's collision stay as they were.
## The fence stays up beside anyone who stands or works next to it. Only the piece that somebody is
## walking or driving through swings open, like a gate, and it closes again behind them (slice 1237).
## Every screen works this out from where it sees people, so nothing is sent.

const HALF_M: float = 9.0
const OPEN_M: float = 5.0
const POST_RADIUS_M: float = 0.165
const GATE_RADIUS_M: float = 0.2
const BAY_M: float = 2.0
## How long before somebody reaches the rails their piece starts to open, and how long each way takes.
const LEAD_S: float = 0.55
const OPEN_S: float = 0.32
const CLOSE_S: float = 0.6
const SWING: float = deg_to_rad(96.0)
## Slower than this toward the fence is standing about, not going through.
const WALKS_MPS: float = 0.4
## A jump faster than this is a body put somewhere else, not one on its way.
const JUMP_MPS: float = 30.0
## How deep in the rails a body is before it counts as being in them, and how far past its back must be before they close.
const TOUCH_M: float = 0.1
const CLEAR_M: float = 0.5
## Somebody who walks on gets out of the piece's way before it swings back. It waits this long for one who stops there.
const WAIT_S: float = 0.8
const WATCH_M: float = 8.0
const WALKER_HALF := Vector2(0.3, 0.3)
const CART_HALF := Vector2(0.65, 1.1)
const ROVER_HALF := Vector2(Terrain.ROVER_HALF_WIDTH_M, Terrain.ROVER_HALF_LENGTH_M)
const LEADS: Array[String] = ["gate_west", "gate_south", "works_gate", "gate_north"]


class Piece:
	var a: Vector2
	var b: Vector2
	var pose: Transform3D
	var shown: Transform3D
	var batch: MultiMesh
	var index: int
	var down: float = 0.0
	var occupied: bool = false

	func near(at: Vector2, reach: float) -> bool:
		var closest: Vector2 = a if a == b else Geometry2D.get_closest_point_to_segment(at, a, b)
		return at.distance_squared_to(closest) <= reach * reach

	## An old crop grows where this piece stands, so it is out of the ground until the crop is picked.
	func show_at(depth: float) -> void:
		down = depth
		_put(pose.translated(Vector3.DOWN * depth * 1.9))

	## Turned by `angle` about the post at `hinge`.
	func swing(hinge: Vector2, angle: float) -> void:
		if occupied:
			return
		var at := Vector3(hinge.x, 0.0, hinge.y)
		_put(Transform3D(Basis(Vector3.UP, angle), at) * Transform3D(Basis.IDENTITY, -at) * pose)

	func _put(place: Transform3D) -> void:
		shown = place
		batch.set_instance_transform(index, place)


## The rails from a gate post to a corner: `bays[i]` runs from i to i + 1 steps, and `posts[i]` stands
## where it starts. The first and last posts never move.
class Run:
	var from: Vector2
	var along: Vector2
	var out: Vector2
	var step: float
	var bays: Array[Piece] = []
	var posts: Array[Piece] = []
	var leaf: Piece
	var doors: Array[Door] = []

	func taken(bay: int) -> bool:
		return bays[bay].occupied or doors.any(func(door: Door) -> bool: return bay >= door.first and bay <= door.last)


## A piece of a run that swings open. Up to `split` it hangs on its first post, the rest on its last.
class Door:
	var first: int
	var last: int
	var split: int
	## +1 swings away from the field, -1 into it: always ahead of whoever goes through.
	var way: float
	var open: float = 0.0
	var wanted: bool = true
	var waited: float = 0.0


## Somebody near the fence: where they were last frame, and how fast they go.
class Body:
	var at: Vector2
	var motion: Vector2
	var half: Vector2
	var ahead: Vector2
	var seen: bool = true


var walkers: FarmWalkers
var people: NpcView
## Player -> PetFollower. The farm's own list, so a pet that comes or goes is seen here too.
var pets: Dictionary = {}
var animals: WildAnimals
var pieces: Array[Piece] = []
var runs: Array[Run] = []
var _bodies: Dictionary[int, Body] = {}
var _bays := MultiMesh.new()
var _posts := MultiMesh.new()
var _leaves := MultiMesh.new()
## The same leaf hinged on its other end. A batch can't mirror one, so it has its own mesh.
var _leaves_left := MultiMesh.new()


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


func _piece(batch: MultiMesh, a: Vector2, b: Vector2, frame: Basis, at: Vector2) -> Piece:
	var piece := Piece.new()
	piece.a = a
	piece.b = b
	piece.pose = Transform3D(frame, Vector3(at.x, 0.0, at.y))
	piece.batch = batch
	pieces.append(piece)
	return piece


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
		var run := Run.new()
		run.from = hinge
		run.along = way
		run.out = outward
		runs.append(run)
		run.posts.append(_piece(_posts, hinge, hinge, frame.scaled(Vector3(thick, 1.28, thick)), hinge))
		if gate.dot(way) < 0.0:
			var leaf: Basis = frame * Basis(Vector3.UP, PI if sign_i > 0 else 0.0)
			# The leaf lies outside the rails, folded onto the longer run.
			var batch: MultiMesh = _leaves if way.orthogonal().dot(outward) > 0.0 else _leaves_left
			run.leaf = _piece(batch, hinge, hinge + way * 2.31, leaf, hinge + way * 1.13 + outward * 0.24)
		var count: int = maxi(1, roundi(hinge.distance_to(end) / BAY_M))
		var step: Vector2 = (end - hinge) / count
		run.step = step.length()
		for i: int in count:
			var a: Vector2 = hinge + step * i
			var b: Vector2 = a + step
			var height: float = 1.0 - 0.025 * (i % 3)
			var rails: Basis = frame * Basis.from_scale(Vector3(step.length() / BAY_M, height, 1.0))
			run.bays.append(_piece(_bays, a, b, rails, (a + b) * 0.5))
			if i > 0:
				run.posts.append(_piece(_posts, a, a, frame.scaled(Vector3(1.0, height, 1.0)), a))


func _reload() -> void:
	_bodies.clear()
	for run: Run in runs:
		run.doors.clear()
	for piece: Piece in pieces:
		piece.occupied = false
		piece.show_at(0.0)
	_crops()


## Old crops from before the fence can still grow right under it. Those pieces wait until they are picked.
func _crops() -> void:
	var covered: Dictionary[Piece, bool] = {}
	for cell: Vector3i in GameState.plantings:
		if GameState.field_problem(cell) == "":
			continue
		var at := Vector2(cell.x * 2 + 1, cell.z * 2 + 1)
		for piece: Piece in pieces:
			if piece.near(at, 1.0):
				covered[piece] = true
	for piece: Piece in pieces:
		if piece.occupied != covered.has(piece):
			piece.occupied = covered.has(piece)
			piece.show_at(1.0 if piece.occupied else 0.0)


func _process(delta: float) -> void:
	for body: Body in _bodies.values():
		body.seen = false
	_watch(walkers.rover, ROVER_HALF, delta)
	for rover: RoverController in walkers.other_rovers.call():
		_watch(rover, ROVER_HALF, delta)
	_watch(walkers._own, WALKER_HALF, delta)
	for friend: WalkerModel in walkers._friends.values():
		_watch(friend, WALKER_HALF, delta)
	for id: String in people.shown_ids():
		_watch(people.figure(id), WALKER_HALF, delta)
	for cart: GolfCart in CoopWalkers.cart_nodes.values():
		_watch(cart, CART_HALF, delta)
	for player: String in pets:
		_watch(pets[player], WALKER_HALF, delta)
	if animals != null:
		for group: Dictionary in animals._groups.values():
			for animal: Dictionary in group.animals:
				_watch(animal.node, WALKER_HALF, delta)
	for id: int in _bodies.keys():
		if not _bodies[id].seen:
			_bodies.erase(id)
	var reduced: bool = GameSettings.reduced_effects()
	for run: Run in runs:
		if not run.doors.is_empty() or not _bodies.is_empty():
			_swing(run, delta, reduced)


func _watch(node: Node3D, half: Vector2, delta: float) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var place: Vector3 = node.global_position
	var at := Vector2(place.x, place.z)
	if absf(maxf(absf(at.x), absf(at.y)) - HALF_M) > WATCH_M or not node.is_visible_in_tree():
		return
	var body: Body = _bodies.get(node.get_instance_id())
	if body == null:
		body = Body.new()
		body.at = at
		body.half = half
		_bodies[node.get_instance_id()] = body
	var ahead: Vector3 = -node.global_basis.z
	body.ahead = Vector2(ahead.x, ahead.z).normalized()
	var motion: Vector2 = (at - body.at) / maxf(delta, 0.0001)
	if motion.length() > JUMP_MPS:
		body.motion = Vector2.ZERO
	else:
		# Friends' places come in small steps, so a little smoothing keeps their gate from fluttering.
		body.motion = body.motion.lerp(motion, minf(1.0, delta * 14.0))
	body.at = at
	body.seen = true


func _swing(run: Run, delta: float, reduced: bool) -> void:
	for door: Door in run.doors:
		door.wanted = false
	for body: Body in _bodies.values():
		_go_through(run, body, delta)
	for door: Door in run.doors.duplicate():
		if door.wanted:
			door.open = 1.0 if reduced else minf(1.0, door.open + delta / OPEN_S)
		else:
			door.open = 0.0 if reduced else maxf(0.0, door.open - delta / CLOSE_S)
		_show(run, door)
		if door.open == 0.0 and not door.wanted:
			run.doors.erase(door)


## Opens the pieces of `run` that `body` is about to go through, and keeps open those it is in or has just left.
func _go_through(run: Run, body: Body, delta: float) -> void:
	var at := Vector2((body.at - run.from).dot(run.along), (body.at - run.from).dot(run.out))
	var motion := Vector2(body.motion.dot(run.along), body.motion.dot(run.out))
	var side := Vector2(-body.ahead.y, body.ahead.x)
	# How far the body reaches along the rails, and across them.
	var reach := Vector2(absf(body.ahead.dot(run.along)) * body.half.y + absf(side.dot(run.along)) * body.half.x,
		absf(body.ahead.dot(run.out)) * body.half.y + absf(side.dot(run.out)) * body.half.x)
	var inside: bool = absf(at.y) < reach.y - TOUCH_M
	for door: Door in run.doors:
		if at.x + reach.x < door.first * run.step or at.x - reach.x > (door.last + 1) * run.step:
			continue
		var past: float = at.y * door.way - reach.y
		if inside or (at.y * door.way >= 0.0 and past < CLEAR_M):
			door.wanted = true
			door.waited = 0.0
		elif past >= CLEAR_M and past < run.step and door.waited < WAIT_S:
			door.wanted = true
			door.waited += delta
	var crossing: float = at.x
	var way: float = signf(motion.y)
	if not inside:
		if absf(motion.y) < WALKS_MPS or at.y * motion.y >= 0.0 or absf(at.y) - reach.y > absf(motion.y) * LEAD_S:
			return
		crossing += motion.x * absf(at.y / motion.y)
	elif way == 0.0:
		way = 1.0 if at.y <= 0.0 else -1.0
	if crossing + reach.x <= 0.0 or crossing - reach.x >= run.bays.size() * run.step:
		return
	var first: int = clampi(floori((crossing - reach.x) / run.step), 0, run.bays.size() - 1)
	var last: int = clampi(floori((crossing + reach.x) / run.step), 0, run.bays.size() - 1)
	for door: Door in run.doors:
		if door.first <= last and door.last >= first:
			door.wanted = true
	while first <= last:
		if run.taken(first):
			first += 1
			continue
		var end: int = first
		while end < last and not run.taken(end + 1):
			end += 1
		var door := Door.new()
		door.first = first
		door.last = end
		door.way = way
		if first == end:
			# One piece hangs on the post that is farther from them.
			door.split = first + 1 if crossing > (first + 0.5) * run.step else first
		else:
			door.split = clampi(roundi(crossing / run.step), first + 1, end)
		run.doors.append(door)
		first = end + 1


func _show(run: Run, door: Door) -> void:
	# Seen from above, a turn from `along` toward `out` is the wrong way round for half of the runs.
	var turn: float = signf(run.along.orthogonal().dot(run.out)) * door.way * SWING * ease(door.open, -2.0)
	var near_post: Vector2 = run.from + run.along * run.step * door.first
	var far_post: Vector2 = run.from + run.along * run.step * (door.last + 1)
	for i: int in range(door.first, door.last + 1):
		var on_near: bool = i < door.split
		run.bays[i].swing(near_post if on_near else far_post, turn if on_near else -turn)
		# The posts between the pieces of one gate go with it.
		if i > door.first:
			run.posts[i].swing(near_post if i <= door.split else far_post, turn if i <= door.split else -turn)
		if i == 0 and run.leaf != null:
			run.leaf.swing(near_post if on_near else far_post, turn if on_near else -turn)


## How far the rails at `at` have swung open, from 0 to 1. -1 where there are none.
func open_at(at: Vector2) -> float:
	for run: Run in runs:
		for i: int in run.bays.size():
			if run.bays[i].near(at, 0.01):
				for door: Door in run.doors:
					if i >= door.first and i <= door.last:
						return door.open
				return 0.0
	return -1.0
