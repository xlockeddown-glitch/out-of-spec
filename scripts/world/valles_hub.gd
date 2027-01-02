class_name VallesHub
extends "res://scripts/basalt_tunnels.gd"
## Valles Marineris' scene (the first far site): the tunnels' scene with the canyon's hub (an
## open floor between two tall layered walls, talus at the wall feet, the way down, a notice
## board) and its depths (rooms and finds). Built in code from primitives (VallesLook); the
## rules are VallesDepth's and the host's. Wind and thin air are told on the HUD; the air is
## GameState's (`cold_since`, read through `cold_of`). A look [PLACEHOLDER]: no art yet.

const ZoneGates := preload("res://scripts/world/zone_gates.gd")
const SIGN: String = "sign"
## The hatch down into the on-foot crawlspace (slice 322).
const CRAWL: String = "crawl_hatch"
const PROJECT: String = "project"
## The brass door to the elevator's lobby (slice 531).
const ELEVATOR: String = "elevator"
## The stem's x range (columns 10 to 12), kept clear of walls and talus.
const STEM_X: Vector2 = Vector2(-7.0, 4.0)
## Talus heaps: their x places, each wall foot's z and width, and the south row's x shift.
const TALUS_X: Array[float] = [-27.0, -17.0, -6.0, 5.0, 16.0, 27.0]
## The talus sits this far inside the north and the south wall foot (the south was 0.7 until slice 305: its padded footprint poked into the wall). decor_footprints reads these same constants through talus_spots.
const TALUS_NORTH_OFFSET: float = 1.0
const TALUS_NORTH_W: float = 5.0
const TALUS_SOUTH_OFFSET: float = 1.0
const TALUS_SOUTH_W: float = 4.0
const TALUS_SOUTH_SHIFT: float = 2.5
## The posts either side of the way down, from the hatch (x is mirrored).
const POST_OFFSET := Vector3(1.1, 0.0, -1.6)

## The air reading last told, in steps of AIR_STEP percent, and whether it was past the warning.
const AIR_STEP: int = 10
var _told_air_step: int = -1
var _told_warn: bool = false
## The wind state last told: -1 nothing yet, else gust (2) or calm (1) plus 10 when sheltered.
var _told_wind: int = -1
var picnic: PicnicSpot
var _decor: Node3D
## What the air call had last told when the elevator's door was used, so coming out does not
## call it again.
static var _told_at_door: Array = []
## Set on coming out of the door: a guest's air stamp arrives from the host a little later.
var _air_due: bool = false


func _zone_id() -> String:
	return VallesDepth.ZONE


func _build_zone() -> void:
	_below = ZoneDepth.local_depth > 0 and not ZoneDepth.local_layout.is_empty()
	_built_depth = ZoneDepth.local_depth if _below else 0
	_built_day = GameClock.get_day_index()
	GameClock.day_started.connect(_on_new_day)
	_depth_props = ZoneDepthProps.new()
	_rover.get_parent().add_child(_depth_props)
	WayUpBeacon.add_to_pad(_exit_pad, _built_depth)
	_decor = Node3D.new()
	_decor.name = "VallesDecor"
	_rover.get_parent().add_child(_decor)
	if _below:
		_depth_props.build_finds(ZoneDepth.local_layout, _taken_today())
		if VallesDepth.has_way_down(_built_depth):
			_depth_props.build_hatch(_built_depth, VallesDepth.ZONE)
		GameState.finds_changed.connect(_on_finds_changed)
	else:
		_depth_props.build_hatch(0, VallesDepth.ZONE)
		_draw_walls()
		_draw_sign()
		_build_hub_decor()
		picnic = PicnicSpot.new()
		picnic.position = Vector3(VallesDepth.picnic_at().x, 0.0, VallesDepth.picnic_at().y)
		picnic.said.connect(func(text: String) -> void: _hud.push_log("PICNIC SPOT: " + text))
		_decor.add_child(picnic)
		_rover.get_parent().add_child(CampProps.new(VallesDepth.ZONE))
		if _climbed_out and ZoneDepth.arrive_from == ElevatorRooms.LOBBY_ID and not _told_at_door.is_empty():
			_told_air_step = _told_at_door[0]
			_told_warn = _told_at_door[1]
			_air_due = true
		_told_at_door = []
	_add_scatter()


