extends Node
## Composition root for the basalt tunnels. Wires rover / GameState <-> HUD,
## like the farm's. Holds no gameplay rules of its own.

## Phone-log lines replayed into the HUD when the tunnels load.
const LOG_REPLAY_LINES: int = 6
const BACK_ABOARD: String = "The rover moved. You are back aboard."
const DAY_ABOARD: String = "A new day. You are back aboard."
const PUT_ABOARD: String = "You are back aboard."
const MOVED_FIRST: String = "ROVER: The rover moved before you could get out."
## On a guest, the host's word can come before its clock: PUT_ABOARD waits this long for
## the new day that explains it [PLACEHOLDER].
const DAY_WAIT_MS: int = 1000
## With the rover in the other scene, these only say where it is.
const ROVER_KEYS: Array[StringName] = [
	&"rover_forward", &"rover_reverse", &"rover_till", &"rover_zero_steering", &"rover_dig", &"rover_fill", &"rover_lights"]

var _gossamer_up: bool = false
var _last_band: int = DriftingSensor.Band.IN_BAND
## This player asked to move the rover; the host said yes.
var _moving: bool = false
var _move_granted: bool = false
@onready var _cup := CatchCupUI.new()
## The cup can reach the Cobalt Sentinel, or below, the vent spider.
var _in_reach: bool = false
var _told_reach: bool = false
## What _hub_near calls a way down, a lift station and a find below.
const HATCH: String = "hatch"
const LIFT: String = "lift"
var _seams: Array[Dictionary] = []
const FIND: String = "find"
const SAMPLE: String = "vent_sample"
const BASALT: String = "basalt"
## The camp at the hub, once a quest has opened it (Camp).
const CAMP: String = "camp"
const WRAP: String = "wrap_pack"
## [PLACEHOLDER] What the interact key does here, for the "[E] verb" prompt (VerbPrompt).
const VERB_FARM: String = "Go to the farm"
const VERB_TOW: String = "Call tow"
const VERB_UP: String = "Go up"
const VERB_DOWN: String = "Go down"
const VERB_HOME: String = "Go home"
const VERB_LEAVE: String = "Drive out"
const VERB_CATCH: String = "Open catch cup"
const VERB_RACK: String = "Take a beacon"
const VERB_BOARD: String = "Read the board"
const VERB_SPOT: String = "Set the beacon"
const VERB_LIFT: String = "Ride the lift"
const VERB_LIFT_REPAIR: String = "Repair the lift"
const VERB_FIND: String = "Take the find"
const VERB_SAMPLE: String = "Take a vent sample"  # [PLACEHOLDER]
const VERB_SIGN: String = "Read the sign"
const VERB_SLEEP: String = "Sleep"
const VERB_GET_UP: String = "Get up"
const VERB_SUPPLIES: String = "Buy supplies"
const VERB_WRAP: String = "Wrap the pack in resin"
## Metres above the rover the prompt hangs.
const VERB_HEIGHT_M: float = 2.2

## The rack, the board or a beacon spot the rover is by (LavaHub.nearest), or {}.
var _hub_near: Dictionary = {}
var _tunnel_bench: TunnelBench
var _told_hub: String = ""
## The phone's Loom panel: its button and its key (open_loom) both open it.
var _loom_ui: LoomUI
## This player took a beacon from the rack and has not set it down [PLACEHOLDER:
## it is not kept if they leave the tunnels].
var _holding_beacon: bool = false
var _props: LavaHubProps
## This player is below, in one of the depths (ZoneDepth), not in the hub.
var _below: bool = false
## The depth and the day this scene was built for. The rover's depth, or the day,
## changing means the scene is built again.
var _built_depth: int = 0
var _built_day: int = 0
var _built_basalt_cleared: bool = false
var _depth_props: ZoneDepthProps
## Today's vents below (ZoneHazards), the one the rover is in (told once while it is
## hot), and the one it was last told was near.
var _vents: Array = []
var _in_vent: String = ""
var _near_vent: String = ""

@onready var _rover: RoverController = %Rover
@onready var _hud: FieldPhoneHUD = %FieldPhoneHUD
@onready var _exit_pad: ParkingPad = %ExitPad
@onready var _world_view: PhoneWorldView = $WorldView
@onready var _world_camera: Camera3D = $WorldView/WorldViewport/World/IsoCamera as Camera3D
## The "[E] verb" label over what the interact key would use.
var _verb_prompt: VerbPrompt
## Two prompts this close in the world are drawn on top of each other unless one is moved.
const SHARED_SPOT_M: float = 3.0
var _fuel_prompt: VerbPrompt
var _dip_prompt: VerbPrompt
var _calibrate_prompt: VerbPrompt
## The rover this player just dipped. Its calibrate verb shows until they walk off.
var _fuel := RoverFuel.new()
var _walkers: TunnelWalkers
var _stack: WobbleStackView
var _told_gate: bool = false
## Today's mood over this floor, in the zones that have them.
var _mood: ZoneMood
var _was_on_foot: bool = false
var _showing_lamp: bool = false
## The day this player got out.
var _foot_day: int = 0
## Why this player is aboard again, not yet said, and since when. A scene about to be
## rebuilt leaves it to the next one's phone (CoopWalkers.carried_notice).
var _notice: String = ""
var _notice_at: int = 0
## This scene is being swapped for its own rebuild.
var _rebuilding: bool = false
## This scene waits for the host's answer to getting out or in.
var _asked: bool = false
## The player came up a crawlspace's hatch and has not seen a rover here since.
var _climbed_out: bool = false
var _riding_home: bool = false


func _ready() -> void:
	GameState.farm_loaded.connect(_fuel.reset)
	_rover.uplink_changed.connect(_on_uplink_changed)
	_rover.drift_changed.connect(_on_drift_changed)
	_rover.steering_zeroed.connect(_on_steering_zeroed)
	_rover.till_rejected.connect(_on_till_rejected)
	_rover.dig_rejected.connect(_on_dig_rejected)
	_rover.fill_rejected.connect(_on_fill_rejected)
	_exit_pad.rover_entered.connect(_on_rover_entered_exit)
	if ZoneDepth.arrive_pending:
		_climbed_out = ZoneDepth.arrive_from != ""
		# The controller has the latest shared pose, which can reach a guest
		# before the farm snapshot. A drive still counts after the driver leaves.
		var parked: Transform3D = GameState.parked_rover_transform(GameState.TUNNEL_ROVER)
		var shared: bool = _climbed_out and (CoopRovers.together() or WalkAreaScene.parked_on_entry != parked)
		if not TunnelRock.holds_in(TunnelRock.grid(), ZoneDepth.arrive_at.origin):
			_rover.global_transform = _rover_pose_for_rebuild()
		elif not shared:
			_rover.global_transform = ZoneDepth.arrive_at
		ZoneDepth.arrive_pending = false
	_build_zone()
	_add_tunnel_bench()
	if not _below and _zone_id() in WobbleStack.ZONES:
		_stack = WobbleStackView.new()
		_stack.slot = WobbleStack.ZONES.find(_zone_id())
		_rover.get_parent().add_child(_stack)
	if _climbed_out:
		ZoneDepth.arrive_from = ""
		var told: String = SideRooms.take_told()
		if told != "":
			_hud.push_log(told)
	if _can_walk_here():
		if GameState.trip_on_foot and GameState.rover_zone == _zone_id() and not _on_foot():
			CoopWalkers.arrive_below(GameState.local_player_id)
		CoopWalkers.back_from_hatch(GameState.local_player_id)
		# After the scene a load left has gone, which takes its walker with it.
		SaveGame.apply_pending_foot(scene_file_path)
		_walkers = TunnelWalkers.new()
		_walkers.name = "TunnelWalkers"
		_walkers.rover = _rover
		_walkers.camera = _world_camera as IsoCamera
		_walkers.zone = _zone_id()
		_walkers.depth = _built_depth
		_walkers.grid = TunnelRock.grid()
		_rover.get_parent().add_child(_walkers)
	_rover.get_parent().add_child(PingMarkers.make(_zone_id(), _built_depth, _world_camera, _signaller))
	_rover.get_parent().add_child(FarmSounds.build(_rover, true))
	PlaceSounds.add_zone_air(_rover.get_parent(), _zone_id(), _built_depth)
	_show_lights()
	GameState.rover_lights_changed.connect(_show_lights)
	var pause := PauseUI.new()
	_hud.get_parent().add_child(pause)
	_hud.get_parent().move_child(pause, 0)
	_hud.zero_steering_pressed.connect(_on_zero_pressed)
	_hud.slot_spool_pressed.connect(_on_slot_spool_pressed)
	_hud.enter_dome_pressed.connect(_go_to_dome)
	_hud.accept_job_pressed.connect(_try_accept_job)
	# Bound methods so the autoloads drop them when this scene is freed.
	GameState.silk_changed.connect(_on_silk_changed)
	GameState.relay_changed.connect(_on_relay_changed)
	GameState.quests_changed.connect(_on_quests_changed)
	# Replay first, then listen (see main_farm.gd).
	_hud.replay_log(GameState.phone_replay_lines(LOG_REPLAY_LINES), GameState.phone_replay_times, GameState.phone_replay_unread)
	GameState.phone_message.connect(_log_phone_line)
	GameState.phone_line_waits.connect(_log_phone_line.bind(true))
	GameState.skill_leveled.connect(_on_skill_leveled)
	SaveGame.save_failed.connect(_hud.push_log)
	GameState.rover_place_changed.connect(_on_rover_place_changed)
	GameState.credits_changed.connect(_hud.set_credits)
	GameState.ore_changed.connect(_hud.set_ore)
	GameState.credibility_changed.connect(_on_credibility_changed)
	GameState.lab_xp_changed.connect(_on_lab_xp_changed)
	GameState.jobs_changed.connect(_refresh_jobs_hud)
	GameState.upgrades_changed.connect(_refresh_jobs_hud)
	GameState.oirm_changed.connect(_refresh_jobs_hud)

	_hud.configure(_rover.satellite_relay.relay_name, _rover.steering.mpe, _rover.steering.acceptance_ratio)
	_last_band = _rover.get_drift_band()
	_gossamer_up = GameState.gossamer_link_up()
	_update_phone_speed()
	_rover.broadcast_state()
	_rover.fuel_refused.connect(_on_fuel_refused)
	_refresh_relay_hud()
	_hud.set_credits(GameState.credits)
	_hud.set_ore(GameState.crystal_ore)
	_on_credibility_changed(0)
	_hud.get_parent().add_child(SkillsUI.new())
	_hud.get_parent().add_child(TagOutUI.new())
	_hud.get_parent().add_child(ToolRollUI.new())
	_hud.get_parent().add_child(PickerUI.new())
	_hud.get_parent().add_child(ControlsGuideUI.new())
	_hud.get_parent().add_child(QuestsUI.new())
	_hud.get_parent().add_child(CoopUI.new())
	var actions := ActionsMenuUI.new(_menu_actions())
	actions.nearby = here_actions
	actions.check_here = _fuel.problem
	actions.use_here = _use_here
	_hud.get_parent().add_child(actions)
	var loom_robots := RobotsUI.new()
	loom_robots.name = "LoomRobotsUI"
	loom_robots.cards_only = true
	_hud.get_parent().add_child(loom_robots)
	var loom_bench: CalBenchUI = preload("res://ui/cal_bench_ui.tscn").instantiate() as CalBenchUI
	loom_bench.name = "LoomBenchUI"
	_hud.get_parent().add_child(loom_bench)
	var loom_ui := LoomUI.new()
	loom_ui.name = "LoomUI"
	loom_ui.robots_ui = loom_robots
	loom_ui.bench_ui = loom_bench
	_hud.get_parent().add_child(loom_ui)
	_loom_ui = loom_ui
	_hud.loom_pressed.connect(_on_loom_pressed)
	_hud.get_parent().add_child(_cup)
	_verb_prompt = VerbPrompt.new()
	_hud.get_parent().add_child(_verb_prompt)
	_fuel_prompt = VerbPrompt.new()
	_fuel_prompt.name = "FuelVerbPrompt"
	_hud.get_parent().add_child(_fuel_prompt)
	_dip_prompt = VerbPrompt.new()
	_calibrate_prompt = VerbPrompt.new()
	for prompt: VerbPrompt in [_dip_prompt, _calibrate_prompt]:
		prompt.floor_px = _fuel_prompt.floor_px
		prompt.label_camera = _world_camera
		_hud.get_parent().add_child(prompt)
	# After every _process (the zone scenes each run their own), so the prompt reads this frame's target.
	RenderingServer.frame_pre_draw.connect(_update_verb_prompt)
	RenderingServer.frame_pre_draw.connect(_update_phone_speed)
	_cup.closed.connect(_on_cup_closed)
	if GameState.trip_on_foot:
		_hud.push_log("SUIT LAMP: press " + Controls.prompt(&"rover_lights") + " to switch it on or off.")
		if not _below:
			_build_beacon_map()
	elif _rover.away_text() == "":
		_hud.push_log("LIGHTS: press " + Controls.prompt(&"rover_lights") + " to turn them low or on.")
	_say_if_away()
	CoopWalkers.forgotten.connect(_on_walkers_forgotten)
	var carried: Dictionary = CoopWalkers.carried_notice
	CoopWalkers.carried_notice = {}
	if not carried.is_empty() and carried["zone"] == _zone_id() and carried["depth"] == _built_depth:
		_hud.push_log(carried["text"])
	if _mood != null:
		_mood.people = _walkers
		_hud.push_log(ZoneMood.line_for(_zone_id(), _mood.mood))  # last, so the replayed log does not bury it


