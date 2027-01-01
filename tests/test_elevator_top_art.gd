extends RefCounted
## Constance's room before tea, at tea and as a friend finds it afterward.

const Shells: GDScript = preload("res://tests/test_cupboard_lockers_look.gd")
const Rays := preload("res://tests/test_pucker_props.gd")
const ROOM: String = "elevator_top"
const LIMIT: int = 40000
const INSIDE := AABB(Vector3(-7, 0, -4), Vector3(14, ElevatorRoom.WALL_M, 8))
const LANDING := AABB(Vector3(-1.2, 0, -4), Vector3(2.4, 3, 0.5))
const QUILT := AABB(Vector3(3.13, 0.15, -1.29), Vector3(1.74, 0.5, 0.65))
const STEPS := AABB(Vector3(-6.8, 0, 0.4), Vector3(0.5, 2.1, 1.2))


## RoundKit applies the frame directly to normals. Check each shape while
## drawing, before the next frame replaces this one.
class FrameCheck extends RoundKit:
	var skewed: bool = false

	func _faces(at: PackedVector3Array, soft: PackedVector3Array, wide: int, across: int,
			tints: Array[Color], kind: int, turned: bool, by_column: bool, sharp: bool) -> void:
		var scale: Vector3 = frame.basis.get_scale()
		if not scale.is_equal_approx(Vector3.ONE * scale.x):
			skewed = true
		super._faces(at, soft, wide, across, tints, kind, turned, by_column, sharp)


## The guest must have the host's book before the room's very first update.
class Visit extends "res://tests/test_elevator_ui.gd":
	var after_tea: Dictionary = {}

	func _state(stage: String) -> Dictionary:
		if after_tea.is_empty():
			return super._state(stage)
		GameState.local_player_id = "player_2"
		GameState._set_place(GameState.local_player_id, VallesDepth.ZONE, 0)
		FarmCommands.guest = true
		return after_tea.duplicate(true)


func test_one_shared_mesh_on_two_visits() -> String:
	var rooms := Visit.new()
	var seen: Array[Mesh] = []
	for visit: int in 2:
		# Guest time follows the last host clock even while paused.
		var pace: float = GameClock.seconds_per_day
		GameClock.seconds_per_day = 0.0
		var why: String = await rooms._in_room(ROOM, "top", func(scene: WalkAreaScene) -> String:
			var room: ElevatorRoom = scene._elevator
			var art := room.furniture.get_node_or_null(^"TopArt") as MeshInstance3D
			if art == null or not art.is_visible_in_tree() or not art.mesh is ArrayMesh:
				return "Missing top room art."
			if art.get_child_count() != 0 or room.find_children("TopArt*", "", true, false).size() != 1:
				return "Expected one top room mesh with no children."
			var copies: int = 0
			for part: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
				if part.mesh == art.mesh:
					copies += 1
			if copies != 1:
				return "The top room draws the same mesh %d times." % copies
			if room.find_children("*", "Light3D", true, false).size() != 4:
				return "The two room lights, lamp or sunrise changed."
			if room.find_children("*", "CollisionObject3D", true, false).size() != 6 \
					or room.find_children("*", "CollisionShape3D", true, false).size() != 6:
				return "Expected only the six original furniture solids."
			seen.append(art.mesh)
			var kettle: ElevatorFloorProps = room.furniture.piece("kettle")
			var steam: MeshInstance3D = kettle.parts["steam"]
			if kettle.steaming or steam.is_visible_in_tree():
				return "The kettle should be quiet on entry, visit %d." % visit
			if visit == 0:
				if room._plate_words.text != ElevatorRooms.word("plate"):
					return "Expected a blank plate before writing."
				GameState.elevator_state.plates.append("top")
				GameState.elevator_changed.emit()
				await rooms._world._frames(2)
				if room._plate_words.text != ElevatorTop.line("written").replace(" (", "\n(") or steam.is_visible_in_tree():
					return "Writing should change the plate and leave the kettle cold."
				GameState.elevator_state.tea_day = GameClock.get_day_index()
				GameState.elevator_changed.emit()
				await rooms._world._frames(2)
				if not kettle.steaming or not steam.is_visible_in_tree():
					return "The host saw no steam at tea."
				rooms.after_tea = GameState.elevator_state.duplicate(true)
			elif not FarmCommands.guest or GameState.elevator_state.tea_day != GameClock.get_day_index():
				return "Expected a guest arriving after today's tea."
			return _check_art(scene, art))
		GameClock.seconds_per_day = pace
		if why != "":
			return why
	if seen.size() != 2 or seen[0] != seen[1]:
		return "The top room did not reuse its mesh."
	# A cache hit alone would hide a random change in the drawing.
	var fresh := FrameCheck.new()
	fresh.shares = true  # as the shared one was drawn
	ElevatorTopArt._draw(fresh)
	if fresh.skewed:
		return "An uneven frame skews the top room normals."
	var again: ArrayMesh = fresh.mesh()
	if again == null or again.get_surface_count() != 1 \
			or seen[0].surface_get_arrays(0) != again.surface_get_arrays(0):
		return "A fresh drawing changed the top room."
	return ""


