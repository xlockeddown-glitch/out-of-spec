class_name WalkAreaScene
extends Node3D
## Builds any WalkArea (slice 320): floor, walls, doors, lever and cache clickables, the
## exit hatch, a HUD with the stamina bar and the area's hazard readouts, and the player's
## walker at Mars gravity (PhobosWalker with MoonGravity.MARS). The logic is WalkAreaState's,
## the farm's lever and loot are GameState's (via FarmCommands). A look is [PLACEHOLDER].
##
## The rover is not touched while this scene is up: whoever opened the area stored its pose
## in ZoneDepth.arrive_at (see `begin`), and the exit swaps back to the area's `exit_scene`.

const SCENE_PATH: String = "res://scenes/walk_area.tscn"
const REACH_M: float = WalkArea.REACH_M
## For a guest whom the host never let into this room.
const SHUT_OUT_TEXT: String = "The host's game did not see you use that door. You are back on the farm."
const SHUT_OUT_HATCH_TEXT: String = "The host's game did not see you use that door. You are back by the hatch."
const TOAST_SECONDS: float = 3.0
## The car's light with its lamps out. [PLACEHOLDER]
const LAMPS_OUT_ENERGY: float = 0.12
## The walker's own lamp in there [PLACEHOLDER]: the car is small, and a cave's lamp would burn out its walls.
const CAR_LAMP_ENERGY: float = 0.7
## A hazard hint is a longer read, so it stays up by its length [PLACEHOLDER], as in the moon hubs.
const TIP_SECONDS_PER_CHAR: float = 0.04
## Vent visit rewards and map unlock [PLACEHOLDER].
const MAP_LEVEL: int = 5
## How fast a walker's speed eases on ice, m/s^2: low, so it slides on [PLACEHOLDER].
const SLICK_ACCEL: float = 3.0
const FLOOR_COLOR := Color(0.55, 0.42, 0.33)
const WALL_COLOR := Color(0.36, 0.28, 0.24)
const DOOR_COLOR := Color(0.55, 0.40, 0.16)
const LEVER_COLOR := Color(0.80, 0.30, 0.20)
const CACHE_COLOR := Color(0.25, 0.60, 0.70)
## Slice 326: the fishing pool's marker colour [PLACEHOLDER].
const POOL_COLOR := Color(0.30, 0.65, 0.95)
## Crawlspace dressing and lighting [PLACEHOLDER].
const HATCH_COLOR := Color(0.70, 0.62, 0.20)
## Slice 324 looks [PLACEHOLDER].
const BREAKER_OFF_COLOR := Color(0.55, 0.20, 0.18)
const BREAKER_ON_COLOR := Color(0.30, 0.80, 0.35)
const KEYPAD_COLOR := Color(0.30, 0.55, 0.85)
const BULKHEAD_COLOR := Color(0.45, 0.45, 0.50)
const LOG_COLOR := Color(0.90, 0.85, 0.55)
const STAIRS_COLOR := Color(0.75, 0.75, 0.80)
const RUBBLE_COLOR := Color(0.40, 0.33, 0.28)
const PROP_COLORS: Dictionary = {
	"bunk": Color(0.45, 0.35, 0.50), "bench": Color(0.70, 0.72, 0.74), "planter": Color(0.30, 0.45, 0.22),
	"console": Color(0.20, 0.25, 0.32), "rubble": Color(0.40, 0.33, 0.28), "crate": Color(0.55, 0.45, 0.30),
}
## Prop sizes, m [PLACEHOLDER]: visual only, they never block.
## Slice 502: the prop each labelled mechanism is drawn with, and how far it is scaled to its old box.
const PIECE_PROPS: Dictionary = {"socket": "breaker", "block": "sled", "valve": "valve", "keypad": "keypad", "note": "log"}
const PIECE_SCALE: Dictionary = {"socket": 0.82, "note": 0.87}
## Where the fan's sign sits on its switch.
const FAN_BADGE_AT := Vector3(0.0, 1.0, -0.10)
const PROP_SIZES: Dictionary = {
	"bunk": Vector3(1.8, 0.7, 0.9), "bench": Vector3(1.6, 0.9, 0.7), "planter": Vector3(1.4, 0.5, 1.4),
	"console": Vector3(1.4, 1.1, 0.6), "rubble": Vector3(1.0, 0.4, 0.8), "crate": Vector3(0.8, 0.8, 0.8),
}
## How long a read log stays on screen, s [PLACEHOLDER].
const LOG_SECONDS: float = 12.0
const PUZZLE_COLOR := Color(0.85, 0.65, 0.25)
const AIR_COLOR := Color(0.40, 0.75, 0.95)
const PLATE_COLOR := Color(0.60, 0.55, 0.50)
const SWITCH_COLOR := Color(0.55, 0.85, 0.45)

## Which area to build; set by `begin` before the swap here.
static var area_id: String = ""
## The saved pose can lag the live rover. A change during the visit wins even
## if the friend who drove has since left.
static var parked_on_entry: Transform3D = Transform3D.IDENTITY
## Slice 324: where the walker starts when it came up or down stairs (else the area's start).
static var arrive_cell: Vector2i = Vector2i(-1, -1)

var area: WalkArea
var ledge: UmbraLedge
var state: WalkAreaState
var walker: PhobosWalker
var _pet_followers: Dictionary = {}
var camera: IsoCamera
var visit: BurrowEndVisit
var stamina := Stamina.new()
var lever_clicks: Dictionary = {}
var cache_clicks: Dictionary = {}
## Slice 502: the props that show a saved state, by id; `puzzle_nodes` holds {"node", "door"}, used once
## the door they work is open.
var lever_nodes: Dictionary[String, Node3D] = {}
var valve_nodes: Dictionary[String, Node3D] = {}
var bulkhead_nodes: Dictionary[String, Node3D] = {}
var puzzle_nodes: Array[Dictionary] = []
var cache_nodes: Dictionary = {}
var _glints: PickupGlint
var _reachable_caches: Array[String] = []
var _reachable_greens: Array[String] = []
var _cache_state: Dictionary = {}
var _caches_checked: bool = false
var _cupboard: AiringCupboardRoom
var _sock_click: Clickable
var _swings: Dictionary[String, MiningEffects] = {}
var deposit_clicks: Dictionary = {}
var door_bodies: Dictionary = {}
var piece_nodes: Dictionary = {}
var piece_clicks: Dictionary = {}
var flood_bodies: Array[StaticBody3D] = []
var keypad: HBoxContainer
var _keypad_piece: Dictionary = {}
var valve_labels: Dictionary = {}
var hatch_click: Clickable
## Slice 324: breaker, bulkhead and log props by id, to show their state.
var breaker_nodes: Dictionary = {}
var bulkhead_labels: Dictionary = {}
var log_nodes: Dictionary = {}
## The keypad whose panel is open, or "".
var keypad_open: String = ""
var keypad_panel: PanelContainer
var keypad_entry: LineEdit
var keypad_digits: Array[Button] = []
var log_panel: PanelContainer
var log_label: Label
var vent_map: VentMap
var mapped: bool = false
var _vents := VentLook.new()
## Slice 322: the puzzle pieces' scene side.
var pieces: WalkAreaPieces
## Player id -> the model a friend in this area is shown with.
var friends: Dictionary = {}
var node_of: Callable = shown_as
var quest_sounds: QuestSounds
## Where scene swaps go; only tests set it.
var change_scene: Callable = Callable()

var _root: Node3D
var _interactions: Dictionary = {}
var _side_door_clicks: Dictionary[String, Clickable] = {}
var _by_side_door: bool = false
var _air: WhiteAir
var _hint: Label
var _readout: Label
var _bar: StaminaBar
var _toast_left: float = 0.0
var _tips: TipReturn = TipReturn.new()
var _busy: bool = false
var _leaving: bool = false
## Slice 333 safety net: how long `_leaving` has been set with no scene swap running, and
## the deck and arrival cell to put back if the way out never started (no softlock).
const LEAVE_STUCK_S: float = 1.5
var _leave_stuck_s: float = 0.0
var _leave_undo: Array = []
var _refresh_s: float = 0.0
var _elevator: ElevatorRoom
var _landing: Clickable
## Slice 539: who can be talked to in this elevator room -> their click boxes, one a figure.
var _elevator_people: Dictionary[String, Array] = {}
var _can_board: bool = false
var _running: bool = false
## Slice 538a: the day, stage and height this screen saw before it asked to doze, for the ride.
var _doze_note: Dictionary = {}
## The note of a night that has ended with the car at the top: its picture waits for a free screen.
var _ride_due: Dictionary = {}
var _riding: bool = false
var _save_warning: String = ""
const HINT_MOVE_M: float = 0.05
const HINT_EVERY_S: float = 0.1
var _hint_cache: Dictionary = {}
var _hint_at: Vector3 = Vector3.INF
var _hint_age: float = 0.0
var _hint_dirty: bool = true
const CaveMeeting: GDScript = preload("res://scripts/world/cave_meeting_view.gd")
var cave_meeting: CaveMeeting
## Somebody to talk to on some days (slice 1054).
var chance_person: ChancePerson
var marbles: DripMarblesView
var cave_jobs: Array[Node3D] = []
## Day index deposits were last refreshed for. Set before the first refresh so the
## first guest_time_shown (guests never get day_started) does not refresh twice.
var _deposit_day: int = -1
var _ripple_pool: MeshInstance3D
var _pool_time: float = 0.0
var _torch: OmniLight3D
var _keep_pose: Transform3D
var _log_left: float = 0.0
var _mats: Dictionary = {}
var _env: Environment
var _cell: Vector2i = Vector2i(-1, -1)
var _lamps_out: bool = false
var _levels_seen: Array[int] = []
## Hazard kinds met here whose first-contact hint (HazardHints) waits for the toast line to be free.
var _tips_due: Array[StringName] = []
var _tips_told: int = 0


## Called by the place that opens an area: remembers which, and the rover's parked pose, which
## the scene it returns to puts the rover back at. Nothing of the rover's own state is touched.
static func begin(for_area: String, rover_pose: Transform3D) -> void:
	area_id = for_area
	arrive_cell = Vector2i(-1, -1)
	SideRooms.clear_arrival()
	FootDoor.on_foot = CoopWalkers.on_foot()
	parked_on_entry = GameState.parked_rover_transform(GameState.TUNNEL_ROVER)
	ZoneDepth.arrive_at = rover_pose
	ZoneDepth.arrive_pending = true
	ZoneDepth.arrive_from = for_area


func _ready() -> void:
	get_viewport().physics_object_picking = true
	area = WalkArea.get_area(area_id)
	if area == null:
		area = WalkArea.get_area(MineCrawl.ID)
	if area.id == UmbraLedge.ID:
		ledge = UmbraLedge.new()
		ledge.open(self)
		return
	add_to_group(&"player_finder")
	state = GameState.walk_area_state(area.id)
	_apply_perks()
	GameState.farm_loaded.connect(_apply_perks)
	GameState.gem_pouch_changed.connect(_apply_perks)
	_build_environment()
	_build_floor_and_walls()
	_build_props()
	_build_walker()
	if area.id == MaybeShed.ID:
		_build_maybe_props()
	if area.id == MaybeYard.ID:
		_build_maybe_yard_props()
	if area.id == BShift.ID:
		_build_b_shift_props()
	if area.id == QuietHouse.ID:
		_build_quiet_house_props()
	if area.id == BurrowEnd.ID:
		_build_burrow_end_props()
	if area.id == SingingCave.ID:
		_build_singing_cave_props()
	if area.id == AiringCupboard.ID:
		_build_airing_cupboard_props()
	if area.id in [WhiteWalk.ID, RelayHut.ID]:
		_build_white_walk_props()
	if UmbraStone.post_of(area.id) > 0:
		_build_umbra_stone_props()
	if area.id == DeepLockers.ID:
		DeepLockersRoom.new().build(self)
	if area.id == WinterGarden.ID:
		_torch.visible = false
		CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
		var garden := WinterGardenRoom.new()
		_root.add_child(garden)
		garden.build(self)
	if area.id == LowerGallery.ID:
		LowerGalleryRoom.new().build(self)
	if area.id == NumberNought.ID:
		_torch.visible = false
		CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
		NumberNoughtRoom.build(self)
	if area.id == CircusTank.ID:
		_torch.visible = false
		CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
		CircusTankRoom.build(self)
	if area.id == AquiferCrawl.ID:
		HairbreadthRoom.build_arch(self)
	if area.id == Hairbreadth.ID:
		_torch.visible = false
		CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
		HairbreadthRoom.build(self)
	if area.id == TowerTop.ID:
		_torch.visible = false
		CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
		TowerTopRoom.build(self)
	if area.id == VallesCrawl.ID:
		NearlyRoom.build_arch(self)
	if area.id == Nearly.ID:
		_torch.visible = false
		CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
		NearlyRoom.build(self)
	if ElevatorRooms.has(area.id):
		_build_elevator_props()
		if area.id == ElevatorRooms.CAR_ID:
			FarmCommands.answered.connect(_bed_answer)
	_build_hud()
	SaveGame.save_failed.connect(_save_failed)
	if area.id == WhiteWalk.ID:
		_air = WhiteAir.new()
		_air.build(self)
	if area.id in [WhiteWalk.ID, RelayHut.ID]:
		GameState.side_changed.connect(refresh)
		refresh()
	_readout.text = readout_text()
	if area.id == MaybeShed.ID and MaybeUI.first_visit():
		_toast("Case board: start here.")
	else:
		_toast(area.title)
	GameState.loadouts_changed.connect(_retag_friends)
	GameState.skill_leveled.connect(_retag_friends.unbind(3))
	GameState.skill_leveled.connect(_on_skill_leveled)
	add_child(BuiltWheels.Watch.new(_toast, _toast))
	CoopSession.player_joined.connect(_retag_friends.unbind(1))
	CoopSession.player_left.connect(_retag_friends.unbind(1))
	if area.id in HandMining.NODES or Meetings.has_room(area.id):
		cave_meeting = CaveMeeting.new()
		add_child(cave_meeting)
	if ChanceTalk.PEOPLE.values().any(func(places: Array) -> bool: return area.id in places):
		chance_person = ChancePerson.new(area.id)
		add_child(chance_person)
	if area.id in DripMarbles.AREAS:
		marbles = DripMarblesView.new()
		add_child(marbles)
	cave_jobs = CaveJobs.build_views(self)
	cave_jobs.append_array(RoomAnimal.build(self))
	cave_jobs.append_array(GreenHats.build(self))
	if CaveFinds.has_place(area.id):
		cave_jobs.append(CaveFindsView.new(self))
	var greens: int = _green_nodes().size()
	if not cache_nodes.is_empty() or _cupboard != null or greens > 0:
		_glints = PickupGlint.new(cache_nodes.size() + 1 + greens, _show_pickups)
		_root.add_child(_glints)
		if not GameState.farm_loaded.is_connected(refresh):
			GameState.farm_loaded.connect(refresh)
	if area.id in HandMining.NODES:
		CoopWalkers.pick_shown.connect(_pick_shown)
		GameState.farm_loaded.connect(_clear_picks)
		CoopSession.lost.connect(_clear_picks)
		CoopSession.session_closed.connect(_clear_picks)
	_bind_deposits()
	_deposit_day = GameClock.get_day_index()
	_refresh_deposits()
	add_child(PlaceSounds.build(self))


