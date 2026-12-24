extends RefCounted
## Slice 515b: Burrow End's house and what stands in its room, as pieces and in their places, with their
## models and without.

const Shells: GDScript = preload("res://tests/test_pucker_props.gd")
const House: GDScript = preload("res://tests/test_burrow_bed_ui.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const MOST_BYTES: int = 300000
const MOST_ROOM: int = 60000
const MOST_OUTSIDE: int = 20000
const MOST_HOUSE: int = 14000
const MOST_PIECE: int = 8000
const EDGE_M: float = 0.005
const BROKEN: String = "user://test_burrow_props/"
## The lowest and the highest point of each piece, and how far either may be off.
const TALL: Dictionary[String, Vector2] = {
	"house": Vector2(-0.21, 3.74), "door": Vector2(-0.03, 2.22), "lamp": Vector2(-0.74, 0.54), "sign": Vector2(-0.35, 0.35),
	"bay": Vector2(0, 0.68), "porch": Vector2(0, 2.39), "red_lamp": Vector2(-0.31, 0.56), "bench": Vector2(0, 1.58),
	"cards": Vector2(-0.68, 0.68), "stove": Vector2(0, 2.75), "chair1": Vector2(0, 1.0), "chair2": Vector2(0, 0.98), "shell": Vector2(-0.05, 3.19),
}
const SLACK_M: float = 0.04
## The plain body of each piece whose model is missing: its meshes, its lowest corner and its highest.
const BARE: Dictionary[String, Array] = {
	"house": [35, Vector3(-5.013, 0, -8.05), Vector3(5.013, 3.24, 8.05)],
	"door": [3, Vector3(-0.75, 0, -0.26), Vector3(0.75, 2.2, 0.03)],
	"lamp": [2, Vector3(-0.32, -0.75, -0.32), Vector3(0.32, 0.32, 0.32)],
	"sign": [1, Vector3(-1.8, -0.35, -0.05), Vector3(1.8, 0.35, 0.05)],
	"bay": [5, Vector3(-1.975, 0, -1.995), Vector3(1.975, 0.575, 1.975)],
	"porch": [8, Vector3(-13, 0, -7), Vector3(-5.92, 2.35, 7)],
	"red_lamp": [1, Vector3(-0.18, -0.18, -0.18), Vector3(0.18, 0.18, 0.18)],
	"bench": [7, Vector3(-0.65, -0.01, -2.7), Vector3(0.65, 1.41, 2.7)],
	"cards": [18, Vector3(-2.47, -0.67, -0.03), Vector3(2.47, 0.67, 0.045)],
	"stove": [3, Vector3(-0.45, 0.1, -0.43), Vector3(0.45, 2.75, 0.4)],
	"chair1": [4, Vector3(-0.51, 0.12, -0.45), Vector3(0.51, 1.2, 0.48)],
	"chair2": [4, Vector3(-0.51, 0.12, -0.45), Vector3(0.51, 1.2, 0.48)],
	"shell": [1, Vector3(-5, 0, -1), Vector3(12, 0.02, 1)],
}
const BARE_SLACK_M: float = 0.002
const OUTSIDE: Array[String] = ["House", "House/Floor", "House/Door", "House/Lamp", "House/Lamp/Bulb", "House/Sign", "House/SignSouth"]
const INSIDE: Array[String] = ["Porch", "RedLamp", "Bench", "Cards", "Stove", "Chair1", "Chair2", "Shell"]
const IN_BAY: Array[String] = ["Soil", "Glass", "Dug", "Tag", "Tag/Board"]
## Someone stands here.
const CORNER := AABB(Vector3(11.3, 0.06, -4.7), Vector3(1.4, 2.2, 1.4))
const WALK_EDGE_M: float = 0.2
const HEAD_M: float = 1.9
## How high a player's face and chest are over the floor.
const FACE_M: float = 1.3
const CHEST_M: float = 0.9
## A player is looked for in the middle of a cell and this far to every side of it.
const STEP_M: float = 0.7
## Half of a face's width. A thin post in front of it hides nobody.
const WIDE_M: float = 0.12
## Every light in the room: its name or "", place, color, energy, reach and falloff. Two red ones in the porch, two
## warm ones along the way, and two at the keeper's end.
const LIGHTS: Array[Array] = [
	["", Vector3(-10, 2.6, -3), "ff4a34", 1.0, 6.0, 1.0],
	["", Vector3(-10, 2.6, 3), "ff4a34", 1.0, 6.0, 1.0],
	["", Vector3(0, 2.8, 0), "ffbf7a", 0.9, 9.0, 1.0],
	["", Vector3(9, 2.8, 0), "ffbf7a", 1.5, 9.0, 1.0],
	["StoveLight", Vector3(11.25, 0.85, 6.35), "ff8a3c", 2.2, 4.5, 0.6],
	["BenchLight", Vector3(11.4, 2.2, -2.6), "ffdcae", 3.0, 5.5, 0.6],
]
## Which way the words on each board outside look: at the road, and at the camera.
const FACING: Dictionary[String, Vector3] = {"Sign": Vector3.LEFT, "SignSouth": Vector3.BACK}


func test_every_piece_is_whole_and_keeps_its_size() -> String:
	var faults: PackedStringArray = []
	for id: String in BurrowEndProps.SIZES:
		var prop: BurrowEndProps = BurrowEndProps.make(id)
		var fault: String = _size_fault(id, prop)
		if not prop.modelled():
			fault += " is not from its model"
		prop.free()
		if fault != "":
			faults.append(id + fault)
	return "; ".join(faults)


func _size_fault(id: String, prop: BurrowEndProps) -> String:
	for part: String in BurrowEndProps.PARTS.get(id, []):
		if not prop.parts.has(part) or prop.get_node_or_null(part.to_pascal_case()) != prop.parts[part]:
			return " has no " + part
	var box: AABB = _box(prop)
	var ground: Rect2 = BurrowEndProps.SIZES[id].grow(EDGE_M)
	if not ground.encloses(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)):
		return " covers %s" % box
	if absf(box.position.y - TALL[id].x) > SLACK_M or absf(box.end.y - TALL[id].y) > SLACK_M:
		return " stands from %.2f to %.2f" % [box.position.y, box.end.y]
	return ""


