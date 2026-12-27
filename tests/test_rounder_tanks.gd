extends RefCounted
## Cut the imported triangles in the tank's own units, before the bench stretches it.
const DOME := preload("res://scenes/dome_interior.tscn")
const CUTE := "res://assets/voxels_cute/"
const FILE := "terrarium.glb"
const FIT := preload("res://tests/test_tarantula_fit.gd")
const EPS: float = 0.002  # Imported positions are compressed.


func _faces(part: String) -> PackedVector3Array:
	var root := (load(CUTE + FILE) as PackedScene).instantiate()
	var piece := root.find_child(part, true, false) as MeshInstance3D
	var faces: PackedVector3Array = piece.transform * piece.mesh.get_faces()
	root.free()
	return faces


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		box = box.expand(p)
	return box


func _first(faces: PackedVector3Array, start: Vector3, direction: Vector3) -> float:
	var distance: float = INF
	for i: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(start, direction, faces[i], faces[i+1], faces[i+2])
		if hit is Vector3:
			distance = minf(distance, start.distance_to(hit))
	return distance


func test_soil_under_feet_and_along_the_roach_way() -> String:
	var soil: PackedVector3Array = _faces("substrate")
	var spots: Array[Vector2] = []
	var tank := ModelSlot.new()
	tank.model_path = PairingTank.TANK_MODEL
	tank.scale = PairingTank.LONG
	var span: float = TankRoom.room(tank, "curlyhair") / (TankRoom.SPANS * TankRoom.SPARE)
	for part: SpiderHabits.Part in SpiderHabits.Part.values():
		var place: Vector3 = SpiderHabits.place(tank, "curlyhair", span, Rect2(), part) / tank.scale
		spots.append(Vector2(place.x, place.z))
	var corner: Vector3 = TankRoom.corner(tank, span) / tank.scale
	spots.append(Vector2(corner.x, corner.z))
	tank.free()
	var dish := SpiderDish.new()
	dish._spot = SpiderDish.PLACES[FILE]
	for i: int in 65:
		spots.append(dish._on_way(i / 64.0))
	dish._bowl.free()
	dish._water.free()
	dish.free()
	for point: Vector2 in spots:
		var y: float = 8 - _first(soil, Vector3(point.x, 8, point.y), Vector3.DOWN)
		if y < TankRoom.FLOOR - 0.15 - EPS or y > TankRoom.FLOOR + EPS:
			return "Soil at %s is %s high." % [point, y]
	return ""


func _bark() -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Vector3 in _faces("decor"):
		if p.x < 0 and p.z < 0:
			out.append(p)
	return out


func test_log_end_and_clear_tunnel() -> String:
	var bark: PackedVector3Array = _bark()
	if bark.is_empty() or bark.size() % 3:
		return "Missing log or broken triangles."
	var box: AABB = _bounds(bark)
	if absf(box.end.x - SpiderHabits.HIDE_ENDS[FILE]) > EPS or absf(box.position.x + 6) > EPS:
		return "Wrong log ends at %s." % box
	if absf(box.end.y - 5) > EPS or box.size.z < 3.8 or box.size.z > 4.0 + EPS or absf(box.get_center().z + 2) > EPS:
		return "Wrong log height or width at %s." % box
	for i: int in 17:
		var angle: float = PI * i / 16
		var at := Vector3(0, TankRoom.FLOOR + 0.02 + 1.3 * sin(angle), box.get_center().z + 1.3 * cos(angle))
		if _first(bark, at, Vector3.LEFT) != INF:
			return "Bark across the tunnel at %s." % at
	return ""


## Test the drawing in its native units. The game stretches the glass and settles
## the animals again beside this log, or in a separate retreat of their own.
func test_adults_fit_under_the_log() -> String:
	var bark: PackedVector3Array = _bark()
	var box: AABB = _bounds(bark)
	var tank := ModelSlot.new()
	tank.model_path = PairingTank.TANK_MODEL
	var why: String = ""
	for id: String in TankRoom.HABITS:
		if TankRoom.habit_of(id) == TankRoom.Habit.TREE:
			continue
		var spider: PlushSpider = PlushSpider.make(id)
		TankRoom.settle(spider, tank, id)
		var data: Array = spider.build().mesh.surface_get_arrays(0)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
		# Face the mouth. Check the head and abdomen against the underside above each vertex.
		for i: int in points.size():
			if bones[i * 4] >= PlushLooks.PALP:
				continue
			var p: Vector3 = (points[i] * spider.scale).rotated(Vector3.UP, -PI / 2) / tank.scale
			var base := Vector3(box.end.x - 1.65 + p.x, TankRoom.FLOOR, box.get_center().z + p.z)
			var roof: float = _first(bark, base, Vector3.UP)
			if roof == INF or p.y >= roof:
				why = "%s reaches %s under %s of bark clearance at %s." % [id, p.y, roof, base]
				break
		spider.free()
		if why != "":
			break
	tank.free()
	return why


