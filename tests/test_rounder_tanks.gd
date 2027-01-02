extends RefCounted
## The tarantulas' homes (tools/voxgen/homes1246.py), measured in each home's own voxels: the shape and the
## inside come from the species' own data, and what stands in them keeps clear of her, her dish and her bed.
const CUTE := "res://assets/voxels_cute/"
const FIT := preload("res://tests/test_tarantula_fit.gd")
const EPS: float = 0.002  # Imported positions are compressed.
const PARTS: Array[String] = ["decor", "frame", "glass", "hide", "lamp", "plants", "substrate"]


## Every kind's own home, furnished but in no scene.
func _home(id: String) -> ModelSlot:
	var tank := ModelSlot.new()
	tank.model_scale = 0.1
	TankRoom.furnish(tank, id)
	return tank


func _faces(tank: ModelSlot, parts: Array[String]) -> PackedVector3Array:
	var out := PackedVector3Array()
	for part: String in parts:
		var piece := tank._model.find_child(part, true, false) as MeshInstance3D
		if piece != null:
			out.append_array(piece.transform * piece.mesh.get_faces())
	return out


func _species() -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in DataManager.get_records(GameState.SPECIES_TABLE):
		out.append(str(row["id"]))
	return out


## Checks one home of each drawing, and says which one failed.
func _each(look: Callable) -> String:
	var seen: Dictionary[String, bool] = {}
	for id: String in _species():
		var tank: ModelSlot = _home(id)
		var why: String = ""
		if not seen.has(tank.model_path):
			seen[tank.model_path] = true
			why = look.call(tank, id)
		var file: String = tank.model_path.get_file()
		tank.free()
		if why != "":
			return "%s (%s): %s" % [file, id, why]
	return "" if seen.size() >= 6 else "Only %d kinds of home." % seen.size()


func test_the_home_follows_how_she_lives_and_her_air() -> String:
	var shapes: Dictionary[TankRoom.Habit, String] = { TankRoom.Habit.GROUND: "ground", TankRoom.Habit.BURROW: "burrow", TankRoom.Habit.TREE: "tree" }
	var airs: Dictionary[String, bool] = {}
	for row: Dictionary in DataManager.get_records(GameState.SPECIES_TABLE):
		var id: String = str(row["id"])
		var cold: bool = float(row["ideal_temp_c"]) <= SpiderCare.num("cold_to_c")
		var dry: bool = float(row["ideal_humidity_pct"]) <= SpiderCare.num("dry_to_pct")
		var air: String = "frost" if cold else "desert" if dry else "jungle"
		airs[air] = true
		var tank: ModelSlot = _home(id)
		var file: String = tank.model_path.get_file()
		var deep: bool = TankRoom.is_deep(tank)
		tank.free()
		if file != "home_%s_%s.glb" % [shapes[TankRoom.habit_of(id)], air]:
			return "%s lives in %s." % [id, file]
		if deep != (TankRoom.habit_of(id) == TankRoom.Habit.BURROW):
			return "%s: deep soil %s." % [id, deep]
	return "" if airs.size() == 3 else "Only these airs: %s" % [airs.keys()]


## All nine, the ones no animal has yet too: a new kind needs only its data.
func test_every_home_is_drawn_with_the_same_parts() -> String:
	for shape: String in TankRoom.SHAPES.values():
		for air: String in ["desert", "jungle", "frost"]:
			var tank := ModelSlot.new()
			tank.swap_model(TankRoom.HOME % [shape, air])
			var file: String = "home_%s_%s.glb" % [shape, air]
			var why: String = _budget(tank, file, 14000, 11)
			for part: String in PARTS:
				if why == "" and tank._model.find_child(part, true, false) == null:
					why = "%s has no %s." % [file, part]
			tank.free()
			if why != "":
				return why
	return ""


