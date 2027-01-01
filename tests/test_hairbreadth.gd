extends RefCounted
## Slice 1015: the brick town behind the pump house.

const H := preload("res://scripts/world/hairbreadth.gd")
const Pace := preload("res://tests/helpers/room_pace.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const Claim := preload("res://tests/test_claim_case.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID


func test_the_town_and_its_gate_are_sound() -> String:
	var town: WalkArea = WalkArea.get_area(H.ID)
	if town == null or town.problem() != "" or WalkArea.get_area(AquiferCrawl.ID).problem() != "":
		return "The plan: %s" % (town.problem() if town else "missing")
	var gate: Dictionary = SideRooms.door(H.GATE)
	if gate.is_empty() or SideRooms.problem(gate) != "":
		return "The gate: " + SideRooms.problem(gate)
	if not SideRooms.is_open_from(gate, AquiferCrawl.ID, GameState) or not SideRooms.is_open_from(gate, H.ID, GameState):
		return "The gate has to be open from both ends."
	var spots: Array = town.targets().filter(func(target: Array) -> bool: return target[0] == "hairbreadth")
	return "" if spots.size() == H.CELLS.size() else "%d spots to use." % spots.size()


func test_every_spot_can_be_walked_to_and_clicked() -> String:
	var yard := Yard.new()
	return await yard._held(_walk.bind(yard))


func _walk(yard: RefCounted) -> String:
	var why: String = ""
	var crawl: WalkAreaScene = yard._scene(AquiferCrawl.ID, H.ARCH)
	await yard._physics()
	if crawl.nearest_target().call != crawl._interactions["door:" + H.GATE][0]:
		why = "At the arch the game offers: %s." % crawl.nearest_target().get("hint")
	if not yard._gets_to(yard._flood(crawl, yard._flat(crawl.area.cell_to_world(H.ARCH_LAND)), 0.3), crawl.area.cell_to_world(H.ARCH), 0.3):
		why = "Nobody can walk up to the arch."
	for row: Dictionary in crawl.area.nodes:
		for cell: Vector2i in [H.ARCH, H.ARCH_LAND]:
			if (cell - row.cell).length_squared() <= 2:
				why = "The arch or its landing crowds %s." % row.id
	var daily: Array = DripMarbles.SITES[DripMarbles.AREAS.find(AquiferCrawl.ID)].keys() + CaveSieve.WEST + CaveSieve.EAST + [CaveSieve.NORTH]
	if H.ARCH in daily or H.ARCH_LAND in daily:
		why = "The arch takes the place of a drip bowl or a grit pile."
	crawl.free()
	if why != "":
		return why
	var town: WalkAreaScene = yard._scene(H.ID)
	await yard._physics()
	var seen: Dictionary = yard._flood(town, yard._flat(town.walker.position), 0.3)
	var spots: Dictionary = {H.INSIDE: "door:" + H.GATE}
	for spot: String in H.CELLS:
		spots[H.CELLS[spot]] = "hairbreadth:" + spot
	for row: Dictionary in town.area.nodes:
		spots[row.cell] = "deposit:" + row.id
	var to_camera: Vector3 = town.camera.global_basis.z
	for cell: Vector2i in spots:
		var at: Vector3 = town.area.cell_to_world(cell)
		var use: Array = town._interactions[spots[cell]]
		# The people are solid, so a visitor stands beside them.
		town.walker.position = at + (Vector3(0, 0, 0.9) if spots[cell].trim_prefix("hairbreadth:") in H.PEOPLE else Vector3.ZERO)
		if not yard._gets_to(seen, town.walker.position, 0.25) or town.nearest_target().get("call") != use[0]:
			why = "%s can't be reached; the game offers %s." % [spots[cell], town.nearest_target().get("hint")]
		if spots[cell].begins_with("door:"):
			continue
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6 + to_camera * 40, at + Vector3.UP * 0.6, 8)
		ray.collide_with_areas = true
		if town.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != use[1]:
			why = "The mouse misses %s." % spots[cell]
	for y: int in town.area.height():
		for x: int in town.area.width():
			if town.area.char_at(Vector2i(x, y)) == WalkArea.FLOOR and not yard._gets_to(seen, town.area.cell_to_world(Vector2i(x, y)), 0.95):
				why = "The floor at %s is cut off." % Vector2i(x, y)
	town.free()
	return why


