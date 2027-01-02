class_name PolarHub
extends "res://scripts/basalt_tunnels.gd"
## The Polar Caps' scene (the third far site): the tunnels' scene with a hub of spiral troughs cut
## in layered ice (a core rack at the centre, ice spires, a notice board, the way down) and three
## depths below (layered-ice halls and old-climate ice cores to find). Built in code from primitives
## (PolarLook); the rules are PolarDepth's and the host's. The cold is told on the HUD; it is
## GameState's (`cold_since`, read through `cold_of`). The white-out is a pure function of the seed
## and the shared clock: fog on, far finds hidden. A look [PLACEHOLDER]: no art yet.

const Rope := preload("res://scripts/world/flag_rope.gd")
const ZoneGates := preload("res://scripts/world/zone_gates.gd")
const SIGN: String = "sign"
## The hatch down into the buried drill hut, on foot (PolarCrawl).
const CRAWL: String = "crawl_hatch"

## The snow drift's offset from the hatch (ZoneScatter keeps its cell clear).
const DRIFT_OFFSET := Vector3(2.4, 0.0, 1.0)
const DEPTH_DRIFT_CELL := Vector2i(9, 17)

## The cold reading last told, in steps of COLD_STEP percent, and whether it was past the warning.
const COLD_STEP: int = 10
var _told_cold_step: int = -1
var _told_warn: bool = false
var _whiteout_on: bool = false
var _hood: CanvasLayer
var _environment: Environment
var _decor: Node3D


func _zone_id() -> String:
	return PolarDepth.ZONE


func _build_zone() -> void:
	_below = ZoneDepth.local_depth > 0 and not ZoneDepth.local_layout.is_empty()
	_built_depth = ZoneDepth.local_depth if _below else 0
	_built_day = GameClock.get_day_index()
	GameClock.day_started.connect(_on_new_day)
	_depth_props = ZoneDepthProps.new()
	_rover.get_parent().add_child(_depth_props)
	WayUpBeacon.add_to_pad(_exit_pad, _built_depth)
	_decor = Node3D.new()
	_decor.name = "PolarDecor"
	_rover.get_parent().add_child(_decor)
	_build_whiteout()
	if _below:
		_depth_props.build_finds(ZoneDepth.local_layout, _taken_today())
		if PolarDepth.has_way_down(_built_depth):
			_depth_props.build_hatch(_built_depth, PolarDepth.ZONE)
		GameState.finds_changed.connect(_on_finds_changed)
		_build_depth_decor()
	else:
		_depth_props.build_hatch(0, PolarDepth.ZONE)
		_draw_sign()
		_build_hub_decor()
		_decor.add_child(Rope.new())
		_decor.add_child(preload("res://scripts/world/winter_core.gd").new())
		_decor.add_child(preload("res://scripts/world/glove_rail.gd").new())
		PolarCrawl.build_hub_hatch(_decor)
		FarBenchProps.porch(_decor.get_node("DrillHut"))
		_rover.get_parent().add_child(CampProps.new(PolarDepth.ZONE))
	_add_scatter()
	var trail := _rover.get_parent().get_node("ZoneTrail") as MultiMeshInstance3D
	PolarLook.add_floor(_decor, _built_depth, ZoneDepth.local_layout if _below else {},
			GameState.world_seed, _built_day, trail.get_meta(ZoneTrail.PLACED_META))


## The spiral's dressing: ice spires in the troughs, two stacks of layered ice, the core rack at
## the centre and a drift by the hatch (visual only, zero collision, the stem stays clear)
## [PLACEHOLDER].
func _build_hub_decor() -> void:
	var grid: PackedStringArray = PolarDepth.hub_grid()
	var salt: int = 0
	for entry: Array in PolarDepth.plan()["spires"]:
		PolarLook.add_spire(_decor, TunnelRock.at_in(grid, entry[0]), entry[1], salt, GameState.world_seed)
		salt += 3
	for entry: Array in PolarDepth.plan()["layers"]:
		PolarLook.add_ice_layers(_decor, TunnelRock.at_in(grid, entry[0]), entry[1], entry[2], salt)
		salt += 3
	PolarLook.add_core_rack(_decor, PolarDepth.centre_position())
	var hatch: Vector3 = PolarDepth.hatch_position()
	PolarLook.add_snow_drift(_decor, hatch + DRIFT_OFFSET, 1.1)
	FarHallArt.add_snow_foot(_decor)
	_decor.add_child(ZoneGates.new(PolarDepth.ZONE, GameState.world_seed))