## The dish drawn in the tank: its triangles near the bowl, all of them or one paint's.
func _stand(tank: ModelSlot, surface: int = -1) -> PackedVector3Array:
	var piece := tank._model.find_child("decor", true, false) as MeshInstance3D
	var points: PackedVector3Array = _in_tank(tank, piece, surface)
	var dish: Vector2 = SpiderDish.PLACES[FILE].dish
	var out := PackedVector3Array()
	for i: int in range(0, points.size(), 3):
		var middle: Vector3 = (points[i] + points[i+1] + points[i+2]) / 3
		if Vector2(middle.x, middle.z).distance_to(dish) < 1.65:
			out.append_array(points.slice(i, i + 3))
	return out


## Under the whole foot of the bowl, in every tank as it is stretched, and no
## painted water: the dish must look dry when the live water is gone.
func test_dish_meets_the_live_bowl() -> String:
	return FIT.new()._with_dome(func(dome: Node) -> String:
		var count: int = 0
		for node: Node in dome.find_children("SpiderDish", "", true, false):
			var dish := node as SpiderDish
			var tank: ModelSlot = dish._glass
			if tank.model_path.get_file() != FILE:
				continue
			var home: String = tank.get_parent().name
			var stand: PackedVector3Array = _stand(tank)
			if stand.is_empty():
				return "No stand for the bowl in " + home
			var stone := dish._bowl.get_node("Stone") as MeshInstance3D
			var bowl: PackedVector3Array = _in_tank(tank, stone)
			var low: float = _bounds(bowl).position.y
			var feet: int = 0
			for p: Vector3 in bowl:
				if p.y > low + EPS:
					continue
				feet += 1
				var gap: float = _first(stand, p + Vector3(0, 0.1, 0), Vector3.DOWN) - 0.1
				if gap > EPS or gap < -0.05:
					return "The bowl in %s stands %s above its stand at %s." % [home, gap, p]
			if feet < 32:
				return "No foot under the bowl in " + home
			dish._show_level(0.0)
			if dish._water.visible:
				return "Live water in the dry dish in " + home
			var mesh: Mesh = (tank._model.find_child("decor", true, false) as MeshInstance3D).mesh
			for surface: int in mesh.get_surface_count():
				var paint: Color = (mesh.surface_get_material(surface) as BaseMaterial3D).albedo_color
				if paint.b > paint.r and not _stand(tank, surface).is_empty():
					return "Painted water under the dry bowl in " + home
			count += 1
		return "" if count >= 12 else "Only %d bowls in standard tanks." % count)


func _budget(slot: ModelSlot, file: String, limit: int, surfaces: int) -> String:
	if not slot.has_model() or slot._model.scene_file_path != CUTE + file:
		return "Wrong drawing for %s at %s." % [file, slot.get_path()]
	var count: int = 0
	var paints: int = 0
	for node: Node in slot._model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		count += mesh.get_faces().size()
		paints += mesh.get_surface_count()
	if count == 0 or count >= limit * 3 or paints > surfaces:
		return "%s has %d triangles on %d surfaces." % [file, count / 3, paints]
	return ""


func _daylight(tank: ModelSlot, bark_end: float) -> String:
	var home := tank.get_parent() as Terrarium
	if home == null or home._habits == null:
		return ""
	var habits: SpiderHabits = home._habits
	if habits._habit == TankRoom.Habit.TREE:
		return ""
	var day: Vector3 = habits._goal(SpiderHabits.Part.DAY)
	var turn: float = home._content_turn - home._habit_turn + habits._goal_turn(SpiderHabits.Part.DAY)
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), day) * home._model.transform
	var data: Array = (home._model as PlushSpider).build().mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	for i: int in points.size():
		if bones[i * 4] < PlushLooks.PALP and (pose * points[i]).x <= tank.position.x + bark_end * tank.scale.x * tank.model_scale:
			return "Body in the log wall at %s." % home.name
	return ""


func test_standard_tanks_in_the_full_dome() -> String:
	return FIT.new()._with_dome(func(dome: Node) -> String:
		var count: int = 0
		var bark_end: float = _bounds(_bark()).end.x
		for node: Node in dome.find_children("TankModel", "ModelSlot", true, false):
			var slot := node as ModelSlot
			if slot.get_parent() == dome.get_node("SentinelTank"):
				continue
			var why: String = _budget(slot, FILE, 9000, 10)
			if why == "":
				why = _daylight(slot, bark_end)
			if why != "":
				return why
			count += 1
		return "" if count >= 13 else "Only %d standard tanks in the full dome." % count)


