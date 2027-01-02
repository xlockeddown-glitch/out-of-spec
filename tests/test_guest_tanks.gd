extends "res://tests/coop_net.gd"
## A Home for Every Spider: the six tarantulas caught away from the farm live in the dome, each in a
## small hanging tank (GuestTanks) that is there only once she is caught.

const Mood: GDScript = preload("res://tests/test_spider_mood.gd")
const LabPad: GDScript = preload("res://tests/test_lab_pad.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const GUEST: String = "player_2"
const RUNNER: String = "banded_regolith_runner"
const DRIFTER: String = "tin_can_drifter"
const SIX: Array[String] = ["basalt_thermal_vent", RUNNER, "brass_glint_reticle", "low_g_titan_carapace", DRIFTER, "frostline_ember_knee"]
const COLLECT: StringName = &"collect_enclosure_spool"


## A farm of its own with a true climate, and the commands both players use on it.
func _with_farm(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = 4.2
	FarmCommands.guest = false
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(434343)
	for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		farm.get_sensor(id).error = 0.0
	var out: Variant = body.call(farm, commands)
	commands.free()
	farm.free()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


## The real dome over a farm that holds `caught`.
func _dome(body: Callable, caught: Array[String] = SIX) -> String:
	var paused: bool = GameClock.paused
	GameClock.paused = true
	var problem: String = await Mood.new()._dome(body, caught)
	GameClock.paused = paused
	return problem


func _frame() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame


func _tanks(dome: Node) -> Dictionary[String, Terrarium]:
	return (dome.get_node("GuestTanks") as GuestTanks).tanks


func _molted(species: String) -> void:
	GameState.enclosures[species]["molt_progress"] = 1.0
	GameState.enclosures[species]["molt_stage"] = int(GameState.MoltStage.MOLTED)
	GameState.enclosures_changed.emit()


# --- The rule --------------------------------------------------------------------

func test_every_tarantula_you_can_catch_has_a_tank_in_the_dome() -> String:
	return await _dome(func(dome: Node) -> String:
		var housed: Array[String] = []
		for tank: Terrarium in dome.find_children("*", "Terrarium", true, false):
			housed.append(tank.species_id)
		for species: StringName in GameState.CATCHABLE:
			if housed.count(String(species)) != 1:
				return "%s has %d tanks in the dome." % [species, housed.count(String(species))]
		return "")


func test_each_of_the_six_molts_in_band_and_gives_one_spool_to_host_and_to_guest() -> String:
	for species: String in SIX:
		var problem: String = _with_farm(func(farm: GameStateScript, commands: Node) -> String:
			if commands.execute(HOST, COLLECT, [species]) != false or not farm.catch_species(species):
				return "Before the catch there is nothing to collect."
			var hygro: DriftingSensor = farm.hygrometer
			hygro.max_error = 50.0  # the game stops a neglected hygrometer at 15 %, inside what three of them stand
			hygro.error = 50.0
			farm._tick_enclosures(farm.tank_molt_days(species) * 2.0)
			if float(farm.enclosures[species]["molt_progress"]) != 0.0:
				return "Out of her climate she must not molt."
			hygro.error = 0.0
			for who: String in [HOST, GUEST]:
				farm._tick_enclosures(farm.tank_molt_days(species) * 0.5)
				if farm.is_enclosure_spool_ready(species) or commands.execute(who, COLLECT, [species]) != false:
					return "Half a molt gives nothing."
				farm._tick_enclosures(farm.tank_molt_days(species) * 0.5 + 0.0001)
				var before: int = farm.optical_silk_spools
				if commands.execute(who, COLLECT, [species]) != true or commands.execute(who, COLLECT, [species]) != false:
					return "%s must collect the spool once, and once only." % who
				if farm.optical_silk_spools != before + 1:
					return "One molt gives one spool, got %d." % (farm.optical_silk_spools - before)
			return "")
		if problem != "":
			return "%s: %s" % [species, problem]
	return ""


func test_a_guest_sees_the_spool_the_host_has() -> String:
	return _with_farm(func(host: GameStateScript, _commands: Node) -> String:
		host.catch_species(RUNNER)
		host._tick_enclosures(host.molt_days() + 0.0001)
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(host), guest)
		if problem == "" and not guest.is_enclosure_spool_ready(RUNNER):
			problem = "The guest must see the ready spool: %s" % [guest.enclosures]
		FarmCommands.guest = false
		guest.free()
		return problem)


## As saved before this: the Runner sat at the start, and the Drifter had finished with nobody to collect.
func test_an_older_save_starts_the_runner_and_gives_up_the_drifters_waiting_spool() -> String:
	return _with_farm(func(farm: GameStateScript, commands: Node) -> String:
		var old: Dictionary = farm.farm_to_dict()
		old["enclosures"] = {
			RUNNER: { "molt_progress": 0.0, "molt_stage": int(GameState.MoltStage.ACTIVE), "exuvia_until_day": 0 },
			DRIFTER: { "molt_progress": 1.0, "molt_stage": int(GameState.MoltStage.MOLTED), "exuvia_until_day": 0 },
		}
		old["enclosure_origins"] = { RUNNER: GameState.STATION_ORIGIN, DRIFTER: GameState.BELT_ORIGIN }
		var problem: String = farm.farm_from_dict(old)
		if problem != "":
			return "The save must load: %s" % problem
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			farm.get_sensor(id).error = 0.0
		if farm.is_enclosure_spool_ready(RUNNER) or commands.execute(HOST, COLLECT, [DRIFTER]) != true:
			return "The Runner owes nothing, and the Drifter's spool was waiting."
		farm._tick_enclosures(farm.molt_days() + 0.0001)
		return "" if farm.is_enclosure_spool_ready(RUNNER) and farm.is_enclosure_spool_ready(DRIFTER) else "Both must molt from here on.")


# --- The tanks in the dome -------------------------------------------------------

func test_a_tank_is_there_only_once_its_spider_is_caught() -> String:
	return await _dome(func(dome: Node) -> String:
		await _frame()
		var usable: Array[Clickable] = dome.call("usable_clickables")
		for species: String in SIX:
			var tank: Terrarium = _tanks(dome)[species]
			for click: Clickable in tank.find_children("*", "Clickable", true, false):
				if click.enabled or click.input_ray_pickable or click in usable:
					return "%s is not caught, so there is nothing to click." % species
			if tank.is_visible_in_tree():
				return "%s is not caught, so her tank must not hang there." % species
			GameState.catch_species(species)
			if not tank.is_visible_in_tree() or not tank.tarantula.visible or not GuestTanks.inspect_of(tank) in dome.call("usable_clickables"):
				return "%s is caught, so her tank must be there to look at." % species
			if tank.spool_pickup.enabled:
				return "%s has no spool yet." % species
		return "", [] as Array[String])


func test_each_spider_looks_like_herself_and_faces_the_room() -> String:
	return await _dome(func(dome: Node) -> String:
		for species: String in SIX:
			var tank: Terrarium = _tanks(dome)[species]
			var parts: Array[Node] = tank.tarantula.get_children()
			if parts.size() != 1 or tank._model != parts[0]:
				return "%s: one model and no other belongs in her tank, got %s." % [species, parts]
			if RareSpiderLook.has_look(species) != (parts[0].name == &"RareSpider"):
				return "%s has the wrong model." % species
			if absf(Mood.new()._off_the_wall(tank)) < 120.0:
				return "%s has her back to the room." % species
		return "")


func test_a_look_and_a_pickup_from_the_dome() -> String:
	return await _dome(func(dome: Node) -> String:
		var hint: Label = dome.get_node("%HintLabel")
		for species: String in SIX:
			var tank: Terrarium = _tanks(dome)[species]
			var said: Array[String] = []
			# An error inside her tolerance, hidden by a bad standard, changes no word.
			for error: float in [0.0, 1.4]:
				Mood.new()._hidden(GameState.HYGROMETER_ID, error)
				await _frame()  # two toasts in one frame would stack
				GuestTanks.inspect_of(tank).activate()
				said.append(hint.text)
			if not said[0].contains(Substrates.species_name(species)) or not said[0].contains("likes (") or said[0] != said[1]:
				return "%s: the look says '%s', then '%s'." % [species, said[0], said[1]]
			_molted(species)
			if not tank.spool_pickup.visible or not tank.spool_pickup.enabled or not tank.tarantula.visible or tank.exuvia.visible:
				return "%s: a finished web shows the spool, and she stays in sight, with no husk." % species
			var before: int = GameState.optical_silk_spools
			tank.spool_pickup.activate()
			await _frame()
			tank.spool_pickup.activate()
			await _frame()
			if GameState.optical_silk_spools != before + 1 or tank.spool_pickup.visible or not tank.tarantula.visible:
				return "%s: the click must pick up one spool." % species
			if not hint.text.contains(Substrates.species_name(species)):
				return "%s: the pickup says '%s'." % [species, hint.text]
		return "")


func test_they_sulk_with_the_rest_and_reduced_effects_go_straight_to_the_pose() -> String:
	return await _dome(func(dome: Node) -> String:
		GameSettings.set_reduced_effects(true)
		var problem: String = ""
		var most: float = GameState.hygrometer.max_error
		GameState.hygrometer.max_error = 50.0  # past what the hardiest of them stands
		Mood.new()._hidden(GameState.HYGROMETER_ID, 25.0)
		for species: String in SIX:
			var tank: Terrarium = _tanks(dome)[species]
			tank._process(0.01)
			if not tank.is_sulking() or tank._sulk != 1.0:
				problem = "%s must be facing the wall at once." % species
			await _frame()
			GuestTanks.inspect_of(tank).activate()
			if problem == "" and not (dome.get_node("%HintLabel") as Label).text.contains(SpiderMood.DISPLAY_FINE):
				problem = "%s: a look must say how she is." % species
		Mood.new()._hidden(GameState.HYGROMETER_ID, 0.0)
		for species: String in SIX:
			var tank: Terrarium = _tanks(dome)[species]
			tank._process(0.01)
			if problem == "" and (tank.is_sulking() or tank._sulk != 0.0 or tank._hop_left != 0.0):
				problem = "%s must turn back at once, with no hop." % species
		GameState.hygrometer.max_error = most
		GameSettings.set_reduced_effects(false)
		return problem)


func test_a_parent_is_away_while_in_the_pairing_tank() -> String:
	return await _dome(func(dome: Node) -> String:
		for species: String in SIX:
			var spider: Node3D = _tanks(dome)[species].tarantula.get_child(0)
			GameState.pairing_state["parents"] = [species, "curlyhair"]
			GameState.pairing_changed.emit()
			var away: bool = not spider.visible
			GameState.pairing_state["parents"] = []
			GameState.pairing_changed.emit()
			if not away or not spider.visible:
				return "%s must leave her tank for the pairing, and come back." % species
		return "")


func test_a_parent_is_away_already_when_the_dome_opens() -> String:
	return await _dome(func(_first: Node) -> String:
		GameState.pairing_state["parents"] = [RUNNER, "curlyhair"]
		var dome: Node = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(dome)
		var here: bool = (_tanks(dome)[RUNNER].tarantula.get_child(0) as Node3D).visible
		dome.free()
		GameState.pairing_state["parents"] = []
		return "" if not here else "The Runner is in two tanks at once.")


# --- Where they hang -------------------------------------------------------------

func test_the_pad_reaches_every_tank_and_every_spool() -> String:
	var all: Array[String] = []
	all.assign(GameState.CATCHABLE.map(func(id: StringName) -> String: return String(id)))
	return await _dome(func(dome: Node) -> String:
		for ready: bool in [false, true]:
			if ready:
				for species: String in SIX:
					_molted(species)
			await _frame()
			var reached: Array[Clickable] = LabPad.new()._reach(dome)
			for species: String in SIX:
				var tank: Terrarium = _tanks(dome)[species]
				if not GuestTanks.inspect_of(tank) in reached or (tank.spool_pickup in reached) != ready:
					return "%s: with spools %s the pad does not reach the right things." % [species, ready]
			for item: Clickable in dome.call("usable_clickables"):
				if not item in reached:
					return "With the six in, the pad no longer reaches %s." % item.name
		return "", all)


## The box a clickable covers on a 1920 x 1080 screen, from its shape's corners.
func _on_screen(camera: Camera3D, item: Clickable) -> Rect2:
	var node: CollisionShape3D = item.find_children("*", "CollisionShape3D", true, false)[0]
	var half: Vector3 = node.shape.get_debug_mesh().get_aabb().size / 2.0
	var out := Rect2()
	for i: int in 8:
		var corner := Vector3(half.x if i & 1 else -half.x, half.y if i & 2 else -half.y, half.z if i & 4 else -half.z)
		var at: Vector3 = camera.global_transform.affine_inverse() * (node.global_transform * corner)
		var scale: float = 540.0 / tan(deg_to_rad(camera.fov / 2.0)) / -at.z
		var point := Vector2(960.0 + at.x * scale, 540.0 - at.y * scale)
		out = Rect2(point, Vector2.ZERO) if i == 0 else out.expand(point)
	return out


func test_no_tank_hides_another_thing_to_click_or_stands_in_anyones_way() -> String:
	var all: Array[String] = []
	all.assign(GameState.CATCHABLE.map(func(id: StringName) -> String: return String(id)))
	return await _dome(func(dome: Node) -> String:
		var camera: Camera3D = dome.get_node("Camera3D")
		var panel: Control = dome.get_node("UI/StatusPanel")
		var screen := Rect2(0.0, 0.0, 1920.0, 1080.0)
		for species: String in SIX:
			_molted(species)
		for species: String in SIX:
			var tank: Terrarium = _tanks(dome)[species]
			if tank.global_position.y - GuestTanks.CARD_HEIGHT < 2.4:
				return "%s hangs at head height." % species
			for mine: Clickable in [GuestTanks.inspect_of(tank), tank.spool_pickup]:
				var spot: Rect2 = _on_screen(camera, mine)
				if not screen.encloses(spot) or spot.intersects(Rect2(panel.position, panel.size)):
					return "%s: the %s is off the screen or under the status panel: %s." % [species, mine.name, spot]
				for other: Clickable in dome.find_children("*", "Clickable", true, false):
					if tank.is_ancestor_of(other) or not other.is_visible_in_tree():
						continue
					# The boxes are a little larger than what is drawn, so neighbors may just touch.
					var theirs: Rect2 = _on_screen(camera, other)
					if spot.intersection(theirs).get_area() > 0.1 * minf(spot.get_area(), theirs.get_area()):
						return "%s: the %s covers %s." % [species, mine.name, dome.get_path_to(other)]
		return "", all)


# --- The cards -------------------------------------------------------------------

## Each card's two lines are a dome sign's: light letters on a thick dark edge, as large as a sign
## or as its board holds, at the normal and the largest text size, and never off the board.
func test_every_card_can_be_read_and_stays_on_its_board() -> String:
	var all: Array[String] = []
	all.assign(GuestTanks.GUESTS.map(func(guest: Dictionary) -> String: return guest["id"]))
	var held: float = GameSettings.text_size()
	var problem: String = ""
	for size: float in [1.0, 1.25]:
		if problem != "":
			break
		problem = await _dome(func(dome: Node) -> String:
			GameSettings.set_text_size(size)
			await _frame()
			await _frame()
			var camera: Camera3D = dome.get_viewport().get_camera_3d()
			for guest: Dictionary in GuestTanks.GUESTS:
				var tank: Terrarium = _tanks(dome)[guest["id"]]
				var room: float = GuestTanks.card_width(guest)
				var last_low: float = INF
				for key: String in ["name", "from"]:
					var line: ZoomLabel = null
					for label: Node in tank.find_children("*", "Label3D", false, false):
						if (label as Label3D).text == guest[key]:
							line = label as ZoomLabel
					if line == null:
						return "%s has no line %s in the signs' look." % [guest["id"], guest[key]]
					if line.modulate.get_luminance() < 0.5 or line.outline_modulate.get_luminance() > 0.1 or line.outline_size < 0.35 * line.font_size:
						return "%s has no light letters on a thick dark edge." % line.text
					var em: float = line.font_size * line.pixel_size * line.scale.y
					var tall: float = em * GuestTanks.CardLine.TALL
					var px: float = tall / ZoomLabel.view_height_m(camera, line.global_position) * 720.0
					if px < (10.8 if key == "name" else 8.5):
						return "%s is %.1f px tall." % [line.text, px]
					if (line._words_px().x - line.outline_size * 0.5) * line.pixel_size * line.scale.x > room + 0.001:
						return "%s is wider than its board." % line.text
					var top: float = line.position.y + tall * 0.5
					var low: float = line.position.y - tall * 0.5
					if top > 0.01 or low < -GuestTanks.CARD_HEIGHT - 0.01 or top > last_low + 0.01:
						return "%s is from %.3f to %.3f m, off its board or over the name." % [line.text, low, top]
					last_low = low
			return "", all)
	GameSettings.set_text_size(held)
	return problem
