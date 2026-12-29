extends RefCounted

const Town := preload("res://tests/test_hullabaloo_town.gd")
const HOME := {
	"bunting": HullabalooHub.BUNTING_AT, "pru": HullabalooHub.PRU_AT,
	"otto": HullabalooHub.OTTO_AT, "fizz": HullabalooHub.FIZZ_AT,
}
const HOURS := {
	"bunting": [11, 14, 17, 19], "pru": [10, 12, 16, 18],
	"otto": [12, 14, 17, 18], "fizz": [9, 11, 15, 17],
}

func test_clock_day_and_jumps() -> String:
	var saved := GameClock.seconds_per_day
	for speed: float in [720.0, 480.0]:
		GameClock.seconds_per_day = speed
		var issue := _day(speed)
		GameClock.seconds_per_day = saved
		if issue != "":
			return issue
	return ""

func _day(seconds: float) -> String:
	var last: Dictionary = HOME.duplicate()
	var book := GameState.farm_to_dict().duplicate(true)
	for id: String in HOME:
		for bad: float in [-0.8, NAN, INF, -INF]:
			var pose := TownRounds.pose(id, bad)
			if pose.at != HOME[id] or pose.walking or pose.stop != "home":
				return id + " left on a bad clock."
		var rows := TownRounds.stops(id)
		if rows.size() != 5:
			return id + " missed a stop."
		for i: int in 4:
			var row: Dictionary = rows[i + 1]
			var start := GameClock.elapsed_at_hour(7, HOURS[id][i])
			var away := TownRounds.pose(id, start + 0.5 / seconds)
			var at := TownRounds.point(rows[i].at)
			if not away.walking or absf(at.distance_to(away.at) * 2.0 - 1.3) > 0.0001:
				return "%s did not walk at 1.3 m/s at %s." % [id, start]
			var meters := 0.0
			for pair: Array in row.via + [row.at]:
				var to := TownRounds.point(pair)
				var length := at.distance_to(to)
				var middle := start + (meters + length * 0.5) / (1.3 * seconds)
				var step := TownRounds.pose(id, middle)
				if not step.walking or step.stop != "" or at.lerp(to, 0.5).distance_to(step.at) > 0.0001:
					return "%s cut the corner on the way to %s." % [id, to]
				meters += length
				at = to
			var arrived := TownRounds.pose(id, start + (meters / 1.3 + 0.01) / seconds)
			if arrived.at != TownRounds.point(row.at) or arrived.walking or arrived.deg != row.face or arrived.stop != row.id:
				return id + " missed " + row.id
			if (i % 2 == 1) != (arrived.at == HOME[id] and arrived.stop == "home"):
				return id + " did not alternate home and away."
			if away != TownRounds.pose(id, start + 0.5 / seconds):
				return id + " remembered a later time."
	for tick: int in int(seconds * 4) + 1:
		var days := 6.0 + tick / (4.0 * seconds)
		var now: Dictionary[String, Vector2] = {}
		for id: String in HOME:
			var pose := TownRounds.pose(id, days)
			var at: Vector2 = pose.at
			if at.distance_to(last[id]) > 1.3 / 4 + 0.0001:
				return "%s sped up at %s." % [id, days]
			for other: String in now:
				if at.distance_to(now[other]) < 1.6:
					return "%s met %s at %s." % [id, other, days]
			var leg := 0
			for hour: int in HOURS[id]:
				if days >= GameClock.elapsed_at_hour(7, hour):
					leg += 1
			var row: Dictionary = TownRounds.stops(id)[leg]
			if not pose.walking and (at != TownRounds.point(row.at) or pose.stop != row.id):
				return "%s waited at the wrong stop at %s." % [id, days]
			now[id] = at
		last = now
	return "" if GameState.farm_to_dict() == book else "The round changed the book."

func test_every_half_meter_from_the_shuttle() -> String:
	return await Town.new()._on(_paths)

