class_name IceCaves
extends "res://scripts/basalt_tunnels.gd"
## The Polar Ice Caves' scene (zones step 15): the Lava Tubes' scene with the caves' hub (the
## way down, a notice board, the heater crate, pale ice walls) and its depths (rooms and
## finds, no rockfalls). Built in code from primitives (IceLook); the rules are IceDepth's and
## the host's. The cold is GameState's (`cold_since`); this scene only tells it on the HUD.
## A look [PLACEHOLDER]: no art yet.

const CRATE: String = "crate"
const SIGN: String = "sign"
const POD: String = "pod"
## The hatch down into the on-foot crawlspace (slice 322).
const CRAWL: String = "crawl_hatch"
## The lamp line (StationProjects): its id is what a press does there now.
const PROJECT: String = "project"
const POD_OPENED_TEXT: String = "The pod unseals with a breath of warm air."

## The cold reading last told, in steps of COLD_STEP percent, and whether it was past the threshold.
const COLD_STEP: int = 10
var _told_cold_step: int = -1
var _told_drift: bool = false
var _told_probe: bool = false
var _decor: Node3D


func _zone_id() -> String:
	return IceDepth.ZONE


func _build_zone() -> void:
	_below = ZoneDepth.local_depth > 0 and not ZoneDepth.local_layout.is_empty()
	_built_depth = ZoneDepth.local_depth if _below else 0
	_built_day = GameClock.get_day_index()
	GameClock.day_started.connect(_on_new_day)
	_depth_props = ZoneDepthProps.new()
	_rover.get_parent().add_child(_depth_props)
	WayUpBeacon.add_to_pad(_exit_pad, _built_depth)
	_decor = Node3D.new()
	_decor.name = "IceDecor"
	_rover.get_parent().add_child(_decor)
	_build_ice_hazards()
	if _below:
		_depth_props.build_finds(ZoneDepth.local_layout, _taken_today(), IceDepth.NAMES)
		if IceDepth.has_way_down(_built_depth):
			_depth_props.build_hatch(_built_depth)
		_build_depth_decor()
		GameState.finds_changed.connect(_on_finds_changed)
	else:
		_depth_props.build_hatch()
		IceLook.add_heater_crate(_depth_props, IceDepth.crate_position())
		IceLook.add_test_pod(_depth_props, IceDepth.pod_position())
		_draw_sign()
		_build_hub_decor()
		_rover.get_parent().add_child(CampProps.new(IceDepth.ZONE))
	if _built_depth == 0 or ZoneDepth.is_lift_depth(_built_depth, _zone_id()):
		_depth_props.build_lift(_built_depth, GameState.is_lift_repaired(IceDepth.ZONE, _lift_depth()))
		GameState.lifts_changed.connect(_on_lifts_changed)
	_add_scatter()
	_build_mood()


## Where the ice glows on a dusky floor: the landing and the middle of each room. Slick ice needs no
## clear spot: it is see-through, so it is drawn over a mood (ZoneMood).
func _hung_lamps() -> Array[Vector3]:
	var data: Dictionary = ZoneDepth.local_layout
	var out: Array[Vector3] = [TunnelRock.at_in(data["grid"], IceDepth.LANDING.get_center())]
	for room: Rect2i in data["rooms"]:
		out.append(TunnelRock.at_in(data["grid"], room.get_center()))
	return out


## Hub dressing: icicles hung from the hall walls, frost patches on open floor outside the
## keep-clear ring, and a frozen probe and drill rack near the landing (visual only) [PLACEHOLDER].
func _build_hub_decor() -> void:
	_add_frost_and_icicles(ZoneDepth.grid_for(0, GameState.world_seed, 0, IceDepth.ZONE), {}, IceDressing.HANG_M)
	IceLook.add_frozen_probe(_decor, Vector3(4.6, 0.0, 19.2), -28.0)
	IceLook.add_drill_rack(_decor, Vector3(-6.2, 0.0, 15.4), 0.0)
	_build_crawl_hatch()
	var lamps := LampLine.new()
	lamps.said.connect(func(text: String) -> void: _hud.push_log("LAMP LINE: " + text))
	_decor.add_child(lamps)


