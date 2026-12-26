extends RefCounted

const FarmTest: GDScript = preload("res://tests/test_look_closer.gd")
const Scenery: GDScript = preload("res://scripts/world/look_around.gd")
const HOST: String = "player_1"


func test_layout_and_cost() -> String:
	var fixture: RefCounted = FarmTest.new()
	return await fixture._on_farm(func(farm: Node) -> String:
		var at: Vector2 = FarmBoulders.position_of(&"RockA") + Vector2(3, 0)
		fixture._stand(at)
		var look: Scenery = farm._scenery
		var big: Array[Dictionary] = BigScatter.props(GameState.world_seed)
		var near: Array[Dictionary] = MapFillNear.layout(GameState.world_seed)
		var before: Array = [big.duplicate(true), near.duplicate(true)]
		var t: int = Time.get_ticks_usec()
		look.rebuild()
		print("LOOK build us ", Time.get_ticks_usec() - t)
		var hint: Label = farm._hover_hint
		var font: Font = hint.get_theme_font(&"font")
		var px: int = hint.get_theme_font_size(&"font_size")
		var width: float = hint.size.x / GameSettings.TEXT_SIZES[-1]
		for row: Dictionary in look.words.values():
			for line: Dictionary in row.lines:
				var full: String = row.name + ": " + line.text
				if full.length() > 110 or "[" in full:
					return full
				for word: String in full.split(" "):
					if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
						return "Too wide: " + word
		var found: Dictionary = {}
		for group: Array in look.fixed.values():
			for point: Dictionary in group:
				found[point.kind] = true
		if before != [big, near]:
			return "Look edited the shared layouts."
		for kind: String in look.words:
			if not found.has(kind):
				return "No place for " + kind
		var keys: Array = MapFillNear.SIZE.keys() + BigScatter.RECIPES.keys() + EnvScatter.ALLOWED_MODELS + ["patch"]
		for recipe: Array in OuterFill.RECIPES.values():
			for part: Array in recipe:
				keys.append(part[0])
		for group: Array in OuterFill.FILL.values():
			for part: Array in group:
				keys.append_array([part[0], part[2]])
		for key: String in keys:
			if key not in Scenery.SMALL and not look.kinds.has(key):
				return "No words for " + key
		var mesa: Vector2 = RelayArchLandmarks.arch_at()
		var cliff: Dictionary = look.nearest(mesa, 0.0)
		if cliff.get("kind") != "mesa" or cliff.half != RelayArchLandmarks.arch_half():
			return "Missing mesa or wrong footprint."
		var first: Dictionary = farm.verb_target().get("scenery", {})
		if first.get("kind") != "boulder":
			return "Missing farm boulder."
		for trial: int in 3:
			var start: int = Time.get_ticks_usec()
			for i: int in 1000:
				farm.verb_target()
			print("LOOK us ", (Time.get_ticks_usec() - start) / 1000.0)
		GameState.boulder_hits[&"RockA"] = GameState.BOULDER_HITS
		if look.nearest(at, 2.5).get("rock") == &"RockA":
			return "A broken boulder still answers."
		GameState.boulder_hits.erase(&"RockA")
		var fixed: Array = look.fixed.values()[0]
		var env: EnvDressing = look._env
		GameClock.elapsed_days = GameClock.elapsed_at_hour(22, 11)
		env.refresh_day()
		if look.daily.is_empty() or not is_same(fixed, look.fixed.values()[0]) or look.day != 22:
			return "The winter change should replace only the seasonal points."
		var plant: Dictionary = near.filter(func(piece: Dictionary) -> bool:
			return not piece.patch and String(piece.kind).trim_prefix("cute_fill_") not in Scenery.SMALL)[0]
		if look.nearest(plant.at, 2.5).get("at") != plant.at:
			return "The plant was missing before digging."
		var cell: Vector2i = Terrain.cell_at(plant.at)
		GameState.dug[cell] = 1
		if look.nearest(plant.at, 2.5).get("at") == plant.at:
			return "A dug piece still answers."
		GameState.dug.erase(cell)
		look.inspect(first)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 11)
		GameState.farm_loaded.emit()
		if look.day != 1 or env._seen_day != 1:
			return "Loading left winter plants on the spring farm."
		if not look._quiet.is_empty() or not look._order.is_empty() or is_same(fixed, look.fixed.values()[0]):
			return "Loading kept the old points or history."
		var other: int = GameState.world_seed + 1
		GameState.set_world_seed(other)
		GameState.farm_loaded.emit()
		await fixture._frames()
		if look.farm_seed != other or look.nearest(FarmBoulders.position_of(&"RockA"), 0.0).get("rock") != &"RockA":
			return "The joined farm missed its seeded boulder."
		return "")


