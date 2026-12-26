extends RefCounted

const Q := preload("res://scripts/quest/supper_quest.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Solo := preload("res://tests/test_loud_case.gd")
const Room := preload("res://scenes/walk_area.tscn")
var keys := preload("res://tests/test_side_card_ui.gd").new()

func test_both_sums() -> String:
	if Q.answers() != [2.0, 3.1, 4.3]:
		return "Wrong choices."
	for row: Array in [[90, "3.0", "3.1", "4.3"], [30, "1.7", "1.0", "2.0"]]:
		var errors: Vector2 = Q.errors(row[0])
		if ["%.1f" % errors.x, "%.1f" % errors.y, "%.1f" % errors.length()] != row.slice(1):
			return "Wrong budget for %d meters." % row[0]
	return ""

func test_every_possible_draw() -> String:
	# Seeds select the odd lot and the compass bias. Exhaust their product.
	for draw: int in 54:
		# The compass reads low by the bias, so holding the bearing on it leads this far clockwise.
		var bias: int = 1 + draw % 2
		var foot: Vector2 = WhiteWalk.mark(0)
		for leg: int in range(1, 4):
			var odd: int = floori(draw / (2 * pow(3, leg - 1))) % 3
			var slips: Array[int] = Q.pattern(odd, leg)
			for i: int in 3:
				if absi(slips[i]) != 1 or Q.count(10 * (i + 1), slips) - Q.count(10 * i, slips) != 10 + slips[i]:
					return "Lost the slip in ten meters."
			var walked: float = 0
			while Q.count(walked, slips) < 30:
				walked += Walker.SPEED_MPS / 60
			var path: Vector2 = Vector2.UP.rotated(deg_to_rad(Q.BEARINGS[leg - 1] + bias)) * walked
			foot += path
			# On from where the last leg ended, or afresh from the cairn, where a load or a door puts you.
			for at: Vector2 in [foot, WhiteWalk.mark(leg - 1) + path]:
				if absi(Q.count(30, slips) - 30) != 1 or at.distance_to(WhiteWalk.lantern(leg)) > 3:
					return "Miss on leg %d of draw %d." % [leg, draw]
	return ""

func _stand(farm: Node, who: String, at: Vector2) -> void:
	farm._walkers().in_area[who] = {"area": WhiteWalk.ID, "pose": [at.x, 0.0, at.y, 0.0, 0.0]}

func test_weather_and_both_sides_of_each_door() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		var door: Dictionary = SideRooms.door(RelayHut.DOOR)
		for stage: String in [""] + Q.new().stages():
			farm.side_state[Q.ID].stage = stage
			if not SideRooms.is_open_from(door, RelayHut.ID, farm) or not SideRooms.is_open_from(SideRooms.door(WhiteWalk.DOOR), WhiteWalk.ID, farm):
				return "Trapped in " + stage
			if SideRooms.is_open_from(door, WhiteWalk.ID, farm) != (stage in ["", "arrived", "eaten", "home"]):
				return "Bad outside gate " + stage
			if WhiteWalk.air_is_clear(farm) != (stage in ["", "called", "packed", "home"]):
				return "Wrong weather " + stage
		return "")

func test_every_bias_a_save_can_have() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		for world: int in 40:
			farm.set_world_seed(world)
			if Q.bias(farm) not in [-1, -2]:
				return "The draws above miss a bias of %d." % Q.bias(farm)
		return "")

func test_landings_follow_the_walk() -> String:
	var held: Array = [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from]
	var why: String = Solo.new()._with(func(farm: Node, _who: String) -> String:
		var walk: WalkArea = WalkArea.get_area(WhiteWalk.ID)
		var hut: Vector2i = WhiteWalk.ROUTE[3] + Vector2i.DOWN
		for stage: String in [""] + Q.new().stages():
			farm.side_state[Q.ID].stage = stage
			var from_farm: Vector2i = SideRooms.lands(SideRooms.other_end(SideRooms.door(WhiteWalk.DOOR), ""), farm).back()
			var from_hut: Vector2i = SideRooms.lands(SideRooms.other_end(SideRooms.door(RelayHut.DOOR), RelayHut.ID), farm).back()
			var leg: int = Q.WALK.find(stage)
			var want: Array = [WhiteWalk.ROUTE[0], hut]
			if leg >= 0:
				want = [WhiteWalk.ROUTE[leg], WhiteWalk.ROUTE[leg]]
			elif stage == "arrived":
				want = [hut, hut]
			if [from_farm, from_hut] != want or walk.is_solid(from_farm) or walk.is_solid(from_hut):
				return "Landed at %s and %s in '%s'." % [from_farm, from_hut, stage]
			WhiteWalk.come_in(farm, Transform3D.IDENTITY)
			if WalkAreaScene.area_id != WhiteWalk.ID or WalkAreaScene.arrive_cell != from_farm:
				return "Coming in from the farm forgets the light in " + stage
			if leg >= 0:
				var light: Vector2 = WhiteWalk.lantern(leg + 1)
				if WhiteWalk.crosses_ridge(walk.cell_to_world(from_farm), Vector3(light.x, 0, light.y)):
					return "Snow between the landing and the next light in " + stage
		return "")
	WalkAreaScene.area_id = held[0]
	WalkAreaScene.arrive_cell = held[1]
	ZoneDepth.arrive_at = held[2]
	ZoneDepth.arrive_pending = held[3]
	ZoneDepth.arrive_from = held[4]
	return why

