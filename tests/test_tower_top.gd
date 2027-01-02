extends RefCounted
## Slice 1019: the room at the top of the finished brick tower.

const T := preload("res://scripts/world/tower_top.gd")
const H := preload("res://scripts/world/hairbreadth.gd")
const Tower := preload("res://scripts/world/brick_tower.gd")
const Pace := preload("res://tests/helpers/room_pace.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const Claim := preload("res://tests/test_claim_case.gd")
const Lamp := preload("res://tests/test_lamp_strings.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID


static func _finish(farm: Node, missing: int = 0) -> void:
	farm.walk_areas[H.ID] = {"tower": {"laid": Tower.wanted() - missing, "day": 1, "today": 1}}


## The top room with the tower finished, and everything put back afterwards.
func _up(body: Callable) -> String:
	var had: Array = [GameState.walk_areas.duplicate(true), GameState.walk_collectibles.duplicate(), GameState.player_loadouts.duplicate(true), GameState.decor_found.duplicate()]
	_finish(GameState)
	var yard := Yard.new()
	var problem: String = await yard._held(body.bind(yard))
	GameState.walk_areas = had[0]
	GameState.walk_collectibles.assign(had[1])
	GameState.player_loadouts = had[2]
	GameState.decor_found.assign(had[3])
	return problem


func test_the_stairs_open_with_the_last_brick() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		var stairs: Dictionary = SideRooms.door(T.STAIRS)
		var room: WalkArea = WalkArea.get_area(T.ID)
		if stairs.is_empty() or SideRooms.problem(stairs) != "" or room.problem() != "":
			return "The stairs: '%s', the room: '%s'." % [SideRooms.problem(stairs), room.problem()]
		_finish(farm, 1)
		if SideRooms.is_open_from(stairs, H.ID, farm) or not SideRooms.is_open_from(stairs, T.ID, farm):
			return "With one brick missing, the stairs have to be shut from the town and open from the top."
		_finish(farm)
		return "" if SideRooms.is_open_from(stairs, H.ID, farm) else "The stairs stay shut on a finished tower.")


func test_the_finished_tower_offers_the_stairs_to_hand_and_mouse() -> String:
	return await _up(func(yard: RefCounted) -> String:
		for done: bool in [false, true]:
			_finish(GameState, 0 if done else 1)
			var town: WalkAreaScene = yard._scene(H.ID, H.CELLS.tower)
			await yard._physics()
			var want: Array = town._interactions["door:" + T.STAIRS if done else "hairbreadth:tower"]
			var offered: Dictionary = town.nearest_target()
			var hit: Object = _click_at(town, town.area.cell_to_world(H.CELLS.tower))
			town.free()
			if offered.get("call") != want[0]:
				return "The game offers '%s' (finished: %s)." % [offered.get("hint"), done]
			if hit != want[1]:
				return "The mouse finds the wrong thing at the tower (finished: %s)." % done
		return "")


func _click_at(scene: WalkAreaScene, at: Vector3) -> Object:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6 + scene.camera.global_basis.z * 40, at + Vector3.UP * 0.6, 8)
	ray.collide_with_areas = true
	return scene.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")


func test_every_spot_can_be_walked_to_and_clicked() -> String:
	return await _up(func(yard: RefCounted) -> String:
		var room: WalkAreaScene = yard._scene(T.ID)
		await yard._physics()
		var why: String = ""
		var seen: Dictionary = yard._flood(room, yard._flat(room.walker.position), 0.3)
		for spot: String in T.CELLS:
			var at: Vector3 = room.area.cell_to_world(T.CELLS[spot])
			var use: Array = room._interactions["tower_top:" + spot]
			room.walker.position = at
			if not yard._gets_to(seen, at, 0.25) or room.nearest_target().get("call") != use[0]:
				why = "%s can't be reached; the game offers '%s'." % [spot, room.nearest_target().get("hint")]
			for place: Vector3 in [at, TowerTopRoom.place(spot) + Vector3.DOWN * (0.4 if spot in T.PAINTS else 0.0)]:
				if _click_at(room, place) != use[1]:
					why = "The mouse misses %s at %s." % [spot, place]
		room.walker.position = room.area.cell_to_world(T.DOOR)
		if room.nearest_target().get("call") != room._interactions["door:" + T.STAIRS][0]:
			why = "At the stairs the game offers '%s'." % room.nearest_target().get("hint")
		room.free()
		return why)


