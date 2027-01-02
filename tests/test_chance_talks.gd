extends RefCounted
## Slice 1054: now and then somebody is down in a cave or out at the belt, and has something to say.
## Slice 1251: each cave has a second visitor, on other days than the first.

const Deposits: GDScript = preload("res://tests/test_crawl_deposits.gd")
const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const World: GDScript = preload("res://tests/test_claim_world.gd")
const Signs: GDScript = preload("res://tests/test_place_signs.gd")
const PanelPad: GDScript = preload("res://tests/test_panel_pad.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const BELT: String = ChanceTalk.BELT
## How every question the player can ask begins.
const ASKING: Array[String] = ["What", "What's", "Are", "Could", "Why", "Where", "Did", "Is", "Would", "How", "Should", "Does", "Has", "Can", "Can't", "Do", "Have", "Who", "Which", "When", "Will"]
const CAVES: Array[String] = ["mine_crawl", "lava_crawl", "aquifer_crawl", "ice_crawl", "valles_crawl", "olympus_crawl", "polar_crawl"]
## Who came before slice 1251, where they went, and the talks that players may have heard by then.
const FIRST: Dictionary[String, Array] = {
	"ilse": ["mine_crawl", "lava_crawl", "olympus_crawl"],
	"noor": ["aquifer_crawl", "ice_crawl", "polar_crawl"],
	"mungo": ["valles_crawl", BELT, ""],
}
const FIRST_TALKS: Dictionary[String, Array] = {
	"mine_crawl": ["school", "cores", "lever", "hen"],
	"lava_crawl": ["warm", "echo", "goats", "glass"],
	"olympus_crawl": ["air", "pumice", "poem"],
	"aquifer_crawl": ["bottles", "grit", "eel", "steps"],
	"ice_crawl": ["cold", "heater", "mirrors", "frost"],
	"polar_crawl": ["snow", "mug", "thermometers", "cores"],
	"valles_crawl": ["walk", "winch", "slip", "berries"],
	BELT: ["wait", "weights", "lumps", "mail"],
}

var _net: Net = Net.new()


func _places() -> Array[String]:
	var out: Array[String] = CAVES.duplicate()
	out.append(BELT)
	return out


## The first day from 5 on with somebody in `place`, and at `cell` if one is given.
func _day(world_seed: int, place: String, cell: Variant = null) -> int:
	for day: int in range(5, 400):
		var row := ChanceTalk.at_place(world_seed, day, place)
		if not row.is_empty() and (cell == null or row.cell == cell):
			return day
	return -1


func _cells(place: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Array in ChanceTalk.value("places/%s/cells" % place):
		out.append(Vector2i(cell[0], cell[1]))
	return out


# --- Where and when -------------------------------------------------------------------------

func test_at_most_about_every_other_day_and_the_same_for_everybody() -> String:
	for world_seed: int in [0, 7, 384, 424242]:
		var count: Dictionary[String, int] = {}
		var came: Dictionary[String, Array] = {}
		for day: int in 360:
			var today := ChanceTalk.for_day(world_seed, day)
			if today != ChanceTalk.for_day(world_seed, day):
				return "Day %d was dealt twice." % day
			var met: Array = []
			for place: String in today:
				var row := today[place]
				if row.who in met or place not in ChanceTalk.PEOPLE[row.who] or row.cell not in _cells(place):
					return "Day %d: %s at %s." % [day, row, place]
				met.append(row.who)
				count[place] = count.get(place, 0) + 1
				if row.who not in came.get_or_add(place, []):
					came[place].append(row.who)
				for m: Dictionary in Meetings.cave_for_day(world_seed, day):
					if m.area == place and Vector2(m.cell).distance_to(row.cell) < ChanceTalk.APART:
						return "Day %d: %s stands on the %s." % [day, row.who, m.kind]
		for place: String in _places():
			if count.get(place, 0) < 75 or count[place] > 200:
				return "%s had company on %d of 360 days." % [place, count.get(place, 0)]
			if came[place].size() != (1 if place == BELT else 2):
				return "%s only ever sees %s." % [place, came[place]]
	return ""


## The new people take the days that were empty: the first three are where they always were.
func test_the_first_three_keep_their_days() -> String:
	for world_seed: int in [0, 7, 384, 424242]:
		for day: int in 360:
			var today := ChanceTalk.for_day(world_seed, day)
			for i: int in FIRST.size():
				var who: String = FIRST.keys()[i]
				var place: String = FIRST[who][ZoneDepth.draw(ZoneDepth.stream(world_seed, "chance_talk", i, day), 0, 3)]
				if place != "" and today.get(place, {}).get("who") != who:
					return "Seed %d, day %d: %s is not in %s." % [world_seed, day, who, place]
	for who: String in ChanceTalk.PEOPLE:
		if who not in FIRST and (who in FarTalks.PEOPLE or who in FinishedSets.data.visitors):
			return "%s has somewhere else to be." % who
	return ""


func test_nobody_stands_in_the_way() -> String:
	for place: String in CAVES:
		var area := WalkArea.get_area(place)
		var used: Array[Vector2i] = Deposits.new()._used(area)
		var open := WalkAreaState.new(area).reachable(area.spawn_cell)
		for cell: Vector2i in _cells(place):
			if area.char_at(cell) != "." or cell in used or cell.distance_to(area.hatch_cell) < 2 or cell not in open:
				return "%s %s is taken or can't be reached." % [place, cell]
			if cell in area.thin_air or cell in area.blast.get("cells", []) or area.nodes.any(func(n: Dictionary) -> bool: return n.cell == cell):
				return "%s %s is a hazard or a deposit." % [place, cell]
	return ""


## Puts the player into `place` on a day when somebody is there.
func _open(place: String, cell: Variant = null) -> Node:
	var day := _day(GameState.world_seed, place, cell)
	if day < 0:
		return null
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
	var hub: String = BELT if place == BELT else WalkArea.get_area(place).hub_place
	GameState.player_places[GameState.local_player_id] = [hub, 0]
	WalkAreaScene.area_id = place
	var path: String = "res://scenes/belt_hub.tscn" if place == BELT else WalkAreaScene.SCENE_PATH
	var scene: Node = (load(path) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	scene.camera.follow_smoothing = 0
	return scene


func _person(scene: Node) -> ChancePerson:
	return scene.find_children("ChancePerson", "", true, false)[0] as ChancePerson


## Runs `body` on the real scenes and puts everything back.
func _in_the_world(body: Callable) -> String:
	var world: World = World.new()
	var held := world._saved()
	var places: Dictionary = GameState.player_places.duplicate(true)
	var bonds: Dictionary = GameState.npc_bonds.duplicate(true)
	var old := WalkAreaScene.area_id
	var blocked := RoverController.input_blocked
	GameState.local_player_id = HOST
	RoverController.input_blocked = false
	var problem: String = await body.call(world)
	WalkAreaScene.area_id = old
	world._put_back(held)
	GameState.player_places = places
	GameState.npc_bonds = bonds
	RoverController.input_blocked = blocked
	return problem


func test_everything_else_in_the_place_stays_free_to_use() -> String:
	return await _in_the_world(func(world: World) -> String:
		for place: String in _places():
			for cell: Vector2i in _cells(place):
				if place == BELT:
					cell = Vector2i(Vector2(-7.5, -3))
				var scene := _open(place, cell)
				if scene == null:
					return "Nobody ever stands at %s %s." % [place, cell]
				await world._frames(2)
				var problem := _room_fault(scene, _person(scene))
				scene.free()
				if problem != "":
					return "%s %s: %s" % [place, cell, problem]
		return "")


func _room_fault(scene: Node, person: ChancePerson) -> String:
	var at := Vector2(person.global_position.x, person.global_position.z)
	for click: Clickable in scene.find_children("*", "Clickable", true, false):
		var away := Vector2(click.global_position.x, click.global_position.z).distance_to(at)
		if click != person.click and click.enabled and away < (3.0 if scene is PhobosHub else 1.5):
			return "%s is only %.1f m away." % [click.hint, away]
	if scene is WalkAreaScene:
		if not person.find_children("*", "CollisionObject3D", true, false).is_empty():
			return "They are in the way in a tunnel."
		scene.walker.position = person.position
		person._process(1.0)
		if person.figure.position.length() < 0.4:
			return "They don't step aside."
		return ""
	# On the deck they are solid, so nothing else solid may be inside them.
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.6, 1.6)
	query.shape = box
	query.transform.origin = person.global_position + Vector3.UP * 1.2
	query.exclude = [person.body.get_rid()]
	var hits: Array = person.get_world_3d().direct_space_state.intersect_shape(query)
	return "" if hits.is_empty() else "%s is in the same spot." % hits[0].collider.get_path()


# --- The talk -------------------------------------------------------------------------------

func test_walk_up_press_and_talk() -> String:
	return await _in_the_world(func(world: World) -> String:
		for place: String in ["ice_crawl", BELT]:
			var scene := _open(place)
			var problem := await _walk_up(world, scene, place)
			scene.free()
			if problem != "":
				return "%s: %s" % [place, problem]
		return "")


func _walk_up(world: World, scene: Node, place: String) -> String:
	var person := _person(scene)
	var who: String = person.person.who
	GameState.npc_bonds = {}
	GameState._talked_on = {}
	scene.walker.position = person.position + Vector3.BACK * 4
	person._process(0.1)
	if not person.target().is_empty():
		return "They can be talked to from 4 m."
	scene.walker.position = person.position + Vector3.BACK * 1.5
	if scene is WalkAreaScene:
		CoopWalkers.in_area[HOST] = {"area": place, "pose": [scene.walker.position.x, 0.0, scene.walker.position.z, 0.0, 0.0]}
		if scene.nearest_target().get("hint") != person.target().hint:
			return "E does not reach them: %s" % scene.nearest_target().get("hint")
		for i: int in 20:
			person._process(0.1)
		if not (-person.figure.basis.z).is_equal_approx(Vector3.BACK):
			return "They don't turn to look."
	await world._frames(3)
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	var page := world._tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	if page == null or page.npc_id != who:
		return "E did not open their page."
	if scene is WalkAreaScene:
		var air: float = scene.state.air_used_s
		var cold: float = scene.state.cold_used_s
		scene.tick_hazards(5.0)
		if scene.state.air_used_s != air or scene.state.cold_used_s != cold:
			return "The talk cost air or warmth."
	var today := GameClock.get_day_index()
	page.close()
	await world._frames(2)
	GameClock.elapsed_days += 1
	while not ChanceTalk.at_place(GameState.world_seed, GameClock.get_day_index(), place).is_empty():
		GameClock.elapsed_days += 1
	if not person.target().is_empty() or person.day != today:
		return "Yesterday's visitor can still be talked to."
	scene.walker.position = person.position + Vector3.BACK * 8
	person._process(0.1)
	if not person.person.is_empty() or person.get_child_count() > 0 or person.is_processing():
		return "They never went home."
	# The next one arrives while the player is there: on the host's new day, and on a guest's clock.
	for arrives: Callable in [func() -> void: GameClock.day_started.emit(GameClock.get_day_index()), func() -> void: GameClock.guest_time_shown.emit()]:
		person.person = {}
		GameClock.elapsed_days = GameClock.elapsed_at_hour(_day(GameState.world_seed, place), 12)
		person.day = -1
		arrives.call()
		if person.person.is_empty() or not is_instance_valid(person.figure):
			return "Nobody came on the new day."
	return ""


## On ice a runner stops for the talk. Whoever is carried off anyway keeps the page, and is told to come closer.
func test_a_talk_on_slippery_ice() -> String:
	return await _in_the_world(func(world: World) -> String:
		var scene := _open("ice_crawl") as WalkAreaScene
		var problem := await _slide(world, scene)
		for page: Node in world._tree().get_nodes_in_group(ConversationUI.GROUP):
			page.free()
		scene.free()
		return problem)


func _slide(world: World, scene: WalkAreaScene) -> String:
	var person := _person(scene)
	var who: String = person.person.who
	GameState.npc_bonds = {}
	GameState._talked_on = {}
	if scene.walker.slick_accel <= 0:
		return "The ice is not slippery."
	_stand(scene, person.position + Vector3.BACK * 1.5)
	await world._frames(2)
	scene.walker.velocity = Vector3.BACK * 6
	person._talk()
	if scene.walker.velocity != Vector3.ZERO:
		return "The walker slides on while they talk."
	await world._frames(4)
	var page := world._tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	if page == null or person._off(scene.walker.position) > 1.7:
		return "No page, or the walker moved %.1f m." % person._off(scene.walker.position)
	var talk := ChanceTalk.topic(GameState, who, GameState.local_player_id)
	_stand(scene, person.position + Vector3.BACK * (WalkArea.REACH_M + 1))
	await world._frames(4)
	if not is_instance_valid(page) or _button(page, talk.say[0]) == null:
		return "The page closed when the walker slid away."
	_button(page, talk.say[0]).pressed.emit()
	await world._frames(3)
	if not is_instance_valid(page) or not _says(page, ChanceTalk.words("far", who)) or _button(page, talk.say[0]) == null:
		return "The page does not say that they are too far away."
	_stand(scene, person.position + Vector3.BACK * 1.5)
	await world._frames(2)
	_button(page, talk.say[0]).pressed.emit()
	await world._frames(3)
	return "" if _says(page, talk.reply[0]) else "No answer after coming back."


func _stand(scene: WalkAreaScene, at: Vector3) -> void:
	scene.walker.position = at
	CoopWalkers.in_area[HOST] = {"area": scene.area.id, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}


func test_the_page_on_a_phone_and_with_a_controller() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var size := root.size
	root.size = Vector2i(844, 390)
	var problem: String = await PanelPad.new()._on_a_farm(func(holder: Node) -> String:
		await (Engine.get_main_loop() as SceneTree).process_frame  # Walkers of the test before this one are forgotten first.
		for place: String in _places():
			for who: String in ChanceTalk.PEOPLE:
				if place in ChanceTalk.PEOPLE[who]:
					var fault := await _page_fault(holder, place, who)
					if fault != "":
						return "%s in %s: %s" % [who, place, fault]
		return "")
	root.size = size
	return problem


func _rows(place: String, who: String) -> Array:
	var first: String = ChanceTalk.value("places/%s/who" % place)
	return ChanceTalk.value("places/%s/talks" % place).filter(func(talk: Dictionary) -> bool: return talk.get("who", first) == who)


func _page_fault(holder: Node, place: String, who: String) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var me := GameState.local_player_id
	var in_area := CoopWalkers.in_area
	GameState.npc_bonds.clear()
	GameState._talked_on.clear()
	var talks := _rows(place, who)
	var fish_log := GameState.fish_log
	GameState.fish_log = {me: {}}
	for talk: Dictionary in talks:
		for fish: String in talk.get("caught", []):
			GameState.fish_log[me][fish] = {"count": 1}
	var problem := ""
	var seen: Array = []
	var day := 4
	while seen.size() < talks.size() and problem == "":
		day += 1
		if day > 1000:
			problem = "They never come."
		var row := ChanceTalk.at_place(GameState.world_seed, day, place)
		if row.get("who") != who:
			continue
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		CoopWalkers.in_area = {}
		if place == BELT:
			GameState.player_places[me] = [BELT, 0]
		else:
			GameState.player_places[me] = [WalkArea.get_area(place).hub_place, 0]
			CoopWalkers.in_area[me] = {"area": place, "pose": [row.at.x, row.at.y, row.at.z, 0.0, 0.0]}
		var talk := ChanceTalk.topic(GameState, row.who, me)
		if talk != talks[seen.size()]:
			problem = "Expected %s next." % talks[seen.size()].id
			break
		seen.append(talk.id)
		ConversationUI.open_for(holder, row.who)
		var page := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if page == null:
			problem = "No page."
			break
		await tree.process_frame
		await tree.process_frame
		if not _says(page, talk.lines[0]) or not _says(page, ChanceTalk.title(place)):
			problem = "The page does not say %s." % talk.id
		if problem == "":
			problem = TextSize.new()._outside(page)
		if problem == "":
			problem = await PanelPad.new()._reaches_all(page, talk.id)
		if problem == "":
			var pick: int = seen.size() % talk.say.size()
			var button := _button(page, talk.say[pick])
			if button == null:
				problem = "No button for %s." % talk.say[pick]
			else:
				button.pressed.emit()
				await tree.process_frame
				if not _says(page, talk.reply[pick]) or _button(page, talk.say[pick]) != null:
					problem = "No answer to %s." % talk.say[pick]
		page.close()
		await tree.process_frame
	CoopWalkers.in_area = in_area
	GameState.fish_log = fish_log
	return problem


## At 06:00 they go home: the page closes by itself, but what was asked before that is still answered.
func test_the_page_closes_when_they_go_home() -> String:
	return await PanelPad.new()._on_a_farm(func(holder: Node) -> String:
		await (Engine.get_main_loop() as SceneTree).process_frame  # Walkers of the test before this one are forgotten first.
		for guest: bool in [false, true]:
			for place: String in ["mine_crawl", BELT]:
				for stays: bool in [false, true]:
					var fault := await _new_day_fault(holder, place, guest, stays)
					if fault != "":
						return "%s, guest %s, stays %s: %s" % [place, guest, stays, fault]
		return "")


func _new_day_fault(holder: Node, place: String, guest: bool, stays: bool) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var me := GameState.local_player_id
	var in_area := CoopWalkers.in_area
	var remote := FarmCommands.remote
	var world_seed := GameState.world_seed
	var day := 5
	while ChanceTalk.at_place(world_seed, day, place).is_empty() or (ChanceTalk.at_place(world_seed, day + 1, place) == ChanceTalk.at_place(world_seed, day, place)) != stays \
			or (not stays and not ChanceTalk.at_place(world_seed, day + 1, place).is_empty()):
		day += 1
	var row := ChanceTalk.at_place(world_seed, day, place)
	GameState.npc_bonds.clear()
	GameState._talked_on.clear()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
	CoopWalkers.in_area = {}
	GameState.player_places[me] = [BELT if place == BELT else WalkArea.get_area(place).hub_place, 0]
	if place != BELT:
		CoopWalkers.in_area[me] = {"area": place, "pose": [row.at.x, row.at.y, row.at.z, 0.0, 0.0]}
	# The host's answer to a guest comes when `slow` says so.
	var slow := {"yes": false, "asked": false}
	if guest:
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			if action == &"npc_conversation":
				return false
			if action == &"talk_to_npc":
				GameState._talked_on.get_or_add(me, {})[row.who] = GameClock.get_day_index()
			slow.asked = action == &"npc_choose"
			while slow.yes:
				await tree.process_frame
			return ""
	FarmCommands.guest = guest
	ConversationUI.open_for(holder, row.who)
	var page := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	for i: int in 4:
		await tree.process_frame
	var talk := ChanceTalk.topic(GameState, row.who, me)
	var problem := ""
	if not is_instance_valid(page) or not _says(page, ChanceTalk.title(place)) or _button(page, talk.say[0]) == null:
		problem = "The page did not stay open during the day."
	elif guest:
		slow.yes = true
		_button(page, talk.say[0]).pressed.emit()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day + 1, 6.1)
	for i: int in 3:
		await tree.process_frame
	if problem == "" and guest:
		if not slow.asked or not is_instance_valid(page) or not _says(page, ChanceTalk.title(place)) or not _says(page, talk.lines[0]):
			problem = "The page moved on before the answer came."
		slow.yes = false
		for i: int in 4:
			await tree.process_frame
	if problem == "" and (is_instance_valid(page) and not page.is_queued_for_deletion()) != stays:
		problem = "The page closed although they are still there." if stays else "The page is still open."
	if is_instance_valid(page):
		page.close()
		await tree.process_frame
	FarmCommands.guest = false
	FarmCommands.remote = remote
	CoopWalkers.in_area = in_area
	return problem


func _says(page: Node, text: String) -> bool:
	return page.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return PlayerText.glue(text) in label.text)


