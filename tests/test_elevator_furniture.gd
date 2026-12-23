extends RefCounted
## Slice 543: the floors get their furniture, the big pieces are solid, and the hotel's middle is filled.
## The runner gives each run one look; run it with and without cute_look=0.

const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const FLOORS: Array[String] = ["f1", "f2", "f3", "f4", "f5", "top"]
## The brief's list, written out again so a piece dropped from ElevatorFurniture.SOLID is seen.
const WANTED: Array[String] = [
	"seed_trays", "watering_can", "bean_wall", "planter", "front_desk", "hotel_window", "armchair",
	"towel_shelf", "key_cabinet", "trunk_wall", "luggage_desk", "padded_door", "music_stands",
	"instrument_cases", "aerial", "radio_bench", "sunrise_window", "love_seat", "cups", "lamp", "kettle", "bed",
]
const MARKERS: Array[String] = ["Stairs", "Landing", "Tube", "Port", "Gauge", "Plate", "Call"]
## What tests look for by name; no new node may be called this or end in it.
const TAKEN: Array[String] = ["Plate", "Tube", "Port", "Gauge", "Call", "Bell", "Rack", "Card", "Stairs", "Landing"]
## The hotel's ways, from above, (x, z, width, depth) in metres. The way west by the window is centred
## on z -2.4, not -2.2: the older armchair at (-5.6, -1.1) reaches z -1.77, and SETS' places stay.
const LANES: Array[Rect2] = [
	Rect2(-0.6, -4.0, 1.2, 8.0), Rect2(-8.0, 1.9, 8.0, 1.2), Rect2(-8.0, -3.0, 8.0, 1.2), Rect2(1.0, -0.2, 4.0, 2.2),
]
const BODY_M: float = 0.3
const NEAR_M: float = 0.5
const STEP_M: float = 0.1
## A ball of BODY_M here clears the floor and meets anything MIN_H tall.
const FOOT_Y: float = 0.35
const EDGE_M: float = 0.001
const SEED: int = 543
## Pieces a walker may not pass through, by floor.
const WALLS: Dictionary[String, Array] = {"f2": ["front_desk", "armchair", "love_seat"], "top": ["bed", "love_seat"]}


# --- Without a scene ------------------------------------------------------------------------

func _furnished(place: String) -> Node3D:
	var room := Node3D.new()
	ElevatorFurniture.furnish(room, place)
	return room


func _corners(box: Dictionary) -> PackedVector2Array:
	var turn := Basis(Vector3.UP, float(box["turn"]))
	var size: Vector3 = box["size"]
	var corners: PackedVector2Array = []
	for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at: Vector3 = (box["at"] as Vector3) + turn * Vector3(side.x * size.x / 2.0, 0.0, side.y * size.z / 2.0)
		corners.append(Vector2(at.x, at.z))
	return corners


func _covers(box: Dictionary, at: Vector2) -> bool:
	var size: Vector3 = box["size"]
	var mine: Vector3 = Basis(Vector3.UP, float(box["turn"])).inverse() * (Vector3(at.x, 0.0, at.y) - (box["at"] as Vector3))
	return absf(mine.x) < size.x / 2.0 and absf(mine.z) < size.z / 2.0