func test_soil_under_feet_and_along_the_roach_way() -> String:
	return _each(func(tank: ModelSlot, id: String) -> String:
		var soil: PackedVector3Array = _faces(tank, ["substrate", "hide"])
		var deep: bool = TankRoom.is_deep(tank)
		var floor_at: float = TankRoom.FLOOR_DEEP if deep else TankRoom.FLOOR
		var span: float = TankRoom.room(tank, id) / (TankRoom.SPANS * TankRoom.SPARE)
		var spots: Array[Vector3] = []
		var habit: TankRoom.Habit = TankRoom.habit_of(id)
		for part: SpiderHabits.Part in SpiderHabits.Part.values():
			if habit == TankRoom.Habit.GROUND or habit == TankRoom.Habit.BURROW and part == SpiderHabits.Part.DAY:
				spots.append(SpiderHabits.place(tank, id, span, Rect2(), part) / (tank.scale * tank.model_scale))
		var aside: Vector3 = SpiderHabits.right_of_burrow(tank) if deep else TankRoom.corner(tank, span)
		spots.append(aside / (tank.scale * tank.model_scale))
		var dish := SpiderDish.new()
		dish._spot = SpiderDish.PLACE_DEEP if deep else SpiderDish.PLACE
		# Where she climbs or digs, a live roach only goes the first bit (SHORT_WAY).
		var far: float = 1.0 if habit == TankRoom.Habit.GROUND else SpiderDish.SHORT_WAY
		for i: int in 65:
			var way: Vector2 = dish._on_way(far * i / 64.0)
			spots.append(Vector3(way.x, floor_at, way.y))
		dish._bowl.free()
		dish._water.free()
		dish.free()
		for at: Vector3 in spots:
			var gap: float = _first(soil, at + Vector3.UP, Vector3.DOWN) - 1.0
			if gap < -0.06 or gap > 0.15 + EPS:
				return "The soil is %s under her or the roach at %s." % [gap, at]
		return "")


## She is in the bedroom by day and half out at night, so the way between them must be dug.
func test_the_tunnel_is_open_from_the_mouth_to_the_bedroom() -> String:
	var checked: Array[int] = [0]
	var why: String = _each(func(tank: ModelSlot, _id: String) -> String:
		if not TankRoom.is_deep(tank):
			return ""
		checked[0] += 1
		var things: PackedVector3Array = _faces(tank, ["substrate", "hide", "decor", "plants"])
		var way: Array[Vector3] = [TankRoom.BURROW_BED]
		way.append_array(TankRoom.BURROW_WAY)
		way.append(TankRoom.BURROW_MOUTH)
		for i: int in way.size() - 1:
			for high: float in [0.5, 1.0, 1.6]:
				var from: Vector3 = way[i] + Vector3.UP * high
				var to: Vector3 = way[i + 1] + Vector3.UP * high
				if _first(things, from, from.direction_to(to)) < from.distance_to(to):
					return "Something is in the tunnel between %s and %s." % [from, to]
		# The glass shows all of it.
		if _first(things, TankRoom.BURROW_BED + Vector3.UP, Vector3.BACK) != INF:
			return "The bedroom is not open to the glass."
		return "")
	return why if why != "" or checked[0] == 2 else "Measured %d burrows." % checked[0]


## Her body by day, as it stands in the dome: beside the hide, not in it.
func test_standard_tanks_in_the_full_dome() -> String:
	return FIT.new()._with_dome(func(dome: Node) -> String:
		var count: int = 0
		for node: Node in dome.find_children("TankModel", "ModelSlot", true, false):
			var slot := node as ModelSlot
			var why: String = _budget(slot, slot.model_path.get_file(), 14000, 11)
			if why == "":
				why = _daylight(slot)
			if why != "":
				return why
			count += 1
		return "" if count >= 14 else "Only %d homes in the full dome." % count)