## A level changes rates and the visit allowance, never air or stamina already spent.
func _apply_perks() -> void:
	if vent_map != null:
		_update_map_trail()
	stamina.run_mult = GameState.skill_perk("run_drain", GameState.local_player_id)
	stamina.climb_mult = GameState.skill_perk("climb_drain", GameState.local_player_id) * (1.0 - Smithing.share(GameState, GameState.local_player_id, "stamina"))
	stamina.refill_mult = GameState.skill_perk("stamina_refill", GameState.local_player_id)
	state.air_perk = GameState.skill_perk("air_use", GameState.local_player_id)
	state.cold_perk = 1.0 - Smithing.share(GameState, GameState.local_player_id, "cold")
	state.extra_refills = int(GameState.skill_perk("extra_refills", GameState.local_player_id))
	state.lamp_mult = GameState.skill_perk("lamp_reach", GameState.local_player_id) * (1.0 + Smithing.share(GameState, GameState.local_player_id, "light"))
	if _torch != null:
		_update_torch()
	if _readout != null:
		_readout.text = readout_text()


func _update_map_trail() -> void:
	vent_map.trail_scale = GameState.skill_perk("vent_trail", GameState.local_player_id)
	vent_map.queue_redraw()


func _update_torch() -> void:
	_torch.omni_range = WalkAreaState.DARK_TORCH_M if _lamps_out else state.light_reach_m(area.world_to_cell(walker.global_position))


## The farm's level-up line, here too. Deferred, so the toast of the press that earned it does not hide it.
func _on_skill_leveled(player_id: String, skill_id: String, level: int) -> void:
	if player_id == "" or player_id == GameState.local_player_id:
		if skill_id in ["stamina", "climbing", "spelunking", "suit_ops", "navigation"]:
			_apply_perks()
		_toast.call_deferred(GameState.skill_up_text(skill_id, level))


func _exit_tree() -> void:
	if ledge != null:
		return  # MoonWalkers says goodbye.
	_unbind_deposits()
	for change: Signal in [GameState.socks_changed, GameState.farm_loaded]:
		if change.is_connected(refresh):
			change.disconnect(refresh)
	CoopWalkers.leave_area(GameState.local_player_id)
	if _leaving and area.id == ElevatorRooms.LOBBY_ID and area_id == area.id:
		if FarmCommands.guest:
			# The canyon is still the last acknowledged place. Report it again after the swap.
			ZonePresence.forget_acknowledged()
		else:
			CoopWalkers.forget_room(GameState.local_player_id)


func _bind_deposits() -> void:
	if not GameState.workshop_changed.is_connected(_refresh_deposits):
		GameState.workshop_changed.connect(_refresh_deposits)
	if not GameState.walk_areas_changed.is_connected(_on_walk_areas_changed):
		GameState.walk_areas_changed.connect(_on_walk_areas_changed)
	if not GameClock.day_started.is_connected(_on_deposit_day):
		GameClock.day_started.connect(_on_deposit_day)
	if not GameClock.guest_time_shown.is_connected(_on_guest_time_for_deposits):
		GameClock.guest_time_shown.connect(_on_guest_time_for_deposits)


func _unbind_deposits() -> void:
	if GameState.workshop_changed.is_connected(_refresh_deposits):
		GameState.workshop_changed.disconnect(_refresh_deposits)
	if GameState.walk_areas_changed.is_connected(_on_walk_areas_changed):
		GameState.walk_areas_changed.disconnect(_on_walk_areas_changed)
	if GameClock.day_started.is_connected(_on_deposit_day):
		GameClock.day_started.disconnect(_on_deposit_day)
	if GameClock.guest_time_shown.is_connected(_on_guest_time_for_deposits):
		GameClock.guest_time_shown.disconnect(_on_guest_time_for_deposits)


func _on_deposit_day(day: int) -> void:
	# Empty rooms sleep until the host or the guest clock shows another day.
	if cave_meeting != null and cave_meeting.meeting.is_empty():
		cave_meeting.layout()
	if marbles != null:
		marbles.layout()
	for view: Node3D in cave_jobs:
		view.layout()
	_deposit_day = day
	_refresh_deposits()


func _on_guest_time_for_deposits() -> void:
	var day := GameClock.get_day_index()
	if day != _deposit_day:
		_on_deposit_day(day)


func _on_walk_areas_changed(changed_id: String) -> void:
	if changed_id == area.id and is_inside_tree():
		refresh()
		if marbles != null:
			marbles.layout()
		for view: Node3D in cave_jobs:
			view.layout()


func _refresh_deposits() -> void:
	if is_inside_tree():
		refresh()


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	var effect: MiningEffects = _swings.get(GameState.local_player_id)
	if is_instance_valid(effect) and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"interact")
			or event.is_action_pressed(&"ui_accept") or (event is InputEventMouseButton and event.pressed)) and effect.skip():
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"swap_scene"):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if keypad_open != "" and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close_keypad()
		return
	if event.is_action_pressed(&"interact") and not RoverController.input_blocked and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		use_nearest()


func _process(delta: float) -> void:
	if ledge != null:
		ledge.tick(delta)
		return
	if _ripple_pool != null and not GameSettings.reduced_effects():
		_pool_time += delta
		_ripple_pool.set_blend_shape_value(0, 0.5 + 0.5 * sin(_pool_time))
	_watch_leave(delta)
	if CoopWalkers.is_shut_out() and not _leaving:
		_leave_outside(true)
	if _elevator != null:
		_update_elevator(delta)
	if area.id == ElevatorRooms.CAR_ID:
		_watch_doze()
	_refresh_s += delta
	if _refresh_s >= 0.5:
		_refresh_s = 0.0
		_hint_dirty = true
		refresh()
	tick_hazards(delta)
	_close_keypad_if_away()
	pieces.tick(delta)
	track_cell()
	_bar.set_stamina(stamina)
	_readout.text = readout_text()
	if not _by_side_door and (_elevator == null or not _leaving):  # the host judges a door by the last pose
		CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, walker.model.speed_mps)
	_show_friends(delta)
	_update_torch()
	if _log_left > 0.0:
		_log_left -= delta
		if _log_left <= 0.0:
			log_panel.visible = false
	var targets := friends.duplicate()
	targets[GameState.local_player_id] = walker
	PetFollower.sync(self, _pet_followers, targets, area, delta)
	StormCloud.in_room(self, targets, delta)
	_update_hint(delta)


