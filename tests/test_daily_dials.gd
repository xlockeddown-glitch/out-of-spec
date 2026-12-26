extends RefCounted

const D := preload("res://scripts/quest/daily_dials.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const World := preload("res://tests/test_claim_world.gd")
const Text := preload("res://tests/test_text_size.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const Cost := preload("res://tests/test_mine_and_camp_look.gd")
const LANDED: Dictionary = preload("res://tests/test_ring_case.gd").LANDED
const STAND: Dictionary[String, Vector3] = {
	"quiet_warm": Vector3(4.92, 0, 3.22), "hut_cold": Vector3(-3.23, 0, 0.54),
	"garden_damp": Vector3(3.85, 0, 4.26),
}

func test_four_hundred_days_of_choices() -> String:
	for id: String in D.SPOTS:
		var dial: Dictionary = D.row(id)
		if dial.is_empty() or D.last(dial) != 20 or dial.words.size() != 3:
			return "Incomplete scale for " + id
		for world: int in [-1, 0, 711, 9223372036854775807, 4294967297]:
			var before: int = D.reading(world, dial, 0)
			for day: int in range(1, 401):
				var tick: int = D.reading(world, dial, day)
				var options: Array[int] = D.choices(world, dial, day)
				if tick == before or tick < 3 or tick > 17 or not is_equal_approx(D.number(dial, tick).replace(SP811.MINUS, "-").to_float(), dial.low + dial.mark * tick):
					return "%s off scale or repeated on %d" % [id, day]
				if options.size() != 3 or options.count(tick) != 1 or options != D.choices(world, dial, day):
					return "%s missing the right choice on day %d: %s" % [id, day, options]
				var gaps: Array[int] = []
				for option: int in options:
					if option < 0 or option > 20:
						return "Answer off scale."
					gaps.append(absi(option - tick))
				gaps.sort()
				if gaps != [0, 1, 5]:
					return "Wrong near misses for " + id
				before = tick
	return ""

func test_the_book_starts_empty_and_rolls_seven_days() -> String:
	for id: String in D.SPOTS:
		var dial: Dictionary = D.row(id)
		for day: int in range(1, 15):
			for written: bool in [false, true]:
				var strip: Array[int] = D.book(711, dial, day, written)
				if strip.size() != 7 or strip.count(-1) != maxi(0, 7 - day) + int(not written):
					return "Wrong number of entries."
				for i: int in 7:
					var at: int = day - 6 + i
					if at > 0 and (i < 6 or written) and strip[i] != D.reading(711, dial, at):
						return "Wrong day on the strip."
	return ""

func _open(farm: Farm) -> void:
	farm.groundfall_state = LANDED.duplicate(true)
	farm.quiet_state = {"step": 13, "met": true, "fed": true, "letters": true, "asks": 2,
		"watch": true, "m4": true, "m2": true, "m1": true, "dead": 200, "most": 5000, "alarm": 4000}
	farm.hut_state.done = 1
	farm.side_state[WatchesQuest.ID].stage = "chosen"
	farm.quest_state[WatchesQuest.ID] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": 1}

func test_story_gates_wrong_answers_and_one_payment_per_day() -> String:
	return preload("res://tests/test_claim_case.gd").new()._with_farm(func(farm: Farm, walkers: Node) -> String:
		_open(farm)
		farm.groundfall_state.day = -1
		farm.quiet_state.alarm = 0
		farm.hut_state.done = -1
		farm.side_state[WatchesQuest.ID].stage = "timed"
		farm.quest_state[WatchesQuest.ID].done = -1
		for id: String in D.SPOTS:
			if D.is_open(farm, id):
				return id + " open too soon."
		_open(farm)
		for id: String in D.SPOTS:
			var dial: Dictionary = D.row(id)
			var who: String = farm.local_player_id
			if id == "camp_glass":
				walkers.stand(who, D.SPOTS[id])
			else:
				var at: Vector3 = STAND[id]
				walkers.enter_area(who, dial.place, [at.x, 0.0, at.z, 0.0, 0.0])
			for day: int in [7, 8, 9, 10]:
				GameClock.elapsed_days = day - 1
				var xp: int = farm.skill_xp("uncertainty")
				var right: int = D.reading(farm.world_seed, dial, day)
				var book: Dictionary = farm.dial_days.duplicate(true)
				var money: int = farm.credits
				for choice: int in D.choices(farm.world_seed, dial, day):
					if choice != right and farm.read_dial(id, day, choice).line != D.line("hint"):
						return "No hint at " + id
				if farm.dial_days != book or farm.skill_xp("uncertainty") != xp or farm.credits != money or GameClock.elapsed_days != day - 1:
					return "A wrong answer cost something."
				var reply: Dictionary = farm.read_dial(id, day, right)
				if reply.line != D.line("written") + " " + dial.words[(day - 7) % 3]:
					return "Wrong line for day %d." % day
				if not reply.ok or farm.skill_xp("uncertainty") != xp + 15:
					return "First payment wrong at " + id
				if farm.read_dial(id, day, right).line != D.line("again") or farm.skill_xp("uncertainty") != xp + 15:
					return "Paid twice at " + id
		return "")

func test_old_broken_and_rewound_books() -> String:
	return preload("res://tests/test_claim_case.gd").new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		var who: String = farm.local_player_id
		farm.dial_days = {who: {"hut_cold": 0, "quiet_warm": 7}}
		var save: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if farm.farm_from_dict(save) != "" or farm.dial_days != save.dial_days:
			return "Lost a day."
		GameClock.elapsed_days = 0
		save.dial_days[who].merge({"camp_glass": 1.0, "garden_damp": -1, "fake": 0})
		save.dial_days["unknown"] = {"quiet_warm": 1}
		if farm.farm_from_dict(save) != "" or farm.dial_days != {who: {"hut_cold": 0, "quiet_warm": 1}}:
			return "Did not trim broken days."
		for broken: Variant in [false, null, [], {who: "oops"}, {who: {"quiet_warm": true}}]:
			save.dial_days = broken
			if farm.farm_from_dict(save) != "" or not farm.dial_days.is_empty():
				return "Broken book survived."
		save.erase("dial_days")
		return "" if farm.farm_from_dict(save) == "" and farm.dial_days.is_empty() else "Old farm lost.")

func test_card_with_keys_at_both_text_sizes() -> String:
	var world := World.new()
	for size: float in [GameSettings.TEXT_SIZES.front(), GameSettings.TEXT_SIZES.back()]:
		var saved: Dictionary = world._saved()
		var why: String = await Text.new()._at(size, func() -> String:
			return await Yard.new()._held(func() -> String:
				_open(GameState)
				for id: String in STAND:
					GameClock.elapsed_days = 5.99
					var scene: WalkAreaScene = Yard.new()._scene(D.row(id).place)
					scene.walker.position = STAND[id]
					await world._frames(5)
					var issue: String = await _read(world, scene, id)
					scene.free()
					if issue != "":
						return id + " " + issue
				return ""))
		world._put_back(saved)
		if why != "":
			return why
	return ""

func _key(world: World, code: Key) -> void:
	world._tree().root.push_input(world._press(code))
	await world._frames(3)

func _sight(camera: Camera3D, prop: DailyDialProp) -> String:
	# Look from the play camera through the hub. Ignore scenery behind the dial.
	var hub: Vector3 = prop.global_position + camera.global_basis.z * 0.16
	var eye: Vector3 = camera.project_ray_origin(camera.unproject_position(hub))
	var room: Node = prop.get_parent()
	for part: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree() or part == prop.pointer or part.mesh == null:
			continue
		var local: Transform3D = part.global_transform.affine_inverse()
		if part.get_aabb().intersects_segment(local * eye, local * hub) == null:
			continue
		var mesh: TriangleMesh = part.mesh.generate_triangle_mesh()
		if mesh != null and not mesh.intersect_segment(local * eye, local * hub).is_empty():
			return "Hidden by " + str(part.name)
	return ""

func _read(world: World, scene: Node, id: String) -> String:
	var prop: DailyDialProp = scene.find_child("DailyDial", true, false)
	if prop == null or not prop.is_visible_in_tree():
		return "No prop."
	var cost: Vector2i = Cost.new()._cost(prop)
	print("%s draws and triangles %s" % [id, cost])
	if cost.x != 1 or cost.y > 1500:
		return "Over budget."
	var camera: Camera3D = scene.camera if scene is WalkAreaScene else scene._world_camera
	if not camera.is_position_in_frustum(prop.global_position):
		return "Outside the play camera."
	var hidden: String = _sight(camera, prop)
	if hidden != "":
		return hidden
	if scene is WalkAreaScene:
		var stand: Vector3 = scene.walker.position
		for target: Array in scene.area.targets():
			var at: Vector3 = scene.area.cell_to_world(target[2])
			# Even the edge of a station's reach keeps its old prompt.
			for i: int in 12:
				scene.walker.position = at + Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12) * (WalkArea.REACH_M - 0.001)
				if scene.nearest_target().get("hint", "").ends_with(D.row(id).prompt):
					return "Stole the prompt at " + str(target[1])
		scene.walker.position = stand
	var hint: String = scene.nearest_target().get("hint", "") if scene is WalkAreaScene else scene.verb_target().get("verb", "")
	if not hint.ends_with(D.row(id).prompt):
		return "Wrong prompt " + hint
	await _key(world, KEY_E)
	var page: DailyDialUI = scene.find_child("DailyDialUI", true, false)
	if page == null or page.written or Text.new()._outside(page) != "":
		return "No readable card."
	var before: Mesh = prop.pointer.mesh
	GameClock.elapsed_days = 6
	GameClock.guest_time_shown.emit()
	await world._frames(3)
	if page.day != 7 or page.note.text != D.line("fresh") or prop.pointer.mesh == before:
		return "Needle failed to move."
	var right: int = D.reading(GameState.world_seed, page.dial, 7)
	var answers: Array[int] = page.answers.duplicate()
	await _key(world, KEY_DOWN)
	if answers[0] == right:
		await _key(world, KEY_DOWN)
	await _key(world, KEY_ENTER)
	if page.note.text != D.line("hint") or page.answers != answers or Text.new()._outside(page) != "":
		return "Lost hint or choices. " + page.note.text
	for i: int in 4:
		if page.buttons[answers.find(right)].has_focus():
			break
		await _key(world, KEY_DOWN)
	await _key(world, KEY_ENTER)
	await _key(world, KEY_ENTER)
	if not is_instance_valid(page) or not page.written or not page.note.text.begins_with(D.line("written")) or Text.new()._outside(page) != "":
		return "Couldn't write safely."
	if page.note.text != D.line("written") + " " + page.dial.words[0]:
		return "Lost the day's words."
	await _key(world, KEY_ESCAPE)
	if is_instance_valid(page):
		return "Escape left the book open."
	await _key(world, KEY_E)
	page = scene.find_child("DailyDialUI", true, false)
	if page == null or not page.written or page.note.text != D.line("again"):
		return "Lost the receipt."
	await _key(world, KEY_ESCAPE)
	return ""