func _button(page: Node, text: String) -> Button:
	for button: Button in page.find_children("*", "Button", true, false):
		if text in button.text and button.is_visible_in_tree():
			return button
	return null


func test_what_was_not_heard_comes_first() -> String:
	var held := GameClock.elapsed_days
	var farm: Node = State.new()
	farm.build_registry()
	farm.set_world_seed(384)
	farm.walkers_node = CoopWalkers.get_script().new()
	farm.walkers_node.farm = farm
	var problem := ""
	var talks: Array = ChanceTalk.value("places/%s/talks" % BELT)
	var order: Array = []
	for day: int in range(5, 200):
		if ChanceTalk.at_place(384, day, BELT).is_empty():
			continue
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		var talk := ChanceTalk.topic(farm, "mungo", HOST)
		order.append(talk.id)
		# A page that was only looked at has not been heard.
		if ChanceTalk.topic(farm, "mungo", HOST) != talk or ChanceTalk.choose(farm, "mungo", "chance_%s_9" % talk.id, HOST) == "":
			problem = "%s ended without an answer." % talk.id
		if ChanceTalk.choose(farm, "mungo", ChanceTalk.choice_id(talk, 0), HOST) != "" or not ChanceTalk.topic(farm, "mungo", HOST).is_empty():
			problem = "%s did not end with an answer." % talk.id
	for i: int in order.size():
		if order[i] != talks[i % talks.size()].id:
			problem = "Heard %s." % [order]
	# The days survive a save.
	var heard: Dictionary = NpcMoods.bond(farm, "mungo", HOST).fired
	var loaded: Node = State.new()
	loaded.build_registry()
	var refused: String = loaded.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
	if refused != "":
		problem = refused
	var back: Dictionary = NpcMoods.bond(loaded, "mungo", HOST).fired
	for key: String in heard:
		if int(back.get(key, -1)) != int(heard[key]):
			problem = "%s was lost in the save." % key
	loaded.free()
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = held
	return problem