func test_mesa_edge() -> String:
	var look: Scenery = Scenery.new()
	look.read_words(Scenery.FILE)
	var at: Vector2 = RelayArchLandmarks.arch_at()
	var half: Vector2 = RelayArchLandmarks.arch_half()
	look.add(look.fixed, "mesa", at, half)
	var edge: Vector2 = at + Vector2.RIGHT * (half.x + 2.5)
	if look.nearest(edge, 2.5).is_empty() or not look.nearest(edge + Vector2.RIGHT * 0.01, 2.5).is_empty():
		return "The mesa's last step must be measured from its edge."
	return ""


func test_sticky_and_quiet() -> String:
	var look: Scenery = Scenery.new()
	look.words = {"rock": {"name": "Rock", "lines": [{"text": "Rock."}]}}
	look.kinds["rock"] = "rock"
	var a: Dictionary = look.add(look.fixed, "rock", Vector2(-2, 0), Vector2.ONE)
	var b: Dictionary = look.add(look.fixed, "rock", Vector2(2, 0), Vector2.ONE)
	for x: float in [-0.3, 0.15, -0.01, 0.19, 0.25]:
		if not is_same(look.nearest(Vector2(x, 0), 2.5), b if x > 0.2 else a):
			return "The prompt changed at the wrong step, x = %s." % x
	look.inspect(b)
	if not look.nearest(Vector2.ZERO, 2.5).is_empty():
		return "A quick second press would read a neighbour."
	look.nearest(Vector2(8, 0), 2.5)
	if not is_same(look.nearest(b.at, 2.5), b):
		return "No Look on walking back."
	look.inspect(b)
	b.until -= Scenery.AGAIN_MS
	return "" if is_same(look.nearest(b.at, 2.5), b) else "Still quiet after the wait."


func test_missing_words() -> String:
	var look: Scenery = Scenery.new()
	for path: String in ["res://data/missing_look.json", "res://data/props.json", "res://project.godot"]:
		look.read_words(path)
		if not look.words.is_empty():
			return "Bad file accepted: " + path
	return ""


func test_lines_rotate() -> String:
	var look: Scenery = Scenery.new()
	look.read_words(Scenery.FILE)
	var count: int = 0
	for kind: String in look.words:
		var row: Dictionary = look.words[kind]
		var seen: Array[String] = []
		for line: Dictionary in row.lines:
			count += 1
			if look.allowed(line.get("when", "")):
				var text: String = look.line_for(kind)
				if text in seen:
					return "Repeated too soon: " + text
				seen.append(text)
		if seen.size() < 2 or look.line_for(kind) != seen[0]:
			return "Bad rotation: " + kind
	return "" if look.words.size() >= 16 and count >= 60 else "Too few lines."


func test_conditions_and_seeds() -> String:
	var look: Scenery = Scenery.new()
	look.read_words(Scenery.FILE)
	var held: float = GameClock.elapsed_days
	var first: Dictionary = {}
	var tags: Array[String] = []
	for seed_value: int in [0, 357]:
		look.farm_seed = seed_value
		for d: int in range(1, 29):
			look.day = d
			look._order.clear()
			for hour: float in [12.0, 22.0, 5.0]:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(d, hour)
				for kind: String in ["grass", "bush", "wind", "drift"]:
					for i: int in 4:
						var text: String = look.line_for(kind)
						if kind == "grass" and d == 1 and hour == 12 and i == 0:
							first[seed_value] = text
						for line: Dictionary in look.words[kind].lines:
							if not line.has("when") or not text.ends_with(line.text):
								continue
							var storm: bool = Weather.storm_on(seed_value, d)
							if not {"night": hour == 22, "dawn": hour == 5, "storm": storm, "clear": not storm}[line.when]:
								GameClock.elapsed_days = held
								return "At the wrong time: " + text
							if line.when not in tags:
								tags.append(line.when)
	GameClock.elapsed_days = held
	return "" if tags.size() == 4 and first.size() == 2 else "Missing conditions: %s" % [tags]