func _daylight(tank: ModelSlot) -> String:
	var home := tank.get_parent() as Terrarium
	if home == null or home._habits == null or home._habits._habit != TankRoom.Habit.GROUND:
		return ""
	var hide_end: float = -INF
	for p: Vector3 in _in_tank(tank, tank._model.find_child("hide", true, false) as MeshInstance3D):
		hide_end = maxf(hide_end, p.x)
	var habits: SpiderHabits = home._habits
	var day: Vector3 = habits._goal(SpiderHabits.Part.DAY)
	var turn: float = home._content_turn - home._habit_turn + habits._goal_turn(SpiderHabits.Part.DAY)
	var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), day) * home._model.transform
	var data: Array = (home._model as PlushSpider).build().mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	for i: int in points.size():
		if bones[i * 4] < PlushLooks.PALP and (pose * points[i]).x <= tank.position.x + hide_end * tank.scale.x * tank.model_scale:
			return "Body in the hide at %s." % home.name
	return ""


## The foot of the bowl is on the soil in every home, and nothing else stands in the dish's place.
func test_the_dish_stands_on_the_soil() -> String:
	return FIT.new()._with_dome(func(dome: Node) -> String:
		var count: int = 0
		for node: Node in dome.find_children("SpiderDish", "", true, false):
			var dish := node as SpiderDish
			var tank: ModelSlot = dish._glass
			if not tank.model_path.get_file().begins_with("home_"):
				continue
			var home: String = tank.get_parent().name
			var soil: PackedVector3Array = _in_tank(tank, tank._model.find_child("substrate", true, false) as MeshInstance3D)
			var bowl: PackedVector3Array = _in_tank(tank, dish._bowl.get_node("Stone") as MeshInstance3D)
			var low: float = _bounds(bowl).position.y
			var feet: int = 0
			for p: Vector3 in bowl:
				if p.y > low + EPS:
					continue
				feet += 1
				var gap: float = _first(soil, p + Vector3.UP, Vector3.DOWN) - 1.0
				if gap > 0.15 + EPS or gap < -0.3:
					return "The bowl in %s stands %s above the soil at %s." % [home, gap, p]
			if feet < 32:
				return "No foot under the bowl in " + home
			# The flat web round a burrow's mouth may lie under the bowl.
			var web: float = low + (0.25 if TankRoom.is_deep(tank) else -INF)
			for part: String in ["hide", "decor", "plants"]:
				for p: Vector3 in _in_tank(tank, tank._model.find_child(part, true, false) as MeshInstance3D):
					if (part != "hide" or p.y > web) and p.y < low + SpiderDish.DISH_H + 0.5 and Vector2(p.x, p.z).distance_to((dish._spot as Dictionary)["dish"]) < SpiderDish.DISH_R:
						return "The %s of %s reach into the dish at %s." % [part, home, p]
			dish._show_level(0.0)
			if dish._water.visible:
				return "Live water in the dry dish in " + home
			count += 1
		return "" if count >= 13 else "Only %d bowls." % count)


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


## In the home's own voxels, turned as it is in the room.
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