## A farm of its own at noon of `day`.
func _farm_on(day: int) -> Node:
	var farm: Node = State.new()
	farm.build_registry()
	farm.set_world_seed(384)
	farm.walkers_node = CoopWalkers.get_script().new()
	farm.walkers_node.farm = farm
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
	return farm


func _day_of(place: String, who: String) -> int:
	for day: int in range(5, 1000):
		if ChanceTalk.at_place(384, day, place).get("who") == who:
			return day
	return -1  # Nobody is there on that day either, so the talk never comes.


## Some talks are about a fish the player caught there, and one asks about an earlier talk.
func test_some_talks_wait_for_what_the_player_did() -> String:
	var held := GameClock.elapsed_days
	var problem := ""
	var waiting := 0
	for place: String in CAVES:
		for who: String in ChanceTalk.PEOPLE:
			if place not in ChanceTalk.PEOPLE[who]:
				continue
			for talk: Dictionary in _rows(place, who):
				if not talk.has("caught") and not talk.has("after"):
					continue
				waiting += 1
				var farm := _farm_on(_day_of(place, who))
				# Everything else has been heard, so this one would be next.
				var fired: Dictionary = NpcMoods.bond(farm, who, HOST, true).fired
				for other: Dictionary in _rows(place, who):
					if other != talk and "%s:%s" % [place, other.id] != talk.get("after", ""):
						fired[ChanceTalk._key(place, other)] = 3
				if ChanceTalk.topic(farm, who, HOST).get("id") == talk.id:
					problem = "%s is told too early." % talk.id
				farm.fish_log = {"somebody else": {talk.caught[-1]: {"count": 1}}}
				if talk in ChanceTalk.talks(farm, who, HOST, place):
					problem = "%s is about another player's fish." % talk.id
				farm.fish_log = {HOST: {talk.caught[-1]: {"count": 1}}}
				if talk.has("after"):
					if talk in ChanceTalk.talks(farm, who, HOST, place):
						problem = "%s does not wait for %s." % [talk.id, talk.after]
					fired["chance:" + talk.after] = 4
				if ChanceTalk.topic(farm, who, HOST).get("id") != talk.id:
					problem = "%s never comes." % talk.id
				farm.walkers_node.free()
				farm.free()
	GameClock.elapsed_days = held
	return problem if problem != "" or waiting >= 6 else "Only %d talks are about something the player did." % waiting