## The depths' dressing: a spire in each hall and a drift by the trunk (visual only).
func _build_depth_decor() -> void:
	var grid: PackedStringArray = ZoneDepth.local_layout["grid"]
	var salt: int = 40
	for room: Rect2i in ZoneDepth.local_layout.get("rooms", []):
		PolarLook.add_spire(_decor, TunnelRock.at_in(grid, room.position), 2.6, salt, GameState.world_seed)
		salt += 3
	PolarLook.add_snow_drift(_decor, TunnelRock.at_in(grid, DEPTH_DRIFT_CELL), 1.2)


## The white-out's fog: this scene's own copy of the environment (the shared one is never
## touched), switched on and off by the synced clock.
func _build_whiteout() -> void:
	var holder := get_node_or_null("WorldView/WorldViewport/World/WorldEnvironment") as WorldEnvironment
	if holder == null or holder.environment == null:
		return
	_environment = holder.environment.duplicate() as Environment
	holder.environment = _environment
	_whiteout_on = PolarDepth.whiteout_active(GameState.world_seed, GameClock.elapsed_days)
	if _whiteout_on:
		_set_fog(true)


func _set_fog(on: bool) -> void:
	IceLook.set_whiteout_fog(_environment, on, PolarLook.SNOW_WHITE, PolarDepth.FOG_DENSITY,
		_rover.get_parent().get_node_or_null("IsoCamera") as IsoCamera)


## Fog by the synced clock and the seed (a pure function: every PC agrees); finds beyond
## PolarDepth.SEE_FINDS_M are not drawn while it lasts. Props that are not finds are never
## touched, so the hatch and the way out stay in view. A log line when it starts and ends.
func _watch_whiteout() -> void:
	var on: bool = PolarDepth.whiteout_active(GameState.world_seed, GameClock.elapsed_days)
	var hood: bool = not _below and FlagRopeQuest.hooded(GameState, GameState.local_player_id)
	if hood != (_hood != null):
		if hood:
			_hood = Rope.hood()
			_rover.get_parent().add_child(_hood)
		else:
			_hood.queue_free()
			_hood = null
		_hud.push_log(FlagRopeQuest.line("walking" if hood else "hood_off"))
	if hood:
		Rope.aim_hood(_hood, _actor_at())
	if on != _whiteout_on:
		_whiteout_on = on
		_set_fog(on)
		_hud.push_log(PolarDepth.WORDS["in" if on else "out"])
		if on:
			_tell_tip(&"whiteout")
		if not on and _below:
			_depth_props.show_taken(_taken_today())
	if on and _below:
		_hide_far_finds()


func _hide_far_finds() -> void:
	var taken: Array = _taken_today()
	var at: Vector3 = _actor_at()
	for find: Variant in ZoneDepth.local_layout.get("finds", []):
		var id: String = str((find as Dictionary)["id"])
		var node: Node3D = _depth_props.find_node(id)
		if node != null:
			var distance: float = node.global_position.distance_to(at)
			node.visible = not id in taken and PolarDepth.shown_in_whiteout(true, distance)


## The notice board with a snow cap and the cap's notices [PLACEHOLDER].
func _draw_sign() -> void:
	var board: Node3D = LavaHubProps.board_node("NOTICE BOARD")
	board.name = "NoticeSign"
	board.position = PolarDepth.sign_position()
	_depth_props.add_child(board)
	PolarLook.add_sign_trim(board)


func _process(_delta: float) -> void:
	_process_zone(_polar_near)
	_tell_cold()
	_watch_whiteout()