## Where a co-op signal of this player shows (PingMarkers): on foot over them, else over the trip rover.
func _signaller(player_id: String) -> Node3D:
	if _walkers != null and CoopWalkers.is_in_zone(player_id, _zone_id()):
		return _walkers.pet_target(player_id)
	return _rover


## Builds this scene's depth and props. The Lava Tubes' are here; the Flooded Aquifer's
## scene (FloodedAquifer) builds its own.
func _build_zone() -> void:
	_below = ZoneDepth.local_depth > 0 and not ZoneDepth.local_layout.is_empty()
	_built_depth = ZoneDepth.local_depth if _below else 0
	_built_day = GameClock.get_day_index()
	_built_basalt_cleared = _below and bool((ZoneDepth.local_layout.get("fall", {}) as Dictionary).get("cleared", false))  # what was built, so the poll in _resync_depth self-corrects
	GameClock.day_started.connect(_on_new_day)
	_depth_props = ZoneDepthProps.new()
	_rover.get_parent().add_child(_depth_props)
	WayUpBeacon.add_to_pad(_exit_pad, _built_depth)
	if _below:
		# The depth has its own finds, and none of the hub's rack, board or beacons.
		if GameState.trip_on_foot and _zone_id() == ZoneDepth.ZONE:
			_seams = HandMining.zone_seams(_zone_id(), GameState.world_seed, _built_depth, _built_day)
		_depth_props.build_finds({"finds": ZoneDepth.local_layout.finds + _seams}, _taken_today())
		_vents = ZoneHazards.vents_for(GameState.world_seed, ZoneDepth.ZONE, _built_depth, _built_day)
		_depth_props.build_vents(_vents)
		_depth_props.build_rockfall(ZoneDepth.local_layout)
		if _zone_id() == ZoneDepth.ZONE and _built_depth == VentSpider.DEPTH:
			_rover.get_parent().add_child(VentSpider.new())
		if _zone_id() == ZoneDepth.ZONE:
			var skylight_at: Vector3 = LavaSkylight.position(ZoneDepth.local_layout, GameState.world_seed, _zone_id(), _built_depth, _built_day)
			if skylight_at != Vector3.INF:
				LavaSkylight.build(_rover.get_parent(), skylight_at)
		if ZoneDepth.has_way_down(_built_depth):
			_depth_props.build_hatch(_built_depth)
		GameState.finds_changed.connect(_on_finds_changed)
		var wild: Node = get_node_or_null("WorldView/WorldViewport/World/WildSentinel")
		if wild != null:
			wild.queue_free()
	else:
		_depth_props.build_hatch()
		_build_walk_hatch(_rover.get_parent(), LavaCrawl.ID, LavaCrawl.hub_position())
		_props = LavaHubProps.new()
		_rover.get_parent().add_child(_props)
		if _zone_id() == ZoneDepth.ZONE:
			_rover.get_parent().add_child(CoatHooks.new())
		if Camp.has_camp(_zone_id()):
			_rover.get_parent().add_child(CampProps.new(_zone_id()))
		GameState.beacons_changed.connect(_on_beacons_changed)
	# The lift station: at the hub, and at the depth that has one. Broken until repaired.
	if ZoneDepth.is_lift_depth(_built_depth, _zone_id()) or _built_depth == 0:
		_depth_props.build_lift(_built_depth, GameState.is_lift_repaired(_zone_id(), _lift_depth()))
		GameState.lifts_changed.connect(_on_lifts_changed)
	_add_scatter()


## The small clutter with no collision (ZoneScatter, slice 93): at the hub and the depths from
## 2 down, never depth 1. Drawn once the layout is known, as a child of the world, so it is
## freed with the scene when a new depth or day builds it again. Nothing to hide or update.
func _add_scatter() -> void:
	var layout_data: Dictionary = ZoneDepth.local_layout if _below else {}
	var list: Array[Dictionary] = ZoneScatter.zone_props(_zone_id(), _built_depth, GameState.world_seed, _built_day, layout_data)
	list = scatter_by_seams(list, _seams, _world_camera.basis.z)
	if not list.is_empty():
		ZoneScatter.build_scatter(_rover.get_parent(), list)
	_add_trail()


## The camera backs up along local +Z. Keep both near edges and their corner open.
static func scatter_by_seams(list: Array[Dictionary], seams: Array[Dictionary], toward: Vector3) -> Array[Dictionary]:
	if seams.is_empty():
		return list
	var clear: Dictionary[Vector2i, bool] = {}
	var across := Vector2i(int(signf(toward.x)), 0)
	var along := Vector2i(0, int(signf(toward.z)))
	for seam: Dictionary in seams:
		for step: Vector2i in [Vector2i.ZERO, across, along, across + along]:
			clear[seam.cell + step] = true
	return list.filter(func(prop: Dictionary) -> bool: return not clear.has(prop.cell))


## The faint wayfinding trail (slice 210): from the seed, the zone's grid and what is open today, no
## collision. Drawn again when a rockfall is shored or loose basalt cleared in place.
## `changed` is the state a redraw was given, which wins over today's record.
func _add_trail(changed: Dictionary = {}) -> void:
	var state: Dictionary = ZoneTrails.state_today(_zone_id(), _built_depth, _built_day)
	state.merge(changed, true)
	ZoneTrails.add(_rover.get_parent(), _zone_id(), _built_depth, GameState.world_seed, _built_day, state)


## The zone this scene shows (ZoneDepth.ZONE): the Flooded Aquifer's scene says its own.
func _zone_id() -> String:
	return ZoneDepth.ZONE


func _can_walk_here() -> bool:
	return _zone_id() in CoopWalkers.WALK_ZONES


func _on_foot() -> bool:
	return _can_walk_here() and CoopWalkers.is_in_zone(GameState.local_player_id, _zone_id())


func _actor_at() -> Vector3:
	var live: Vector3 = _rover.global_position if _rover.is_inside_tree() else _rover.position
	if not _can_walk_here() or GameState.rover_zone != _zone_id():
		return live
	var at: Variant = GameState.tunnel_actor(GameState.local_player_id, live)
	return at if at != null else Vector3.INF


## Each frame: says why a walker was put back aboard, and remembers who is out.
func _track_walker() -> void:
	_check_walker_return()
	var walking: bool = _on_foot()
	if walking != _showing_lamp:
		_show_lights()
	if not CoopWalkers.asking:
		if walking and not _was_on_foot:
			_foot_day = GameClock.get_day_index()
		_was_on_foot = walking


## Trip zones share a clock, a walker and a gate that only the tractor can use.
func _process_zone(nearby: Callable) -> Vector3:
	_track_walker()
	_resync_depth()
	_hud.set_clock(GameClock.format_now())
	_hud.set_storm_badge(StormForecast.badge_now())
	_in_reach = false  # no Sentinel here
	var at: Vector3 = _actor_at()
	_tell_phone(at)
	_hub_near = nearby.call() if _rover.away_text() == "" and at.is_finite() else {}
	_resolve_hub()
	_tell_gate(at)
	return at