## A frosted plate with a label over the crawlspace hatch (slice 322) [PLACEHOLDER].
func _build_crawl_hatch() -> void:
	var at: Vector3 = IceCrawl.hub_position()
	_decor.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.8, 0.08, 1.8)), at + Vector3(0.0, 0.04, 0.0), TunnelLook.flat_mat(Color(0.55, 0.75, 0.9))))
	_decor.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.4, 0.10, 1.4)), at + Vector3(0.0, 0.06, 0.0), TunnelLook.flat_mat(Color(0.10, 0.14, 0.2))))
	_decor.add_child(TunnelLook.label("CRAWLSPACE", at + Vector3(0.0, 1.0, 0.0), Color(0.7, 0.88, 1.0)))


## Depth dressing: flush frost patches on open floor and icicles hung from passage walls, none
## inside the keep-clear ring, a frozen probe tucked against the west landing wall, and an
## ice-core drill rack flat against the east landing wall (visual only, zero collision, rover
## path clear) [PLACEHOLDER].
func _build_depth_decor() -> void:
	_add_frost_and_icicles(ZoneDepth.local_layout["grid"], ZoneDepth.local_layout, IceDressing.HANG_M)
	IceLook.add_frozen_probe(_decor, Vector3(-11.4, 0.0, 15.0), 35.0)
	IceLook.add_drill_rack(_decor, Vector3(8.4, 0.0, 16.5), -90.0)


## Slice 286: the frost patches and icicle clusters IceDressing places (from the seed and the
## grid), at `hang_m` for the icicles.
func _add_frost_and_icicles(grid: PackedStringArray, layout_data: Dictionary, hang_m: float) -> void:
	var day: int = _built_day if _below else 0
	var ice: Array[PackedVector2Array] = []
	for cell: Vector2i in _slick:
		var middle: Vector3 = TunnelRock.at_in(grid, cell)
		ice.append(Transform2D(0.0, Vector2(middle.x, middle.z)) * IceSheets.outline(cell, _slick))
	for entry: Dictionary in IceDressing.frost(GameState.world_seed, IceDepth.ZONE, _built_depth, day, grid, layout_data):
		var at: Vector3 = TunnelRock.at_in(grid, entry["cell"])
		IceLook.add_frost_patch(_decor, at, entry["size"], float(entry["yaw"]), ice)
	for entry: Dictionary in IceDressing.icicles(GameState.world_seed, IceDepth.ZONE, _built_depth, day, grid, layout_data):
		IceLook.add_icicle_cluster(_decor, IceDressing.icicle_position(grid, entry, hang_m), float(entry["width"]), 0.85, float(entry["yaw"]))


## The notice board: the Lava hub's with frosted ice trim and the Ice Caves' notices [PLACEHOLDER].
func _draw_sign() -> void:
	var board: Node3D = LavaHubProps.board_node("NOTICE BOARD")
	board.name = "NoticeSign"
	board.position = IceDepth.sign_position()
	_depth_props.add_child(board)
	IceLook.add_sign_trim(board)


# --- Slick ice and white-out (IceSlick holds the rules) ----------------------------

## Today's slick cells (depth 1) and the cell the rover was last seen on.
var _slick: Array[Vector2i] = []
var _slick_last: Vector2i = Vector2i(-1, -1)
var _whiteout_on: bool = false
var _environment: Environment


