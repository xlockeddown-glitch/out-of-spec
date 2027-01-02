extends RefCounted
## Slice 1081: on some days somebody is out at the player's own moon, Frostline Base, Phobos or
## Deimos, busy with something they brought along, and has something to say.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const World: GDScript = preload("res://tests/test_claim_world.gd")
const Chance: GDScript = preload("res://tests/test_chance_talks.gd")
const Signs: GDScript = preload("res://tests/test_place_signs.gd")
const PanelPad: GDScript = preload("res://tests/test_panel_pad.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const Phone := preload("res://tests/test_phone_readable.gd")
const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const MOON: Dictionary = {"jar": 0, "rock": "potato", "name": "Crumb", "by": HOST, "signed_day": 1, "arrives_day": 2, "first_landing": {"day": 3, "who": ["Ada"]}}
const SCENES: Dictionary[String, String] = {
	Shuttle.OWN: SceneSwitcher.OWN_MOON_SCENE,
	Shuttle.OUTER_MOONS: SceneSwitcher.MOON_HUB_SCENE,
	Shuttle.PHOBOS: SceneSwitcher.PHOBOS_SCENE,
	Shuttle.DEIMOS: SceneSwitcher.DEIMOS_SCENE,
}

## Loose stones and clutter are at least this far from somebody's feet.
const CLEAR_M: float = 1.6

var _net: Net = Net.new()
var _chance: Chance = Chance.new()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## The first day from 5 on with somebody in `place`: this one, and on this spot, if they are given.
func _day(world_seed: int, place: String, who: String = "", spot: Variant = null) -> int:
	for day: int in range(5, 900):
		var row := ChanceTalk.at_place(world_seed, day, place)
		if not row.is_empty() and who in ["", row.who] and (spot == null or Vector2(row.at.x, row.at.z) == spot):
			return day
	return -1


func _go(place: String, day: int) -> Node:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
	GameState.own_moon = MOON.duplicate(true)
	GameState.shuttle_trips = {HOST: {"moon": place, "ends_at": GameClock.elapsed_days + 1.0}}
	GameState.player_places[HOST] = [place, 0]
	var hub := (load(SCENES[place]) as PackedScene).instantiate() as PhobosHub
	hub.change_scene = func(_path: String) -> void: pass
	_tree().root.add_child(hub)
	hub.camera.follow_smoothing = 0
	return hub


func _stand(hub: PhobosHub, off: Vector3) -> void:
	var at := hub.chance_person.position + off
	if hub is OwnMoonHub:
		at.y = (hub as OwnMoonHub).ground_y(at)
	hub.walker.global_position = at


# --- Where and when -------------------------------------------------------------------------

func test_somebody_on_more_than_half_the_days_and_never_in_two_places() -> String:
	for world_seed: int in [0, 7, 384, 424242]:
		var count: Dictionary[String, int] = {}
		for day: int in 360:
			var today := FarTalks.for_day(world_seed, day)
			if today != FarTalks.for_day(world_seed, day):
				return "Day %d was dealt twice." % day
			var met: Array = []
			for place: String in today:
				var row := today[place]
				if row.who in met or place not in FarTalks.PEOPLE[row.who] or Vector2(row.at.x, row.at.z) not in FarTalks.cells(place):
					return "Day %d: %s at %s." % [day, row, place]
				if row.who == FarTalks.KESTREL and GameState.is_flare_day(day):
					return "Day %d: Kestrel is out here while she has her shop open." % day
				met.append(row.who)
				count[place] = count.get(place, 0) + 1
				count[place + row.who] = count.get(place + row.who, 0) + 1
		for place: String in FarTalks.PLACES:
			if count.get(place, 0) < 160 or count[place] > 250:
				return "%s had company on %d of 360 days." % [place, count.get(place, 0)]
			for who: String in FarTalks.PEOPLE:
				if place in FarTalks.PEOPLE[who] and count.get(place + who, 0) < 30:
					return "%s was at %s on %d of 360 days." % [who, place, count.get(place + who, 0)]
	return ""


## On every one of a moon's layouts, every spot has room for the person and for what they brought.
func test_room_for_everybody_on_every_layout() -> String:
	return await _chance._in_the_world(func(world: World) -> String:
		var held := GameState.world_seed
		var problem := ""
		for place: String in FarTalks.PLACES:
			var seen: Array = []
			for world_seed: int in range(0, 40):
				var layout := MoonPlans.variant(place, world_seed) if MoonPlans.has_plans(place) else 0
				if layout in seen or problem != "":
					continue
				seen.append(layout)
				GameState.world_seed = world_seed
				for spot: Vector2 in FarTalks.cells(place):
					for who: String in FarTalks.PEOPLE:
						if place not in FarTalks.PEOPLE[who] or problem != "":
							continue
						var hub := _go(place, _day(world_seed, place, who, spot))
						await world._frames(2)
						problem = _room_fault(hub)
						hub.free()
						if problem == "" and layout != seen[0]:
							break  # Everybody has been tried on the first layout.
						if problem != "":
							problem = "%s, layout %d, %s at %s: %s" % [place, layout, who, spot, problem]
		GameState.world_seed = held
		return problem)


## Each farm has its own clutter on Phobos and Deimos.
func test_no_clutter_where_they_stand() -> String:
	for place: String in [Shuttle.PHOBOS, Shuttle.DEIMOS]:
		for world_seed: int in 120:
			for prop: Dictionary in ZoneScatter.zone_props(place, 0, world_seed, 0):
				var at := ZoneScatter.transform_of(prop, ZoneScatter.MOON_GRID_SIZE).origin
				for spot: Vector2 in FarTalks.cells(place):
					if spot.distance_to(Vector2(at.x, at.z)) < CLEAR_M:
						return "%s, farm %d: a %s lies at %s." % [place, world_seed, prop.kind, spot]
	return ""


func _room_fault(hub: PhobosHub) -> String:
	var person := hub.chance_person
	var at := Vector2(person.position.x, person.position.z)
	for click: Clickable in hub.find_children("*", "Clickable", true, false):
		var away := Vector2(click.global_position.x, click.global_position.z).distance_to(at)
		if click != person.click and click.enabled and away < 3.0:
			return "%s is only %.1f m away." % [click.hint, away]
	for pit: Vector3 in MoonPlans.craters(hub._moon(), GameState.world_seed):
		if Vector2(pit.x, pit.y).distance_to(at) < pit.z + 0.8:
			return "They stand in a crater."
	for stone: Node3D in hub.find_children("Stone*", "MeshInstance3D", true, false):
		if Vector2(stone.global_position.x, stone.global_position.z).distance_to(at) < CLEAR_M:
			return "They stand on a stone."
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.2, 1.6)
	var query := PhysicsShapeQueryParameters3D.new()
	query.exclude = [person.body.get_rid(), person.prop_body.get_rid()]
	query.shape = box
	query.transform.origin = person.global_position + Vector3.UP * 1.3
	var hits: Array = person.get_world_3d().direct_space_state.intersect_shape(query)
	if hits.is_empty():
		query.shape = (person.prop_body.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D).shape
		query.transform = person.prop_body.global_transform
		query.transform.origin.y += 1.3
		hits = person.get_world_3d().direct_space_state.intersect_shape(query)
	return "" if hits.is_empty() else "%s is in the same spot." % hits[0].collider.get_path()