## The way down or the sign at the hub; below, the way further down or the nearest find: or {}.
func _polar_near() -> Dictionary:
	var at: Vector3 = _actor_at()
	if _below:
		if PolarDepth.has_way_down(_built_depth) and ZoneDepth.near_descent(at, _built_depth):
			return { "kind": HATCH, "id": "" }
		return _nearest_find()
	if PolarDepth.near_hatch(at):
		return { "kind": HATCH, "id": "" }
	# A driver with a flat rover needs the key for the tow. On foot the sign still opens.
	if PolarDepth.near_sign(at) and (_on_foot() or not _rover.is_flat()):
		return { "kind": SIGN, "id": "" }
	if PolarCrawl.near_hub_hatch(at):
		return { "kind": CRAWL, "id": "" }
	var camp := _camp_near()
	if not camp.is_empty() or (not _on_foot() and _rover.is_flat()):
		return camp
	if WhichWinterQuest.offered(GameState) and GameState.side_state[WhichWinterQuest.ID].stage != "" \
			and GameState.within_reach(at, WhichWinterQuest.stop(GameState.world_seed)):
		return {"kind": WhichWinterQuest.ID, "id": ""}
	if FlagRopeQuest.offered(GameState) \
			and GameState.side_state[FlagRopeQuest.ID].stage != "" and GameState.within_reach(at, FlagRopeQuest.post()):
		return {"kind": FlagRopeQuest.ID, "id": ""}
	if FlagRopeQuest.offered(GameState) and GameState.side_state[FlagRopeQuest.ID].stage == "worked" \
			and GameState.within_reach(at, Rope.red_end()):
		return {"kind": FlagRopeQuest.ID, "id": "far"}
	if GameState.side_state[WarmerQuest.ID].stage != "":
		var delta := at - WarmerQuest.stop()
		if Vector2(delta.x, delta.z).length() <= WarmerQuest.tune().reach_m:
			return {"kind": WarmerQuest.ID, "id": ""}
	return camp


## The pack's warmth, told in the log when the player comes in, every COLD_STEP percent, and when
## it crosses (or comes back under) the warning.
func _tell_cold() -> void:
	var used: float = GameState.cold_of(GameState.local_player_id)
	var step: int = int(used) / COLD_STEP
	var warn: bool = used >= PolarDepth.COLD_WARN
	if step == _told_cold_step and warn == _told_warn:
		return
	var first: bool = _told_cold_step < 0
	_told_cold_step = step
	_told_warn = warn
	if first and used <= 0.0:
		return
	_hud.push_log(PolarDepth.cold_text(used))
	if used > 0.0:
		_tell_tip(&"polar_cold")


func _tell_hub() -> void:
	var key: String = "%s:%s" % [_hub_near.get("kind", ""), _hub_near.get("id", "")] if not _hub_near.is_empty() else ""
	if key == _told_hub:
		return
	_told_hub = key
	match _hub_near.get("kind", ""):
		HATCH:
			var shut: String = GameState.polar_depth_problem(_built_depth + 1)
			_hud.push_log("WAY DOWN: press " + Controls.prompt(&"interact") + " to go down." if shut == "" else "WAY DOWN: " + shut)
		FIND:
			_hud.push_log("FIND: press " + Controls.prompt(&"interact") + " to take it.")
		SIGN:
			_hud.push_log("NOTICE SIGN: press " + Controls.prompt(&"interact") + " to read it.")
		CRAWL:
			var shut_crawl: String = _crawl_problem()
			_hud.push_log("DRILL HUT: press %s to climb down on foot (cold: it drains your suit)." % Controls.prompt(&"interact") if shut_crawl == "" else "DRILL HUT: " + shut_crawl)
		FlagRopeQuest.ID:
			_hud.push_log(FlagRopeQuest.line("verb"))
		WhichWinterQuest.ID:
			_hud.push_log(WhichWinterQuest.line("verb"))
		WarmerQuest.ID:
			_hud.push_log(WarmerQuest.line("verb"))
		CAMP:
			_tell_camp()