## A talk from before slice 1251 does not come back as new.
func test_what_was_heard_before_stays_heard() -> String:
	var held := GameClock.elapsed_days
	var problem := ""
	for who: String in FIRST:
		for place: String in FIRST[who]:
			if place == "":
				continue
			for left: String in FIRST_TALKS[place]:
				var farm := _farm_on(_day_of(place, who))
				var fired: Dictionary = NpcMoods.bond(farm, who, HOST, true).fired
				for id: String in FIRST_TALKS[place]:
					if id != left:
						fired["chance:%s:%s" % [place, id]] = 1
				if ChanceTalk.topic(farm, who, HOST).get("id") != left:
					problem = "%s in %s starts again before %s was heard." % [who, place, left]
				farm.walkers_node.free()
				farm.free()
	GameClock.elapsed_days = held
	return problem


# --- Two players ----------------------------------------------------------------------------

func test_a_guest_talks_too() -> String:
	return _net._play(func(farm: Node, guest: Node) -> String:
		var copy: Node = guest.commands.state
		var gid: String = copy.local_player_id
		var hid: String = farm.local_player_id
		for place: String in ["mine_crawl", "polar_crawl", BELT]:
			var day := _day(farm.world_seed, place)
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
			if ChanceTalk.for_day(farm.world_seed, day) != ChanceTalk.for_day(copy.world_seed, day):
				return "The two players see different people."
			var row := ChanceTalk.at_place(farm.world_seed, day, place)
			var who: String = row.who
			farm._walkers().leave_area(gid)
			farm.player_places[gid] = [ZonePresence.FARM, 0]
			if _net._does(guest, &"talk_to_npc", [who]) != ChanceTalk.words("away", who):
				return "%s can be talked to from the farm." % who
			for id: String in [gid, hid]:
				farm.player_places[id] = [BELT if place == BELT else WalkArea.get_area(place).hub_place, 0]
				if place != BELT:
					farm._walkers().enter_area(id, place, [row.at.x, 0.0, row.at.z + WalkArea.REACH_M + 0.3, 0.0, 0.0])
			if place != BELT:
				if _net._does(guest, &"talk_to_npc", [who]) != ChanceTalk.words("far", who):
					return "%s can be talked to from too far away." % who
				for id: String in [gid, hid]:
					farm._walkers().enter_area(id, place, [row.at.x, 0.0, row.at.z + 1.5, 0.0, 0.0])
			var first: Dictionary = ChanceTalk.topic(farm, who, gid)
			for why: String in [_net._does(guest, &"talk_to_npc", [who]), _net._does(guest, &"npc_choose", [who, ChanceTalk.choice_id(first, 0)])]:
				if why != "":
					return "%s: %s" % [place, why]
			if _net._does(guest, &"npc_choose", [who, ChanceTalk.choice_id(first, 0)]) == "":
				return "%s told the same thing twice in a day." % who
			_net._now += 1000000
			_net._host_sync.tick(_net._now)
			if not _net._both(func() -> bool: return copy.npc_bonds == farm.npc_bonds):
				return "The guest's farm never caught up on %s." % who
			if not ChanceTalk.topic(copy, who, gid).is_empty() or ChanceTalk.topic(farm, who, hid) != first:
				return "One player's talk used up the other's."
			if farm.talk_to_npc(who, hid) != "" or NpcMoods.bond(farm, who, gid).friendship < 1:
				return "No friendship for the talk with %s." % who
		return "")