# --- What they do and the talk --------------------------------------------------------------

func test_busy_until_you_come_close_then_talk() -> String:
	return await _chance._in_the_world(func(world: World) -> String:
		for who: String in FarTalks.PEOPLE:
			for place: String in FarTalks.PEOPLE[who]:
				var hub := _go(place, _day(GameState.world_seed, place, who))
				var problem := await _walk_up(world, hub, place, who)
				hub.free()
				if problem != "":
					return "%s at %s: %s" % [who, place, problem]
		return "")


func _walk_up(world: World, hub: PhobosHub, place: String, who: String) -> String:
	var person := hub.chance_person
	GameState.npc_bonds = {}
	GameState._talked_on = {}
	await world._frames(2)
	if absf(person.position.y - (hub.ground_y(person.position) if hub is OwnMoonHub else 0.0)) > 0.01:
		return "They are not on the ground."
	_stand(hub, Vector3.BACK * 7)
	for i: int in 30:
		person._process(0.1)
	if person.figure.busy < 1 or absf(angle_difference(person.figure.rotation.y, deg_to_rad(FarTalks.value("work/%s/face" % who)))) > 0.05:
		return "They don't do anything while nobody is near."
	if person.pick() != null:
		return "They can be talked to from 7 m."
	if person.prop == null or person.prop_body.collision_layer != 1:
		return "What they brought can be walked through."
	_stand(hub, Vector3.BACK * 1.5)
	for i: int in 30:
		person._process(0.1)
	if person.figure.busy > 0 or not (-person.figure.basis.z).is_equal_approx(Vector3.BACK):
		return "They don't turn to look."
	await world._frames(3)
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	var page := world._tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	if page == null or page.npc_id != who:
		return "E did not open their page."
	page._process(0.1)
	if page.is_queued_for_deletion():
		return "The page closed by itself."
	page.close()
	await world._frames(2)
	GameClock.elapsed_days += 1
	while not ChanceTalk.at_place(GameState.world_seed, GameClock.get_day_index(), place).is_empty():
		GameClock.elapsed_days += 1
	if person.pick() != null:
		return "Yesterday's visitor can still be talked to."
	_stand(hub, Vector3.BACK * 8)
	person._process(0.1)
	return "" if person.person.is_empty() and person.get_child_count() == 0 else "They never went home."