func _update_hint(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left > 0.0:
			return
	var target: Dictionary = _hint_target(delta)
	var hovered: Clickable = Clickable.hovered
	if not target.is_empty():
		_hint.text = target["hint"]
	elif is_instance_valid(hovered) and hovered.is_inside_tree() and hovered.hint != "" and _dist(hovered.global_position) <= REACH_M:
		_hint.text = hovered.hint
	else:
		_hint.text = "[%s] use   [%s] run" % [Controls.prompt(&"interact"), Controls.prompt(&"walk_run")]


## nearest_target for the bottom hint, recomputed only when the walker moved more than
## HINT_MOVE_M, every HINT_EVERY_S, or after an interaction or refresh (`_hint_dirty`).
func _hint_target(delta: float) -> Dictionary:
	_hint_age += delta
	var at: Vector3 = walker.global_position
	if _hint_dirty or _hint_age >= HINT_EVERY_S or at.distance_to(_hint_at) > HINT_MOVE_M:
		_hint_dirty = false
		_hint_age = 0.0
		_hint_at = at
		_hint_cache = nearest_target()
	return _hint_cache


## The hazard clocks one tick: each does something only where the area has it.
func tick_hazards(delta: float) -> void:
	if _leaving:  # one "Out of air" toast, not one a frame until the scene swaps
		return
	var cell: Vector2i = area.world_to_cell(walker.global_position)
	state.tick_clock(delta)
	_meet_hazards(cell)
	_tell_tips()
	state.air_use_mult = MealBuffs.factor(MealBuffs.SUIT_AIR, GameState.local_player_id)
	# A talk costs no air and no warmth.
	var talking := get_tree().get_first_node_in_group(ConversationUI.GROUP) != null
	if not talking:
		state.tick_air_at(delta, cell)
	if vent_map != null and vent_map.visit(cell) and vent_map.visited.size() % WalkAreaXp.EXPLORE_CELLS == 0 \
			and not CoopSession.is_guest() and WalkAreaXp.host_explored(area.id, vent_map.visited.size(), GameClock.get_day_index()):
		_xp_for("explored")
	if not area.blast.is_empty():
		_vents.phase(state.blast_phase())
		if state.blast_hits(cell):
			walker.global_position = area.cell_to_world(area.blast.reset)
			walker.velocity = Vector3.ZERO
			_toast("Vent blast! Blown back out of the corridor.")
			_meet(&"crawl_blast")
	if not talking:
		state.tick_cold(delta)
	if state.air_out():
		_toast("Out of air. You climb back up.")
		leave()
	elif state.cold_out():
		_toast("Too cold. You climb back up.")
		leave()
	elif state.is_fall(area.world_to_cell(walker.global_position)):
		walker.global_position = area.cell_to_world(area.spawn_cell)
		walker.velocity = Vector3.ZERO
		# Reset the walk baseline now, before the model reports its last running speed.
		CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
		_toast("You fell and landed back at the start.")


## The area's own hazards, met on the way in; thin air in patches is met in a patch.
func _meet_hazards(cell: Vector2i) -> void:
	if area.has_hazard("air") and (area.thin_air.is_empty() or area.thin_air.has(cell)):
		_meet(&"crawl_air")
	if area.has_hazard("cold"):
		_meet(&"crawl_cold")
	if area.has_hazard("falls"):
		_meet(&"crawl_fall")


func _meet(kind: StringName) -> void:
	if not kind in _tips_due:
		_tips_due.append(kind)


## Shows the next hint this player has not been told, once no other toast is up. A told kind
## stays in the list, so it is asked for once a visit.
func _tell_tips() -> void:
	if _toast_left <= 0.0:
		var back: String = _tips.due()  # a toast cut a hint short: it comes back once
		if back != "":
			_toast(back)
			_toast_left = maxf(TOAST_SECONDS, back.length() * TIP_SECONDS_PER_CHAR)
	while _toast_left <= 0.0 and _tips_told < _tips_due.size():
		var tip: String = HazardHints.tell(_tips_due[_tips_told], GameState.local_player_id)
		_tips_told += 1
		if tip != "":
			_toast(tip)
			_toast_left = maxf(TOAST_SECONDS, tip.length() * TIP_SECONDS_PER_CHAR)
			_tips.shown(tip)


func readout_text() -> String:
	var parts: Array[String] = []
	if area.has_hazard("air"):
		parts.append("AIR %d s" % ceili(state.air_left_s()))
	if area.thin_air.has(area.world_to_cell(walker.global_position)):
		parts.append("THIN AIR")
	if area.has_hazard("cold"):
		parts.append("COLD %d s" % ceili(state.cold_left_s()))
	if area.has_hazard("air") and not area.refills.is_empty():
		parts.append("REFILLS %d" % state.refills_left())
	if area.has_hazard("dark") or not area.dark_cells.is_empty() and area.is_dark_cell(area.world_to_cell(walker.global_position)):
		parts.append("DARK")
	if area.has_hazard("falls"):
		parts.append("LEDGES")
	if area.log_set != "":
		var counts: Array[int] = GameState.walk_logs_count(area.log_set)
		parts.append("LOGS %d/%d" % [counts[0], counts[1]])
	if state.carrying:
		parts.append("CARRYING HEATER")
	var level: int = area.level_of(area.world_to_cell(walker.global_position))
	if level >= 0:
		parts.append(str(area.levels[level]["name"]))
	return "   ".join(parts)


## Re-reads the saved lever and cache state (it can change through the host) and shows it.
# Slice 343: the host sends a guest each changed area at once (CoopSync walk_area), and the scene
# refreshes on GameState.walk_areas_changed as well as every 0.5 s.
func refresh() -> void:
	_hint_dirty = true
	if _elevator != null:
		_update_elevator(0.0)
	state = _merged(GameState.walk_area_state(area.id))
	if _cupboard != null:
		_cupboard.props.laundry(GameState)
		var original: Clickable = _interactions["cupboard:sock"][1]
		original.enabled = "striped" not in GameState.odd_socks.found
		original.collision_layer = 8 if original.enabled else 0
		_sock_click.enabled = AiringCupboard.slot(GameState) >= 0
		_sock_click.collision_layer = 8 if _sock_click.enabled else 0
		_sock_click.position = _cupboard.props.drop_at
	for door_id: String in door_bodies:
		var open: bool = state.door_open(door_id)
		var body: Node3D = door_bodies[door_id]
		body.visible = not open
		for child: Node in body.get_children():
			if child is CollisionShape3D:
				(child as CollisionShape3D).disabled = open
	for body: StaticBody3D in flood_bodies:
		body.visible = not state.door_open(area.flood_gate)
		body.collision_layer = 1 if body.visible else 0
	for piece_id: String in piece_nodes:
		var piece := area.piece_in(piece_id)
		var at := area.cell_to_world(state.piece_cell(piece))
		piece_nodes[piece_id].position = at
		CaveProps.set_state(piece_nodes[piece_id], _piece_done(piece))
		piece_clicks[piece_id].position = at + Vector3.UP
	for cache_id: String in cache_nodes:
		var gone: bool = state.is_looted(cache_id)
		(cache_nodes[cache_id] as Node3D).visible = not gone
		var click: Clickable = cache_clicks[cache_id]
		click.enabled = not gone
		click.collision_layer = 0 if gone else 8
	for lever_id: String in lever_nodes:
		CaveProps.set_state(lever_nodes[lever_id], float(lever_id in state.levers))
	for puzzle: Dictionary in puzzle_nodes:
		CaveProps.set_state(puzzle["node"], float(state.door_open(str(puzzle["door"]))))
	for breaker_id: String in breaker_nodes:
		var on: bool = state.is_thrown(breaker_id)
		CaveProps.set_state(breaker_nodes[breaker_id], float(on))
		(breaker_nodes[breaker_id] as MeshInstance3D).material_override = _mat(BREAKER_ON_COLOR if on else BREAKER_OFF_COLOR)
	for bulkhead_id: String in bulkhead_labels:
		var presses: int = int(area.bulkhead_in(bulkhead_id)["presses"])
		var label: Label3D = bulkhead_labels[bulkhead_id]
		var heaved: float = 1.0 if state.bulkhead_open(bulkhead_id) else float(state.presses_on(bulkhead_id)) / presses
		CaveProps.set_state(bulkhead_nodes[bulkhead_id], heaved)
		label.text = "BULKHEAD: OPEN" if state.bulkhead_open(bulkhead_id) else "JAMMED %d/%d" % [state.presses_on(bulkhead_id), presses]
	for log_id: String in log_nodes:
		var read: bool = log_id in state.logs
		CaveProps.set_state(log_nodes[log_id], float(read))
		(log_nodes[log_id] as MeshInstance3D).material_override = _mat(LOG_COLOR.darkened(0.5) if read else LOG_COLOR)
	var day := floori(GameClock.elapsed_days)
	for node: Dictionary in area.nodes:
		var click: Clickable = deposit_clicks[node.id]
		click.enabled = HandMining.available(state, node, day)
		click.collision_layer = 8 if click.enabled else 0
		click.visible = click.enabled
		if node.kind == "green":
			click.visible = state.powered(node.breaker)
			click.get_node("Plant").visible = click.enabled
			click.get_node("Sprout").visible = not click.enabled
		else:
			MiningEffects.mark(click, click.enabled and MiningBar.special(GameState.world_seed, day, node), node)
	if pieces != null:
		pieces.refresh()
	for door_id: String in _side_door_clicks:
		var entry: Dictionary = SideRooms.door(door_id)
		var open: bool = not entry.is_empty() and SideRooms.is_open_from(entry, area.id, GameState)
		var click: Clickable = _side_door_clicks[door_id]
		if door_id == RelayHut.DOOR and area.id == WhiteWalk.ID:
			click.hint = "%s: press %s." % [WhiteWalk.line("into"), Controls.prompt(&"interact")] if open else WhiteWalk.shut_line(GameState)
			open = true # The unseen door can still answer a click.
		if door_id == WinterGarden.DOOR and area.id == QuietHouse.ID:
			click.hint = WatchesQuest.key_hint("enter") if open else WatchesQuest.line("frozen")
			open = not BedsCase.is_night(GameState.quiet_state)  # Frosted glass can be examined in the lounge.
		click.enabled = open
		click.visible = open
		click.collision_layer = 8 if open else 0
		if door_id == DeepLockers.LADDER and area.id == BShift.ID and not open:
			click.enabled = true
			click.visible = true
			click.collision_layer = 8
			click.hint = DeepLockers.line("locked")
		elif door_id == DeepLockers.LADDER and area.id == BShift.ID:
			click.hint = "%s: press %s." % [DeepLockers.line("down"), Controls.prompt(&"interact")]
	_refresh_valves()
	if _glints != null:
		# The half-second refresh usually has exactly the same doors and loot.
		# A breaker thrown in another room opens doors here without touching this room's save.
		var saved: Dictionary = {"saved": GameState.walk_areas.get(area.id, {}), "linked": state.linked}
		if (not cache_nodes.is_empty() or not _green_nodes().is_empty()) and (not _caches_checked or saved != _cache_state):
			_caches_checked = true
			_cache_state = saved.duplicate(true)
			_reachable_caches.clear()
			_reachable_greens.clear()
			var cells := state.reachable(area.spawn_cell)
			for cache: Dictionary in area.caches:
				if not state.is_looted(cache.id) and cells.has(cache.cell):
					_reachable_caches.append(cache.id)
			for node: Dictionary in _green_nodes():
				if cells.has(node.cell):
					_reachable_greens.append(node.id)
		_glints.refresh()


func _show_pickups(signs: PickupGlint) -> void:
	if _leaving or _asleep_in_car():
		return
	var foot := Vector2(walker.global_position.x, walker.global_position.z)
	var chosen: String = _hint_target(0.0).get("pickup", "")
	for id: String in _reachable_caches:
		signs.mark(area.cell_to_world(area.cache_in(id).cell), foot, chosen == "cache:" + id)
	for id: String in _reachable_greens:
		var click: Clickable = deposit_clicks[id]
		if click.enabled and HandMining.problem(GameState, area.node_in(id), GameState.local_player_id) == "":
			signs.mark(area.cell_to_world(area.node_in(id).cell), foot, chosen == "deposit:" + id)
	if _sock_click != null and _sock_click.enabled and AiringCupboard.is_open(GameState):
		var slot := AiringCupboard.slot(GameState)
		if slot >= 0:
			signs.mark(area.cell_to_world(AiringCupboard.SLOTS[slot]), foot, chosen == "sock")


func _green_nodes() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for node: Dictionary in area.nodes:
		if node.kind == "green":
			found.append(node)
	return found


## The hazard clocks are this visit's; the lever and loot are the farm's.
func _merged(fresh: WalkAreaState) -> WalkAreaState:
	state.copy_visit_to(fresh)
	return fresh


## E: the nearest thing in reach (closes a read log first).
func use_nearest() -> void:
	if log_panel != null and log_panel.visible:
		log_panel.visible = false
		_log_left = 0.0
		return
	var target: Dictionary = nearest_target()
	_hint_dirty = true
	if not target.is_empty():
		target["call"].call()


func nearest_target() -> Dictionary:
	if ledge != null and ledge.staff.enabled and UmbraWidest.at_staff(walker.global_position):
		return {"call": ledge.raise_staff, "hint": ledge.staff.hint}
	if _asleep_in_car():
		return {"call": _get_up_from_car, "hint": _asleep_line()}
	var best: String = ""
	var best_d: float = REACH_M
	for target: Array in area.targets():
		if target[0] == "cupboard" and not _interactions["cupboard:" + target[1]][1].enabled:
			continue
		if target[0] == "circus" and not _interactions["circus:" + target[1]][1].enabled:
			continue
		if target[0] == DeepLockers.ID and not _interactions[area.id + ":" + target[1]][1].enabled:
			continue
		if area.id == QuietHouse.ID and target[0] == "watches" and BedsCase.is_night(GameState.quiet_state):
			continue
		if target[0] == "cache" and state.is_looted(target[1]):
			continue
		# Ansel's trunk (slice 538b) has a place in the room before it stands there.
		if target[0] == "elevator" and target[1] == ElevatorLasts.TRUNK and not ElevatorLasts.lasts(GameState.elevator_state):
			continue
		var at: Vector3 = area.cell_to_world(target[2])
		if target[0] == BShift.ID:
			var station: Clickable = _interactions["b_shift:" + target[1]][1]
			if not station.enabled:  # Wendell at the fan's switch, or the pipe before Juniper asks.
				continue
			at = station.position
		var d: float = _dist(at)
		if d <= best_d:
			best_d = d
			best = target[0] + ":" + target[1]
	for piece: Dictionary in area.pieces:
		if not piece_nodes.has(piece.get("id", "")):
			continue
		var d := _dist(area.cell_to_world(state.piece_cell(piece)))
		if d <= best_d:
			best_d = d
			best = "piece:" + str(piece.id)
	for cell: Vector2i in area.air_refills:
		var d: float = _dist(area.cell_to_world(cell))
		if d <= best_d:
			best_d = d
			best = "air:%s" % cell
	var nearby_pool: String = ""
	var pool_d := INF
	for pool: Dictionary in area.fishing_spots:
		if pool.id in Fishing.LOCAL_POOLS:
			var d := _dist(area.cell_to_world(pool.cell))
			if d <= REACH_M and d < pool_d:
				nearby_pool = "fish:" + str(pool.id)
				pool_d = d
			continue
		var d: float = _dist(area.cell_to_world(pool["cell"]))
		if d <= best_d:
			best_d = d
			best = "fish:" + str(pool["id"])
	if vent_map != null and not mapped:
		for piece: Dictionary in area.pieces:
			if piece.kind == "map":
				var d: float = _dist(area.cell_to_world(piece.cell))
				if d <= best_d:
					best_d = d
					best = "map:" + str(piece.id)
	for piece: Dictionary in pieces.usable():
		var d: float = _dist(area.cell_to_world(piece["cell"]))
		if d <= best_d:
			best_d = d
			best = "mechanism:" + str(piece["id"])
	for piece: Array in _puzzle_pieces():
		var d2: float = _dist(piece[0])
		if d2 <= best_d:
			best_d = d2
			best = piece[1]
	# In a story room even the far edge of a quest prompt belongs to the quest.
	var deposit := ""
	var nearest := best_d
	for node: Dictionary in area.nodes:
		if HandMining.available(state, node, floori(GameClock.elapsed_days)):
			var distance := _dist(area.cell_to_world(node.cell))
			if distance <= nearest:
				nearest = distance
				deposit = "deposit:" + str(node.id)
	if (area.hub_place != "" or area.id == Hairbreadth.ID) and deposit != "":
		best = deposit
		best_d = nearest
	for door_id: String in _side_door_clicks:
		var click: Clickable = _side_door_clicks[door_id]
		if not click.enabled:
			continue
		var end: Dictionary = SideRooms.end_in(SideRooms.door(door_id), area.id)
		if end.is_empty():
			continue
		var d: float = _dist(area.cell_to_world(end["cell"]))
		if d <= best_d:
			best_d = d
			best = "door:" + door_id
	if area.has_exit():
		var hatch_d: float = _dist(area.cell_to_world(area.hatch_cell))
		if hatch_d <= best_d:
			best_d = hatch_d
			best = "hatch"
	if area.id == WhiteWalk.ID and GameState.side_state[SupperQuest.ID].stage in SupperQuest.WALK and best != "door:" + WhiteWalk.DOOR:
		return {"call": _look_for_light, "hint": "[%s] %s" % [Controls.prompt(&"interact"), SupperQuest.line("look")]}
	if best == "relay_hut:table" and GameState.side_state[SupperQuest.ID].stage == "arrived":
		return {"call": _supper.bind("table"), "hint": "[%s] %s" % [Controls.prompt(&"interact"), SupperQuest.line("sit")]}
	if best == "" and deposit != "":
		best = deposit
		best_d = nearest
	if best == "" and _cupboard != null:
		var slot := AiringCupboard.slot(GameState)
		if slot >= 0 and _dist(area.cell_to_world(AiringCupboard.SLOTS[slot])) <= REACH_M:
			return {"pickup": "sock", "call": _pick_sock.bind(slot), "hint": "[%s] %s" % [Controls.prompt(&"interact"), AiringCupboard.line("pickup")]}
	var job := CaveJobs.prompt_target(cave_jobs)
	var job_d := INF if job.is_empty() else _dist(job.at)
	if chance_person != null:
		var person := chance_person.target()
		var other_d := minf(best_d, minf(job_d, pool_d))
		if cave_meeting != null and not cave_meeting.target().is_empty():
			other_d = minf(other_d, _dist(cave_meeting.position))
		if marbles != null and not marbles.target().is_empty():
			other_d = minf(other_d, _dist(marbles.position))
		if not person.is_empty() and _dist(chance_person.position) < other_d:
			return person
	if best == "":
		var meeting: Dictionary = cave_meeting.target() if cave_meeting != null and cave_meeting.is_processing() else {}
		# The book only borrows E where no station or door can use it, and nothing else that is used is nearer.
		var dial := _dial_within(minf(job_d, _nearest_other(pool_d, meeting)))
		if not dial.is_empty():
			return dial
		if nearby_pool == "" and meeting.is_empty() and echo_near() and not RoverController.input_blocked and not PlaytestNotes.is_typing():
			return {"call": _shout, "hint": "[%s] Shout into the hole" % Controls.prompt(&"interact")}
		if nearby_pool == "" and meeting.is_empty() and marbles != null:
			var marble_target := marbles.target()
			if not marble_target.is_empty():
				# A covered find lies there all day and has more floor of its own, so the bowl goes before it.
				var is_find: bool = cave_jobs.any(func(one: Node3D) -> bool: return one is CaveFindsView and one.target().get("at") == job.get("at"))
				return job if job_d < _dist(marbles.position) and not is_find else marble_target
		var meeting_d := INF if meeting.is_empty() else _dist(cave_meeting.position)
		if job_d < minf(pool_d, meeting_d):
			return job
		if nearby_pool == "" or (not meeting.is_empty() and (job.is_empty() or meeting_d <= pool_d)):
			return meeting
		best = nearby_pool
		best_d = pool_d
	elif cave_jobs.any(func(one: Node3D) -> bool: return not one is CaveFindsView) and (best.begins_with("deposit:") or best.begins_with("fish:")):
		if pool_d < best_d:
			best = nearby_pool
			best_d = pool_d
		if cave_meeting != null and cave_meeting.is_processing():
			var meeting := cave_meeting.target()
			if not meeting.is_empty() and _dist(cave_meeting.position) < minf(best_d, job_d):
				return meeting
	if job_d < best_d:
		var dial := _dial_within(job_d)
		return job if dial.is_empty() else dial
	var interaction: Variant = _interactions.get(best)
	if not interaction is Array:
		return {}
	var click: Variant = interaction[1]
	var hint: String = (click as Clickable).hint if is_instance_valid(click) else ""
	if best.begins_with("fish:") and not GameState.fishing_poles.has(GameState.local_player_id):
		hint = Fishing.NEED_POLE
	if hint == "":
		hint = "[%s] use" % Controls.prompt(&"interact")
	return {"call": interaction[0], "hint": hint, "pickup": best if best.begins_with("cache:") or best.trim_prefix("deposit:") in _reachable_greens else ""}


## This area's daily dial, when it can be read and is in reach and no farther away than `limit_m`.
func _dial_within(limit_m: float) -> Dictionary:
	var id: String = DailyDials.PLACES.get(area.id, "")
	if id == "" or _dist(DailyDials.SPOTS[id]) > minf(REACH_M, limit_m) or not DailyDials.is_open(GameState, id):
		return {}
	return {"call": DailyDialUI.open_for.bind(self, id), "hint": "[%s] %s" % [Controls.prompt(&"interact"), DailyDials.row(id).prompt]}


## How far the nearest pool, meeting or marble game is that the key works on from here.
func _nearest_other(pool_d: float, meeting: Dictionary) -> float:
	var near := pool_d
	if not meeting.is_empty():
		near = minf(near, _dist(cave_meeting.position))
	return near if marbles == null or marbles.target().is_empty() else minf(near, _dist(marbles.position))


func echo_near() -> bool:
	return area.id == LavaCrawl.ID and not _leaving and walker != null and EchoHoles.near(walker.global_position)


func _shout() -> void:
	if echo_near() and not RoverController.input_blocked and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree()):
		get_node("UI").add_child(EchoChartUI.new(self))


## Slice 326: E at a pool opens the fishing panel (the level gate answers in it).
func _fish_at(spot_id: String) -> void:
	var why: String = Fishing.cast_reason(spot_id)
	if why != "":
		_toast(why)
		return
	var ui_layer: Node = get_node_or_null("UI")
	FishingUI.open_fishing(ui_layer if ui_layer != null else self, spot_id)  # the panel is a Control: in the UI layer, not under the Node3D


func _refill(tank: Vector2i) -> void:
	if state.air_used_s > 0.0:
		_xp_for_aid(WalkAreaXp.tank_id(tank))
	state.refill_air()
	_toast("Suit air topped up.")


func _reveal_map(pickup: bool = true) -> void:
	if vent_map == null or (mapped and pickup):  # a second pick-up pays nothing; a redraw still runs
		return
	mapped = true
	vent_map.mapped = true
	vent_map.queue_redraw()
	if pickup:
		_xp_for_aid(WalkAreaXp.VENT_MAP)
		_toast("Vent map revealed.")


func _dist(at: Vector3) -> float:
	var here := Vector2(walker.global_position.x, walker.global_position.z)
	var target := Vector2(at.x, at.z)
	if ledge != null:
		# The only target on the shelf is a cord between three posts.
		var span := UmbraLedge.SHELF_STEP * 2
		target = Geometry2D.get_closest_point_to_segment(here, target, target + Vector2(span.x, span.z))
	return here.distance_to(target)


func _near(at: Vector3) -> bool:
	if _dist(at) <= REACH_M:
		return true
	_toast("Too far.")
	return false