func _rect(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


## Every cell whose middle must stay free, by a name for the message.
func _kept(place: String) -> Dictionary[String, Vector2i]:
	var area: WalkArea = ElevatorRooms.build(ElevatorRooms.PREFIX + place)
	var cells: Dictionary[String, Vector2i] = {}
	var stations: Dictionary = ElevatorRooms.CELLS[area.id]
	for station: String in stations:
		cells[station] = stations[station]
	cells["spawn"] = area.spawn_cell
	cells["landing"] = ElevatorRooms.gate_cell(area.id)
	for stair: Dictionary in area.stairs:
		cells["stairs " + str(stair["id"])] = stair["cell"]
	var keep: Dictionary = ElevatorFurniture.KEEP_FREE.get(place, {})
	for title: String in keep:
		cells["kept " + title] = keep[title]
	return cells


## Test 3: the boxes are the brief's list, follow their pieces, keep off every cell that is used, and stay in.
func test_the_solid_boxes_are_the_big_pieces_and_keep_off_the_cells() -> String:
	var faults: PackedStringArray = []
	for place: String in FLOORS:
		var room: Node3D = _furnished(place)
		var things: ElevatorFloorProps = room.get_node(^"Furniture")
		var boxes: Array[Dictionary] = ElevatorFurniture.solid(things)
		var again: Array[Dictionary] = ElevatorFurniture.solid(things)
		if boxes != again:
			faults.append("%s: solid() gives other boxes the second time" % place)
		var area: WalkArea = ElevatorRooms.build(ElevatorRooms.PREFIX + place)
		var half: Vector2 = ElevatorFloorProps.SIZES[place] / 2.0
		var room_poly := _rect(Rect2(-half, half * 2.0))
		var wanted: Array[ElevatorFloorProps] = []
		for one: ElevatorFloorProps in things.pieces:
			if one.id in WANTED:
				wanted.append(one)
		if boxes.size() != wanted.size():
			faults.append("%s has %d boxes for %d solid pieces" % [place, boxes.size(), wanted.size()])
		for i: int in mini(boxes.size(), wanted.size()):
			var box: Dictionary = boxes[i]
			var one: ElevatorFloorProps = wanted[i]
			if box["id"] != one.id:
				faults.append("%s box %d is a %s, the piece a %s" % [place, i, box["id"], one.id])
				continue
			var size: Vector3 = box["size"]
			if size.y < ElevatorFurniture.MIN_H or not is_equal_approx((box["at"] as Vector3).y, size.y / 2.0):
				faults.append("%s %s is %.2f m tall from %.2f" % [place, one.id, size.y, (box["at"] as Vector3).y - size.y / 2.0])
			if absf(angle_difference(float(box["turn"]), one.rotation.y)) > 0.001:
				faults.append("%s %s turns %.2f, the piece %.2f" % [place, one.id, box["turn"], one.rotation.y])
			# The piece's own footprint; the box is that, cut at the walls.
			var foot: Vector2 = ElevatorFloorProps.SIZES[one.id]
			var whole := {"at": one.position, "size": Vector3(foot.x, 1.0, foot.y), "turn": one.rotation.y}
			var cut: Array = Geometry2D.intersect_polygons(_corners(whole), room_poly)
			var expected: float = _area(cut[0]) if cut.size() == 1 else -1.0
			var shared: Array = Geometry2D.intersect_polygons(_corners(box), _corners(whole))
			var got: float = _area(shared[0]) if shared.size() == 1 else 0.0
			if absf(got - size.x * size.z) > 0.01 or absf(got - expected) > 0.01:
				faults.append("%s %s's box is not its place: %.2f of %.2f m2" % [place, one.id, got, expected])
			for corner: Vector2 in _corners(box):
				if absf(corner.x) > half.x + EDGE_M or absf(corner.y) > half.y + EDGE_M:
					faults.append("%s %s's box reaches out of the room at %s" % [place, one.id, corner])
					break
		for one: ElevatorFloorProps in things.pieces:
			if one.id not in WANTED and boxes.any(func(box: Dictionary) -> bool: return box["id"] == one.id):
				faults.append("%s %s has a box" % [place, one.id])
		var kept: Dictionary[String, Vector2i] = _kept(place)
		for title: String in kept:
			var middle: Vector3 = area.cell_to_world(kept[title])
			for box: Dictionary in boxes:
				if _covers(box, Vector2(middle.x, middle.z)):
					faults.append("%s %s covers the %s cell" % [place, box["id"], title])
		var spots: Array = (ElevatorFurniture.STOOD.get(place, []) as Array).duplicate()
		for spot: Vector2 in spots:
			for box: Dictionary in boxes:
				if _covers(box, spot) or Geometry2D.is_point_in_polygon(spot, _corners(box)):
					faults.append("%s %s stands where someone will, at %s" % [place, box["id"], spot])
		if place == "f1":
			var trunk := Rect2(ElevatorFurniture.TRUNK_AT - ElevatorFurniture.TRUNK_SIZE / 2.0, ElevatorFurniture.TRUNK_SIZE)
			for box: Dictionary in boxes:
				if not Geometry2D.intersect_polygons(_corners(box), _rect(trunk)).is_empty():
					faults.append("f1 %s is where the trunk will stand" % box["id"])
		room.free()
	return "; ".join(faults)


func _area(poly: PackedVector2Array) -> float:
	var twice: float = 0.0
	for i: int in poly.size():
		twice += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(twice) / 2.0


## Test 5: the hotel's ways, from above.
func test_the_hotel_lanes_are_clear() -> String:
	var room: Node3D = _furnished("f2")
	var faults: PackedStringArray = []
	for box: Dictionary in ElevatorFurniture.solid(room.get_node(^"Furniture")):
		for lane: Rect2 in LANES:
			if not Geometry2D.intersect_polygons(_corners(box), _rect(lane)).is_empty():
				faults.append("%s stands in the way %s" % [box["id"], lane])
	room.free()
	return "; ".join(faults)


## Test 9, and the sitting group's turns: each chair looks at the middle of the rug.
func test_the_rug_lies_flat_and_the_chairs_face_it() -> String:
	var room: Node3D = _furnished("f2")
	var things: ElevatorFloorProps = room.get_node(^"Furniture")
	var rugs: Array[Node] = things.find_children("Rug", "Node3D", false, false)
	var faults: PackedStringArray = []
	if rugs.size() != 1:
		room.free()
		return "f2 has %d rugs" % rugs.size()
	var rug := rugs[0] as Node3D
	if not rug.find_children("*", "CollisionObject3D", true, false).is_empty():
		faults.append("the rug has a body")
	var meshes: Array[Node] = rug.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() < 2:
		faults.append("the rug is one colour")
	var colours: Dictionary[Color, bool] = {}
	for node: Node in meshes:
		var part := node as MeshInstance3D
		var bounds: AABB = rug.transform * part.transform * part.get_aabb()
		if bounds.end.y >= 0.05 or bounds.position.y <= 0.0:
			faults.append("the rug's %s lies from %.3f to %.3f" % [part.name, bounds.position.y, bounds.end.y])
		colours[(part.get_active_material(0) as StandardMaterial3D).albedo_color] = true
	if colours.size() != 2:
		faults.append("the rug has %d colours" % colours.size())
	var middle := Vector2(ElevatorFurniture.RUG_AT.x, ElevatorFurniture.RUG_AT.z)
	for one: ElevatorFloorProps in things.pieces:
		if one.id in ["armchair", "love_seat"] and one.position.x > -5.0 and one.position.z > -0.5:
			var front: Vector3 = one.basis * Vector3.BACK
			var to_rug: Vector2 = (middle - Vector2(one.position.x, one.position.z)).normalized()
			if Vector2(front.x, front.z).dot(to_rug) < 0.95:
				faults.append("the %s at %s does not face the rug" % [one.id, one.position])
	room.free()
	return "; ".join(faults)


## Names: the set's markers are renamed, and nothing new is called what a test looks for.
func test_no_new_name_is_taken() -> String:
	var faults: PackedStringArray = []
	for place: String in FLOORS:
		var room: Node3D = _furnished(place)
		var things: Node = room.get_node(^"Furniture")
		for title: String in MARKERS:
			if things.get_node_or_null(title) != null or things.get_node_or_null("Spot" + title) == null:
				faults.append("%s's %s marker is not renamed" % [place, title])
		for node: Node in things.find_children("*", "", true, false):
			var title: String = node.name
			if title.begins_with("Spot"):
				continue
			for taken: String in TAKEN:
				if title.ends_with(taken):
					faults.append("%s has a node named %s" % [place, title])
		room.free()
	return "; ".join(faults)


# --- In the room ----------------------------------------------------------------------------

func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _scene(area_id: String) -> WalkAreaScene:
	WalkAreaScene.begin(area_id, Transform3D(Basis.IDENTITY, Vector3(7.0, 0.0, 3.0)))
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	_tree().root.add_child(scene)
	return scene


## Builds each room in turn and runs `check` on it; puts back what it changed.
func _in_rooms(ids: Array, check: Callable) -> String:
	var held_areas: Dictionary = GameState.walk_areas
	var held_guest: bool = FarmCommands.guest
	var held_seed: int = GameState.world_seed
	GameState.walk_areas = {}
	FarmCommands.guest = false
	GameState.world_seed = SEED
	var faults: PackedStringArray = []
	for area_id: String in ids:
		var scene: WalkAreaScene = _scene(area_id)
		await _tree().physics_frame
		await _tree().physics_frame
		var found: String = await check.call(scene)
		if found != "":
			faults.append(found)
		scene.free()
	CoopWalkers.forget()
	GameState.walk_areas = held_areas
	FarmCommands.guest = held_guest
	GameState.world_seed = held_seed
	return "; ".join(faults)


func _floor_ids() -> Array:
	return FLOORS.map(func(place: String) -> String: return ElevatorRooms.PREFIX + place)


## Test 1 and 2: one set a floor with every piece, found by `furniture`; none in the lobby and the car;
## the site's things still one of each.
func test_each_floor_has_its_one_set_and_the_site_counts_hold() -> String:
	return await _in_rooms(ElevatorRooms.IDS, func(scene: WalkAreaScene) -> String:
		var area_id: String = scene.area.id
		var place: String = ElevatorRooms.place_of_id(area_id)
		var sets: Array[Node] = scene.find_children("Furniture", "", true, false)
		var furniture: ElevatorFloorProps = scene._elevator.furniture
		if place not in FLOORS:
			return "" if sets.is_empty() and furniture == null else "%s has furniture" % area_id
		if sets.size() != 1 or furniture == null or sets[0] != furniture:
			return "%s has %d sets" % [area_id, sets.size()]
		var rows: Array = ElevatorFloorProps.SETS[place]
		if furniture.pieces.size() != rows.size():
			return "%s has %d pieces, SETS %d" % [area_id, furniture.pieces.size(), rows.size()]
		for row: Array in rows:
			if furniture.piece(row[0]) == null:
				return "%s: furniture.piece(%s) finds nothing" % [area_id, row[0]]
		for title: String in MARKERS:
			if scene.find_children(title, "Node3D", true, false).size() != 1:
				return "%s draws %d %s" % [area_id, scene.find_children(title, "Node3D", true, false).size(), title]
		var bodies: int = furniture.find_children("Solid*", "StaticBody3D", false, false).size()
		if bodies != ElevatorFurniture.solid(furniture).size():
			return "%s has %d solid bodies for %d boxes" % [area_id, bodies, ElevatorFurniture.solid(furniture).size()]
		return "")


## Test 4: a walker of BODY_M, among the real bodies, reaches every station, stairs, landing and kept cell,
## and does not pass through a desk, a chair, a bed or the love seat.
func test_a_walker_reaches_everything_among_the_real_bodies() -> String:
	return await _in_rooms(_floor_ids(), func(scene: WalkAreaScene) -> String:
		var area: WalkArea = scene.area
		var place: String = ElevatorRooms.place_of_id(area.id)
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		var ask := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = BODY_M
		ask.shape = ball
		ask.collision_mask = 1
		ask.exclude = [scene.walker.get_rid()]
		var free_at := func(at: Vector2) -> bool:
			ask.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, FOOT_Y, at.y))
			return space.intersect_shape(ask, 1).is_empty()
		var spawn: Vector3 = area.cell_to_world(area.spawn_cell)
		var start := Vector2i(roundi(spawn.x / STEP_M), roundi(spawn.z / STEP_M))
		if not free_at.call(Vector2(start) * STEP_M):
			return "%s: the spawn is inside something" % area.id
		var seen: Dictionary[Vector2i, bool] = {start: true}
		var open: Array[Vector2i] = [start]
		while not open.is_empty():
			var at: Vector2i = open.pop_back()
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next: Vector2i = at + way
				if not seen.has(next) and free_at.call(Vector2(next) * STEP_M):
					seen[next] = true
					open.append(next)
		var faults: PackedStringArray = []
		# Whoever arrives, wakes or is sent back stands on a cell's middle, as large as a walker is.
		var body := PhysicsShapeQueryParameters3D.new()
		body.shape = Walker.capsule()
		body.collision_mask = scene.walker.collision_mask
		body.exclude = [scene.walker.get_rid()]
		var arrivals: Dictionary[String, Vector2i] = {"spawn": area.spawn_cell, "landing": ElevatorRooms.gate_cell(area.id), "stairs": area.stairs[0]["cell"]}
		# The way out of the car as the game itself gives it.
		for way: Dictionary in ElevatorCar.ways({"stage": "counted", "stops": ElevatorCase.clean()["stops"], "car": {"from": place, "to": place, "left": 0.0}}, ElevatorRooms.CAR_ID, 1.0):
			arrivals["car door to " + str(way["to_area"])] = way["to_cell"]
		if not arrivals.has("car door to " + area.id):
			return "%s: nobody can step out of the car here" % area.id
		for title: String in arrivals:
			# A little off the floor, which is a body too.
			body.transform = Transform3D(Basis.IDENTITY, area.cell_to_world(arrivals[title]) + Vector3.UP * (Walker.TALL_M / 2.0 + 0.02))
			if not space.intersect_shape(body, 1).is_empty():
				faults.append("%s: whoever comes in at the %s is inside something" % [area.id, title])
		var kept: Dictionary[String, Vector2i] = _kept(place)
		for title: String in kept:
			var middle: Vector3 = area.cell_to_world(kept[title])
			var near: bool = false
			var reach: int = ceili(NEAR_M / STEP_M)
			var centre := Vector2i(roundi(middle.x / STEP_M), roundi(middle.z / STEP_M))
			for x: int in range(-reach, reach + 1):
				for z: int in range(-reach, reach + 1):
					if seen.has(centre + Vector2i(x, z)) and Vector2(x, z).length() * STEP_M <= NEAR_M:
						near = true
			if not near:
				faults.append("%s: the %s cell cannot be walked to" % [area.id, title])
		for one: ElevatorFloorProps in scene._elevator.furniture.pieces:
			if one.id in (WALLS.get(place, []) as Array):
				var inside := Vector2(one.position.x, one.position.z)
				if free_at.call(inside) or seen.has(Vector2i((inside / STEP_M).round())):
					faults.append("%s: a walker goes through the %s at %s" % [area.id, one.id, inside])
		return "; ".join(faults))


