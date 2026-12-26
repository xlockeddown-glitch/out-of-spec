extends RefCounted

const S := preload("res://scripts/quest/fizz_survey.gd")
const Town := preload("res://tests/test_twelve_hundred_tall.gd")
const Net := preload("res://tests/test_nine_out_of_ten_coop.gd")
const ID := S.ID
var keys := preload("res://tests/test_side_card_ui.gd").new()
var town := Town.TownTest.new()
var pad: bool
var page: SideCardUI

func test_count_every_outcome() -> String:
	var total := int(pow(3, 11))
	var mean := 0
	var four := 0
	var eight := 0
	for outcome: int in total:
		var n := outcome
		var hits := 0
		for person: int in 11:
			if n % 3 == 0:
				hits += 1
			n = floori(n / 3.0)
		mean += hits
		four += int(hits >= 4)
		eight += int(hits >= 8)
	if absf(S.tail(4) - float(four) / total) > 1e-10 or absf(S.tail(8) - float(eight) / total) > 1e-10:
		return "The binomial tails disagree with counting."
	var notes: String = " ".join(S.card({"stage": "tasted", "found": 1}, false).lines)
	for word: String in ["4 of 11", "1 time in 3", "%.1f of 11" % (float(mean) / total),
			"4 or more %d %%" % roundi(100.0 * four / total), "8 or more", "less than 1 %"]:
		if not notes.contains(word):
			return "Missing %s in %s." % [word, notes]
	return ""

func test_every_hint_and_hour() -> String:
	return Town.Duel.new()._with(func(farm: Node, who: String) -> String:
		Town.Offers._before_goat(farm)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before Asterisk came home."
		Town.Offers._before_survey(farm)
		farm.side_quests()
		for task: Array in Net.TASKS:
			Town.stand(farm, who, task[2])
			var wall: bool = task[2] == S.WALL
			if task[0] == &"side_answer":
				var hints: Dictionary = {10: "horns", 9: "hats", 2: "goat", 0: "other"} if wall else {1: "guess", 3: "proof"}
				for miss: int in hints:
					var now: float = GameClock.elapsed_days
					var reply: Dictionary = farm.side_answer(ID, float(miss), who)
					var hint := S.result(hints[miss])
					if reply.ok or reply.line != hint or hint not in S.card(farm.side_state[ID], wall).lines:
						return "Missing paid hint %s in %s." % [hint, reply]
					if absf((GameClock.elapsed_days - now) * 1440 - 60) > 1e-7:
						return "Wrong cost for %s." % miss
			var before: float = GameClock.elapsed_days
			if not farm.call(task[0], ID, task[1], who).ok or before != GameClock.elapsed_days:
				return "Host failed at %s." % [task]
		return _saved_choice(farm))

func _saved_choice(farm: Node) -> String:
	var save: Dictionary = Town.Offers.new()._saved(farm)
	var copy: Node = Town.Offers.new()._farm()
	var issue: String = copy.farm_from_dict(save)
	if issue == "" and (copy.side_state != farm.side_state or not QuestEngine.is_done(copy, ID)):
		issue = "Lost the poster on load."
	copy.free()
	return issue

func _stand(hub: HullabalooHub, at: Vector2) -> void:
	hub.walker.position = HullabalooTown.spot(at + Vector2(0, -2))
	hub.camera.global_position = hub.camera._desired_position()
	CoopWalkers.moon_moved(Shuttle.HULLABALOO, hub.walker.position, 0, 0)

func _open(hub: HullabalooHub, wall: bool) -> String:
	if is_instance_valid(page):
		page.free()
	_stand(hub, S.WALL if wall else S.TABLE)
	var click: Clickable = hub.survey.clicks[0 if wall else 1]
	if hub._keyboard_pick() != click:
		return "No prompt at " + click.hint
	hub._update_verb_prompt(click)
	var body := hub.survey.wall if wall else hub.survey.table
	var top := body.global_position + Vector3.UP * (4.85 if wall else 1.52)
	if hub._verb_prompt.get_rect().end.y > hub.camera.unproject_position(top).y:
		return "The prompt covers " + click.hint
	click.activate()
	await town._frames()
	for child: Node in hub.get_children():
		if child is SideCardUI:
			page = child
	if not is_instance_valid(page) or page.quest != ID or keys.root.gui_get_focus_owner() != page._again:
		return "No safe first focus at " + click.hint
	return Town.TownTest.TextSize.new()._outside(page)