func _on_lever(lever_id: String) -> void:
	var lever: Dictionary = area.lever_in(lever_id)
	if _busy or lever.is_empty() or not _near(area.cell_to_world(lever["cell"])):
		return
	_busy = true
	var problem: Variant = await FarmCommands.request(&"pull_walk_lever", [area.id, lever_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) == "" and _is_fan(lever.door):
		_toast("Fan shut off.")
		return
	_toast(str(problem) if str(problem) != "" else "A door grinds open somewhere.")


func _on_cache(cache_id: String) -> void:
	var cache: Dictionary = area.cache_in(cache_id)
	if _busy or cache.is_empty() or not _near(area.cell_to_world(cache["cell"])):
		return
	_busy = true
	var problem: Variant = await FarmCommands.request(&"loot_walk_cache", [area.id, cache_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) != "":
		_toast(str(problem))
	elif cache.reward.has("pickup"):
		_toast("Spare breaker collected.")
	else:
		var found: String = WalkPuzzles.reward_text(cache["reward"])
		_toast(found)
		_toast_left = maxf(TOAST_SECONDS, found.length() * TIP_SECONDS_PER_CHAR)  # up to ten parts to read


func _pick_shown(who: String, room: String, deposit: String, phase: String, mode: int) -> void:
	if area.id != room or not deposit_clicks.has(deposit):
		return
	if is_instance_valid(_swings.get(who)):
		_swings[who].stop()
	if phase == "":
		return
	if who != GameState.local_player_id and not friends.has(who) and CoopWalkers.is_in_area(who, room):
		_show_friend(who, CoopWalkers.in_area[who].pose, 0)
	var miner: WalkerModel = walker.model if who == GameState.local_player_id else friends.get(who)
	if not is_instance_valid(miner):
		return
	var row: Dictionary = area.node_in(deposit)
	var effect := MiningEffects.new()
	_swings[who] = effect
	effect.tree_exiting.connect(func() -> void:
		if _swings.get(who) == effect:
			_swings.erase(who))
	_root.add_child(effect)
	effect.begin(miner, phase, row.kind, area.cell_to_world(row.cell), mode)


func _clear_picks() -> void:
	for who: String in _swings:
		if is_instance_valid(_swings[who]):
			_swings[who].stop()
	_swings.clear()


func _on_deposit(node: Dictionary) -> void:
	if _busy or not _near(area.cell_to_world(node.cell)):
		return
	_busy = true
	if node.kind != "green":
		var page := MiningUI.new()
		$UI.add_child(page)
		page.knock.connect(($PlaceSounds as PlaceSounds).ask.bind(&"chip"))
		page.done.connect(func(words: String) -> void:
			_busy = false
			if words != "":
				_toast(words))
		page.start(self, node)
		return
	var problem: Variant = await FarmCommands.request(&"walk_mine_node", [area.id, node.id])
	_busy = false
	refresh()
	_toast(str(problem) if problem != "" else "Collected %d %s." % [int(node.count), FabRules.material_name(node.reward)])


func _on_piece(piece: Dictionary) -> void:
	if _busy or not _near(area.cell_to_world(state.piece_cell(piece))):
		return
	if piece.kind == "note":
		_toast(piece.text)
	elif piece.kind == "keypad" and not state.door_open(piece.door):
		_open_keypad(piece)
	else:
		_submit_piece(piece, "")


func _open_keypad(piece: Dictionary) -> void:
	if is_instance_valid(keypad):
		return
	keypad = HBoxContainer.new()
	$UI.add_child(keypad)
	keypad.position = Vector2(16, 96)
	var digits: Array[Button] = []
	for index: int in 3:
		var digit := Button.new()
		digit.text = "0"
		keypad.add_child(digit)
		digits.append(digit)
		digit.pressed.connect(func() -> void: digit.text = str((int(digit.text) + 1) % 10))
	var enter := Button.new()
	enter.text = "Enter"
	keypad.add_child(enter)
	enter.pressed.connect(func() -> void:
		keypad.queue_free()
		_submit_piece(piece, digits[0].text + digits[1].text + digits[2].text))
	var cancel := Button.new()
	cancel.text = "Cancel"
	keypad.add_child(cancel)
	cancel.pressed.connect(keypad.queue_free)
	_keypad_piece = piece
	digits[0].grab_focus()


## Esc closes the keypad (so does walking out of its reach).
func _close_keypad_if_away() -> void:
	if not is_instance_valid(keypad) or keypad.is_queued_for_deletion():
		return
	if (not PlaytestNotes.is_typing() and Input.is_action_just_pressed(&"ui_cancel")) or _dist(area.cell_to_world(state.piece_cell(_keypad_piece))) > REACH_M:
		keypad.queue_free()


func _submit_piece(piece: Dictionary, value: String) -> void:
	if _busy or not _near(area.cell_to_world(state.piece_cell(piece))):
		return
	_busy = true
	var reply: Variant = await FarmCommands.request(&"use_walk_piece", [area.id, piece.id, value])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(reply) != "":
		_toast(str(reply))
	elif state.door_open(piece.door):
		_toast("Hall drained." if piece.kind == "valve" else "Door open.")
	else:
		_toast("Pressure rising." if piece.kind == "valve" else "The sled moves along its track.")


# --- Slice 324: breakers, keypads, bulkheads, logs, stairs. ----------------------

func _on_breaker(breaker_id: String) -> void:
	var breaker: Dictionary = area.breaker_in(breaker_id)
	if _busy or breaker.is_empty() or not _near(area.cell_to_world(breaker["cell"])):
		return
	_busy = true
	var problem: Variant = await FarmCommands.request(&"throw_walk_breaker", [area.id, breaker_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	_toast(str(problem) if str(problem) != "" else "The breaker holds. Power hums back into the %s." % breaker_id)


func _on_keypad(keypad_id: String) -> void:
	var pad: Dictionary = area.keypad_in(keypad_id)
	if _busy or pad.is_empty() or not _near(area.cell_to_world(pad["cell"])):
		return
	if keypad_id in state.keypads:
		_toast("The door is already open.")
	elif not state.powered(str(pad.get("breaker", ""))):
		_toast("The keypad is dead. No power.")
	else:
		open_keypad(keypad_id)


func open_keypad(keypad_id: String) -> void:
	keypad_open = keypad_id
	keypad_entry.text = ""
	keypad_panel.visible = true
	# Keys type the code; a pad presses the digits.
	(keypad_digits[0] if Controls.using_pad() else keypad_entry).grab_focus()


func close_keypad() -> void:
	keypad_open = ""
	keypad_panel.visible = false


## The host checks the code; the code itself is only in the logs.
func submit_code(code: String) -> void:
	if _busy or keypad_open == "":
		return
	var keypad_id: String = keypad_open
	_busy = true
	var problem: Variant = await FarmCommands.request(&"enter_walk_keypad", [area.id, keypad_id, code])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) == "":
		close_keypad()
		_toast("The keypad chirps. The door unlocks.")
	else:
		keypad_entry.text = ""
		_toast(str(problem))


func _on_bulkhead(bulkhead_id: String) -> void:
	var bulkhead: Dictionary = area.bulkhead_in(bulkhead_id)
	if _busy or bulkhead.is_empty() or not _near(area.cell_to_world(bulkhead["cell"])):
		return
	_busy = true
	var problem: Variant = await FarmCommands.request(&"pry_walk_bulkhead", [area.id, bulkhead_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) != "":
		_toast(str(problem))
	elif state.bulkhead_open(bulkhead_id):
		_toast("The bulkhead grinds open and stays open.")
	else:
		_toast("The bulkhead shifts a little (%d/%d)." % [state.presses_on(bulkhead_id), int(bulkhead["presses"])])


func _on_log(log_id: String) -> void:
	var entry: Dictionary = area.log_in(log_id)
	if _busy or entry.is_empty() or not _near(area.cell_to_world(entry["cell"])):
		return
	if not state.log_readable(log_id):
		_toast("The terminal is dark. No power.")
		return
	var first: bool = not log_id in state.logs
	if not first:
		# Already collected: read it again here, no trip to the host (which would refuse it).
		show_log(log_id)
		return
	_busy = true
	var problem: Variant = await FarmCommands.request(&"read_walk_log", [area.id, log_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) != "":
		_toast(str(problem))  # a refused read shows no text
		return
	show_log(log_id)
	if first:
		var counts: Array[int] = GameState.walk_logs_count(area.log_set)
		_toast("Log collected (%d/%d)." % [counts[0], counts[1]] if area.log_set != "" else "Log collected.")


## The log's text on screen (anyone near a readable log may read it again).
func show_log(log_id: String) -> void:
	var entry: Dictionary = ColonyRuin.log_entry(log_id)
	log_label.text = "%s\n\n%s" % [str(entry.get("title", log_id)).to_upper(), str(entry.get("text", "(unreadable)"))]
	log_panel.visible = true
	_log_left = LOG_SECONDS


func _on_stairs(stair_id: String) -> void:
	if _asleep_in_car():
		_toast(_asleep_line())
		return
	var stair: Dictionary = area.stair_in(stair_id)
	if stair.is_empty() or not _near(area.cell_to_world(stair["cell"])):
		return
	use_stairs(stair_id)


## Up or down: the same scene on the other floor, landing at the stair's cell. The rover's
## pose (ZoneDepth.arrive_at) is left as `begin` set it, for the real exit later.
func use_stairs(stair_id: String) -> void:
	if _asleep_in_car() or _leaving or (not change_scene.is_valid() and SceneSwitcher.is_busy()):
		return
	var stair: Dictionary = {}
	if ElevatorRooms.has(area.id):
		for way: Dictionary in ElevatorCar.ways(GameState.elevator_state, area.id, GameClock.elapsed_days):
			if way.id == stair_id:
				stair = way
				break
		if stair.is_empty():
			_toast(ElevatorCar.line("moving" if area.id == ElevatorRooms.CAR_ID else "gone"))
			return
		# Send the departure before the fade. The car can leave during the swap.
		CoopWalkers.leave_area(GameState.local_player_id)
	else:
		stair = area.stair_in(stair_id)
		if stair.is_empty():
			return
	# TODO(319): award navigation XP (optional)
	_swap_to_area(str(stair["to_area"]), stair["to_cell"])


func _on_side_door(door_id: String) -> void:
	if door_id == RelayHut.DOOR and area.id == WhiteWalk.ID and not WhiteWalk.door_open(GameState):
		_toast(WhiteWalk.shut_line(GameState))
		return
	if door_id == DeepLockers.LADDER and area.id == BShift.ID and not DeepLockers.is_open(GameState):
		_toast(DeepLockers.line("locked"))
		return
	if door_id == WinterGarden.DOOR and area.id == QuietHouse.ID and not WinterGarden.is_open(GameState):
		_toast(WatchesQuest.line("frozen"))
		return
	var entry: Dictionary = SideRooms.door(door_id)
	if entry.is_empty() or not SideRooms.is_open_from(entry, area.id, GameState):
		return
	var end: Dictionary = SideRooms.end_in(entry, area.id)
	if end.is_empty() or not _near(area.cell_to_world(end["cell"])):
		return
	use_side_door(door_id)


func use_side_door(door_id: String) -> void:
	if _leaving or (not change_scene.is_valid() and SceneSwitcher.is_busy()):
		return
	var entry: Dictionary = SideRooms.door(door_id)
	if entry.is_empty() or not SideRooms.is_open_from(entry, area.id, GameState):
		return
	var other: Dictionary = SideRooms.other_end(entry, area.id)
	if other.is_empty():
		return
	var target_area: String = str(other.get("area", ""))
	if target_area == Shuttle.PHOBOS:
		if ledge != null and _near(area.cell_to_world(SideRooms.end_in(entry, area.id).cell)):
			ledge.back()
		return
	_by_side_door = true
	if target_area == "":
		if quest_sounds != null:
			quest_sounds.depart(door_id)
		_leave_to_farm(door_id)
		return
	_swap_to_area(target_area, SideRooms.lands(other, GameState).back())


## Out to the farm by a side door ("": beside the rover), not by the way this visit came in.
func _leave_to_farm(door_id: String, word: String = "") -> void:
	SideRooms.set_arrival(door_id, word)
	_go_out(SceneSwitcher.FARM_SCENE)


## Out by no door of their own choosing: to the farm, or to the hub whose hatch leads here.
## `shut_out`: the host never had them in this room, and they are told so.
func _leave_outside(shut_out: bool = false) -> void:
	var place: String = SideRooms.place_of(area.id)
	if place == ZonePresence.FARM:
		_leave_to_farm(SideRooms.way_to_farm(area.id), SHUT_OUT_TEXT if shut_out else "")
		return
	if GameState.rover_zone == place and GameState.place_of(GameState.local_player_id) == place:
		if shut_out:
			SideRooms.tell_outside(SHUT_OUT_HATCH_TEXT)
		_go_out(SceneSwitcher.scene_for_zone(place))
		return
	# The trip is over, so there is no hub to go back to.
	ZoneDepth.arrive_pending = false
	ZoneDepth.arrive_from = ""
	CoopWalkers.forget_hatch(GameState.local_player_id)
	if shut_out:
		SideRooms.tell_outside(SHUT_OUT_TEXT)
	_go_out(SceneSwitcher.FARM_SCENE)


func _swap_to_area(to_area: String, to_cell: Vector2i) -> void:
	var previous_area: String = area_id
	var previous_cell: Vector2i = arrive_cell
	_leaving = true
	_leave_undo = [previous_area, previous_cell]
	area_id = to_area
	arrive_cell = to_cell
	if change_scene.is_valid():
		change_scene.call(SCENE_PATH)
	else:
		SceneSwitcher.reload_to(SCENE_PATH, _cancel_stairs.bind(previous_area, previous_cell))


func _cancel_stairs(previous_area: String, previous_cell: Vector2i) -> void:
	area_id = previous_area
	arrive_cell = previous_cell
	_leaving = false
	_by_side_door = false
	SideRooms.clear_arrival()
	if _elevator != null:
		CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
	_leave_stuck_s = 0.0
	_hint_dirty = true
	_toast("The way out didn't open. Try again.")


## Safety net: a way out (stairs or hatch) that set `_leaving` but never got a scene swap
## going (refused, ignored, failed) is undone after LEAVE_STUCK_S, so the stairs and the
## hatch answer again instead of the player being stuck in the area.
func _watch_leave(delta: float) -> void:
	if not _leaving or change_scene.is_valid() or SceneSwitcher.swap_pending():
		_leave_stuck_s = 0.0
		return
	_leave_stuck_s += delta
	if _leave_stuck_s >= LEAVE_STUCK_S and _leave_undo.size() == 2:
		_cancel_stairs(str(_leave_undo[0]), _leave_undo[1])


func _on_hatch() -> void:
	if _near(area.cell_to_world(area.hatch_cell)):
		leave()


## Up the hatch: back to the same zone unless a new trip has started elsewhere.
func leave() -> void:
	if ledge != null:
		ledge.back()
		return
	if _leaving:
		return
	if not _side_door_clicks.is_empty():
		if area.no_hatch and area.stairs.is_empty():
			_leave_outside()  # out of air or too cold
			return
		if not SceneSwitcher.is_zone_scene(area.exit_scene):
			ZoneDepth.arrive_from = area.id  # they may have come in by another room's hatch
	if not area.fishing_spots.is_empty():
		GameState._fish_bites.erase(GameState.local_player_id)
	if SceneSwitcher.is_zone_scene(area.exit_scene) and GameState.rover_zone != "" and SceneSwitcher.scene_for_zone(GameState.rover_zone) != area.exit_scene:
		ZoneDepth.arrive_pending = false
		ZoneDepth.arrive_from = ""
		CoopWalkers.forget_hatch(GameState.local_player_id)
		_go_out(SceneSwitcher.FARM_SCENE)
		return
	_go_out(area.exit_scene if area.exit_scene != "" else SceneSwitcher.FARM_SCENE)


func _go_out(path: String) -> void:
	_leaving = true
	_leave_undo = [area_id, arrive_cell]
	arrive_cell = Vector2i(-1, -1)
	if change_scene.is_valid():
		change_scene.call(path)
	else:
		SceneSwitcher.go_to(path)


# Stamina XP: the host counts every walker's steps here as on the farm
# (CoopWalkers.area_moved / area_walked -> GameState.add_walk_distance), so a
# guest never gives itself XP.

# --- Puzzles, levels and air (slice 323) --------------------------------------------

## Everything E works on besides levers, caches and the hatch: [world spot, interaction key] pairs.
func _puzzle_pieces() -> Array[Array]:
	var found: Array[Array] = []
	if _landing != null and _landing.enabled:
		found.append([area.cell_to_world(ElevatorRooms.gate_cell(area.id)), "elevator:landing"])
	for person: String in _elevator_people:
		for spot: Vector3 in ElevatorTalk.reach_spots(ElevatorTalk.place_in(area.id, person)):
			found.append([spot, ElevatorTalk.KEY + person])
	for ladder: Dictionary in area.ladders:
		found.append([area.cell_to_world(ladder["cell"]), "ladder:" + str(ladder["id"])])
	for refill: Dictionary in area.refills:
		found.append([area.cell_to_world(refill["cell"]), "refill:" + str(refill["id"])])
	for valve: Dictionary in area.valves:
		found.append([area.cell_to_world(valve["cell"]), "valve:" + str(valve["id"])])
	for pulled: Dictionary in area.pair_switches:
		found.append([area.cell_to_world(pulled["cell"]), "switch:" + str(pulled["id"])])
	return found


## Climbing: the walker is set at the ladder's other end (a ladder is two cells, 4 m, apart).
func _on_ladder(ladder_id: String) -> void:
	var ladder: Dictionary = area.ladder_in(ladder_id)
	if ladder.is_empty() or not _near(area.cell_to_world(ladder["cell"])):
		return
	walker.global_position = area.cell_to_world(ladder["to_cell"])
	walker.velocity = Vector3.ZERO
	track_cell()


## Air station: refills the air, a few times a visit (the count is this visit's, not saved).
func _on_refill(refill_id: String) -> void:
	var refill: Dictionary = area.refill_in(refill_id)
	if refill.is_empty() or not _near(area.cell_to_world(refill["cell"])):
		return
	var problem: String = state.use_refill()
	if problem != "":
		_toast(problem)
		return
	_toast("Air refilled. %d refills left here." % state.refills_left())
	_xp_for_aid(refill_id)


func _on_valve(valve_id: String) -> void:
	var valve: Dictionary = area.valve_in(valve_id)
	if _busy or valve.is_empty() or not _near(area.cell_to_world(valve["cell"])):
		return
	_busy = true
	var was_open: Array[String] = state.solved.duplicate()
	var problem: Variant = await FarmCommands.request(&"turn_walk_valve", [area.id, valve_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) != "":
		_toast(str(problem))
		return
	_toast("Steam door open." if state.solved.size() > was_open.size() else "Valve at %d." % int(state.valve_pos.get(valve_id, 0)))


func _on_switch(switch_id: String) -> void:
	var pulled: Dictionary = area.switch_in(switch_id)
	if _busy or pulled.is_empty() or not _near(area.cell_to_world(pulled["cell"])):
		return
	_busy = true
	var was_open: Array[String] = state.solved.duplicate()
	var problem: Variant = await FarmCommands.request(&"pull_walk_switch", [area.id, switch_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) != "":
		_toast(str(problem))
		return
	var solved: bool = state.solved.size() > was_open.size()
	_toast("Both switches held. The door opens for good." if solved else "Switch held for %d s. Pull the other one." % int(WalkPuzzles.HOLD_S))


## A step onto a plate cell (called as the walker moves): the host checks the order.
func _on_plate(plate_id: String) -> void:
	if _busy:
		return
	_busy = true
	var was_open: Array[String] = state.solved.duplicate()
	var problem: Variant = await FarmCommands.request(&"step_walk_plate", [area.id, plate_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) != "":
		_toast(str(problem))
	elif state.solved.size() > was_open.size():
		_toast("The plates lock. A door opens.")
	else:
		_toast("Click.")


## Per tick: when the walker moves to a new cell, light, level and plates follow.
func track_cell() -> void:
	var cell: Vector2i = area.world_to_cell(walker.global_position)
	# Slice 537: with Merritt's lamps out the car is dark round the walker's own lamp.
	var lamps_out: bool = area.id == ElevatorRooms.CAR_ID and GameState.elevator_state.stage == "counted"
	if cell == _cell and lamps_out == _lamps_out:
		return
	_cell = cell
	_lamps_out = lamps_out
	_update_torch()
	_env.ambient_light_energy = 0.35 if area.is_dark_cell(cell) or area.has_hazard("dark") else 0.8
	if area.id == ElevatorRooms.CAR_ID:
		# The cute look draws with its own copy of the environment, so ask for the one in use.
		var drawn: Environment = (get_node("Sky") as WorldEnvironment).environment
		drawn.ambient_light_energy = LAMPS_OUT_ENERGY if lamps_out else float(area.look["ambient_energy"])
		# The elevator has lamps of its own; the walker's is lit only when those are out.
		_torch.visible = lamps_out
		_torch.light_energy = CAR_LAMP_ENERGY
	var level: int = area.level_of(cell)
	if level >= 0 and not level in _levels_seen:
		_levels_seen.append(level)
		_toast(str(area.levels[level]["name"]))
		if not CoopSession.is_guest():
			for what: String in WalkAreaXp.host_level(area.id, level, GameClock.get_day_index()):
				_xp_for(what)
	for plate: Dictionary in area.plates:
		if plate["cell"] == cell:
			_on_plate(str(plate["id"]))


func _build_puzzle_props() -> void:
	for level: Dictionary in area.levels:
		_root.add_child(TunnelLook.label(str(level["name"]), area.cell_to_world(Vector2i(area.width() / 2, int(level["rows_from"]) + 1)) + Vector3(0.0, 2.0, 0.0), level["tint"]))
	for ladder: Dictionary in area.ladders:
		var at: Vector3 = area.cell_to_world(ladder["cell"])
		_place("ladder", ladder["cell"], Vector3(0.7, 2.2, 0.15), PUZZLE_COLOR)
		_root.add_child(TunnelLook.label("LADDER", at + Vector3(0.0, 2.6, 0.0), PUZZLE_COLOR))
		_click(at, "Ladder: press %s. %s" % [Controls.prompt(&"interact"), str(ladder["text"])], _on_ladder.bind(str(ladder["id"])), "ladder:" + str(ladder["id"]))
	for refill: Dictionary in area.refills:
		var at: Vector3 = area.cell_to_world(refill["cell"])
		_place("air_tank", refill["cell"], Vector3(0.6, 1.2, 0.6), AIR_COLOR)
		_root.add_child(TunnelLook.label("AIR", at + Vector3(0.0, 1.7, 0.0), AIR_COLOR))
		_click(at, "Air station: press %s to refill your air (a few times a visit)." % Controls.prompt(&"interact"), _on_refill.bind(str(refill["id"])), "refill:" + str(refill["id"]))
	for valve: Dictionary in area.valves:
		var at: Vector3 = area.cell_to_world(valve["cell"])
		valve_nodes[str(valve["id"])] = _place("valve", valve["cell"], Vector3(0.5, 0.8, 0.5), PUZZLE_COLOR)
		var tag: Label3D = TunnelLook.label("VALVE", at + Vector3(0.0, 1.4, 0.0), PUZZLE_COLOR)
		_root.add_child(tag)
		valve_labels[str(valve["id"])] = tag
		_click(at, "Steam valve: press %s to turn it one step." % Controls.prompt(&"interact"), _on_valve.bind(str(valve["id"])), "valve:" + str(valve["id"]))
	for plate: Dictionary in area.plates:
		var at: Vector3 = area.cell_to_world(plate["cell"])
		puzzle_nodes.append({"node": _place("plate", plate["cell"], Vector3(1.4, 0.06, 1.4), PLATE_COLOR), "door": _plate_door(plate["id"])})
		_root.add_child(TunnelLook.label("PLATE", at + Vector3(0.0, 0.8, 0.0), PLATE_COLOR))
	for pulled: Dictionary in area.pair_switches:
		var at: Vector3 = area.cell_to_world(pulled["cell"])
		puzzle_nodes.append({"node": _place("switch", pulled["cell"], Vector3(0.3, 1.0, 0.3), SWITCH_COLOR), "door": pulled["door"]})
		_root.add_child(TunnelLook.label("SWITCH", at + Vector3(0.0, 1.6, 0.0), SWITCH_COLOR))
		_click(at, "Switch: press %s. Hold both at once (%d s)." % [Controls.prompt(&"interact"), int(WalkPuzzles.HOLD_S)], _on_switch.bind(str(pulled["id"])), "switch:" + str(pulled["id"]))


## Valve readings follow the saved positions.
func _refresh_valves() -> void:
	for valve_id: String in valve_labels:
		var turned: int = int(state.valve_pos.get(valve_id, 0))
		var steps: int = int(area.valve_in(valve_id)["states"])
		(valve_labels[valve_id] as Label3D).text = "VALVE %d/%d" % [turned, steps - 1]
		CaveProps.set_state(valve_nodes[valve_id], float(turned) / steps)


## One prop on the floor of `cell`. A modelled one turns its face to the open side it is seen from.
func _place(id: String, cell: Vector2i, size: Vector3, color: Color, middle_m: float = -1.0) -> Node3D:
	var prop: Node3D = CaveProps.build(id, area.cell_to_world(cell), size, color, middle_m)
	prop.rotation.y = _face(cell, prop)
	_root.add_child(prop)
	return prop


## The camera sees a prop's south and east sides. With a wall to the south, the face goes east.
func _face(cell: Vector2i, prop: Node3D) -> float:
	var hidden: bool = area.char_at(cell + Vector2i.DOWN) == WalkArea.WALL and area.char_at(cell + Vector2i.RIGHT) != WalkArea.WALL
	return PI / 2.0 if hidden and CaveProps.is_model(prop) else 0.0


## The door a plate's row opens. Its plates stay down once it has.
func _plate_door(plate_id: String) -> String:
	for row: Dictionary in area.plate_doors:
		if plate_id in row["sequence"]:
			return str(row["door"])
	return ""


## How a labelled mechanism stands: 1 once it has done its work, and for a valve in a row once it has
## been turned in its place.
func _piece_done(piece: Dictionary) -> float:
	var door: String = str(piece.get("door", ""))
	if door == "":
		return 0.0
	var done: bool = state.door_open(door)
	if piece.kind == "valve":
		return 0.5 if done or int(state.progress.get(door, 0)) > int(piece.order) else 0.0
	return float(done)


## XP for what no command tells the host: levels, cells, air refills and the map. What a command solves is
## paid by the host to whoever sent it (WalkAreaXp.pay), and a guest's levels and cells from its poses
## (WalkAreaXp.walked), so on a guest's screen this does nothing. Skips a skill id that is missing.
func _skill_xp(skill_id: String, points: int) -> void:
	if CoopSession.is_guest():  # the host owns skills
		return
	WalkAreaXp.award(skill_id, points, GameState.local_player_id, GameState)


## The same for an entry of WalkAreaXp.PAYS.
func _xp_for(what: String) -> void:
	for skill_id: String in WalkAreaXp.PAYS[what]:
		_skill_xp(skill_id, WalkAreaXp.PAYS[what][skill_id])


## Air or the map, used on this screen: the host's own player is paid here, and a guest asks the
## host. The answer changes nothing: the air and the map are had already.
func _xp_for_aid(object_id: String) -> void:
	if CoopSession.is_guest():
		FarmCommands.request(&"use_walk_aid", [area.id, object_id])
	else:
		var aid := WalkAreaXp.aid(area, object_id)
		var day := GameClock.get_day_index()
		var earned := WalkAreaXp.host_map(area.id, day) if aid.pays == "map" else WalkAreaXp.host_tank(area.id, aid.cell, day)
		if earned:
			_xp_for(aid.pays)


# --- Co-op ------------------------------------------------------------------------

func _show_friends(delta: float) -> void:
	var poses: Dictionary = CoopWalkers.area_poses(area.id)
	if quest_sounds != null and area.id in [LowerGallery.ID, NumberNought.ID]:
		quest_sounds.walkers(poses, area)
	for player_id: Variant in friends.keys():
		if not poses.has(player_id) or player_id == GameState.local_player_id:
			(friends[player_id] as Node).queue_free()
			friends.erase(player_id)
	for player_id: Variant in poses:
		if player_id != GameState.local_player_id:
			_show_friend(str(player_id), poses[player_id], delta)


## A friend's tag follows their name and title as they change, and every suit its finish.
func _retag_friends() -> void:
	walker.model.dress_suit(GameState.local_player_id)
	for player_id: Variant in friends:
		(friends[player_id] as WalkerModel).dress_suit(str(player_id))
		(friends[player_id] as WalkerModel).set_name_tag(Cosmetics.name_tag_text(GameState, str(player_id)))


func _show_friend(player_id: String, pose: Array, delta: float) -> void:
	var at: Vector3 = CoopWalkers.spot(pose)
	var share: float = 1.0 - exp(-FarmWalkers.SMOOTH_PER_S * delta)
	if not friends.has(player_id):
		var made := WalkerModel.new(player_id)
		made.in_cold = area.has_hazard("cold")
		add_child(made)
		friends[player_id] = made
		made.position = at # a held pose looks for what is beside them
		if marbles != null:
			marbles.show_friend(player_id)
		for view: Node3D in cave_jobs:
			view.show_friend(player_id)
		share = 1.0
		made.dress_suit(player_id)
		made.set_name_tag(Cosmetics.name_tag_text(GameState, player_id))
	var model: WalkerModel = friends[player_id]
	if model.position.distance_to(at) > FarmWalkers.JUMP_M:
		share = 1.0
	model.position = model.position.lerp(at, share)
	model.rotation.y = lerp_angle(model.rotation.y, pose[3], share)
	model.speed_mps = pose[4]


## The node a player is shown as here, or null (LevelUps).
func shown_as(player_id: String) -> Node3D:
	return walker if player_id == GameState.local_player_id else friends.get(player_id)


# --- Build ------------------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	# `look` (slice 322) wins; `theme` (slice 321: fog, cracks, accent) fills what it leaves out.
	env.background_color = area.look.get("bg", area.theme.get("fog", Color(0.03, 0.03, 0.04)))
	if area.theme.has("fog"):
		env.fog_enabled = true
		env.fog_light_color = area.theme.fog
		env.fog_density = area.theme.fog_density
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = area.look.get("ambient", area.theme.get("ambient", Color(0.55, 0.50, 0.46)))
	# The dark hazard takes the ambient light away [PLACEHOLDER].
	env.ambient_light_energy = 0.35 if area.has_hazard("dark") else float(area.look.get("ambient_energy", 0.8))
	var world_env := WorldEnvironment.new()
	world_env.name = "Sky"
	world_env.environment = env
	_env = env
	add_child(world_env)


func _build_floor_and_walls() -> void:
	_root = Node3D.new()
	_root.name = "Area_" + area.id
	add_child(_root)
	var size := Vector3(float(area.width()) * WalkArea.CELL_M + 2.0, 1.0, float(area.height()) * WalkArea.CELL_M + 2.0)
	_root.add_child(_box_body("Floor", size, Vector3(0.0, -0.5, 0.0)))
	if area.id in [WhiteWalk.ID, RelayHut.ID]:
		for z: int in area.height():
			for x: int in area.width():
				var rim := Vector2i(x, z)
				if area.is_solid(rim):
					# Nobody sees these walls, so a click goes through them to what is drawn there.
					var wall: StaticBody3D = _box_body("Wall", Vector3(2, 2, 2), area.cell_to_world(rim) + Vector3.UP)
					wall.input_ray_pickable = false
					_root.add_child(wall)
		return
	# Floor, walls, water and rubble are drawn as a few merged meshes (slice 469); the bodies are one to a cell.
	# The brick town and its tower lay their own paving.
	if not area.id in [Hairbreadth.ID, TowerTop.ID, Nearly.ID]:
		CrawlGround.lay(_root, area, _vents.grate)
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			var at: Vector3 = area.cell_to_world(cell)
			if area.char_at(cell) == WalkArea.WALL:
				if _touches_floor(cell):
					_root.add_child(_box_body("Wall", Vector3(WalkArea.CELL_M, WalkArea.WALL_H_M, WalkArea.CELL_M), at + Vector3(0.0, WalkArea.WALL_H_M / 2.0, 0.0)))
				continue
			if area.char_at(cell) == WalkArea.RUBBLE:
				# A collapse is as solid as a wall.
				_root.add_child(_box_body("Rubble", Vector3(WalkArea.CELL_M, WalkArea.WALL_H_M, WalkArea.CELL_M), at + Vector3(0.0, WalkArea.WALL_H_M / 2.0, 0.0)))
			# A flood's own tile stays with its barrier, which goes when it drains.
			if area.char_at(cell) == "F":
				_flood_cell(at)


## One flat material per colour.
func _mat(color: Color) -> Material:
	if not _mats.has(color):
		_mats[color] = TunnelLook.flat_mat(color)
	return _mats[color]



func _flood_cell(at: Vector3) -> void:
	var surface: MeshInstance3D = CrawlWater.flood(area, area.world_to_cell(at))
	var barrier := _box_body("Flood", Vector3(2, 1.5, 2), at + Vector3.UP * 0.75)
	surface.position = at - barrier.position
	barrier.add_child(surface)
	_root.add_child(barrier)
	flood_bodies.append(barrier)


func _touches_floor(cell: Vector2i) -> bool:
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		if area.char_at(cell + side) != WalkArea.WALL:
			return true
	return false


func _box_body(node_name: String, size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.add_child(shape)
	return body


func _is_fan(door_id: String) -> bool:
	for door: Dictionary in area.doors:
		if door.id == door_id:
			return door.get("look", "") == "fan"
	return false


func _build_props() -> void:
	if area.id == LavaCrawl.ID:
		_root.add_child(EchoWall.new())
		var shout := _click(EchoHoles.site(), "Shout into the hole", _shout, "shout", true)
		shout.position.z -= 0.85
		(shout.get_child(0).shape as BoxShape3D).size.z = 0.6
	for piece: Dictionary in area.pieces:
		if not piece.has("label"):
			continue
		var at := area.cell_to_world(state.piece_cell(piece))
		var accent: Color = area.theme.get("accent", CACHE_COLOR)
		var size := Vector3(0.9, 0.8, 0.8) if piece.kind == "block" else Vector3(0.5, 0.8, 0.35)
		var prop := Node3D.new()
		prop.position = at
		var look: Node3D = CaveProps.build(PIECE_PROPS.get(piece.kind, ""), Vector3.ZERO, size, accent)
		if CaveProps.is_model(look):
			look.scale = Vector3.ONE * float(PIECE_SCALE.get(piece.kind, 1.0))
			look.rotation.y = _face(piece.cell, look) if piece.kind != "block" else 0.0
		prop.add_child(look)
		prop.add_child(TunnelLook.label(piece.label, Vector3.UP * 1.4, accent))
		_root.add_child(prop)
		piece_nodes[piece.id] = prop
		piece_clicks[piece.id] = _click(at, piece.label, _on_piece.bind(piece), "piece:" + str(piece.id))
		if piece.kind == "block":
			var pad := area.cell_to_world(piece.pad)
			var bay: Node3D = CaveProps.model("sled_pad")
			if bay != null:
				bay.position = pad
				var rail: Node3D = bay.get_node(^"Rail")
				rail.position = (at - pad) / 2
				rail.scale.x = absf(pad.x - at.x) + 1
				_root.add_child(bay)
				continue
			_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.6, 0.09, 1.6)), pad, TunnelLook.flat_mat(accent)))
			_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(absf(pad.x - at.x) + 1, 0.06, 0.22)), (at + pad) / 2, TunnelLook.flat_mat(accent)))
	VentLook.equipment(_root, area)
	for cell: Vector2i in area.air_refills:
		var at: Vector3 = area.cell_to_world(cell)
		_click(at, "Air tank: press %s to refill your air." % Controls.prompt(&"interact"), _refill.bind(cell), WalkAreaXp.tank_id(cell), true)
	for piece: Dictionary in area.pieces:
		if piece.kind == "map":
			var at: Vector3 = area.cell_to_world(piece.cell)
			_click(at, "Vent map: press %s to reveal it." % Controls.prompt(&"interact"), _reveal_map, "map:" + str(piece.id), true)
	for door: Dictionary in area.doors:
		var at: Vector3 = area.cell_to_world(door["cell"])
		var body: StaticBody3D = _box_body("Door_" + str(door["id"]), Vector3(WalkArea.CELL_M, WalkArea.WALL_H_M, WalkArea.CELL_M), at + Vector3(0.0, WalkArea.WALL_H_M / 2.0, 0.0))
		if door.get("look", "") == "fan":
			VentLook.fan(body)
		else:
			var frozen: bool = str(door.get("kind", "")) == "frozen"
			var leaf: Node3D = CaveProps.build("door", Vector3.DOWN * WalkArea.WALL_H_M / 2.0, Vector3(WalkArea.CELL_M, WalkArea.WALL_H_M, WalkArea.CELL_M * 0.4), Color(0.7, 0.88, 1.0) if frozen else DOOR_COLOR)
			CaveProps.set_state(leaf, float(frozen))
			if CaveProps.is_model(leaf) and area.char_at(door["cell"] + Vector2i.UP) == WalkArea.WALL and area.char_at(door["cell"] + Vector2i.DOWN) == WalkArea.WALL:
				leaf.rotation.y = PI / 2.0  # Across the passage, from wall to wall.
			body.add_child(leaf)
			if frozen:
				body.add_child(TunnelLook.label("FROZEN", Vector3(0.0, 1.4, 0.0), Color(0.7, 0.88, 1.0)))
		_root.add_child(body)
		door_bodies[str(door["id"])] = body
	for lever: Dictionary in area.levers:
		var at: Vector3 = area.cell_to_world(lever["cell"])
		var handle: Node3D = _place("lever", lever["cell"], Vector3(0.3, 1.0, 0.3), LEVER_COLOR)
		lever_nodes[str(lever["id"])] = handle
		var fan: bool = _is_fan(lever.door)
		var badge: Node3D = CaveProps.model("fan_badge") if fan and CaveProps.is_model(handle) else null
		if badge != null:
			badge.name = &"FanBadge"
			badge.position = FAN_BADGE_AT
			handle.add_child(badge)
		var hint: String = "Fan switch: press %s to shut the fan off" if fan else "Lever: press %s to pull it."
		_root.add_child(TunnelLook.label("FAN SWITCH" if fan else "LEVER", at + Vector3(0.0, 1.6, 0.0), LEVER_COLOR))
		lever_clicks[str(lever["id"])] = _click(at, hint % Controls.prompt(&"interact"), _on_lever.bind(str(lever["id"])), "lever:" + str(lever["id"]))
	for node: Dictionary in area.nodes:
		var at := area.cell_to_world(node.cell)
		if node.kind == "green":
			var plant := _click(at, "[%s] %s %s" % [Controls.prompt(&"interact"), node.get("verb", "Pick"), node.display_name.to_lower()], _on_deposit.bind(node), "deposit:" + node.id)
			var draw: Callable = HairbreadthArt.loose if node.reward == Hairbreadth.BRICK else ColonyRuin.plant
			for part: String in ["Plant", "Sprout"]:
				RoundKit.node(plant, part, part + node.id, draw.bind(node, part == "Sprout"), Vector3.DOWN * (0.82 if draw == ColonyRuin.plant else 0.97))
			deposit_clicks[node.id] = plant
			continue
		var click := _click(at, "Mine %s · Hand Mining %d" % [node.display_name, int(node.min_level)], _on_deposit.bind(node), "deposit:" + str(node.id))
		var turn: int = posmod(node.cell.x + 2 * node.cell.y, 3)
		MoonProps.place(click, "Deposit", CrawlMarks.ore(node.kind, area), Vector3.DOWN, 120.0 * turn)
		deposit_clicks[node.id] = click
	for cache: Dictionary in area.caches:
		var at: Vector3 = area.cell_to_world(cache["cell"])
		var prop: Node3D = CaveProps.build(CaveProps.variant("cache", cache["cell"]), at, Vector3(0.9, 0.6, 0.6), CACHE_COLOR)
		prop.rotation.y = _face(cache["cell"], prop)
		prop.add_child(TunnelLook.label(cache.get("label", "CACHE"), Vector3(0.0, 1.2, 0.0), CACHE_COLOR))
		_root.add_child(prop)
		cache_nodes[str(cache["id"])] = prop
		cache_clicks[str(cache["id"])] = _click(at, "[%s] Open cache" % Controls.prompt(&"interact"), _on_cache.bind(str(cache["id"])), "cache:" + str(cache["id"]))
	for pool: Dictionary in area.fishing_spots:
		var at: Vector3 = area.cell_to_world(pool["cell"])
		var basin: MeshInstance3D = MoonProps.place(_root, "Pool", CrawlMarks.pool(pool.id), at)
		if pool.id in Fishing.LOCAL_POOLS:
			_ripple_pool = basin
		_root.add_child(TunnelLook.label(Fishing.spot_name(str(pool["id"])).to_upper(), at + Vector3(0.0, 1.2, 0.0), POOL_COLOR))
		_click(at, "%s: press %s to fish." % [Fishing.spot_name(str(pool["id"])), Controls.prompt(&"interact")], _fish_at.bind(str(pool["id"])), "fish:" + str(pool["id"]), true)
	pieces = WalkAreaPieces.new(self)
	pieces.build(_root)
	_build_puzzle_props()
	_build_ruin_props()
	_build_side_doors()
	if area.has_exit():
		var hatch_at: Vector3 = area.cell_to_world(area.hatch_cell)
		MoonProps.place(_root, "WayOut", CrawlMarks.hatch(), hatch_at)
		if area.id != MaybeShed.ID:
			_root.add_child(TunnelLook.label(area.exit_text.to_upper(), hatch_at + Vector3(0.0, 1.8, 0.0), HATCH_COLOR))
		hatch_click = _click(hatch_at, "%s: press %s." % [area.exit_text, Controls.prompt(&"interact")], _on_hatch, "hatch")
	refresh()


## The Maybe (slice 376). A visit starts before the first input.
func _build_maybe_props() -> void:
	_torch.visible = false
	GameState.phone_message.connect(_toast)
	CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
	var room := MaybeRoom.new()
	_root.add_child(room)
	room.build(self)
	for station: String in MaybeRoom.CELLS:
		var at := area.cell_to_world(MaybeRoom.CELLS[station])
		var use := (SoupQuest.talk if station == "tibby" else MaybeUI.open_for).bind(self, station)
		var hint := "[%s] %s" % [Controls.prompt(&"interact"), MaybeRoom.caption(station)]
		_click(at, hint, use, "maybe:" + station, true)


## Slice 604: the Test Yard. Each thing says its line, or does what a quest wants of it.
func _build_maybe_yard_props() -> void:
	_torch.visible = false
	CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
	var room := MaybeYardRoom.new()
	_root.add_child(room)
	room.build(self)
	for spot: String in MaybeYard.CELLS:
		var hint := "[%s] %s" % [Controls.prompt(&"interact"), MaybeYard.NAMES[spot]]
		var use: Callable = TrayQuest.use_spot if spot in [TrayQuest.TRAY, TrayQuest.LAMP] else YardQuests.use_spot
		if spot == SoupQuest.SPOT:
			use = SoupQuest.use_spot
		_click(area.cell_to_world(MaybeYard.CELLS[spot]), hint, use.bind(self, spot), "maybe_yard:" + spot, true)
	YardQuests.freshen(self)
	_yard_prompts()
	GameState.side_changed.connect(_yard_prompts)


func _yard_prompts() -> void:
	TrayQuest.freshen(self)
	SoupQuest.freshen(self)


## Slice 420: B Shift's tunnel, with its people and things to look at.
func _build_b_shift_props() -> void:
	_torch.visible = false
	CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
	var room := BShiftRoom.new()
	_root.add_child(room)
	room.build(self)


func _build_airing_cupboard_props() -> void:
	_torch.visible = false
	CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
	_cupboard = AiringCupboardRoom.new()
	_root.add_child(_cupboard)
	_cupboard.build(area)
	GameState.socks_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	for spot: String in AiringCupboard.CELLS:
		var hint: String = "[%s] %s" % [Controls.prompt(&"interact"), AiringCupboard.line("see_" + spot)]
		var use: Callable = _on_breathing_gap if spot == "breathing_gap" else _toast.bind(AiringCupboard.line(spot))
		if spot == "pea_wall":
			use = _on_pea_wall
		_click(area.cell_to_world(AiringCupboard.CELLS[spot]), hint, use, "cupboard:" + spot, true)
	_sock_click = _click(Vector3.ZERO, "[%s] %s" % [Controls.prompt(&"interact"), AiringCupboard.line("pickup")], _on_sock)
	# Low, so it never stands in front of another prompt.
	((_sock_click.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(1.3, 0.4, 1.3)


func _on_sock() -> void:
	var slot := AiringCupboard.slot(GameState)
	if slot >= 0 and _near(area.cell_to_world(AiringCupboard.SLOTS[slot])):
		_pick_sock(slot)


func _pick_sock(slot: int) -> void:
	if _busy:
		return
	_busy = true
	var reply: String = await FarmCommands.request(&"pick_sock", [slot])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	_toast(reply)


func _on_pea_wall() -> void:
	if GameState.side_state[PeasQuest.ID].stage in ["sure", "sown"]:
		PeasQuest.open_card(self, true)
	else:
		_toast(AiringCupboard.line("pea_wall"))


## Slice 607: the gaps have a page once the crack is open.
func _on_breathing_gap() -> void:
	if GameState.side_state[HillQuests.ID].stage in HillQuests.STAGES.slice(1):
		SideCardUI.open_for(self, HillQuests.ID, HillQuests.room_card)
	else:
		_toast(AiringCupboard.line("breathing_gap"))


func _look_for_light() -> void:
	var leg: int = SupperQuest.WALK.find(GameState.side_state[SupperQuest.ID].stage) + 1
	var counted: int = _air.counted
	var reply: Variant = await FarmCommands.request(&"side_answer", [SupperQuest.ID, float(leg)])
	if is_inside_tree():
		var said: String = WellUI.said_by(reply)
		# Only this screen knows the steps spent doubling back.
		for key: String in ["distance", "short"]:
			var pattern: String = SupperQuest.line(key)
			var start: int = said.find(pattern.get_slice("{n}", 0))
			if start >= 0:
				said = said.left(start) + pattern.format({"n": counted})
		_toast(said)


func _supper(spot: String) -> void:
	var stage: String = GameState.side_state[SupperQuest.ID].stage
	if area.id == WhiteWalk.ID and stage in SupperQuest.WALK:
		_look_for_light()
		return
	var post: bool = spot == "post" and GameState.quest_state.has(SupperQuest.ID) and stage in ["", "called", "packed", "eaten"]
	if not post and not (spot == "table" and stage in ["arrived", "eaten"]):
		_toast(WhiteWalk.line(spot))
		return
	var action: String = "serve" if stage == "arrived" else "talk" if post and stage == "eaten" else "open" if stage == "" else ""
	if action:
		var answer: Variant = await FarmCommands.request(&"side_step", [SupperQuest.ID, action])
		if not is_inside_tree():
			return
		if action == "talk" or not answer is Dictionary or not answer.ok:
			_toast(WellUI.said_by(answer))
			return
	SideCardUI.open_for(self, SupperQuest.ID, SupperQuest.card)


func _build_white_walk_props() -> void:
	_torch.visible = false
	CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
	if area.id == WhiteWalk.ID:
		var walk := WhiteWalkRoom.new()
		_root.add_child(walk)
		walk.build(area)
	else:
		var hut := RelayHutRoom.new()
		_root.add_child(hut)
		hut.build(area)
	for target: Array in area.targets():
		var hint: String = "[%s] %s" % [Controls.prompt(&"interact"), WhiteWalk.line("see_" + target[1])]
		_click(area.cell_to_world(target[2]), hint, _supper.bind(target[1]), area.id + ":" + target[1], true)
	# These things reach past the usual click box, so each gets one more around all that is drawn of it.
	for drawn: String in WhiteWalk.DRAWN:
		var part := _root.find_child(drawn, true, false) as MeshInstance3D
		if part:
			var click: Clickable = _interactions[WhiteWalk.DRAWN[drawn]][1]
			var seen: AABB = part.mesh.get_aabb().grow(0.05)
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = seen.size
			shape.shape = box
			shape.position = seen.get_center() - click.position
			click.add_child(shape)


func _build_umbra_stone_props() -> void:
	_torch.visible = false
	CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
	var place: UmbraStonePlace = UmbraFlagPlace.new() if area.id == UmbraStone.id_of(UmbraSky.FLAG) else UmbraStonePlace.new()
	_root.add_child(place)
	place.build(self)


## The singing cave (slice 462): the stones and the curtains are clicked or walked up to.
func _build_singing_cave_props() -> void:
	_torch.visible = false
	GameState.phone_message.connect(_toast)
	CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
	var room := SingingCaveRoom.new()
	_root.add_child(room)
	room.build(self)
	for stone: int in SingingCave.STONES.size():
		_click(area.cell_to_world(SingingCave.STONES[stone]), SingingCaveRoom.stone_hint(stone), EchoUI.open_stone.bind(self, stone), "echo_stone:%d" % stone, true)
	for nook: int in SingingCave.NOOKS.size():
		_click(area.cell_to_world(SingingCave.front(nook)), SingingCaveRoom.nook_hint(nook), EchoUI.open_nook.bind(self, nook), "echo_nook:%d" % nook, true)


## Slice 531: the elevator's lobby, car and floors.
func _build_elevator_props() -> void:
	_torch.visible = false
	# Say where we are at once: the elevator has air of its own.
	CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
	_elevator = ElevatorRoom.new()
	_root.add_child(_elevator)
	_elevator.build(self)
	_build_elevator_solids()
	_elevator.arrival.connect(_toast)
	GameState.phone_message.connect(_toast)  # Why somebody can't be talked to.
	var stations: Dictionary = ElevatorRooms.CELLS[area.id]
	for station: String in stations:
		_click(area.cell_to_world(stations[station]), ElevatorRoom.hint(station), _use_elevator.bind(station), "elevator:" + station, true)
	for stair: Dictionary in area.stairs:
		_click(area.cell_to_world(stair["cell"]), ElevatorRoom.stairs_hint(area.id), _on_stairs.bind(str(stair["id"])), "stairs:" + str(stair["id"]))
	if _elevator.landing != null:
		var at: Vector3 = area.cell_to_world(ElevatorRooms.gate_cell(area.id))
		_landing = _click(at, "", use_stairs.bind("in"), "elevator:landing", true)
		_landing.enabled = false
	_update_elevator(0.0)


## One StaticBody3D per solid piece, a wall like the room's. A friend's figure is only a model at
## their walker's place (see _show_friend), and that walker meets these same bodies. Not ray
## pickable, so a mouse ray passes a chair in front of a station.
func _build_elevator_solids() -> void:
	if _elevator.furniture == null:
		return
	for box: Dictionary in ElevatorFurniture.solid(_elevator.furniture):
		var body: StaticBody3D = _box_body(str(box["name"]), box["size"], box["at"])
		body.rotation.y = float(box["turn"])
		body.input_ray_pickable = false
		_elevator.furniture.add_child(body)


func _update_elevator(delta: float) -> void:
	var book: Dictionary = GameState.elevator_state
	var now: float = GameClock.elapsed_days
	_elevator.update_car(book, now, delta)
	_update_elevator_people(delta)
	var trunk: Array = _interactions.get("elevator:" + ElevatorLasts.TRUNK, [])
	if not trunk.is_empty() and trunk[1].enabled != ElevatorLasts.lasts(book):
		trunk[1].enabled = not trunk[1].enabled
		_hint_dirty = true
	var running: bool = ElevatorCar.runs(book)
	var board: bool = running and ElevatorCar.stands_at(book.car, now) == ElevatorRooms.place_of_id(area.id)
	if _can_board == board and _running == running:
		return
	_can_board = board
	_running = running
	_hint_dirty = true
	var press: String = Controls.prompt(&"interact")
	if _landing != null:
		_landing.enabled = board
		_landing.hint = ElevatorCar.line("enter") % press if board else ""
	for station: String in ["gate", "call", "lever", "port", "gauge", "card"]:
		var target: Array = _interactions.get("elevator:" + station, [])
		if not target.is_empty():
			if station in ["port", "gauge", "card"]:
				target[1].hint = ElevatorRoom.hint(station)
			else:
				var verb: String = "enter" if station == "gate" and board else ("lever" if station == "lever" else "call")
				target[1].hint = ElevatorCar.line(verb) % press if running else ElevatorRoom.hint(station)


## Slice 539: the room follows who can be met, while somebody stands in it too.
func _update_elevator_people(delta: float) -> void:
	var here: Array[String] = ElevatorTalk.present(GameState.elevator_state, area.id)
	for id: String in _elevator_people.keys():
		if id not in here:
			var talk := get_tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			if talk and talk.npc_id == id:
				talk.close()
			_elevator.remove_person(id)
			for click: Clickable in _elevator_people[id]:
				click.free()
			_elevator_people.erase(id)
			_interactions.erase(ElevatorTalk.KEY + id)
			_hint_dirty = true
	for id: String in here:
		if not _elevator_people.has(id):
			_add_elevator_person(id)
	var walkers: Array[Node3D] = [walker]
	for friend: Node3D in friends.values():
		walkers.append(friend)
	_elevator.turn_people(walkers, delta)


## A box for each figure. They all open the one talk, so E has the first one's.
func _add_elevator_person(id: String) -> void:
	var place: Dictionary = ElevatorTalk.place_of(GameState.elevator_state, id)
	_elevator.stand_person(id, place)
	var words: String = "[%s] %s" % [Controls.prompt(&"interact"), NpcTalk.verb(id)]
	var clicks: Array[Clickable] = []
	for who: String in place["figures"]:
		var key: String = ElevatorTalk.KEY + id if clicks.is_empty() else ""
		var click: Clickable = _click(place["figures"][who][0], words, _talk_in_elevator.bind(id), key)
		click.name = "TalkSpot" + who.capitalize()
		clicks.append(click)
	_elevator_people[id] = clicks
	_hint_dirty = true


## Near means near the talk cell or one of the figures, as the host has it.
func _talk_in_elevator(id: String) -> void:
	if ElevatorTalk.in_reach(ElevatorTalk.place_in(area.id, id), walker.global_position):
		NpcTalk.talk(self, id)
	else:
		_toast("Too far.")


## Slice 538a.
func request_doze() -> Variant:
	# The scene outlives the lever page, even if a guest closes it before the reply.
	var book: Dictionary = GameState.elevator_state
	# A second press before the first answer shares its note, and its refusal must not lose the ride.
	if _doze_note.get("day", -1) != GameClock.get_day_index():
		_doze_note = {"day": GameClock.get_day_index(), "stage": book.stage,
			"height": ElevatorCase.car_height(book.car, GameClock.elapsed_days), "slept": false, "accepted": false, "waiting": 0}
	var note: Dictionary = _doze_note
	note.waiting += 1
	var answer: Variant = await FarmCommands.request(&"elevator_doze")
	note.waiting -= 1
	if answer is Dictionary and answer.get("ok", false):
		note.accepted = true
	elif is_same(note, _doze_note) and not note.accepted and note.waiting == 0:
		clear_doze_note()
	return answer


func _bed_answer(action: StringName, _args: Array, answer: Variant) -> void:
	# End Day can get us up between two updates from the host.
	if action == &"get_up" and answer == "":
		clear_doze_note()


func clear_doze_note() -> void:
	_doze_note = {}
	_show_save_warning()


## The deferred dawn save can fail either side of the frame that opens the ride.
func _save_failed(text: String) -> void:
	_save_warning = text
	_show_save_warning()


func _show_save_warning() -> void:
	if _save_warning != "" and _doze_note.is_empty() and _ride_due.is_empty() and not _riding:
		_toast(_save_warning)
		_save_warning = ""


func _asleep_in_car() -> bool:
	return area.id == ElevatorRooms.CAR_ID and GameState.local_player_id in CoopBeds.in_bed


func _asleep_line() -> String:
	return ElevatorTop.line("asleep") % Controls.prompt(&"interact")


func _get_up_from_car() -> void:
	await FarmCommands.request(&"get_up")


## Holds a dozer still, and plays the ride once the night is over and the car stands at the top.
## A guest gets no day_started, so both show here; the book may come a moment after the clock.
func _watch_doze() -> void:
	if walker.asleep != _asleep_in_car():
		walker.asleep = not walker.asleep
		_hint_dirty = true
		_toast_left = 0.0
	if not _ride_due.is_empty():
		_open_ride()
	if _doze_note.is_empty() or not _doze_note.accepted:
		return
	var book: Dictionary = GameState.elevator_state
	if GameClock.get_day_index() > int(_doze_note.day):
		if book.stage == ElevatorCase.TOP and book.car.from == ElevatorCase.TOP and book.car.to == ElevatorCase.TOP:
			_ride_due = _doze_note
			clear_doze_note()
			_open_ride()
	elif walker.asleep:
		_doze_note.slept = true
	elif _doze_note.slept:
		clear_doze_note()  # Up again before the night was out.


## Not over another page: closing that one would hand the input back in the wrong order.
func _open_ride() -> void:
	for child: Node in get_children():
		if child is ElevatorCarUI:
			remove_child(child)  # It gives the input back before the ride takes it.
			child.queue_free()
	if QuestsUI.other_panel_open(get_tree()) or PlaytestNotes.is_typing():
		return
	var note: Dictionary = _ride_due
	_ride_due = {}
	_riding = true
	var ride := ElevatorRideUI.open_over(self, float(note.height), note.stage == "counted")
	ride.tree_exited.connect(func() -> void:
		_riding = false
		_show_save_warning())


func _use_elevator(station: String) -> void:
	if _asleep_in_car():
		_toast(_asleep_line())
	elif station == "stool" and ElevatorTop.offered(GameState):
		# At dusk three cases stand open by the wall: the stool says where the trio is.
		var away: String = ElevatorLasts.line("stool") if ElevatorLasts.music(GameState.elevator_state, GameClock.get_hour()) else ""
		if away != "" and ElevatorCar.moving(GameState.elevator_state.car, GameClock.elapsed_days):
			_toast(away)  # The page is only for a car that stands.
		else:
			ElevatorCarUI.open_for(self, away)
	elif GameState.elevator_stage == ElevatorCase.TOP and station in [ElevatorTop.SEAT, ElevatorLasts.TRUNK]:
		# A second press by habit must not wipe Ansel's words: "Empty" is for whoever comes later.
		var reading: bool = station == ElevatorLasts.TRUNK and _toast_left > 0.0 and _hint.text == ElevatorLasts.trunk_words()
		if not _busy and not reading:
			_busy = true
			var what: String = ElevatorTop.TEA if station == ElevatorTop.SEAT else ElevatorLasts.TRUNK
			var answer: Variant = await FarmCommands.request(&"elevator_do", [what, "", ""])
			if is_inside_tree():
				_busy = false
				_toast(WellUI.said_by(answer))
	elif station == "desk" and GameState.elevator_stage == ElevatorCase.TOP:
		_toast(ElevatorLasts.line("hotel"))
	elif station == ElevatorTop.PLATE and ElevatorRooms.place_of_id(area.id) == ElevatorCase.TOP \
			and GameState.elevator_state["stage"] == ElevatorCase.TOP:
		if ElevatorTop.written(GameState.elevator_state):
			_toast(ElevatorTop.line("written"))
		else:
			ElevatorPlateUI.open_for(self)
	elif station == ElevatorQuests.RACK and GameState.elevator_state["second_at"] == "" \
			and GameState.elevator_stage == "ordered" and GameState.quest_state.has(ElevatorBottom.QUEST_ID):
		if not _busy:
			_busy = true
			var answer: Variant = await FarmCommands.request(&"elevator_leave", ["fetch", ""])
			if is_inside_tree():
				_busy = false
				_toast(WellUI.said_by(answer))
	elif station == ElevatorQuests.RACK and GameState.elevator_stage != "":
		ElevatorRackUI.open_for(self)
	elif station == "gate" and GameState.elevator_stage == "" and GameState.quest_state.has(ElevatorQuests.QUEST_ID):
		await _elevator_look(station)
	elif station in ["plate", "tubes", "bell", "keys"] and ElevatorCar.runs(GameState.elevator_state):
		await _elevator_look(station)
	elif station in ["port", "gauge"] and ElevatorCar.runs(GameState.elevator_state):
		if area.id == ElevatorRooms.CAR_ID and ElevatorCar.moving(GameState.elevator_state.car, GameClock.elapsed_days):
			_toast(ElevatorCar.line("moving"))
		else:
			ElevatorPortUI.open_for(self, station == "port")
	elif station == "card" and ElevatorCar.runs(GameState.elevator_state):
		if ElevatorMissing.open(GameState):
			ElevatorMissingUI.open_for(self)
		else:
			ElevatorSheetUI.open_for(self)
	elif station == "desk" and ElevatorSwap.open(GameState):
		if ElevatorSwap.asked(GameState):
			ElevatorDeskUI.open_for(self)
		else:
			_toast(ElevatorSwap.line("swap_filed"))
	elif station in ["tube", ElevatorMeeting.CASE] and ElevatorCar.runs(GameState.elevator_state):
		var page: String = ElevatorMeeting.page_for(GameState, ElevatorRooms.place_of_id(area.id))
		var told: String = ElevatorMeeting.told_line(GameState.elevator_state, ElevatorRooms.place_of_id(area.id))
		if page != "":
			ElevatorChoiceUI.open_for(self, page)
		elif station == ElevatorMeeting.CASE:
			await _elevator_look(station)
		else:
			_toast(told if told != "" else ElevatorRoom.say(station))
	elif not ElevatorCar.runs(GameState.elevator_state) or station not in ["gate", "call", "lever"]:
		_toast(ElevatorRoom.say(station))
	elif station == "gate" and _can_board:
		use_stairs("in")
	elif station == "lever":
		if ElevatorCar.moving(GameState.elevator_state.car, GameClock.elapsed_days):
			await _elevator_look(station)
		else:
			ElevatorCarUI.open_for(self)
	elif not _busy:
		_busy = true
		var place: String = ElevatorRooms.place_of_id(area.id)
		var answer: Variant = await FarmCommands.request(&"elevator_call", [place])
		if is_inside_tree():
			_busy = false
			_toast(WellUI.said_by(answer))


func _elevator_look(what: String) -> void:
	if _busy:
		return
	_busy = true
	var answer: Variant = await FarmCommands.request(&"elevator_look", [what])
	if is_inside_tree():
		_busy = false
		_toast(WellUI.said_by(answer))


## Slice 422: the Quiet House's lounge.
func _build_quiet_house_props() -> void:
	_torch.visible = false
	GameState.phone_message.connect(_toast)
	CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
	var room := QuietHouseRoom.new()
	_root.add_child(room)
	room.build(self)
	for station: String in QuietHouse.CELLS:
		_click(area.cell_to_world(QuietHouse.CELLS[station]), QuietHouseRoom.hint(station), room.visit if station == "philippa" else (room.visit_bertram if station == "bertram" else QuietUI.open_for.bind(self, station)), "quiet_house:" + station, true)
	room.fit_targets()
	GameState.side_changed.connect(refresh)
	GameState.quiet_changed.connect(refresh)
	refresh()


## Slice 510: Taddy Marrow's glass house. Each station says one line; from "met" on the bench and
## the beds open their pages (slice 511).
func _build_burrow_end_props() -> void:
	_torch.visible = false
	GameState.phone_message.connect(_toast)
	CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, 0.0)
	var room := BurrowEndRoom.new()
	_root.add_child(room)
	room.build(self)
	visit = BurrowEndVisit.new()
	room.add_child(visit)
	visit.build(self, room)
	BurrowEndKeeper.place(self, _root)  # Slice 515a.
	for station: String in BurrowEnd.CELLS:
		_click(area.cell_to_world(BurrowEnd.CELLS[station]), BurrowEndRoom.hint(station), _on_burrow_station.bind(station), "burrow_end:" + station, true)


## Left up long enough to read.
func _on_burrow_station(station: String) -> void:
	if visit.use(station):
		return
	if station == "cards" and BurrowCase.ORDER.find(GameState.burrow_end_stage) >= BurrowCase.ORDER.find("walkout") \
			and BurrowBookUI.open_for(self, station):
		return
	if station in [BurrowBedUI.BENCH, BurrowBedUI.BAYS] \
			and BurrowCase.ORDER.find(GameState.burrow_end_stage) >= BurrowCase.ORDER.find("met") \
			and BurrowBedUI.open_for(self, station):
		return
	if station == "back_room" and LabVisitUI.open_for(self, BurrowEnd.ID):
		return
	var text: String = BurrowCase.station_line(GameState, station)
	_toast(text)
	_toast_left = maxf(TOAST_SECONDS, text.length() * TIP_SECONDS_PER_CHAR)


## Slice 324: breakers, keypads, bulkhead panels, logs, stairs and the free-form props.
func _build_ruin_props() -> void:
	var press: String = Controls.prompt(&"interact")
	for breaker: Dictionary in area.breakers:
		var at: Vector3 = area.cell_to_world(breaker["cell"])
		var box: MeshInstance3D = TunnelLook.part(TunnelLook.box(Vector3(0.6, 0.9, 0.3)), at + Vector3(0.0, 0.9, 0.0), _mat(BREAKER_OFF_COLOR))
		_root.add_child(box)
		breaker_nodes[str(breaker["id"])] = box
		if CaveProps.cover(box, "breaker", Vector3.DOWN * 0.9):
			box.rotation.y = _face(breaker["cell"], box.get_node(NodePath(CaveProps.ART)) as Node3D)
		_root.add_child(TunnelLook.label("BREAKER: " + str(breaker["id"]).to_upper(), at + Vector3(0.0, 1.8, 0.0), BREAKER_ON_COLOR))
		_click(at, "Breaker: press %s to throw it." % press, _on_breaker.bind(str(breaker["id"])), "breaker:" + str(breaker["id"]))
	for keypad: Dictionary in area.keypads:
		var at: Vector3 = area.cell_to_world(keypad["cell"])
		puzzle_nodes.append({"node": _place("keypad", keypad["cell"], Vector3(0.4, 0.5, 0.2), KEYPAD_COLOR, 1.1), "door": keypad["door"]})
		_root.add_child(TunnelLook.label("KEYPAD", at + Vector3(0.0, 1.7, 0.0), KEYPAD_COLOR))
		_click(at, "Keypad: press %s to enter a code." % press, _on_keypad.bind(str(keypad["id"])), "keypad:" + str(keypad["id"]))
	for bulkhead: Dictionary in area.bulkheads:
		var at: Vector3 = area.cell_to_world(bulkhead["cell"])
		bulkhead_nodes[str(bulkhead["id"])] = _place("jack", bulkhead["cell"], Vector3(0.3, 1.0, 0.3), BULKHEAD_COLOR)
		var label: Label3D = TunnelLook.label("JAMMED", at + Vector3(0.0, 1.6, 0.0), BULKHEAD_COLOR.lightened(0.3))
		_root.add_child(label)
		bulkhead_labels[str(bulkhead["id"])] = label
		_click(at, "Jammed bulkhead: press %s to heave on it." % press, _on_bulkhead.bind(str(bulkhead["id"])), "bulkhead:" + str(bulkhead["id"]))
	for entry: Dictionary in area.logs:
		var at: Vector3 = area.cell_to_world(entry["cell"])
		var slate: MeshInstance3D = TunnelLook.part(TunnelLook.box(Vector3(0.5, 0.08, 0.4)), at + Vector3(0.0, 0.8, 0.0), _mat(LOG_COLOR))
		_root.add_child(slate)
		if CaveProps.cover(slate, "log", Vector3.DOWN * 0.8):
			slate.rotation.y = _face(entry["cell"], slate.get_node(NodePath(CaveProps.ART)) as Node3D)
		else:
			_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.2, 0.76, 0.2)), at + Vector3(0.0, 0.38, 0.0), _mat(WALL_COLOR)))
		log_nodes[str(entry["id"])] = slate
		var click := _click(at, "Log: press %s to read it." % press, _on_log.bind(str(entry["id"])), "log:" + str(entry["id"]))
		if entry.id == "greenhouse_terminal":
			# The top of the default box catches clicks aimed at the radish behind the slate.
			var shape := click.get_child(0) as CollisionShape3D
			(shape.shape as BoxShape3D).size = Vector3(1.2, 1.3, 1.2)
			shape.position.y = -0.35
	for stair: Dictionary in area.stairs:
		if ElevatorRooms.has(area.id):
			break  # The elevator's rooms draw and name their own stairs doors.
		var at: Vector3 = area.cell_to_world(stair["cell"])
		CrawlWalls.stairs(_root, at)
		var other: WalkArea = WalkArea.get_area(str(stair["to_area"]))
		var going: String = "UP" if other != null and other.id.ends_with("upper") else "DOWN"
		_root.add_child(TunnelLook.label("STAIRS " + going, at + Vector3(0.0, 1.8, 0.0), STAIRS_COLOR))
		_click(at, "Stairs: press %s to take them." % press, _on_stairs.bind(str(stair["id"])), "stairs:" + str(stair["id"]))
	for piece: Dictionary in area.scenery:
		var kind: String = str(piece.get("kind", ""))
		if not PROP_SIZES.has(kind):
			continue
		var size: Vector3 = PROP_SIZES[kind]
		_root.add_child(CaveProps.build(CaveProps.variant(kind, piece["cell"]) if kind == "crate" else kind, area.cell_to_world(piece["cell"]), size, PROP_COLORS[kind]))


