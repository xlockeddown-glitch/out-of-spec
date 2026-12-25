extends "res://tests/coop_net.gd"
## The Launch You Never See (ExportLaunch): the first silk export's rocket plays once on the
## live step to stage 7, for the host and for a guest, and never on a load or a join. It
## leaves nothing behind, collides with nothing, gives the view back on a key press, and the
## export still pays once. Every node is freed.

const HOST: String = GameState.HOST_PLAYER_ID
const SHIPPED: Dictionary = {
	"stage": 6, "crate": "consumed", "crate_count": 6, "calibrated": ["gauge", "thermometer", "scale"],
	"released_day": 3, "harvests_taken": 1, "harvest_announced": true,
}
## A player at the shuttle terminal, and one on the farm, 100 m from the pad.
const AT_TERMINAL := Vector3(7.5, 0.0, 100.0)
const ON_FARM := Vector3(0.0, 0.0, 6.0)
const TEMP_SETTINGS: String = "user://test_export_launch_settings.cfg"

var _said: Array[String] = []


## `body` gets a farm at stage 6, its commands, and a launch in the tree whose camera
## follows a player at the terminal.
func _with_launch(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	var held_settings: String = GameSettings.path
	GameSettings.path = TEMP_SETTINGS
	GameSettings.reset()
	GameClock.elapsed_days = 9.25
	FarmCommands.guest = false
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = _farm_at_six()
	commands.state = farm
	var player := Node3D.new()
	_root().add_child(player)
	player.global_position = AT_TERMINAL
	var camera := IsoCamera.new()
	camera.target = player
	_root().add_child(camera)
	var launch: ExportLaunch = _launch_for(farm, camera)
	var result: String = body.call(farm, commands, launch)
	for action: StringName in InputMap.get_actions():
		Input.action_release(action)
	launch.free()
	camera.free()
	player.free()
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	GameSettings.path = held_settings
	GameSettings.reset()
	if FileAccess.file_exists(TEMP_SETTINGS):
		DirAccess.remove_absolute(TEMP_SETTINGS)
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held
	return result


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _farm_at_six() -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(646464)
	farm.reset_credibility()
	farm.larder_state = SHIPPED.duplicate(true)
	return farm


func _launch_for(farm: Node, camera: IsoCamera) -> ExportLaunch:
	var launch := ExportLaunch.new()
	launch.farm = farm
	launch.camera = camera
	_said.clear()
	launch.said.connect(func(line: String) -> void: _said.append(line))
	_root().add_child(launch)
	launch.set_process(false)
	return launch


func _export(farm: GameStateScript, commands: Node) -> String:
	farm.park_rover(farm.rover_for(HOST), Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.05, Shuttle.TERMINAL_AT.y)))
	return commands.execute(HOST, &"larder_export", [])


func _run_to(launch: ExportLaunch, seconds: float) -> void:
	while launch.playing() and launch._t < seconds:
		launch.step(0.05)


func _left(launch: ExportLaunch) -> int:
	return launch.get_children().filter(func(child: Node) -> bool: return not child.is_queued_for_deletion()).size()


func test_the_live_export_plays_once_and_pays_once() -> String:
	return _with_launch(func(farm: GameStateScript, commands: Node, launch: ExportLaunch) -> String:
		farm.larder_changed.emit()
		if launch.playing():
			return "A change that stays at stage 6 must not launch."
		var credits: int = farm.credits
		var problem: String = _export(farm, commands)
		if problem != "":
			return "Setup: the export must go: " + problem
		if not launch.playing():
			return "The live step from 6 to 7 must launch."
		_run_to(launch, ExportLaunch.LIFTOFF_AT_S + 1.0)
		if launch._rocket.position.y < launch._pad().y + 1.0:
			return "The rocket must be climbing a second after lift-off."
		farm.larder_changed.emit()
		if launch._t < ExportLaunch.LIFTOFF_AT_S:
			return "Another change at stage 7 must not start it over."
		_run_to(launch, INF)
		if launch.playing() or _left(launch) != 0:
			return "The launch must end and take its %d parts away." % _left(launch)
		farm.larder_changed.emit()
		if launch.playing():
			return "Stage 7 must not launch again."
		var keys: Array[String] = ["count", "hold", "lin", "kestrel"]
		if _said != keys.map(func(key: String) -> String: return ExportLaunch.line(key)):
			return "The four lines must be said once each, in order: %s" % [_said]
		if _export(farm, commands) == "" or farm.credits != credits + GameState.LARDER_EXPORT_CREDITS:
			return "The export must pay exactly once, paid %d CR." % (farm.credits - credits)
		return ""
	)