func test_the_shut_door_says_why() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		for stage: String in Q.new().stages():
			farm.side_state[Q.ID].stage = stage
			if WhiteWalk.door_open(farm):
				continue
			var want: String = Q.line("card_first" if stage in ["called", "packed"] else "shut")
			if WhiteWalk.shut_line(farm) != want:
				return "Wrong reason in %s: %s" % [stage, WhiteWalk.shut_line(farm)]
		return "")

func test_stop_short_sideways_and_past() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		farm.side_quests()
		if farm.quest_state.has(Q.ID):
			return "Early offer."
		Offers._before_supper(farm)
		farm.side_quests()
		_stand(farm, who, WhiteWalk.mark(0))
		if not farm.side_step(Q.ID, "open").ok or not farm.side_choose(Q.ID, "lemon").ok or not farm.side_answer(Q.ID, 4.3).ok:
			return "No storm."
		for i: int in 3:
			var now: float = GameClock.elapsed_days
			var leg: float = i + 1
			_stand(farm, who, WhiteWalk.mark(i))
			if farm.side_answer(Q.ID, leg).line != "Counted 0 m" or GameClock.elapsed_days != now:
				return "Paid at the start."
			var lamp := WhiteWalk.lantern(i + 1)
			var miss: Vector2 = [Vector2.UP * 9, Vector2.UP * 4, Vector2.UP * 4][i]
			_stand(farm, who, lamp + miss)
			var reply: Dictionary = farm.side_answer(Q.ID, leg)
			if reply.ok or not reply.line.begins_with(Q.line("miss")) or not reply.line.ends_with("90° on the compass." if i == 1 else "The leg is 30 m."):
				return "Wrong miss %s" % reply
			var paid: float = GameClock.elapsed_days
			if absf(paid - now - 1.0 / 24) > 1e-9 or farm.side_answer(Q.ID, leg).ok or GameClock.elapsed_days != paid:
				return "Wrong hour or paid twice on leg %d." % leg
			var saved: Dictionary = Offers.new()._saved(farm)
			# At the cell this would be in range. At the painted light it isn't.
			var toward: Vector2 = (WhiteWalk.mark(i + 1) - lamp).normalized()
			_stand(farm, who, lamp + toward * 3.01)
			if farm.side_answer(Q.ID, leg).ok or GameClock.elapsed_days != paid:
				return "Used the cell or charged again."
			_stand(farm, who, lamp + toward * 3)
			if not farm.side_answer(Q.ID, leg).ok or farm.side_state[Q.ID].found:
				return "Missed the rim of the light."
			if farm.farm_from_dict(saved) != "" or not farm.side_state[Q.ID].found or farm.side_state[Q.ID].stage != Q.WALK[i]:
				return "Lost the pan on reload."
			_stand(farm, who, WhiteWalk.mark(i + 1))
			if not farm.side_answer(Q.ID, leg).ok:
				return "Reload stuck."
		return "")

var scene: WalkAreaScene
var pad: bool

func _visit(id: String) -> void:
	if is_instance_valid(scene):
		scene.free()
	WalkAreaScene.area_id = id
	scene = Room.instantiate()
	keys.root.add_child(scene)
	scene.walker.set_physics_process(false)

func _card() -> SideCardUI:
	for child: Node in scene.get_children():
		if child is SideCardUI:
			return child
	return null

func _choose(index: int) -> void:
	var page: SideCardUI = _card()
	page._hold_until = 0
	for i: int in index + 1:
		keys._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if pad else -1)
	for i: int in 2:
		keys._press(KEY_ENTER, JOY_BUTTON_A if pad else -1)

