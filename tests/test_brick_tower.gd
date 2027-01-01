extends RefCounted
## Slice 1016: the tower in Hairbreadth that everyone on a farm builds, one brick at a time.

const H := preload("res://scripts/world/hairbreadth.gd")
const Tower := preload("res://scripts/world/brick_tower.gd")
const Art := preload("res://scripts/world/hairbreadth_art.gd")
const Claim := preload("res://tests/test_claim_case.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const Lamp := preload("res://tests/test_lamp_strings.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID


func _lay(farm: Farm) -> String:
	return farm.lay_brick(H.ID, Tower.SPOT, HOST)


static func _set_tower(farm: Node, tower: Dictionary) -> void:
	farm.walk_areas[H.ID] = {"tower": tower} if not tower.is_empty() else {}


func test_a_brick_goes_from_the_stock_to_the_tower() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		var heard: Array[int] = [0]
		farm.brick_tower_changed.connect(func() -> void: heard[0] += 1)
		if _lay(farm) != Tower.NO_BRICKS or not Tower.of(farm).is_empty() or heard[0] != 0:
			return "A brick was laid from an empty stock."
		farm.walk_collectibles[H.BRICK] = 2
		for wrong: Array in [[AquiferCrawl.ID, Tower.SPOT], [H.ID, "kiln"]]:
			if farm.lay_brick(wrong[0], wrong[1], HOST) == "" or farm.colony_item_count(H.BRICK) != 2:
				return "A brick was laid at %s." % [wrong]
		var xp: int = farm.skill_xp("building", HOST)
		var page: Array[int] = []  # what the notebook reads when it hears this
		farm.walk_areas_changed.connect(func(_area: String) -> void: page.append(farm.colony_item_count(H.BRICK)))
		if _lay(farm) != "" or farm.colony_item_count(H.BRICK) != 1 or Tower.laid(Tower.of(farm)) != 1 or heard[0] != 1:
			return "Laying one brick left %d, laid %s." % [farm.colony_item_count(H.BRICK), Tower.of(farm)]
		if farm.skill_xp("building", HOST) <= xp:
			return "No Building XP."
		if page != [1]:
			return "The notebook heard about these stocks: %s." % [page]
		if _lay(farm) != "" or farm.walk_collectibles.has(H.BRICK):
			return "An empty stock keeps a line."
		return "")


func test_the_mortar_dries_overnight_and_the_tower_gets_done() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		var a_day: int = Tower.number("rows_a_day") * Tower.in_a_row()
		farm.walk_collectibles[H.BRICK] = 1000
		var days: int = 0
		while not Tower.is_done(Tower.of(farm)):
			days += 1
			if days > 50:
				return "The tower never gets done."
			for nth: int in mini(a_day, Tower.wanted() - Tower.laid(Tower.of(farm))):
				var why: String = _lay(farm)
				if why != "":
					return "Day %d, brick %d: %s" % [days, nth, why]
			var next: String = _lay(farm)
			if next != (Tower.FINISHED if Tower.is_done(Tower.of(farm)) else Tower.WET):
				return "After day %d: '%s'" % [days, next]
			GameClock.elapsed_days += 1.0
		if Tower.laid(Tower.of(farm)) != Tower.wanted() or farm.colony_item_count(H.BRICK) != 1000 - Tower.wanted():
			return "The finished tower took %d bricks." % (1000 - farm.colony_item_count(H.BRICK))
		if Tower.standing(Tower.of(farm)) != Tower.number("rows") * Tower.in_a_row():
			return "A finished tower has all its rows."
		return "")