func test_a_guest_sees_it_from_the_same_change() -> String:
	return _with_launch(func(farm: GameStateScript, commands: Node, _launch: ExportLaunch) -> String:
		var other: GameStateScript = _farm_at_six()
		var camera := IsoCamera.new()
		_root().add_child(camera)
		var launch: ExportLaunch = _launch_for(other, camera)
		var problem: String = _export(farm, commands)
		if problem == "":
			FarmCommands.guest = true
			problem = FarmSync.update(FarmSync.capture(farm), other)
			if problem == "" and not launch.playing():
				problem = "A guest on the farm must see the launch."
			if problem == "":
				_run_to(launch, INF)
				problem = FarmSync.update(FarmSync.capture(farm), other)
				if problem == "" and launch.playing():
					problem = "The guest's next update must not launch it again."
			FarmCommands.guest = false
		launch.free()
		camera.free()
		other.free()
		return problem
	)


func test_loading_and_joining_at_seven_play_nothing() -> String:
	return _with_launch(func(farm: GameStateScript, commands: Node, launch: ExportLaunch) -> String:
		var host: GameStateScript = _farm_at_six()
		commands.state = host
		var problem: String = _export(host, commands)
		if problem == "":
			problem = farm.farm_from_dict(host.farm_to_dict())
		if problem == "" and (int(farm.larder_state["stage"]) != 7 or launch.playing()):
			problem = "Loading a farm at stage 7 must play nothing."
		if problem == "":
			# The first sync of a join, onto a farm this machine had open at stage 6.
			farm.larder_state = SHIPPED.duplicate(true)
			launch._stage = 6
			FarmCommands.guest = true
			var held_open: bool = SaveGame.farm_open
			problem = FarmSync.join(FarmSync.capture(host), farm)
			SaveGame.farm_open = held_open
			FarmCommands.guest = false
			if problem == "" and launch.playing():
				problem = "Joining a farm at stage 7 must play nothing."
		if problem == "":
			var late := ExportLaunch.new()
			late.farm = farm
			_root().add_child(late)
			farm.larder_changed.emit()
			if late.playing():
				problem = "Coming back to the farm at stage 7 must play nothing."
			late.free()
		host.free()
		return problem
	)


func test_leaving_mid_launch_leaves_nothing_behind() -> String:
	return _with_launch(func(farm: GameStateScript, commands: Node, launch: ExportLaunch) -> String:
		if _export(farm, commands) != "":
			return "Setup: the export must go."
		_run_to(launch, ExportLaunch.LIFTOFF_AT_S + 2.0)
		var camera: IsoCamera = launch.camera
		if camera.v_offset < 1.0:
			return "Setup: the view should be up."
		_root().remove_child(launch)
		if launch.playing() or _left(launch) != 0 or not is_zero_approx(camera.v_offset):
			return "Leaving must end the launch and put the view back (%.3f m)." % camera.v_offset
		_root().add_child(launch)
		farm.larder_changed.emit()
		return "" if not launch.playing() else "Coming back must not start it again."
	)


func test_a_load_mid_launch_ends_it() -> String:
	return _with_launch(func(farm: GameStateScript, commands: Node, launch: ExportLaunch) -> String:
		if _export(farm, commands) != "":
			return "Setup: the export must go."
		_run_to(launch, ExportLaunch.LIFTOFF_AT_S)
		farm.farm_loaded.emit()
		return "" if not launch.playing() and _left(launch) == 0 else "A load must end the launch."
	)