## The canyon floor's edges in metres for an outline (VallesDepth.HUB_PLANS): { "west", "east",
## "north", "south" }, the walls' feet.
static func floor_edges(spec: Dictionary) -> Dictionary:
	var half: float = TunnelRock.CELL_M * 0.5
	return {
		"west": (float(spec["left"]) - 11.5) * TunnelRock.CELL_M - half,
		"east": (float(spec["right"]) - 11.5) * TunnelRock.CELL_M + half,
		"north": (float(spec["top"]) - 10.5) * TunnelRock.CELL_M - half,
		"south": (float(spec["bottom"]) - 10.5) * TunnelRock.CELL_M + half,
	}


## The talus heaps for an outline: Array of [Vector3 place, float width, int salt offset], along both
## wall feet inside the floor's ends and none in the stem.
static func talus_spots(spec: Dictionary) -> Array:
	var edges: Dictionary = floor_edges(spec)
	var out: Array = []
	var salt: int = 0
	for x: float in TALUS_X:
		if x > edges["west"] + 3.0 and x < edges["east"] - 3.0:
			out.append([Vector3(x, 0.0, float(edges["north"]) + TALUS_NORTH_OFFSET), TALUS_NORTH_W, salt])
		var south_x: float = x + TALUS_SOUTH_SHIFT
		if south_x > edges["west"] + 3.0 and south_x < edges["east"] - 3.0 and (south_x < STEM_X.x - 2.0 or south_x > STEM_X.y + 2.0):
			out.append([Vector3(south_x, 0.0, float(edges["south"]) - TALUS_SOUTH_OFFSET), TALUS_SOUTH_W, salt + 50])
		salt += 3
	return out


## The canyon's walls: voxel strata along the north and the south edge of the floor [PLACEHOLDER].
## Each wall is built from the world seed alone (the same for host and guest); its fallen blocks
## keep off every keep-clear cell and the stem.
func _draw_walls() -> void:
	var allow: Callable = wall_foot_allows(GameState.world_seed)
	var edges: Dictionary = floor_edges(VallesDepth.plan())
	var west: float = edges["west"]
	var east: float = edges["east"]
	var north_z: float = float(edges["north"]) - 0.6
	var south_z: float = float(edges["south"]) + 0.6
	VallesLook.add_band_wall(_depth_props, Vector3((west + east) * 0.5, 0.0, north_z), Vector2(east - west, 1.2), VallesLook.WALL_HEIGHT_M, GameState.world_seed, 1, 1.0, allow)
	# The south wall stops short of the stem (x -7 to 4) that the rover drives through.
	VallesLook.add_band_wall(_depth_props, Vector3((west + STEM_X.x) * 0.5, 0.0, south_z), Vector2(STEM_X.x - west, 1.2), VallesLook.WALL_HEIGHT_M, GameState.world_seed, 2, -1.0, allow)
	VallesLook.add_band_wall(_depth_props, Vector3((STEM_X.y + east) * 0.5, 0.0, south_z), Vector2(east - STEM_X.y, 1.2), VallesLook.WALL_HEIGHT_M, GameState.world_seed, 3, -1.0, allow)


## Whether a fallen wall block may lie at a world x, z: not on a keep-clear cell (start, hatch, pad,
## sign, finds, doors), not in the stem, and and only over rock or free floor [PLACEHOLDER].
static func wall_foot_allows(world_seed: int) -> Callable:
	var grid: PackedStringArray = VallesDepth.hub_grid_for(world_seed)
	var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(VallesDepth.ZONE, 0, {}, world_seed, 0)
	return func(xz: Vector2) -> bool:
		if xz.x > STEM_X.x - 1.0 and xz.x < STEM_X.y + 1.0:
			return false
		var cell: Vector2i = AquiferDepth.cell_in(grid, Vector3(xz.x, 0.0, xz.y))
		if cell.y < 0 or cell.y >= grid.size() or cell.x < 0 or cell.x >= grid[cell.y].length():
			return false  # off the map
		if grid[cell.y][cell.x] == "#":
			return true  # over rock: already blocked, whatever the margin says
		return not keep.has(cell)