func test_the_tower_is_saved_and_a_damaged_one_is_refused() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		farm.walk_collectibles[H.BRICK] = 5
		_lay(farm)
		_lay(farm)
		var was: Dictionary = Tower.of(farm).duplicate()
		var saved: Dictionary = JSON.parse_string(JSON.stringify({"tower": was}))
		var book: Dictionary = farm.farm_to_dict().duplicate(true)
		book.walk_areas[H.ID].tower = saved.tower
		farm.walk_areas.clear()
		if farm.farm_from_dict(book) != "" or Tower.of(farm) != was or not Tower.of(farm).laid is int:
			return "Loaded %s." % Tower.of(farm)
		for bad: Variant in [[], {"laid": 1}, {"laid": -1, "day": 1, "today": 0}, {"laid": 1.5, "day": 1, "today": 1},
				{"laid": 3, "day": 1, "today": 4}, {"laid": 0, "day": 1, "today": 0},
				{"laid": 2, "day": NAN, "today": 1}, {"laid": "2", "day": 1, "today": 1}]:
			book.walk_areas[H.ID].tower = bad
			if farm.farm_from_dict(book) == "" or Tower.of(farm) != was:
				return "This loaded: %s" % [bad]
		book.walk_areas[H.ID].erase("tower")
		return "" if farm.farm_from_dict(book) == "" and Tower.of(farm).is_empty() else "A save from before the tower would not load.")


func test_a_guest_lays_a_brick_and_a_late_guest_sees_it() -> String:
	var net := Lamp.Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		var walkers: Node = net._host_end.commands.walkers
		var area: WalkArea = WalkArea.get_area(H.ID)
		var args: Array = [H.ID, Tower.SPOT]
		farm.walk_collectibles[H.BRICK] = 3
		var stand := func(place: String, at: Vector3) -> void:
			walkers.in_area[who] = {"area": place, "pose": [at.x, at.y, at.z, 0.0, 0.0]}
		var tower: Vector3 = area.cell_to_world(H.CELLS.tower)
		for wrong: Array in [[H.ID, area.cell_to_world(H.INSIDE)], [AquiferCrawl.ID, tower]]:
			stand.call(wrong[0], wrong[1])
			if net._ask(guest, &"lay_brick", args) == "" or not Tower.of(farm).is_empty():
				return "A guest laid a brick from %s." % [wrong]
		stand.call(H.ID, tower)
		var xp: int = farm.skill_xp("building", who)
		var why: Variant = net._ask(guest, &"lay_brick", args)
		if why != "" or Tower.laid(Tower.of(farm)) != 1 or farm.colony_item_count(H.BRICK) != 2 or farm.skill_xp("building", who) <= xp:
			return "The guest's brick: '%s', %s." % [why, Tower.of(farm)]
		net._host_sync.tick(1000000)
		var copy: Node = guest.commands.state
		if not net._both(func() -> bool: return Tower.of(copy) == Tower.of(farm) and copy.colony_item_count(H.BRICK) == 2):
			return "The guest still sees %s with %d bricks." % [Tower.of(copy), copy.colony_item_count(H.BRICK)]
		var late: Node = net._join()
		return "" if late != null and Tower.of(late.commands.state) == Tower.of(farm) else "A late guest misses the tower.")


## Rows are a [PLACEHOLDER]: a farm must still load after they go down.
func test_a_save_with_more_bricks_than_the_tower_now_takes_still_loads() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		farm.walk_collectibles[H.BRICK] = 5
		_lay(farm)
		var tune: Dictionary = DataManager.get_value(Tower.TABLE, "tower")
		var rows: int = tune.rows
		for lower: int in [rows - 3, int(tune.started_rows)]:
			_set_tower(farm, {"laid": Tower.wanted(), "day": 1, "today": 20})
			var book: Dictionary = farm.farm_to_dict().duplicate(true)
			tune.rows = lower
			var why: String = farm.farm_from_dict(book)
			var now: Dictionary = Tower.of(farm)
			var again: String = farm.farm_from_dict(farm.farm_to_dict().duplicate(true))
			var fits: bool = Tower.is_done(now) and now.laid == maxi(1, Tower.wanted()) and now.today <= now.laid
			var refused: String = _lay(farm)
			tune.rows = rows
			if why != "" or again != "" or not fits or refused != Tower.FINISHED:
				return "With %d rows: '%s', '%s', %s, '%s'." % [lower, why, again, now, refused]
		return "")