func test_the_view_looks_up_and_a_key_brings_it_back() -> String:
	return _with_launch(func(_farm: GameStateScript, _commands: Node, launch: ExportLaunch) -> String:
		launch.play()
		_run_to(launch, ExportLaunch.IGNITION_AT_S - 0.1)
		if not is_zero_approx(launch.camera.v_offset):
			return "The view must hold still through the count."
		_run_to(launch, ExportLaunch.LIFTOFF_AT_S + 2.0)
		if absf(launch.camera.v_offset - ExportLaunch.LOOK_UP_M) > 0.01:
			return "The view should be %.1f m up, is %.3f." % [ExportLaunch.LOOK_UP_M, launch.camera.v_offset]
		var pressed: float = launch._t
		Input.action_press(&"rover_forward")
		_run_to(launch, pressed + ExportLaunch.LOOK_RETURN_S + 0.1)
		Input.action_release(&"rover_forward")
		if launch.camera.v_offset != 0.0:
			return "A key press must bring the view back, still %.3f m up." % launch.camera.v_offset
		_run_to(launch, pressed + 1.0)
		if launch.camera.v_offset != 0.0:
			return "The view must stay with the player once a key was pressed."
		if not launch.playing():
			return "A key press moves the view only; the rocket flies on."
		# Untouched, the view comes back by itself.
		launch.play()
		_run_to(launch, ExportLaunch.DONE_AT_S - 0.1)
		if launch.camera.v_offset != 0.0:
			return "The view must come back once the rocket is gone."
		# Someone already on the move is left alone.
		launch.play()
		Input.action_press(&"rover_forward")
		_run_to(launch, ExportLaunch.LIFTOFF_AT_S + 1.0)
		Input.action_release(&"rover_forward")
		return "" if launch.camera.v_offset == 0.0 else "The view must not move for a player who is driving."
	)


func test_far_from_the_pad_the_climb_passes_the_screen_and_the_view_stays() -> String:
	return _with_launch(func(_farm: GameStateScript, _commands: Node, launch: ExportLaunch) -> String:
		if not launch.pad_in_view():
			return "The slab must be in view from the terminal."
		launch.camera.target.global_position = ON_FARM
		if launch.pad_in_view():
			return "The slab must be out of view from the farm."
		launch.play()
		_run_to(launch, ExportLaunch.LIFTOFF_AT_S + 0.1)
		if launch._far == null:
			return "A far player should see the climb go past."
		var half := Vector2(launch.camera.size * 16.0 / 9.0, launch.camera.size) * 0.5
		var seen: int = 0
		while launch._t < ExportLaunch.GONE_AT_S - 0.05:
			launch.step(0.05)
			var away: Vector3 = launch._far.global_position - ON_FARM
			var at := Vector2(away.dot(launch.camera.global_basis.x), away.dot(launch.camera.global_basis.y))
			if at.length() < 5.0:
				return "The far rocket must keep off the player, came to %s." % at
			seen += int(absf(at.x) < half.x and absf(at.y) < half.y)
		if seen < 30:
			return "The far rocket was on screen for only %d of its steps." % seen
		return "" if launch.camera.v_offset == 0.0 else "The view must not move for a far player."
	)