func test_no_building_hides_a_player() -> String:
	return await Yard.new()._held(func() -> String:
		var town: WalkAreaScene = Yard.new()._scene(H.ID)
		var area: WalkArea = town.area
		var form: TriangleMesh = (town._root.find_child("Solid", true, false) as MeshInstance3D).mesh.generate_triangle_mesh()
		var to_camera: Vector3 = town.camera.global_basis.z.normalized()
		town.free()
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				for up: float in [0.9, 1.5]:
					if area.char_at(cell) == WalkArea.FLOOR and not form.intersect_ray(area.cell_to_world(cell) + Vector3.UP * up, to_camera).is_empty():
						return "Something hides a player at %s." % cell
		return "")


func test_the_town_costs_no_more_than_it_may() -> String:
	var yard := Yard.new()
	return await yard._held(func() -> String:
		var town: WalkAreaScene = yard._scene(H.ID)
		var faces: int = 0
		for part: MeshInstance3D in town._root.find_children("*", "MeshInstance3D", true, false):
			faces += part.mesh.get_faces().size() / 3
		var lights: Array[Node] = town._root.find_children("*", "Light3D", true, false)
		var shadows: int = lights.filter(func(light: Light3D) -> bool: return light.shadow_enabled).size()
		town.free()
		if faces > 60000 or lights.size() > 4 or shadows > 1:
			return "%d triangles, %d lights, %d with shadows." % [faces, lights.size(), shadows]
		return Pace.problem(H.ID, yard._load_us))


func test_the_town_is_the_same_on_every_visit() -> String:
	var yard := Yard.new()
	return await yard._held(func() -> String:
		var drawn: Array = []
		for visit: int in 2:
			Pace.forget()
			var town: WalkAreaScene = yard._scene(H.ID)
			drawn.append((town._root.find_child("Solid", true, false) as MeshInstance3D).mesh.surface_get_arrays(0))
			town.free()
		return "" if drawn[0] == drawn[1] else "The town was built differently the second time.")


## Everything that stands there after both quests and with half a tower. Only what changed is drawn anew.
func test_a_later_visit_draws_nothing_again() -> String:
	var yard := Yard.new()
	return await yard._held(func() -> String:
		var quests: Array[String] = [BrickRowQuest.ID, PictureWallQuest.ID]
		var was: Array = [GameState.walk_areas.duplicate(true), GameState.side_state.duplicate(true)]
		for id: String in quests:
			GameState.side_state[id].merge({"stage": "kept", "pick": ""}, true)
		var drawn: Array = []
		for laid: int in [20, 20, 21]:
			GameState.walk_areas.get_or_add(H.ID, {})["tower"] = {"laid": laid, "day": 1, "today": 0}
			var town: WalkAreaScene = yard._scene(H.ID)
			var seen: Dictionary[String, Mesh] = {}
			var room: Node = town._root.get_node(^"Hairbreadth")
			for part: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
				seen["%d %s" % [seen.size(), part.name if not part.name.begins_with("@") else &"Brick"]] = part.mesh
			drawn.append(seen)
			town.free()
		GameState.walk_areas = was[0]
		for id: String in quests:
			GameState.side_state[id] = was[1][id]
		if drawn[0].size() < 40:
			return "Only %d parts were looked at." % drawn[0].size()
		for visit: int in [1, 2]:
			for part: String in drawn[0]:
				var anew: bool = drawn[visit].get(part) != drawn[0][part]
				if anew != (visit == 2 and part.ends_with(" Tower")):
					return "Visit %d, %s: drawn again is %s." % [visit + 1, part, anew]
		return "")


func test_loose_bricks_can_be_taken_and_come_back() -> String:
	return Claim.new()._with_farm(_take)


func _take(farm: Farm, _walkers: Node) -> String:
	GameClock.elapsed_days = 3
	for row: Dictionary in WalkArea.get_area(H.ID).nodes:
		var had: int = farm.colony_item_count(H.BRICK)
		var xp: int = farm.skill_xp("scavenging", HOST)
		GameClock.elapsed_days = 3
		if farm.walk_mine_node(H.ID, row.id, HOST) != "" or farm.colony_item_count(H.BRICK) != had + int(row.count):
			return "Taking %s gave %d bricks." % [row.id, farm.colony_item_count(H.BRICK) - had]
		if farm.skill_xp("scavenging", HOST) <= xp or farm.skill_xp("hand_mining", HOST) != 0:
			return "Wrong XP for " + row.id
		if farm.walk_mine_node(H.ID, row.id, HOST) == "":
			return "Took %s twice in one day." % row.id
		GameClock.elapsed_days = 2 + int(row.respawn_days)
		if int(row.respawn_days) > 1 and farm.walk_mine_node(H.ID, row.id, HOST) == "":
			return "%s came back early." % row.id
		GameClock.elapsed_days = 3 + int(row.respawn_days)
		if farm.walk_mine_node(H.ID, row.id, HOST) != "":
			return "%s did not come back." % row.id
	var saved: Dictionary = farm.farm_to_dict()
	var bricks: int = farm.colony_item_count(H.BRICK)
	if farm.farm_from_dict(saved) != "" or farm.colony_item_count(H.BRICK) != bricks:
		return "The bricks were not saved."
	saved.walk_areas.erase(H.ID)
	return "" if farm.farm_from_dict(saved) == "" else "A save from before the town would not load."