## The day's limit is for the farm, whoever lays the bricks, and the host says no to a guest too.
func test_two_players_share_the_days_mortar() -> String:
	var net := Lamp.Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var at: Vector3 = WalkArea.get_area(H.ID).cell_to_world(H.CELLS.tower)
		net._host_end.commands.walkers.in_area[net._id(guest)] = {"area": H.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0]}
		farm.walk_collectibles[H.BRICK] = 500
		var a_day: int = Tower.number("rows_a_day") * Tower.in_a_row()
		for nth: int in a_day:
			var why: Variant = farm.lay_brick(H.ID, Tower.SPOT, HOST) if nth % 2 else net._ask(guest, &"lay_brick", [H.ID, Tower.SPOT])
			if why != "":
				return "Brick %d of the day: %s" % [nth + 1, why]
		var before: Dictionary = Tower.of(farm)
		if net._ask(guest, &"lay_brick", [H.ID, Tower.SPOT]) != Tower.WET or farm.lay_brick(H.ID, Tower.SPOT, HOST) != Tower.WET \
				or Tower.of(farm) != before or before.laid != a_day or farm.colony_item_count(H.BRICK) != 500 - a_day:
			return "On wet mortar: %s, %d bricks left." % [Tower.of(farm), farm.colony_item_count(H.BRICK)]
		_set_tower(farm, {"laid": Tower.wanted(), "day": 0, "today": 1})
		if net._ask(guest, &"lay_brick", [H.ID, Tower.SPOT]) != Tower.FINISHED or Tower.laid(Tower.of(farm)) != Tower.wanted():
			return "A guest laid a brick on a finished tower."
		return "" if farm.colony_item_count(H.BRICK) == 500 - a_day else "A refused brick was taken.")


## Runs `body` with the town open on the shared farm.
func _in_town(body: Callable) -> String:
	var held := SaveGame.snapshot()
	var yard := Yard.new()
	var why: String = await yard._held(func() -> String:
		_set_tower(GameState, {})
		GameState.walk_collectibles[H.BRICK] = 3
		var town: WalkAreaScene = yard._scene(H.ID, H.CELLS.tower)
		var wrong: String = await body.call(town)
		town.free()
		return wrong)
	SaveGame.restore(held)
	return why


func test_laying_a_brick_in_the_town_shows_it() -> String:
	return await _in_town(func(town: WalkAreaScene) -> String:
		var tree: SceneTree = town.get_tree()
		var tower: MeshInstance3D = town._root.find_child("Tower", true, false)
		var spot: Array = town._interactions["hairbreadth:" + Tower.SPOT]
		town.walker.global_position = town.area.cell_to_world(H.CELLS.tower)
		await tree.physics_frame
		await tree.process_frame
		await tree.process_frame
		var before: int = tower.mesh.get_faces().size()
		if not "you have 3" in (spot[1] as Clickable).hint:
			return "The hint says: " + spot[1].hint
		spot[0].call()
		if Tower.laid(Tower.of(GameState)) != 1 or town._hint.text != Tower.laid_line(Tower.of(GameState)) or not "you have 2" in spot[1].hint:
			return "After one brick: '%s', '%s'." % [town._hint.text, spot[1].hint]
		# A second brick while the first is still coming down.
		spot[0].call()
		await tree.create_timer(0.6).timeout
		if tower.mesh.get_faces().size() <= before or tower.get_child_count() != 0 or Tower.laid(Tower.of(GameState)) != 2:
			return "Two bricks laid, but %d are left in the air." % tower.get_child_count()
		spot[0].call()
		spot[0].call()
		if not town._hint.text.begins_with(Tower.NO_BRICKS) or not H.SEE.tower in spot[1].hint:
			return "Without bricks: '%s', '%s'." % [town._hint.text, spot[1].hint]
		GameState.walk_collectibles[H.BRICK] = 2
		GameState.cooking_changed.emit()  # all a guest hears when someone picks up a brick
		if not "you have 2" in spot[1].hint:
			return "With two new bricks the tower says '%s'." % spot[1].hint
		_set_tower(GameState, {"laid": Tower.wanted(), "day": 1, "today": 1})
		GameState.walk_collectibles[H.BRICK] = 3
		GameState.brick_tower_changed.emit()
		spot[0].call()
		return "" if town._hint.text == Tower.FINISHED and H.SEE.tower in spot[1].hint else "When done: '%s', '%s'." % [town._hint.text, spot[1].hint])