func _surface(art: MeshInstance3D) -> String:
	if art.mesh.get_surface_count() != 1 or art.get_active_material(0) == null:
		return "The top room trim should share one finish."
	var arrays: Array = art.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if vertices.is_empty() or normals.size() != vertices.size():
		return "Missing top room vertices or normals."
	for normal: Vector3 in normals:
		if not normal.is_finite() or absf(normal.length() - 1.0) > 0.001:
			return "Bad top room normal %s." % normal
	return Shells.new()._closed(art)


func _check_art(scene: WalkAreaScene, art: MeshInstance3D) -> String:
	var why: String = _surface(art)
	if why != "":
		return why
	var faces: PackedVector3Array = art.global_transform * art.mesh.get_faces()
	if faces.is_empty() or faces.size() >= LIMIT * 3:
		return "Top room art has %d triangles." % (faces.size() / 3)
	var total: int = 0
	var things: ElevatorFloorProps = scene._elevator.furniture
	for part: MeshInstance3D in things.find_children("*", "MeshInstance3D", true, false):
		total += part.mesh.get_faces().size() / 3
	if total > 60000:
		return "Furniture and top room art total %d triangles." % total
	why = _coat(things, faces)
	if why != "":
		return why
	why = _quilt_fits(things, faces)
	if why != "":
		return why
	why = _contact(things, faces)
	if why != "":
		return why
	# Match the original hardware covers once, so even a second copy gets checked.
	var kit := RoundKit.new()
	ElevatorTopArt._covers(kit)
	var covers: PackedVector3Array = art.global_transform * kit.mesh().get_faces()
	if faces.slice(0, covers.size()) != covers:
		return "The top room should start with the original fittings."
	why = _walker_clearance(scene, faces.slice(covers.size()))
	if why != "":
		return why
	# A stray face at boot height must fail even if the drawing is unchanged.
	var low := PackedVector3Array([Vector3(3, 0.1, -3.98), Vector3(3.1, 0.1, -3.98), Vector3(3, 0.15, -3.969)])
	if _walker_clearance(scene, low) == "":
		return "Missed a low fitting by the operator's boots."
	return _clearance(scene, faces)


## For each triangle and turned part, subtract their bounds to get the
## entire rectangle of walker positions that would put them in contact.
func _walker_clearance(scene: WalkAreaScene, faces: PackedVector3Array) -> String:
	var walker: PhobosWalker = scene.walker
	var local: Transform3D = walker.global_transform.affine_inverse()
	var parts: Array[AABB] = []
	for part: MeshInstance3D in walker.model.find_children("*", "MeshInstance3D", true, false):
		if part.is_visible_in_tree() and part.mesh != null:
			for turn: int in 8:
				var pose := Transform3D(Basis(Vector3.UP, turn * PI / 4.0), Vector3.ZERO)
				parts.append((pose * local * part.global_transform) * part.get_aabb())
	if parts.is_empty():
		return "Missing operator."
	var solids: Array[AABB] = []
	for shape: CollisionShape3D in scene._elevator.furniture.find_children("*", "CollisionShape3D", true, false):
		var size: Vector3 = (shape.shape as BoxShape3D).size
		solids.append(shape.global_transform * AABB(-size * 0.5, size))
	var walkable := INSIDE.grow(-Walker.RADIUS_M)
	for i: int in range(0, faces.size(), 3):
		var bounds := AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
		# The boots already reach through the plaster. Treat only the first
		# 3 cm of the back wall as its finish, and only for whole triangles.
		if bounds.end.z <= INSIDE.position.z + 0.03:
			continue
		# The padded quilt lies on the quilt the bed already had. _quilt_fits holds it to that.
		if QUILT.encloses(bounds):
			continue
		for part: AABB in parts:
			if bounds.position.y >= part.end.y or bounds.end.y <= part.position.y:
				continue
			var low: Vector3 = (bounds.position - part.end).max(walkable.position)
			var high: Vector3 = (bounds.end - part.position).min(walkable.end)
			if low.x < high.x and low.z < high.z and not _blocked(low, high, solids):
				return "The operator can reach art at %s with part %s." % [faces[i], part]
	return ""