## What is wrong with a rocket's shape, or "": a round hull under a round cap, with its orange
## seal and flame round too, each in its place, and nothing built of cubes.
func _rocket_problem(rocket: Node3D) -> String:
	var hull: bool = false
	var cap: bool = false
	for node: Node in rocket.find_children("*", "GeometryInstance3D", true, false):
		var part := node as MeshInstance3D
		if part == null or part.mesh is BoxMesh:
			return "%s is made of cubes." % node
		if part.get_parent() != rocket:
			continue
		if part.mesh is CylinderMesh and part.position.is_equal_approx(Vector3.UP * (ExportLaunch.FOOT_M + ExportLaunch.HULL_M * 0.5)):
			var tube := part.mesh as CylinderMesh
			hull = hull or (is_equal_approx(tube.height, ExportLaunch.HULL_M) and is_equal_approx(tube.top_radius, ExportLaunch.HULL_RADIUS_M) and tube.bottom_radius == tube.top_radius)
		if part.mesh is SphereMesh and part.position.is_equal_approx(Vector3.UP * (ExportLaunch.FOOT_M + ExportLaunch.HULL_M)):
			cap = cap or is_equal_approx((part.mesh as SphereMesh).radius, ExportLaunch.HULL_RADIUS_M)
	if not hull or not cap:
		return "It has lost its round hull (%s) or cap (%s)." % [hull, cap]
	var seal := rocket.get_node_or_null(^"OrangeSeal") as Node3D
	if seal == null or seal.get_child_count() != 2 or not is_equal_approx(seal.position.y, ExportLaunch.FOOT_M + ExportLaunch.HULL_M * 0.27):
		return "Its seal is not in its place."
	for i: int in 2:
		var wax := (seal.get_child(i) as MeshInstance3D).mesh as CylinderMesh
		if wax == null or not is_equal_approx(wax.top_radius, ExportLaunch.SEAL_RADIUS_M * [1.0, 0.55][i]):
			return "Its seal is not two round pieces."
		# Flat against the hull (0.8 m) on the side the farm camera sees, its face just outside it.
		var out := Vector3(0.70711, 0.0, 0.70711)
		var disc: Transform3D = seal.transform * (seal.get_child(i) as Node3D).transform
		var level := Vector3(disc.origin.x, 0.0, disc.origin.z)
		if not is_equal_approx(absf(disc.basis.y.dot(out)), 1.0) or level.distance_to(out * level.length()) > 0.001:
			return "Its seal does not lie flat on the hull's camera side: %s" % disc
		var face_m: float = level.dot(out) + wax.height * 0.5
		if absf(face_m - [0.826, 0.866][i]) > 0.001:
			return "Its seal's face is %.3f m from the hull's middle." % face_m
	var flame := rocket.get_node_or_null(^"Flame") as Node3D
	if flame == null or flame.get_child_count() != 2 or not flame.position.is_equal_approx(Vector3.UP * (ExportLaunch.FOOT_M - 0.3)):
		return "Its flame is not under the nozzle."
	for node: Node in flame.get_children():
		var cone := (node as MeshInstance3D).mesh as CylinderMesh
		if cone == null or cone.radial_segments != 16:
			return "Its flame is not round."
	return ""


func _is_ball(puffs: CPUParticles3D, radius_m: float) -> bool:
	var ball := puffs.mesh as SphereMesh
	return ball != null and is_equal_approx(ball.radius, radius_m) and is_equal_approx(ball.height, radius_m * 2.0)


## The rocket on its slab and the one that passes a far player's screen, and the puffs of both.
func test_the_rocket_and_its_puffs_are_round() -> String:
	return _with_launch(func(farm: GameStateScript, _commands: Node, launch: ExportLaunch) -> String:
		(farm.get(&"larder_state") as Dictionary)["seal"] = "orange"
		launch.play()
		_run_to(launch, ExportLaunch.LIFTOFF_AT_S + 0.5)
		var near: String = _rocket_problem(launch._rocket)
		if near != "":
			return "On the slab: %s" % near
		if not _is_ball(launch._dust, 0.55) or launch._dust.position != launch._pad() + Vector3.UP * 0.3:
			return "The dust is balls, blown from the slab."
		if not _is_ball(launch._trail, 0.5) or not launch._trail.position.is_equal_approx(launch._rocket.position + Vector3.UP * 0.2):
			return "The trail is balls, left at the rocket's foot."
		while launch.playing():
			launch.step(0.05)
		launch.camera.target.global_position = ON_FARM
		launch.play()
		_run_to(launch, ExportLaunch.LIFTOFF_AT_S + 0.5)
		if launch._far == null:
			return "Setup: a far player sees the climb go past."
		var far: String = _rocket_problem(launch._far)
		if far != "":
			return "Far away: %s" % far
		if not _is_ball(launch._far_trail, 0.5 * ExportLaunch.FAR_SCALE):
			return "The far trail is balls too."
		for later: float in [0.0, 1.0]:
			var before: Vector3 = launch._far.global_position
			_run_to(launch, ExportLaunch.LIFTOFF_AT_S + 0.5 + later)
			if later > 0.0 and before.distance_to(launch._far.global_position) < 1.0:
				return "Setup: the far rocket flies on."
			if not launch._far_trail.emitting or not launch._far_trail.global_position.is_equal_approx(launch._far.global_position):
				return "The far trail is left at the far rocket's foot, not at %s." % launch._far_trail.global_position
		return ""
	)