## Draws the day's slick cells and takes a private copy of the Environment, so fog can come and go.
func _build_ice_hazards() -> void:
	var holder := get_node_or_null("WorldView/WorldViewport/World/WorldEnvironment") as WorldEnvironment
	if holder != null and holder.environment != null:
		_environment = holder.environment.duplicate() as Environment
		holder.environment = _environment
		_whiteout_on = IceSlick.whiteout_active(GameState.world_seed, GameClock.elapsed_days)
		if _whiteout_on:
			_set_fog(true)
	if not _below:
		return
	_slick = IceSlick.slick_cells(GameState.world_seed, _built_depth, _built_day)
	var grid: PackedStringArray = ZoneDepth.local_layout["grid"]
	# Ice and frost are both the built day's, so each is drawn knowing where the other lies.
	var frost: Array[Transform2D] = []
	for entry: Dictionary in IceDressing.frost(GameState.world_seed, IceDepth.ZONE, _built_depth, _built_day, grid, ZoneDepth.local_layout):
		var at: Vector3 = TunnelRock.at_in(grid, entry["cell"])
		frost.append(IceSheets.frost_ground(Vector2(at.x, at.z), entry["size"], float(entry["yaw"])))
	for cell: Vector2i in _slick:
		IceLook.add_slick_patch(_decor, TunnelRock.at_in(grid, cell), cell, _slick, frost)


## The host's own rover rolling onto a slick cell: the host decides the skid (GameState.ice_rolled
## parks the rover and bumps its epoch, and every PC snaps to the place). A guest's drive is
## watched by the host from the poses it accepts (CoopRovers), so a guest sends nothing and does
## nothing here.
func _watch_ice() -> void:
	if _on_foot():
		_slick_last = Vector2i(-1, -1)
		return
	if not _below or _slick.is_empty():
		return
	var cell: Vector2i = ZoneHazards.cell_of(_rover.global_position)
	if cell == _slick_last:
		return
	var from: Vector2i = _slick_last
	_slick_last = cell  # always current, so a lapsed guest lease cannot read an old cell as a step
	var free: bool = _rover.away_text() == "" and not SceneSwitcher.is_busy() and not _moving \
			and CoopRovers.driver(GameState.TUNNEL_ROVER) in ["", GameState.local_player_id]
	if not free:
		return
	if FarmCommands.guest:
		# The host decides the skid; a guest's own screen is told on meeting the slick ice.
		if from != Vector2i(-1, -1) and IceSlick.is_slick(_slick, cell):  # driven onto it, not parked on it
			_tell_tip(&"slick")
		return
	if GameState.ice_rolled(GameState.local_player_id, from, cell, _rover.global_basis):
		_hud.push_log("ICE: " + IceSlick.WORDS["skid"])
		_tell_tip(&"slick")
		_slick_last = Vector2i(-1, -1)  # the rover was put on a new place: look again from there


func _set_fog(on: bool) -> void:
	IceLook.set_whiteout_fog(_environment, on, IceLook.ICE_PALE, IceSlick.FOG_DENSITY,
		_rover.get_parent().get_node_or_null("IsoCamera") as IsoCamera)


## Fog by the synced clock and the seed (a pure function: every PC agrees); finds beyond
## IceSlick.SEE_FINDS_M are not drawn while it lasts. Props that are not finds are never touched,
## so the hatch, the entry and the way out stay in view. A log line when it starts and ends.
func _watch_whiteout() -> void:
	var on: bool = IceSlick.whiteout_active(GameState.world_seed, GameClock.elapsed_days)
	if on != _whiteout_on:
		_whiteout_on = on
		_set_fog(on)
		_hud.push_log("WHITE-OUT: " + IceSlick.WORDS["in" if on else "out"])
		if on:
			_tell_tip(&"whiteout")
		if not on and _below:
			_depth_props.show_taken(_taken_today())
	if on and _below:
		_hide_far_finds()


func _hide_far_finds() -> void:
	var at: Vector3 = _actor_at()
	var taken: Array = _taken_today()
	for find: Variant in ZoneDepth.local_layout.get("finds", []):
		var id: String = str((find as Dictionary)["id"])
		var node: Node3D = _depth_props.find_node(id)
		if node != null:
			var distance: float = node.global_position.distance_to(at)
			node.visible = not id in taken and IceSlick.shown_in_whiteout(true, distance)


