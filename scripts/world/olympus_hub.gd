class_name OlympusHub
extends "res://scripts/basalt_tunnels.gd"
## The Olympus Mons caves' scene (the second far site): the tunnels' scene with a huge lava-tube
## hall (a shaft of skylight, a few huge breakdown blocks, the way down, a notice board) and its
## depths (further along the tube: rooms, finds, a skylight each). Built in code from primitives
## (OlympusLook); the rules are OlympusDepth's and the host's. Heat is told on the HUD; it is
## GameState's (`cold_since`, read through `cold_of`). Below, the phone points back to the skylight
## once the player has left a marker (leave_marker: B, or D-pad right). A look [PLACEHOLDER]: no art yet.

const ZoneGates := preload("res://scripts/world/zone_gates.gd")
## The pillars either side of the way down, from the hatch (x is mirrored).
const POST_OFFSET := Vector3(1.1, 0.0, -1.6)
const SIGN: String = "sign"
## The hatch down into the on-foot vent crawl (slice 323).
const CRAWL: String = "crawl_hatch"

const BREAKDOWN_HEIGHT_M: float = 4.5  # [PLACEHOLDER]

## The heat reading last told, in steps of HEAT_STEP percent, and whether it was past the warning.
const HEAT_STEP: int = 10
var _told_heat_step: int = -1
var _told_warn: bool = false
var _decor: Node3D
var _swing: OlympusSwing
var _beacons: Node3D
## Where this depth's skylight is, taken at the build.
var _skylight: Vector3


func _zone_id() -> String:
	return OlympusDepth.ZONE


func _build_zone() -> void:
	_below = ZoneDepth.local_depth > 0 and not ZoneDepth.local_layout.is_empty()
	_built_depth = ZoneDepth.local_depth if _below else 0
	_built_day = GameClock.get_day_index()
	GameClock.day_started.connect(_on_new_day)
	_depth_props = ZoneDepthProps.new()
	_rover.get_parent().add_child(_depth_props)
	WayUpBeacon.add_to_pad(_exit_pad, _built_depth)
	_decor = Node3D.new()
	_decor.name = "OlympusDecor"
	_rover.get_parent().add_child(_decor)
	if _below:
		_depth_props.build_finds(ZoneDepth.local_layout, _taken_today())
		if _built_depth < OlympusDepth.MAX_DEPTH:
			_depth_props.build_hatch(_built_depth, OlympusDepth.ZONE)
		GameState.finds_changed.connect(_on_finds_changed)
		_beacons = Node3D.new()
		_beacons.name = "MarkerBeacons"
		_rover.get_parent().add_child(_beacons)
		GameState.olympus_changed.connect(_draw_markers)
		_draw_markers()
		_skylight = TunnelRock.at(ZoneDepth.local_layout["skylight"])
		var sky: Vector3 = skylight_position()
		OlympusLook.add_skylight(_decor, sky)
		for block: Rect2i in ZoneDepth.local_layout["blocks"]:
			var centre: Vector3 = (TunnelRock.at(block.position) + TunnelRock.at(block.end - Vector2i.ONE)) * 0.5
			var size := Vector3(block.size.x * TunnelRock.CELL_M, BREAKDOWN_HEIGHT_M, block.size.y * TunnelRock.CELL_M)
			OlympusLook.add_breakdown_block(_decor, centre, size, 0, true)
	else:
		_depth_props.build_hatch(0, OlympusDepth.ZONE)
		_draw_sign()
		_build_hub_decor()
		OlympusCrawl.build_hub_hatch(_decor)
		_decor.add_child(PimChalk.new())
		_decor.add_child(GeraldPot.new())
		_swing = OlympusSwing.new()
		_decor.add_child(_swing)
		_rover.get_parent().add_child(CampProps.new(OlympusDepth.ZONE))
		_decor.add_child(ZoneGates.new(OlympusDepth.ZONE, GameState.world_seed))
	_add_scatter()


## Where the skylight is on the screen the rover is on: the hall's, or the depth's own.
## Kept from the build: leaving for the title clears the layout while this scene still fades out.
func skylight_position() -> Vector3:
	return _skylight if _below else OlympusDepth.hub_skylight_position()


## The shaft of light and the huge breakdown blocks (visual only, zero collision, the stem and the
## open middle stay clear) [PLACEHOLDER].
func _build_hub_decor() -> void:
	OlympusLook.add_skylight(_decor, OlympusDepth.hub_skylight_position())
	for block: Dictionary in OlympusLook.hub_blocks(GameState.world_seed):
		OlympusLook.add_breakdown_block(_decor, block["at"], block["size"], block["salt"])
	var hatch: Vector3 = OlympusDepth.hatch_position()
	for side: float in [-POST_OFFSET.x, POST_OFFSET.x]:
		OlympusLook.add_pillar(_decor, Vector3(hatch.x + side, 0.0, hatch.z + POST_OFFSET.z), 2.4)
	FarHallArt.add_lava_foot(_decor)