func test_nothing_collides_and_reduced_effects_calm_it() -> String:
	return _with_launch(func(_farm: GameStateScript, _commands: Node, launch: ExportLaunch) -> String:
		launch.play()
		_run_to(launch, ExportLaunch.LIFTOFF_AT_S + 0.5)
		if not launch.find_children("*", "CollisionObject3D", true, false).is_empty():
			return "The rocket must not collide with anything."
		var trail: int = launch._trail.amount
		var dust: int = launch._dust.amount
		GameSettings.set_reduced_effects(true)
		launch.play()
		if launch._trail.amount >= trail or launch._dust.amount >= dust:
			return "Reduced effects must mean less dust and trail."
		# With no shake the view only ever rises.
		var last: float = 0.0
		while launch._t < ExportLaunch.GONE_AT_S - 0.1:
			launch.step(0.02)
			if launch.camera.v_offset < last:
				return "Reduced effects must not shake the view."
			last = launch.camera.v_offset
		return "" if last > 1.0 else "Reduced effects should still look up."
	)


func test_the_count_line_is_said_when_the_count_starts() -> String:
	return _with_launch(func(_farm: GameStateScript, _commands: Node, launch: ExportLaunch) -> String:
		launch.play()
		_run_to(launch, ExportLaunch.LAND_S - 0.1)
		if not _said.is_empty():
			return "The count line must wait for the sign: %s" % [_said]
		_run_to(launch, ExportLaunch.LAND_S + 0.2)
		if _said != ([ExportLaunch.line("count")] as Array[String]):
			return "The count line must come as the sign starts to count: %s" % [_said]
		if ExportLaunch.count_text(ExportLaunch.LAND_S + 0.01) != "%d s" % ExportLaunch.COUNT_FROM:
			return "The words and the sign must give the same first number."
		return ""
	)


func test_the_count_holds_at_one_second_and_states_its_uncertainty() -> String:
	var shown: Array[String] = []
	for i: int in int(ExportLaunch.DONE_AT_S * 20.0):
		var text: String = ExportLaunch.count_text(i * 0.05)
		if text != "" and (shown.is_empty() or shown[-1] != text):
			shown.append(text)
	if shown != ["5 s", "4 s", "3 s", "2 s", ExportLaunch.HOLD_READING]:
		return "The count reads %s" % [shown]
	for key: String in ["count", "hold", "lin", "kestrel"]:
		var line: String = ExportLaunch.line(key)
		if line == "" or line.contains("{") or line.contains("PLACEHOLDER"):
			return "The %s line is not ready to show: '%s'" % [key, line]
	if not ExportLaunch.line("hold").contains(ExportLaunch.HOLD_READING):
		return "SPACEFLUX-SI must state the reading the sign shows."
	return ""


## What the parked shuttle is doing when the launch begins, and for how many seconds already.
const STARTS: Dictionary[String, float] = {
	"parked": 0.0, "hovering": 0.0, "landing": 0.1, "landing, half down": 0.8, "landing, almost down": 1.4,
	"leaving": 0.1, "leaving, half up": 0.5, "leaving, almost gone": 1.0,
}


