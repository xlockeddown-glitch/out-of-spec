extends RefCounted
## Ryan, Dec 22: tarantulas were clipping through the sides of their enclosures, and a real one wants
## 3 leg spans of room. Every spider, content or sulking, and every old skin must be inside its tank's
## glass, and every tank must hold to the rule.

const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")
## Heights the glass is cut at, to a voxel.
const CUTS: int = 4
## Millimetres of the scene a leg may be outside, for the last digits of the arithmetic.
const SLACK_MM: float = 0.5

## Model path -> the outline of its walls at each cut.
var _outlines: Dictionary = {}


func _with_dome(body: Callable) -> String:
	var kept: Dictionary = SaveGame.snapshot()
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	GameState.enclosures.clear()
	GameState.last_molts.clear()
	GameState.tagged_instruments.clear()
	GameState.molt_stage = GameState.MoltStage.ACTIVE
	GameState.exuvia_until_day = 0
	for species: Dictionary in DataManager.get_records(GameState.SPECIES_TABLE):
		if str(species["id"]) != String(GameState.dome_species_id):
			GameState.catch_species(str(species["id"]))
	var dome: Node = DOME.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var out: Variant = body.call(dome)
	dome.free()
	FarmCommands.guest = guest
	var back: String = SaveGame.restore(kept)
	var problem: String = out if out is String else "The test stopped early."
	return problem if problem != "" else back


## Every corner of the meshes in sight under `node`, in the tank model's own voxels.
func _corners(node: Node3D, tank: ModelSlot, only: Array[String] = []) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mesh: Node in node.find_children("*", "MeshInstance3D", true, false):
		var part := mesh as MeshInstance3D
		if part.mesh == null or not part.is_visible_in_tree() or not (only.is_empty() or String(part.name) in only):
			continue
		var to_tank: Transform3D = tank.global_transform.affine_inverse() * part.global_transform
		for corner: Vector3 in part.mesh.get_faces():
			out.append(to_tank * corner / tank.model_scale)
	return out


## Where the walls are at each height: the outline around the glass and its frame.
func _outline(tank: ModelSlot) -> Dictionary:
	var key: String = tank.model_path
	if _outlines.has(key):
		return _outlines[key]
	var faces: PackedVector3Array = _corners(tank, tank, ["glass", "frame", "prop"])
	var cuts: Dictionary = {}
	for i: int in range(0, faces.size(), 3):
		for edge: int in 3:
			var a: Vector3 = faces[i + edge]
			var b: Vector3 = faces[i + (edge + 1) % 3]
			# Just over each cut, so that a wall that starts there counts.
			for cut: int in range(floori(minf(a.y, b.y) * CUTS), ceili(maxf(a.y, b.y) * CUTS) + 1):
				var y: float = (cut + 0.05) / CUTS
				if (a.y - y) * (b.y - y) < 0.0:
					var at: Vector3 = a.lerp(b, (y - a.y) / (b.y - a.y))
					(cuts.get_or_add(cut, []) as Array).append(Vector2(at.x, at.z))
	var out: Dictionary = {}
	for cut: int in cuts:
		out[cut] = Geometry2D.convex_hull(PackedVector2Array(cuts[cut] as Array))
	_outlines[key] = out
	return out


## How far the worst corner of `node` is outside the tank's walls, in millimetres of the scene.
func _outside_mm(node: Node3D, tank: ModelSlot) -> float:
	var walls: Dictionary = _outline(tank)
	var seen: Dictionary[Vector3, bool] = {}
	var worst: float = 0.0
	for corner: Vector3 in _corners(node, tank):
		if seen.has(corner):
			continue
		seen[corner] = true
		var cut: int = roundi(corner.y * CUTS)
		if not walls.has(cut):
			return INF
		var at := Vector2(corner.x, corner.z)
		var hull: PackedVector2Array = walls[cut]
		if Geometry2D.is_point_in_polygon(at, hull):
			continue
		var gap: float = INF
		for i: int in hull.size() - 1:
			gap = minf(gap, at.distance_to(Geometry2D.get_closest_point_to_segment(at, hull[i], hull[i + 1])))
		worst = maxf(worst, gap)
	return INF if seen.is_empty() else worst * tank.model_scale * 1000.0