func _gate_name() -> String:
	return "ICE RAMP"


func _process(_delta: float) -> void:
	_process_zone(_ice_near)
	_tell_probe()
	_tell_cold()
	_watch_ice()
	_watch_whiteout()


## The soil probe has its own action (survey), so it never takes E from the lift or a find.
func _menu_actions() -> Array[StringName]:
	var actions: Array[StringName] = super._menu_actions()
	actions.append(&"survey")
	return actions


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"survey") and _rover.away_text() == "" and not SceneSwitcher.is_busy():
		get_viewport().set_input_as_handled()
		_read_probe()
		return
	super._unhandled_input(event)


## Told once on coming below.
func _tell_probe() -> void:
	if _below and not _told_probe and _rover.away_text() == "":
		_told_probe = true
		_hud.push_log("PROBE: press %s to read the soil probe here." % Controls.prompt(&"survey"))


## Reads the soil probe: the host decides and records where. The readout is this
## screen's, and says only what the host's answer says it recorded.
func _read_probe() -> void:
	var answer: Dictionary = await FarmCommands.request(&"read_cave_probe", [])
	if not is_inside_tree():
		return
	_hud.push_log(probe_readout(answer))


static func probe_readout(answer: Dictionary) -> String:
	if not bool(answer.get("ok", false)):
		return "PROBE: " + str(answer.get("reason", ""))
	var text: String = "PROBE: soil probe read at depth %s" % SP811.integer(int(answer.get("depth", 0)))
	if bool(answer.get("at_lift", false)):
		text += ", at the lift"
	elif bool(answer.get("lift_broken", false)):
		text += ". The lift is broken, so this is not a lift check"
	return text + "."


## The nearby hatch, lift, find or hub fixture, or {}.
func _ice_near() -> Dictionary:
	var at: Vector3 = _actor_at()
	if _below:
		if IceDepth.has_way_down(_built_depth) and ZoneDepth.near_descent(at, _built_depth):
			return { "kind": HATCH, "id": "" }
		var found: Dictionary = _nearest_find()
		if not found.is_empty():
			return found
		if ZoneDepth.is_lift_depth(_built_depth, _zone_id()) and ZoneDepth.near_lift(at, _built_depth):
			return _lift_target()
		return {}
	if IceDepth.near_hatch(at):
		return { "kind": HATCH, "id": "" }
	if ZoneDepth.near_lift(at, 0):
		return _lift_target()
	if IceDepth.near_crate(at):
		return { "kind": CRATE, "id": "" }
	if IceDepth.near_sign(at):
		return { "kind": SIGN, "id": "" }
	if IceDepth.near_pod(at):
		return { "kind": POD, "id": "" }
	if IceCrawl.near_hub_hatch(at):
		return { "kind": CRAWL, "id": "" }
	var lamps: String = StationProjects.site_state(GameState, GameState.local_player_id, StationProjects.LAMP_LINE)
	if lamps != "":
		return { "kind": PROJECT, "id": lamps }
	return _camp_near()


func _lift_target() -> Dictionary:
	return { "kind": LIFT, "id": "repaired" if GameState.is_lift_repaired(IceDepth.ZONE, _lift_depth()) else "broken" }


## What shuts the lift: only the ride down from the hub is gated, the way up never is.
func _lift_gate() -> String:
	if _built_depth != 0:
		return ""
	return GameState.ice_depth_problem(ZoneDepth.LIFT_EVERY)


func _lift_prompt() -> String:
	var shut: String = _lift_gate()
	return super._lift_prompt() if shut == "" else "LIFT: " + shut