func test_keyboard_and_pad_in_white_air() -> String:
	var held: Array = [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, GameClock.morning_waits, Controls.last_device, CoopWalkers.in_area.duplicate(true)]
	keys.root = (Engine.get_main_loop() as SceneTree).root
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	GameClock.morning_waits = false
	var why: String = await preload("res://tests/test_text_size.gd").new()._at(1.25, func() -> String:
		for i: int in 4:
			pad = i % 2 == 1
			var issue: String = await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(_play.bind(i))
			if is_instance_valid(scene):
				scene.free()
			if issue:
				return issue
		return "")
	WalkAreaScene.area_id = held[0]
	WalkAreaScene.arrive_cell = held[1]
	GameClock.morning_waits = held[2]
	Controls.last_device = held[3]
	CoopWalkers.in_area.assign(held[4])
	return why

func _play(index: int) -> String:
	GameClock.elapsed_days = 5
	GameState.set_world_seed(101 + index)
	GameState.quest_state.clear()
	GameState.side_state = SideCase.clean()
	GameState.hut_state = HutCase.clean()
	GameState.hut_secret = {}
	Offers._before_supper(GameState)
	GameState.side_quests()
	GameSettings.set_reduced_effects(pad)
	var xp: int = GameState.lab_xp
	var cr: int = GameState.credits
	var points: int = QuestEngine.points_of(GameState, GameState.local_player_id)
	var pick: String = Q.GIFTS[index % 3]
	_visit(WhiteWalk.ID)
	await keys.root.get_tree().physics_frame
	var air: WhiteAir = scene._air
	scene.use_nearest()
	if not _card() or not _card()._said.has(PlayerText.glue(Q.line("called"))) or air.panel.visible:
		return "No first card or early fog."
	_choose(index % 3)
	await keys.root.get_tree().process_frame
	if GameState.side_state[Q.ID].pick != pick or not keys.root.get_visible_rect().encloses(_card()._shell.panel.get_global_rect()):
		return "Pick or panel failed at large text."
	for i: int in 2:
		var now: float = GameClock.elapsed_days
		_choose(i)
		_card().free()
		scene.use_nearest()
		if not _card()._said.has(PlayerText.glue(Q.line("one" if i == 0 else "alone"))) or absf(GameClock.elapsed_days - now - SideCase.WRONG_DAYS) > 1e-9:
			return "Missing paid hint %d." % i
		_choose(i)
		if absf(GameClock.elapsed_days - now - SideCase.WRONG_DAYS) > 1e-9:
			return "Paid for the same hint twice."
	_choose(2)
	if _card().is_queued_for_deletion() or not _card()._said.has(PlayerText.glue(Q.line("planned"))):
		return "Lost the plan to a second press."
	_card().free()
	air._process(1)
	await keys.root.get_tree().process_frame
	if air.strength != 1 or not air.panel.visible or air._snow.emitting == pad or air.lamps[1].visible:
		return "Bad white air."
	if air._rope.visible:
		return "A rope shows the way before supper."
	if air._post.get_shader_parameter("outline") != 0:
		return "Distant outlines gave away the route."
	if not keys.root.get_visible_rect().encloses(air.panel.get_global_rect()) or scene._hint.get_global_rect().intersects(air.panel.get_global_rect()):
		return "Panel clipped or covered the prompt."
	await keys.root.get_tree().physics_frame
	if index == 0:
		var lost: String = _lost(air)
		if lost:
			return lost
	var why: String = await _walk(air, index >= 2)
	if why:
		return why
	scene.change_scene = func(_path: String) -> void: pass
	scene.use_nearest()
	if not scene._leaving or WalkAreaScene.area_id != RelayHut.ID:
		return "Could not enter after finding the door."
	_visit(RelayHut.ID)
	var hut := scene._root.get_node("RelayHut") as RelayHutRoom
	scene.walker.position = scene.area.cell_to_world(RelayHut.CELLS.table)
	scene._process(0)
	var earlier: Dictionary = Offers.new()._saved(GameState)
	scene.use_nearest()
	if not _card() or not _card()._said.has(PlayerText.glue(Q.line("ate_" + pick))) or not hut._chet.visible or hut._gift.name != "Supper_" + pick:
		return "No dinner for " + pick
	if GameState.farm_from_dict(earlier) != "" or is_instance_valid(hut._gift) or not _card()._said.is_empty():
		return "A later dinner leaked into the old save."
	_card().free()
	scene._process(0)
	scene.use_nearest()
	_card().free()
	scene.walker.position = scene.area.cell_to_world(RelayHut.EXIT)
	scene.change_scene = func(_path: String) -> void: pass
	scene.use_nearest()
	if not scene._leaving or WalkAreaScene.area_id != WhiteWalk.ID:
		return "White air trapped the diner."
	_visit(WhiteWalk.ID)
	scene._air._process(1)
	if not scene._air._rope.visible:
		return "Chet strung no rope."
	await keys.root.get_tree().physics_frame
	for i: int in [2, 1, 0]:
		var mark: Vector2 = WhiteWalk.mark(i)
		if i == 0:
			mark.x -= 0.84
		for tick: int in 600:
			var to: Vector3 = Vector3(mark.x, 0, mark.y) - scene.walker.position
			to.y = 0
			if to.length() < 0.15:
				break
			scene.walker.walk(to.normalized(), 1.0 / 60)
		if scene._dist(Vector3(mark.x, 0, mark.y)) > (1.0 if i == 0 else 0.2):
			return "Rope walk stuck at %s." % scene.walker.position
	scene._process(0)
	scene.use_nearest()
	scene._air._process(1)
	if not QuestEngine.is_done(GameState, Q.ID) or scene._air.panel.visible or not scene._air._rope.visible or not WhiteWalk.air_is_clear(GameState):
		return "Never got home."
	if scene._air._post.get_shader_parameter("outline") != 1:
		return "Clear weather lost the outlines."
	if GameState.credits != cr or GameState.lab_xp != xp + 100 or QuestEngine.points_of(GameState, GameState.local_player_id) != points + 1:
		return "Wrong payout."
	_visit(RelayHut.ID)
	hut = scene._root.get_node("RelayHut")
	return "" if not hut._chet and hut._gift.name == "Supper_" + pick else "Wrong revisit."