func test_nothing_moves_by_itself_with_reduced_effects() -> String:
	var calm := GameSettings.reduced_effects()
	var problem: String = await _chance._in_the_world(func(world: World) -> String:
		GameSettings.set_reduced_effects(true)
		var hub := _go(Shuttle.PHOBOS, _day(GameState.world_seed, Shuttle.PHOBOS))
		_stand(hub, Vector3.BACK * 7)
		await world._frames(2)
		for i: int in 30:
			hub.chance_person._process(0.1)
		var busy: float = hub.chance_person.figure.busy
		hub.free()
		return "" if busy == 0 else "They are busy.")
	GameSettings.set_reduced_effects(calm)
	return problem


func test_the_page_on_a_phone_and_with_a_controller() -> String:
	var moon := GameState.own_moon
	var phone := Phone.new()
	var problem: String = await phone._on_a_phone(func(zoom: PhoneZoom) -> String:
		return await PanelPad.new()._on_a_farm(func(holder: Node) -> String:
			GameState.own_moon = MOON.duplicate(true)
			for place: String in FarTalks.PLACES:
				for who: String in FarTalks.PEOPLE:
					if place in FarTalks.PEOPLE[who]:
						var fault := await _page_fault(holder, place, who, phone, zoom)
						if fault != "":
							return "%s at %s: %s" % [who, place, fault]
			return ""))
	GameState.own_moon = moon
	return problem