func _press(steps: int, twice: bool = true) -> void:
	page._hold_until = 0
	for i: int in steps:
		keys._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if pad else -1)
	keys._press(KEY_ENTER, JOY_BUTTON_A if pad else -1)
	if twice:
		keys._press(KEY_ENTER, JOY_BUTTON_A if pad else -1)
	await town._frames()

func _number(digit: int) -> void:
	if pad:
		await _press(2 if digit == 1 else 10, false)
		await _press(13 if digit == 1 else 5)
	else:
		keys._press(KEY_DOWN)
		keys._press(KEY_1 if digit == 1 else KEY_9)
		await _press(0)

func _sites(hub: HullabalooHub) -> String:
	var land := preload("res://tests/test_hullabaloo_land.gd").new()
	var surface := land._ground(hub.get_node("Town"))
	var triangles := 0
	var draws := 0
	for part: GeometryInstance3D in hub.survey.find_children("*", "GeometryInstance3D", true, false):
		draws += 1
		if part is MeshInstance3D:
			triangles += MoonKit.triangles(part.mesh)
		elif part is MultiMeshInstance3D:
			triangles += MoonKit.triangles(part.multimesh.mesh) * part.multimesh.instance_count
		elif part is Label3D:
			triangles += 2 * part.text.length()
	print("Survey including label allowance: ", triangles, " triangles, ", draws, " pieces.")
	for body: StaticBody3D in [hub.survey.wall, hub.survey.table]:
		if body.input_ray_pickable or not body.collision_layer:
			return "The mouse or walker hits the wrong box."
		var box := (body.get_child(0) as CollisionShape3D).shape.get_debug_mesh().get_aabb()
		for x: int in 21:
			for z: int in 9:
				var p := Vector2(body.position.x + box.size.x * (x / 20.0 - 0.5), body.position.z + box.size.z * (z / 8.0 - 0.5))
				if absf(land._down(surface, p)) > 0.001 or p.length() >= HullabalooTown.ROAD_M.x:
					return "The survey overlaps the road or leaves the ground at %s." % p
	for click: Clickable in hub.survey.clicks + [hub.person_clicks.fizz, hub.person_clicks.otto]:
		var pixel := hub.camera.unproject_position(click.global_position)
		var start := hub.camera.project_ray_origin(pixel)
		var ray := PhysicsRayQueryParameters3D.create(start, start + hub.camera.project_ray_normal(pixel) * hub.camera.far, 8)
		ray.collide_with_areas = true
		if hub.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != click:
			return "Can't point at " + click.hint
	return ""