## Leave both the prompt and the key to the tow when a driver is stuck by a notice board.
func _resolve_hub() -> void:
	if _stack and _hub_near.is_empty() and not _in_reach and _on_foot() and _rover.away_text() == "" and _stack.near(_actor_at()):
		_hub_near = {"kind": "wobble", "id": ""}
	if _hub_near.get("kind") in ["sign", LavaHub.BOARD, "chalk", "seedling", ElevenHooksQuest.ID] and not _on_foot() and _rover.is_flat():
		_hub_near = {}
	if _tunnel_bench and _hub_near.is_empty() and (_on_foot() or not _rover.is_flat()):
		_hub_near = _tunnel_bench.nearby()
	_tell_hub()


## The phone's standing line, from where the player is.
func _tell_phone(_at: Vector3) -> void:
	_hud.set_molt(GameState.molt_text() if GameState.has_skill_unlock("molt_on_phone") else "")


func _gate_name() -> String:
	return ""


## A walker at the gate cannot drive out: once on arriving, the phone says to get back in.
func _tell_gate(at: Vector3) -> void:
	var here: bool = at.is_finite() and _walker_at_gate()
	if here and not _told_gate:
		_hud.push_log("%s: get back in the rover (%s) to drive out." % [_gate_name(), Controls.prompt(&"get_out_in")])
	_told_gate = here


## A walker stands at the gate. A trip rover is lent (rover_lent) for the whole trip, so unlike
## the Lava Tubes' exit check this does not ask whether it is.
func _walker_at_gate() -> bool:
	return _gate_name() != "" and _on_foot() and not _below and GameState.within_reach(_actor_at(), GameState.TUNNEL_EXIT)


func _at_exit() -> bool:
	if _walker_at_gate():
		return true
	if not _on_foot():
		return _exit_pad.rover_inside
	return (_below or not GameState.rover_lent) and GameState.within_reach(_actor_at(), ZoneDepth.ascent_position() if _below else GameState.TUNNEL_EXIT)


func _check_walker_return() -> void:
	if GameState.trip_on_foot or _moving and not GameState.rover_lent:
		return
	var moved: bool = GameState.rover_zone != _zone_id() or GameState.rover_depth != _built_depth
	if _was_on_foot and moved:
		CoopWalkers.went_in()
		_was_on_foot = false
		_set_notice(BACK_ABOARD)
	elif _was_on_foot and not _on_foot() and not CoopWalkers.asking:
		# Not by their own key, which clears _was_on_foot itself.
		_was_on_foot = false
		_set_notice(PUT_ABOARD)
	_say_notice()


func _set_notice(text: String) -> void:
	_notice = text
	_notice_at = Time.get_ticks_msec()


## Says the notice here, unless this scene is about to be rebuilt: the new phone says it then.
func _say_notice() -> void:
	if _notice == "":
		return
	var today: int = GameClock.get_day_index()
	if _notice == PUT_ABOARD and today != _foot_day:
		_notice = DAY_ABOARD
	if GameState.rover_zone == _zone_id() and _rover.away_text() == "" and ZoneDepth.needs_rebuild(_built_depth, _built_day, GameState.rover_depth, today):
		return
	if _notice == PUT_ABOARD and FarmCommands.guest and Time.get_ticks_msec() - _notice_at < DAY_WAIT_MS:
		return
	_hud.push_log(_notice)
	_notice = ""


## A load or another session: nothing of the walk before it is left to say.
func _on_walkers_forgotten() -> void:
	_was_on_foot = false
	_notice = ""


func _process(_delta: float) -> void:
	var origin: Vector3 = _actor_at()
	_track_walker()
	_resync_depth()
	_hud.set_clock(GameClock.format_now())
	_hud.set_molt(GameState.molt_text() if GameState.has_skill_unlock("molt_on_phone") else "")
	_hud.set_storm_badge(StormForecast.badge_now())
	var reach: bool = _can_catch_vent_spider() if _below else _can_catch()
	var rover_free: bool = _rover.away_text() == "" and origin.is_finite()
	# A held beacon and an empty spot in reach: the spot wins over the Sentinel's
	# catch, so the prompt and E agree on one target.
	var spot_wins: bool = reach and rover_free and _holding_beacon \
			and not LavaHub.nearest(origin, GameState.beacons_placed, true).is_empty()
	var catching: bool = reach and not spot_wins
	if catching and not _told_reach:
		_told_reach = true
		_hud.push_log(VentSpider.WORDS["reach"] % [Shuttle.span_text(GameState.vent_spider_minutes() / 60.0), Controls.prompt(&"interact")] if _below
			else "SENTINEL: in reach. Press " + Controls.prompt(&"interact") + " for the catch cup.")
	if not catching and _cup.visible:
		_cup.hide()
		if _below and not GameState.vent_spider_vent().is_empty() and GameState.vent_spider_minutes() == 0:
			_hud.push_log(VentSpider.WORDS["gone"])
	_in_reach = catching
	if not catching:
		_told_reach = false
	# One target for the prompt and for E: the Sentinel's catch comes first, unless
	# a held beacon has an empty spot in reach.
	var blocked: Dictionary = {}
	if _below:
		_hub_near = _nearest_find() if rover_free and not catching else {}
		if _hub_near.get("kind") == "seam" and _seam_problem(_hub_near.id) != "":
			blocked = _hub_near
			_hub_near = {}
		if _hub_near.is_empty() and rover_free and not catching:
			_hub_near = _sample_near(TunnelRock.CELL_M * 0.5)  # over the vent, it is nearer than a way down beside it
	else:
		_hub_near = LavaHub.nearest(origin, GameState.beacons_placed, spot_wins) if rover_free and not catching else {}
	if _hub_near.is_empty() and rover_free and not catching:
		_hub_near = _station_near()
	if _hub_near.is_empty() and rover_free and not catching and _below:
		_hub_near = _basalt_near()
	if _hub_near.is_empty() and rover_free and not catching and _below:
		_hub_near = _sample_near(ZoneDepth.REACH_M)  # last, so a vent never hides the way down beside it
	if _hub_near.is_empty() and rover_free and not catching and not _below:
		_hub_near = _camp_near()
		if _hub_near.is_empty() and LavaCrawl.near_hub_hatch(origin):
			_hub_near = { "kind": "walk_hatch", "id": LavaCrawl.ID }  # last, so it never hides another hub spot
		if _hub_near.is_empty() and _zone_id() == ZoneDepth.ZONE and ElevenHooksQuest.near_stop(origin):
			_hub_near = { "kind": ElevenHooksQuest.ID, "id": "" }
	if _hub_near.is_empty() and rover_free and not catching and _can_wrap():
		_hub_near = { "kind": WRAP, "id": "" }  # after all of them: it waits for a place with nothing else to use
	if _hub_near.is_empty():
		_hub_near = blocked
	_resolve_hub()
	if _below:
		_watch_vents(rover_free)


## Lights the vents by the clock, tells of one the rover comes near, and, the first time
## the rover is in a hot one, tells the host (its heat command; the host decides).
func _watch_vents(rover_free: bool) -> void:
	var origin: Vector3 = _actor_at()
	var now: float = GameClock.elapsed_days
	_depth_props.show_heat(now)
	var cell: Vector2i = ZoneHazards.cell_of(origin) if rover_free else Vector2i(-1, -1)
	var here: Dictionary = ZoneHazards.vent_at(_vents, cell)
	var near_text: String = ""
	var in_text: String = ""
	for vent: Dictionary in _vents:
		var there: Vector3 = TunnelRock.at(vent["cell"])
		if rover_free and Vector2(there.x - origin.x, there.z - origin.z).length() <= ZoneDepth.REACH_M:
			near_text = str(vent["id"])
	if not here.is_empty() and ZoneHazards.is_hot(here, now):
		in_text = str(here["id"])
	if near_text != _near_vent:
		_near_vent = near_text
		if near_text != "":
			_hud.push_log(ZoneHazards.hint(ZoneHazards.vent_in(_vents, near_text), now))
	if in_text != "" and (SceneSwitcher.is_busy() or _moving or not _on_foot() and not (CoopRovers.driver(GameState.TUNNEL_ROVER) in ["", GameState.local_player_id])):
		in_text = ""  # swapping scenes, or somebody else drives: not this screen's to tell
	if in_text != _in_vent:
		_in_vent = in_text
		if in_text != "":
			_enter_vent(in_text)


func _enter_vent(vent_id: String) -> void:
	var problem: String = await FarmCommands.request(&"enter_vent", [vent_id, _built_day])
	if not is_inside_tree():
		return
	if problem == GameState.VENT_CLEAR and FarmCommands.guest:
		# The command can beat the step. Let the next walk reach the host,
		# then let _watch_vents check the cell and heat again.
		await get_tree().create_timer(0.15).timeout
		if _in_vent == vent_id:
			_in_vent = ""
		return
	if problem == FarmCommands.WAITING_TEXT:
		_in_vent = ""  # another command was in flight: ask again next frame
		return
	if problem != "":
		_hud.push_log("VENT: " + problem, true)  # on success the host's phone line says it
		return
	if _on_foot():
		var vent: Dictionary = ZoneHazards.vent_in(_vents, vent_id)
		if FarmCommands.guest and _built_depth == GameState.rover_depth:
			GameState.step_back(GameState.local_player_id, vent, _vents)
		var at: Vector3 = TunnelRock.at(vent.cell)
		for side: int in range(-1, 2):
			var puff: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(0.23), at + Vector3.UP * 0.3, TunnelLook.flat_mat(Color("ffd4a3")))
			_rover.get_parent().add_child(puff)
			var tween: Tween = puff.create_tween()
			tween.tween_property(puff, "position", at + Vector3(side * 0.7, 1.6, 0), 0.45)
			tween.parallel().tween_property(puff, "scale", Vector3.ZERO, 0.45)
			tween.tween_callback(puff.queue_free)
	elif not GameState.pack_wrapped:
		_tell_tip(&"heat")


## A hazard's first-contact hint for this PC's player (HazardHints), once per player per farm.
func _tell_tip(kind: StringName) -> void:
	var tip: String = HazardHints.tell(kind, GameState.local_player_id)
	if tip != "":
		_hud.push_log(tip)


func _exit_tree() -> void:
	if _notice != "" and _rebuilding:
		CoopWalkers.carried_notice = { "zone": _zone_id(), "depth": ZoneDepth.local_depth, "text": _notice }
	if _asked:
		# The answer finds no scene to wait for it. Left set, the flag would keep this screen's
		# own state against the host's for good, and the next scene's key dead.
		CoopWalkers.asking = false
	if RenderingServer.frame_pre_draw.is_connected(_update_verb_prompt):
		RenderingServer.frame_pre_draw.disconnect(_update_verb_prompt)
	if RenderingServer.frame_pre_draw.is_connected(_update_phone_speed):
		RenderingServer.frame_pre_draw.disconnect(_update_phone_speed)