# --- Signs and words ------------------------------------------------------------------------

func test_a_name_over_them_that_can_be_read() -> String:
	var signs: Signs = Signs.new()
	for size: float in [1.0, Signs.LARGEST]:
		var problem: String = await TextSize.new()._on_a_farm(size, func(_holder: Node) -> String:
			GameSettings.set_text_size(size)
			for place: String in _places():
				var scene := _open(place)
				await signs._frames(3)
				var person := _person(scene)
				if scene is WalkAreaScene:
					scene.walker.position = person.position + Vector3.BACK * 1.5
				await signs._frames(3)
				var fault := _sign_fault(signs, scene, person)
				scene.free()
				if fault != "":
					return "%s at %s: %s" % [place, size, fault]
			return "")
		if problem != "":
			return problem
	return ""


func _sign_fault(signs: Signs, scene: Node, person: ChancePerson) -> String:
	var sign := person.sign as ZoomLabel
	if sign == null or not sign.is_in_group(ZoomLabel.GROUP) or sign.text != NpcMoods.definition(person.person.who).name.to_upper():
		return "no sign with their name"
	if not sign.shows():
		return "no room for the name"
	if signs._tall_px(sign, scene.camera) < Signs.LEAST_PX:
		return "the name is only %.1f px tall" % signs._tall_px(sign, scene.camera)
	if (person.figure.get_node(^"NameTag") as Node3D).visible:
		return "the name is there twice"
	return ""