func _build_side_doors() -> void:
	var press: String = Controls.prompt(&"interact")
	for entry: Dictionary in SideRooms.doors_of(area.id, true):
		var door_id: String = str(entry["id"])
		var end: Dictionary = SideRooms.end_in(entry, area.id)
		var at: Vector3 = area.cell_to_world(end["cell"])
		var text: String = str(end.get("text", "Door"))
		_side_door_clicks[door_id] = _click(at, "%s: press %s." % [text, press], _on_side_door.bind(door_id), "door:" + door_id, true)


func _click(at: Vector3, hint: String, on_click: Callable, target_key: String = "", check_reach: bool = false) -> Clickable:
	var click := Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = hint
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 2.0, 1.6)
	shape.shape = box
	click.add_child(shape)
	click.position = at + Vector3(0.0, 1.0, 0.0)
	on_click = PlaceSounds.with_lever(self, target_key, click, on_click)
	if check_reach:
		click.clicked.connect(func() -> void:
			if _near(at):
				on_click.call())
	else:
		click.clicked.connect(on_click)
	if target_key != "":
		_interactions[target_key] = [on_click, click]
	_root.add_child(click)
	return click


func _build_walker() -> void:
	camera = IsoCamera.new()
	camera.name = "IsoCamera"
	camera.ortho_size_m = 14.0
	add_child(camera)
	walker = PhobosWalker.new()
	walker.name = "Walker"
	walker.moon = MoonGravity.MARS
	walker.edge_m = 1000.0
	walker.stamina = stamina
	walker.slick_accel = SLICK_ACCEL if area.slippery else 0.0
	walker.camera = camera
	add_child(walker)
	var start: Vector2i = arrive_cell if arrive_cell.x >= 0 and not area.is_solid(arrive_cell) else area.spawn_cell
	arrive_cell = Vector2i(-1, -1)
	walker.position = area.cell_to_world(start)
	walker.model.in_cold = area.has_hazard("cold")
	walker.model.dress_suit(GameState.local_player_id)
	_torch = OmniLight3D.new()
	_torch.name = "Torch"
	_torch.position = Vector3(0.0, 1.8, 0.0)
	_torch.omni_range = state.light_reach_m()
	_torch.light_energy = 3.0
	walker.add_child(_torch)
	camera.target = walker
	camera.current = true