func test_nothing_hides_a_player_and_the_room_costs_little() -> String:
	return await _up(func(yard: RefCounted) -> String:
		var room: WalkAreaScene = yard._scene(T.ID)
		var form: TriangleMesh = (room._root.find_child("Solid", true, false) as MeshInstance3D).mesh.generate_triangle_mesh()
		var to_camera: Vector3 = room.camera.global_basis.z.normalized()
		var faces: int = 0
		for part: MeshInstance3D in room._root.find_children("*", "MeshInstance3D", true, false):
			faces += part.mesh.get_faces().size() / 3
		var lights: Array[Node] = room._root.find_children("*", "Light3D", true, false)
		var shadows: int = lights.filter(func(light: Light3D) -> bool: return light.shadow_enabled).size()
		var area: WalkArea = room.area
		room.free()
		for cell: Vector2i in _floor(area):
			if not form.intersect_ray(area.cell_to_world(cell) + Vector3.UP * 0.9, to_camera).is_empty():
				return "Something hides a player at %s." % cell
		if faces > 90000 or lights.size() > 4 or shadows > 1:
			return "%d triangles, %d lights, %d with shadows." % [faces, lights.size(), shadows]
		return Pace.problem(T.ID, yard._load_us))


func _floor(area: WalkArea) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in area.height():
		for x: int in area.width():
			if area.char_at(Vector2i(x, y)) == WalkArea.FLOOR:
				out.append(Vector2i(x, y))
	return out


func test_boots_are_painted_washed_and_kept() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		_finish(farm, 1)
		if farm.paint_boots(T.ID, "blue", HOST) == "" or farm.boots(HOST) != "":
			return "Painted before the tower was finished."
		_finish(farm)
		for bad: Array in [[H.ID, "blue"], [T.ID, "pink"], [T.ID, "lamp"]]:
			if farm.paint_boots(bad[0], bad[1], HOST) == "" or farm.boots(HOST) != "":
				return "Painted with %s." % [bad]
		for pot: String in T.PAINTS:
			if farm.paint_boots(T.ID, pot, HOST) != "" or farm.boots(HOST) != pot or farm.loadout_of(HOST).boots != pot:
				return "The boots aren't %s: '%s'." % [pot, farm.boots(HOST)]
			if farm.boots("someone_else") != "":
				return "One pot painted everybody's boots."
		var book: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var why: String = farm.farm_from_dict(book.duplicate(true))
		if why != "" or farm.boots(HOST) != T.PAINTS[-1]:
			return "The paint wasn't saved: " + why
		for odd: Variant in ["a_color_from_later", 4, null]:
			book.player_loadouts[HOST].boots = odd
			why = farm.farm_from_dict(book.duplicate(true))
			if why != "" or farm.boots(HOST) != "":
				return "A save with boots %s: '%s', '%s'." % [odd, why, farm.boots(HOST)]
		farm.paint_boots(T.ID, "coral", HOST)
		if farm.paint_boots(T.ID, "coral", HOST) != "" or farm.boots(HOST) != "" or farm.player_loadouts[HOST].has("boots"):
			return "The same paint again has to wash it off."
		return "")


func test_the_walker_wears_the_paint() -> String:
	return await _up(func(yard: RefCounted) -> String:
		var room: WalkAreaScene = yard._scene(T.ID)
		var model: WalkerModel = room.walker.model
		var boots := func() -> Array:
			return model._hero.feet.map(func(joint: Node3D) -> Color:
				var boot := joint.get_child(0) as MeshInstance3D
				for surface: int in boot.mesh.get_surface_count():
					if boot.get_surface_override_material(surface) == model._hero.boots:
						# Drawn on shaded gray.
						return (model._hero.boots.albedo_color.srgb_to_linear() * HeroBody.SHADE.srgb_to_linear()).linear_to_srgb()
				return Color.BLACK)
		var own: Array = boots.call()
		var why: String = ""
		for pot: String in ["blue", "coral", ""]:
			GameState._set_cloth(GameState.local_player_id, "boots", pot)
			var want: Color = T.paint(pot) if pot != "" else own[0]
			if pot != "" and want.is_equal_approx(own[0]):
				return "%s is the color of the plain boots." % pot
			if not boots.call().all(func(c: Color) -> bool: return c.is_equal_approx(want)) or model._boot_trims.size() != (2 if pot != "" else 0):
				why = "With '%s' the boots are %s with %d trims." % [pot, boots.call(), model._boot_trims.size()]
		room.free()
		return why)