## Updates the phone's speed, battery and fuel rows (or clears them when the rover is away).
func _update_phone_speed() -> void:
	if GameState.trip_on_foot or _rover.away_text() != "":
		_hud.set_rover_away()
	else:
		var driving: bool = not _on_foot()
		_hud.set_driving(driving)
		if driving: _hud.set_speed(_rover.speed_mps())
		_hud.set_battery(GameState.rover_charge(_rover.rover_id))
		_hud.set_fuel(GameState.rover_fuel_reading(_rover.rover_id), GameState.fuel_can_on_rover(_rover.rover_id) > RoverFuel.RESIDUE)


## A cover and label over a crawlspace hatch; the interact key enters.
func _build_walk_hatch(parent: Node, id: String, at: Vector3) -> void:
	var area := WalkArea.get_area(id)
	var accent: Color = area.theme.accent
	FarCampArt.hatch(parent, at)
	parent.add_child(TunnelLook.label("CRAWLSPACE", at + Vector3.UP, accent))


func _crawl_problem() -> String:
	return "Park the rover first." if not _on_foot() and not _rover.is_stopped() else ""


## The hatch remembers the walker's pose. Arrival places the tractor, if there is one.
func _begin_crawl(id: String) -> void:
	CoopWalkers.note_hatch(GameState.local_player_id, id)
	# A friend joining during the crawl gets the parked pose. Park before
	# begin records it, while this scene still has the live rover.
	_rover._park()
	_rover.keep_parked_on_exit = true
	WalkAreaScene.begin(id, Transform3D(Basis.IDENTITY, _actor_at()) if GameState.trip_on_foot else _rover.global_transform)


func _enter_walk_hatch(id: String) -> void:
	var area := WalkArea.get_area(id)
	if _below or _rover.away_text() != "" or not area.near_hub.call(_actor_at()) or _crawl_problem() != "":
		_hud.push_log("Stand by the crawlspace hatch first.")
		return
	_begin_crawl(id)
	SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)


## What the pad's actions menu offers here. The zones add their own.
func _menu_actions() -> Array[StringName]:
	var actions: Array[StringName] = ActionsMenuUI.tunnel_actions()
	if _can_walk_here() and not GameState.trip_on_foot:
		actions.append(&"get_out_in")
		actions.append(&"fuel_can")
		actions.append(&"fuel_can_rack")
		actions.append(&"dip_fuel_tank")
		actions.append(&"calibrate_fuel_gauge")
	return actions


## The phone's LOOM button, and its key. A panel to read, so it opens on foot as on the
## farm; the host refuses what it asks of a rover then (FarmCommands).
func _on_loom_pressed() -> void:
	var problem: String = GameState.phone_loom_problem()
	if problem != "":
		_hud.push_log("Loom " + problem, true)
	elif not QuestsUI.other_panel_open(get_tree()):
		_loom_ui.open()


## Which job offer a press accepts: 0 for accept_job_1, and so on; -1 for no such press.
func _job_index(event: InputEvent) -> int:
	for i: int in ActionsMenuUI.JOB_ACTIONS.size():
		if event.is_action_pressed(ActionsMenuUI.JOB_ACTIONS[i]):
			return i
	return -1


## What E would do now, in the order _unhandled_input answers it: { "at": Vector3, "verb": String },
## or {} (nothing in reach, a swap under way, or a verb E would only refuse).
func verb_target() -> Dictionary:
	if SceneSwitcher.is_busy() or _walker_at_gate():
		return {}
	var at: Vector3 = _actor_at()
	if not at.is_finite():
		return {}
	if _rover.away_text() != "":
		return { "at": at, "action": &"interact", "verb": VERB_FARM }
	if _at_exit():
		if _on_foot() and not _below and GameState.trip_on_foot:
			return {"at": at, "action": &"interact", "verb": "Walk out"}
		return { "at": at, "action": &"interact", "verb": VERB_UP if _below else (VERB_LEAVE if GameState.rover_lent else VERB_HOME) }
	if _in_reach:
		return { "at": at, "action": &"interact", "verb": VERB_CATCH }
	var verb: String = _hub_verb(_hub_near) if not _hub_near.is_empty() else ""
	if verb != "":
		return { "at": _stack.tower.position if _hub_near.kind == "wobble" else at, "action": &"interact", "verb": verb }
	if _on_foot():
		return {"at": _rover.global_position, "verb": "Get in rover", "action": &"get_out_in"} if not GameState.trip_on_foot and _walkers.rover_in_reach() else {}
	return { "at": at, "action": &"interact", "verb": _tow_verb() } if _hub_near.is_empty() and _rover.is_flat() else {}


func event_fuel_target() -> Dictionary:
	if GameState.trip_on_foot:
		return {}
	return RoverFuel.can_verb(GameState.fuel_can_plan(GameState.local_player_id))


## "Call tow (<cost>)" from the existing rescue cost rules (TunnelRecall.cost).
func _tow_verb() -> String:
	var ore: int = 0 if GameState._console_arrivals.has(GameState.local_player_id) else GameState.ore_carried_in()
	var bill: Dictionary = TunnelRecall.cost(GameState.credits, ore)
	var cr: int = int(bill["credits"])
	var ore_cost: int = int(bill["ore"])
	if cr > 0 and ore_cost > 0:
		return "%s (%s CR, %s ore)" % [VERB_TOW, SP811.integer(cr), SP811.integer(ore_cost)]
	if cr > 0:
		return "%s (%s CR)" % [VERB_TOW, SP811.integer(cr)]
	if ore_cost > 0:
		return "%s (%s ore)" % [VERB_TOW, SP811.integer(ore_cost)]
	return "%s (free)" % VERB_TOW


## The verb for a _hub_near target ("" for none). The zones add their own kinds.
func _hub_verb(target: Dictionary) -> String:
	match target.get("kind", ""):
		TunnelBench.KIND:
			return _tunnel_bench.verb()
		"wobble":
			return "Watch or help" if WobbleStack.friend(_stack.slot, _stack.day) != "" else "Stack the stones"
		"walk_hatch":
			return "Climb into the crawlspace"
		ElevenHooksQuest.ID:
			return ElevenHooksQuest.line("talk_to" if ElevenHooksQuest.offered(GameState) else "look")
		LavaHub.RACK:
			return VERB_RACK
		LavaHub.BOARD:
			return VERB_BOARD
		LavaHub.SPOT:
			return VERB_SPOT
		HATCH:
			var shut: String = GameState.deep_problem(_zone_id()) if ZoneDepth.is_deep(_built_depth + 1) else ""
			return VERB_DOWN if shut == "" else ""
		LIFT:
			if target.get("id", "") == "repaired":
				return VERB_LIFT
			return VERB_LIFT_REPAIR if _built_depth > 0 else ""
		"seam":
			return "Mine the seam"
		FIND:
			return VERB_FIND
		SAMPLE:
			return VERB_SAMPLE
		BASALT:
			return "Clear it (%d ore)" % ZoneDepth.BASALT_CLEAR_ORE
		"sign":
			return VERB_SIGN
		CAMP:
			return _camp_verb()
		WRAP:
			return VERB_WRAP
	return ""


## A separate prompt per key keeps the can and tank verbs off the interact key.
func _update_verb_prompt() -> void:
	var main: Dictionary = verb_target()
	# Slice 1271: the first offer only, so two prompts at most. The actions menu lists the others.
	var all: Array[Dictionary] = here_actions()
	var offers: Array[Dictionary] = all.slice(0, 1)
	# A verb that shares a spot with the tank prompts (the hatch beside the parked rover) drops below them.
	var low: bool = false
	for offer: Dictionary in offers:
		low = low or (not main.is_empty() and (main["at"] as Vector3).distance_to(offer.at as Vector3) < SHARED_SPOT_M)
	_point_verb(_verb_prompt, main, Vector2(0.0, 80.0) if low else Vector2.ZERO)
	var prompts: Dictionary = {&"fuel_can": _fuel_prompt, &"dip_fuel_tank": _dip_prompt, &"calibrate_fuel_gauge": _calibrate_prompt}
	var shifts: Dictionary = {&"fuel_can": 40, &"dip_fuel_tank": -40, &"calibrate_fuel_gauge": -80}
	for offer: Dictionary in offers:
		var shown: Dictionary = {"at": offer.at, "verb": offer.reason, "action": &""} if offer.has("reason") else offer
		_point_verb(prompts[offer.action], shown, Vector2(0, shifts[offer.action]), RoverFuel.more_text(all.size()))
		prompts.erase(offer.action)
	for unused: VerbPrompt in prompts.values():
		unused.clear()


func here_actions() -> Array[Dictionary]:
	if GameState.trip_on_foot or not _can_walk_here():
		return []
	return _fuel.here_actions(GameState.fuel_gauge_target(GameState.local_player_id), event_fuel_target())


func _point_verb(prompt: VerbPrompt, target: Dictionary, shift: Vector2, tail: String = "") -> void:
	if prompt == null or target.is_empty() or _world_camera == null:
		if prompt != null:
			prompt.clear()
		return
	var at: Vector3 = (target["at"] as Vector3) + Vector3(0.0, VERB_HEIGHT_M, 0.0)
	if _world_camera.is_position_behind(at):
		prompt.clear()
		return
	prompt.corner = _hud.strip.corner_rect() if _hud.put_away else Rect2()
	prompt.limit = _world_view.clear_rect().size
	prompt.label_camera = _world_camera
	prompt.label_origin = _world_view.position
	prompt.point_at(_world_view.position + _world_camera.unproject_position(at) + shift, String(target["verb"]), target.get("action", &"interact") as StringName, tail)