func test_the_words() -> String:
	var known: Dictionary[String, String] = {}
	for place: String in ChanceTalk.value("places", {}):
		if place not in _places():
			return "Nobody can go to %s." % place
	for place: String in _places():
		var row: Dictionary = ChanceTalk.value("places/" + place)
		if place not in ChanceTalk.PEOPLE.get(row.who, []):
			return "%s never goes to %s." % [row.who, place]
		var told: Dictionary[String, Array] = {}
		for talk: Dictionary in row.talks:
			told.get_or_add(talk.get("who", row.who), []).append(talk)
		for who: String in ChanceTalk.PEOPLE:
			var own: Array = told.get(who, [])
			if (place in ChanceTalk.PEOPLE[who]) != told.has(who) or own.size() > 4:
				return "%s has %d talks in %s." % [who, own.size(), place]
			# Somebody who has never fished still hears something new for two days.
			if not own.is_empty() and own.filter(func(talk: Dictionary) -> bool: return not talk.has("caught") and not talk.has("after")).size() < 2:
				return "%s has too little to say in %s without a fish." % [who, place]
		var ids: Array = []
		for talk: Dictionary in row.talks:
			var at := "%s/%s" % [place, talk.id]
			if talk.id in ids or talk.lines.size() not in [2, 3, 4] or talk.say.size() not in [1, 2] or talk.reply.size() != talk.say.size():
				return at + " has the wrong shape."
			if talk.has("after") and (talk.after.get_slice(":", 0) != place or talk.after.get_slice(":", 1) not in ids):
				return "%s waits for %s." % [at, talk.after]
			for fish: String in talk.get("caught", []):
				if StringName(fish) not in Fishing.all_species_ids() or Fishing.AREA_SPOT_CELLS[place][0] not in Fishing.species(fish).spots:
					return "%s: no %s can be caught there." % [at, fish]
			ids.append(talk.id)
			for text: String in talk.lines + talk.say + talk.reply:
				if known.has(text):
					return "%s repeats %s." % [at, known[text]]
				known[text] = at
			for text: String in talk.say:
				if text.right(1) in [".", "!"]:
					return "%s: %s ends with a mark." % [at, text]
				if (text.get_slice(" ", 0) in ASKING) != text.ends_with("?"):
					return "%s: %s is a question without its mark, or the other way around." % [at, text]
			for text: String in talk.lines + talk.reply:
				if text.rstrip("\"").right(1) not in [".", "?", "!"]:
					return "%s: %s has no end." % [at, text]
	return ""


