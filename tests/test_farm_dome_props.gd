extends RefCounted
## The dome's modelled furniture (DomePropArt): each piece stands where its old box stood, at the old
## size, and the old box is still there for whoever asks for it by name. A piece without its model
## is drawn as its old box, whole, and the others keep their art.

const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
## A folder without models. A dome made from it has no model for the humidity robot either.
const NOWHERE: String = "res://nowhere/"
const MOST_TRIANGLES: int = 8000
const MOST_BYTES: int = 250 * 1024
## How much bigger or smaller than the old piece, and how far off the floor, the art may be.
const SIZE_SLACK: float = 0.05
const FLOOR_M: float = 0.002
## The old boxes on the bench hung 4 cm over its top; the art stands on it.
const PLACE_M: float = 0.05
## Art id -> how many of it the dome holds.
const PROPS: Dictionary[String, int] = {
	"dome_lamp": 3, "airlock": 1, "tank_stand": 5, "pairing_cabinet": 1, "fish_tank": 1, "feeder": 1,
	"water_tap": 1, "travel_desk": 1, "loom": 1, "kitchen": 1, "calibration_bench": 1,
	"terrarium_bench": 1, "chamber_cart": 1, "fab": 1, "trays": 1, "stall": 1,
}
## Nodes other scripts and tests find by name, and what each still has to be.
const NAMED: Dictionary[String, String] = {
	"LeftBenchModel": "Node3D", "RightBenchModel": "Node3D", "EnvChamberCartModel": "Node3D",
	"EnvChamberCartModel/Inspect": "Area3D", "Room/RoomModel": "Node3D", "SentinelStand": "CSGBox3D",
	"SpinnerStand": "CSGBox3D", "TerracottaStand": "CSGBox3D", "SilkSpinnerStand": "CSGBox3D",
	"CrystalWeaverStand": "CSGBox3D", "FishTank": "Node3D", "FeederBox/Box/Cup": "MeshInstance3D",
	"FeederBox/Tap": "Node3D", "LoomConsole": "Node3D", "CookingStation": "Node3D",
	"PairingTank/Stand": "CSGBox3D",
}
## Art id -> where its old build is. The lamps and the airlock share the room's model, and the
## travel desk has no name of its own; see _old_build.
const HOMES: Dictionary[String, Array] = {
	"tank_stand": ["SentinelStand", "SpinnerStand", "TerracottaStand", "SilkSpinnerStand", "CrystalWeaverStand"],
	"pairing_cabinet": ["PairingTank/Stand"], "fish_tank": ["FishTank"], "feeder": ["FeederBox/Box"],
	"water_tap": ["FeederBox/Tap"], "loom": ["LoomConsole"], "kitchen": ["CookingStation"],
	"calibration_bench": ["RightBenchModel"], "terrarium_bench": ["LeftBenchModel"],
	"chamber_cart": ["EnvChamberCartModel"], "fab": ["CalStation/FabricationBench"],
	"trays": ["CalStation/HydroponicTrays"], "stall": ["CalStation/TraderStall"],
}
const ROOM_PARTS: Dictionary[String, Array] = {
	"dome_lamp": ["lamps", "emit_lamps"], "airlock": ["airlock", "emit_airlock_ring"],
}
## The pieces that the room's model is made of.
const ROOM_PIECES: int = 8


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `check` in a settled dome, its models read from `folder`; puts back the folder and the
## player's settings file.
func _in_dome(folder: String, check: Callable) -> String:
	var held: Array = [DomePropArt.folder, GameSettings.path]
	GameSettings.path = "user://test_farm_dome_props.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	DomePropArt.folder = folder
	var robot: Dictionary = RobotArt._read(DomePropArt.HUMID)
	if folder == NOWHERE:
		RobotArt._parts[DomePropArt.HUMID] = {}  # the humidity robot's model has a path of its own
	var dome: Node = DOME.instantiate()
	_tree().root.add_child(dome)
	for i: int in 3:
		await _tree().process_frame
	var problem: String = await check.call(dome)
	_tree().root.remove_child(dome)
	dome.free()
	Clickable.hovered = null
	DirAccess.remove_absolute(GameSettings.path)
	DomePropArt.folder = held[0]
	if folder == NOWHERE:
		RobotArt._parts[DomePropArt.HUMID] = robot
	GameSettings.path = held[1]
	GameSettings.reset()
	return problem