func _unhandled_input(event: InputEvent) -> void:
	var shared_pad_press: bool = event is InputEventJoypadButton and event.is_action_pressed(&"rover_lights")
	if not GameState.trip_on_foot and event.is_action_pressed(&"get_out_in") and (_on_foot() or not shared_pad_press):
		get_viewport().set_input_as_handled()
		_get_out_or_in()
		return
	if event.is_action_pressed(&"dip_fuel_tank"):
		get_viewport().set_input_as_handled()
		_use_fuel_gauge(&"dip_fuel_tank")
		return
	if event.is_action_pressed(&"calibrate_fuel_gauge"):
		get_viewport().set_input_as_handled()
		_use_fuel_gauge(&"calibrate_fuel_gauge")
		return
	if event.is_action_pressed(&"fuel_can"):
		get_viewport().set_input_as_handled()
		_use_fuel_can()
		return
	if event.is_action_pressed(&"fuel_can_rack"):
		get_viewport().set_input_as_handled()
		_use_fuel_can(true)
		return
	if _on_foot() and event.is_action_pressed(&"rover_lights"):
		get_viewport().set_input_as_handled()
		_toggle_lights()
		return
	if _on_foot() and not GameState.trip_on_foot and (event.is_action_pressed(&"install_spool") or ROVER_KEYS.any(func(key: StringName) -> bool: return event.is_action_pressed(key))):
		get_viewport().set_input_as_handled()
		# The drive axes walk the player; the remaining rover controls are refused.
		if not (event.is_action_pressed(&"rover_forward") or event.is_action_pressed(&"rover_reverse")):
			_hud.push_log("The rover stayed on the farm." if GameState.trip_on_foot else CoopWalkers.REFUSAL, true)
		return
	if event.is_action_pressed(&"interact") and SceneSwitcher.is_busy():
		get_viewport().set_input_as_handled()
		return  # a swap is under way; a second one would be dropped
	var away: bool = _rover.away_text() != ""
	if event.is_action_pressed(&"install_spool"):
		# The phone's own buttons (slice 355): each key calls what its button calls, refusals and all.
		get_viewport().set_input_as_handled()
		if not _hud.reveal(&"spool"):
			_on_slot_spool_pressed()
	elif event.is_action_pressed(&"open_loom"):
		get_viewport().set_input_as_handled()
		_on_loom_pressed()
	elif _job_index(event) >= 0 and _job_index(event) < GameState.job_board.size():
		# Only an offer that is on the board has a button, so only it has a key.
		get_viewport().set_input_as_handled()
		if _on_foot() or not _hud.reveal(&"job", _job_index(event)):
			_try_accept_job(_job_index(event))
	elif away and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		SceneSwitcher.airlock_to(SceneSwitcher.FARM_SCENE)
	elif away and not event is InputEventJoypadMotion and ROVER_KEYS.any(func(key: StringName) -> bool: return event.is_action_pressed(key)):
		get_viewport().set_input_as_handled()
		_say_if_away()
	elif event.is_action_pressed(&"interact") and _at_exit():
		get_viewport().set_input_as_handled()
		if _walker_at_gate():
			_hud.push_log(_gate_name() + ": " + CoopWalkers.REFUSAL, true)
		elif _below:
			_go_up()
		else:
			_leave_tunnels()
	elif event.is_action_pressed(&"interact") and _in_reach:
		get_viewport().set_input_as_handled()
		var cup_problem: String = GameState.vent_cup_problem() if _below else TagOut.refusal(GameState, GameState.HYGROMETER_ID)
		if cup_problem != "":
			_hud.push_log(cup_problem, true)
			return
		_cup.open(_below)
	elif event.is_action_pressed(&"interact") and not _hub_near.is_empty():
		get_viewport().set_input_as_handled()
		_use_hub(_hub_near)
	elif event.is_action_pressed(&"interact") and not _on_foot() and _rover.is_flat():
		get_viewport().set_input_as_handled()
		_tow_out()  # empty rover anywhere in a zone: call a tow through the rescue path
	elif event.is_action_pressed(&"rover_lights"):
		get_viewport().set_input_as_handled()
		_toggle_lights()
	elif event.is_action_pressed(&"rover_dig"):
		get_viewport().set_input_as_handled()
		_rover.queue_command(RoverController.Command.DIG)
	elif event.is_action_pressed(&"rover_fill"):
		get_viewport().set_input_as_handled()
		_rover.queue_command(RoverController.Command.FILL)


func _get_out_or_in() -> void:
	if CoopWalkers.asking or QuestsUI.other_panel_open(get_tree()) or SceneSwitcher.is_busy() or _moving or PlaytestNotes.is_typing():
		return
	if not _can_walk_here():
		_hud.push_log(CoopWalkers.NOT_HERE, true)
		return
	if _on_foot():
		CoopWalkers.asking = true
		_asked = true
		var refused: String = await FarmCommands.request(&"get_into_rover")
		_asked = false
		CoopWalkers.asking = false
		if refused == "":
			CoopWalkers.went_in()
			_was_on_foot = false
		elif is_inside_tree():
			_hud.push_log("ON FOOT: " + refused, true)
		return
	if _rover.away_text() != "":
		_say_if_away()
		return
	if not _rover.is_stopped():
		_hud.push_log("ROVER: Stop the rover first.")
		return
	var at: Vector3 = _walkers.clear_spot()
	if not at.is_finite():
		_hud.push_log("ROVER: There is no room to get out here.", true)
		return
	CoopWalkers.asking = true
	_asked = true
	var problem: String = await FarmCommands.request(&"get_out_of_rover", [at.x, at.z])
	_asked = false
	CoopWalkers.asking = false
	if problem == "" and is_inside_tree():
		if GameState.rover_zone != _zone_id() or GameState.rover_depth != _built_depth:
			# The host granted the request, then the rover moved before its answer arrived.
			# This player was never seen to get out.
			CoopWalkers.went_in()
			_set_notice(MOVED_FIRST)
			_say_notice()
			return
		_was_on_foot = true
		_foot_day = GameClock.get_day_index()
		_notice = ""
		CoopWalkers.went_out(at.x, at.z)
		_hud.push_log("On foot. " + Controls.prompt(&"get_out_in") + " gets back in the rover.")
	elif is_inside_tree():
		_hud.push_log("ROVER: " + problem, true)


func _on_fuel_refused(reason: String) -> void:
	_hud.push_log(reason + " Press %s to call tow." % Controls.prompt(&"interact"), true)


func _use_here(offer: Dictionary) -> void:
	if offer.action == &"fuel_can":
		_use_fuel_can(false, offer.plan)
	else:
		_use_fuel_gauge(offer.action, offer)


func _use_fuel_gauge(action: StringName, tank: Dictionary = {}) -> void:
	var generation: int = _fuel.generation
	if tank.is_empty():
		tank = GameState.fuel_gauge_target(GameState.local_player_id)
	if tank.is_empty():
		_hud.push_log("Stand on foot beside the rover.", true)
		return
	var answer: Variant
	var day: int = GameClock.get_day_index()
	if action == &"dip_fuel_tank":
		answer = await FarmCommands.request(&"dip_fuel_tank", [tank["rover_id"]])
		if not is_inside_tree() or generation != _fuel.generation:
			return
		if answer is Dictionary:
			_fuel.remember(tank.rover_id, day)
			_rover.show_dipstick()
	else:
		answer = await FarmCommands.request(&"calibrate_fuel_gauge", [tank["rover_id"]])
		if not is_inside_tree() or generation != _fuel.generation:
			return
		if answer is String and answer == "":
			_fuel.forget(tank.rover_id)
	if answer is String and answer != "" and is_inside_tree():
		_hud.push_log(answer, true)


func _use_fuel_can(rack_only: bool = false, plan: Dictionary = {}) -> void:
	var generation: int = _fuel.generation
	if plan.is_empty():
		plan = GameState.fuel_can_plan(GameState.local_player_id, rack_only)
	if plan.is_empty():
		_hud.push_log("No fuel can in reach.", true)
		return
	var answer: String = str(await FarmCommands.request(plan["action"], plan["args"]))
	if not is_inside_tree() or generation != _fuel.generation:
		return
	if answer != "" and is_inside_tree():
		_hud.push_log(answer, true)


func _on_rover_entered_exit() -> void:
	if _on_foot():
		return
	_hud.push_log("WAY UP: press " + Controls.prompt(&"interact") + " to go up." if _below else ("WAY HOME: press " + Controls.prompt(&"interact") + " to go back to the dome." if not GameState.rover_lent else "TUNNEL MOUTH: press " + Controls.prompt(&"interact") + " to leave."))


## Says what E does when the rover first comes by the rack, the board or a spot.
func _tell_hub() -> void:
	var key: String = "%s:%s" % [_hub_near.get("kind", ""), _hub_near.get("id", "")] if not _hub_near.is_empty() else ""
	if key == _told_hub:
		return
	_told_hub = key
	match _hub_near.get("kind", ""):
		"walk_hatch":
			_hud.push_log("CRAWLSPACE: park and press %s to enter." % Controls.prompt(&"interact"))
		ElevenHooksQuest.ID:
			var told := "tell_talk" if ElevenHooksQuest.offered(GameState) else "tell_look"
			_hud.push_log(ElevenHooksQuest.line(told, {"key": Controls.prompt(&"interact")}))
		LavaHub.RACK:
			_hud.push_log("BEACON RACK: press " + Controls.prompt(&"interact") + " to take a beacon.")
		LavaHub.BOARD:
			_hud.push_log("NOTICE BOARD: press " + Controls.prompt(&"interact") + " to read it.")
		LavaHub.SPOT:
			_hud.push_log("BEACON SPOT: press " + Controls.prompt(&"interact") + " to set a beacon down.")
		HATCH:
			var shut: String = GameState.deep_problem(_zone_id()) if ZoneDepth.is_deep(_built_depth + 1) else ""
			_hud.push_log("WAY DOWN: press " + Controls.prompt(&"interact") + " to go down." if shut == "" else "WAY DOWN: " + shut)
		LIFT:
			_hud.push_log(_lift_prompt())
		"seam":
			_hud.push_log("Press " + Controls.prompt(&"interact") + " to mine the seam.")
		FIND:
			_hud.push_log("FIND: press " + Controls.prompt(&"interact") + " to take it.")
		SAMPLE:
			_hud.push_log("VENT: press " + Controls.prompt(&"interact") + " to take a sample.")  # [PLACEHOLDER]
		BASALT:
			_hud.push_log("LOOSE BASALT: press %s to clear it (%d crystal ore)." % [Controls.prompt(&"interact"), ZoneDepth.BASALT_CLEAR_ORE])
			if not _on_foot():
				_tell_tip(&"basalt")
		CAMP:
			_tell_camp()
		WRAP:
			_hud.push_log(VentSpider.WORDS["wrap"] % Controls.prompt(&"interact"))


func _camp_verb() -> String:
	if CoopBeds.in_bed.has(GameState.local_player_id):
		return VERB_GET_UP
	return VERB_SLEEP if GameState.camp_paid(GameState.local_player_id) or GameState.camp_supplies > 0 else VERB_SUPPLIES