## The HUD has no status line, so the cold is told in the log: when the player comes in, every
## COLD_STEP percent, and when the pack crosses (or comes back under) the drift threshold.
func _tell_cold() -> void:
	var cold: float = GameState.cold_of(GameState.local_player_id)
	var step: int = int(cold) / COLD_STEP
	var drifting: bool = IceDepth.is_drifting(cold)
	if step == _told_cold_step and drifting == _told_drift:
		return
	var first: bool = _told_cold_step < 0
	_told_cold_step = step
	_told_drift = drifting
	if first and cold <= 0.0:
		return
	_hud.push_log(IceDepth.cold_text(cold))
	if cold > 0.0:
		_tell_tip(&"cold")


func _tell_hub() -> void:
	var key: String = "%s:%s" % [_hub_near.get("kind", ""), _hub_near.get("id", "")] if not _hub_near.is_empty() else ""
	if key == _told_hub:
		return
	_told_hub = key
	match _hub_near.get("kind", ""):
		HATCH:
			var shut: String = GameState.ice_depth_problem(_built_depth + 1)
			_hud.push_log("WAY DOWN: press " + Controls.prompt(&"interact") + " to go down." if shut == "" else "WAY DOWN: " + shut)
		LIFT:
			_hud.push_log(_lift_prompt())
			if _below and GameState.is_lift_repaired(_zone_id(), _built_depth):
				_hud.push_log("PROBE: press %s to check the soil probe at the lift." % Controls.prompt(&"survey"))
		FIND:
			_hud.push_log("FIND: press " + Controls.prompt(&"interact") + " to take it.")
		CRATE:
			_hud.push_log("HEATER CRATE: a heater cartridge costs %d CR and resets the cold. Press %s to buy one." % [
				IceDepth.HEATER_COST_CREDITS, Controls.prompt(&"interact")])
		SIGN:
			_hud.push_log("NOTICE SIGN: press " + Controls.prompt(&"interact") + " to read it.")
		CRAWL:
			var shut_crawl: String = _crawl_problem()
			_hud.push_log("CRAWLSPACE: press %s to climb in on foot (cold: it drains your suit)." % Controls.prompt(&"interact") if shut_crawl == "" else "CRAWLSPACE: " + shut_crawl)
		POD:
			_hud.push_log("TEST POD: " + IceDepth.POD_LINE + (" Opened today." if GameState.test_pod_opened_today() else " Press " + Controls.prompt(&"interact") + " to open it."))
		PROJECT:
			var verb: String = StationProjects.site_verb(GameState, StationProjects.LAMP_LINE, _hub_near["id"])
			if verb != "":
				_hud.push_log("LAMP LINE: press %s to %s." % [Controls.prompt(&"interact"), verb])
		CAMP:
			_tell_camp()


func _hub_verb(target: Dictionary) -> String:
	match target.get("kind", ""):
		CRAWL:
			return "Climb into the crawlspace" if _crawl_problem() == "" else ""
		HATCH:
			return VERB_DOWN if GameState.ice_depth_problem(_built_depth + 1) == "" else ""
		LIFT:
			return super._hub_verb(target) if _lift_gate() == "" else ""
		CRATE:
			return "Buy a heater"
		POD:
			return "" if GameState.test_pod_opened_today() else "Open the pod"
		PROJECT:
			var verb: String = StationProjects.site_verb(GameState, StationProjects.LAMP_LINE, target["id"])
			return verb.left(1).to_upper() + verb.substr(1)
	return super._hub_verb(target)


func _use_hub(target: Dictionary) -> void:
	match target["kind"]:
		CRAWL:
			_go_crawl()
		CRATE:
			_use_crate()
		SIGN:
			for line: String in NoticeBoard.lines(QuestEngine.quests(), GameState.quest_state,
					GameState.player_quest_state.get(GameState.local_player_id, {}), "zone", IceDepth.ZONE):
				_hud.push_log(line)
		POD:
			_use_pod()
		PROJECT:
			_use_lamp_line()
		_:
			super._use_hub(target)