func test_camp_glass_and_hatch() -> String:
	for size: float in [GameSettings.TEXT_SIZES.front(), GameSettings.TEXT_SIZES.back()]:
		var why: String = await Text.new()._at(size, func() -> String:
			return await preload("res://tests/test_groundfall_ui.gd").new()._on_the_farm(_camp))
		if why != "":
			return why
	return ""

func _camp(world: World, farm: Node) -> String:
	var center := Vector2(-89.12, -4.1)
	for i: int in 24:
		var edge: Vector2 = center + Vector2.from_angle(TAU * i / 24) * 0.22
		var height: float = ClaimPatch.ground(edge).y - ClaimPatch.ground(Vector2(-89.2, -4.1)).y
		if height < -0.13 or height > 0.15 or not GroundfallCamp.footprint().has_point(edge):
			return "A side of the post misses the ground."
	GameClock.elapsed_days = 5.99
	GameClock.guest_time_shown.emit()
	GameState.groundfall_state = LANDED.duplicate(true)
	GameState.groundfall_changed.emit()
	await world._stand(Vector2(-88.3, -3.5))
	if not farm.verb_target().has("groundfall"):
		return "The dial took the hatch."
	await world._stand(Vector2(-89.1, -5.32))
	await world._tree().physics_frame
	farm._world_camera.follow_smoothing = 0
	farm._world_camera._process(0)
	var why: String = await _read(world, farm, "camp_glass")
	if why != "":
		return why
	# A rover parked beside the post keeps its own key and leaves E to the dial.
	await world._park(farm, Vector2(-92.6, -5.32))
	if not farm._walkers.rover_in_reach():
		return "The rover isn't beside the post."
	if not farm.verb_target().has("daily_dial"):
		return "A parked rover hid the dial. %s" % farm.verb_target()
	if not farm.walker_caption().ends_with(FarmWalkers.GET_IN_CAPTION):
		return "Lost the way back into the rover. " + farm.walker_caption()
	return ""