## The first talk, its answer and what they say once it is over.
func _page_fault(holder: Node, place: String, who: String, phone: Phone, zoom: PhoneZoom) -> String:
	GameState.npc_bonds.clear()
	GameState._talked_on.clear()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(_day(GameState.world_seed, place, who), 12)
	GameState.player_places[GameState.local_player_id] = [place, 0]
	var talk := ChanceTalk.topic(GameState, who, GameState.local_player_id)
	ConversationUI.open_for(holder, who)
	var page := _tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	if page == null:
		return "no page"
	await _tree().process_frame
	await _tree().process_frame
	var problem := ""
	if not _chance._says(page, talk.lines[0]) or not _chance._says(page, ChanceTalk.title(place)):
		problem = "the page does not say %s or %s" % [talk.id, ChanceTalk.title(place)]
	if problem == "":
		var late: String = await Phone._until_the_phone_looks([page])
		problem = late if late != "" else await phone._wrong([page] as Array[Node], zoom)
	if problem == "":
		problem = await PanelPad.new()._reaches_all(page, talk.id)
	if problem == "":
		_chance._button(page, talk.say[1]).pressed.emit()
		await _tree().process_frame
		if not _chance._says(page, talk.reply[1]) or _chance._button(page, talk.say[0]) != null:
			problem = "no answer to %s" % talk.say[1]
	page.close()
	await _tree().process_frame
	if problem == "" and who == FarTalks.KESTREL:
		ConversationUI.open_for(holder, who)
		page = _tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if not _chance._says(page, FarTalks.idle(who, GameClock.get_day_index())):
			problem = "she talks about the dome"
		page.close()
		await _tree().process_frame
	return problem


func test_one_talk_leads_to_the_next() -> String:
	var held := GameClock.elapsed_days
	var farm: Node = State.new()
	farm.build_registry()
	farm.set_world_seed(384)
	farm.walkers_node = CoopWalkers.get_script().new()
	farm.walkers_node.farm = farm
	var problem := ""
	var heard: Dictionary[String, int] = {}
	for day: int in range(5, 200):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		if day == 100:
			for quest: String in ["which_winter", "the_frostline_clock"]:
				farm.quest_state[quest] = {"accepted": 80, "done": 90, "steps_done": [], "players": [], "base": {}, "shown": {}}
		for place: String in FarTalks.for_day(384, day):
			var who: String = ChanceTalk.at_place(384, day, place).who
			var talk := ChanceTalk.topic(farm, who, HOST)
			if talk.is_empty():
				problem = "%s had nothing to say at %s on day %d." % [who, place, day]
				break
			var at := "%s:%s" % [place, talk.id]
			if talk.has("after") and not heard.has(talk.after):
				problem = "%s came before %s." % [at, talk.after]
			if talk.has("quest") and day < 100:
				problem = "%s came before its quest was done." % at
			if not heard.has(at) and ChanceTalk.choose(farm, who, ChanceTalk.choice_id(talk, 0), HOST) != "":
				problem = "%s did not take an answer." % at
			elif heard.has(at):
				for row: Dictionary in FarTalks.talks(farm, who, HOST, place):
					if not heard.has("%s:%s" % [place, row.id]):
						problem = "%s was told again before %s." % [at, row.id]
				ChanceTalk.choose(farm, who, ChanceTalk.choice_id(talk, 0), HOST)
			if not ChanceTalk.topic(farm, who, HOST).is_empty():
				problem = "%s did not end with an answer." % at
			heard[at] = day
	if problem == "" and heard.size() != 48:
		problem = "Only %d talks were ever heard." % heard.size()
	var loaded: Node = State.new()
	loaded.build_registry()
	var refused: String = loaded.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
	for who: String in FarTalks.PEOPLE:
		if refused == "" and NpcMoods.bond(loaded, who, HOST).fired != NpcMoods.bond(farm, who, HOST).fired:
			problem = "%s forgot in the save." % who
	if refused != "":
		problem = refused
	loaded.free()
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
		for place: String in FarTalks.PLACES:
			var day := _day(farm.world_seed, place, "" if place != Shuttle.PHOBOS else FarTalks.KESTREL)
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
			if FarTalks.for_day(farm.world_seed, day) != FarTalks.for_day(copy.world_seed, day):
				return "The two players see different people."
			var who: String = ChanceTalk.at_place(farm.world_seed, day, place).who
			farm.player_places[gid] = [ZonePresence.FARM, 0]
			farm.player_places[hid] = [place, 0]
			if _net._does(guest, &"talk_to_npc", [who]) == "":
				return "%s can be talked to from the farm." % who
			farm.player_places[gid] = [place, 0]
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
			if ChanceTalk.topic(farm, who, hid) != first:
				return "One player's talk used up the other's."
		return "")