## The camp's prompt (the zones that draw their own hub prompts call it too).
func _tell_camp() -> void:
	if CoopBeds.in_bed.has(GameState.local_player_id):
		_hud.push_log("CAMP: you are asleep. Press %s to get up." % Controls.prompt(&"interact"))
	elif GameState.camp_paid(GameState.local_player_id):
		_hud.push_log("CAMP: tonight is paid for. Press %s to go back to sleep." % Controls.prompt(&"interact"))
	elif GameState.camp_supplies > 0:
		_hud.push_log("CAMP: press %s to sleep the night here (%d of supplies held)." % [Controls.prompt(&"interact"), GameState.camp_supplies])
	else:
		_hud.push_log("CAMP: press %s to buy a night's supplies (%s CR)." % [Controls.prompt(&"interact"), SP811.integer(Camp.SUPPLY_COST_CREDITS)])


func _use_hub(target: Dictionary) -> void:
	match target["kind"]:
		TunnelBench.KIND:
			_tunnel_bench.open(self)
		"wobble":
			if _stack and _on_foot() and _stack.near(_actor_at()) and not QuestsUI.other_panel_open(get_tree()):
				var page := WobbleStackUI.new()
				_hud.get_parent().add_child(page)
				page.start(_stack.slot, _stack.day, _stack.tower.position)
				var words: String = await page.done
				if words != "" and is_inside_tree():
					_hud.push_log(words)
		"walk_hatch":
			_enter_walk_hatch(target.id)
		ElevenHooksQuest.ID:
			HoseUI.show_page(_hud.get_parent())
		LavaHub.RACK:
			_use_rack()
		LavaHub.BOARD:
			for line: String in LavaHub.board_lines(QuestEngine.quests(), GameState.quest_state,
					GameState.player_quest_state.get(GameState.local_player_id, {}), GameState.beacons_placed.size()):
				_hud.push_log(line)
		LavaHub.SPOT:
			_use_spot(str(target["id"]))
		HATCH:
			_go_down()
		LIFT:
			_use_lift()
		FIND, "seam":
			_use_find(str(target["id"]))
		SAMPLE:
			_use_sample(str(target["id"]))
		BASALT:
			_use_basalt()
		CAMP:
			_use_camp()
		WRAP:
			_wrap_pack()


## Orin speaks on the phone: he is not here in person [PLACEHOLDER].
func _orin(line_id: String) -> void:
	_hud.push_log("ORIN: " + QuestEngine.phone_line("npcs/orin/hub/" + line_id))


func _use_rack() -> void:
	if _holding_beacon:
		_orin("rack_holding")
	elif GameState.beacons_placed.size() >= LavaHub.SPOTS.size():
		_orin("rack_empty")
	elif LavaHub.job_problem(GameState.quest_state) != "":
		_orin("rack_no_job")
	else:
		_holding_beacon = true
		_orin("rack_take")


func _use_spot(spot_id: String) -> void:
	if not _holding_beacon:
		_orin("spot_needs_beacon")
		return
	var problem: String = await FarmCommands.request(&"place_beacon", [spot_id])
	if not is_inside_tree():
		return
	if problem != "":
		_hud.push_log("BEACON SPOT: " + problem, true)
		return
	_holding_beacon = false
	_orin("spot_placed")


## A beacon was set down here, or a host's copy says so: show it.
# A small plan of the hub. Draw it only when a spot changes.
func _build_beacon_map() -> void:
	var plan := Control.new()
	plan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plan.position = Vector2(18, 18)
	plan.size = Vector2(TunnelRock.MAP[0].length(), TunnelRock.MAP.size()) * 4
	plan.draw.connect(func() -> void:
		var grid: PackedStringArray = TunnelRock.MAP
		for y: int in grid.size():
			for x: int in grid[y].length():
				plan.draw_rect(Rect2(x * 4, y * 4, 4, 4), Color("17212ad0") if grid[y][x] == "#" else Color("586572e0"))
		for id: String in LavaHub.SPOTS:
			var point: Vector2 = Vector2(LavaHub.SPOTS[id]) * 4 + Vector2.ONE * 2
			plan.draw_circle(point, 4, Color("ffd477") if id in GameState.beacons_placed else Color("25313b"))
	)
	GameState.beacons_changed.connect(plan.queue_redraw)
	_hud.get_parent().add_child(plan)


func _on_beacons_changed() -> void:
	_props.show_placed(GameState.beacons_placed)


## The ids taken below today (ZoneDepth).
func _taken_today() -> Array:
	return ZoneDepth.taken_today(GameState.finds_taken, ZoneDepth.ZONE, GameClock.get_day_index())


## A find was taken, here or by a friend: show what is left.
func _on_finds_changed() -> void:
	_depth_props.show_taken(_taken_today())
	_refresh_mood()


## Lays today's mood over this floor (ZoneMood), if it has one. For the zones that have moods: they
## call it at the end of _build_zone.
func _build_mood() -> void:
	if not _below:
		return
	var kind: StringName = ZoneMood.pick(_zone_id(), GameState.world_seed, _built_depth, _built_day)
	_mood = ZoneMood.add_to(_world_camera, kind, _built_depth, _rover, _mood_spots(), _hung_lamps())


func _refresh_mood() -> void:
	if _mood != null:
		_mood.set_spots(_mood_spots())


## What a mood must leave easy to see: the way up, the way down, the lift and the finds not yet taken.
## A zone adds its hazards.
func _mood_spots() -> Array[Vector3]:
	var spots: Array[Vector3] = [ZoneDepth.ascent_position()]
	if _built_depth < ZoneDepth.max_depth_of(_zone_id()):
		spots.append(ZoneDepth.descent_position(_built_depth))
	if ZoneDepth.is_lift_depth(_built_depth, _zone_id()):
		spots.append(ZoneDepth.lift_position(_built_depth))
	var taken: Array = _taken_today()
	for find: Dictionary in ZoneDepth.local_layout["finds"]:
		if not find["id"] in taken:
			spots.append(TunnelRock.at_in(ZoneDepth.local_layout["grid"], find["cell"]))
	return spots


## Where a mood's lamps glow on this floor.
func _hung_lamps() -> Array[Vector3]:
	return []


func _seam_problem(seam_id: String) -> String:
	for seam: Dictionary in _seams:
		if seam.id == seam_id:
			return HandMining.problem(GameState, seam.node, GameState.local_player_id)
	return ""


## The closest usable find. Keep the nearest blocked seam for its hint if nothing else is in reach.
func _nearest_find(with_seams: bool = true) -> Dictionary:
	var origin: Vector3 = _actor_at()
	var taken: Array = _taken_today()
	var best: float = ZoneDepth.REACH_M
	var found: Dictionary = {}
	var blocked: Dictionary = {}
	var blocked_distance: float = best
	for find: Dictionary in ZoneDepth.local_layout.get("finds", []) + (_seams if with_seams else []):
		if str(find["id"]) in taken:
			continue
		var there: Vector3 = TunnelRock.at(find["cell"])
		var away: float = Vector2(there.x - origin.x, there.z - origin.z).length()
		if away <= best:
			if find.kind == "seam" and (not _on_foot() or _seam_problem(find.id) != ""):
				if away <= blocked_distance:
					blocked_distance = away
					blocked = {"kind": "seam", "id": str(find.id)}
				continue
			best = away
			found = { "kind": "seam" if find.kind == "seam" else FIND, "id": str(find["id"]) }
	return blocked if found.is_empty() else found


## The nearest vent within `reach_m` whose sample nobody took today, or {}. Only the Lava
## Tubes' own scene has _vents.
func _sample_near(reach_m: float) -> Dictionary:
	var origin: Vector3 = _actor_at()
	if _vents.is_empty():
		return {}
	var taken: Array = _taken_today()
	var best: float = reach_m
	var found: Dictionary = {}
	for vent: Dictionary in _vents:
		var id: String = ZoneHazards.sample_id(_built_depth, str(vent["id"]))
		var there: Vector3 = TunnelRock.at(vent["cell"])
		var away: float = Vector2(there.x - origin.x, there.z - origin.z).length()
		if away <= best and not id in taken:
			best = away
			found = { "kind": SAMPLE, "id": id }
	return found


## A vent's sample is a find of the host's (take_find), but not one of the layout's.
func _use_sample(sample_id: String) -> void:
	var problem: String = await FarmCommands.request(&"take_find", [sample_id, _built_day])
	if is_inside_tree():
		_hud.push_log("VENT: " + (problem if problem != "" else ZoneDepth.reward_text(ZoneHazards.SAMPLE)), problem != "")


func _use_find(find_id: String) -> void:
	# The day the finds on this screen were drawn from: the host refuses another.
	var problem: String = await FarmCommands.request(&"take_find", [find_id, int(ZoneDepth.local_layout.get("day", 0))])
	if not is_inside_tree():
		return
	if problem != "":
		_hud.push_log("FIND: " + problem, true)
		return
	if "_seam" in find_id:
		_hud.push_log("You mined the seam.")
		return
	var find: Dictionary = ZoneDepth.find_in(ZoneDepth.local_layout, find_id)
	_hud.push_log("FIND: " + ZoneDepth.reward_text(str(find.get("kind", "")), _built_depth))


## The uncleared loose-basalt pile within reach of the rover, or {}.
func _basalt_near() -> Dictionary:
	if _zone_id() != ZoneDepth.ZONE:
		return {}
	var fall: Dictionary = ZoneDepth.local_layout.get("fall", {})
	if fall.is_empty() or bool(fall.get("cleared", false)):
		return {}
	var there: Vector3 = TunnelRock.at_in(ZoneDepth.local_layout["grid"], fall["beside"])
	if Vector2(there.x - _actor_at().x, there.z - _actor_at().z).length() <= ZoneDepth.REACH_M:
		return { "kind": BASALT, "id": ZoneDepth.BASALT_FALL_ID }
	return {}


func _use_basalt() -> void:
	var problem: String = await FarmCommands.request(&"clear_loose_basalt", [int(ZoneDepth.local_layout.get("day", 0))])
	if not is_inside_tree():
		return
	_told_hub = ""
	_hud.push_log("LOOSE BASALT: " + (problem if problem != "" else "cleared for today."), problem != "")


## The depth whose lift this screen shows: the hub's (0) goes to the deepest repaired
## one; below, the depth's own.
func _lift_depth() -> int:
	return GameState.repaired_lift_depth(_zone_id()) if _built_depth == 0 else _built_depth