## Talus heaps along each wall foot, a core rack and a banded post pair at the way down
## (visual only, zero collision, the open middle stays clear) [PLACEHOLDER].
func _build_hub_decor() -> void:
	_decor.add_child(ZoneGates.new(VallesDepth.ZONE, GameState.world_seed))
	var edges: Dictionary = floor_edges(VallesDepth.plan())
	var middle_z: float = (float(edges["north"]) + float(edges["south"])) * 0.5
	for spot: Array in talus_spots(VallesDepth.plan()):
		VallesLook.add_talus(_decor, spot[0], spot[1], spot[2], 1.0 if (spot[0] as Vector3).z > middle_z else -1.0)
	var sign_pos: Vector3 = VallesDepth.sign_position()
	for i: int in 3:
		VallesLook.add_core(_decor, Vector3(sign_pos.x + 2.6 + float(i) * 0.5, 0.0, sign_pos.z - 0.6))
	var hatch: Vector3 = VallesDepth.hatch_position()
	for side: float in [-POST_OFFSET.x, POST_OFFSET.x]:
		VallesLook.add_banded_post(_decor, Vector3(hatch.x + side, 0.0, hatch.z + POST_OFFSET.z), 1.6)
	_build_crawl_hatch()
	_build_elevator_door()
	FarHallArt.add_canyon_foot(_decor)


func _build_elevator_door() -> void:
	_decor.add_child(ElevatorDoor.model())
	_decor.add_child(TunnelLook.label("ELEVATOR", ElevatorDoor.hub_position() + Vector3(0.0, ElevatorDoor.TALL_M + 0.5, -1.0), ElevatorDoor.BRASS))


## A runged cover with a label over the crawlspace hatch in the canyon wall (slice 322) [PLACEHOLDER].
func _build_crawl_hatch() -> void:
	var at: Vector3 = VallesCrawl.hub_position()
	FarHallArt.add_hatch(_decor, at, false)
	_decor.add_child(TunnelLook.label("CRAWLSPACE", at + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.75, 0.5)))


## The notice board with a salt-white cap and the canyon's notices [PLACEHOLDER].
func _draw_sign() -> void:
	var board: Node3D = LavaHubProps.board_node("NOTICE BOARD")
	board.name = "NoticeSign"
	board.position = VallesDepth.sign_position()
	_depth_props.add_child(board)
	VallesLook.add_sign_trim(board)


func _process(_delta: float) -> void:
	var at: Vector3 = _process_zone(_valles_near)
	_tell_air()
	if at.is_finite():
		_tell_wind(at)


## The way down or the sign at the hub; below, the way further down or the nearest find: or {}.
func _valles_near() -> Dictionary:
	var at: Vector3 = _actor_at()
	if _below:
		if VallesDepth.has_way_down(_built_depth) and ZoneDepth.near_descent(at, _built_depth):
			return { "kind": HATCH, "id": "" }
		return _nearest_find()
	# The sign and the elevator's door can both be in reach, so the nearest wins over the
	# ground (slice 531). On a tie, the one listed first.
	var reach: Array[Array] = []
	if VallesDepth.near_hatch(at):
		reach.append([{ "kind": HATCH, "id": "" }, VallesDepth.hatch_position()])
	if VallesDepth.near_sign(at):
		reach.append([{ "kind": SIGN, "id": "" }, VallesDepth.sign_position()])
	if VallesCrawl.near_hub_hatch(at):
		reach.append([{ "kind": CRAWL, "id": "" }, VallesCrawl.hub_position()])
	if ElevatorDoor.near_hub(at):
		reach.append([{ "kind": ELEVATOR, "id": "" }, ElevatorDoor.hub_position()])
	var me: String = GameState.local_player_id
	var work: String = StationProjects.site_state(GameState, me, StationProjects.PICNIC_SPOT)
	if work != "":
		var peg: int = StationProjects.peg_by(GameState, me, StationProjects.PICNIC_SPOT) if work == "peg" else -1
		var place: Vector2 = VallesDepth.picnic_at() + (StationProjects.peg_spots()[peg] if peg >= 0 else Vector2.ZERO)
		reach.append([{ "kind": PROJECT, "id": work }, Vector3(place.x, 0.0, place.y)])
	var camp: Dictionary = _camp_near()
	if not camp.is_empty():
		reach.append([camp, Camp.position(VallesDepth.ZONE)])
	var best: Dictionary = {}
	var best_m: float = INF
	for entry: Array in reach:
		var spot: Vector3 = entry[1]
		var away: float = Vector2(at.x - spot.x, at.z - spot.z).length()
		if away < best_m:
			best = entry[0]
			best_m = away
	return best