## The art in the dome: [id, mesh instance].
func _art(dome: Node) -> Array[Array]:
	var out: Array[Array] = []
	for node: Node in dome.find_children("*", "MeshInstance3D", true, false):
		for id: String in PROPS:
			if (node as MeshInstance3D).mesh != null and (node as MeshInstance3D).mesh == DomePropArt.mesh(id):
				out.append([id, node])
	return out


## The old pieces that `art` stands in for: undrawn ones on the same node, or the node itself.
func _old(art: MeshInstance3D) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	var home: Node = art.get_parent()
	for node: Node in [home] + home.find_children("*", "GeometryInstance3D", true, false):
		var shape := node as GeometryInstance3D
		if shape != null and shape.layers == 0:
			out.append(shape)
	return out


func _box(shape: GeometryInstance3D) -> AABB:
	return shape.global_transform * shape.get_aabb()


func test_every_model_reads_and_keeps_to_its_budget() -> String:
	return await _in_dome(DomePropArt.folder, func(_dome: Node) -> String:
		for id: String in PROPS:
			var mesh: Mesh = DomePropArt.mesh(id)
			if mesh == null:
				return "prop_%s.glb can't be read." % id
			var triangles: int = mesh.get_faces().size() / 3
			var size: int = FileAccess.get_file_as_bytes(DomePropArt.folder + DomePropArt.file(id)).size()
			if triangles < 1500 or triangles > MOST_TRIANGLES or size > MOST_BYTES:
				return "prop_%s has %d triangles in %d bytes." % [id, triangles, size]
			if absf(mesh.get_aabb().position.y) > FLOOR_M:
				return "prop_%s's lowest point is %.3f m off its floor." % [id, mesh.get_aabb().position.y]
			for surface: int in mesh.get_surface_count():
				var paint := mesh.surface_get_material(surface) as StandardMaterial3D
				if paint == null or not paint.vertex_color_use_as_albedo:
					return "prop_%s's surface %d is not painted by its vertices." % [id, surface]
		return "")


func test_each_piece_is_drawn_once_and_one_kind_shares_a_mesh() -> String:
	return await _in_dome(DomePropArt.folder, func(dome: Node) -> String:
		var count: Dictionary[String, int] = {}
		for one: Array in _art(dome):
			var piece := one[1] as MeshInstance3D
			count[one[0]] = count.get(one[0], 0) + 1
			if piece.layers == 0 or not piece.visible or not piece.scale.is_equal_approx(Vector3.ONE):
				return "The %s art is not drawn, or not at its own size." % one[0]
			if piece.is_processing() or piece.is_physics_processing() or piece.get_script() != null:
				return "The %s art works every frame, and it never moves." % one[0]
		for id: String in PROPS:
			if count.get(id, 0) != PROPS[id]:
				return "The dome has %d of %s, not %d." % [count.get(id, 0), id, PROPS[id]]
		return "")


func test_the_art_stands_where_the_old_pieces_stood() -> String:
	return await _in_dome(DomePropArt.folder, func(dome: Node) -> String:
		var out: Array[String] = []
		for one: Array in _art(dome):
			var piece := one[1] as MeshInstance3D
			if one[0] in ["dome_lamp", "airlock"]:
				continue  # they share the room's pieces; see the next test
			var old: Array[GeometryInstance3D] = _old(piece)
			if old.is_empty():
				out.append("%s hides nothing." % one[0])
				continue
			var was: AABB = _box(old[0])
			for shape: GeometryInstance3D in old:
				was = was.merge(_box(shape))
			var now: AABB = _box(piece)
			for axis: int in 3:
				var slack: float = was.size[axis] * SIZE_SLACK
				if absf(now.size[axis] - was.size[axis]) > slack + 0.001 or absf(now.get_center()[axis] - was.get_center()[axis]) > PLACE_M:
					out.append("%s: %s at %s was %s at %s." % [one[0], now.size, now.get_center(), was.size, was.get_center()])
					break
		return "\n".join(out))