func test_on_foot_and_local() -> String:
	var f: RefCounted = FarmTest.new()
	return await f._on_farm(func(farm: Node) -> String:
		var look: Scenery = farm._scenery
		var at: Vector2 = FarmBoulders.position_of(&"RockA") + Vector2(3, 0)
		if farm.verb_target().has("scenery"):
			return "Driving."
		CoopWalkers.riding[HOST] = farm._rover.rover_id
		if farm.verb_target().has("scenery"):
			return "Riding."
		CoopWalkers.riding.clear()
		f._stand(at)
		GameState.tractor_job = GameState.TRACTOR_JOB_PICK_UP
		if farm.verb_target().has("scenery"):
			return "The errand."
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		farm._build_on = true
		if farm.verb_target().has("scenery"):
			return "Building."
		farm._build_on = false
		var panel: Control = Control.new()
		panel.add_to_group(QuestsUI.MODAL_GROUP)
		farm.add_child(panel)
		if farm.verb_target().has("scenery"):
			return "Open panel."
		panel.free()
		await f._frames(4)
		var ping: Dictionary = PingCase.clean()
		ping.lent = true
		GameState.second_state[PingCase.KEY] = ping
		GameState.quest_state[PingCase.QUEST_ID] = {"accepted": 1, "done": -1}
		if farm.verb_target().get("ping") != "map":
			return "The handheld map lost its verb."
		await f._press(&"interact")
		var screen: Node = f._tree().get_first_node_in_group(PingUI.GROUP)
		if screen == null or not farm._scenery._quiet.is_empty():
			return "E missed the map."
		screen.free()
		GameState.second_state.erase(PingCase.KEY)
		GameState.quest_state.erase(PingCase.QUEST_ID)
		await f._frames()
		var target: Dictionary = farm.verb_target()
		if target.get("verb") != "Look" or target.get("action") != &"interact" or not target.has("scenery"):
			return "No Look beside Rock A: %s" % target
		var point: Dictionary = target.scenery
		var saved: Dictionary = SaveGame.snapshot().duplicate(true)
		for i: int in 10:
			if i == 2:
				farm._update_verb_prompt()
				var click: InputEventMouseButton = InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				click.position = farm._verb_prompt.get_global_rect().get_center()
				f._tree().root.push_input(click, true)
				await f._frames()
			else:
				await f._press(&"interact", i == 1)
			if not f._hint(farm).begins_with("Boulder: ") or farm.verb_target().has("scenery"):
				return "Look %d failed or repeated: %s" % [i, f._hint(farm)]
			var line: String = f._hint(farm)
			await f._press(&"interact")
			if f._hint(farm) != line or CoopWalkers.REFUSAL in farm._hud._log_lines:
				return "A second press did something."
			point.until = 0
		return "" if saved == SaveGame.snapshot() else "Ten looks changed the save.")


func test_person_first() -> String:
	var f: RefCounted = FarmTest.new()
	return await f._on_farm(func(farm: Node) -> String:
		var bram: Vector3 = farm._npc_view.figure("bram").global_position
		farm._rover.global_position = bram + Vector3.LEFT * 14
		var at: Vector2 = f._flat(bram) + Vector2.RIGHT
		f._stand(at)
		farm._scenery.add(farm._scenery.fixed, "rock", at, Vector2.ONE)
		if farm._scenery.nearest(at, 2.5).is_empty():
			return "No competing scenery at Bram."
		if farm.verb_target().get("npc") != "bram":
			return "A closer rock took Bram's prompt."
		await f._press(&"interact")
		return "" if QuestsUI.other_panel_open(f._tree()) and farm._scenery._quiet.is_empty() else "E missed Bram.")