func _hub_verb(target: Dictionary) -> String:
	if target.get("kind", "") == HATCH and GameState.polar_depth_problem(_built_depth + 1) != "":
		return ""
	if target.get("kind", "") == CRAWL:
		return "Climb down into the drill hut" if _crawl_problem() == "" else ""
	if target.get("kind") == FlagRopeQuest.ID:
		return FlagRopeQuest.line("verb")
	if target.get("kind") == WhichWinterQuest.ID:
		return WhichWinterQuest.line("verb")
	if target.get("kind") == WarmerQuest.ID:
		return WarmerQuest.line("verb")
	return super._hub_verb(target)


func _gate_name() -> String:
	return "POLAR TRACK"


## Climbs down on foot; the rover stays parked where it is and the hut's exit brings the scene back to it.
func _go_crawl() -> void:
	if _crawl_problem() != "":
		_hud.push_log("DRILL HUT: " + _crawl_problem())
		return
	_prepare_crawl()
	SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)


func _prepare_crawl() -> void:
	_begin_crawl(PolarCrawl.ID)


func _use_hub(target: Dictionary) -> void:
	match target["kind"]:
		FlagRopeQuest.ID:
			SideCardUI.open_for(self, FlagRopeQuest.ID, FlagRopeQuest.card.bind(false, target.id == "far"))
		WhichWinterQuest.ID:
			SideCardUI.open_for(self, WhichWinterQuest.ID, WhichWinterQuest.card)
		WarmerQuest.ID:
			SideCardUI.open_for(self, WarmerQuest.ID, WarmerQuest.card)
		CRAWL:
			_go_crawl()
		SIGN:
			PolarBalloonQuest.new().open_board(self, _read_polar_notices)
		_:
			super._use_hub(target)


func _read_polar_notices() -> void:
	for line: String in NoticeBoard.lines(QuestEngine.quests(), GameState.quest_state,
			GameState.player_quest_state.get(GameState.local_player_id, {}), "zone", PolarDepth.ZONE):
		_hud.push_log(line)


func _taken_today() -> Array:
	return ZoneDepth.taken_today(GameState.finds_taken, PolarDepth.ZONE, GameClock.get_day_index())


func _use_find(find_id: String) -> void:
	var problem: String = await FarmCommands.request(&"take_find", [find_id, int(ZoneDepth.local_layout.get("day", 0))])
	if not is_inside_tree():
		return
	if problem == GameState.ICE_CORE_TAKEN_REPLY:
		# Not a refusal: the host's own words for a core that went in the cold box. Shown as they are.
		_hud.push_log("FIND: " + problem)
		return
	if problem != "":
		_hud.push_log("FIND: " + problem)
		return
	var find: Dictionary = ZoneDepth.find_in(ZoneDepth.local_layout, find_id)
	_hud.push_log("FIND: " + PolarDepth.reward_text(str(find.get("kind", "")), _built_depth))


func _on_rover_entered_exit() -> void:
	_hud.push_log(("WAY UP: press " + Controls.prompt(&"interact") + " to go up.") if _below else "POLAR TRACK: press " + Controls.prompt(&"interact") + " to drive down to the farm.")


## Takes the rover out onto the polar track and goes with it.
func _leave_tunnels() -> void:
	if _moving:
		return
	_moving = true
	if not GameState.rover_lent:
		# A field rover (the dome console's): the way home is the dome.
		var left: String = await FarmCommands.request(&"leave_zone")
		if not is_inside_tree():
			return
		if left != "":
			_moving = false
			_hud.push_log("POLAR TRACK: " + left)
			return
		SceneSwitcher.outside = SceneSwitcher.FARM_SCENE
		SceneSwitcher.go_to(SceneSwitcher.DOME_SCENE)
		return
	var problem: String = await FarmCommands.request(&"move_rover_polar", [false])
	if not is_inside_tree():
		return
	if problem != "":
		_moving = false
		_hud.push_log("POLAR TRACK: " + problem)
		return
	_move_granted = true
	_on_rover_place_changed()