## A solid rules out the whole rectangle only if even its farthest corner
## is too close for the capsule. Leave room to round the furniture corners.
func _blocked(low: Vector3, high: Vector3, solids: Array[AABB]) -> bool:
	for solid: AABB in solids:
		var gap: Vector3 = (solid.position - low).max(high - solid.end).max(Vector3.ZERO)
		if Vector2(gap.x, gap.z).length() < Walker.RADIUS_M:
			return true
	return false


func _coat(things: ElevatorFloorProps, faces: PackedVector3Array) -> String:
	var body: MeshInstance3D = things.parts["body"]
	var baked: PackedVector3Array = body.global_transform * body.mesh.get_faces()
	for point: Vector3 in baked:
		if point.z < -3.7 and point.y < 1.46 and absf(point.x + 4.75) < 0.6:
			return "A second coat still hangs below the rack at %s." % point
	var rays := Rays.new()
	if rays._gap(baked, Vector3(-4.747, 1.551, -3.8), Vector3.FORWARD) > 0.16:
		return "Missing coat rack."
	for x: float in [-5.03, -4.47]:
		if rays._gap(baked, Vector3(x + 0.002, 1.606, -3.8), Vector3.FORWARD) > 0.04:
			return "Missing coat hook at %s." % x
		var cloth: bool = rays._gap(faces, Vector3(x + 0.003, 1.1, -3.7), Vector3.FORWARD) < 0.2
		if cloth != (x < -4.75):
			return "Only the first hook should hold a coat."
	return ""