## The way down or the lift the rover is by (below: only if the depth has one), or {}.
func _station_near() -> Dictionary:
	var at: Vector3 = _actor_at()
	if ZoneDepth.has_way_down(_built_depth) and ZoneDepth.near_descent(at, _built_depth):
		return { "kind": HATCH, "id": "" }
	if (_built_depth == 0 or ZoneDepth.is_lift_depth(_built_depth, _zone_id())) and ZoneDepth.near_lift(at, _built_depth):
		return { "kind": LIFT, "id": "repaired" if GameState.is_lift_repaired(_zone_id(), _lift_depth()) else "broken" }
	return {}


## Tell the prompt again when the supplies or the sleeper's next action change.
func _camp_near() -> Dictionary:
	var zone: String = _zone_id()
	if Camp.has_camp(zone) and GameState.camps_open.has(zone) and Camp.near(zone, _actor_at()):
		return { "kind": CAMP, "id": "%s:%d" % [_camp_verb(), GameState.camp_supplies] }
	return {}


## E at the camp follows the same offer as the prompt.
func _use_camp() -> void:
	var verb: String = _camp_verb()
	var asleep: bool = verb == VERB_GET_UP
	var buying: bool = verb == VERB_SUPPLIES
	var problem: String = ""
	if asleep:
		problem = await FarmCommands.request(&"get_up", [])
	elif buying:
		problem = await FarmCommands.request(&"buy_camp_supplies", [])
	else:
		problem = await FarmCommands.request(&"go_to_bed", [])
	if not is_inside_tree():
		return
	if asleep and problem == "":
		_hud.push_log("CAMP: you get up.")
	elif problem != "":
		_hud.push_log("CAMP: " + problem, true)
	elif buying:
		_hud.push_log("CAMP: the farm bought a night's supplies for %s CR." % SP811.integer(Camp.SUPPLY_COST_CREDITS))
	else:
		_hud.push_log("CAMP: you turn in for the night.")


func _lift_prompt() -> String:
	var repaired: bool = GameState.is_lift_repaired(_zone_id(), _lift_depth())
	if repaired:
		var shut: String = GameState.deep_problem(_zone_id()) if _built_depth == 0 and ZoneDepth.is_deep(_lift_depth()) else ""
		if shut != "":
			return "LIFT: " + shut
		return "LIFT: press " + Controls.prompt(&"interact") + " to ride it %s." % ("up to the hub" if _built_depth > 0 else "down to depth %d" % _lift_depth())
	if _built_depth > 0:
		return "LIFT: broken. Press " + Controls.prompt(&"interact") + " to repair it. %s" % ZoneDepth.repair_cost_text(_built_depth)
	return "LIFT: broken. It is repaired from its far end, at depth %d." % ZoneDepth.LIFT_EVERY


## E at a lift: repair it where it is broken (below), or ride it. The host decides.
func _use_lift() -> void:
	if _built_depth > 0 and not GameState.is_lift_repaired(_zone_id(), _built_depth):
		var problem: String = await FarmCommands.request(&"repair_lift", [])
		if not is_inside_tree():
			return
		if problem != "":
			_hud.push_log("LIFT: " + problem, true)
		return  # the phone says it was repaired; lifts_changed redraws the lift
	_ride_lift()


## The lift was repaired, here or by a friend: draw it so.
func _on_lifts_changed() -> void:
	_depth_props.build_lift(_built_depth, GameState.is_lift_repaired(_zone_id(), _lift_depth()))
	_told_hub = ""  # the prompt changed
	_hud.set_credibility(GameState.credibility_text(), GameState.contract_phone_text(_zone_id()), GameState.lab_card_text())  # the deepest depth


## Down a hatch: the host takes the one rover down (to the start below, with its
## driver). Nothing here changes until the host says yes; then every screen in the
## tunnels builds the depth from the rover's (_on_rover_place_changed).
func _go_down() -> void:
	_change_depth(_built_depth + 1)


## Up again: the host brings the rover out by the hatch above, or in the hub.
func _go_up() -> void:
	_change_depth(_built_depth - 1)


func _change_depth(target: int) -> void:
	if _moving or SceneSwitcher.is_busy():
		return
	_moving = true
	var problem: String = await FarmCommands.request(&"change_depth", [target])
	_finish_move(problem, "WAY DOWN: " if target > _built_depth else "WAY UP: ")


## The lift's ride, asked of the host the same way.
func _ride_lift() -> void:
	if _moving or SceneSwitcher.is_busy():
		return
	_moving = true
	var target: int = 0 if _built_depth > 0 else _lift_depth()  # where this screen means to go
	var problem: String = await FarmCommands.request(&"use_lift", [target])
	_finish_move(problem, "LIFT: ")


## The host's answer to a move of the rover between depths.
func _finish_move(problem: String, prefix: String) -> void:
	if not is_inside_tree():
		return
	if problem != "":
		_moving = false
		_hud.push_log(prefix + problem, true)
		return
	# A guest's copy of the farm may come after the host's yes.
	_on_rover_place_changed()
	if not SceneSwitcher.is_busy():
		_moving = false  # no rebuild or swap began (the rover is at this depth already)


## The rover's depth is not the one this scene was built for: it is built again, with
## the rover put where the new depth starts it (the same on every screen).
func _rebuild_for_depth() -> void:
	if SceneSwitcher.is_busy():
		return
	_moving = true
	if GameState.rover_depth != _built_depth:
		# The old rover node reports its pose as it leaves; make it the new one, and
		# have the next scene's rover start there too. (A new day on the same depth
		# keeps the rover where it is.)
		_rover.global_transform = _rover_pose_for_rebuild()
		ZoneDepth.arrive_at = _rover.global_transform
		ZoneDepth.arrive_pending = true
		ZoneDepth.arrive_from = ""
	_rebuilding = true
	SceneSwitcher.swap_to(SceneSwitcher.scene_for_zone(_zone_id()), func() -> void: _rebuilding = false)


## Where the rebuilt scene's rover starts: where the rover is, if that is inside
## this depth's rock. A guest has the host's told pose, or else (a depth change clears
## it) the pose the host's snapshot parked; the host has its parked one,
## which counts only if the rover has a pose at all, and it lies inside this depth's
## rock (so a trip through the airlock that raced a console re-park does not put the
## rover by the hatch while it is at the hub start; a depth change parks a pose of
## its own, so the hatch is for when none is valid); else where a depth starts it.
func _rover_pose_for_rebuild() -> Transform3D:
	var known: Variant = CoopRovers.told_pose(GameState.TUNNEL_ROVER) if FarmCommands.guest else null
	if known == null and GameState.rover_transforms.has(GameState.TUNNEL_ROVER):
		known = GameState.parked_rover_transform(GameState.TUNNEL_ROVER)
	return ZoneDepth.rebuild_pose(known, GameState.rover_depth, GameState.world_seed, GameClock.get_day_index(), _zone_id(), GameState.basalt_cleared)


## A friend drove the rover home: whoever was aboard is on the farm with it (GameState._riders_out),
## and this screen follows. Not one asleep at the camp until they are up, nor one who climbed out of
## a crawlspace to find it gone (E takes them home), nor one whose own way out is under way.
func _ride_home() -> void:
	if _rover.away_text() == "":
		_climbed_out = false
		return
	if _riding_home or _moving or _climbed_out or SceneSwitcher.is_busy() or get_tree().current_scene != self or GameState.local_player_id in CoopBeds.in_bed:
		return
	_riding_home = true
	SceneSwitcher.go_to(SceneSwitcher.FARM_SCENE, func() -> void: _riding_home = false)


## Not left to a signal, which a busy swap can swallow and a later snapshot with the
## same depth does not send again: if this scene is not the rover's depth, or the day
## its finds were drawn for, it is built again. Each frame, and when a swap is done.
func _resync_depth() -> void:
	if GameState.local_player_id in CoopBeds.in_bed:
		return  # a new depth report would wake the camper
	_ride_home()
	if SceneSwitcher.is_busy() or GameState.rover_zone != _zone_id() or _rover.away_text() != "":
		return
	if ZoneDepth.needs_rebuild(_built_depth, _built_day, GameState.rover_depth, GameClock.get_day_index()):
		_rebuild_for_depth()
	elif _below and _zone_id() == ZoneDepth.ZONE and not _moving:
		var now_cleared: bool = ZoneDepth.basalt_cleared_today(GameState.basalt_cleared, _built_day, _built_depth)
		if now_cleared != _built_basalt_cleared:
			_rebuild_basalt(now_cleared)


## Redraws the loose basalt and updates TunnelRock's colliders in place when cleared.
func _rebuild_basalt(cleared: bool) -> void:
	_built_basalt_cleared = cleared
	ZoneDepth.local_layout = ZoneDepth.layout(GameState.world_seed, ZoneDepth.ZONE, _built_depth, _built_day, cleared)
	_depth_props.build_rockfall(ZoneDepth.local_layout)
	var rock: TunnelRock = get_node_or_null("WorldView/WorldViewport/World/Rock") as TunnelRock
	if rock != null:
		rock.rebuild_from_layout()
	if _walkers != null:
		_walkers.grid = TunnelRock.grid()
	_add_trail({"cleared": cleared})
	_told_hub = ""


## 06:00: the floor below is another one. A screen below builds it again, so its
## finds are today's (the host has put the rover on it).
func _on_new_day(_day: int) -> void:
	_resync_depth()


func _can_catch() -> bool:
	return (_rover.away_text() == "" and (not _lamp_on() if _on_foot() else _rover.is_stopped() and not GameState.rover_lights)
		and GameState.sentinel_in_reach(_actor_at()))


## The vent spider (VentSpider) is up, on this level, beside the stopped rover.
func _can_catch_vent_spider() -> bool:
	return (_zone_id() == ZoneDepth.ZONE and _built_depth == VentSpider.DEPTH and _rover.away_text() == ""
		and (_on_foot() or _rover.is_stopped()) and GameState.vent_spider_in_reach(_actor_at()))


## A spool of her resin is in stock, the pack is not wrapped, and the interact key has nothing else to do.
func _can_wrap() -> bool:
	return (not _on_foot() and not GameState.trip_on_foot and not GameState.pack_wrapped and _zone_id() == ZoneDepth.ZONE and GameState.whole_spools_of(StringName(VentSpider.SPECIES)) > 0
		and _rover.is_stopped() and not _rover.is_flat() and not _exit_pad.rover_inside)


