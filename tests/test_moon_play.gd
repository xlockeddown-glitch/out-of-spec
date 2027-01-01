extends "res://tests/moon_animal_play.gd"
## The long jump on Deimos and the seesaw on the farm's own moon (MoonPlay, DeimosJump, MoonSeesaw): what the host
## says, what is saved, and both as they are played.

const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const PAL: String = "player_2"
const OUT: Array[StringName] = [&"rover_steer_right", &"rover_steer_left", &"rover_till"]


func _farm_on(place: String) -> State:
	var farm: State = State.new()
	farm.build_registry()
	farm.world_seed = 77
	farm.own_moon = SIGNED.duplicate(true)
	farm.walkers_node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	farm.walkers_node.farm = farm
	farm.add_child(farm.walkers_node)
	for who: String in [ME, PAL]:
		farm.shuttle_trips[who] = _trip(place)
		farm.player_places[who] = [place, 0]
	return farm


func _stand(farm: State, who: String, moon: String, at: Vector3) -> void:
	farm.walkers_node.on_moon[who] = {"moon": moon, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _with_farm(place: String, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = DAY - 0.6
	var farm := _farm_on(place)
	var said: String = body.call(farm)
	farm.free()
	GameClock.elapsed_days = held
	return said


## Deimos has a hub of its own, which takes the place of the one that _on opens.
func _on(place: String, body: Callable) -> String:
	if place != Shuttle.DEIMOS:
		return await super(place, body)
	return await super(place, func(other: PhobosHub) -> String:
		_tree().root.remove_child(other)
		var hub := (load(SceneSwitcher.DEIMOS_SCENE) as PackedScene).instantiate() as DeimosHub
		hub.change_scene = func(_path: String) -> void: pass
		_tree().root.add_child(hub)
		var said: String = await body.call(hub)
		hub.free()
		return said)


## Like _on, and puts back what these two games keep.
func _play_on(place: String, body: Callable) -> String:
	var kept: Dictionary = GameState.moon_play
	var mode: int = MinigameSettings.mode()
	var said: String = await _on(place, func(hub: PhobosHub) -> String:
		GameState.moon_play = {}
		GameState.seesaw = {}
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		GameState.stray_cases_changed.emit()
		var problem: String = await body.call(hub)
		return problem)
	for action: StringName in OUT:
		Input.action_release(action)
	Engine.time_scale = 1.0
	MinigameSettings.set_mode(mode)
	GameState.moon_play = kept
	GameState.seesaw = {}
	return said


# --- The rules --------------------------------------------------------------------

func test_every_ring_can_be_reached_and_the_line_pays() -> String:
	var std := MinigameSettings.Mode.STANDARD
	var fall := MoonGravity.fall_mps2(Shuttle.DEIMOS)
	var pace := MoonGravity.speed_mps(Shuttle.DEIMOS)
	var plain := pace * 2.0 * MoonGravity.jump_mps(Shuttle.DEIMOS) / fall
	var best := pace * 2.0 * (MoonGravity.jump_mps(Shuttle.DEIMOS) + MoonPlay.number("jump", "spring_mps")) / fall
	var seen: Dictionary = {}
	for day: int in 200:
		var ring := MoonPlay.ring_m(77, day)
		if ring != MoonPlay.ring_m(77, day):
			return "Two rings on one day."
		if ring > best - 0.5 or ring < plain - MoonPlay.number("jump", "board_m"):
			return "Nobody gets to a ring at %s, between %s and %s." % [ring, plain, best]
		seen[ring] = true
	if seen.size() < 8:
		return "Too few rings: %s." % [seen.keys()]
	if MoonPlay.spring(0.0, std) != 1.0 or MoonPlay.spring(0.3, std) != 1.0 or MoonPlay.spring(1.7, std) != 0.0 \
			or MoonPlay.spring(0.8, std) <= MoonPlay.spring(1.2, std):
		return "The line does not pay."
	if MoonPlay.spring(0.5, MinigameSettings.Mode.RELAXED) <= MoonPlay.spring(0.5, std) or MoonPlay.spring(1.6, MinigameSettings.Mode.OFF) != 1.0 \
			or MoonPlay.ring_wide(MinigameSettings.Mode.RELAXED) <= MoonPlay.ring_wide(std) or MoonPlay.window_s(MinigameSettings.Mode.RELAXED) <= MoonPlay.window_s(std):
		return "The easy setting is no easier."
	if MoonPlay.on_lane(MoonPlay.lane_point(4.0, 1.5)).distance_to(Vector2(4.0, 1.5)) > 0.001:
		return "The lane is measured wrong."
	return ""


func test_every_sentence_is_short_enough() -> String:
	for key: String in DataManager.get_value(&"moon_play", "words", {}):
		var line := MoonPlay.word(key)
		if line == "" or line.length() > 150 or "—" in line:
			return "Mend %s: %s" % [key, line]
		if key.ends_with("_verb") and (line.length() > 36 or line.ends_with(".")):
			return "Mend this key: %s" % line
		if key.ends_with("_hint") and line.split(" ").size() > 18:
			return "Too long a hint: %s" % line
	return ""


func test_the_host_measures_a_jump() -> String:
	return _with_farm(Shuttle.DEIMOS, func(farm: State) -> String:
		var ring := MoonPlay.ring_m(77, DAY)
		var cm := roundi(ring * 100.0)
		if farm.land_long_jump(DAY, cm, true) != MoonPlay.word("jump_away"):
			return "A jump by nobody counts."
		_stand(farm, ME, Shuttle.DEIMOS, MoonPlay.lane_point(-5.0))
		if farm.land_long_jump(DAY, cm, true) == "":
			return "A jump from the other end counts."
		_stand(farm, ME, Shuttle.DEIMOS, MoonPlay.lane_point(ring))
		for bad: Array in [[DAY, 0, false], [DAY, -40, false], [DAY, 1900, false], [DAY + 1, cm, true]]:
			if farm.callv(&"land_long_jump", bad) == "":
				return "%s counts." % [bad]
		if not farm.moon_play.is_empty() or farm.skill_xp("stamina", ME) != 0:
			return "A refused jump left something."
		var xp: float = 0.0
		if farm.land_long_jump(DAY, cm - 50, false) != "" or farm.skill_xp("stamina", ME) != 0 or farm.moon_play.record != {"who": ME, "cm": cm - 50}:
			return "A jump beside the ring: %s." % farm.moon_play
		if farm.land_long_jump(DAY, cm, true) != "" or farm.skill_xp("stamina", ME) <= xp:
			return "The ring pays nothing."
		xp = farm.skill_xp("stamina", ME)
		if farm.land_long_jump(DAY, cm, true) != "" or farm.skill_xp("stamina", ME) != xp or farm.moon_play.ring != [ME]:
			return "The ring pays twice a day."
		if farm.land_long_jump(DAY, cm - 90, false) != "" or farm.moon_play.jumps[ME] != cm or farm.moon_play.record.cm != cm:
			return "A short jump takes a long one back."
		_stand(farm, PAL, Shuttle.DEIMOS, MoonPlay.lane_point(ring + 1.0))
		if farm.land_long_jump(DAY, cm + 100, false, PAL) != "" or farm.moon_play.record != {"who": PAL, "cm": cm + 100} or farm.moon_play.jumps.size() != 2:
			return "A friend's longer jump: %s." % farm.moon_play
		farm.player_places[ME] = [Shuttle.DEIMOS, 1]
		if farm.land_long_jump(DAY, cm, true) == "":
			return "One can jump from down in the tunnels."
		GameClock.elapsed_days += 1.0
		var next := MoonPlay.today(farm)
		if not next.jumps.is_empty() or not next.ring.is_empty() or next.record.cm != cm + 100:
			return "A new day: %s." % next
		if not MoonPlay.forget(farm, PAL) or farm.moon_play.record != {"who": "", "cm": cm + 100} or farm.moon_play.jumps.has(PAL):
			return "A forgotten guest stays on the board."
		return "")


func test_the_seesaw_goes_by_the_hosts_word() -> String:
	return _with_farm(Shuttle.OWN, func(farm: State) -> String:
		var at := MoonPlay.spot("seesaw", "at")
		var by := Vector3(at.x, 0, at.y)
		var hop := func(who: String, good: bool) -> String:
			farm.seesaw.at -= 10000
			return farm.push_seesaw(farm.seesaw.n, good, who)
		_stand(farm, ME, Shuttle.OWN, by + Vector3(9, 0, 0))
		if farm.sit_seesaw(0) == "":
			return "One can sit down from far away."
		_stand(farm, ME, Shuttle.OWN, by)
		_stand(farm, PAL, Shuttle.OWN, by)
		if farm.sit_seesaw(2) == "" or farm.sit_seesaw(0) != "" or farm.sit_seesaw(1) == "" or farm.sit_seesaw(0, PAL) != MoonPlay.word("seesaw_full"):
			return "The seats are mixed up: %s." % farm.seesaw
		if farm.push_seesaw(farm.seesaw.n, true) == "":
			return "A hop is over before it began."
		if farm.push_seesaw(farm.seesaw.n, true, PAL) == "":
			return "Somebody beside it can push."
		# Alone: every other hop is the sack's, and the sack never spoils it.
		for want: int in [1, 1, 2, 2, 1, 1]:
			var good: bool = want != 1 or farm.seesaw.n < 5
			if hop.call(ME, good) != "" or farm.seesaw.level != want:
				return "Level %d and not %d." % [farm.seesaw.level, want]
		if farm.sit_seesaw(1, PAL) != "" or farm.seesaw.level != 0 or farm.seesaw.flyer != 1:
			return "With a friend it starts again: %s." % farm.seesaw
		if hop.call(ME, true) == "":
			return "One can push for a friend."
		var n: int = farm.seesaw.n
		for i: int in 5:
			if hop.call(farm.seesaw.riders[farm.seesaw.flyer], true) != "" or farm.seesaw.level != i + 1:
				return "Two in time get no higher: %s." % farm.seesaw
		if farm.push_seesaw(n, true, PAL) != MoonPlay.word("seesaw_old"):
			return "An old hop counts."
		if farm.moon_play.bell.size() != 2 or farm.skill_xp("stamina", ME) <= 0 or farm.skill_xp("stamina", PAL) != farm.skill_xp("stamina", ME):
			return "The bells: %s." % farm.moon_play
		var xp: float = farm.skill_xp("stamina", ME)
		for i: int in 4:
			if hop.call(farm.seesaw.riders[farm.seesaw.flyer], true) != "":
				return "It stops after the bells."
		if farm.seesaw.level != 5 or farm.skill_xp("stamina", ME) != xp:
			return "The bells pay twice, or ring once only: %s." % farm.seesaw
		farm.player_places[PAL] = ["farm", 0]
		MoonPlay.tidy(farm)
		if farm.seesaw.riders != [ME, ""] or farm.seesaw.level != 0 or farm.leave_seesaw() != "" or not farm.seesaw.is_empty():
			return "They do not get off: %s." % farm.seesaw
		return "")


func test_it_is_saved_and_an_old_save_loads() -> String:
	return _with_farm(Shuttle.DEIMOS, func(farm: State) -> String:
		farm.moon_play = {"day": DAY, "jumps": {ME: 912}, "ring": [ME], "bell": [], "record": {"who": ME, "cm": 912}}
		farm.seesaw = {"riders": [ME, ""], "n": 1, "flyer": 0, "level": 0, "at": 5}
		var saved: Dictionary = farm.farm_to_dict().duplicate(true)
		if saved.has("seesaw"):
			return "Who sits on the seesaw is saved."
		var again: State = State.new()
		again.build_registry()
		var problem: String = again.farm_from_dict(saved)
		var got: Dictionary = again.moon_play
		again.free()
		if problem != "" or got.get("record", {}).get("cm") != 912 or MoonPlay.record_problem(got) != "":
			return "It does not come back: %s %s" % [problem, got]
		if MoonPlay.record_problem({}) != "":
			return "A save from before is refused."
		# It is kept with the stray cases, and neither takes the other away.
		var cases := {"total": 3, "players": {ME: {"day": DAY, "mask": 3, "opened": 2, "clean": 1}}}
		farm.stray_cases = cases.merged(farm.stray_cases)
		if farm.farm_dict_problem(farm.farm_to_dict()) != "" or farm.moon_play.record.cm != 912:
			return "It does not fit beside the stray cases: %s" % farm.farm_dict_problem(farm.farm_to_dict())
		farm.stray_cases[MoonPlay.KEY] = {"day": 1}
		if not farm.farm_dict_problem(farm.farm_to_dict()).contains("moon_play"):
			return "A damaged record is let in."
		farm.moon_play = {}
		if farm.stray_cases != cases:
			return "An empty record leaves something: %s" % farm.stray_cases
		for bad: Variant in [[], {"day": 1}, {"day": DAY, "jumps": {ME: 9999}, "ring": [], "bell": [], "record": {}},
				{"day": DAY, "jumps": {}, "ring": [4], "bell": [], "record": {}}, {"day": DAY, "jumps": {}, "ring": [], "bell": [], "record": {"cm": 5}}]:
			if MoonPlay.record_problem(bad) == "":
				return "This passes: %s" % [bad]
		for bad: Variant in [3, {"riders": []}, {"riders": ["", ""], "n": 1, "flyer": 0, "level": 0, "at": 5}, {"riders": [ME, ""], "n": 1, "flyer": 2, "level": 0, "at": 5}]:
			if MoonPlay.seesaw_problem(bad) == "":
				return "This seesaw passes: %s" % [bad]
		return MoonPlay.seesaw_problem(farm.seesaw))


# --- The long jump, played --------------------------------------------------------

## Runs up and jumps `short_m` before the line (INF: no key at all). Gives how far it went, or -1.
## At `quick` 1 the key is pressed to the tick, and `stick` is how far the stick is pushed.
func _run_up(hub: DeimosHub, short_m: float, beside_m: float = 0.0, quick: float = 3.0, stick: float = 1.0) -> int:
	var tree := _tree()
	hub.jump.last_cm = -1
	hub.walker.global_position = MoonPlay.lane_point(-6.0, beside_m) + Vector3.UP * 0.05
	hub.walker.velocity = Vector3.ZERO
	Engine.time_scale = quick
	for i: int in 20:
		await tree.physics_frame
	Input.action_press(&"rover_steer_right", stick)
	var pressed := false
	for i: int in 900:
		await tree.physics_frame
		var at := MoonPlay.on_lane(hub.walker.global_position)
		if pressed:
			Input.action_release(&"rover_till")
		elif at.x >= -short_m:
			pressed = true
			Input.action_press(&"rover_till")
		if hub.jump.last_cm >= 0 or at.x > 16.0:
			break
	Input.action_release(&"rover_steer_right")
	Input.action_release(&"rover_till")
	for i: int in 3:
		await tree.physics_frame
	Engine.time_scale = 1.0
	return hub.jump.last_cm


func test_a_jump_from_the_line_goes_farther() -> String:
	return await _play_on(Shuttle.DEIMOS, func(hub: DeimosHub) -> String:
		PhobosWalker.tethered = false
		var early: int = await _run_up(hub, 1.5)
		var close: int = await _run_up(hub, 0.25)
		if early < 400 or close < early + 250:
			return "From the line %d cm, from before it %d cm." % [close, early]
		var kept := MoonPlay.today(GameState)
		if kept.jumps.get(ME) != close or hub.jump.flags.size() != 1 or not hub.jump.record_flag.visible:
			return "No flag where they came down: %s." % kept
		var flag: Node3D = hub.jump.flags[ME]
		if absf(flag.position.x - close / 100.0) > 0.01:
			return "The flag stands somewhere else."
		if await _run_up(hub, -0.5) != -1:
			return "A jump from over the line counts."
		return "")


func _ring_is_farthest(hub: DeimosHub) -> void:
	while hub.jump.ring_m() < MoonPlay.number("jump", "ring_to_m") - 0.01:
		GameClock.elapsed_days += 1.0
		GameState.shuttle_trips[ME].ends_at += 1
	GameState.moon_play = {}
	hub.jump.refresh()


## A tenth of a second and more too soon is still good enough for the farthest ring, and SHARP gets there too.
func test_the_farthest_ring_is_won_with_fairly_good_timing() -> String:
	return await _play_on(Shuttle.DEIMOS, func(hub: DeimosHub) -> String:
		PhobosWalker.tethered = false
		_ring_is_farthest(hub)
		for turn: Array in [[MinigameSettings.Mode.STANDARD, 0.5], [MinigameSettings.Mode.SHARP, 0.3]]:
			GameState.moon_play = {}
			MinigameSettings.set_mode(turn[0])
			var cm: int = await _run_up(hub, turn[1], 0.0, 1.0)
			if ME not in MoonPlay.today(GameState).ring:
				return "%s m before the line goes %d cm, and the ring is at %s m." % [turn[1], cm, hub.jump.ring_m()]
		return "")


func test_a_stick_pushed_halfway_gets_there_with_the_minigames_off() -> String:
	return await _play_on(Shuttle.DEIMOS, func(hub: DeimosHub) -> String:
		PhobosWalker.tethered = false
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		_ring_is_farthest(hub)
		var top := [0.0]
		var watch := func() -> void: top[0] = maxf(top[0], hub.walker.global_position.y)
		_tree().physics_frame.connect(watch)
		var cm: int = await _run_up(hub, -INF, 1.0, 3.0, 0.6)
		_tree().physics_frame.disconnect(watch)
		if top[0] > 4.0 or top[0] < 1.0:
			return "It goes %s m up." % top[0]
		if absf(cm / 100.0 - hub.jump.ring_m()) > 0.4 or ME not in MoonPlay.today(GameState).ring:
			return "It lands at %d cm and the ring is at %s m." % [cm, hub.jump.ring_m()]
		return "")


func test_a_jump_beside_the_sand_is_told() -> String:
	return await _play_on(Shuttle.DEIMOS, func(hub: DeimosHub) -> String:
		PhobosWalker.tethered = false
		hub.jump._land(Vector2(7.0, 3.4))
		if hub._hint.text != MoonPlay.word("jump_beside") or hub.jump.last_cm != -1 or not GameState.moon_play.is_empty():
			return "Beside the sand: '%s', %s." % [hub._hint.text, GameState.moon_play]
		return "")


func test_with_the_minigames_off_the_board_jumps_into_the_ring() -> String:
	return await _play_on(Shuttle.DEIMOS, func(hub: DeimosHub) -> String:
		PhobosWalker.tethered = false
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		for shift: int in 2:
			GameState.moon_play = {}
			GameClock.elapsed_days += shift * 1.0
			GameState.shuttle_trips[ME].ends_at += shift
			hub.jump.refresh()
			var cm: int = await _run_up(hub, -INF)
			if absf(cm / 100.0 - hub.jump.ring_m()) > MoonPlay.ring_wide(MinigameSettings.Mode.OFF) or ME not in MoonPlay.today(GameState).ring:
				return "It lands at %d cm and the ring is at %s m." % [cm, hub.jump.ring_m()]
		return "")


func test_the_tether_is_mentioned_on_the_board() -> String:
	return await _play_on(Shuttle.DEIMOS, func(hub: DeimosHub) -> String:
		PhobosWalker.tethered = true
		if await _run_up(hub, 0.25) > 300 or not hub.jump._told:
			return "Nobody says that the tether holds them."
		return "")


func test_nothing_stands_in_the_lane() -> String:
	return await _play_on(Shuttle.DEIMOS, func(hub: DeimosHub) -> String:
		await _tree().physics_frame
		await _tree().physics_frame
		var query := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.45
		query.shape = ball
		query.exclude = [hub.walker.get_rid()]
		var space := hub.get_world_3d().direct_space_state
		for along: float in range(-7, 17):
			for beside: float in [-1.6, 0.0, 1.6]:
				query.transform.origin = MoonPlay.lane_point(along, beside) + Vector3.UP * 0.7
				for hit: Dictionary in space.intersect_shape(query):
					if not hit.collider is Clickable:
						return "%s is in the way %s m along." % [hit.collider.get_path(), along]
		for m: MeshInstance3D in hub.find_children("*", "MeshInstance3D", true, false):
			if hub.jump.is_ancestor_of(m) or hub.walker.is_ancestor_of(m) or not m.is_visible_in_tree():
				continue
			var box := m.global_transform * m.get_aabb()
			if box.size.y < 0.25 or box.end.y < 0.25 or box.size.length() > 14.0:
				continue
			var mid := MoonPlay.on_lane(box.get_center())
			var wide := Vector2(box.size.x, box.size.z).length() * 0.35
			if mid.x + wide > -6.5 and mid.x - wide < 15.0 and absf(mid.y) - wide < 1.9:
				return "%s stands in the lane at %s." % [hub.get_path_to(m), mid]
		# The sign is read with the key, and its key is nobody else's.
		_stand_by(hub, hub.jump.click.global_position * Vector3(1, 0, 1), Vector3(0.9, 0.1, 0.9))
		if hub._nearby_pick() != hub.jump.click or hub.jump.click.verb == "" or hub.jump.click.hint == "":
			return "The sign cannot be read."
		for other: Clickable in [hub.console_click, hub.board_click, hub.cache_click, hub.pod_click, hub.camp_click, hub.deep_hatch_click, hub.stray_click]:
			if Vector2(other.global_position.x - hub.jump.click.global_position.x, other.global_position.z - hub.jump.click.global_position.z).length() < 5.5:
				return "The sign is too close to %s." % other.name
		return "")


## The stones of the moon are drawn many at a time, so they are looked up by where the scatter put them.
func test_no_stone_lies_in_the_lane() -> String:
	return await _play_on(Shuttle.DEIMOS, func(hub: DeimosHub) -> String:
		var held: int = GameState.world_seed
		var inside := func(at: Vector3) -> bool:
			var lane := MoonPlay.on_lane(at)
			return lane.x > -6.5 and lane.x < 15.0 and absf(lane.y) < 2.2
		var problem := ""
		var tried := 0
		for farm_seed: int in range(1, 60):
			var laid: Array[Dictionary] = ZoneScatter.zone_props(Shuttle.DEIMOS, 0, farm_seed, 0)
			if not laid.any(func(prop: Dictionary) -> bool: return inside.call(ZoneScatter.transform_of(prop, ZoneScatter.MOON_GRID_SIZE).origin)):
				continue
			tried += 1
			GameState.world_seed = farm_seed
			for old: Node in hub.find_children("*", "MultiMeshInstance3D", true, false):
				old.free()
			hub._add_scatter()
			var seen := 0
			for drawing: Node in hub.find_children("*", "MultiMeshInstance3D", true, false):
				for pose: Transform3D in drawing.get_meta(ZoneTrail.PLACED_META, []):
					seen += 1
					if inside.call(pose.origin):
						problem = "On farm %d a %s lies in the lane at %s." % [farm_seed, drawing.name, MoonPlay.on_lane(pose.origin)]
			if seen == 0:
				problem = "No stone was seen at all."
			if problem != "" or tried == 3:
				break
		GameState.world_seed = held
		return problem if tried > 0 else "No farm has a stone there, so this proves nothing.")


# --- The seesaw, played -----------------------------------------------------------

func _tell(hub: PhobosHub) -> void:
	CoopWalkers.moon_moved(hub._moon(), hub.walker.global_position, 0.0, 0.0)


func _sit_down(hub: OwnMoonHub) -> bool:
	var seesaw := hub.seesaw
	seesaw.set_process(false)
	hub.mouse.set_process(false)
	_stand_by(hub, seesaw.to_global(Vector3(-1.4, 0.1, 1.2)), Vector3.ZERO)
	_tell(hub)
	return hub._nearby_pick() == seesaw.click and seesaw.click.verb == MoonPlay.word("seesaw_verb")


## Goes on to `off_s` after the next landing, a little at a time. The host's own clock is moved along.
func _fly(seesaw: MoonSeesaw, off_s: float) -> void:
	GameState.seesaw.at -= 10000
	var n: int = GameState.seesaw.n
	while seesaw.clock < seesaw.air_s() + off_s and GameState.seesaw.get("n") == n:
		seesaw._process(1.0 / 60.0)


func test_the_seesaw_is_pushed_up_to_the_bells() -> String:
	return await _play_on(Shuttle.OWN, func(hub: OwnMoonHub) -> String:
		var seesaw := hub.seesaw
		for pad: bool in [false, true]:
			GameState.moon_play = {}
			if not _sit_down(hub):
				return "The key does not find the seesaw."
			_press(pad)
			if seesaw.my_seat() != 0 or hub.walker.is_physics_processing():
				return "Nobody sat down: %s." % GameState.seesaw
			var tops: Array[float] = []
			for i: int in 5:
				var level: int = GameState.seesaw.level
				if level != i or seesaw.flyer() != 0:
					return "Hop %d: %s." % [i, GameState.seesaw]
				_fly(seesaw, -seesaw.air_s() * 0.5)
				tops.append(hub.walker.global_position.y)
				_fly(seesaw, -0.05)
				if hub._nearby_pick() != seesaw.click or seesaw.click.verb != MoonPlay.word("seesaw_push"):
					return "There is no key to push with."
				_press(pad)
				_fly(seesaw, 0.1)
				if GameState.seesaw.level != i + 1:
					return "A push in time does nothing: %s, %s." % [GameState.seesaw, seesaw.pushed]
				# Then the sack flies, and comes down by itself.
				_fly(seesaw, 0.1)
			for i: int in 4:
				if tops[i + 1] < tops[i] + 0.25:
					return "It gets no higher: %s." % [tops]
			if ME not in GameState.moon_play.bell:
				return "No bell."
			var spot := hub.walker.global_position
			Input.action_press(&"rover_steer_left")
			for i: int in 60:
				seesaw._process(1.0 / 60.0)
			Input.action_release(&"rover_steer_left")
			if seesaw.my_seat() >= 0 or not hub.walker.is_physics_processing() or hub.walker.model.scale != Vector3.ONE or hub.walker.global_position.distance_to(spot) < 0.5:
				return "Walking does not get one off it."
		return "")


func test_a_push_at_the_wrong_time_drops_a_step() -> String:
	return await _play_on(Shuttle.OWN, func(hub: OwnMoonHub) -> String:
		var seesaw := hub.seesaw
		if not _sit_down(hub):
			return "The key does not find the seesaw."
		seesaw.use()
		for way: String in ["early", "late", "good", "late"]:
			var before: int = GameState.seesaw.level
			_fly(seesaw, -0.6 if way == "early" else -0.02)
			if way != "late":
				seesaw.use()
			if seesaw.pushed != ("" if way == "late" else way):
				return "%s is taken for %s." % [way, seesaw.pushed]
			_fly(seesaw, 1.0)
			if GameState.seesaw.level != (before + 1 if way == "good" else maxi(before - 1, 0)) or seesaw.flyer() != 1:
				return "%s: %s." % [way, GameState.seesaw]
			_fly(seesaw, 1.0)
		# With the minigames off every push comes in time.
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		for i: int in 10:
			if seesaw.can_push():
				return "There is a push to time with the minigames off."
			_fly(seesaw, 1.0)
		if ME not in GameState.moon_play.get("bell", []):
			return "It does not get to the bells by itself: %s." % GameState.seesaw
		return "")


func test_the_seesaw_only_says_what_helps() -> String:
	return await _play_on(Shuttle.OWN, func(hub: OwnMoonHub) -> String:
		var seesaw := hub.seesaw
		if not _sit_down(hub):
			return "The key does not find the seesaw."
		seesaw.use()
		var late := MoonPlay.word("seesaw_late")
		# Who only sits hears it once, and again after a push.
		for turn: Array in [[false, late], [false, ""], [true, MoonPlay.word("seesaw_early")], [false, late], [false, ""]]:
			hub._hint.text = ""
			_fly(seesaw, -0.6)
			if turn[0]:
				seesaw.use()
			_fly(seesaw, 1.0)
			if hub._hint.text != turn[1]:
				return "%s: it says '%s'." % [turn, hub._hint.text]
			_fly(seesaw, 1.0)
		# The hop after the bell comes down however one pushes, so nothing is said about it.
		for push: bool in [true, false]:
			GameState.seesaw.level = int(MoonPlay.number("seesaw", "top"))
			_fly(seesaw, -0.6)
			hub._hint.text = ""
			if push:
				seesaw.use()
			_fly(seesaw, 1.0)
			if hub._hint.text != "":
				return "After the bell it says '%s'." % hub._hint.text
			_fly(seesaw, 1.0)
		return "")


func test_the_key_pushes_whatever_the_mouse_rests_on() -> String:
	return await _play_on(Shuttle.OWN, func(hub: OwnMoonHub) -> String:
		var seesaw := hub.seesaw
		if not _sit_down(hub):
			return "The key does not find the seesaw."
		seesaw.use()
		_fly(seesaw, -0.05)
		Clickable.hovered = hub.console_click
		_press()
		Clickable.hovered = null
		return "" if seesaw.pushed == "good" else "The key does not push: '%s'." % seesaw.pushed)


func test_it_stands_level_and_clear_on_every_rock() -> String:
	var at := MoonPlay.spot("seesaw", "at")
	if at != OwnMoonGround.LEVELS["Seesaw"][0]:
		return "The ground is level in another place."
	for rock: String in OwnMoonGround.SHAPES:
		var middle := OwnMoonGround.height(rock, at)
		for i: int in 16:
			if absf(OwnMoonGround.height(rock, at + Vector2.from_angle(TAU * i / 16.0) * 1.95) - middle) > 0.03:
				return "It stands crooked on the %s." % rock
	for other: String in OwnMoonGround.LEVELS:
		if other != "Seesaw" and at.distance_to(OwnMoonGround.LEVELS[other][0]) < float(OwnMoonGround.LEVELS[other][1]) + 2.6:
			return "It stands in the way of the %s." % other
	return ""