func _build_hud() -> void:
	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	_readout = Label.new()
	_readout.name = "HazardLabel"
	_readout.position = Vector2(16.0, 12.0)
	_readout.add_theme_font_size_override(&"font_size", 22)
	ui.add_child(_readout)
	PhoneZoom.over_world(_readout)
	_bar = StaminaBar.new()
	_bar.name = "StaminaBar"
	_bar.position = Vector2(16.0, 48.0)
	_bar.custom_minimum_size = Vector2(220.0, 18.0)
	_bar.size = Vector2(220.0, 18.0)
	ui.add_child(_bar)
	_readout.resized.connect(func() -> void: _bar.position.y = maxf(48.0, _readout.get_rect().end.y) if PhoneZoom.is_small() else 48.0)
	_hint = Label.new()
	_hint.name = "HintLabel"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -96.0
	_hint.offset_left = 16.0
	_hint.add_theme_font_size_override(&"font_size", 20)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.add_child(_hint)
	PhoneZoom.over_world(_hint)
	if area.id == VentMaze.ID:
		vent_map = VentMap.new(area)
		ui.add_child(vent_map)
		_update_map_trail()
		## Navigation level MAP_LEVEL reveals the map on arrival.
		if GameState.skill_level("navigation", GameState.local_player_id) >= MAP_LEVEL:
			_reveal_map(false)
	_build_keypad_panel(ui)
	log_panel = PanelContainer.new()
	log_panel.name = "LogPanel"
	log_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	log_panel.offset_top = 80.0
	log_panel.custom_minimum_size = Vector2(560.0, 0.0)
	log_panel.position.x -= 280.0
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.visible = false
	log_label = Label.new()
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.custom_minimum_size = Vector2(540.0, 0.0)
	log_label.add_theme_font_size_override(&"font_size", 18)
	log_panel.add_child(log_label)
	PhoneZoom.over_world(log_label)
	ui.add_child(log_panel)


