extends RefCounted
## Slice 515b: Burrow End's house and what stands in its room, as pieces and in their places. Both looks.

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
## The lowest and the highest point of each piece, in the cute look, and how far either may be off.
const TALL: Dictionary[String, Vector2] = {
	"house": Vector2(-0.21, 3.74), "door": Vector2(-0.03, 2.22), "lamp": Vector2(-0.74, 0.54), "sign": Vector2(-0.35, 0.35),
	"bay": Vector2(0, 0.68), "porch": Vector2(0, 2.39), "red_lamp": Vector2(-0.31, 0.56), "bench": Vector2(0, 1.58),
	"cards": Vector2(-0.68, 0.68), "stove": Vector2(0, 2.75), "chair1": Vector2(0, 1.0), "chair2": Vector2(0, 0.98), "shell": Vector2(-0.05, 3.19),
}
const SLACK_M: float = 0.04
const OUTSIDE: Array[String] = ["House", "House/Floor", "House/Door", "House/Lamp", "House/Lamp/Bulb", "House/Sign", "House/SignSouth"]
const INSIDE: Array[String] = ["Porch", "RedLamp", "Bench", "Cards", "Stove", "Chair1", "Chair2", "Shell"]
const IN_BAY: Array[String] = ["Soil", "Glass", "Dug", "Tag", "Tag/Board"]
## Someone stands here.
const CORNER := AABB(Vector3(11.3, 0.06, -4.7), Vector3(1.4, 2.2, 1.4))
const WALK_EDGE_M: float = 0.2
const HEAD_M: float = 1.9


func test_every_piece_is_whole_and_keeps_its_size() -> String:
	return Shells.new()._in_both_looks(func() -> String:
		var faults: PackedStringArray = []
		for id: String in BurrowEndProps.SIZES:
			var prop: BurrowEndProps = BurrowEndProps.make(id)
			var fault: String = _size_fault(id, prop)
			if prop.modelled() != CuteLook.enabled():
				fault += " is not of its look"
			prop.free()
			if fault != "":
				faults.append(id + fault)
		return "; ".join(faults))


func _size_fault(id: String, prop: BurrowEndProps) -> String:
	for part: String in BurrowEndProps.PARTS.get(id, []):
		if not prop.parts.has(part) or prop.get_node_or_null(part.to_pascal_case()) != prop.parts[part]:
			return " has no " + part
	if id == "shell" and not CuteLook.enabled():
		return ""  # Only the walk.
	var box: AABB = _box(prop)
	if CuteLook.enabled():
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
	return Shells.new()._in_both_looks(func() -> String:
		var room: int = 0
		var outside: int = 0
		for id: String in BurrowEndProps.SIZES:
			var file := FileAccess.open("res://assets/voxels_cute/burrow_%s.glb" % id, FileAccess.READ)
			if file == null or file.get_length() > MOST_BYTES:
				return "%s has no file, or one that is too big." % id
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
		return "")


## Glass is the site's own, the lamp takes a new paint, and nothing here moves.
func test_the_pieces_share_their_paint_and_keep_still() -> String:
	return Shells.new()._in_both_looks(func() -> String:
		for id: String in BurrowEndProps.SIZES:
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
			if fault != "":
				return fault
		return "")


func test_a_missing_file_gives_the_plain_body() -> String:
	var was: int = CuteLook._forced
	var from: String = BurrowEndProps.folder
	var fault: String = ""
	for id: String in BurrowEndProps.SIZES:
		CuteLook._forced = 0
		BurrowEndProps.folder = from
		var plain: BurrowEndProps = BurrowEndProps.make(id)
		CuteLook._forced = 1
		BurrowEndProps.folder = BROKEN
		var other: BurrowEndProps = BurrowEndProps.make(id)
		if other.modelled() or _meshes(other).is_empty() or _meshes(other).size() != _meshes(plain).size() or not _box(other).is_equal_approx(_box(plain)):
			fault += "%s has no plain body. " % id
		plain.free()
		other.free()
	BurrowEndProps.folder = BROKEN
	var site: BurrowEndDoor = BurrowEndDoor.build()
	fault += _site_fault(site)
	site.free()
	BurrowEndProps.folder = from
	CuteLook._forced = was
	return fault


func test_the_house_keeps_its_parts_and_its_one_solid() -> String:
	return Shells.new()._in_both_looks(func() -> String:
		var site: BurrowEndDoor = BurrowEndDoor.build()
		var fault: String = _site_fault(site)
		site.free()
		return fault)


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
		for letters: Label3D in board.find_children("*", "Label3D", true, false):
			for one: MeshInstance3D in _meshes(board):
				var faces: PackedVector3Array = one.transform * one.mesh.get_faces()
				for x: float in [-1.3, -0.6, 0.0, 0.6, 1.3]:
					var from := Vector3(x, letters.position.y, -1.0)
					if Shells.new()._gap(faces, from, Vector3.BACK) < letters.position.z + 1.0:
						return "%s has wood before its words." % title
	return ""


func test_the_room_keeps_its_parts_its_soil_and_its_free_ground() -> String:
	var was: int = CuteLook._forced
	var fault: String = ""
	for look: int in [1, 0]:
		CuteLook._forced = look
		var found: String = await House.new()._in_the_house("beds", func(_world: ClaimWorld, scene: WalkAreaScene) -> String:
			return _room_fault(scene))
		if found != "":
			fault += "%s look: %s " % ["cute" if look == 1 else "plain", found]
	CuteLook._forced = was
	return fault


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
		if (light != null) != CuteLook.enabled():
			return "%s belongs to the cute look, and only there." % title
		if light != null and light.shadow_enabled:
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