func _bed(home: Terrarium, id: String) -> String:
	var key: String = "main" if home.species_id == "" else home.species_id
	GameState.tank_substrates[key] = id
	home._show_bed()
	var tank := home.get_node("TankModel") as ModelSlot
	var slot := home.get_node("SubstrateModel") as ModelSlot
	var deep: bool = TankRoom.is_deep(tank)
	var floor_at: float = TankRoom.FLOOR_DEEP if deep else TankRoom.FLOOR
	var file: String = "substrate_%s%s.glb" % [id, "_burrow" if deep else ""]
	var why: String = _budget(slot, file, 4000, 9 if id == "frontier_moss" else 6)
	if why != "":
		return why
	var drawing := slot._model.find_child("bed", true, false) as MeshInstance3D
	if drawing == null or not drawing.is_visible_in_tree():
		return "Missing bed in " + file
	var soil: PackedVector3Array = _in_tank(tank, tank._model.find_child("substrate", true, false) as MeshInstance3D)
	var bed: PackedVector3Array = _in_tank(tank, drawing)
	var dish: Vector2 = (SpiderDish.PLACE_DEEP if deep else SpiderDish.PLACE)["dish"]
	# The mouth of the burrow, from the middle of the hole to its edges.
	var mouth := Rect2(-2.9, -0.2, 3.0, 4.2) if deep else Rect2()
	var center: Vector3 = (SpiderHabits.right_of_burrow(tank) if deep else TankRoom.on_the_floor(tank)) - tank.position
	center /= tank.scale * tank.model_scale
	var contacts: Dictionary[Vector2, bool] = {}
	var low: float = _bounds(bed).position.y
	for i: int in bed.size():
		var p: Vector3 = bed[i]
		var at := Vector2(p.x, p.z)
		var next: Vector3 = bed[i - i % 3 + (i + 1) % 3]
		var edge := Vector2(next.x, next.z)
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(dish, at, edge)
		if near.distance_to(dish) < SpiderDish.DISH_R or mouth.has_point(at) or mouth.has_point(at.lerp(edge, 0.5)):
			return "%s covers the dish or the burrow's mouth at %s." % [file, at]
		# Flat undersides, and the lowest tip of a whole egg. Its round sides may stand clear.
		var third: Vector3 = bed[i - i % 3 + (i + 2) % 3]
		var flat: bool = absf(p.y - next.y) < EPS and absf(p.y - third.y) < EPS
		if p.y > floor_at + EPS or contacts.has(at) or not (flat or p.y < low + EPS):
			continue
		contacts[at] = true
		var y: float = floor_at + 0.1 - _first(soil, Vector3(p.x, floor_at + 0.1, p.z), Vector3.DOWN)
		if p.y > y + 0.01 or p.y < y - 0.2:
			return "%s misses the soil at %s, ground %s." % [file, p, y]
	if contacts.size() < 10:
		return "Too few points resting on the soil in " + file
	var things := PackedVector3Array()
	for part: String in ["hide", "decor"]:
		things.append_array(_in_tank(tank, tank._model.find_child(part, true, false) as MeshInstance3D))
	return _spread(file, soil, things, bed, center, floor_at, 0.01 / (tank.model_scale * tank.scale.y), func(at: Vector2) -> bool:
		return at.distance_to(dish) >= SpiderDish.DISH_R and not mouth.has_point(at))


## A bed lies over most of the open floor, and thin under her (one centimeter in the room).
func _spread(file: String, soil: PackedVector3Array, things: PackedVector3Array, bed: PackedVector3Array, center: Vector3, floor_at: float, thin: float, open: Callable) -> String:
	var spots: int = 0
	var laid: int = 0
	var under: int = 0
	var reached: int = 0
	for x: int in range(-10, 11):
		for z: int in range(-7, 8):
			var at := Vector2(x, z) * 0.5
			var ground: float = _first(soil, Vector3(at.x, floor_at + 0.05, at.y), Vector3.DOWN)
			if ground > 0.2 or not open.call(at) or _first(things, Vector3(at.x, floor_at + 0.05, at.y), Vector3.UP) < 3.0:
				continue
			var top: float = floor_at + 2.0 - _first(bed, Vector3(at.x, floor_at + 2.0, at.y), Vector3.DOWN)
			var covered: bool = top > floor_at + 0.05 - ground
			var near: bool = at.distance_to(Vector2(center.x, center.z)) < 1.5
			spots += 1
			laid += int(covered)
			under += int(near)
			reached += int(near and covered)
			if near and top > floor_at + thin:
				return "%s is %.2f high under her at %s." % [file, top - floor_at, at]
	if reached * 2 < under:
		return "%s reaches only %d of %d spots under her." % [file, reached, under]
	return "" if laid * 2 > spots else "%s covers only %d of %d spots on the open floor." % [file, laid, spots]


func test_laid_beds_touch_soil_and_leave_dish_and_burrow_clear() -> String:
	return FIT.new()._with_dome(func(dome: Node) -> String:
		var homes: Array[Node] = dome.find_children("BasaltThermalVent", "Terrarium", true, false)
		if homes.size() != 1:
			return "No second burrower."
		homes.append_array([dome.get_node("Terrarium"), dome.get_node("SentinelTank"), dome.get_node("CrystalWeaverTank")])
		for node: Node in homes:
			for id: String in ["frontier_moss", "rust_sand"]:
				var why: String = _bed(node as Terrarium, id)
				if why != "":
					return "%s: %s" % [node.name, why]
		return "")