## The crib's glass slot turns around, then its dressing turns back. Measure in
## room axes, like SpiderDish, so an unturned bed cannot pass on a flat floor.
func _in_tank(tank: ModelSlot, piece: MeshInstance3D, surface: int = -1) -> PackedVector3Array:
	var local: Transform3D = tank.get_parent_node_3d().global_transform.affine_inverse() * piece.global_transform
	local.origin -= tank.position
	var points: PackedVector3Array = piece.mesh.get_faces()
	if surface >= 0:
		var data: Array = piece.mesh.surface_get_arrays(surface)
		var corners: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		points.clear()
		for i: int in data[Mesh.ARRAY_INDEX] as PackedInt32Array:
			points.append(corners[i])
	return local.scaled(Vector3.ONE / (tank.scale * tank.model_scale)) * points


## The separate small pieces in a drawing: boxes around triangles that share corners.
func _lumps(points: PackedVector3Array) -> Array[AABB]:
	var ids: Dictionary[Vector3, int] = {}
	var up: Array[int] = []
	var root: Callable = func(i: int) -> int:
		while up[i] != i:
			up[i] = up[up[i]]
			i = up[i]
		return i
	for i: int in points.size():
		var key: Vector3 = points[i].snappedf(0.001)
		if not ids.has(key):
			ids[key] = up.size()
			up.append(up.size())
		if i % 3:
			up[root.call(ids[key])] = root.call(ids[points[i - 1].snappedf(0.001)])
	var boxes: Dictionary[int, AABB] = {}
	for key: Vector3 in ids:
		var at: int = root.call(ids[key])
		boxes[at] = boxes[at].expand(key) if boxes.has(at) else AABB(key, Vector3.ZERO)
	var out: Array[AABB] = []
	for box: AABB in boxes.values():
		if maxf(box.size.x, box.size.z) < 1.5 and box.end.y > TankRoom.FLOOR and box.position.y < 3.05:
			out.append(box)
	return out


## The silk at the burrow's door lies on top of the bed, and nothing grows inside.
func _burrow(file: String, tank: ModelSlot, walls: MeshInstance3D, bed: PackedVector3Array) -> String:
	var silk := AABB()
	for surface: int in walls.mesh.get_surface_count():
		var box: AABB = _bounds(_in_tank(tank, walls, surface))
		if box.end.y < TankRoom.FLOOR + 0.2:
			silk = box
	if silk.size.x < 1:
		return "No silk at the burrow in %s." % tank.get_parent().name
	for x: int in range(1, 40):
		for z: int in range(1, 60):
			var at := Vector3(silk.position.x + silk.size.x * x / 40, 5.5, silk.position.z + silk.size.z * z / 60)
			var top: float = at.y - _first(bed, at, Vector3.DOWN)
			if top > silk.end.y - 0.005:
				return "%s is %s high through the silk at %s, %s." % [file, top, at, silk.end.y]
	return ""