## The shuttle parked on the slab the rocket lands on (PadShuttle); the test moves its time.
func _parked(launch: ExportLaunch) -> PadShuttle:
	var landing := LandingDressing.new()
	var none: Dictionary[Vector2i, int] = {}
	landing.build(none)
	_root().add_child(landing)
	var pad := PadShuttle.new()
	pad.landing = landing
	pad.launch = launch
	_root().add_child(pad)
	pad.set_process(false)
	pad.ship.set_process(false)
	return pad


func _drop_parked(pad: PadShuttle) -> void:
	pad.landing.free()
	pad.free()


func _tick(pad: PadShuttle, seconds: float) -> void:
	for i: int in roundi(seconds / 0.05):
		pad._process(0.05)
		pad.ship._process(0.05)


## The box round everything of `node` that can be seen.
func _seen_box(node: Node3D) -> AABB:
	var box := AABB()
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.is_visible_in_tree():
			var part: AABB = mesh.global_transform * mesh.get_aabb()
			box = part if box.size == Vector3.ZERO else box.merge(part)
	return box


## Plays a launch that has begun to its end, past the shuttle on its slab. The ship may never
## touch the rocket or its flame, is gone by the touchdown, and is back once it is over.
func _makes_way(launch: ExportLaunch, pad: PadShuttle) -> String:
	if not launch.playing():
		return "Setup: the launch must be playing."
	var turned_back: bool = false
	while launch.playing():
		launch.step(0.02)
		pad._process(0.02)
		pad.ship._process(0.02)
		if not launch.playing():
			break
		var ship: AABB = _seen_box(pad.ship.flyer)
		if ship.size != Vector3.ZERO and ship.intersects(_seen_box(launch._rocket)):
			return "The rocket meets the ship %.2f s in." % launch._t
		if launch._t >= ExportLaunch.LAND_S and pad.ship.flyer.visible and not turned_back:
			return "The ship is still in sight at %.2f s, with the rocket on its slab." % launch._t
		if launch._t >= ExportLaunch.IGNITION_AT_S and not turned_back:
			turned_back = true
			pad.ship.land()  # a flight of the player's own came to nothing: not back here now
			pad._process(0.02)
			if not pad.ship.is_away():
				return "Nothing may land the ship while the rocket has the slab."
	_tick(pad, 0.2 + ShuttleModel.LAND_S)
	if pad.ship.is_away() or pad.ship.is_flying() or not pad.ship.flyer.visible or pad.ship.flyer.position != Vector3.ZERO or pad.ship.position != Vector3.ZERO:
		return "The ship must be back on its slab afterwards: %s, %s" % [pad.ship.position, pad.ship.flyer.position]
	return ""


## Runs `check` as if the shuttle's model files were missing.
func _without_models(check: Callable) -> Variant:
	var was: String = ShuttleModel.folder
	ShuttleModel.folder = "res://nowhere/"
	var result: Variant = check.call()
	ShuttleModel.folder = was
	return result


## Has the parked shuttle do what `start` says, then plays a launch past it.
func _launch_past(launch: ExportLaunch, pad: PadShuttle, start: String, real: bool) -> String:
	if pad.ship.flyer.has_node(^"Ship") != real or pad.ship.flyer.has_node(^"ShuttleBody") == real:
		return "Setup: the real ship, or the boxes in its place."
	if start == "hovering":
		CoopWalkers.out["player_9"] = [pad.position.x, pad.position.y, pad.position.z, 0.0]
		_tick(pad, 1.0)
		CoopWalkers.out.clear()
		if pad.ship.flyer.position.y <= 0.0:
			return "Setup: the ship must be off the ground."
	elif start.begins_with("landing"):
		pad.ship.land()
	elif start.begins_with("leaving"):
		pad.ship.take_off()
	_tick(pad, STARTS[start])
	launch.play()
	return _makes_way(launch, pad)