func test_bricks_turn_into_house_pieces() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		farm.walk_collectibles[H.BRICK] = 100
		_finish(farm, 1)
		if farm.build_brick_piece(T.ID, "lamp", HOST) == "":
			return "Built before the tower was finished."
		_finish(farm)
		for bad: Array in [[H.ID, "lamp"], [T.ID, "blue"]]:
			if farm.build_brick_piece(bad[0], bad[1], HOST) == "":
				return "Built with %s." % [bad]
		for spot: String in T.PIECES:
			var piece: Dictionary = House.piece(T.piece(spot))
			if piece.is_empty() or DecorLook.height(piece.id) <= 0.0 or T.cost(spot) < 1:
				return "No piece, look or cost for " + spot
			farm.walk_collectibles[H.BRICK] = T.cost(spot) - 1
			if farm.build_brick_piece(T.ID, spot, HOST) == "" or farm.decor_stock(piece.id) != 0:
				return "Built a %s with one brick too few." % spot
			farm.walk_collectibles[H.BRICK] = T.cost(spot)
			var why: String = farm.build_brick_piece(T.ID, spot, HOST)
			if why != "" or farm.decor_stock(piece.id) != 1 or farm.walk_collectibles.has(H.BRICK):
				return "%s: '%s', %d in stock, %d bricks left." % [spot, why, farm.decor_stock(piece.id), farm.colony_item_count(H.BRICK)]
		var book: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var back: String = farm.farm_from_dict(book)
		return "" if back == "" and farm.decor_stock(T.piece("tower")) == 1 else "The pieces weren't saved: " + back)


func test_a_guest_paints_and_builds_through_the_host() -> String:
	var net := Lamp.Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		var walkers: Node = net._host_end.commands.walkers
		var room: WalkArea = WalkArea.get_area(T.ID)
		_finish(farm)
		farm.walk_collectibles[H.BRICK] = 10
		for action: Array in [[&"paint_boots", "sage"], [&"build_brick_piece", "lamp"]]:
			var at: Vector3 = room.cell_to_world(T.CELLS[action[1]])
			var far: Vector3 = room.cell_to_world(T.CELLS.plaque if action[1] == "lamp" else T.DOOR + Vector2i(1, 1))
			for stand: Array in [[H.ID, at, false], [T.ID, far, false], [T.ID, at, true]]:
				walkers.in_area[who] = {"area": stand[0], "pose": [stand[1].x, 0.0, stand[1].z, 0.0, 0.0]}
				var why: Variant = net._ask(guest, action[0], [T.ID, action[1]])
				if (why == "") != stand[2]:
					return "%s from %s: '%s'." % [action[0], stand, why]
		if farm.boots(who) != "sage" or farm.boots(HOST) != "" or farm.decor_stock(T.piece("lamp")) != 1 or farm.colony_item_count(H.BRICK) != 10 - T.cost("lamp"):
			return "On the host: '%s', %d lamps, %d bricks." % [farm.boots(who), farm.decor_stock(T.piece("lamp")), farm.colony_item_count(H.BRICK)]
		net._host_sync.tick(1000000)
		var copy: Node = guest.commands.state
		if not net._both(func() -> bool: return copy.boots(who) == "sage" and copy.decor_stock(T.piece("lamp")) == 1 and copy.colony_item_count(H.BRICK) == farm.colony_item_count(H.BRICK)):
			return "The guest sees '%s', %d lamps, %d bricks." % [copy.boots(who), copy.decor_stock(T.piece("lamp")), copy.colony_item_count(H.BRICK)]
		var was: bool = FarmCommands.guest
		copy.walk_collectibles[H.BRICK] = 99
		FarmCommands.guest = true
		var alone: Array = [copy.paint_boots(T.ID, "blue", who), copy.build_brick_piece(T.ID, "lamp", who)]
		FarmCommands.guest = was
		if "" in alone or copy.boots(who) != "sage":
			return "A guest painted or built without asking the host: %s" % [alone]
		var late: Node = net._join()
		return "" if late != null and late.commands.state.boots(who) == "sage" else "A late guest doesn't see the painted boots.")


func test_every_line_fits() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		_finish(farm)
		farm.walk_collectibles[H.BRICK] = 99
		var lines: Array[String] = [T.plaque()]
		var hints: Array[String] = []
		for nth: int in (DataManager.get_value(Tower.TABLE, "top/view") as Array).size():
			if T.view(3, nth) in lines:
				return "The view says the same thing twice in a row."
			lines.append(T.view(3, nth))
		for worn: bool in [false, true]:
			for pot: String in T.PAINTS:
				farm._set_cloth(farm.local_player_id, "boots", pot if worn else "")
				lines.append(T.painted_line(farm, pot))
				hints.append(T.paint_hint(farm, pot))
		for spot: String in T.PIECES:
			lines.append(T.built_line(spot))
			hints.append(T.piece_hint(farm, spot))
			farm.walk_collectibles[H.BRICK] = 1
			lines.append(T.piece_problem(farm, spot))
			farm.walk_collectibles[H.BRICK] = 99
		if "%s" % SP811.integer(Tower.wanted()) not in lines[0]:
			return "The plaque has the wrong number of bricks: " + lines[0]
		for line: String in lines:
			if line.length() > 140 or not line[-1] in [".", "!", "?"]:
				return "%d characters: %s" % [line.length(), line]
		for hint: String in hints:
			if hint.length() > 60 or hint.ends_with("."):
				return "%d characters: %s" % [hint.length(), hint]
		return "")