## What they say is true of the place.
func test_the_hints_are_true() -> String:
	var olympus := WalkArea.get_area("olympus_crawl")
	if olympus.refills.size() != 3:
		return "Ilse says there are three places for air."
	# [place, a deposit they name, the tool it needs]
	for named: Array in [["mine_crawl", "stone_seam", ""], ["lava_crawl", "basalt", ""], ["lava_crawl", "obsidian", "crystal_pickaxe"], ["olympus_crawl", "pumice", ""],
			["aquifer_crawl", "travertine", ""], ["valles_crawl", "hematite", ""]]:
		if not HandMining.nodes_for(named[0]).any(func(node: Dictionary) -> bool: return str(node.id).contains(named[1]) and node.tool == named[2]):
			return "%s does not come loose with '%s' in %s." % [named[1], named[2], named[0]]
	if not FileAccess.get_file_as_string("res://data/colony_ruin_logs.json").contains("Take your own mug"):
		return "The note about the mug is gone."
	if olympus.valves.size() != 3 or olympus.plates.size() != 4:
		return "Delphine says there are three valves and four plates."
	var drains := WalkArea.get_area("aquifer_crawl").pieces.filter(func(piece: Dictionary) -> bool: return piece.kind == "valve")
	if drains.size() != 2 or drains.any(func(piece: Dictionary) -> bool: return (piece.order == 0) != (piece.id == "inlet")):
		return "Marit says there are two valves, and that the inlet comes first."
	for said: String in ["...mind the soup.", "...send down a sock."]:
		if said not in EchoHoles.ANSWERS:
			return "The hole in the lava tube never says %s" % said
	if "mine_crawl" not in DripMarbles.AREAS:
		return "Ravi's round stones are gone."
	if WalkArea.get_area("polar_crawl").keypads[0].code in ["0903", "0309", "903", "309", "93", "39"]:
		return "Lowell's birthday opens the locker after all."
	return ""