## The Landing Fields and shuttles still in the tree: none, once a check is over, or they would
## spoil the ones after it.
func _left_parked() -> int:
	return _root().get_children().filter(func(node: Node) -> bool: return node is PadShuttle or node is LandingDressing).size()


func test_the_parked_shuttle_clears_the_slab_for_the_rocket_with_or_without_its_model() -> String:
	for real: bool in [true, false]:
		for start: String in STARTS:
			var fly: Callable = func() -> String:
				return _with_launch(func(_farm: GameStateScript, _commands: Node, launch: ExportLaunch) -> String:
					var pad: PadShuttle = _parked(launch)
					var found: String = _launch_past(launch, pad, start, real)
					_drop_parked(pad)
					return found)
			var problem: String = fly.call() if real else _without_models(fly)
			if _left_parked() != 0:
				problem += " %d of the Landing Field and its shuttle are left in the tree." % _left_parked()
			if problem != "":
				return "Model %s, %s: %s" % [real, start, problem]
	return ""


## From the same live change that plays the launch, on the host's screen and on a guest's.
func test_the_shuttle_clears_the_slab_on_a_guests_screen_too_and_hides_with_reduced_effects() -> String:
	for reduced: bool in [false, true]:
		var problem: String = _with_launch(func(farm: GameStateScript, commands: Node, launch: ExportLaunch) -> String:
			GameSettings.set_reduced_effects(reduced)
			var other: GameStateScript = _farm_at_six()
			var camera := IsoCamera.new()
			_root().add_child(camera)
			var guests: ExportLaunch = _launch_for(other, camera)
			var pads: Array[PadShuttle] = [_parked(launch), _parked(guests)]
			var found: String = _export(farm, commands)
			if found == "":
				FarmCommands.guest = true
				found = FarmSync.update(FarmSync.capture(farm), other)
			for i: int in pads.size():
				if found != "":
					break
				if reduced:
					pads[i]._process(0.02)
					if pads[i].ship.flyer.visible or pads[i].ship.is_flying():
						found = "With reduced effects the ship is simply gone."
				if found == "":
					found = _makes_way([launch, guests][i], pads[i])
				if found != "":
					found = "%s's screen: %s" % [["The host", "The guest"][i], found]
			FarmCommands.guest = false
			for pad: PadShuttle in pads:
				_drop_parked(pad)
			guests.free()
			camera.free()
			other.free()
			return found)
		if _left_parked() != 0:
			problem += " %d of the Landing Fields and shuttles are left in the tree." % _left_parked()
		if problem != "":
			return "Reduced effects %s: %s" % [reduced, problem]
	return ""


func test_the_farm_scene_has_it_wired_to_the_phone_and_camera() -> String:
	var held: Dictionary = GameState.larder_state
	GameState.larder_state = SHIPPED.duplicate(true)
	var scene: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	_root().add_child(scene)
	var launch := scene.find_child("ExportLaunch", true, false) as ExportLaunch
	var parked := scene.find_child("PadShuttle", true, false) as PadShuttle
	var problem: String = ""
	if launch == null or launch.camera == null:
		problem = "The farm must hold an ExportLaunch with its camera."
	else:
		GameState.larder_state["stage"] = 7
		GameState.larder_changed.emit()
		var hud: FieldPhoneHUD = scene.get_node("%FieldPhoneHUD") as FieldPhoneHUD
		if launch.playing():
			launch.step(ExportLaunch.LAND_S + 0.05)
		if not launch.playing():
			problem = "The farm's launch must follow GameState."
		elif not ExportLaunch.line("count") in Array(hud._log_lines):
			problem = "The phone must show the count line."
		else:
			parked._process(0.02)
			if not parked.ship.is_away():
				problem = "The shuttle parked on the slab must leave for the rocket."
	_root().remove_child(scene)
	scene.free()
	GameState.larder_state = held
	return problem