## Out by the hatch and back in, mid-leg: the next light must still be 30 counted meters away.
func _reenter(leg: int) -> String:
	WalkAreaScene.arrive_cell = SideRooms.lands(SideRooms.other_end(SideRooms.door(WhiteWalk.DOOR), ""), GameState).back()
	_visit(WhiteWalk.ID)
	await keys.root.get_tree().physics_frame
	scene._air._process(0)
	var mark: Vector2 = WhiteWalk.mark(leg)
	if scene._dist(Vector3(mark.x, 0, mark.y)) > 0.1 or scene._air.counted or scene._air._rope.visible:
		return "Came back in at %s for leg %d." % [scene.walker.position, leg + 1]
	return ""

func _walk(air: WhiteAir, index_reenters: bool) -> String:
	for i: int in 3:
		var target: int = Q.BEARINGS[i]
		var stick: Vector2 = [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)][i]
		if air.counted or not ScopeTheme.chip_text(air.panel).contains("Leg %d: %d°" % [i + 1, target]):
			return "No fresh zero or bearing."
		for tick: int in 900:
			scene.walker.walk(Walker.heading(stick, scene.camera.global_basis), 1.0 / 60)
			air._process(1.0 / 60)
			if air.compass != target:
				return "Wrong compass."
			if air.counted >= 30:
				break
		if i > 0 and index_reenters:
			var again: String = await _reenter(i)
			if again:
				return again
			air = scene._air
			for tick: int in 900:
				scene.walker.walk(Walker.heading(stick, scene.camera.global_basis), 1.0 / 60)
				air._process(1.0 / 60)
				if air.counted >= 30:
					break
		scene._process(0)
		# From the cairn itself the far bank can stop you a step short of 30, in sight of the light.
		if not scene.nearest_target().hint.contains(Q.line("look")) or air.counted < (29 if index_reenters else 30):
			return "Could not stop at 30 on leg %d, got %d at %s" % [i + 1, air.counted, scene.walker.position]
		scene.use_nearest()
		air._process(0)
		if air.leg != (i + 2) % 4 or air.counted or not air.lamps[i + 1].visible:
			return "Miss on leg %d at %s: %s" % [i + 1, scene.walker.position, scene._hint.text]
	return ""

func _lost(air: WhiteAir) -> String:
	var start: Vector3 = scene.walker.position
	var earlier: Dictionary
	# Pace the open strip without taking a new zero. The long count and the bearing both drift.
	for tick: int in 1600:
		scene.walker.walk(Vector3.BACK if tick % 600 < 300 else Vector3.FORWARD, 1.0 / 60)
		air._process(1.0 / 60)
		if tick == 150:
			scene._process(0)
			earlier = Offers.new()._saved(GameState)
		if air.meters >= 90:
			break
	if air.counted != 93 or Vector2(air.counted - 90, Q.errors(90).y).length() <= Q.LANTERN_M:
		return "An uninterrupted count lost its errors."
	scene._process(0)
	scene.use_nearest()
	air._process(0.1)
	if not air.lamps[1].visible or not air.pan.playing or air.pan.global_position.distance_to(Vector3(-15, 1, 16)) > 0.1:
		return "Missing or misplaced pan."
	if GameState.farm_from_dict(earlier) != "":
		return "Could not load the earlier walk."
	scene.walker.position = start
	scene._process(0)
	air._process(1)
	return "" if not air.pan.playing and not air.lamps[1].visible and not air.counted else "Kept a later pan or count."