func _paths(hub: HullabalooHub, _left: Array[String]) -> String:
	# Leave all the fixtures in place, including the later survey. Remove only the walkers.
	hub.set_process(false)
	for body: StaticBody3D in hub._bodies.values():
		body.collision_layer = 0
	hub.survey.wall.collision_layer = 1
	hub.survey.table.collision_layer = 1
	var cells := await Town.new()._walkable(hub)
	var space := hub.get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	var drum := CylinderShape3D.new()
	drum.radius = 0.9
	drum.height = 1.5
	ask.shape = drum
	ask.collision_mask = 1
	ask.exclude = [hub.walker.get_rid()]
	var clicks: Dictionary[StringName, Vector2] = {}
	for click: Clickable in hub._verb_checks:
		if click in hub.person_clicks.values() or click == hub.loud_clicks.BigLoud:
			continue
		var flat := click.global_position.rotated(Vector3.UP, -deg_to_rad(HullabalooTown.TURN_DEG))
		clicks[click.name] = Vector2(flat.x, -flat.z)
	for id: String in HOME:
		var from: Vector2 = HOME[id]
		for row: Dictionary in TownRounds.stops(id):
			for pair: Array in row.get("via", []) + [row.at]:
				var to := TownRounds.point(pair)
				var n := maxi(1, ceili(from.distance_to(to) / Town.CELL_M))
				for step: int in n + 1:
					var p := from.lerp(to, float(step) / n)
					ask.transform.origin = HullabalooTown.spot(p, 0.85)
					var hit := space.intersect_shape(ask, 1)
					if not hit.is_empty() or not cells.has((p / Town.CELL_M).round() * Town.CELL_M):
						return "%s blocked at %s by %s." % [id, p, hit]
					for key: StringName in clicks:
						if p.distance_to(clicks[key]) < 1.5:
							return "%s crowds %s at %s." % [id, key, p]
					var lane := Geometry2D.get_closest_point_to_segment(p, Vector2(9, 0), HullabalooHub.PAD_AT)
					if p.distance_to(lane) < 1.5:
						return id + " on the shuttle path."
					if id == "bunting" and p.distance_to(Vector2(clampf(p.x, 9, HullabalooHub.ARRIVE_FLAT.x), 0)) > hub.HAIL_M:
						return "Bunting missed a visitor."
					var angle := clampf(rad_to_deg(p.angle()), BigLoud.FROM_DEG, BigLoud.TO_DEG)
					if p.distance_to(BigLoud.spot_at(angle)) < 2.5:
						return id + " on the parade route."
				from = to
	return ""

func test_walking_body_and_click() -> String:
	var reduced := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var result := await Town.new()._on(_bodies)
	GameSettings.set_reduced_effects(reduced)
	return result

func _bodies(hub: HullabalooHub, _left: Array[String]) -> String:
	for id: String in HOME:
		var name: String = hub._spot_names[id]
		var body: StaticBody3D = hub._bodies[id]
		var click: Clickable = hub.person_clicks[id]
		var start := GameClock.elapsed_at_hour(66, HOURS[id][0])
		GameClock.elapsed_days = start + 0.25 / GameClock.seconds_per_day
		hub.walker.position = HullabalooTown.spot(Vector2(0, 26))
		hub._process(0.016)
		var pose := TownRounds.pose(id, GameClock.elapsed_days)
		var pos := HullabalooTown.spot(pose.at)
		if body.collision_layer or absf(hub.people[id].speed_mps - 1.3) > 0.001:
			return id + " walked with a solid body or still legs."
		if hub._spots()[name] != pos or hub.people[id].global_position != pos or click.position != pos + Vector3.UP * 1.1:
			return id + " left a figure, spot or prompt behind."
		var tag := hub.people[id].find_children("*", "NameTag", true, false)
		if tag.size() != 1 or (tag[0] as Node3D).global_position.slide(Vector3.UP).distance_to(pos) > 0.001:
			return id + " left a name behind."
		var heading := HullabalooTown.spot(Vector2.from_angle(deg_to_rad(pose.deg)))
		if -hub._stands[id].basis.z.dot(heading) < 0.999:
			return id + " walked sideways."
		click.clicked.emit()
		if hub._hint.text != Shuttle.text("hub_too_far"):
			return "Could talk from the rim."
		GameSettings.set_reduced_effects(true)
		GameClock.elapsed_days += 0.5 / GameClock.seconds_per_day
		hub._process(0.016)
		if hub.people[id].speed_mps or hub._spots()[name] == pos:
			return "Reduced motion should still move " + id
		GameSettings.set_reduced_effects(false)
		GameClock.elapsed_days = start + 0.75 / 24.0
		hub.walker.position = HullabalooTown.spot(TownRounds.pose(id, GameClock.elapsed_days).at, 0.05)
		hub._process(0.016)
		await _settle(hub)
		if body.collision_layer or hub.distance_to(name) > 0.1:
			return id + " landed on the walker."
		hub.walker.position = HullabalooTown.spot(Vector2(0, 26))
		hub._process(0.016)
		await _settle(hub)
		if body.collision_layer != 1 or body.global_position != hub._spots()[name] or hub.people[id].speed_mps:
			return id + " did not stand again."
	return ""

func _settle(hub: HullabalooHub) -> void:
	for i: int in 3:
		await hub.get_tree().physics_frame

func test_stops_from_the_camera_and_once_a_visit() -> String:
	return await Town.new()._on(_visits)

func _visits(hub: HullabalooHub, _left: Array[String]) -> String:
	var boards := preload("res://tests/test_goat_boards.gd").new()
	var all: Array[String] = []
	for id: String in HOME:
		for i: int in [1, 3]:
			var row: Dictionary = TownRounds.stops(id)[i]
			GameClock.elapsed_days = GameClock.elapsed_at_hour(66, row.from_hour + 0.75)
			boards._go(hub, TownRounds.point(row.at) + Vector2(0, -2))
			hub._process(0.016)
			await _settle(hub)
			var click: Clickable = hub.person_clicks[id]
			if not boards._ray(hub, click, click.global_position) or not hub._can_prompt(click):
				return id + " hidden at " + row.id
			if row.line in all or not row.line.begins_with(id.to_upper() + ": "):
				return "Missing a unique line at " + row.id
			all.append(row.line)
			hub._hint.text = ""
			click.activate()
			if hub._hint.text != row.line:
				_close(hub)
				return "Expected %s but heard %s." % [row.line, hub._hint.text]
			click.activate()
			await Town.new()._frames()
			if _close(hub) != id:
				return id + " did not return to ordinary talk at " + row.id
	return ""