## The suit's air, told in the log when the player comes in, every AIR_STEP percent, and when
## the pack crosses (or comes back under) the warning.
func _tell_air() -> void:
	var used: float = GameState.cold_of(GameState.local_player_id)
	if _air_due:
		if used <= 0.0:
			return
		_air_due = false
	var step: int = int(used) / AIR_STEP
	var warn: bool = used >= VallesDepth.AIR_WARN
	if step == _told_air_step and warn == _told_warn:
		return
	var first: bool = _told_air_step < 0
	_told_air_step = step
	_told_warn = warn
	if first and used <= 0.0:
		return
	_hud.push_log(VallesDepth.air_text(used))
	if used > 0.0:
		_tell_tip(&"thin_air")


## The wind state, told when it changes (a gust starts or ends, or the player enters or leaves shelter).
func _tell_wind(at: Vector3) -> void:
	var grid: PackedStringArray = TunnelRock.grid()
	var cell := Vector2i(roundi(at.x / TunnelRock.CELL_M + (ZoneDepth.WIDTH - 1) * 0.5),
			roundi(at.z / TunnelRock.CELL_M + (ZoneDepth.HEIGHT - 1) * 0.5))
	var gust: bool = VallesDepth.gusting(GameState.world_seed, _built_depth, GameClock.elapsed_days)
	var shelter: bool = VallesDepth.sheltered(grid, cell)
	var state: int = (2 if gust else 1) + (10 if shelter else 0)
	if state == _told_wind:
		return
	var first: bool = _told_wind < 0
	_told_wind = state
	if first and not gust:
		return
	_hud.push_log(VallesDepth.wind_text(gust, shelter))


func _tell_hub() -> void:
	var key: String = "%s:%s" % [_hub_near.get("kind", ""), _hub_near.get("id", "")] if not _hub_near.is_empty() else ""
	if _hub_near.get("kind", "") == HATCH:
		key += ":shut" if GameState.valles_depth_problem(_built_depth + 1) != "" else ":open"  # re-told when the lab opens the way
	if key == _told_hub:
		return
	_told_hub = key
	match _hub_near.get("kind", ""):
		HATCH:
			var shut: String = GameState.valles_depth_problem(_built_depth + 1)
			_hud.push_log("WAY DOWN: press " + Controls.prompt(&"interact") + " to go down." if shut == "" else "WAY DOWN: " + shut)
		FIND:
			_hud.push_log("FIND: press " + Controls.prompt(&"interact") + " to take it.")
		CRAWL:
			var shut_crawl: String = _crawl_problem()
			_hud.push_log("CRAWLSPACE: press %s to climb in on foot (ledges, a ladder and a winch)." % Controls.prompt(&"interact") if shut_crawl == "" else "CRAWLSPACE: " + shut_crawl)
		ELEVATOR:
			var shut_door: String = _crawl_problem()
			_hud.push_log("ELEVATOR: press %s to go into the lobby." % Controls.prompt(&"interact") if shut_door == "" else "ELEVATOR: " + shut_door)
		SIGN:
			_hud.push_log("NOTICE SIGN: press " + Controls.prompt(&"interact") + " to read it.")
		CAMP:
			_tell_camp()
		PROJECT:
			var verb: String = StationProjects.site_verb(GameState, StationProjects.PICNIC_SPOT, _hub_near["id"])
			if verb != "":
				_hud.push_log("PICNIC SPOT: press %s to %s." % [Controls.prompt(&"interact"), verb])