func test_the_finished_tower_hides_nobody_and_costs_little() -> String:
	return await _in_town(func(town: WalkAreaScene) -> String:
		_set_tower(GameState, {"laid": Tower.wanted(), "day": 1, "today": 1})
		GameState.brick_tower_changed.emit()
		var tower: MeshInstance3D = town._root.find_child("Tower", true, false)
		var faces: int = 0
		for part: MeshInstance3D in town._root.find_children("*", "MeshInstance3D", true, false):
			faces += part.mesh.get_faces().size() / 3
		if faces > 60000:
			return "%d triangles." % faces
		var form: TriangleMesh = tower.mesh.generate_triangle_mesh()
		var back: Vector3 = town.camera.global_basis.z.normalized()
		for y: int in town.area.height():
			for x: int in town.area.width():
				var at: Vector3 = town.area.cell_to_world(Vector2i(x, y)) - tower.global_position
				for up: float in [0.9, 1.5]:
					if town.area.char_at(Vector2i(x, y)) == WalkArea.FLOOR and not form.intersect_ray(at + Vector3.UP * up, back).is_empty():
						return "The tower hides a player at %s." % Vector2i(x, y)
		return "")


func test_everyone_has_something_to_say_at_every_stage() -> String:
	var heard: Dictionary[String, bool] = {}
	var stages: Array[Dictionary] = [{}, {"laid": Tower.wanted() / 2}, {"laid": Tower.wanted() - 1}, {"laid": Tower.wanted()}]
	for who: String in H.PEOPLE:
		for state: Dictionary in stages:
			var lines: Array = DataManager.get_value(Tower.TABLE, "talks/%s/%s/lines" % [who, Tower.part(state)])
			for nth: int in lines.size():
				var line: String = Tower.talk(who, state, 5, nth)
				if line == "" or heard.has(line):
					return "%s says this twice: %s" % [who, line]
				heard[line] = true
	return "" if heard.size() == 36 else "%d lines." % heard.size()


## People say who they are once, also when the player comes back another time. After that the day picks.
func test_people_introduce_themselves_once() -> String:
	var path: String = GameSettings.path
	GameSettings.path = "user://test_brick_tower_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var why: String = await _in_town(func(town: WalkAreaScene) -> String:
		for who: String in H.PEOPLE:
			for nth: int in 3:
				town._interactions["hairbreadth:" + who][0].call()
				var want: String = Tower.hello(who) if nth == 0 else Tower.talk(who, {}, GameClock.get_day_index(), nth - 1)
				if town._hint.text != want or (nth == 0) != (who.capitalize() in town._hint.text):
					return "Talk %d with %s: %s" % [nth, who, town._hint.text]
		return "")
	if why == "":
		GameSettings.reset()  # read from the file again, as after a restart
		why = await _in_town(func(town: WalkAreaScene) -> String:
			town._interactions["hairbreadth:hod"][0].call()
			return "" if town._hint.text != Tower.hello("hod") else "Hod says who he is on every visit.")
	if why == "" and not GameSettings.meet("player_2", "hairbreadth:hod"):
		why = "A second player never hears Hod's name."
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = path
	GameSettings.reset()
	return why