func test_no_tarantula_reaches_through_its_tank() -> String:
	return _with_dome(func(dome: Node) -> String:
		var bad: Array[String] = []
		var count: int = 0
		for tank: Terrarium in dome.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is Terrarium):
			var glass: ModelSlot = tank.get_node("TankModel")
			for sulk: float in [0.0, 1.0]:
				tank._sulk = sulk
				tank._pose()
				var rigs: Array[Node] = tank.tarantula.get_children().filter(func(node: Node) -> bool: return node is TarantulaRig and (node as Node3D).visible)
				for side: float in ([-1.0, 0.0, 1.0] if sulk == 0.0 and not rigs.is_empty() else [0.0]):
					for rig: TarantulaRig in rigs:
						rig.rotation.y = rig._facing + deg_to_rad(TarantulaRig.TURN_DEG) * side
					var out: float = _outside_mm(tank.tarantula, glass)
					if out > SLACK_MM:
						bad.append("%s, sulk %d: %.0f mm" % [tank.name, sulk, out])
			tank.exuvia.visible = true
			var skin: float = _outside_mm(tank.exuvia, glass)
			if skin > SLACK_MM:
				bad.append("%s, old skin: %.0f mm" % [tank.name, skin])
			count += 1
		for tank_name: String in ["RedkneeTank", "BrazilianBlackTank"]:
			var out: float = _outside_mm(dome.get_node(tank_name + "/SpiderModel"), dome.get_node(tank_name + "/TankModel"))
			if out > SLACK_MM:
				bad.append("%s: %.0f mm" % [tank_name, out])
		if count != 12:
			return "Measured %d tanks." % count
		return "" if bad.is_empty() else "Outside the glass: " + ", ".join(bad))


## Metres from foot to foot across a spider, the longest way, on the plane she stands on.
func _span(stands_on: Node3D) -> float:
	var seen: Dictionary[Vector2, bool] = {}
	var flat := Transform3D(stands_on.global_basis.orthonormalized(), stands_on.global_position).affine_inverse()
	for mesh: Node in stands_on.find_children("*", "MeshInstance3D", true, false):
		var part := mesh as MeshInstance3D
		if part.is_visible_in_tree():
			for corner: Vector3 in part.mesh.get_faces():
				var at: Vector3 = flat * part.global_transform * corner
				seen[Vector2(at.x, at.z)] = true
	var longest: float = 0.0
	var around: PackedVector2Array = Geometry2D.convex_hull(PackedVector2Array(seen.keys()))
	for a: Vector2 in around:
		for b: Vector2 in around:
			longest = maxf(longest, a.distance_to(b))
	return longest


## The floor's length and the headroom over it in metres, from the model's own soil and glass.
func _inside(tank: ModelSlot) -> Vector2:
	var parts: Dictionary[String, AABB] = {}
	for mesh: Node in tank.find_children("*", "MeshInstance3D", true, false):
		parts[String(mesh.name)] = (mesh as MeshInstance3D).global_transform * (mesh as MeshInstance3D).get_aabb()
	var pane: AABB = parts["glass"]
	var bed: AABB = parts["substrate"]
	var floor_y: float = tank.global_position.y + TankRoom.floor_y(tank)
	return Vector2(bed.size.x, pane.end.y - floor_y)