func _hub_verb(target: Dictionary) -> String:
	if target.get("kind", "") == CRAWL:
		return "Climb into the crawlspace" if _crawl_problem() == "" else ""
	if target.get("kind", "") == PROJECT:
		return StationProjects.prompt(StationProjects.site_verb(GameState, StationProjects.PICNIC_SPOT, target["id"]))
	if target.get("kind", "") == ELEVATOR:
		return "Go into the elevator lobby" if _crawl_problem() == "" else ""
	if target.get("kind", "") == HATCH and GameState.valles_depth_problem(_built_depth + 1) != "":
		return ""
	return super._hub_verb(target)


func _use_hub(target: Dictionary) -> void:
	match target["kind"]:
		CRAWL:
			_go_crawl()
		ELEVATOR:
			_go_elevator()
		PROJECT:
			_use_picnic()
		SIGN:
			for line: String in NoticeBoard.lines(QuestEngine.quests(), GameState.quest_state,
					GameState.player_quest_state.get(GameState.local_player_id, {}), "zone", VallesDepth.ZONE):
				_hud.push_log(line)
		_:
			super._use_hub(target)


func _use_picnic() -> void:
	var told: String = await StationProjects.press_site(GameState, StationProjects.PICNIC_SPOT)
	if is_inside_tree() and told != "":
		_hud.push_log("PICNIC SPOT: " + told)


func _gate_name() -> String:
	return "CANYON ROAD"


## Climbs down on foot; the rover stays parked and the area's exit puts this scene back.
func _go_crawl() -> void:
	if _crawl_problem() != "":
		_hud.push_log("CRAWLSPACE: " + _crawl_problem())
		return
	_begin_crawl(VallesCrawl.ID)
	SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)


## Walks into the lobby on foot, the same way as the crawlspace.
func _go_elevator() -> void:
	if _crawl_problem() != "":
		_hud.push_log("ELEVATOR: " + _crawl_problem())
		return
	_prepare_elevator()
	SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)


## What coming back out needs: the rover left as it is, and the air call as it last was.
func _prepare_elevator() -> void:
	_told_at_door = [_told_air_step, _told_warn]
	_begin_crawl(ElevatorRooms.LOBBY_ID)


func _taken_today() -> Array:
	return ZoneDepth.taken_today(GameState.finds_taken, VallesDepth.ZONE, GameClock.get_day_index())


func _use_find(find_id: String) -> void:
	var problem: String = await FarmCommands.request(&"take_find", [find_id, int(ZoneDepth.local_layout.get("day", 0))])
	if not is_inside_tree():
		return
	if problem != "":
		_hud.push_log("FIND: " + problem)
		return
	var find: Dictionary = ZoneDepth.find_in(ZoneDepth.local_layout, find_id)
	_hud.push_log("FIND: " + VallesDepth.reward_text(str(find.get("kind", "")), int(find.get("band", -1)), _built_depth))


func _on_rover_entered_exit() -> void:
	_hud.push_log("WAY UP: press " + Controls.prompt(&"interact") + " to go up." if _below else "CANYON ROAD: press " + Controls.prompt(&"interact") + " to drive out.")


## Takes the rover out onto the canyon road and goes with it.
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
			_hud.push_log("CANYON ROAD: " + left)
			return
		SceneSwitcher.outside = SceneSwitcher.FARM_SCENE
		SceneSwitcher.go_to(SceneSwitcher.DOME_SCENE)
		return
	var problem: String = await FarmCommands.request(&"move_rover_valles", [false])
	if not is_inside_tree():
		return
	if problem != "":
		_moving = false
		_hud.push_log("CANYON ROAD: " + problem)
		return
	_move_granted = true
	_on_rover_place_changed()