## The keypad's small panel: four digits, typed or pressed, Enter, Clear and Close. In the modal group, so E is not
## taken for the world while it is up.
func _build_keypad_panel(ui: CanvasLayer) -> void:
	keypad_panel = PanelContainer.new()
	keypad_panel.name = "KeypadPanel"
	keypad_panel.add_to_group(QuestsUI.MODAL_GROUP)
	keypad_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	keypad_panel.visible = false
	var column := VBoxContainer.new()
	keypad_panel.add_child(column)
	var title := Label.new()
	title.text = "KEYPAD - ENTER CODE"
	column.add_child(title)
	keypad_entry = LineEdit.new()
	keypad_entry.name = "Code"
	keypad_entry.max_length = 4
	keypad_entry.placeholder_text = "0000"
	keypad_entry.custom_minimum_size = Vector2(160.0, 0.0)
	keypad_entry.text_submitted.connect(func(text: String) -> void: submit_code(text))
	column.add_child(keypad_entry)
	var digits := GridContainer.new()
	digits.columns = 5
	column.add_child(digits)
	keypad_digits.clear()
	for digit: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]:
		var button := Button.new()
		button.text = digit
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void: keypad_entry.text = (keypad_entry.text + digit).left(keypad_entry.max_length))
		digits.add_child(button)
		keypad_digits.append(button)
	var row := HBoxContainer.new()
	column.add_child(row)
	var enter := Button.new()
	enter.text = "Enter"
	enter.pressed.connect(func() -> void: submit_code(keypad_entry.text))
	row.add_child(enter)
	var clear := Button.new()
	clear.text = "Clear"
	clear.pressed.connect(func() -> void: keypad_entry.text = "")
	row.add_child(clear)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(close_keypad)
	row.add_child(close)
	ui.add_child(keypad_panel)


func _toast(text: String) -> void:
	if _hint == null:
		return
	_tips.replacing(_hint.text, _toast_left, text)
	_hint.text = text
	_toast_left = maxf(TOAST_SECONDS, text.length() * TIP_SECONDS_PER_CHAR)


## The stamina bar: a drawn Control, filled by the fraction left, red while exhausted.
class StaminaBar extends Control:
	var fraction: float = 1.0
	var exhausted: bool = false

	func set_stamina(stamina: Stamina) -> void:
		if fraction != stamina.fraction() or exhausted != stamina.exhausted:
			fraction = stamina.fraction()
			exhausted = stamina.exhausted
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.6))
		var fill: Color = Color(0.85, 0.25, 0.20) if exhausted else Color(0.35, 0.80, 0.40)
		draw_rect(Rect2(Vector2(2.0, 2.0), Vector2((size.x - 4.0) * fraction, size.y - 4.0)), fill)