func _close(hub: HullabalooHub) -> String:
	var screen := hub.get_tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	if screen == null:
		return ""
	var id := screen.npc_id
	screen.free()
	return id

func test_story_first_then_stop_then_ordinary_talk() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(66, 12.5)
		GameState.hullabaloo_state = {"stage": "landed", "clock_done": false}
		hub._process(0.0)
		hub.walker.position = hub._spots().Bunting + Vector3.RIGHT
		hub.bunting_click.activate()
		await Town.new()._frames()
		if _close(hub) != "bunting":
			return "The Board line took the first meeting."
		GameState.hullabaloo_state.stage = "met_bunting"
		hub.bunting_click.activate()
		return "" if hub._hint.text == TownRounds.stops("bunting")[1].line else "The first meeting spent the Board line.")

func test_a_gift_and_notebook_wait_for_pru_to_be_near() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var boards := preload("res://tests/test_goat_boards.gd").new()
		var who := GameState.local_player_id
		GameClock.elapsed_days = GameClock.elapsed_at_hour(66, 9.9)
		boards._go(hub, HOME.pru + Vector2.RIGHT)
		GameState.harvest_bin = [{"crop_id": "biscuit_reed"}]
		GameState.shopping_lists.assign(["plant"])
		if GameState.npc_reach_problem("pru", who) != "":
			return "Could not start a gift by Pru."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(66, 11.0)
		if GameState.npc_gift("pru", "biscuit_reed", who) == "" or GameState.harvest_bin.is_empty() or NpcMoods.gifted_today(GameState, "pru", who):
			return "Pru took the crop from across town."
		var before := GameState.npc_bonds.duplicate(true)
		var xp := GameState.skill_xp("relationships", who)
		if GameState.npc_show("pru", "colony:plant", who) != "Walk a little closer." or GameState.npc_bonds != before or GameState.skill_xp("relationships", who) != xp:
			return "Pru read a page from across town."
		boards._go(hub, TownRounds.pose("pru", GameClock.elapsed_days).at + Vector2.RIGHT)
		if GameState.npc_show("pru", "colony:plant", who) != "":
			return "Pru could not read the page up close."
		return GameState.npc_gift("pru", "biscuit_reed", who))


func test_pru_needs_the_guests_own_position_for_a_gift() -> String:
	const Tall := preload("res://tests/test_twelve_hundred_tall.gd")
	var net := preload("res://tests/coop_farm.gd").new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		Tall.stand(farm, farm.local_player_id, HOME.pru)
		farm.player_places[who] = [Shuttle.HULLABALOO, 0]
		farm.harvest_bin.assign([{"crop_id": "biscuit_reed"}])
		var args := ["pru", "biscuit_reed"]
		if net._ask(guest, &"npc_gift", args) != "Walk a little closer." or farm.harvest_bin.is_empty():
			return "The guest used the host's position to give a gift."
		Tall.stand(farm, who, HOME.pru)
		return net._works(guest, &"npc_gift", args))


func test_side_talk_at_the_stops_and_on_the_way() -> String:
	return await Town.new()._on(_quests)

func _quests(hub: HullabalooHub, _left: Array[String]) -> String:
	const Tall := preload("res://tests/test_twelve_hundred_tall.gd")
	Tall.offer(GameState, "festival")
	_talk(hub, "bunting", 12.5)
	if GameState.side_state[Tall.ID].stage != "asked":
		return "Bunting read the Board instead of starting the tower."
	_talk(hub, "otto", 12.5)
	if GameState.side_state[Tall.ID].found != 1:
		return "Otto forgot the reading by the homes."
	Tall.Offers._before_goat(GameState)
	GameState.side_quests()
	_talk(hub, "pru", 10.5)
	if GameState.side_state[GoatPrint.ID].stage != "loose":
		return "Pru missed the goat at the pen."
	Tall.Offers._before_survey(GameState)
	GameState.side_quests()
	hub.survey.refresh()
	_talk(hub, "otto", 17.0 + 1.0 / 30.0)
	if not hub._poses.otto.walking or GameState.side_state[FizzSurvey.ID].stage != "asked":
		return "Otto missed the survey on the way to the Gantry."
	_talk(hub, "fizz", 15.5)
	if hub._hint.text != FizzSurvey.line("fizz") or not hub._heard_stops.is_empty():
		return "A stop line came before a quest."
	return ""

func _talk(hub: HullabalooHub, id: String, hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(66, hour)
	hub._process(0.016)
	hub.walker.position = hub._spots()[hub._spot_names[id]] + Vector3.RIGHT * 2
	CoopWalkers.moon_moved(Shuttle.HULLABALOO, hub.walker.position, 0, 0)
	hub.person_clicks[id].activate()