func _meshes(of: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for one: MeshInstance3D in of.find_children("*", "MeshInstance3D", true, false):
		found.append(one)
	return found


## Where a mesh is, seen from `above`, which need not be in the tree.
func _place(one: Node3D, above: Node) -> Transform3D:
	var at := Transform3D.IDENTITY
	var node: Node = one
	while node != above:
		at = (node as Node3D).transform * at
		node = node.get_parent()
	return at


func _box(of: Node) -> AABB:
	var box := AABB()
	for one: MeshInstance3D in _meshes(of):
		var part: AABB = _place(one, of) * one.mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return box


func _triangles(of: Node) -> int:
	var count: int = 0
	for one: MeshInstance3D in _meshes(of):
		count += one.mesh.get_faces().size() / 3
	return count


func test_the_files_and_the_shapes_stay_small() -> String:
	for id: String in BurrowEndProps.SIZES:
		var file := FileAccess.open("res://assets/voxels_cute/burrow_%s.glb" % id, FileAccess.READ)
		if file == null or file.get_length() > MOST_BYTES:
			return "%s has no file, or one that is too big." % id
	return _triangle_fault()


## Each piece, and all pieces together as often as they stand in the room and at the house.
func _triangle_fault() -> String:
	var room: int = 0
	var outside: int = 0
	for id: String in BurrowEndProps.SIZES:
		var prop: BurrowEndProps = BurrowEndProps.make(id)
		var count: int = _triangles(prop)
		prop.free()
		if count > (MOST_HOUSE if id == "house" else MOST_PIECE):
			return "%s has %d triangles." % [id, count]
		var times: int = {"bay": 6, "sign": 2, "red_lamp": 2}.get(id, 1)
		if id in ["house", "door", "lamp", "sign"]:
			outside += count * times
		else:
			room += count * times
	if room > MOST_ROOM or outside > MOST_OUTSIDE:
		return "The room has %d triangles and the house %d." % [room, outside]
	return ""


## Glass is the site's own, the lamp takes a new paint, and nothing here moves.
func test_the_pieces_share_their_paint_and_keep_still() -> String:
	for id: String in BurrowEndProps.SIZES:
		var fault: String = _paint_fault(id)
		if fault != "":
			return fault
	return ""


func _paint_fault(id: String) -> String:
	var one: BurrowEndProps = BurrowEndProps.make(id)
	var two: BurrowEndProps = BurrowEndProps.make(id)
	var fault: String = ""
	for i: int in _meshes(one).size():
		var here: MeshInstance3D = _meshes(one)[i]
		for surface: int in here.mesh.get_surface_count():
			var paint: Material = here.get_active_material(surface)
			if paint == null or paint != _meshes(two)[i].get_active_material(surface):
				fault = "%s has a paint of its own." % id
			elif (paint as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and paint != BurrowEndDoor.pane_paint():
				fault = "%s has other glass." % id
	if one.has_method(&"_process") or not one.find_children("*", "AnimationPlayer", true, false).is_empty():
		fault = "%s moves." % id
	one.free()
	two.free()
	return fault


func test_a_missing_file_gives_the_plain_body() -> String:
	var from: String = BurrowEndProps.folder
	BurrowEndProps.folder = BROKEN
	var faults: PackedStringArray = []
	for id: String in BurrowEndProps.SIZES:
		var prop: BurrowEndProps = BurrowEndProps.make(id)
		var fault: String = _bare_fault(id, prop)
		prop.free()
		if fault != "":
			faults.append(id + fault)
		faults.append(_paint_fault(id))
	faults.append(_triangle_fault())
	var site: BurrowEndDoor = BurrowEndDoor.build()
	faults.append(_site_fault(site))
	site.free()
	BurrowEndProps.folder = from
	return " ".join(faults).strip_edges()


func _bare_fault(id: String, prop: BurrowEndProps) -> String:
	if prop.modelled():
		return " came from a model."
	for part: String in BurrowEndProps.PARTS.get(id, []):
		if not prop.parts.has(part) or prop.get_node_or_null(part.to_pascal_case()) != prop.parts[part]:
			return " has no %s." % part
	var box: AABB = _box(prop)
	var count: int = _meshes(prop).size()
	if count != BARE[id][0] or box.position.distance_to(BARE[id][1]) > BARE_SLACK_M or box.end.distance_to(BARE[id][2]) > BARE_SLACK_M:
		return " has a plain body of %d meshes from %s to %s." % [count, box.position, box.end]
	if _triangles(prop) > MOST_PIECE:
		return " has a plain body of %d triangles." % _triangles(prop)
	return ""


func test_the_room_can_be_walked_without_its_models() -> String:
	var from: String = BurrowEndProps.folder
	BurrowEndProps.folder = BROKEN
	var fault: String = await _in_the_room(func(scene: WalkAreaScene) -> String:
		if (scene.find_child("Bench", true, false) as BurrowEndProps).modelled():
			return "The bench came from a model."
		return " ".join([_room_fault(scene), _hidden_fault(scene), _lights_fault(scene)]).strip_edges())
	BurrowEndProps.folder = from
	return fault


func test_the_house_keeps_its_parts_and_its_one_solid() -> String:
	var site: BurrowEndDoor = BurrowEndDoor.build()
	var fault: String = _site_fault(site)
	site.free()
	return fault


func _site_fault(site: BurrowEndDoor) -> String:
	for path: String in OUTSIDE:
		if site.get_node_or_null(path) == null:
			return "The site has no %s." % path
	var bodies: Array[Node] = site.find_children("*", "CollisionObject3D", true, false)
	if bodies.size() != 1 or bodies[0].get_child_count() != 1:
		return "The site has %d solids." % bodies.size()
	var shape := (bodies[0].get_child(0) as CollisionShape3D).shape as BoxShape3D
	if shape == null or not shape.size.is_equal_approx(Vector3(10, 3.2, 16)):
		return "The solid has another size."
	var bulb: Node = site.get_node("House/Lamp/Bulb")
	if not bulb is MeshInstance3D or bulb != site._lamp:
		return "The lamp has no bulb to light."
	# The words stand clear before their boards.
	for title: String in ["Sign", "SignSouth"]:
		var board: Node3D = site.get_node("House/" + title)
		var words: Array[Node] = board.find_children("*", "Label3D", true, false)
		if words.size() != 2:
			return "%s has %d lines." % [title, words.size()]
		for letters: Label3D in words:
			var front: Vector3 = _place(letters, site).basis.z
			if not front.is_equal_approx(FACING[title]):
				return "%s looks towards %s." % [title, front]
			for one: MeshInstance3D in _meshes(board):
				var faces: PackedVector3Array = one.transform * one.mesh.get_faces()
				for x: float in [-1.3, -0.6, 0.0, 0.6, 1.3]:
					var from := Vector3(x, letters.position.y, -1.0)
					if Shells.new()._gap(faces, from, Vector3.BACK) < letters.position.z + 1.0:
						return "%s has wood before its words." % title
	return ""


func test_the_room_keeps_its_parts_its_soil_and_its_free_ground() -> String:
	return await _in_the_room(_room_fault)


func _room_fault(scene: WalkAreaScene) -> String:
	var room: Node3D = scene.find_child("BurrowEndRoom", true, false)
	if room == null:
		return "There is no room."
	for title: String in INSIDE:
		if room.get_node_or_null(title) == null:
			return "The room has no %s." % title
	if not room.find_children("*", "CollisionObject3D", true, false).is_empty():
		return "The room has a solid."
	for title: String in ["StoveLight", "BenchLight"]:
		var light := room.get_node_or_null(title) as OmniLight3D
		if light == null:
			return "The room has no %s." % title
		if light.shadow_enabled:
			return "%s casts a shadow." % title
	for i: int in 6:
		for title: String in IN_BAY:
			if room.get_node_or_null("Bay%d/%s" % [i + 1, title]) == null:
				return "Bay%d has no %s." % [i + 1, title]
		var bay: Node3D = room.get_node("Bay%d" % (i + 1))
		var soil: MeshInstance3D = bay.get_node("Soil")
		var top: AABB = soil.transform * soil.mesh.get_aabb()
		if not soil.mesh is BoxMesh or not soil.basis.is_equal_approx(Basis.IDENTITY) or absf(top.end.y - BurrowEndRoom.SOIL_TOP_M) > 0.001:
			return "Bay%d's soil is not level at %.2f m." % [i + 1, BurrowEndRoom.SOIL_TOP_M]
		if not bay.position.is_equal_approx(Vector3([-3, 1, 5][i % 3], 0, -5 if i < 3 else 5)):
			return "Bay%d has moved." % (i + 1)
	var free: Array[AABB] = [CORNER]
	for z: int in scene.area.height():
		for x: int in scene.area.width():
			if not scene.area.is_solid(Vector2i(x, z)):
				var at: Vector3 = scene.area.cell_to_world(Vector2i(x, z))
				var half: float = WalkArea.CELL_M * 0.5 - WALK_EDGE_M
				free.append(AABB(Vector3(at.x - half, 0.06, at.z - half), Vector3(half * 2.0, HEAD_M - 0.06, half * 2.0)))
	if free.size() < 55:
		return "Only %d cells are free." % (free.size() - 1)
	for title: String in INSIDE + ["Bay1", "Bay2", "Bay3", "Bay4", "Bay5", "Bay6"] as Array[String]:
		for one: MeshInstance3D in _meshes(room.get_node(title)):
			var faces: PackedVector3Array = _place(one, room) * one.mesh.get_faces()
			for i: int in range(0, faces.size(), 3):
				var face: AABB = AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
				for k: int in free.size():
					if free[k].intersects(face):
						return "%s stands in %s." % [title, "the keeper's corner" if k == 0 else "the way at %s" % free[k].get_center()]
	return ""


func test_a_player_shows_from_every_cell() -> String:
	return await _in_the_room(_hidden_fault)


func _in_the_room(check: Callable) -> String:
	return await House.new()._in_the_house("beds", func(_world: ClaimWorld, scene: WalkAreaScene) -> String:
		return check.call(scene))


## The camera has no perspective, so every way to it runs along one line, wherever the player walks.
func _hidden_fault(scene: WalkAreaScene) -> String:
	var room: Node3D = scene.find_child("BurrowEndRoom", true, false)
	var way: Vector3 = scene.camera.global_basis.z
	if scene.camera.projection != Camera3D.PROJECTION_ORTHOGONAL or way.y < 0.2:
		return "The camera does not look down on the room along one line."
	var pieces: Array[PackedVector3Array] = []
	var boxes: Array[AABB] = []
	for title: String in INSIDE + ["Bay1", "Bay2", "Bay3", "Bay4", "Bay5", "Bay6"] as Array[String]:
		for one: MeshInstance3D in _meshes(room.get_node(title)):
			if one.is_visible_in_tree():
				var faces: PackedVector3Array = _drawn(one, way)
				if not faces.is_empty():
					pieces.append(faces)
					boxes.append(one.global_transform * one.mesh.get_aabb())
	if pieces.size() < 20:
		return "Only %d pieces could be looked at." % pieces.size()
	var hidden: PackedStringArray = []
	var cells: int = 0
	for z: int in scene.area.height():
		for x: int in scene.area.width():
			if scene.area.is_solid(Vector2i(x, z)):
				continue
			cells += 1
			var at: Vector3 = scene.area.cell_to_world(Vector2i(x, z))
			for dx: float in [0.0, -STEP_M, STEP_M]:
				for dz: float in [0.0, -STEP_M, STEP_M]:
					var here: Vector3 = at + Vector3(dx, 0, dz)
					var seen: bool = false
					for up: float in [FACE_M, CHEST_M]:
						for side: float in [0.0, -WIDE_M, WIDE_M]:
							seen = seen or not _is_hidden(here + Vector3.UP * up + scene.camera.global_basis.x * side, way, pieces, boxes)
					if not seen:
						hidden.append("(%.1f, %.1f)" % [here.x, here.z])
	if cells < 54:
		return "Only %d cells are free." % cells
	return "" if hidden.is_empty() else "A player's face and chest are hidden at %s." % ", ".join(hidden)


## The faces of a mesh that can hide something, in the world. Glass hides nothing, nor does the back of a face.
func _drawn(one: MeshInstance3D, way: Vector3) -> PackedVector3Array:
	var found: PackedVector3Array = []
	for surface: int in one.mesh.get_surface_count():
		var paint := one.get_active_material(surface) as BaseMaterial3D
		if paint != null and paint.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			continue
		var alone := ArrayMesh.new()
		alone.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, one.mesh.surface_get_arrays(surface))
		var faces: PackedVector3Array = one.global_transform * alone.get_faces()
		var both: bool = paint == null or paint.cull_mode == BaseMaterial3D.CULL_DISABLED
		for i: int in range(0, faces.size(), 3):
			if both or Plane(faces[i], faces[i + 1], faces[i + 2]).normal.dot(way) > 0.0:
				found.append_array(faces.slice(i, i + 3))
	return found


func _is_hidden(at: Vector3, way: Vector3, pieces: Array[PackedVector3Array], boxes: Array[AABB]) -> bool:
	for k: int in pieces.size():
		if boxes[k].intersects_segment(at, at + way * 40.0) == null:
			continue
		var faces: PackedVector3Array = pieces[k]
		for i: int in range(0, faces.size(), 3):
			if Geometry3D.ray_intersects_triangle(at, way, faces[i], faces[i + 1], faces[i + 2]) != null:
				return true
	return false


func test_the_room_has_only_its_own_lights_on_every_visit() -> String:
	var first: String = await _in_the_room(_lights_fault)
	return first if first != "" else await _in_the_room(_lights_fault)


func _lights_fault(scene: WalkAreaScene) -> String:
	var room: Node3D = scene.find_child("BurrowEndRoom", true, false)
	var left: Array[Array] = LIGHTS.duplicate()
	for light: Light3D in room.find_children("*", "Light3D", true, false):
		var known: int = left.find_custom(func(due: Array) -> bool: return _is_light(light, due, room))
		if known < 0:
			return "%s at %s is no light of this room." % [light.name, _place(light, room).origin]
		left.remove_at(known)
	return "" if left.is_empty() else "The room lacks %s." % [left]


func _is_light(light: Light3D, due: Array, room: Node3D) -> bool:
	var lamp := light as OmniLight3D
	if lamp == null or (due[0] != "" and lamp.name != due[0]) or not lamp.visible:
		return false
	return _place(lamp, room).origin.distance_to(due[1]) < 0.001 and lamp.light_color.is_equal_approx(Color(due[2])) \
		and is_equal_approx(lamp.light_energy, due[3]) and is_equal_approx(lamp.omni_range, due[4]) \
		and is_equal_approx(lamp.omni_attenuation, due[5])