func _bed(home: Terrarium, id: String, crib: bool) -> String:
	var key: String = "main" if home.species_id == "" else home.species_id
	GameState.tank_substrates[key] = id
	home._show_bed()
	var tank := home.get_node("TankModel") as ModelSlot
	var slot := home.get_node("SubstrateModel") as ModelSlot
	var file: String = "substrate_%s%s.glb" % [id, "_crib" if crib else ""]
	var why: String = _budget(slot, file, 4000, 9 if id == "frontier_moss" else 6)
	if why != "":
		return why
	var drawing := slot._model.find_child("bed", true, false) as MeshInstance3D
	if drawing == null or not drawing.is_visible_in_tree():
		return "Missing bed in " + file
	var floor_mesh := tank.get_node("Art") as MeshInstance3D if crib else tank._model.find_child("substrate", true, false) as MeshInstance3D
	var soil: PackedVector3Array = _in_tank(tank, floor_mesh)
	var bed: PackedVector3Array = _in_tank(tank, drawing)
	var dish: Vector2 = SpiderDish.PLACES[tank.model_path.get_file()].dish
	var door := Rect2(-4.35, -0.2, 2.75, 1.1) if crib else Rect2(-1, -3.25, 1, 2.5)
	var center: Vector3 = (TankRoom.on_the_floor(tank) - tank.position) / (tank.scale * tank.model_scale)
	var contacts: Dictionary[Vector2, bool] = {}
	var low: float = _bounds(bed).position.y
	for i: int in bed.size():
		var p: Vector3 = bed[i]
		var at := Vector2(p.x, p.z)
		var next: Vector3 = bed[i - i % 3 + (i + 1) % 3]
		var edge := Vector2(next.x, next.z)
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(dish, at, edge)
		if near.distance_to(dish) < (SpiderDish.DISH_R if crib else 1.6) or door.has_point(at) or door.has_point(at.lerp(edge, 0.5)):
			return "%s covers the dish or doorway at %s." % [file, at]
		# Flat undersides, and the lowest tip of a whole egg. Its round sides may stand clear.
		var third: Vector3 = bed[i - i % 3 + (i + 2) % 3]
		var flat: bool = absf(p.y - next.y) < EPS and absf(p.y - third.y) < EPS
		if p.y > TankRoom.FLOOR + EPS or contacts.has(at) or not (flat or p.y < low + EPS):
			continue
		contacts[at] = true
		var y: float = 3.05 - _first(soil, Vector3(p.x, 3.05, p.z), Vector3.DOWN)
		if p.y > y + 0.004 or p.y < y - 0.15:
			return "%s misses the soil at %s, ground %s." % [file, p, y]
	if contacts.size() < 10:
		return "Too few points resting on the soil in " + file
	# Hides, plants, stones and the burrow with its doormat stand on the floor.
	var things: PackedVector3Array = _in_tank(tank, tank.get_node("Art/Bed") as MeshInstance3D if crib else tank._model.find_child("decor", true, false) as MeshInstance3D)
	var stones: PackedVector3Array = things.duplicate()
	if crib:
		stones.append_array(_in_tank(tank, tank.get_node("Art") as MeshInstance3D))
	var laid: Array[AABB] = _lumps(bed)
	var lying: Array[AABB] = _lumps(stones)
	if laid.size() < 5 or lying.size() < 3:
		return "Only %d cushions and %d stones with %s." % [laid.size(), lying.size(), file]
	for stone: AABB in lying:
		for lump: AABB in laid:
			if lump.intersects(stone):
				return "%s touches the stone at %s with %s." % [file, stone, lump]
	var walls := home.get_node_or_null("Retreat/Walls") as MeshInstance3D
	if walls != null:
		why = _burrow(file, tank, walls, bed)
		if why != "":
			return why
		things.append_array(_in_tank(tank, walls))
	return _spread(file, soil, things, bed, Vector2(center.x, center.z), 0.01 / (tank.model_scale * tank.scale.y), func(at: Vector2) -> bool:
		return at.distance_to(dish) >= (SpiderDish.DISH_R if crib else 1.6) and not door.has_point(at))


## A bed lies over most of the open floor, and thin under her (one centimeter in the room).
func _spread(file: String, soil: PackedVector3Array, things: PackedVector3Array, bed: PackedVector3Array, center: Vector2, thin: float, open: Callable) -> String:
	var spots: int = 0
	var laid: int = 0
	var under: int = 0
	var reached: int = 0
	for x: int in range(-10, 11):
		for z: int in range(-7, 8):
			var at := Vector2(x, z) * 0.5
			var ground: float = _first(soil, Vector3(at.x, 3.05, at.y), Vector3.DOWN)
			if ground > 0.2 or not open.call(at) or _first(things, Vector3(at.x, 3.05, at.y), Vector3.UP) < 3.0:
				continue
			var top: float = 5.0 - _first(bed, Vector3(at.x, 5.0, at.y), Vector3.DOWN)
			var covered: bool = top > 3.05 - ground
			var near: bool = at.distance_to(center) < 1.5
			spots += 1
			laid += int(covered)
			under += int(near)
			reached += int(near and covered)
			if near and top > TankRoom.FLOOR + thin:
				return "%s is %.2f high under her at %s." % [file, top - TankRoom.FLOOR, at]
	if reached * 2 < under:
		return "%s reaches only %d of %d spots under her." % [file, reached, under]
	return "" if laid * 2 > spots else "%s covers only %d of %d spots on the open floor." % [file, laid, spots]


func test_laid_beds_touch_soil_and_leave_dish_and_door_clear() -> String:
	return FIT.new()._with_dome(func(dome: Node) -> String:
		var homes: Array[Node] = dome.find_children("BasaltThermalVent", "Terrarium", true, false)
		if homes.size() != 1 or not homes[0].has_node("Retreat/Walls"):
			return "No standard tank with a burrow."
		homes.append_array([dome.get_node("Terrarium"), dome.get_node("SentinelTank")])
		for node: Node in homes:
			var home := node as Terrarium
			var crib: bool = home.name == "SentinelTank"
			for id: String in ["frontier_moss", "rust_sand"]:
				var why: String = _bed(home, id, crib)
				if why != "":
					return "%s: %s" % [home.name, why]
		return "")