## The padding may only stand a few centimetres proud of the bed's own quilt.
func _quilt_fits(things: ElevatorFloorProps, faces: PackedVector3Array) -> String:
	var body: MeshInstance3D = things.piece("bed").parts["body"]
	var bed: PackedVector3Array = body.global_transform * body.mesh.get_faces()
	var edge: float = 0.0
	for point: Vector3 in bed:
		edge = maxf(edge, absf(point.x - 4.0))
	var rays := Rays.new()
	for i: int in range(0, faces.size(), 3):
		var middle: Vector3 = (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		if not QUILT.has_point(middle):
			continue
		if absf(middle.x - 4.0) > edge + 0.03:
			return "The quilt sticks out of the bed at %s." % middle
		if absf(middle.x - 4.0) < 0.75:
			var top: float = 2.0 - rays._gap(bed, Vector3(middle.x, 2.0, middle.z), Vector3.DOWN)
			if middle.y > top + 0.065:
				return "The quilt stands %.3f m over the bed at %s." % [middle.y - top, middle]
	return ""


## Shoot up at the underside of the pot and each roll and down at the
## furniture itself. The rolls nest in the bedding a little more than the pot.
func _contact(things: ElevatorFloorProps, faces: PackedVector3Array) -> String:
	var rays := Rays.new()
	for id: String in ["sunrise_window", "bed"]:
		var body: MeshInstance3D = things.piece(id).parts["body"]
		var support: PackedVector3Array = body.global_transform * body.mesh.get_faces()
		if id == "sunrise_window":
			# Above the rail and its end knobs, the arch is the frontmost wood.
			var arch: float = -INF
			for point: Vector3 in support:
				if point.y > 2.04:
					arch = maxf(arch, point.x)
			if not is_finite(arch):
				return "Missing sunrise arch."
			for point: Vector3 in faces:
				if point.y > 2.0 and absf(point.z + 0.16) < 0.22 and point.x <= arch:
					return "The window flower cuts into the arch at %s." % point
		for i: int in (5 if id == "bed" else 1):
			# Just off center so the ray misses the seam between triangles.
			var stripe: float = body.global_position.z - 0.08 + i * 0.125 + 0.063
			var at := Vector3(4.003, 0, stripe + 0.002) if id == "bed" else Vector3(-6.709, 0, -0.158)
			var bottom: float = rays._gap(faces, at, Vector3.UP)
			var top: float = ElevatorRoom.WALL_M - rays._gap(support, at + Vector3.UP * ElevatorRoom.WALL_M, Vector3.DOWN)
			var depth: float = 0.028 if id == "bed" else 0.0025
			if bottom > top or absf(top - bottom - depth) > 0.003:
				return "Art at %s sits at %.4f m on %s at %.4f m." % [at, bottom, id, top]
			if id == "bed":
				# Each roll fills its stripe but leaves a gap at the next seam.
				for offset: float in [-0.06, 0.06, 0.0625]:
					var edge := Vector3(at.x, 0, stripe + offset)
					if (rays._gap(faces, edge, Vector3.UP) < 0.65) != (absf(offset) < 0.062):
						return "Quilt roll %d misses its stripe edge at %s." % [i, edge]
	return ""


## A triangle must fit entirely in the wall band or over one of the two
## existing solids. Testing only its corners would let it bridge a walkway.
func _clearance(scene: WalkAreaScene, faces: PackedVector3Array) -> String:
	var rays := Rays.new()
	for x: float in [-5.61, -2.68, 2.18, 6.03]:
		var gap: float = rays._gap(faces, Vector3(x, 0.32, -3.9), Vector3.FORWARD)
		if gap < 0.07 or gap > 0.09:
			return "Missing or deep lower panel at x = %s." % x
	# The two gloves, pencil and postcard must still be in the room.
	for x: float in [-2.685, -2.541, 3.159]:
		if rays._gap(faces, Vector3(x, 2.061, -3.7), Vector3.FORWARD) > 0.3:
			return "Missing glove or pencil at x = %s." % x
	if rays._gap(faces, Vector3(-6.7, 2.121, 2.969), Vector3.LEFT) > 0.3:
		return "Missing postcard over the books."
	var targets: Array[AABB] = []
	for shape: CollisionShape3D in scene._root.find_children("*", "CollisionShape3D", true, false):
		if not shape.get_parent() is Clickable:
			continue
		var box := shape.shape as BoxShape3D
		if box == null or not box.size.is_equal_approx(Vector3(1.6, 2, 1.6)):
			return "Unexpected click box at %s." % shape.global_position
		targets.append(shape.global_transform * AABB(-box.size * 0.5, box.size))
	if targets.size() != 8 or not scene._elevator_people.has("merritt"):
		return "Expected five stations, stairs, landing and Merritt."
	# Protect both lines of the written plate as well as the click below it.
	var plate: Label3D = scene._elevator._plate_words
	var writing: AABB = plate.global_transform * plate.get_aabb()
	if not plate.is_visible_in_tree() or plate.text != ElevatorTop.line("written").replace(" (", "\n(") \
			or plate.font_size != 24 or plate.modulate.a <= 0 or writing.size.x <= 0 or writing.size.y <= 0 \
			or not plate.global_position.is_equal_approx(Vector3(2.3, 1.8, -3.93)):
		return "Missing or misplaced writing on the top plate."
	var face := Vector3(1.0, 0.45, 0.003)
	targets.append(AABB(plate.global_position - face * 0.5, face).merge(writing.grow(0.0015)))
	var steam: MeshInstance3D = scene._elevator.furniture.piece("kettle").parts["steam"]
	if steam.is_visible_in_tree():
		targets.append(steam.global_transform * steam.get_aabb())
	var supports: Array[AABB] = []
	for title: String in ["SolidSunriseWindow", "SolidBed"]:
		var body: Node = scene._elevator.furniture.get_node(title)
		var shape := body.get_child(0) as CollisionShape3D
		var size: Vector3 = (shape.shape as BoxShape3D).size
		supports.append(shape.global_transform * AABB(-size * 0.5, size))
	var eye: Vector3 = scene.camera.global_basis.z
	var walls: AABB = INSIDE.grow(0.00001)
	var walk_edge: Vector3 = INSIDE.position + Vector3.ONE * Walker.RADIUS_M
	for i: int in range(0, faces.size(), 3):
		var bounds := AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
		if not walls.encloses(bounds) or bounds.position.y <= 0.03 \
				or bounds.intersects(LANDING) or bounds.intersects(STEPS):
			return "Art crosses a wall, the floor or a doorway at %s." % faces[i]
		if bounds.end.x > walk_edge.x and bounds.end.z > walk_edge.z:
			if not supports[0].encloses(bounds) and not supports[1].encloses(bounds):
				return "Art over the walking floor at %s." % faces[i]
		for target: AABB in targets:
			# Sweep the whole target towards the camera. Expand the triangle
			# bounds by half the box on each side so one ray covers every point.
			var swept := AABB(bounds.position - target.size * 0.5, bounds.size + target.size)
			if bounds.intersects(target) or swept.intersects_ray(target.get_center(), eye) != null:
				return "Art at %s covers the target at %s." % [faces[i], target.get_center()]
	return ""