## Test 6: E and a mouse click at every station still give that station, furniture and all.
func test_e_and_a_click_reach_every_station() -> String:
	return await _in_rooms(_floor_ids(), func(scene: WalkAreaScene) -> String:
		var area: WalkArea = scene.area
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		scene.camera.global_position = scene.camera._desired_position()
		var stations: Dictionary = ElevatorRooms.CELLS[area.id]
		for station: String in stations:
			scene.walker.position = area.cell_to_world(stations[station])
			scene.use_nearest()
			if scene._hint.text != ElevatorRoom.say(station):
				return "%s: E at the %s says '%s'" % [area.id, station, scene._hint.text]
			var click: Clickable = scene._interactions["elevator:" + station][1]
			var pixel: Vector2 = scene.camera.unproject_position(click.global_position)
			var from: Vector3 = scene.camera.project_ray_origin(pixel)
			var to: Vector3 = from + scene.camera.project_ray_normal(pixel) * scene.camera.far
			# As the viewport picks: every layer, areas too, and what is not ray pickable is passed.
			var ray := PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF)
			ray.collide_with_areas = true
			var hit: Object = null
			var passed: Array[RID] = []
			for _try: int in 64:
				ray.exclude = passed
				hit = space.intersect_ray(ray).get("collider")
				if hit is CollisionObject3D and not (hit as CollisionObject3D).input_ray_pickable:
					passed.append((hit as CollisionObject3D).get_rid())
					continue
				break
			if hit != click:
				return "%s: a click at the %s finds %s" % [area.id, station, (hit as Node).name if hit is Node else "nothing"]
			scene._hint.text = ""
			click.clicked.emit()
			if scene._hint.text != ElevatorRoom.say(station):
				return "%s: a click at the %s says '%s'" % [area.id, station, scene._hint.text]
		return "")