func _town(hub: HullabalooHub, _left: Array[String]) -> String:
	var stand := hub.survey
	if stand.visible or stand.wall.collision_layer or stand.clicks[0].enabled:
		return "The poster arrived before the offer."
	Town.Offers._before_survey(GameState)
	GameState.side_quests()
	var cells: Dictionary[Vector2, bool] = await town._walkable(hub, true)
	for key: String in hub._spots():
		var near: float = town._go_to(hub, key, cells)
		if near > (S.REACH if key in ["wall", "table"] else HullabalooHub.NEAR_M):
			return "Blocked route to " + key
	_stand(hub, S.WALL)
	var blocked := _sites(hub)
	if blocked != "":
		return blocked
	var hat: MeshInstance3D = hub.people.fizz.find_child("Bowler", true, false)
	if hat.visible or not stand.photos.is_visible_in_tree() or stand.photos.get_child_count() != 10 or stand.poster.text != S.line("old"):
		return "Wrong display on arrival."
	for name: String in FizzStand.HATS:
		if not stand.photos.has_node(NodePath(name)):
			return "Missing " + name
	_stand(hub, HullabalooHub.FIZZ_AT)
	hub.person_clicks.fizz.activate()
	if not hub._hint.text.contains(S.line("fizz")):
		return "Fizz didn't explain the customers."
	_stand(hub, HullabalooHub.OTTO_AT)
	hub.person_clicks.otto.activate()
	var issue := await _open(hub, true)
	if issue != "":
		return issue
	await _press(1)
	if page._number == null or page._number.text != "":
		return "Missed the photos or repeated a press."
	var saved: Dictionary = Town.Offers.new()._saved(GameState)
	var now: float = GameClock.elapsed_days
	await _number(9)
	if absf(GameClock.elapsed_days - now - SideCase.WRONG_DAYS) > 1e-9:
		return "A double press should cost just one hour."
	issue = await _open(hub, true)
	if issue != "" or S.line("hats") not in page._said:
		return "Lost the hat hint. " + issue
	page._number.text = "42"
	issue = GameState.farm_from_dict(saved)
	if issue != "" or page._number.text != "" or S.line("hats") in page._said:
		return "Earlier load left a hint or draft. " + issue
	GameState.player_places[GameState.local_player_id] = [Shuttle.HULLABALOO, 0]
	_stand(hub, S.WALL)
	await _number(1)
	if GameState.side_state[ID].stage != "seen":
		return "The town didn't see one person."
	issue = await _open(hub, false)
	if issue != "":
		return issue
	var book: Dictionary = GameState.side_state.duplicate(true)
	now = GameClock.elapsed_days
	await _press(2)
	if book != GameState.side_state or now != GameClock.elapsed_days or page._shell.note.text != PlayerText.glue(S.line("first")):
		return "Pouring before shuffling must be free and change nothing."
	await _press(1)
	if GameState.side_state[ID].stage != "shuffled" or stand.counters.visible:
		return "Shuffling counted too soon."
	await _press(1)
	if not stand.counters.is_visible_in_tree() or stand.counters.get_node("Found").multimesh.instance_count != 4 \
			or stand.counters.get_node("Missed").multimesh.instance_count != 7:
		return "Expected four found and seven missed."
	for pile: MultiMeshInstance3D in stand.counters.find_children("*", "MultiMeshInstance3D", false, false):
		if pile.multimesh.transform_format != MultiMesh.TRANSFORM_3D:
			return "Counters cannot lie on the table in a 2D multimesh."
	await _press(3)
	issue = await _open(hub, false)
	if issue != "" or S.line("proof") not in page._said or absf(GameClock.elapsed_days - now - SideCase.WRONG_DAYS) > 1e-9:
		return "Lost the second paid hint. " + issue
	await _press(2)
	issue = await _open(hub, true)
	if issue != "":
		return issue
	await _press(2 if pad else 1)
	var pick := "four" if pad else "worse"
	if not QuestEngine.is_done(GameState, ID) or not hat.visible or stand.photos.visible or not stand.counters.is_visible_in_tree() or stand.poster.text != S.line(pick):
		return "Missing the new poster, counters or bowler for " + pick
	page.free()
	var again := (load(SceneSwitcher.HULLABALOO_SCENE) as PackedScene).instantiate() as HullabalooHub
	keys.root.add_child(again)
	var worn: MeshInstance3D = again.people.fizz.find_child("Bowler", true, false)
	var kept: bool = worn.is_visible_in_tree() and again.survey.poster.text == S.line(pick) and not again.survey.photos.visible
	again.free()
	return "" if kept else "Lost the bowler or poster on returning to town."

func test_real_card_and_town() -> String:
	keys.root = (Engine.get_main_loop() as SceneTree).root
	var held: Array = [keys.root.size, keys.root.content_scale_size, keys.root.content_scale_aspect, keys.root.content_scale_factor, Controls.last_device]
	keys.root.size = Vector2i(1280, 800)
	GameSettings.fill(keys.root)
	keys.root.content_scale_factor = 1.25
	var issue := ""
	for device: bool in [false, true]:
		pad = device
		issue = await town._on(_town)
		if issue != "":
			break
	keys.root.size = held[0]
	keys.root.content_scale_size = held[1]
	keys.root.content_scale_aspect = held[2]
	keys.root.content_scale_factor = held[3]
	Controls.last_device = held[4]
	return issue
