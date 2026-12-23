extends RefCounted
## The dome's modelled furniture (DomePropArt): each piece stands where its old box stood, at the old
## size, and the old box is still there for whoever asks for it by name. Without a model, or in the
## classic look, the boxes are drawn as before.

const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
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


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `check` in a settled dome in the given look, its models read from `folder`; puts back the
## look, the folder and the player's settings file.
func _in_dome(cute: int, folder: String, check: Callable) -> String:
	var held: Array = [CuteLook._forced, DomePropArt.folder, GameSettings.path]
	GameSettings.path = "user://test_farm_dome_props.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	CuteLook._forced = cute
	DomePropArt.folder = folder
	var dome: Node = DOME.instantiate()
	_tree().root.add_child(dome)
	for i: int in 3:
		await _tree().process_frame
	var problem: String = await check.call(dome)
	_tree().root.remove_child(dome)
	dome.free()
	Clickable.hovered = null
	DirAccess.remove_absolute(GameSettings.path)
	CuteLook._forced = held[0]
	DomePropArt.folder = held[1]
	GameSettings.path = held[2]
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
	return await _in_dome(1, DomePropArt.folder, func(_dome: Node) -> String:
		for id: String in PROPS:
			var mesh: Mesh = DomePropArt.mesh(id)
			if mesh == null:
				return "prop_%s.glb can't be read." % id
			var triangles: int = mesh.get_faces().size() / 3
			var size: int = FileAccess.get_file_as_bytes(DomePropArt.folder + "prop_%s.glb" % id).size()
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
	return await _in_dome(1, DomePropArt.folder, func(dome: Node) -> String:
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
	return await _in_dome(1, DomePropArt.folder, func(dome: Node) -> String:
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
	return await _in_dome(1, DomePropArt.folder, func(dome: Node) -> String:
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
	for cute: int in [0, 1]:
		var problem: String = await _in_dome(cute, DomePropArt.folder, func(dome: Node) -> String:
			for path: String in NAMED:
				var node: Node = dome.get_node_or_null(path)
				if node == null or not node.is_class(NAMED[path]):
					return "%s is gone, or is no longer a %s (cute look %d)." % [path, NAMED[path], cute]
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
		return "The two looks don't have the same things to click: %d and %d." % [said[0].size(), said[1].size()]
	return ""


## The old build has to be drawn, whole, whenever the art isn't there.
func _all_old(dome: Node) -> String:
	if not dome.find_children("Art", "MeshInstance3D", true, false).is_empty():
		return "Some art is there."
	for path: String in ["AirlockArt", "LampArt1"]:
		if dome.find_child(path, true, false) != null:
			return "An empty %s was left behind." % path
	for path: String in ["SentinelStand", "SpinnerStand", "TerracottaStand", "SilkSpinnerStand", "CrystalWeaverStand", "PairingTank/Stand", "CalStation/FabricationBench", "CalStation/HydroponicTrays", "CalStation/TraderStall", "FishTank", "FeederBox/Tap", "FeederBox/Box", "LoomConsole", "CookingStation", "LeftBenchModel", "RightBenchModel", "EnvChamberCartModel", "Room/RoomModel"]:
		var home: Node = dome.get_node(path)
		var drawn: int = 0
		for node: Node in [home] + home.find_children("*", "GeometryInstance3D", true, false):
			var shape := node as GeometryInstance3D
			if shape == null or shape is Label3D:
				continue
			if shape.layers == 0:
				return "%s is not drawn, and nothing stands in for it." % dome.get_path_to(shape)
			drawn += 1
		if drawn == 0:
			return "%s has nothing to draw." % path
	return ""


func test_without_models_the_old_pieces_are_drawn() -> String:
	return await _in_dome(1, "res://nowhere/", _all_old)


func test_the_classic_look_keeps_its_boxes() -> String:
	return await _in_dome(0, DomePropArt.folder, _all_old)