func _count(scene: Node) -> int:
	return scene.find_children("*", "", true, false).size()


## Test 7: leave and come back, and change the look in the room: the same tree, and nothing left behind.
func test_a_room_built_again_is_the_same() -> String:
	var counts: Array[int] = []
	var was: int = CuteLook._forced
	var looks: Array[int] = [was, 0 if CuteLook.enabled() else 1, was]
	var faults: PackedStringArray = []
	for look: int in looks:
		if look != CuteLook._forced:
			CuteLook._forced = look
			LookHelper.forget_models()
		for _twice: int in 2:
			var found: String = await _in_rooms(["elevator_f2", "elevator_f3", "elevator_top"], func(scene: WalkAreaScene) -> String:
				counts.append(_count(scene))
				if scene.find_children("Furniture", "", true, false).size() > 1 or scene.find_children("CaseTenant", "", true, false).size() > 1:
					return "%s has two sets" % scene.area.id
				return "")
			if found != "":
				faults.append(found)
			if not _tree().root.find_children("Furniture", "", true, false).is_empty() or not _tree().root.find_children("CaseTenant", "", true, false).is_empty():
				faults.append("furniture is left in the tree after leaving")
	if CuteLook._forced != was:
		CuteLook._forced = was
		LookHelper.forget_models()
	# Three rooms a build: the same look twice running, and the first look again after the other.
	for i: int in 3:
		if counts[i] != counts[3 + i] or counts[i] != counts[12 + i] or counts[i] != counts[15 + i] or counts[6 + i] != counts[9 + i]:
			faults.append("room %d has %s nodes over the builds" % [i, [counts[i], counts[3 + i], counts[6 + i], counts[9 + i], counts[12 + i], counts[15 + i]]])
	return "; ".join(faults)