# --- How they look --------------------------------------------------------------------------

func test_they_have_bodies_of_their_own() -> String:
	var tall: Dictionary[String, Vector2] = {"ilse": Vector2(1.45, 1.9), "noor": Vector2(1.45, 2.0), "mungo": Vector2(1.45, 1.9),
		"marit": Vector2(1.45, 1.9), "ravi": Vector2(1.45, 1.9), "delphine": Vector2(1.45, 2.0), "lowell": Vector2(1.45, 2.0)}
	for id: String in ChanceTalk.PEOPLE:
		var figure := NpcFigure.make(id)
		var box := AABB()
		var triangles := 0
		for part: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
			var way := Transform3D.IDENTITY
			var node: Node3D = part
			while node != figure:
				way = node.transform * way
				node = node.get_parent() as Node3D
			var own := way * part.get_aabb()
			box = own if box == AABB() else box.merge(own)
			triangles += part.mesh.get_faces().size() / 3
		figure.free()
		if not CastArt.has(id) or triangles < 3000 or triangles > 30000:
			return "%s has %d triangles." % [id, triangles]
		if box.end.y < tall[id].x or box.end.y > tall[id].y or absf(box.position.y) > 0.06 or maxf(box.size.x, box.size.z) > 1.4:
			return "%s fills %s." % [id, box]
	return ""