func test_taken_bricks_leave_an_empty_spot() -> String:
	var held := SaveGame.snapshot()
	var yard := Yard.new()
	var why: String = await yard._held(func() -> String:
		var town: WalkAreaScene = yard._scene(H.ID)
		var wrong: String = ""
		for row: Dictionary in town.area.nodes:
			town.state.node_taken_days.erase(row.id)
		GameState.save_walk_area(H.ID, town.state)
		for row: Dictionary in town.area.nodes:
			var click: Clickable = town.deposit_clicks[row.id]
			town.walker.position = town.area.cell_to_world(row.cell)
			var hint: String = "[%s] Pick up %s" % [Controls.prompt(&"interact"), row.display_name.to_lower()]
			if town.nearest_target().get("hint") != hint or not click.get_node("Plant").is_visible_in_tree() or click.get_node("Sprout").visible:
				wrong = "%s: %s" % [row.id, town.nearest_target().get("hint")]
			town.state.node_taken_days[row.id] = floori(GameClock.elapsed_days)
			GameState.save_walk_area(H.ID, town.state)
			if click.enabled or click.get_node("Plant").visible or not click.get_node("Sprout").visible:
				wrong = row.id + " still looks full after it was taken."
		town.free()
		return wrong)
	SaveGame.restore(held)
	return why


## A still drawing shares the corners of its bricks and leaves out what looks away. Everything else has to come out as in a
## plain drawing, in the same order, because the later of two faces in the same place is the one that shows.
func test_a_still_drawing_shows_what_a_plain_one_does() -> String:
	var faces: Array[Array] = []
	var edges: Array[Array] = []
	for still: bool in [false, true]:
		var art := HairbreadthArt.new()
		art.still = still
		for half: int in 2:
			art.house(Vector3(half * 5, 0, 0), 2.4, 2.0, 6, HairbreadthArt.CREAM, HairbreadthArt.SAGE, [] as Array[Rect2])
			art.tree(Vector3(half * 5 + 2, 0, 1))
			art.kiln(Vector3(half * 5, 0, 4))
			art.bench(Vector3(half * 5, 0, 7), 30.0, HairbreadthArt.SAGE)
		var mesh: ArrayMesh = art.mesh()
		var seen: Array = []
		var edge: Array = []
		for surface: int in mesh.get_surface_count():
			var rows: Array = mesh.surface_get_arrays(surface)
			var at: PackedVector3Array = rows[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = rows[Mesh.ARRAY_INDEX]
			for i: int in range(0, order.size(), 3):
				var out: Vector3 = (at[order[i + 2]] - at[order[i]]).cross(at[order[i + 1]] - at[order[i]])
				if out.dot(HairbreadthArt.to_camera()) <= 0.0:
					if still:
						return "Face %d of surface %d looks away from the camera." % [i / 3, surface]
				else:
					var face: Array = [surface]
					for n: int in 3:
						face.append_array([at[order[i + n]], rows[Mesh.ARRAY_NORMAL][order[i + n]], rows[Mesh.ARRAY_COLOR][order[i + n]]])
					(edge if out.normalized().dot(HairbreadthArt.to_camera()) < 0.01 else seen).append(face)
		faces.append(seen)
		edges.append(edge)
	if faces[0].size() < 1000 or edges[0].is_empty():
		return "Too little to compare: %d faces, %d seen from their edge." % [faces[0].size(), edges[0].size()]
	for both: Array[Array] in [faces, edges]:
		if both[0].size() != both[1].size():
			return "The plain drawing shows %d faces, the still one %d." % [both[0].size(), both[1].size()]
		for i: int in both[0].size():
			if both[0][i] != both[1][i]:
				return "Face %d is %s in the plain drawing and %s in the still one." % [i, both[0][i], both[1][i]]
	return ""