## Test 8: the sign and the jar say what the data says, and Mrs. Bell is at home in her case.
func test_the_words_come_from_the_data_and_mrs_bell_is_in_her_case() -> String:
	return await _in_rooms(["elevator_f2", "elevator_f3", "elevator_top"], func(scene: WalkAreaScene) -> String:
		var furniture: ElevatorFloorProps = scene._elevator.furniture
		var place: String = furniture.id
		var keys: Dictionary[String, String] = {"f2": "hotel_sign", "f3": "tips_jar"}
		if keys.has(place):
			var key: String = ElevatorFurniture.SIGN_KEY if place == "f2" else ElevatorFurniture.TIPS_KEY
			var said: String = str(DataManager.get_value(ElevatorCase.TABLE, "site/" + key, ""))
			var labels: Array[Node] = furniture.piece(keys[place]).find_children("*", "Label3D", true, false)
			if said == "" or labels.size() != 1 or (labels[0] as Label3D).text != said:
				return "%s's words are not the data's '%s'" % [place, said]
		var tenants: Array[Node] = scene.find_children("CaseTenant", "", true, false)
		if place != "f3":
			return "" if tenants.is_empty() else "%s has Mrs. Bell" % place
		if tenants.size() != 1 or not tenants[0] is MrsBell:
			return "f3 has %d Mrs. Bells" % tenants.size()
		var her := tenants[0] as MrsBell
		var case_piece: ElevatorFloorProps = furniture.piece("bell_case")
		if her.get_parent().name != "Soil" or her.get_parent().get_parent() != case_piece:
			return "Mrs. Bell is not on the soil of her case"
		if (her.global_basis * Vector3.FORWARD).dot(case_piece.global_basis * Vector3.BACK) < 0.99:
			return "Mrs. Bell has her back to the room"
		if her.pose_id != "bark" or case_piece.opened != 0.0:
			return "Mrs. Bell is '%s' with the lid at %.2f" % [her.pose_id, case_piece.opened]
		if not her.find_children("*", "Label3D", true, false).is_empty():
			return "Mrs. Bell has a name tag"
		return "")