## Climbs down on foot; the rover stays parked and the area's exit puts this scene back.
func _go_crawl() -> void:
	if _moving or CoopWalkers.asking or SceneSwitcher.is_busy():
		return
	if _crawl_problem() != "":
		_hud.push_log("CRAWLSPACE: " + _crawl_problem())
		return
	if FarmCommands.guest and _on_foot():
		# The last ordinary step may be lost. Keep the hub on screen until
		# the host's roster puts this walker in the maze.
		_asked = true
		CoopWalkers.asking = true
		CoopWalkers.ice_admitted = false
		var until: int = Time.get_ticks_msec() + CoopWalkers.SILENT_MS
		while _on_foot() and IceCrawl.near_hub_hatch(_actor_at()) and not CoopWalkers.ice_admitted \
				and Time.get_ticks_msec() < until and CoopWalkers.asking and not SceneSwitcher.is_busy():
			CoopWalkers.ask_ice_entry()
			await get_tree().create_timer(0.15).timeout
			if not is_inside_tree():
				return
		_asked = false
		CoopWalkers.asking = false
		if not CoopWalkers.ice_admitted or not _on_foot() or not IceCrawl.near_hub_hatch(_actor_at()) or SceneSwitcher.is_busy():
			CoopWalkers.tell_left(IceCrawl.ID)
			_hud.push_log("CRAWLSPACE: Step up to the hatch and try again.", true)
			return
	_begin_crawl(IceCrawl.ID)
	SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)


## Opens the test pod: the host decides (once a day for the farm, only from the Ice Caves).
func _use_pod() -> void:
	var reply: String = await FarmCommands.request(&"open_test_pod", [])
	if not is_inside_tree():
		return
	_told_hub = ""
	_hud.push_log("TEST POD: " + (reply if reply != "" else POD_OPENED_TEXT))


func _use_lamp_line() -> void:
	var told: String = await StationProjects.press_site(GameState, StationProjects.LAMP_LINE)
	if is_inside_tree() and told != "":
		_hud.push_log("LAMP LINE: " + told)


func _use_crate() -> void:
	var problem: String = await FarmCommands.request(&"buy_heater", [])
	if not is_inside_tree():
		return
	_told_hub = ""
	_told_cold_step = -1
	_hud.push_log("HEATER CRATE: " + (problem if problem != "" else "a heater cartridge warms the pack back up (%d CR)." % IceDepth.HEATER_COST_CREDITS))


func _taken_today() -> Array:
	return ZoneDepth.taken_today(GameState.finds_taken, IceDepth.ZONE, GameClock.get_day_index())


func _use_find(find_id: String) -> void:
	var problem: String = await FarmCommands.request(&"take_find", [find_id, int(ZoneDepth.local_layout.get("day", 0))])
	if not is_inside_tree():
		return
	if problem != "":
		_hud.push_log("FIND: " + problem)
		return
	var find: Dictionary = ZoneDepth.find_in(ZoneDepth.local_layout, find_id)
	_hud.push_log("FIND: " + IceDepth.reward_text(str(find.get("kind", "")), _built_depth))


func _on_rover_entered_exit() -> void:
	_hud.push_log("WAY UP: press " + Controls.prompt(&"interact") + " to go up." if _below else "ICE RAMP: press " + Controls.prompt(&"interact") + " to drive out.")


## Takes the rover out of the ramp and goes with it.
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
			_hud.push_log("ICE RAMP: " + left)
			return
		SceneSwitcher.outside = SceneSwitcher.FARM_SCENE
		SceneSwitcher.go_to(SceneSwitcher.DOME_SCENE)
		return
	var problem: String = await FarmCommands.request(&"move_rover_ice", [false])
	if not is_inside_tree():
		return
	if problem != "":
		_moving = false
		_hud.push_log("ICE RAMP: " + problem)
		return
	_move_granted = true
	_on_rover_place_changed()