## A small beacon at the marker each player left on this depth today (every marker is shown).
func _draw_markers() -> void:
	if _beacons == null or not is_instance_valid(_beacons):
		return
	for child: Node in _beacons.get_children():
		_beacons.remove_child(child)
		child.queue_free()
	var day: int = GameClock.get_day_index()
	for key: Variant in GameState.olympus_markers:
		var entry: Variant = GameState.olympus_markers[key]
		if not entry is Array or (entry as Array).size() < 3 or int(entry[0]) != day:
			continue
		if not str(key).ends_with(":%d" % _built_depth):
			continue
		OlympusLook.add_marker_beacon(_beacons, TunnelRock.at(Vector2i(int(entry[1]), int(entry[2]))))


## The notice board with an ember cap and the tube's notices [PLACEHOLDER].
func _draw_sign() -> void:
	var board: Node3D = LavaHubProps.board_node("NOTICE BOARD")
	board.name = "NoticeSign"
	board.position = OlympusDepth.sign_position()
	_depth_props.add_child(board)
	OlympusLook.add_sign_trim(board)


## The phone's line: the way back to the skylight if the player has left a marker on this depth
## today (`from` is the player, `to` the skylight), else the usual line `usual`. The hall under the
## skylight (depth 0) has no heading.
static func phone_line(below: bool, marked: bool, from: Vector3, to: Vector3, usual: String) -> String:
	if below and marked:
		return OlympusDepth.heading_text(from, to)
	return usual


func _process(_delta: float) -> void:
	_process_zone(_olympus_near)
	_tell_heat()


func _tell_phone(at: Vector3) -> void:
	var usual: String = GameState.molt_text() if GameState.has_skill_unlock("molt_on_phone") else ""
	var marked: bool = _below and at.is_finite() and OlympusDepth.has_marker(GameState.olympus_markers, GameState.local_player_id, _built_depth, GameClock.get_day_index())
	_hud.set_molt(phone_line(_below, marked, at, skylight_position() if _below else Vector3.ZERO, usual), marked)


## The way down or the sign at the hub; below, the way further down or the nearest find: or {}.
func _olympus_near() -> Dictionary:
	var at: Vector3 = _actor_at()
	if _below:
		if _built_depth < OlympusDepth.MAX_DEPTH and ZoneDepth.near_descent(at, _built_depth):
			return { "kind": HATCH, "id": "" }
		return _nearest_find()
	if OlympusDepth.near_hatch(at):
		return { "kind": HATCH, "id": "" }
	if OlympusDepth.near_sign(at):
		return { "kind": SIGN, "id": "" }
	if OlympusCrawl.near_hub_hatch(at):
		return { "kind": CRAWL, "id": "" }
	var camp := _camp_near()
	if not camp.is_empty():
		return camp
	if GameState.side_state[GeraldQuest.ID].stage != "":
		at.y = 0
		if at.distance_to(GeraldQuest.stop()) <= GeraldQuest.tune().reach_m:
			return {"kind": "seedling", "id": ""}
	if _swing.visible and (_on_foot() or not _rover.is_flat()) and at.is_finite():
		at.y = 0
		if at.distance_to(SorryBoltQuest.stop()) <= SorryBoltQuest.tune().reach_m:
			return {"kind": SorryBoltQuest.ID, "id": ""}
	return PimChalk.near(at)


## The suit's cooling, told in the log when the player comes in, every HEAT_STEP percent, and when
## the pack crosses (or comes back under) the warning.
func _tell_heat() -> void:
	var used: float = GameState.cold_of(GameState.local_player_id)
	var step: int = int(used) / HEAT_STEP
	var warn: bool = used >= OlympusDepth.HEAT_WARN
	if step == _told_heat_step and warn == _told_warn:
		return
	var first: bool = _told_heat_step < 0
	_told_heat_step = step
	_told_warn = warn
	if first and used <= 0.0:
		return
	_hud.push_log(OlympusDepth.heat_text(used))
	if used > 0.0:
		_tell_tip(&"suit_heat")