func test_the_lamps_and_the_airlock_take_the_rooms_places() -> String:
	return await _in_dome(DomePropArt.folder, func(dome: Node) -> String:
		var room: Node = dome.get_node("Room/RoomModel")
		for part: String in ["airlock", "emit_airlock_ring", "lamps", "emit_lamps"]:
			var old := room.find_child(part, true, false) as GeometryInstance3D
			if old == null or old.layers != 0:
				return "The room still draws its own %s, or has lost it." % part
		for part: String in ["shell", "floor", "emit_panel"]:
			var kept := room.find_child(part, true, false) as GeometryInstance3D
			if kept == null or kept.layers == 0:
				return "The room's %s went with the airlock." % part
		var door: AABB = _box(room.find_child("airlock", true, false) as GeometryInstance3D)
		var lit: AABB = _box(room.find_child("emit_lamps", true, false) as GeometryInstance3D)
		var lamps := AABB()
		for one: Array in _art(dome):
			var now: AABB = _box(one[1])
			if one[0] == "airlock":
				if absf(now.get_center().x - door.get_center().x) > 0.05 or absf(now.position.y) > FLOOR_M or now.size.x < door.size.x * 0.95 or now.size.x > door.size.x * 1.05:
					return "The airlock is %s, and the old one was %s." % [now, door]
			elif one[0] == "dome_lamp":
				lamps = now if lamps.size == Vector3.ZERO else lamps.merge(now)
				var cable := (one[1] as Node).get_parent().get_node("Cable") as MeshInstance3D
				var line: AABB = _box(cable)
				if line.position.y > now.end.y or line.end.y < 4.9 or line.size.x > 0.1:
					return "A lamp hangs from nothing: its cable is %s." % line
		if absf(lamps.position.y - lit.position.y) > 0.05 or (lamps.get_center() - lit.get_center()).slide(Vector3.UP).length() > 0.15:
			return "The lamps are at %s, and the old light was at %s." % [lamps, lit]
		return "")


func test_named_pieces_clicks_and_lights_are_kept() -> String:
	var said: Array[Dictionary] = []
	for folder: String in [DomePropArt.folder, NOWHERE]:
		var problem: String = await _in_dome(folder, func(dome: Node) -> String:
			for path: String in NAMED:
				var node: Node = dome.get_node_or_null(path)
				if node == null or not node.is_class(NAMED[path]):
					return "%s is gone, or is no longer a %s (models from %s)." % [path, NAMED[path], folder]
			var clicks: Dictionary = {}
			for node: Node in dome.find_children("*", "CollisionShape3D", true, false):
				var shape := node as CollisionShape3D
				var click := shape.get_parent() as Clickable
				if click == null or click.is_in_group(NpcView.CLICK_GROUP) or not shape.shape is BoxShape3D:
					continue
				clicks["%s %s" % [click.verb, shape.global_position.snapped(Vector3.ONE * 0.01)]] = [click.hint, (shape.shape as BoxShape3D).size, click.collision_layer]
			said.append(clicks)
			# Three tanks come with their spiders, and so do their stands and the art on them.
			var stand := dome.get_node("TerracottaStand") as Node3D
			for shown: bool in [false, true]:
				stand.visible = shown
				for one: Array in _art(dome):
					if (one[1] as Node).get_parent() == stand and (one[1] as Node3D).is_visible_in_tree() != shown:
						return "The Terracotta stand's art doesn't come and go with the stand."
			return "")
		if problem != "":
			return problem
	if said[0].size() < 10 or said[0] != said[1]:
		return "The art changes what there is to click: %d things with it, %d without." % [said[0].size(), said[1].size()]
	return ""