func _wrap_pack() -> void:
	var problem: String = await FarmCommands.request(&"wrap_rover_pack")
	if is_inside_tree() and problem != "":
		_hud.push_log("PACK: " + problem, true)


func _lamp_on() -> bool:
	return CoopWalkers.suit_lamps.get(GameState.local_player_id, false)


func _show_lights() -> void:
	_showing_lamp = _on_foot()
	_hud.set_lights(_lamp_on() if _showing_lamp else GameState.rover_lights, true, _showing_lamp)


func _toggle_lights() -> void:
	var walking: bool = _on_foot()
	var on: bool = not (_lamp_on() if walking else GameState.rover_lights)
	var problem: String = await FarmCommands.request(&"set_rover_lights", [on])
	if is_inside_tree():
		if walking:
			if problem == "":
				CoopWalkers.suit_lamps[GameState.local_player_id] = on
				_show_lights()
			_hud.push_log("SUIT LAMP: " + (problem if problem != "" else "on." if on else "off."))
			return
		_hud.push_log("LIGHTS: " + (problem if problem != "" else "on." if on else "low."), problem != "")


func _on_cup_closed(reading: float) -> void:
	var problem: String = ""
	if _cup.by_temperature:
		problem = await FarmCommands.request(&"catch_vent_spider", [reading])
	else:
		problem = await FarmCommands.request(&"catch_sentinel", [reading])
	if is_inside_tree() and problem != "":
		_hud.push_log("CATCH CUP: " + problem, true)


func _on_uplink_changed(has_los: bool, quality: float, lag_s: float) -> void:
	if _rover.away_text() != "":
		_hud.set_rover_away()
		return
	_hud.set_uplink(has_los, quality, lag_s)
	_hud.note_los(has_los)


func _on_drift_changed(drift_deg: float, band: int) -> void:
	_hud.set_drift(drift_deg, band)
	if GameState.is_tagged(GameState.STEERING_ID):
		_last_band = DriftingSensor.Band.IN_BAND  # so it is said afresh once the tag is off
		return
	if band == DriftingSensor.Band.OUT_OF_TOLERANCE and _last_band != band:
		_hud.push_log("SYS: steering exceeds MPE ±%.2f°" % _rover.steering.mpe)
	_last_band = band


func _on_zero_pressed() -> void:
	if _on_foot():
		_hud.push_log("The rover stayed on the farm." if GameState.trip_on_foot else CoopWalkers.REFUSAL, true)
		return
	if _rover.away_text() != "":
		_say_if_away()
		return
	_rover.queue_command(RoverController.Command.ZERO_STEERING)
	_hud.push_log("> ZERO STEERING sent (%d ms lag)" % roundi(_rover.get_current_lag() * 1000.0))


func _on_steering_zeroed(record: Dictionary) -> void:
	if record.get("refused", false):
		_hud.push_log("ZERO STEERING FAILED: %s" % record["reason"])
		return
	var schedule: String = ("No standard: not a calibration, still due day %d" % record.get("due_day", 0)
		if not record.get("traceable", true)
		else "Next due day %d, in %s" % [record.get("due_day", 0), Shuttle.days_text(str(record.get("interval_days", 0)))])
	_hud.push_log("As-found %s°  As-left %s°  %s" % [
		SP811.signed(record.get("as_found", 0.0)), SP811.signed(record.get("as_left", 0.0)), schedule])


func _on_slot_spool_pressed() -> void:
	if _on_foot():
		_hud.push_log("The rover stayed on the farm." if GameState.trip_on_foot else CoopWalkers.REFUSAL, true)
		return
	var replaced: bool = GameState.relay_slotted
	var local_reason: String = FarmCommands.local_refusal(&"slot_spool_into_relay") if FarmCommands.guest else ""
	var installed: bool = bool(await FarmCommands.request(&"slot_spool_into_relay"))
	if not installed and is_inside_tree():
		_hud.push_log(FarmCommands.no_spool_text(local_reason), true)
	if installed and is_inside_tree():
		if FarmCommands.guest:
			_hud.push_log("Silk spool installed.")
			return
		_hud.push_log("%s installed%s. Uplink lag × %s." % [
			"Damaged silk spool" if GameState.slotted_spool_damaged else "Optical silk spool",
			", the old one taken out" if replaced else "", SP811.number(GameState.get_relay_lag_multiplier(), 2)])


func _on_silk_changed(_spools: int) -> void:
	_refresh_relay_hud()


func _on_relay_changed(_slotted: bool) -> void:
	_gossamer_up = GameState.gossamer_link_up()
	_refresh_relay_hud()
	_rover.broadcast_state()


## A live phone line: logged, and marked shown so the next scene does not replay it.
func _log_phone_line(text: String, waits: bool = false) -> void:
	if waits:
		_hud.list_waiting(text)
	else:
		_hud.push_log(text)
	GameState.phone_mark_shown()


func _add_tunnel_bench() -> void:
	var quest: String = TunnelBench.JOBS.get(_zone_id(), "")
	if not _below and not _tunnel_bench and GameState.quest_state.has(quest):
		_tunnel_bench = TunnelBench.add_to(_rover.get_parent(), quest)


func _on_quests_changed() -> void:
	_add_tunnel_bench()
	_refresh_relay_hud()
	var up: bool = GameState.gossamer_link_up()
	if up != _gossamer_up:
		_gossamer_up = up
		_rover.broadcast_state()


func _refresh_relay_hud() -> void:
	_hud.set_relay(GameState.relay_slotted, GameState.slotted_spool_damaged, GameState.spool_count_text(), GameState.can_slot_spool(), GameState.gossamer_status_text(), GameState.gossamer_link_up(), GameState.relay_silk_word())


func _on_till_rejected(reason: String) -> void:
	_hud.push_log("TILL FAILED: %s" % reason)


func _on_dig_rejected(reason: String) -> void:
	_hud.push_log("DIG FAILED: %s" % reason + (" The tunnel floor is solid basalt." if reason == RoverController.ROCK_REFUSAL else ""))


func _on_fill_rejected(reason: String) -> void:
	_hud.push_log("FILL FAILED: %s" % reason)


## A new lab level can open the way down or the hub lift: the prompt is read again.
func _on_lab_xp_changed() -> void:
	_told_hub = ""
	_on_credibility_changed(0)


func _on_credibility_changed(_points: int) -> void:
	_hud.set_credibility(GameState.credibility_text(), GameState.contract_phone_text(_zone_id()), GameState.lab_card_text())
	_refresh_jobs_hud()


func _on_skill_leveled(player_id: String, skill_id: String, level: int) -> void:
	if player_id == "" or player_id == GameState.local_player_id:
		_hud.push_log(GameState.skill_up_text(skill_id, level))


func _refresh_jobs_hud() -> void:
	var active: PackedStringArray = []
	for job: Dictionary in GameState.active_jobs:
		active.append(GameState.active_job_text(job))
	var offers: Array[Dictionary] = []
	for job: Dictionary in GameState.job_board:
		var problem: String = GameState.job_accept_problem(job)
		offers.append({ "id": job.id, "text": GameState.job_offer_text(job) + (" (%s)" % problem if problem != "" else ""),
			"disabled": problem != "", "tooltip": problem })
	_hud.show_jobs(active, offers, GameState.job_board_note(), GameState.job_board_slot_note())


func _try_accept_job(index: int) -> void:
	if _on_foot():
		_hud.push_log("The rover stayed on the farm." if GameState.trip_on_foot else CoopWalkers.REFUSAL, true)
		return
	if not _hud.takes_jobs():
		_hud.push_log(FieldPhoneHUD.BOARD_ONLY, true)
		return
	var problem: String = await FarmCommands.request(&"accept_job", [index, _hud.job_offer_id(index)])
	if is_inside_tree() and problem != "":
		_hud.push_log("JOB NOT ACCEPTED: " + problem, true)


func _go_to_dome() -> void:
	if _on_foot():
		_hud.push_log("Walk out through the hub first." if GameState.trip_on_foot else CoopWalkers.REFUSAL, true)
		return
	SceneSwitcher.airlock_to(SceneSwitcher.DOME_SCENE)


## Says where the rover is if it is not here.
func _say_if_away() -> void:
	if _rover.away_text() != "":
		_hud.push_log(_rover.away_text(), true)


## Calls a tow for an empty rover anywhere in a zone (host runs the rescue path).
func _tow_out() -> void:
	if _moving:
		return
	_moving = true
	var problem: String = await FarmCommands.request(&"leave_zone")
	if not is_inside_tree():
		return
	if problem != "":
		_moving = false
		_hud.push_log("TOW: " + problem, true)
		return
	SceneSwitcher.outside = SceneSwitcher.FARM_SCENE
	SceneSwitcher.go_to(SceneSwitcher.FARM_SCENE)


## Takes the rover out and goes with it.
func _leave_tunnels() -> void:
	if _moving:
		return
	_moving = true
	if not GameState.rover_lent:
		# A field rover, from the dome's console: the way home is the dome, where
		# the console is. The farm's rover never left home.
		var walking: bool = GameState.trip_on_foot
		var left: String = await FarmCommands.request(&"leave_zone")
		if not is_inside_tree():
			return
		if left != "":
			_moving = false
			_hud.push_log("TUNNEL MOUTH: " + left)
			return
		if walking and FarmCommands.guest:
			CoopWalkers.at_mouth(GameState.local_player_id)
		SceneSwitcher.outside = SceneSwitcher.FARM_SCENE
		SceneSwitcher.go_to(SceneSwitcher.FARM_SCENE if walking else SceneSwitcher.DOME_SCENE)
		return
	var problem: String = await FarmCommands.request(&"move_rover", [false])
	if not is_inside_tree():
		return
	if problem != "":
		_moving = false
		_hud.push_log("TUNNEL MOUTH: " + problem, true)
		return
	_move_granted = true
	_on_rover_place_changed()


## A guest's copy of the farm may come after the host's yes.
func _on_rover_place_changed() -> void:
	if GameState.local_player_id in CoopBeds.in_bed:
		return  # a new depth report would wake the camper
	_check_walker_return()
	if GameState.rover_zone == _zone_id() and GameState.rover_depth != _built_depth and _rover.away_text() == "":
		_rebuild_for_depth()
	elif _move_granted and _rover.away_text() != "":
		_move_granted = false
		SceneSwitcher.go_to(SceneSwitcher.FARM_SCENE)
	elif not _moving:
		_say_if_away()