## Ryan, Dec 22: "An optimal enclosure for a real tarantula would be 3 times" her diagonal leg span,
## along for one that lives on or in the ground and upright for one that lives in trees.
func test_every_tank_has_three_leg_spans_of_room() -> String:
	return _with_dome(func(dome: Node) -> String:
		var spiders: Dictionary[String, Array] = {}
		for tank: Node in dome.find_children("*", "", true, false):
			if tank is Terrarium:
				var id: String = (tank as Terrarium).species_id
				spiders[String(GameState.dome_species_id) if id == "" else id] = [tank, (tank as Terrarium).tarantula]
			elif tank is DisplayTank:
				spiders[(tank as DisplayTank).species_id] = [tank, tank.get_node("SpiderModel")]
		var bad: Array[String] = []
		for species: Dictionary in DataManager.get_records(GameState.SPECIES_TABLE):
			if not spiders.has(species["id"]):
				bad.append("%s has no tank" % species["id"])
		for id: String in spiders:
			if not TankRoom.HABITS.has(id):
				bad.append("nobody has said how %s lives" % id)
				continue
			var inside: Vector2 = _inside(spiders[id][0].get_node("TankModel"))
			var tree: bool = TankRoom.habit_of(id) == TankRoom.Habit.TREE
			var spans: float = (inside.y if tree else inside.x) / _span(spiders[id][1])
			# Not much more either, or she would be a speck in an empty tank.
			if spans < 3.0 or spans > 4.0:
				bad.append("%s has %.2f leg spans %s" % [id, spans, "of height" if tree else "of length"])
		if spiders.size() != 14:
			bad.append("measured %d species" % spiders.size())
		return "" if bad.is_empty() else ", ".join(bad))


func test_tree_spiders_climb_and_the_others_stay_down() -> String:
	return _with_dome(func(dome: Node) -> String:
		var climbers: int = 0
		for tank: Node in dome.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is Terrarium):
			var glass: ModelSlot = tank.get_node("TankModel")
			var spider: Node3D = (tank as Terrarium).tarantula
			var up: float = spider.position.y - TankRoom.floor_y(glass)
			var tree: bool = TankRoom.habit_of((tank as Terrarium).species_id) == TankRoom.Habit.TREE
			if tree != glass.model_path.get_file().begins_with("home_tree") or tree != (up > 0.1):
				return "%s: %.2f m off the floor in %s." % [tank.name, up, glass.model_path.get_file()]
			if tree:
				climbers += 1
				# The bark is behind her, as high as she climbs.
				var bark: AABB = (glass.find_child("hide", true, false) as MeshInstance3D).get_aabb()
				if bark.end.y * glass.model_scale * glass.scale.y < TankRoom.floor_y(glass) + TankRoom.inside(glass).y * SpiderHabits.PERCHES[SpiderHabits.Part.DAY]:
					return "%s's bark ends below her tube." % tank.name
				if (spider.basis * Vector3.FORWARD).y < 0.99:
					return "%s should sit head up." % tank.name
				(tank as Terrarium)._sulk = 1.0
				(tank as Terrarium)._pose()
				if absf(spider.position.y - TankRoom.floor_y(glass)) > 0.001 or (spider.basis * Vector3.UP).normalized().y < 0.99:
					return "%s should come down to the floor in a sulk." % tank.name
		return "" if climbers == 3 else "%d climbers." % climbers)


func test_no_parent_reaches_through_the_pairing_tank() -> String:
	return _with_dome(func(dome: Node) -> String:
		var found: Array[Node] = dome.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is PairingTank)
		if found.size() != 1:
			return "Expected one pairing tank."
		var tank: PairingTank = found[0]
		var bad: Array[String] = []
		for species: Dictionary in DataManager.get_records(GameState.SPECIES_TABLE):
			GameState.pairing_state["parents"] = [species["id"], species["id"]]
			tank.refresh()
			var out: float = _outside_mm(tank._pair, tank.get_node("TankModel"))
			if out > SLACK_MM:
				bad.append("%s: %.0f mm" % [species["id"], out])
		GameState.pairing_state["parents"] = []
		return "" if bad.is_empty() else "Outside the glass: " + ", ".join(bad))


func test_the_measuring_sees_a_leg_through_the_glass() -> String:
	return _with_dome(func(dome: Node) -> String:
		var spider: Node3D = dome.get_node("RedkneeTank/SpiderModel")
		var glass: ModelSlot = dome.get_node("RedkneeTank/TankModel")
		if _outside_mm(spider, glass) > SLACK_MM:
			return "It should start inside."
		spider.position.z += 0.3
		var out: float = _outside_mm(spider, glass)
		return "" if out > 100.0 and out < 300.0 else "Moved 0.3 m forward it is %.0f mm outside." % out)
