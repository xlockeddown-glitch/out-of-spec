extends RefCounted
## What players put in the tarantulas' homes (HomeDecor, HomeDress): every piece in every home it is offered
## for, buying and placing, the save, and a guest. The page is in test_home_decor_ui.gd.

const Farm = preload("res://scripts/autoload/GameState.gd")
const Commands = preload("res://scripts/autoload/FarmCommands.gd")
const BedTest = preload("res://tests/test_tank_substrates.gd")
const HOST := "player_1"
const GUEST := "player_2"
const SENTINEL := "cobalt_sentinel"


func _run(body: Callable) -> String:
	return await BedTest.new()._run(body)


# --- Every piece in every home -----------------------------------------------------

## Every corner of a piece, in the tank's voxels from its middle.
func _corners(tank: ModelSlot, kind: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var piece := tank.get_node_or_null(HomeDress.NODE % kind) as Node3D
	if piece == null:
		return out
	for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		var to_tank: Transform3D = mesh.transform
		var up: Node = mesh.get_parent()
		while up != tank:
			to_tank = (up as Node3D).transform * to_tank
			up = up.get_parent()
		out.append_array((to_tank.scaled(Vector3.ONE / tank.model_scale)) * mesh.mesh.get_faces())
	return out


func _hits(corners: PackedVector3Array, low: float, high: float, at: Vector2, radius: float) -> bool:
	for corner: Vector3 in corners:
		if corner.y > low and corner.y < high and Vector2(corner.x, corner.z).distance_to(at) < radius:
			return true
	return false


func test_every_piece_fits_every_home_it_is_offered_for() -> String:
	var bad: Array[String] = []
	var seen: Dictionary = {}
	var checked: int = 0
	for species: String in TankRoom.HABITS:
		var look: String = TankRoom.SHAPES[TankRoom.habit_of(species)] + " " + TankRoom.climate_of(species)
		if seen.has(look):
			continue
		seen[look] = true
		var tank := ModelSlot.new()
		tank.model_scale = 0.05
		(Engine.get_main_loop() as SceneTree).root.add_child(tank)
		TankRoom.furnish(tank, species)
		var spider: Node3D = PlushSpider.make(species)
		tank.get_parent().add_child(spider)
		TankRoom.settle(spider, tank, species)
		var span: float = TankRoom.leg_span(spider)
		var feet: Rect2 = SpiderHabits.feet_of(spider, 0.0)
		var voxel: Vector3 = tank.scale.abs() * tank.model_scale
		var deep: bool = TankRoom.is_deep(tank)
		var tree: bool = TankRoom.is_tree(tank)
		var ground: float = TankRoom.FLOOR_DEEP if deep else TankRoom.FLOOR
		var top: float = ground + (TankRoom.INSIDE_DEEP if deep else TankRoom.INSIDE).y
		var spot: Dictionary = SpiderDish.PLACE_DEEP if deep else SpiderDish.PLACE_TREE if tree else SpiderDish.PLACE
		for kind: String in HomeDecor.kinds():
			var offered: Array[String] = HomeDecor.offered(kind, species)
			if offered.size() < 3:
				bad.append("%s has only %d of %s" % [look, offered.size(), kind])
			for id: String in offered:
				HomeDress.dress(tank, {kind: id})
				var corners: PackedVector3Array = _corners(tank, kind)
				var what: String = "%s in the %s home" % [id, look]
				checked += 1
				if corners.is_empty():
					bad.append(what + " has no model")
					continue
				var least: Vector3 = Vector3.ONE * INF
				var most: Vector3 = -least
				for corner: Vector3 in corners:
					least = least.min(corner)
					most = most.max(corner)
				if least.x < -6.5 or most.x > 6.5 or least.z < -4.9 or most.z > 4.3 or most.y > top + 0.3:
					bad.append("%s is outside the glass: %s to %s" % [what, least, most])
				if kind == HomeDecor.BACKDROP:
					if most.z > -3.7:
						bad.append(what + " stands in the room")
					continue
				# She has her room for her body wherever she rests, and her dish and the roach's way are free.
				var low: float = ground + 0.45
				if kind != HomeDecor.SOIL or not deep:
					for part: SpiderHabits.Part in SpiderHabits.Part.values():
						var at: Vector3 = (SpiderHabits.place(tank, species, span, feet, part) - tank.position) / voxel
						if deep and part == SpiderHabits.Part.DAY:
							continue
						if tree:
							for corner: Vector3 in corners:
								if Vector2(corner.x - at.x, corner.y - at.y).length() < 0.3 * span / voxel.x and corner.z > 0.0:
									bad.append("%s is over her perch, part %d" % [what, part])
									break
						elif _hits(corners, low, top, Vector2(at.x, at.z), 0.3 * span / voxel.x):
							bad.append("%s is where she rests, part %d" % [what, part])
				# Leaves may hang high over her dish.
				if _hits(corners, low, ground + 2.5, spot["dish"], SpiderDish.DISH_R * 0.95):
					bad.append(what + " is in her dish")
				for step: Vector2 in spot["way"]:
					# Leaves may hang over the way, higher than the roach is tall.
					if _hits(corners, low, ground + 1.5, step, 0.35):
						bad.append("%s is in the roach's way at %s" % [what, step])
						break
				if deep:
					for way: Vector3 in [TankRoom.BURROW_BED, TankRoom.BURROW_MOUTH] + TankRoom.BURROW_WAY:
						var middle: Vector3 = way + Vector3.UP * 0.5
						for corner: Vector3 in corners:
							if corner.distance_to(middle) < 0.45:
								bad.append("%s fills her burrow at %s" % [what, way])
								break
				HomeDress.dress(tank, {})
				if tank.get_node_or_null(HomeDress.NODE % kind) != null:
					bad.append(what + " stays after it is taken out")
		spider.free()
		tank.free()
	return "" if bad.is_empty() and checked > 90 else "%d checked. %s" % [checked, "; ".join(bad.slice(0, 20))]


func test_a_piece_is_not_offered_where_it_would_not_grow() -> String:
	for species: String in TankRoom.HABITS:
		var climate: String = TankRoom.climate_of(species)
		if climate == "desert" and (HomeDecor.fits("ferns", species) or HomeDecor.fits("moss", species)):
			return "Ferns or moss in the desert of " + species
		if climate == "jungle" and (HomeDecor.fits("succulents", species) or HomeDecor.fits("sand", species)):
			return "Cactus plants or sand in the jungle of " + species
		for id: String in ["mushroom", "teapot"]:
			if not HomeDecor.fits(id, species):
				return "No %s for %s" % [id, species]
	return "" if not HomeDecor.fits("nothing", SENTINEL) else "An unknown piece fits."


# --- Rules -------------------------------------------------------------------------

func test_buying_once_and_placing_in_every_home() -> String:
	return await _run(func(farm: Farm) -> String:
		farm.catch_species(SENTINEL)
		var heard: Array[int] = []
		farm.gem_pouch_changed.connect(func() -> void: heard.append(1))
		if farm.set_home_piece("main", "hide", "mushroom") != HomeDecor.NOT_YET % "the mushroom house" or farm.gem_state.has(HomeDecor.KEY):
			return "A piece that was not bought went in."
		if farm.buy_home_piece("mushroom") != "" or farm.credits != 70 or heard.size() != 1:
			return "Buying the mushroom: %d CR, told %d times." % [farm.credits, heard.size()]
		if farm.buy_home_piece("mushroom") == "" or farm.credits != 70:
			return "It was paid for twice."
		for tank: String in ["main", SENTINEL]:
			if farm.set_home_piece(tank, "hide", "mushroom") != "" or HomeDecor.picks(farm, tank) != {"hide": "mushroom"}:
				return "The mushroom did not go in " + tank
		if farm.set_home_piece("main", "hide", "mushroom") != HomeDecor.ALREADY:
			return "The same piece went in again."
		if farm.set_home_piece("main", "soil", "bark") != "" or farm.set_home_piece("main", "hide", "") != "" or HomeDecor.picks(farm, "main") != {"soil": "bark"}:
			return "Taking the hide out again: %s" % HomeDecor.picks(farm, "main")
		return "" if farm.credits == 70 and heard.size() == 5 else "Placing costs nothing and tells everyone: %d CR, %d." % [farm.credits, heard.size()])


func test_bad_requests_change_nothing() -> String:
	return await _run(func(farm: Farm) -> String:
		farm.catch_species(SENTINEL)
		farm.credits = 9
		var bad: Array[String] = []
		for id: String in ["", "castle", "clay_pot", "pumpkin", "stones"]:
			if farm.buy_home_piece(id) == "":
				bad.append("bought '%s'" % id)
		for row: Array in [["nowhere", "hide", "clay_pot"], ["banded_regolith_runner", "hide", "clay_pot"], ["main", "roof", "clay_pot"], ["main", "", ""],
				["main", "plants", "clay_pot"], ["main", "hide", "castle"], ["main", "hide", "pumpkin"], ["main", "hide", "stones"], [SENTINEL, "soil", "sand"], ["main", "hide", ""]]:
			if farm.set_home_piece(row[0], row[1], row[2]) == "":
				bad.append(str(row))
		if farm.credits != 9 or farm.gem_state.has(HomeDecor.KEY):
			bad.append("something changed")
		return "" if bad.is_empty() else ", ".join(bad))


func test_finds_come_by_themselves() -> String:
	return await _run(func(farm: Farm) -> String:
		if HomeDecor.owns(farm, "pumpkin") or HomeDecor.way(farm, "pumpkin") == "":
			return "The pumpkin is there from the start."
		farm.catch_species(SENTINEL)
		farm.catch_species("crystal_weaver")
		if farm.set_home_piece("main", "hide", "pumpkin") != "" or HomeDecor.way(farm, "pumpkin") != "":
			return "Two tarantulas did not bring the pumpkin."
		return "" if HomeDecor.way(farm, "blossoms").contains("25") and not HomeDecor.owns(farm, "blossoms") else "The dried flowers don't say how they come.")


func test_looks_change_no_care_number() -> String:
	return await _run(func(farm: Farm) -> String:
		farm.catch_species(SENTINEL)
		farm.tank_substrates[SENTINEL] = "frontier_moss"
		var before: Dictionary = farm.farm_to_dict()
		for row: Array in [["hide", "clay_pot"], ["plants", "potted"], ["soil", "bark"], ["backdrop", "sunset"]]:
			if farm.set_home_piece(SENTINEL, row[0], row[1]) != "":
				return "Could not place " + str(row)
		var after: Dictionary = farm.farm_to_dict()
		before.erase("gem_state")
		after.erase("gem_state")
		for field: String in after:
			if str(after[field]) != str(before[field]):
				return "Decorating changed " + field
		return "")


# --- Saves and the other player ------------------------------------------------------

func test_choices_are_saved_and_an_old_save_keeps_its_look() -> String:
	return await _run(func(farm: Farm) -> String:
		var old: Dictionary = farm.farm_to_dict()
		if (old.gem_state as Dictionary).has(HomeDecor.KEY):
			return "A farm that chose nothing saves a choice."
		farm.buy_home_piece("teapot")
		farm.set_home_piece("main", "hide", "teapot")
		var saved: Dictionary = farm.farm_to_dict().duplicate(true)
		var next := Farm.new()
		next.build_registry()
		var problem: String = next.farm_from_dict(saved)
		var back: bool = HomeDecor.picks(next, "main") == {"hide": "teapot"} and HomeDecor.owns(next, "teapot")
		if problem == "":
			problem = next.farm_from_dict(old)
		var plain: bool = HomeDecor.picks(next, "main").is_empty() and not HomeDecor.owns(next, "teapot")
		# Choices that this version can't use are left out, and the farm still opens.
		saved.gem_state[HomeDecor.KEY] = {"have": ["teapot", "castle", 4, "teapot"], "tanks": {"main": {"hide": "castle", "soil": "teapot", "plants": "potted"}, "moon": {"hide": "teapot"}, SENTINEL: 3}}
		if problem == "":
			problem = next.farm_from_dict(saved)
		var kept: Dictionary = next.gem_state.get(HomeDecor.KEY, {})
		saved.gem_state[HomeDecor.KEY] = "teapot"
		if problem == "":
			problem = next.farm_from_dict(saved)
		var none: bool = HomeDecor.picks(next, "main").is_empty()
		next.free()
		if problem != "" or not back or not plain or not none:
			return "%s back %s, old save plain %s, broken %s" % [problem, back, plain, none]
		return "" if kept == {"have": ["teapot"], "tanks": {"main": {"plants": "potted"}}} else "Mended to %s" % kept)


func test_a_guest_decorates_through_the_host() -> String:
	return await _run(func(host: Farm) -> String:
		host.catch_species(SENTINEL)
		host.player_places[HOST] = [ZonePresence.DOME, 0]
		host.player_places[GUEST] = [ZonePresence.FARM, 0]
		var server := Commands.new()
		server.state = host
		var client := Commands.new()
		var copy: Farm = BedTest.new()._farm()
		copy.local_player_id = GUEST
		client.state = copy
		client.guest = true
		client.remote = func(action: StringName, args: Array) -> Variant: return server.execute(GUEST, action, args)
		var bad: Array[String] = []
		if await client.request(&"buy_home_piece", ["teapot"]) != HomeDecor.NOT_HERE or await client.request(&"set_home_piece", ["main", "hide", "clay_pot"]) != HomeDecor.NOT_HERE:
			bad.append("a guest outside the dome decorated")
		host.player_places[GUEST] = [ZonePresence.DOME, 0]
		if await client.request(&"set_home_piece", [SENTINEL, "hide", "teapot"]) == "":
			bad.append("a guest placed what nobody bought")
		if await client.request(&"buy_home_piece", ["teapot"]) != "" or await client.request(&"set_home_piece", [SENTINEL, "hide", "teapot"]) != "":
			bad.append("the host refused a fair request")
		if host.credits != 60 or HomeDecor.picks(host, SENTINEL) != {"hide": "teapot"} or not HomeDecor.picks(copy, SENTINEL).is_empty():
			bad.append("it did not happen on the host")
		var bytes: PackedByteArray = FarmSync.capture(host)
		FarmCommands.guest = true
		if FarmSync.join(bytes, copy) != "" or HomeDecor.picks(copy, SENTINEL) != {"hide": "teapot"}:
			bad.append("a late guest does not see it")
		var heard: Array[int] = []
		copy.gem_pouch_changed.connect(func() -> void: heard.append(1))
		HomeDecor.put(host, SENTINEL, "backdrop", "sunset")
		if FarmSync.update(FarmSync.capture(host), copy) != "" or heard.is_empty() or HomeDecor.picks(copy, SENTINEL).get("backdrop") != "sunset":
			bad.append("a guest's picture of the home was not refreshed")
		server.free()
		client.free()
		copy.free()
		return "" if bad.is_empty() else ", ".join(bad))