func test_other_verbs_first() -> String:
	var f: RefCounted = FarmTest.new()
	return await f._on_farm(func(farm: Node) -> String:
		var look: Scenery = farm._scenery
		var hen: Dictionary = ZoneDepth.find_in({"finds": farm._meetings.groups}, "chicks_0")
		var find: Dictionary = ZoneDepth.find_in({"finds": farm._forage.left}, "stone_0")
		var sign_state: Dictionary = StarCase.clean()
		sign_state.done = true
		GameState.second_state[StarCase.KEY] = sign_state
		GameState.quest_state[StarCase.QUEST_ID] = {"done": 1, "accepted": 1}
		var spots: Dictionary = {"meeting": hen.at, "forage": find.at, "star": StarCase.SIGN_AT,
			"eyepiece": MapFillNear.telescope(GameState.world_seed), "rover": FarmBoulders.position_of(&"RockA") + Vector2(3, 0)}
		for verb: String in spots:
			var at: Vector2 = spots[verb] + Vector2.RIGHT * 0.8
			f._stand(at)
			look.add(look.fixed, "rock", at, Vector2.ONE * 0.1)
			await f._frames(4)
			if verb == "rover":
				farm._rover.global_position = ClaimPatch.ground(at + Vector2.RIGHT * 4)
				await f._tree().physics_frame
			var target: Dictionary = farm.verb_target()
			if not target.has(verb) and not (verb == "rover" and target.get("action") == &"get_out_in"):
				return "%s lost the prompt to %s" % [verb, target.get("verb")]
			await f._press(&"interact")
			if not look._quiet.is_empty():
				return "E looked through " + verb
			if verb == "rover":
				await f._press(&"get_out_in")
				if CoopWalkers.on_foot():
					return "Could not get in beside scenery."
			if verb == "meeting" and not GameState.met_today(hen.id, HOST):
				return "E missed the hen."
			if verb == "forage" and find.id not in GameState.forage_taken_today():
				return "E missed the find."
			if verb == "star" and farm._hud._log_lines[-1] != StarCase.read_sign(GameState.second_state):
				return "E missed the sign."
			if verb == "eyepiece" and farm._hud._log_lines[-1] != StarPictures.sky(GameState):
				return "E missed the telescope."
		CoopWalkers.out.clear()
		var rover: RoverController = farm._rover
		rover.global_transform = Transform3D(Basis.IDENTITY, ClaimPatch.ground(FarmBoulders.position_of(&"RockA") + Vector2.DOWN * (rover.half_length_m + 2.3)))
		if rover._boulder_in_reach() == null or farm.verb_target().has("scenery"):
			return "The rover must be able to drill."
		await f._press(&"interact")
		var hits: int = GameState.boulder_hits.get(&"RockA", 0)
		await f._press(&"rover_till")
		for frame: int in 120:
			if GameState.boulder_hits.get(&"RockA", 0) > hits:
				return "" if look._quiet.is_empty() else "Look interrupted drilling."
			await f._tree().physics_frame
		return "The drill never hit the boulder.")


func test_remarks() -> String:
	var f: RefCounted = FarmTest.new()
	return await f._on_farm(func(farm: Node) -> String:
		var look: Scenery = farm._scenery
		var view: NpcView = farm._npc_view
		var bram: NpcFigure = view.figure("bram")
		var at: Vector2 = f._flat(bram.global_position)
		for id: String in ["lin", "bram", "kestrel"]:
			var lines: Array = look.remarks.get(id, [])
			if lines.size() < 5:
				return id + " has too little to say."
			for line: String in lines:
				if line.length() > 110 or "[" in line:
					return line
		var heard: int = 0
		for i: int in 16:
			if look.remark(view, at + Vector2.RIGHT * 6.1) != "":
				return "Beyond earshot."
		for i: int in 12:
			if look.remark(view, at + Vector2.RIGHT * 5.9).contains("BRAM:"):
				heard += 1
		if heard != 1:
			return "Expected one remark in an hour, got %d." % heard
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 12)
		bram.hide()
		for i: int in 4:
			if look.remark(view, at) != "":
				return "A hidden resident spoke."
		bram.show()
		for i: int in 4:
			if look.remark(view, at) != "":
				return ""
		return "No remark in the next hour.")