func _tell_hub() -> void:
	var key: String = "%s:%s" % [_hub_near.get("kind", ""), _hub_near.get("id", "")] if not _hub_near.is_empty() else ""
	if key == _told_hub:
		return
	_told_hub = key
	match _hub_near.get("kind", ""):
		HATCH:
			_hud.push_log("WAY DOWN: press " + Controls.prompt(&"interact") + " to go down.")
		FIND:
			_hud.push_log("FIND: press " + Controls.prompt(&"interact") + " to take it.")
		SIGN:
			_hud.push_log("NOTICE SIGN: press " + Controls.prompt(&"interact") + " to read it.")
		CRAWL:
			var shut_crawl: String = _crawl_problem()
			_hud.push_log("VENT CRAWL: press %s to climb in on foot (it takes your suit's air)." % Controls.prompt(&"interact") if shut_crawl == "" else "VENT CRAWL: " + shut_crawl)
		CAMP:
			_tell_camp()


func _unhandled_input(event: InputEvent) -> void:
	if _below and event.is_action_pressed(&"leave_marker") and _rover.away_text() == "":
		get_viewport().set_input_as_handled()
		_place_marker()
		return
	super._unhandled_input(event)


## Leaves a marker where the player is (the host decides; one per player per depth per day).
func _place_marker() -> void:
	var problem: String = await FarmCommands.request(&"place_marker")
	if not is_inside_tree():
		return
	_hud.push_log("MARKER: " + (OlympusDepth.marker_reply(_built_depth) if problem == "" else problem))


func _hub_verb(target: Dictionary) -> String:
	if target.get("kind") == "seedling":
		return GeraldQuest.line("inspect")
	if target.get("kind") == SorryBoltQuest.ID:
		return SorryBoltQuest.line("push" if QuestEngine.is_done(GameState, SorryBoltQuest.ID) else "use")
	if target.get("kind") == "chalk":
		return PimMapQuest.line("board") if target.id == PimChalk.BOARD else PimMapQuest.line("use").format({"mark": PimMapQuest.tune().marks[target.id]})
	if target.get("kind", "") == CRAWL:
		return "Climb into the vent crawl" if _crawl_problem() == "" else ""
	return super._hub_verb(target)


func _gate_name() -> String:
	return "CLIMB TRACK"


## Climbs down on foot; the rover stays parked where it is and the area's exit brings the scene back to it.
func _go_crawl() -> void:
	if _crawl_problem() != "":
		_hud.push_log("VENT CRAWL: " + _crawl_problem())
		return
	_prepare_crawl()
	SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)


func _prepare_crawl() -> void:
	_begin_crawl(OlympusCrawl.ID)


func _use_hub(target: Dictionary) -> void:
	match target["kind"]:
		"seedling":
			SideCardUI.open_for(self, GeraldQuest.ID, GeraldQuest.card)
		SorryBoltQuest.ID:
			if QuestEngine.is_done(GameState, SorryBoltQuest.ID):
				_swing.push()
			else:
				SideCardUI.open_for(self, SorryBoltQuest.ID, SorryBoltQuest.card)
		"chalk":
			PimMapUI.show_page(self, target.id)
		CRAWL:
			_go_crawl()
		SIGN:
			for line: String in NoticeBoard.lines(QuestEngine.quests(), GameState.quest_state,
					GameState.player_quest_state.get(GameState.local_player_id, {}), "zone", OlympusDepth.ZONE):
				_hud.push_log(line)
		_:
			super._use_hub(target)


func _taken_today() -> Array:
	return ZoneDepth.taken_today(GameState.finds_taken, OlympusDepth.ZONE, GameClock.get_day_index())


func _use_find(find_id: String) -> void:
	var problem: String = await FarmCommands.request(&"take_find", [find_id, int(ZoneDepth.local_layout.get("day", 0))])
	if not is_inside_tree():
		return
	if problem != "":
		_hud.push_log("FIND: " + problem)
		return
	var find: Dictionary = ZoneDepth.find_in(ZoneDepth.local_layout, find_id)
	_hud.push_log("FIND: " + OlympusDepth.reward_text(str(find.get("kind", "")), int(find.get("vein", -1))))


func _on_rover_entered_exit() -> void:
	var marker: String = " Press " + Controls.prompt(&"leave_marker") + " to leave a marker." if _below else ""
	_hud.push_log(("WAY UP: press " + Controls.prompt(&"interact") + " to go up." + marker) if _below else "CLIMB TRACK: press " + Controls.prompt(&"interact") + " to drive down to the farm.")


## Takes the rover out onto the climb track and goes with it.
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
			_hud.push_log("CLIMB TRACK: " + left)
			return
		SceneSwitcher.outside = SceneSwitcher.FARM_SCENE
		SceneSwitcher.go_to(SceneSwitcher.DOME_SCENE)
		return
	var problem: String = await FarmCommands.request(&"move_rover_olympus", [false])
	if not is_inside_tree():
		return
	if problem != "":
		_moving = false
		_hud.push_log("CLIMB TRACK: " + problem)
		return
	_move_granted = true
	_on_rover_place_changed()