## The nodes that hold a prop's old build.
func _old_build(dome: Node, id: String) -> Array[Node]:
	var out: Array[Node] = []
	for path: String in HOMES.get(id, []):
		out.append(dome.get_node(path))
	for part: String in ROOM_PARTS.get(id, []):
		out.append(dome.get_node("Room/RoomModel").find_child(part, true, false))
	if id == "travel_desk":
		out.append_array(dome.get_children().filter(func(node: Node) -> bool: return node is FastTravelConsole))
	return out


## How many pieces of a prop's old build there are, all of them drawn; or what is wrong with it.
func _drawn_whole(dome: Node, id: String) -> Variant:
	var drawn: int = 0
	var homes: Array[Node] = _old_build(dome, id)
	for home: Node in homes:
		if home.get_node_or_null("Art") != null:
			return "%s has art on it, without a model for it." % dome.get_path_to(home)
		for node: Node in [home] + home.find_children("*", "GeometryInstance3D", true, false):
			var shape := node as GeometryInstance3D
			if shape == null or shape is Label3D:
				continue
			if shape.layers == 0:
				return "%s is not drawn, and nothing stands in for it." % dome.get_path_to(shape)
			drawn += 1
	return drawn if drawn >= homes.size() and drawn > 0 else "The old %s has nothing to draw." % id


## The old build has to be drawn, whole, whenever the art isn't there. Fills `count` with the
## pieces of each.
func _all_old(dome: Node, count: Dictionary = {}) -> String:
	if not dome.find_children("Art", "MeshInstance3D", true, false).is_empty():
		return "Some art is there."
	for path: String in ["AirlockArt", "LampArt1"]:
		if dome.find_child(path, true, false) != null:
			return "An empty %s was left behind." % path
	for id: String in PROPS:
		var drawn: Variant = _drawn_whole(dome, id)
		if drawn is String:
			return drawn
		count[id] = drawn
	# The rest of the room has no model of its own, and is drawn too.
	var room: Array[Node] = dome.get_node("Room/RoomModel").find_children("*", "GeometryInstance3D", true, false)
	for node: Node in room:
		if (node as GeometryInstance3D).layers == 0:
			return "The room's %s is not drawn, and nothing stands in for it." % node.name
	return "" if room.size() >= ROOM_PIECES else "The room has only %d pieces." % room.size()


func test_without_models_the_old_pieces_are_drawn() -> String:
	return await _in_dome(NOWHERE, _all_old)


## Files that are there, and are no models.
func test_models_that_cannot_be_read_leave_the_old_pieces() -> String:
	var folder: String = "res://unreadable/"
	var files: Array[Resource] = []
	for id: String in PROPS:
		var file := BoxMesh.new()
		file.take_over_path(folder + DomePropArt.file(id))
		files.append(file)
		if not ResourceLoader.exists(file.resource_path):
			return "The test's own prop_%s.glb is not found." % id
	return await _in_dome(folder, _all_old)


## One model at a time goes missing: that piece is its old box again, whole, and all the others
## keep their art.
func test_one_missing_model_costs_only_its_own_piece() -> String:
	var whole: Dictionary = {}
	var problem: String = await _in_dome(NOWHERE, _all_old.bind(whole))
	if problem != "":
		return problem
	for id: String in PROPS:
		var path: String = DomePropArt.folder + DomePropArt.file(id)
		if DomePropArt.mesh(id) == null:
			return "prop_%s.glb can't be read." % id
		var parts: Dictionary = DomePropArt._read_parts[path]
		DomePropArt._read_parts[path] = {}
		problem = await _in_dome(DomePropArt.folder, func(dome: Node) -> String:
			var drawn: Variant = _drawn_whole(dome, id)
			if drawn is String:
				return drawn
			if drawn != whole[id]:
				return "%d pieces of its old build are drawn, not %d." % [drawn, whole[id]]
			var count: Dictionary[String, int] = {}
			for one: Array in _art(dome):
				count[one[0]] = count.get(one[0], 0) + 1
			for other: String in PROPS:
				if other != id and count.get(other, 0) != PROPS[other]:
					return "%d of %s have their art, not %d." % [count.get(other, 0), other, PROPS[other]]
			return "")
		DomePropArt._read_parts[path] = parts
		if problem != "":
			return "Without prop_%s: %s" % [id, problem]
	return ""