# --- Signs, words and looks -----------------------------------------------------------------

func test_a_name_over_them_that_can_be_read() -> String:
	var signs: Signs = Signs.new()
	for size: float in [1.0, Signs.LARGEST]:
		var problem: String = await TextSize.new()._on_a_farm(size, func(_holder: Node) -> String:
			GameSettings.set_text_size(size)
			for place: String in FarTalks.PLACES:
				var hub := _go(place, _day(GameState.world_seed, place))
				_stand(hub, Vector3.BACK * 2)
				await signs._frames(5)
				var fault := _chance._sign_fault(signs, hub, hub.chance_person)
				hub.free()
				if fault != "":
					return "%s at %s: %s" % [place, size, fault]
			return "")
		if problem != "":
			return problem
	return ""


func test_the_words() -> String:
	var known: Dictionary[String, String] = {}
	for place: String in ChanceTalk.value("places", {}):
		for talk: Dictionary in ChanceTalk.value("places/%s/talks" % place):
			for text: String in talk.lines + talk.say + talk.reply:
				known[text] = place
	var ids: Dictionary[String, String] = {}
	for place: String in FarTalks.value("places", {}):
		var here: Dictionary[String, int] = {}
		for talk: Dictionary in FarTalks.value("places/%s/talks" % place):
			var at := "%s:%s" % [place, talk.id]
			if place not in FarTalks.PEOPLE.get(talk.who, []):
				return "%s never goes to %s." % [talk.who, place]
			if ids.has(at) or talk.lines.size() not in [2, 3] or talk.say.size() not in [2, 3] or talk.reply.size() != talk.say.size():
				return at + " has the wrong shape."
			if talk.has("after") and ids.get(talk.after) != talk.who:
				return "%s follows on from %s, which is not theirs or comes later." % [at, talk.after]
			if talk.has("quest") and talk.quest not in QuestEngine.all_ids():
				return "%s waits for a quest that isn't there." % at
			ids[at] = talk.who
			here[talk.who] = here.get(talk.who, 0) + 1
			for text: String in talk.lines + talk.say + talk.reply:
				if known.has(text):
					return "%s repeats %s." % [at, known[text]]
				known[text] = at
			for text: String in talk.say:
				if text.right(1) in [".", "!"]:
					return "%s: %s ends with a period." % [at, text]
			for text: String in talk.lines + talk.reply:
				if text.rstrip("\"").right(1) not in [".", "?", "!"]:
					return "%s: %s has no end." % [at, text]
		for who: String in here:
			if here[who] < 4:
				return "%s has %d talks at %s." % [who, here[who], place]
	return ""


func test_they_and_their_things_have_shapes_of_their_own() -> String:
	for who: String in FarTalks.PEOPLE:
		var figure := NpcFigure.make(who)
		var box := _extent(figure)
		figure.free()
		if box.end.y < 1.45 or box.end.y > 2.1 or absf(box.position.y) > 0.06 or maxf(box.size.x, box.size.z) > 1.5:
			return "%s fills %s." % [who, box]
		if who != FarTalks.KESTREL and not CastArt.has(who):
			return "%s has no body of their own." % who
		var piece := CastArt.prop(FarTalks.value("work/%s/prop" % who))
		var size := CastArt.box_of(piece)
		piece.free()
		if size.size.y < 0.4 or size.size.y > 1.7 or absf(size.position.y) > 0.03 or maxf(size.size.x, size.size.z) > 1.4:
			return "What %s brings fills %s." % [who, size]
	return ""


func _extent(figure: Node3D) -> AABB:
	var box := AABB()
	for part: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		var way := Transform3D.IDENTITY
		var node: Node3D = part
		while node != figure:
			way = node.transform * way
			node = node.get_parent() as Node3D
		box = way * part.get_aabb() if box == AABB() else box.merge(way * part.get_aabb())
	return box
