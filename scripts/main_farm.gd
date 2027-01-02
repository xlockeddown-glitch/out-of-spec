extends Node
## Composition root for the farm scene. Wires rover / GameState <-> HUD.
## Holds no gameplay rules of its own. Dispatches and audits come from
## GameState's phone log, so they survive scene swaps.

const TrackGates := preload("res://scripts/world/track_gates.gd")
const LookAround: GDScript = preload("res://scripts/world/look_around.gd")
const CuteProps := preload("res://scripts/world/cute_props.gd")

## Phone-log lines replayed into the HUD when the farm loads.
const LOG_REPLAY_LINES: int = 6
## Slice 326: how far from a frozen pool's edge the player can fish [PLACEHOLDER].
const FROST_FISH_REACH_M: float = 2.5
## Slice 425: the circle in each corner of a rover for the coffee truck's guard. It is more than
## CoffeeTruckView.INSIDE_M, or a corner inside the truck would never count.
const ROVER_CORNER_M: float = 0.15
## A dig key press counts as this screen's own for this long, ms.
const OWN_DIG_MS: int = 3000
## With the rover in the other scene, these only say where it is.
const ROVER_KEYS: Array[StringName] = [
	&"rover_forward", &"rover_reverse", &"rover_till", &"rover_zero_steering", &"rover_dig", &"rover_fill"]
## On foot, these only say so.
const FARM_KEYS: Array[StringName] = [
	&"interact", &"rover_till", &"rover_zero_steering", &"rover_dig", &"rover_fill", &"swap_scene"]
## On foot, these verbs of the rover only say so.
const ON_FOOT_REFUSED: Array[StringName] = [
	&"place_stone", &"block_stack", &"sell_lin", &"stone_kind", &"check_block", &"open_robots", &"survey", &"wheel_service",
	&"buy_1", &"buy_2", &"buy_3", &"buy_4", &"buy_5", &"buy_6", &"buy_7", &"buy_8", &"buy_9"]
## Slice 338: interact in your own rover with nothing in reach.
const NOTHING_TO_USE: String = "Nothing to use here. Drive up to a pad or a building."
## Slice 372: how near (x, z) a player stands to Bram or Dr. Lin to talk to them.
const NPC_TALK_REACH_M: float = NpcRounds.TALK_M
var _prompt_person: String = ""
var _prompt_said_at: int = 0
## A prompt still up is said again this often: the host may have refused or dropped it [PLACEHOLDER].
const PROMPT_AGAIN_MS: int = 3000
## How near (x, z) a walker stands to a placed prop to read it [PLACEHOLDER].
const PROP_REACH_M: float = 2.5
## How near (x, z) a walker stands to the middle of a ripe crop's cell to pick it [PLACEHOLDER].
const CROP_REACH_M: float = 1.8
const VERB_LOOK: String = "Look"  # [PLACEHOLDER]
const VERB_READ_PROBE: String = "Read the soil probe"
const SENTINEL_QUEST: String = "masa_sticky_catch"
const SENTINEL_LINE: String = "npcs/masa/quests/masa_sticky_catch_out"
const SENTINEL_OPENING: String = "Our tunnel logger counted eight quiet feet"
## The farm's seed and the Sentinel line last posted: a busy day can push it off the phone log.
static var _sentinel_told: String = ""
## Slice 338: the lights key on the farm, where the headlights switch themselves.
const HEADLIGHTS_AUTOMATIC: String = "The rover's headlights are automatic here: on at night and in storms."
## [PLACEHOLDER] A hint line comes again only after the rover moves this far, or this long.
const HINT_AGAIN_M: float = 5.0
const HINT_AGAIN_MSEC: int = 30000
## Bram's standards, in catalog order.
const BUY_ACTIONS: Array[StringName] = [
	&"buy_1", &"buy_2", &"buy_3", &"buy_4", &"buy_5", &"buy_6", &"buy_7", &"buy_8", &"buy_9"]
## A clicked prop's text stays in the hover label this long, like the dome's toast.
const INSPECT_SECONDS: float = 3.0
## A prop counts as pointed at when the mouse moved within this long before.
const MOUSE_MOVED_S: float = 0.5
## Long descriptions stay up longer.
const INSPECT_SECONDS_PER_CHAR: float = 0.04
## The prop whose inspect text also carries the plot's soil readings.
const SOIL_PROBE_PROP: String = "soil_moisture_probe"
const CISTERN_PROP: String = "water_cistern"
const WRING_SCENE: PackedScene = preload("res://ui/minigames/wring_the_blocks.tscn")
const SPOOL_SCENE: PackedScene = preload("res://ui/minigames/thread_the_spool.tscn")
const TractorSetup: GDScript = preload("res://scripts/ui/tractor_setup_ui.gd")
const TORQUE_SCENE: PackedScene = preload("res://ui/minigames/torque_to_spec.tscn")

## Within this far of the relay mast the Q check reads the dish; elsewhere, the
## rover's own steering encoder [PLACEHOLDER].
const DISH_REACH_M: float = 8.0
const DISH_ID: String = "relay_dish_azimuth"

var _gossamer_up: bool = false
## The blocks this screen has told about.
var _blocks_told: Array[Vector2i] = []
var _pockets_told: Array[Vector2i] = []
## The stone stock last told, and the kind of piece B builds.
var _stone_told: int = 0
var _pieces_told: int = 0
var _stone_kind: int = StonePieces.WALL
## Build mode for farm structures. Rotate is Z: R already zeroes the steering.
var _build_on: bool = false
var _build_kind: String = "fence"
var _build_rot: int = 0
var _build_carrying: bool = false
var _build_carry: Vector2i = Structures.NO_ORIGIN
var _build_record: Dictionary = {}
## On foot, the build cell is this far in front of the walker [PLACEHOLDER].
const BUILD_AHEAD_M: float = 2.0
## The ghost's rule check reruns at least this often [PLACEHOLDER].
const BUILD_RECHECK_MS: int = 250
var _build_key: String = ""
var _build_checked_ms: int = 0
var _build_why: String = ""
var _structures_view: StructuresView
var _last_band: int = DriftingSensor.Band.IN_BAND

@onready var _rover: RoverController = %Rover
## Other players' rovers shown on this farm: rover_id -> RoverController.
var _other_rovers: Dictionary = {}
@onready var _survey_line: SurveyLine = $WorldView/WorldViewport/World/SurveyLine
@onready var _hud: FieldPhoneHUD = %FieldPhoneHUD
@onready var _airlock: Clickable = %Airlock
@onready var _hover_hint: Label = %HoverHint
## The "[E] verb" label over what the interact key would use (VerbPrompt).
var _verb_prompt: VerbPrompt
var _toolbar: FarmToolbar
var _hint_foot: float = 0.0
var _hint_right: float = 0.0
var _north: NorthMark
var _shovel: FarmShovel
var _scenery: LookAround = LookAround.new()
## The fuel-can key's own verb. It never replaces E.
var _fuel_prompt: VerbPrompt
var _setup_prompt: VerbPrompt
var _dip_prompt: VerbPrompt
## Slice 1173: the farm line's answer to "what does the key do here?", kept for the prompt of the same
## frame, and where the player stood then. _asking_line is true only while _process asks.
var _kept_target: Dictionary = {}
var _kept_standing: Variant = null
var _asking_line: bool = false
## What the tractor offers right now, the first one in full.
var _offers: Array[Dictionary] = []
var _calibrate_prompt: VerbPrompt
## The rover this player just dipped. Its calibrate verb shows until they walk off.
var _fuel := RoverFuel.new()
@onready var _world_view: PhoneWorldView = $WorldView
@onready var _world_camera: Camera3D = $WorldView/WorldViewport/World/IsoCamera as Camera3D
@onready var _bram_bay: BramBay = %BramBay
## Ryan, 2026-11-22: "Pad by the airlock". Park here and press E to calibrate
## the tire gauge against the WD-1 without going into the dome.
@onready var _cal_pad: ParkingPad = %FieldCalPad
@onready var _tunnel_pad: ParkingPad = %TunnelPad
## The Flooded Aquifer's sinkhole and the pad on it (built in _ready, like the notice board).
var _aquifer_pad: ParkingPad
## The Colony Mine's gate on the plateau road and the pad on it (built in _ready): sealed until Bram's key.
var _mine_pad: ParkingPad
var _mine_gate_panels: Node3D
var _mine_gate_label: Label3D
## The Polar Ice Caves' ramp at the north edge (built in _ready): open to all, the warning is soft.
var _ice_pad: ParkingPad
var _valles_pad: ParkingPad
var _olympus_pad: ParkingPad
var _polar_pad: ParkingPad
var _maybe_pad: ParkingPad  # slice 376
var _claim_patch: ClaimPatch  # slice 381
var _well_site: WellSite  # slice 384
const BottleView: GDScript = preload("res://scripts/world/bottle_view.gd")
var _bottles: BottleView
var _boat: RiverBoat = null  # slice 1212
const SandView := preload("res://scripts/world/sand_view.gd")
const SandGame := preload("res://scripts/ui/sand_game.gd")
var _castles: SandView
var _bucket: SandGame
var _river_pump_site: RiverPumpSite  # slice 389
var _pucker_lake: PuckerLake  # slice 481
const FetchRound := preload("res://scripts/ui/fetch_round.gd")
const SkipRound: GDScript = preload("res://scripts/ui/skipping_round.gd")
var _skipping: SkipRound
const PitchRound := preload("res://scripts/ui/horseshoe_round.gd")
var _pitch: PitchRound
var _fetch: FetchRound
var _pucker_asking: bool = false  # slice 483: a job at the lake is out
var _groundfall_camp: GroundfallCamp  # slice 416
var _b_shift_hatch: BShiftHatch  # slice 420
var _sticks_bridge: SticksBridge  # slice 421
var _quiet_house_door: QuietHouseDoor  # slice 422
var _burrow_end_door: BurrowEndDoor  # slice 510
var _lots: Structures.Lots
var _umbra_camp: UmbraCamp
var _society: UmbraCast
var _umbra_sun_card: UmbraSunCard  # slice 562
var _quill_ship: QuillShip  # slice 408
var _star_scope: StarScope  # slice 453
var _ping_world: PingWorld  # slice 455
var _liar_world: LiarWorld  # slice 456
var _somewhere_world: SomewhereWorld  # slice 473
var _nana_world: NanaWorld  # slice 460
var _nana_home: NanaHome  # slice 462
var _barrel_site: BarrelSite  # slice 385
var _buying_meter: BuyingMeter  # slice 407
var _claim_lines: ClaimLines
const SURVEY_HINT_M: float = 60.0  # [PLACEHOLDER] how near the survey's next spot shows in the hint line
## The claim use E last asked for ("scoop", "hook", "board", "plant", "pull"), for the tests.
var _claim_used: String = ""
var _claim_asking: bool = false
var _ruin_pad: ParkingPad  # the colony ruin's airlock (slice 324)
var _crockery: CrockeryView
## The farm notice board and the pad by it (NoticeBoard), built in _ready.
var _notice_pad: ParkingPad

var _robots_ui: RobotsUI
var _shuttle_ui: ShuttleUI
var _landing: LandingDressing
var _job_board: JobBoardUI
var _basket: LinBasketUI
var _stall: BramStallUI
## Whether Bram's buttons were last drawn for the pad.
var _bram_pad: bool = false
## Wring the Blocks, made the first time J opens it.
var _wring_game: WringTheBlocks
var _spool_game: ThreadTheSpool
## The phone's Loom panel: its button and its key (open_loom) both open it.
var _loom_ui: LoomUI
var _torque_game: TorqueToSpec
## The co-op helper decided when the real farm round started, or "".
var _round_helper: String = ""
## Sum of the dug depths when last looked at, to tell a dig from a fill.
var _dug_depth: int = 0
## When this screen last pressed dig, so a snapshot or the other player's dig isn't ours.
var _dig_pressed_msec: int = -OWN_DIG_MS
## _say_now_and_then: each line's [rover position, msec] when it was last said.
var _hints_said: Dictionary[String, Array] = {}
var _walkers: FarmWalkers
const KiteView: GDScript = preload("res://scripts/world/kite_view.gd")
const KiteUI: GDScript = preload("res://scripts/ui/kite_ui.gd")
const GnatView: GDScript = preload("res://scripts/world/gnat_view.gd")
var _gnats: GnatView
var _kites: KiteView
var _snow: SnowPlayView
var _knocks: KnockStonesView
var _mugs: MugTraysView
var _eggs: EggRunsView
var _cores: CoreHalvesView
var _frost: FrostZippersView
var _asterisk: AsteriskSaysView
var _display: LinsDisplayView
var _grit: GritSieveView
var _radios: SayAgainChetView
var _rabbits: RabbitCrossingView
var _tortoises: TortoiseSpotsView
var _dew: DewTraysView
var _pollen: PollenPuffsView
var _wash: WashLineView
var _boats: PuffBoatView
var _sand: OldShapesView
var _forage: ForageView
var _glints: PickupGlint
var _pickup_target: Dictionary = {}
var _chosen_pickups: Array = []
var _nails: SurveyNailsView
var _meetings: MeetingsView
## Slice 336: route discs, the site beacon, the part, and the fit beacon.
var _tractor_markers: Node3D
var _tractor_shown_step: int = -1
## Slice 443: the way the dots show, where the player stood when it was laid, whether the world
## was there to ask, and the time to the next look at it.
var _tractor_way: Array[Vector2] = []
var _tractor_way_from: Vector2 = Vector2.INF
var _tractor_way_sure: bool = false
var _tractor_look_left: float = 0.1
var _animals: WildAnimals
## Slice 372: Bram and Dr. Lin walking their rounds on the farm.
var _npc_view: NpcView
var _diner: Node3D
var _tryout: TryoutCornerProps  # slice 1130: Nettie's corner and the inventions tried there
var _coffee_truck_view: CoffeeTruckView
var _pet_followers: Dictionary = {}
var _bram_line: String = ""
## Seconds left showing a clicked prop's text in the hover label.
var _inspect_left: float = 0.0
## The prop words last under the mouse, how long they still keep the bottom line, and how long
## the mouse has lain still: a prop the walk brings under a still mouse takes nothing over.
var _hover_said: String = ""
var _hover_left: float = 0.0
var _mouse_at: Vector2 = Vector2.INF
var _mouse_still_s: float = INF
## Ryan (2026-11-22): buying a standard takes two presses. The first press
## (key or button) arms the offer and shows the price; a second press on the
## same offer buys it. Leaving the bay or pressing another offer re-arms.
var _armed_standard: String = ""
## The zone the tunnel mouth leads to (data/zones.json).
const TUNNELS_ZONE: StringName = &"lava_tubes"
const AQUIFER_ZONE: StringName = &"flooded_aquifer"
const MINE_ZONE: StringName = &"colony_mine"
const ICE_ZONE: StringName = &"ice_caves"
const VALLES_ZONE: StringName = &"valles_marineris"
const OLYMPUS_ZONE: StringName = &"olympus_caves"
const POLAR_ZONE: StringName = &"polar_caps"

## This player asked to move the rover; the host said yes.
var _moving: bool = false
var _patch_pending: bool = false
var _asking_bank: bool = false
var _asking_circus: bool = false
var _move_granted: bool = false
## The game day the soft-gate warning was shown on at the tunnel mouth (-1: not
## shown); E again that day goes in. Getting out of the rover or leaving the pad
## clears it, and so does a new day.
var _tunnel_warned_day: int = -1


## [PLACEHOLDER] What the interact key does at each spot, for the prompt over it.
const VERB_NOTICE: String = "Read notices"
const VERB_CAL_PAD: String = "Calibrate"
const VERB_TUNNEL: String = "Enter tunnels"
const VERB_SINKHOLE: String = "Enter sinkhole"
const VERB_MINE_GATE: String = "Enter mine"
const VERB_COLONY_RUIN: String = "Walk into ruin"  # [PLACEHOLDER] slice 324
const VERB_ICE_RAMP: String = "Enter ice caves"
const VERB_VALLES_ROAD: String = "Take the canyon road"
const VERB_OLYMPUS_CLIMB: String = "Take the climb track"
const VERB_POLAR_TRACK: String = "Take the polar track"
const VERB_TRADE: String = "Trade with Bram"
const VERB_TERMINAL: String = "Open terminal"
const VERB_LARDER_HARVEST: String = "Collect Larder harvest"
const VERB_ROVER: String = "Get in rover"
const VERB_HOP_OFF: String = "Hop off"
## [PLACEHOLDER] Height above a spot's ground the prompt floats at, metres.
const VERB_HEIGHT_M: float = 2.2
## [PLACEHOLDER] The hint line at the foot of the world view: its font size (set here only).
const HINT_FONT_SIZE: int = 30
## [PLACEHOLDER] How far up from the bottom of the world view the hint line reaches, px;
## the verb prompt keeps clear of it.
const HINT_CLEAR_PX: float = 90.0
const OFFER_ACTIONS: Array[StringName] = RoverFuel.OFFER_ACTIONS
## Slice 336: discs along the errand, far enough apart to read at the farm zoom.
const TRACTOR_MARK_STEP_M: float = 2.5
## Off the way by this much, the dots are laid again from the player [PLACEHOLDER].
const TRACTOR_STRAY_M: float = 4.0
const TRACTOR_LOOK_S: float = 0.5
const TRACTOR_DISC_R_M: float = 0.3
const TRACTOR_DISC_H_M: float = 0.08
## Disc centre above the ground height the walker uses.
const TRACTOR_DISC_LIFT_M: float = 0.14
const TRACTOR_BEACON_R_M: float = 0.2
const TRACTOR_BEACON_H_M: float = 3.0
## The fit post starts above the parked cab.
const TRACTOR_FIT_LIFT_M: float = 2.2
const TRACTOR_PART_H_M: float = 0.38


func _exit_tree() -> void:
	if CoopWalkers.farm_walkers == _walkers:
		CoopWalkers.farm_walkers = null
	CoopWalkers.park_cart(GameState.local_player_id)
	CoopWalkers.step_off(GameState.local_player_id)
	if _prompt_person != "":
		FarmCommands.request(&"npc_prompt", [""])
	# A request for a walker's pose that the freed scene was waiting on never lands.
	CoopWalkers.asking = false


func _place_boulders() -> void:
	var none: Dictionary[Vector2i, int] = {}
	for child: Node in $WorldView/WorldViewport/World/Rocks.get_children():
		var rock := child as Node3D
		if rock == null or not FarmBoulders.ROCKS.has(rock.name):
			continue
		if not rock.has_meta(&"base_off"):
			var box: Vector4 = FarmBoulders.ROCKS[rock.name]
			rock.set_meta(&"base_off", rock.position.y - Terrain.height(Vector2(box.x, box.y), none, true))
		var at: Vector2 = FarmBoulders.position_of(rock.name)
		var off: float = rock.get_meta(&"base_off")
		rock.position = Vector3(at.x, Terrain.height(at, none, true) + off, at.y)


func _ready() -> void:
	GameState.farm_loaded.connect(_fuel.reset)
	GameSettings.apply_sound_volume()
	CuteProps.tunnel($WorldView/WorldViewport/World/TunnelMouth)
	CuteProps.cal_pad(_cal_pad, false)
	CuteProps.cal_pad(_tunnel_pad, true)
	GameState.world_seed_changed.connect(_place_boulders)
	_place_boulders()
	_rover.set_rover_id(CoopWalkers.driven_rover(GameState.local_player_id))
	_rover.steer_glitch_changed.connect(_hud.set_glitch)
	GlitchStickers.attach(self, $WorldView/WorldViewport/World)
	_rover.soil_grid.corners_grew.connect(func(id: String) -> void: _hud.push_log(Glitches.corners_note(GameState, id, GameClock.get_day_index())))
	var told_outside: String = SideRooms.take_told()
	if told_outside != "":
		_hud.push_log(told_outside)
	# Back from a side room, the ruin or The Maybe, leave the rover where it was parked.
	var from_side: Dictionary = SideRooms.take_arrival()
	# Taken here whatever the arrival below, so a load's pose is never applied to a later visit.
	var on_foot_again: bool = SaveGame.apply_pending_foot(SceneSwitcher.FARM_SCENE)
	if not from_side.is_empty():
		if not GameState.rover_is_away(_rover.rover_id):
			_rover.global_transform = ZoneDepth.arrive_at
		var side_spot: Vector3 = from_side["spot"]
		if side_spot.is_finite() and GameState.place_of(GameState.local_player_id) == ZonePresence.FARM:
			if FarmCommands.guest:
				CoopWalkers.went_out(side_spot.x, side_spot.z)
			else:
				CoopWalkers.stand(GameState.local_player_id, side_spot)
			# Walking out ends a loan. The arrival pose belonged to the borrowed tractor.
			_rover.set_rover_id(CoopWalkers.driven_rover(GameState.local_player_id))
		if from_side["word"] != "":
			_hud.push_log(from_side["word"])
	elif ColonyRuin.take_arrival():
		_leave_by_door(ColonyRuin.ID)
	elif MaybeShed.take_arrival():
		_leave_by_door(MaybeShed.ID)
	elif BShift.take_arrival():
		_climb_out_of_b_shift()
	elif QuietHouse.take_arrival():
		_leave_quiet_house()
	elif BurrowEnd.take_arrival():
		_leave_burrow_end()
	elif SingingCave.take_arrival():
		_leave_cave()
	elif not FarmCommands.guest:  # a guest waits for the host's word on where they stand
		if not on_foot_again:
			GameState.stand_at_dome_door(GameState.local_player_id)
	_sync_other_rovers()
	GameState.rovers_changed.connect(_sync_other_rovers)
	GameState.farm_loaded.connect(_on_farm_loaded_rovers)
	CoopWalkers.loan_changed.connect(_bind_driven_rover)
	CoopSession.late_answer.connect(_late_tube_entry)
	FarmCommands.answered.connect(_late_tube_entry)
	_build_sinkhole()
	_build_mine_gate()
	_build_colony_ruin()
	_maybe_pad = MaybeShed.build_pad()
	$WorldView/WorldViewport/World.add_child(MaybeShed.build_entrance())
	$WorldView/WorldViewport/World.add_child(_maybe_pad)
	_claim_patch = ClaimPatch.build()
	$WorldView/WorldViewport/World.add_child(_claim_patch)
	_well_site = WellSite.build()  # slice 384: refreshes itself on well_changed and load
	$WorldView/WorldViewport/World.add_child(_well_site)
	_river_pump_site = RiverPumpSite.build()  # slice 389: refreshes itself on river_changed and load
	$WorldView/WorldViewport/World.add_child(_river_pump_site)
	if Terrain.river_cut:
		_castles = SandView.new()
		$WorldView/WorldViewport/World.add_child(_castles)
		_bucket = SandGame.new()
		_hud.get_parent().add_child(_bucket)
		_bottles = BottleView.new()
		$WorldView/WorldViewport/World.add_child(_bottles)
		var chart := preload("res://scripts/ui/bottle_chart.gd").new()
		chart.world = _world_view
		chart.post = _bottles
		_hud.get_parent().add_child(chart)
		_boat = RiverBoat.new()
		_boat.site = _river_pump_site
		$WorldView/WorldViewport/World.add_child(_boat)
	_pucker_lake = PuckerLake.new()
	$WorldView/WorldViewport/World.add_child(_pucker_lake)
	if Terrain.pucker_cut:
		_skipping = SkipRound.new()
		_skipping.world = _world_view
		_skipping.beach = SkipRound.View.new()
		_pucker_lake.add_child(_skipping.beach)
		_hud.get_parent().add_child(_skipping)
	_pitch = PitchRound.new()
	_pitch.world = _world_view
	_pitch.floor_at = _prompt_floor
	_pitch.busy = func(gap: float) -> bool:
		return (_skipping != null and _skipping.visible) or (_fetch != null and (_fetch._held != null or _fetch._owner != "")) or (not _pickup_target.is_empty() and _away_m(_pickup_target) < gap)
	$WorldView/WorldViewport/World.add_child(_pitch.pit)
	_hud.get_parent().add_child(_pitch)
	_fetch = FetchRound.new()
	_fetch.world = _world_view
	_fetch.floor_at = _prompt_floor
	_fetch.beach_busy = func() -> bool: return _pitch.visible or (_skipping != null and _skipping.visible) or (_bottles != null and _bottles.target() >= 0)
	_hud.get_parent().add_child(_fetch)
	$WorldView/WorldViewport/World.add_child(CupboardCrack.build())
	$WorldView/WorldViewport/World.add_child(SnowBank.build())
	$WorldView/WorldViewport/World.add_child(CircusFront.build())
	_groundfall_camp = GroundfallCamp.build()  # slice 416: refreshes itself on groundfall_changed and load
	$WorldView/WorldViewport/World.add_child(_groundfall_camp)
	_b_shift_hatch = BShiftHatch.build()  # slice 420: refreshes itself on sticks_changed and load
	$WorldView/WorldViewport/World.add_child(_b_shift_hatch)
	_sticks_bridge = SticksBridge.build()  # slice 421: refreshes itself on sticks_changed and load
	_sticks_bridge.own_walker = _own_walker
	$WorldView/WorldViewport/World.add_child(_sticks_bridge)
	_quiet_house_door = QuietHouseDoor.build()  # slice 422: refreshes itself on quiet_changed and load
	$WorldView/WorldViewport/World.add_child(_quiet_house_door)
	$WorldView/WorldViewport/World.add_child(MailRing.build())  # slice 1198
	_burrow_end_door = BurrowEndDoor.build()  # slice 510: refreshes itself on burrow_end_changed and load
	$WorldView/WorldViewport/World.add_child(_burrow_end_door)
	_lots = Structures.Lots.new()
	_lots.own_walker = _own_walker
	$WorldView/WorldViewport/World.add_child(_lots)
	_umbra_camp = UmbraCamp.build()
	$WorldView/WorldViewport/World.add_child(_umbra_camp)
	GameState.quests_changed.connect(_open_umbra)
	GameState.umbra_changed.connect(_open_umbra)
	_open_umbra()
	# --- slice 562: the Sun card's picture, at an opened camp ---
	_umbra_sun_card = UmbraSunCard.new(_umbra_camp, _own_walker)
	add_child(_umbra_sun_card)
	# --- end slice 562 ---
	_quill_ship = QuillShip.build()  # slice 408: refreshes itself on second_changed and load
	$WorldView/WorldViewport/World.add_child(_quill_ship)
	_star_scope = StarScope.build()  # slice 453: refreshes itself on second_changed and load
	$WorldView/WorldViewport/World.add_child(_star_scope)
	$WorldView/WorldViewport/World.add_child(StarBoard.new())
	_ping_world = PingWorld.build()  # slice 455: refreshes itself on second_changed and load
	$WorldView/WorldViewport/World.add_child(_ping_world)
	_liar_world = LiarWorld.build()  # slice 456: the board that stays, by the road taken
	$WorldView/WorldViewport/World.add_child(_liar_world)
	_nana_world = NanaWorld.build()  # slice 460: the radio, the places Nana left and the cave's mouth
	$WorldView/WorldViewport/World.add_child(_nana_world)
	_nana_home = NanaHome.build()  # slice 462: Nana Bea by the ship, once she is out of the cave
	$WorldView/WorldViewport/World.add_child(_nana_home)
	_somewhere_world = SomewhereWorld.build()  # slice 473: the permanent Zero Stone and family choice
	$WorldView/WorldViewport/World.add_child(_somewhere_world)
	_barrel_site = BarrelSite.build()  # slice 385: follows the well and barrel on load and on change
	$WorldView/WorldViewport/World.add_child(_barrel_site)
	_airlock.add_child(DoorHiss.build())  # slice 405: puffs until the seal is greased
	_buying_meter = BuyingMeter.build()  # slice 407: BNH's meter by the notice board
	$WorldView/WorldViewport/World.add_child(_buying_meter)
	$WorldView/WorldViewport/World.add_child(WonkyColony.build(_show_inspect))  # the collapse: refreshes itself
	$WorldView/WorldViewport/World.add_child(HonestyTin.build(_show_inspect))  # slice 463: refreshes itself
	_claim_lines = ClaimLines.new()
	$WorldView/WorldViewport/World.add_child(_claim_lines)
	$WorldView/WorldViewport/World.add_child(SurveyPins.new())  # slice 406: refreshes itself
	_build_ice_ramp()
	_build_valles_road()
	_build_olympus_track()
	_build_polar_track()
	CuteFloors.lift($WorldView/WorldViewport/World)
	CuteNearLook.dress_sinkhole($WorldView/WorldViewport/World)
	_build_notice_board()
	_build_watch_board()
	_setup_hint_and_prompt()
	_rover.uplink_changed.connect(_on_uplink_changed)
	_rover.drift_changed.connect(_on_drift_changed)
	_rover.steering_zeroed.connect(_on_steering_zeroed)
	_rover.soil_tilled.connect(_on_soil_tilled)
	_rover.till_rejected.connect(_on_till_rejected)
	_rover.dig_rejected.connect(_on_dig_rejected)
	_rover.fill_rejected.connect(_on_fill_rejected)
	_rover.service_due.connect(_hud.push_log)
	GameState.terrain_changed.connect(_show_dug)
	GameState.terrain_changed.connect(_say_dug)
	_dug_depth = _total_dug()
	_blocks_told.assign(GameState.found_blocks.keys())
	GameState.blocks_changed.connect(_on_blocks_changed)
	_pockets_told.assign(GameState.found_pockets.keys())
	GameState.pockets_changed.connect(_on_pockets_changed)
	var pit_water := PitWaterView.new()
	pit_water.name = "PitWater"
	pit_water.changed.connect(_rover.leave_deep_water)
	$WorldView/WorldViewport/World.add_child(pit_water)
	$WorldView/WorldViewport/World.add_child(BiomeMarkers.new())
	$WorldView/WorldViewport/World.add_child(RoadLamps.new())
	$WorldView/WorldViewport/World.add_child(StationPlazas.new())
	$WorldView/WorldViewport/World.add_child(ExitSignposts.new())
	$WorldView/WorldViewport.add_to_group(ZoomLabel.WHOLE)
	$WorldView/WorldViewport/World.add_child(PlaceLabels.new())
	var road_surface := RoadSurface.new()
	road_surface.name = "RoadSurface"
	$WorldView/WorldViewport/World.add_child(road_surface)
	$WorldView/WorldViewport/World.add_child(RoadEdges.new())
	$WorldView/WorldViewport/World.add_child(BasaltDressing.new())
	$WorldView/WorldViewport/World.add_child(FrostDressing.new())
	var storm_look := StormLook.new()
	storm_look.environment_node = $WorldView/WorldViewport/World/WorldEnvironment
	$WorldView/WorldViewport/World.add_child(storm_look)
	$WorldView/WorldViewport/World.add_child(RelayArchLandmarks.new())
	$WorldView/WorldViewport/World.add_child(FarmYard.new())
	var landing := LandingDressing.new()
	$WorldView/WorldViewport/World.add_child(landing)
	var scatter := SurfaceScatter.new()
	scatter.name = "SurfaceScatter"
	$WorldView/WorldViewport/World.add_child(scatter)
	var near_fill := MapFillNear.new()
	near_fill.name = "MapFillNear"
	$WorldView/WorldViewport/World.add_child(near_fill)
	var env := EnvDressing.new()
	env.name = "EnvDressing"
	$WorldView/WorldViewport/World.add_child(env)
	OuterFill.install($WorldView/WorldViewport/World)
	if _castles != null:
		# Planting can move the sand, and none of these listens to crops.
		for redraw: Callable in [scatter._refresh, near_fill._refresh, $WorldView/WorldViewport/World/OuterFill._queue_refresh]:
			_castles.moved.connect(redraw)
	_scenery.install($WorldView/WorldViewport/World)
	FarmEdges.install($WorldView/WorldViewport/World, _rover.ground)
	FarmBorders.install($WorldView/WorldViewport/World, _rover.ground)
	GroundPieces.install($WorldView/WorldViewport/World, _rover.ground)
	var street := StreetKit.new()
	street.rover_spots = _rover_spots
	$WorldView/WorldViewport/World.add_child(street)
	var banks := Waterside.install($WorldView/WorldViewport/World, street)
	if _castles != null:
		for label: String in ["FarmEdges", "FarmBorders", "GroundPieces"]:
			var stones := $WorldView/WorldViewport/World.get_node_or_null(label) as FarmEdges
			if stones != null:
				_castles.moved.connect(stones._queue_refresh)
		_castles.moved.connect(street._refresh)
	var fronts := TownFronts.new()
	$WorldView/WorldViewport/World.add_child(fronts)
	# Loose stones and plants go from under a front, and come back with the open ground.
	for redraw: Callable in [scatter._refresh, near_fill._refresh, banks._refresh]:
		fronts.changed.connect(redraw)
		redraw.call_deferred()
	var curb := $WorldView/WorldViewport/World.get_node("RoadEdges") as RoadEdges
	fronts.changed.connect(curb.refresh)
	curb.refresh()
	for label: String in ["FarmEdges", "FarmBorders", "GroundPieces"]:
		var edges := $WorldView/WorldViewport/World.get_node_or_null(label) as FarmEdges
		if edges != null:
			fronts.changed.connect(edges._queue_refresh)
			edges._queue_refresh()
	_meetings = MeetingsView.new()
	_meetings.farm = self
	$WorldView/WorldViewport/World.add_child(_meetings)
	_nails = SurveyNailsView.new()
	_nails.message.connect(_hud.push_log)
	$WorldView/WorldViewport/World.add_child(_nails)
	_forage = ForageView.new()
	_forage.caption = _hover_hint
	_snow = SnowPlayView.new()
	_snow.build.connect(func(slot: int) -> void:
		var page := SnowPage.new()
		page.slot = slot
		_hover_hint.get_parent().add_child(page))
	_snow.line.connect(func(words: String) -> void: _hud.push_log(words))
	$WorldView/WorldViewport/World.add_child(_snow)
	_sand = OldShapesView.new()
	_sand.forage = _forage
	_forage.list_found.connect(SideCardUI.open_list.bind(self))
	$WorldView/WorldViewport/World.add_child(_forage)
	$WorldView/WorldViewport/World.add_child(_sand)
	_knocks = KnockStonesView.new()
	_knocks.forage = _forage
	$WorldView/WorldViewport/World.add_child(_knocks)
	_mugs = MugTraysView.new()
	$WorldView/WorldViewport/World.add_child(_mugs)
	var party := SetsParty.new()
	party.inspected.connect(_show_inspect)
	$WorldView/WorldViewport/World.add_child(party)
	var game_visitor := GameVisitor.new()
	game_visitor.inspected.connect(_show_inspect)
	$WorldView/WorldViewport/World.add_child(game_visitor)
	_eggs = EggRunsView.new()
	$WorldView/WorldViewport/World.add_child(_eggs)
	_cores = CoreHalvesView.new()
	$WorldView/WorldViewport/World.add_child(_cores)
	_frost = FrostZippersView.new()
	$WorldView/WorldViewport/World.add_child(_frost)
	_asterisk = AsteriskSaysView.new()
	$WorldView/WorldViewport/World.add_child(_asterisk)
	_display = LinsDisplayView.new()
	$WorldView/WorldViewport/World.add_child(_display)
	_grit = GritSieveView.new()
	$WorldView/WorldViewport/World.add_child(_grit)
	_radios = SayAgainChetView.new()
	$WorldView/WorldViewport/World.add_child(_radios)
	_rabbits = RabbitCrossingView.new()
	$WorldView/WorldViewport/World.add_child(_rabbits)
	_tortoises = TortoiseSpotsView.new()
	$WorldView/WorldViewport/World.add_child(_tortoises)
	_dew = DewTraysView.new()
	$WorldView/WorldViewport/World.add_child(_dew)
	_pollen = PollenPuffsView.new()
	$WorldView/WorldViewport/World.add_child(_pollen)
	_wash = WashLineView.new()
	$WorldView/WorldViewport/World.add_child(_wash)
	_boats = PuffBoatView.new()
	$WorldView/WorldViewport/World.add_child(_boats)
	$WorldView/WorldViewport/World/Sun.daylight_changed.connect(_forage.refresh)
	var stone_view := StonePiecesView.new()
	stone_view.name = "StonePieces"
	$WorldView/WorldViewport/World.add_child(stone_view)
	_structures_view = StructuresView.new()
	_structures_view.name = "Structures"
	_structures_view.said.connect(_show_inspect)
	$WorldView/WorldViewport/World.add_child(_structures_view)
	# Worn tracks from the roads to the story places that are open. Only drawn: it refreshes itself.
	$WorldView/WorldViewport/World.add_child(StoryTracks.new())
	GameState.structures_changed.connect(_paint_farm_sign)
	_paint_farm_sign()
	var gifts := StationGiftsView.new()
	gifts.said.connect(_show_inspect)
	gifts.local_spots = _coffee_truck_guard_spots
	$WorldView/WorldViewport/World.add_child(gifts)
	var board := ProjectBoard.new()
	board.local_spots = _coffee_truck_guard_spots
	$WorldView/WorldViewport/World.add_child(board)
	var footbridge := Footbridge.new()
	footbridge.local_spots = _coffee_truck_guard_spots
	footbridge.said.connect(_show_inspect)
	$WorldView/WorldViewport/World.add_child(footbridge)
	GameState.station_gifts_changed.connect(_name_station_gifts)
	_name_station_gifts()
	_stone_told = GameState.stone
	_pieces_told = GameState.stone_pieces.size()
	GameState.stone_changed.connect(_on_stone_changed)
	_rover.tilled_cell_used.connect(_on_tilled_cell_used)
	_hud.zero_steering_pressed.connect(_on_zero_pressed)
	_hud.slot_spool_pressed.connect(_on_slot_spool_pressed)
	_hud.wrap_encoder_pressed.connect(_on_wrap_encoder_pressed)
	_hud.enter_dome_pressed.connect(_go_to_dome)
	_airlock.clicked.connect(_go_to_dome)
	for prop: Inspectable in get_tree().get_nodes_in_group(Inspectable.GROUP):
		# Not the phone log: it keeps only a few lines, and prop clicks would
		# push dispatches and audits out of it.
		if prop.prop_id == SOIL_PROBE_PROP:
			# Ryan (2026-11-22): "both". The probe also reads out the plot.
			prop.inspected.connect(_read_probe.unbind(1))
			prop.verb = VERB_READ_PROBE
		elif prop.prop_id == CISTERN_PROP:
			prop.inspected.connect(func(_text: String) -> void:
				_show_inspect(GameState.cistern_card()))
		elif not prop.inspected.is_connected(_show_inspect):  # WonkyColony's come with it.
			prop.inspected.connect(_show_inspect)
	# Bound methods so the autoload drops them when this scene is freed.
	GameState.silk_changed.connect(_on_silk_changed)
	GameState.relay_changed.connect(_on_relay_changed)
	GameState.quests_changed.connect(_on_quests_changed)
	# Replay first, then listen: lines no phone has shown, and recent lines that are
	# not quest or job notices, so a scene change does not paint those again.
	_hud.replay_log(GameState.phone_replay_lines(LOG_REPLAY_LINES), GameState.phone_replay_times, GameState.phone_replay_unread)
	GameState.phone_message.connect(_log_phone_line)
	GameState.phone_line_waits.connect(_log_phone_line.bind(true))
	# After GameState's own morning, which rolls whether the Sentinel is out.
	GameClock.day_started.connect(_tell_sentinel.unbind(1))
	_tell_sentinel()
	GameState.skill_leveled.connect(_on_skill_leveled)
	SaveGame.save_failed.connect(_hud.push_log)
	SaveGame.saved.connect(_hud.push_log.bind("Saved."))
	GameState.rover_place_changed.connect(_on_rover_place_changed)
	GameState.credits_changed.connect(_on_credits_changed)
	GameState.one_use_changed.connect(_on_one_use_changed)
	GameState.ore_changed.connect(_on_ore_changed)
	GameState.credibility_changed.connect(_on_credibility_changed)
	GameState.lab_xp_changed.connect(_on_credibility_changed.bind(0))
	GameState.lifts_changed.connect(_on_credibility_changed.bind(0))
	_rover.ore_mined.connect(_on_ore_mined)
	_rover.boulder_hit.connect(_on_boulder_hit)
	_bram_bay.rover_entered.connect(_on_rover_entered_bay)
	_bram_bay.rover_exited.connect(_on_rover_exited_bay)
	_cal_pad.rover_entered.connect(_on_rover_entered_cal_pad)
	_tunnel_pad.rover_entered.connect(func() -> void: _hud.push_log("TUNNEL MOUTH: press " + Controls.prompt(&"interact") + " to enter."))
	_tunnel_pad.rover_exited.connect(func() -> void: _tunnel_warned_day = -1)
	_aquifer_pad.rover_entered.connect(func() -> void: _hud.push_log("SINKHOLE: press " + Controls.prompt(&"interact") + " to go down."))
	_aquifer_pad.rover_exited.connect(func() -> void: _tunnel_warned_day = -1)
	_mine_pad.rover_entered.connect(func() -> void: _hud.push_log("MINE GATE: " + ("press " + Controls.prompt(&"interact") + " to go in." if GameState.mine_gate_open else "sealed. Press " + Controls.prompt(&"interact") + " to try it.")))
	_mine_pad.rover_exited.connect(func() -> void: _tunnel_warned_day = -1)
	_maybe_pad.rover_entered.connect(func() -> void: _hud.push_log("The Maybe: stop, then press %s to visit." % Controls.prompt(&"interact")))  # [PLACEHOLDER]
	_claim_lines.stake_judged.connect(func(text: String) -> void: _hud.push_log(text))
	_ruin_pad.rover_entered.connect(func() -> void: _hud.push_log("%s: stop, then press %s to walk in." % [ColonyRuin.ENTRANCE_LABEL, Controls.prompt(&"interact")]))
	GameState.mine_changed.connect(_refresh_mine_gate)
	_ice_pad.rover_entered.connect(func() -> void: _hud.push_log("ICE RAMP: press " + Controls.prompt(&"interact") + " to go in."))
	_ice_pad.rover_exited.connect(func() -> void: _tunnel_warned_day = -1)
	_valles_pad.rover_entered.connect(func() -> void: _hud.push_log("CANYON ROAD: press " + Controls.prompt(&"interact") + " to drive to Valles Marineris."))
	_valles_pad.rover_exited.connect(func() -> void: _tunnel_warned_day = -1)
	_olympus_pad.rover_entered.connect(func() -> void: _hud.push_log("CLIMB TRACK: press " + Controls.prompt(&"interact") + " to drive to the Olympus Mons caves."))
	_olympus_pad.rover_exited.connect(func() -> void: _tunnel_warned_day = -1)
	_polar_pad.rover_entered.connect(func() -> void: _hud.push_log("POLAR TRACK: press " + Controls.prompt(&"interact") + " to drive to the Polar Caps."))
	_polar_pad.rover_exited.connect(func() -> void: _tunnel_warned_day = -1)
	_notice_pad.rover_entered.connect(func() -> void: _hud.push_log("FARM NOTICE BOARD: press " + Controls.prompt(&"interact") + " to read it."))
	_hud.trade_pressed.connect(_try_trade)
	_hud.sell_pressed.connect(_sell_to_lin)
	_hud.wheel_service_pressed.connect(_try_wheel_service)
	_hud.fuel_can_pressed.connect(_buy_can_from_phone)
	GameState.wheels_changed.connect(_on_wheels_changed)
	GameState.workshop_changed.connect(_on_wheels_changed)
	_hud.buy_standard_pressed.connect(_try_buy_standard)
	_hud.accept_job_pressed.connect(_try_accept_job)
	GameState.jobs_changed.connect(_refresh_jobs_hud)
	# The next-slot note on the job list follows the lab level.
	GameState.lab_xp_changed.connect(_refresh_jobs_hud)
	# Buying or sending away a standard, or a band change, changes which
	# offers can be accepted.
	GameState.upgrades_changed.connect(_refresh_jobs_hud)
	GameState.oirm_changed.connect(_refresh_jobs_hud)
	GameState.credibility_changed.connect(_refresh_jobs_hud.unbind(1))

	# Once per game run, and not saved: a line that points to the controls guide.
	Controls.tell_once(_hud)
	var relay_name: String = _rover.satellite_relay.relay_name if _rover.satellite_relay else "NO RELAY"
	_hud.configure(relay_name, _rover.steering.mpe, _rover.steering.acceptance_ratio)
	_walkers = FarmWalkers.new()
	_walkers.shovel = _shovel
	_walkers.rover = _rover
	_walkers.camera = $WorldView/WorldViewport/World/IsoCamera
	_walkers.rover_for_id = rover_node_for_id
	_walkers.other_rovers = other_rover_nodes
	CoopWalkers.farm_walkers = _walkers
	$WorldView/WorldViewport/World.add_child(_walkers)
	_kites = KiteView.new()
	_kites.walkers = _walkers
	$WorldView/WorldViewport/World.add_child(_kites)
	_kites.rack.input_event.connect(_rack_click)
	_gnats = GnatView.new()
	_gnats.walkers = _walkers
	_gnats.line.connect(_hud.push_log)
	_gnats.can_show = _hud.is_visible_in_tree
	$WorldView/WorldViewport/World.add_child(_gnats)
	var gates := TrackGates.new()
	gates.street = street
	gates.gnats = _gnats
	$WorldView/WorldViewport/World.add_child(gates)
	if _castles != null:
		_castles.moved.connect(gates._queue_refresh)
	$WorldView/WorldViewport/World.add_child(TodayNotes.new(self))
	# The views have already connected, so the batch sees the same rows as the drawings.
	var capacity := 3 + CoreHalves.COUNT + FrostZippers.COUNT + AsteriskSays.COUNT + LinsDisplay.COUNT + GritSieve.COUNT + SayAgainChet.COUNT + RabbitCrossing.COUNT + TortoiseSpots.COUNT + DewTrays.COUNT + PollenPuffs.COUNT + WashLine.COUNT + PuffBoat.COUNT + EggRuns.COUNT + MugTrays.COUNT + KnockStones.COUNT + SurveyNails.COUNT + BottleView.Rules.HOURS.size() + SkipRound.View.Rules.COUNT + GnatView.TIPS.size()
	for spec: Dictionary in Forage.KINDS.values():
		capacity += spec.spots
	_glints = PickupGlint.new(capacity, _show_pickups)
	$WorldView/WorldViewport/World.add_child(_glints)
	for changed: Signal in [GameState.core_halves_changed,GameState.frost_zippers_changed, GameState.asterisk_says_changed, GameState.lins_display_changed, GameState.grit_sieve_changed, GameState.say_again_chet_changed, GameState.rabbit_crossings_changed, GameState.tortoise_days_changed, GameState.dew_trays_changed, GameState.pollen_puffs_changed, GameState.wash_lines_changed, GameState.puff_boats_changed, GameState.egg_runs_changed, GameState.mug_trays_changed, GameState.knock_stones_changed, GameState.old_shapes_changed, GameState.forage_changed, GameState.nails_changed, GameState.bottles_changed,
			GameState.skipping_changed, GameState.gnats_changed]:
		changed.connect(_glints.refresh)
	_umbra_sun_card.pings = PingMarkers.make(ZonePresence.FARM, 0, _world_camera, _walkers.pet_target)
	$WorldView/WorldViewport/World.add_child(_umbra_sun_card.pings)
	_umbra_sun_card.process_priority = 1  # After this frame's arrows.
	_animals = WildAnimals.new()
	_lots.animals = _animals
	$WorldView/WorldViewport/World.add_child(_animals)
	$WorldView/WorldViewport/World.add_child(FarmSounds.build(_rover))
	_umbra_camp.add_child(UmbraSounds.at_camp(_umbra_camp,
		func() -> Vector3: return FarmSounds.ear_of(_umbra_camp, _rover)))
	$WorldView/WorldViewport/World.add_child(PuckerSounds.build(_rover))
	_npc_view = NpcView.make(NpcRounds.FARM)
	$WorldView/WorldViewport/World.add_child(_npc_view)
	_npc_view.sync(0.0)
	var fence := preload("res://scripts/world/field_fence.gd").new()
	fence.walkers = _walkers
	fence.people = _npc_view
	fence.pets = _pet_followers
	fence.animals = _animals
	$WorldView/WorldViewport/World.add_child(fence)
	_coffee_truck_view = CoffeeTruckView.make()
	_coffee_truck_view.local_spots = _coffee_truck_guard_spots
	$WorldView/WorldViewport/World.add_child(_coffee_truck_view)
	_diner = preload("res://scripts/world/diner_counter.gd").new()
	$WorldView/WorldViewport/World.add_child(_diner)
	_tryout = TryoutCornerProps.new()
	$WorldView/WorldViewport/World.add_child(_tryout)
	# The walking Bram is the one Bram: hide the one drawn standing in the bay model and
	# its greybox stand-ins (hidden with the model loaded, but not when it fails to).
	var bay_model: ModelSlot = _bram_bay.get_node_or_null(^"Visual") as ModelSlot
	if bay_model != null:
		bay_model.set_part_visible("bram", false)
		for stand_in: StringName in [&"BramBody", &"BramHead"]:
			var part: Node3D = bay_model.get_node_or_null(NodePath(stand_in)) as Node3D
			if part != null:
				part.visible = false
	pit_water.changed.connect(_walkers.leave_deep_water)
	_show_dug()
	_last_band = _rover.get_drift_band()
	_gossamer_up = GameState.gossamer_link_up()
	_rover.broadcast_state()
	_refresh_relay_hud()
	_hud.set_credits(GameState.credits)
	_hud.set_ore(GameState.crystal_ore)
	_hud.set_credibility(GameState.credibility_text(), GameState.contract_phone_text(), GameState.lab_card_text())
	_hud.set_gauge_set(GaugeSet.text(GameState.gauge_pieces()))
	_refresh_jobs_hud()
	var pause := PauseUI.new()
	_hud.get_parent().add_child(pause)
	_hud.get_parent().move_child(pause, 0)
	_hud.get_parent().add_child(SkillsUI.new())
	_hud.get_parent().add_child(TagOutUI.new())
	# The red tags, on the instruments that stand on the farm [PLACEHOLDER spots].
	RedTag.hang($WorldView/WorldViewport/World/SoilProbeModel, GameState.SOIL_PROBE_ID, Vector3(0.0, 1.3, -0.25), 1.6)
	RedTag.hang($WorldView/WorldViewport/World/HangingFieldScalePost, GameState.HANGING_SCALE_ID, Vector3(0.18, 1.0, 0.2), 1.4)
	RedTag.hang($WorldView/WorldViewport/World/SatelliteRelay, GameState.DISH_ID, SatelliteRelay.TAG_AT, 4.0, 45.0).rotation_degrees.x = SatelliteRelay.TAG_LEAN_DEG
	_hud.get_parent().add_child(ToolRollUI.new())
	_hud.get_parent().add_child(NotebookUI.new())
	var picker := PickerUI.new()
	picker.line.connect(_hud.push_log)
	_hud.get_parent().add_child(picker)
	_hud.get_parent().add_child(ChapterWatch.new())
	_hud.get_parent().add_child(ControlsGuideUI.new())
	_hud.get_parent().add_child(QuestsUI.new())
	_hud.get_parent().add_child(CoopUI.new())
	var actions := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
	actions.build_label = _build_label
	actions.pick_job = _pick_job
	actions.nearby = here_actions
	actions.check_here = _here_problem
	actions.use_here = _use_here
	_hud.get_parent().add_child(actions)
	_hud.get_parent().add_child(PetsUI.new(_nearby_tame_species))
	var long_list := LongListUI.new()
	long_list.put_up.connect(_put_up_showpiece)
	_hud.get_parent().add_child(long_list)
	OwnMoonView.install($WorldView/WorldViewport/World, _hud.get_parent(), _show_inspect)
	_say_if_away()
	_shuttle_ui = ShuttleUI.new()
	_hud.get_parent().add_child(_shuttle_ui)
	_landing = landing
	var pad_shuttle := PadShuttle.new()
	pad_shuttle.landing = landing
	pad_shuttle.walkers = _walkers
	pad_shuttle.rovers = func() -> Array: return [_rover] + other_rover_nodes()
	$WorldView/WorldViewport/World.add_child(pad_shuttle)
	var export_launch := ExportLaunch.new()  # the first silk export's rocket, on the live change only
	export_launch.camera = _world_camera as IsoCamera
	export_launch.said.connect(_hud.push_log)
	$WorldView/WorldViewport/World.add_child(export_launch)
	pad_shuttle.launch = export_launch  # it lands where the shuttle is parked
	landing.terminal_click.clicked.connect(_open_shuttle_terminal)
	landing.terminal_click.verb = VERB_TERMINAL
	_robots_ui = RobotsUI.new()
	_robots_ui.play_setup = _play_joint_setup
	_robots_ui.stopped = _rover.is_stopped
	_hud.get_parent().add_child(_robots_ui)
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
	var robot_stand := RobotStand.new()
	robot_stand.name = "RobotStand"
	robot_stand.position = RobotStand.AT
	_bram_bay.get_parent().add_child(robot_stand)
	_job_board = JobBoardUI.new()
	_hud.get_parent().add_child(_job_board)
	_basket = LinBasketUI.new()
	_hud.get_parent().add_child(_basket)
	_stall = BramStallUI.new()
	_stall.service = _service_at_stall
	_stall.calibrate = _ride_at_stall
	_stall.calibrate_pins = _board_at_stall.bind(true)
	_hud.get_parent().add_child(_stall)
	for sheet: OfferSheet in [_stall, _job_board, _basket]:
		sheet.visibility_changed.connect(_hud.follow_sheet.bind(sheet))
	FarmPumpUI.install(_bram_bay.get_parent(), _hud.get_parent(), verb_target)
	HouseCallProps.install(_bram_bay.get_parent())
	HouseCallUI.install(_hud.get_parent(), verb_target)
	_tractor_markers = Node3D.new()
	_tractor_markers.name = "TractorRouteMarkers"
	$WorldView/WorldViewport/World.add_child(_tractor_markers)
	GameState.tractor_job_changed.connect(_refresh_tractor_markers)
	_refresh_tractor_markers()
	# Which Way: the pinned quest's arrow, drawn under the phone and every panel.
	var guide: QuestGuide = QuestGuide.make(_hud, _world_camera as IsoCamera)
	_hud.get_parent().add_child(guide)
	_hud.get_parent().move_child(guide, _hud.get_index())
	_north = NorthMark.make(_hud, _world_camera as IsoCamera)
	_north.item_rect_changed.connect(_fit_hint)
	_hud.get_parent().add_child(_north)
	_hud.get_parent().move_child(_north, _hud.get_index())


## The hint line is centred, bigger and in Scope ink; the verb prompt floats over the target.
func _setup_hint_and_prompt() -> void:
	_toolbar = FarmToolbar.new()
	_toolbar.battery_flat.connect(_show_inspect.bind("Battery's flat. It fills up overnight."))
	_toolbar.rows_changed.connect(func() -> void:
		_north._stand_by_phone()
		_fit_hint())
	_hover_hint.get_parent().add_child(_toolbar)
	_shovel = FarmShovel.new()
	_shovel.bar = _toolbar
	_shovel.refused.connect(_on_shovel_refused)
	_shovel.digging.connect(func() -> void: _dig_pressed_msec = Time.get_ticks_msec())
	add_child(_shovel)
	$WorldView/WorldViewport/World/DigOutline.shovel = _shovel
	_hint_foot = _hover_hint.offset_bottom
	PhoneZoom.over_world(_hover_hint)
	_hint_right = _hover_hint.offset_right - NorthMark.BOX_PX
	_hover_hint.add_theme_color_override(&"font_color", ScopeTheme.INK)
	_hover_hint.add_theme_color_override(&"font_outline_color", ScopeTheme.SHADOW)
	_hover_hint.add_theme_font_size_override(&"font_size", HINT_FONT_SIZE)
	_hud.resized.connect(_fit_hint)
	get_tree().root.size_changed.connect(_fit_hint)
	GameSettings.bus().phone_changed.connect(_fit_hint)
	_fit_hint()
	HintChip.behind(_hover_hint).add_to_group(ZoomLabel.COVER)
	_cal_pad.verb = VERB_CAL_PAD
	_tunnel_pad.verb = VERB_TUNNEL
	_aquifer_pad.verb = VERB_SINKHOLE
	_mine_pad.verb = VERB_MINE_GATE
	_ruin_pad.verb = VERB_COLONY_RUIN
	_ice_pad.verb = VERB_ICE_RAMP
	_valles_pad.verb = VERB_VALLES_ROAD
	_olympus_pad.verb = VERB_OLYMPUS_CLIMB
	_polar_pad.verb = VERB_POLAR_TRACK
	_bram_bay.verb = VERB_TRADE
	_notice_pad.verb = VERB_NOTICE
	_verb_prompt = VerbPrompt.new()
	_verb_prompt.gui_input.connect(_click_scenery_prompt)
	_verb_prompt.floor_px = _hint_clear()
	_verb_prompt.label_camera = _world_camera
	_hover_hint.get_parent().add_child(_verb_prompt)
	_fuel_prompt = VerbPrompt.new()
	_fuel_prompt.name = "FuelVerbPrompt"
	_fuel_prompt.floor_px = _hint_clear()
	_fuel_prompt.label_camera = _world_camera
	_hover_hint.get_parent().add_child(_fuel_prompt)
	_dip_prompt = VerbPrompt.new()
	_calibrate_prompt = VerbPrompt.new()
	_setup_prompt = VerbPrompt.new()
	for prompt: VerbPrompt in [_dip_prompt, _calibrate_prompt, _setup_prompt]:
		prompt.floor_px = _fuel_prompt.floor_px
		prompt.label_camera = _world_camera
		_hover_hint.get_parent().add_child(prompt)


## Why the rover this player is in (their own, or the one they ride) will not move, or "".
func _flat_text() -> String:
	if CoopWalkers.on_foot():
		return ""
	var own: String = GameState.local_player_id
	var rover_id: String = CoopWalkers.riding_rover(own) if CoopWalkers.is_riding(own) else _rover.rover_id
	if GolfCart.owner_of(rover_id) != "" or GameState.rover_is_away(rover_id) or not RoverFuel.is_empty(GameState.rover_fuel_liters(rover_id)):
		return ""
	return RoverController.flat_line()


## Slice 336: rebuilds the errand markers for the current step.
func _refresh_tractor_markers() -> void:
	if _tractor_markers == null:
		return
	for child: Node in _tractor_markers.get_children():
		_tractor_markers.remove_child(child)
		child.queue_free()
	_tractor_shown_step = GameState.tractor_job
	_tractor_way = []
	if GameState.local_player_id != GameState.HOST_PLAYER_ID:
		return
	var step: int = GameState.tractor_job
	if step <= GameState.TRACTOR_JOB_PICK_UP:
		_tractor_show_part()
		if _tractor_wants_way():
			_tractor_show_route()
	elif step == GameState.TRACTOR_JOB_FIT:
		_tractor_show_fit_beacon()


## Whether the dots lead the way now: until the player is at the pad.
func _tractor_wants_way() -> bool:
	if GameState.local_player_id != GameState.HOST_PLAYER_ID or GameState.tractor_job > GameState.TRACTOR_JOB_PICK_UP:
		return false
	return _tractor_from().distance_to(GameState.tractor_errand_at()) > GameState.TRACTOR_REACH_M


## Where the way starts: at the player's feet, or by the tractor while they are not on foot.
func _tractor_from() -> Vector2:
	var me: Vector2 = _walkers.own_at() if is_instance_valid(_walkers) else Vector2.INF
	if me != Vector2.INF:
		return me
	var origin: Vector3 = GameState.parked_rover_transform(GameState.ROVER).origin
	return Vector2(origin.x, origin.z)


## Twice a second: lays the dots again when the player has left the way, when something now
## stands in it, and once when the world is first there to ask.
func _tend_tractor_way(delta: float) -> void:
	_tractor_look_left -= delta
	if _tractor_look_left > 0.0 or GameState.tractor_job > GameState.TRACTOR_JOB_PICK_UP:
		return
	_tractor_look_left = TRACTOR_LOOK_S
	var wants: bool = _tractor_wants_way()
	if wants != not _tractor_way.is_empty():
		_refresh_tractor_markers()
		return
	if not wants:
		return
	var me: Vector2 = _tractor_from()
	if not _tractor_way_sure or ErrandPath.off_way_m(_tractor_way, me) > TRACTOR_STRAY_M:
		_tractor_way_sure = true
		_refresh_tractor_markers()
	elif me.distance_to(_tractor_way_from) > TRACTOR_STRAY_M:
		var space: PhysicsDirectSpaceState3D = _walking_space()
		for i: int in range(_tractor_way.size() - 1):
			if space != null and not ErrandPath.is_clear(space, _tractor_way[i], _tractor_way[i + 1]):
				_refresh_tractor_markers()
				return


func _walking_space() -> PhysicsDirectSpaceState3D:
	return _rover.get_world_3d().direct_space_state if is_instance_valid(_rover) and _rover.is_inside_tree() else null


## Points about every `step_m` along the route, including the start of the first leg.
func _tractor_route_samples(route: Array[Vector2], step_m: float) -> Array[Vector2]:
	var samples: Array[Vector2] = []
	if route.is_empty() or step_m <= 0.0:
		return samples
	samples.append(route[0])
	var next_m: float = step_m
	var walked_m: float = 0.0
	for i: int in range(route.size() - 1):
		var a: Vector2 = route[i]
		var b: Vector2 = route[i + 1]
		var leg_m: float = a.distance_to(b)
		if leg_m <= 0.001:
			continue
		while next_m <= walked_m + leg_m + 0.001:
			var along: float = clampf((next_m - walked_m) / leg_m, 0.0, 1.0)
			var at: Vector2 = a.lerp(b, along)
			if samples.back().distance_squared_to(at) > 0.01:
				samples.append(at)
			next_m += step_m
		walked_m += leg_m
	return samples


func _tractor_flat_mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


func _tractor_glow_mat(color: Color) -> StandardMaterial3D:
	var material := _tractor_flat_mat(color)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 2.5
	return material


func _tractor_add(mesh: Mesh, material: Material, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	_tractor_markers.add_child(node)


func _tractor_ground(at: Vector2) -> float:
	return Terrain.height(at, GameState.dug)


func _tractor_disc(at: Vector2, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = TRACTOR_DISC_R_M
	mesh.bottom_radius = TRACTOR_DISC_R_M
	mesh.height = TRACTOR_DISC_H_M
	mesh.radial_segments = 10
	_tractor_add(mesh, material, Vector3(at.x, _tractor_ground(at) + TRACTOR_DISC_LIFT_M, at.y))


## `base_y` is the bottom of the post.
func _tractor_beacon(at: Vector2, base_y: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = TRACTOR_BEACON_R_M
	mesh.bottom_radius = TRACTOR_BEACON_R_M
	mesh.height = TRACTOR_BEACON_H_M
	mesh.radial_segments = 8
	_tractor_add(mesh, material, Vector3(at.x, base_y + TRACTOR_BEACON_H_M * 0.5, at.y))


func _tractor_show_route() -> void:
	var disc_mat: StandardMaterial3D = _tractor_flat_mat(Color(1.0, 0.9, 0.2))
	_tractor_way_from = _tractor_from()
	_tractor_way = ErrandPath.find(_walking_space(), _tractor_way_from, GameState.tractor_errand_at())
	for at: Vector2 in _tractor_route_samples(_tractor_way, TRACTOR_MARK_STEP_M):
		_tractor_disc(at, disc_mat)


func _tractor_show_part() -> void:
	var site: Vector2 = GameState.tractor_errand_at()
	if site == Vector2.INF:
		return
	var ground: float = _tractor_ground(site)
	var body := CylinderMesh.new()
	body.top_radius = 0.12
	body.bottom_radius = 0.17
	body.height = TRACTOR_PART_H_M
	body.radial_segments = 12
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.62, 0.64, 0.66)
	steel.metallic = 0.75
	steel.roughness = 0.32
	_tractor_add(body, steel, Vector3(site.x, ground + TRACTOR_PART_H_M * 0.5 + 0.02, site.y))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.16
	ring.outer_radius = 0.30
	ring.rings = 8
	ring.ring_segments = 12
	_tractor_add(ring, _tractor_glow_mat(Color(1.0, 0.88, 0.05)), Vector3(site.x, ground + TRACTOR_PART_H_M * 0.62, site.y))
	_tractor_beacon(site, ground + TRACTOR_PART_H_M + 0.06, _tractor_glow_mat(Color(1.0, 0.72, 0.12)))


func _tractor_show_fit_beacon() -> void:
	var origin: Vector3 = _rover.global_position if is_instance_valid(_rover) else GameState.parked_rover_transform(GameState.ROVER).origin
	_tractor_beacon(Vector2(origin.x, origin.z), origin.y + TRACTOR_FIT_LIFT_M, _tractor_glow_mat(Color(1.0, 0.72, 0.12)))


## Slice 336: the E verb of the tractor job where the player stands, or {}.
func _tractor_target() -> Dictionary:
	if not CoopWalkers.is_out_on_farm(GameState.local_player_id) or GameState.local_player_id != GameState.HOST_PLAYER_ID or CoopWalkers.driving.has(GameState.local_player_id):
		return {}
	var pose: Array = CoopWalkers.out.get(GameState.local_player_id, [])
	if pose.size() < 3:
		return {}
	var at := Vector3(float(pose[0]), float(pose[1]), float(pose[2]))
	if GameState.tractor_job == GameState.TRACTOR_JOB_PICK_UP:
		var site: Vector2 = GameState.tractor_errand_at()
		if site != Vector2.INF and Vector2(at.x, at.z).distance_to(site) <= GameState.TRACTOR_REACH_M:
			return {"at": Vector3(site.x, at.y, site.y), "verb": "Pick up the %s" % GameState.TRACTOR_PART_NAME, "action": &"interact"}
	elif GameState.tractor_job in [GameState.TRACTOR_JOB_INVENTORY, GameState.TRACTOR_JOB_FIT] and _walkers != null and _walkers.rover_in_reach():
		return {"at": _rover.global_position, "verb": "Fit the %s" % GameState.TRACTOR_PART_NAME, "action": &"interact"}
	return {}


## "" when the fit succeeded: tractor_fit already posted TRACTOR_FITTED_LINE, and the HUD hears phone_message.
static func tractor_result_line(picking: bool, problem: String) -> String:
	if problem != "":
		return "ROVER: " + problem
	if picking:
		return "ROVER: Picked up the %s." % GameState.TRACTOR_PART_NAME
	return ""


## Slice 336: E at the errand place picks the part up; E at the tractor fits it.
func _tractor_interact() -> void:
	var target: Dictionary = _tractor_target()
	if target.is_empty():
		return
	var pose: Array = CoopWalkers.out[GameState.local_player_id]
	var at := Vector3(float(pose[0]), float(pose[1]), float(pose[2]))
	var picking: bool = GameState.tractor_job == GameState.TRACTOR_JOB_PICK_UP
	var problem: String
	if picking:
		problem = str(await FarmCommands.request(&"tractor_pick_up", [at.x, at.z]))
	else:
		problem = str(await FarmCommands.request(&"tractor_fit", [at.x, at.z]))
	if not is_inside_tree():
		return
	# A fit already reached the phone through post_phone. Pickup and a refusal still log here.
	var line: String = tractor_result_line(picking, problem)
	if line != "":
		_hud.push_log(line)


func _tray_target() -> Dictionary:
	if _crockery == null or not Crockery.near(GameState, GameState.local_player_id):
		return {}
	return {"at": _crockery.global_position, "action": &"interact", "verb": "Piece something together", "crockery": true}


## What the interact/action key would do now, as {at, verb, action}
## (at = where in the world to mark), or {} when nothing is in reach. The order is
## the one _unhandled_input answers in, so the prompt never promises another verb.
func verb_target() -> Dictionary:
	if CoopWalkers.driving.has(GameState.local_player_id) and _walkers:
		if _terminal_in_reach():
			return _terminal_target()
		var talk := _npc_target()
		if not talk.is_empty():
			return talk
		var sign := _prop_target()
		if not sign.is_empty():
			return sign
		return _walkers.cart_target()
	var target: Dictionary = _press_target()
	if target.is_empty():
		target = _no_jar_target()
	# The tortoise comes last among things to do, so a look, an empty-handed gnat
	# and a find with no room in the pack give way to it.
	var gives_way: bool = target.is_empty() or target.has("scenery") or target.has("no_room") \
			or (target.has("gnat") and target.gnat == _gnats.NO_JAR)
	if gives_way and _tortoises and CoopWalkers.on_foot():
		var tortoise: Dictionary = _tortoises.target()
		if not tortoise.is_empty() and _on_foot_key(&"interact") != &"swap_scene" and not GameState.fuel_at_bram_bay(GameState.local_player_id):
			return tortoise
	return target


## A gnat with no jar in hand is only words: any tool, ride, look or other use of the press beats it.
func _no_jar_target() -> Dictionary:
	if _gnats == null or not is_inside_tree() or not CoopWalkers.on_foot() or CoopWalkers.rolling.has(GameState.local_player_id):
		return {}
	if _toolbar != null and _toolbar.tools != null and _toolbar.tools.picked() != FarmTools.Tool.HANDS:
		return {}
	if _build_on or _on_errand() or _by_tubes() or VerbPrompt.screen_held(get_tree()) or SceneSwitcher.swap_pending():
		return {}
	if _scenery.quiet(ClaimCase.foot_of(GameState, GameState.local_player_id)):
		return {}
	return _gnats.no_jar_target()


func _press_target() -> Dictionary:
	var other: Dictionary = _farm_target()
	if _walkers and CoopWalkers.on_foot():
		var cart: Dictionary = _walkers.cart_target()
		if not cart.is_empty() and (other.is_empty() or other.has("no_room") or other.get("action") == &"get_out_in" or _away_m(cart) <= _away_m(other)):
			return cart
	if _stall == null or CoopWalkers.is_riding(GameState.local_player_id):
		return other
	var nearest: Dictionary = {}
	if CoopWalkers.on_foot() and _stall.can_open():
		nearest = {"at": _bram_bay.global_position, "verb": VERB_TRADE, "action": &"interact", "sheet": _stall}
	if _job_board.can_open():
		var board: Vector3 = _bram_bay.board.global_position
		if nearest.is_empty() or _nearer_to_me(board, nearest.at):
			nearest = {"at": board, "verb": "Read the job board", "action": &"interact", "sheet": _job_board}
	if _basket.can_open():
		var basket: Vector3 = _bram_bay.basket.global_position
		if nearest.is_empty() or _nearer_to_me(basket, nearest.at):
			nearest = {"at": basket, "verb": "Look at Lin's basket", "action": &"interact", "sheet": _basket}
	if nearest.is_empty():
		return other
	# The pad Bram parks on is only something to look at, and sits right under his stall.
	if nearest.sheet == _stall and other.has("prop") and ((other.at - _bram_bay.global_position) * Vector3(1, 0, 1)).length() < 1.0:
		return nearest
	return other if other.get("action") == &"interact" and not other.has("no_room") and _away_m(other) <= _away_m(nearest) else nearest


func _terminal_target() -> Dictionary:
	return {"at": _landing.terminal_click.global_position, "verb": VerbPrompt.verb_of(_landing.terminal_click), "action": &"interact"}


func _farm_target() -> Dictionary:
	if _larder_crate_in_reach():
		return {"at": _landing.larder_crate_position(), "verb": VERB_LARDER_HARVEST, "action": &"interact"}
	if _terminal_in_reach():
		return _terminal_target()
	var animal: Dictionary = _animal_in_reach()
	if not animal.is_empty():
		return {"at": animal["at"], "verb": animal["verb"], "action": &"interact"}
	var weigh: Dictionary = _weigh_animal_in_reach()
	if not weigh.is_empty() and GameState.wildlife_survey_active():
		return {"at": weigh.at, "verb": weigh.verb, "action": &"survey", "group_id": weigh.group_id}
	var sale: Dictionary = _drum_sale_target()
	if not sale.is_empty() and not CoopWalkers.on_foot():
		return sale
	if CoopWalkers.is_riding(GameState.local_player_id):
		var water: Dictionary = _frost_pool_in_reach()
		# A rover wades the ford: its own verbs stay.
		if not water.is_empty() and water.get("spot") != Fishing.FORD_POOL:
			return {"at": water.at, "verb": Fishing.GET_OUT, "action": &"get_out_in"}
		var id := CoopWalkers.riding_rover(GameState.local_player_id)
		if GolfCart.owner_of(id) != "":
			return {"at": CoopWalkers.vehicle(id).at.origin, "verb": VERB_HOP_OFF, "action": &"get_out_in"}
		var ride_node: RoverController = rover_node_for_id(id)
		if ride_node != null and not GameState.rover_is_away(ride_node.rover_id):
			return {"at": ride_node.global_position, "verb": VERB_HOP_OFF, "action": &"get_out_in"}
		return {}
	if CoopWalkers.on_foot():
		if _by_tubes() and not TunnelRecall.closed(GameClock.elapsed_days):
			return {"at": GameState.TUNNEL_PAD, "verb": VERB_TUNNEL, "action": &"interact"}
		var lot: Dictionary = _lots.target() if _lots else {}
		if not lot.is_empty(): return lot
		var tractor_target: Dictionary = _tractor_target()
		if not tractor_target.is_empty():
			return tractor_target
		# The pool, a person, or else a placed prop comes last, but the pump and the rovers reach
		# 6 m: one of those further off than what is beside the walker leaves E to it. Getting in
		# keeps its own key.
		var beside: Dictionary = _frost_pool_or_npc()
		if beside.is_empty() or beside.get("spot") == Fishing.FORD_POOL:
			var prop: Dictionary = _prop_target(beside)
			if not prop.is_empty():
				beside = prop
		var beside_first: bool = not beside.is_empty() and not _rover_nearer_than(_away_m(beside))
		var find: Dictionary = _forage.target() if _forage != null else {}
		# With a full pack a find on its own still shows its prompt (E gives the no-room line), but it
		# gives way as soon as anything else wants E.
		var full_find: Dictionary = {}
		if find.has("no_room"):
			full_find = find
			find = {}
		var patch: Dictionary = _sand.target() if _sand != null else {}
		if not patch.is_empty() and (find.is_empty() or _away_m(patch) < _away_m(find)):
			find = patch
		var stone: Dictionary = _knocks.target() if _knocks != null else {}
		if not stone.is_empty() and not _rover_nearer_than(_away_m(stone), true) and (find.is_empty() or _away_m(stone) < _away_m(find)):
			find = stone
		# The kite rack is offered after the finds, so a stand beside it would hide it: the nearer wins.
		for stand: Dictionary in [_mugs.target() if _mugs else {}, _eggs.target() if _eggs else {}, _cores.target() if _cores else {}, _frost.target() if _frost else {}, _asterisk.target() if _asterisk else {}, _display.target() if _display else {}, _grit.target() if _grit else {}, _radios.target() if _radios else {}, _rabbits.target() if _rabbits else {}, _dew.target() if _dew else {}, _pollen.target() if _pollen else {}, _wash.target() if _wash else {}, _boats.target() if _boats else {}]:
			var kite_rack: Dictionary = _kites.target() if not stand.is_empty() and _kites != null else {}
			if not stand.is_empty() and (kite_rack.is_empty() or _away_m(stand) < _away_m(kite_rack)) \
					and not _rover_nearer_than(_away_m(stand), true) and (find.is_empty() or _away_m(stand) < _away_m(find)) \
					and not GameState.fuel_at_bram_bay(GameState.local_player_id) and _on_foot_key(&"interact") != &"swap_scene":
				find = stand
		var castle: Dictionary = _castles.target() if _castles != null else {}
		if not castle.is_empty() and not _rover_nearer_than(_away_m(castle), true) and (find.is_empty() or _away_m(castle) < _away_m(find)):
			find = castle
		var pump_target: Dictionary = FarmPumpUI.verb_target()
		if not pump_target.is_empty():
			var pump_m: float = _away_m(pump_target)
			if (not beside_first or pump_m <= _away_m(beside)) and (find.is_empty() or pump_m <= _away_m(find)):
				return pump_target
		# A tie goes to the first target. Ask Ballast for the clock before reopening
		# its log, and give the log back as soon as the clock is collected.
		var nearest: Dictionary = _claim_target()
		for target: Dictionary in [_dome_door_target(), _hill_target(), _mail_target(), _well_target(), _barrel_target(), _board_target(), _river_target(), _survey_target(), _door_target(), _short_target(), _groundfall_target(), _b_shift_target(), _ring_target(), _coffee_target(), _diner.target() if _diner != null else {}, _bridge_target(), _vote_target(), _quiet_target(), _walk_in_target(), _burrow_target(), _umbra_target(), _somewhere_target(), _liar_target(), _echo_target(), _cupboard_target(), _patch_target(), _snow_bank_target(), _circus_target(), _nana_target(), _second_target(), _star_target(), _ping_target(), _pucker_target(), _tray_target(), _projects_target(), _boat_target(), _tryout.target() if _tryout != null else {}, HouseCallUI.verb_target()]:
			if not target.is_empty() and (nearest.is_empty() or _nearer_to_me(target["at"], nearest["at"])):
				nearest = target
		# A find takes E only when it is nearer than everything else here. A full pack leaves it lying,
		# and it must not keep anyone from a person, the pool or a prop.
		var beside_vs_find: Dictionary = {} if beside.is_empty() or _rover_nearer_than(_away_m(beside), true) else beside
		# PuffBoat.near only allows this overlap right beside the basket.
		if find.has("puff") and beside_vs_find.get("spot") in [Fishing.WEST_RIVER, Fishing.FORD_POOL]:
			if find.puff in _boats.left:
				beside_vs_find = {}
			else:
				find = {}  # Leave fishing available after the race, even with a friend sailing.
		var scope: Dictionary = {}
		var telescope: Vector2 = StarPictures.reachable_telescope(GameState, GameState.local_player_id)
		if telescope.is_finite():
			scope = {"at": ClaimPatch.ground(telescope) + Vector3.UP,
				"verb": "Look at the stars", "action": &"interact", "eyepiece": true}
		# Slice 1270: a ripe crop at the walker's feet, also under the parked rover. Getting in keeps its own key.
		var ripe: Dictionary = _ripe_crop_target()
		if not ripe.is_empty() and [nearest, sale, beside, scope, find].all(func(other: Dictionary) -> bool: return other.is_empty() or _away_m(ripe) < _away_m(other)):
			return ripe
		if not find.is_empty() and [nearest, sale, beside_vs_find, scope].all(func(other: Dictionary) -> bool: return other.is_empty() or _away_m(find) < _away_m(other)):
			# An animal gives way to all the rest, but a find lying farther off than it does not hide it.
			var visit: Dictionary = _meetings.target() if _meetings != null else {}
			return visit if not visit.is_empty() and _nearer_to_me(visit["at"], find["at"]) else find
		# A prop nearer than the spot takes E from it, as at the pump.
		if not nearest.is_empty() and not (beside_first and beside.has("prop") and _away_m(beside) < _away_m(nearest)):
			return nearest
		if not sale.is_empty():
			return sale
		if beside_first:
			return beside
		# Animals in reach come before the rover prompts and the ping quest's map. Getting in keeps its
		# own key, and its caption stays in the hint line while this prompt names another verb.
		if beside.is_empty() and _meetings != null:
			var greet: Dictionary = _meetings.target()
			if not greet.is_empty():
				return greet
		# The tree, and a light the jar can catch, come before the rover and the ping quest's map. The
		# find, the telescope and the kite rack still go first, and the daytime line stays at the bottom.
		if beside.is_empty() and find.is_empty() and scope.is_empty() and _gnats != null:
			var glow: Dictionary = _gnats.target(true)
			if not glow.is_empty() and (_kites == null or _kites.target().is_empty()):
				return glow
		# The dial gives way to everything that wants E, but not to a rover parked beside the post.
		if beside.is_empty() and DailyDials.is_open(GameState, "camp_glass") and DailyDials.in_reach(GameState, GameState.local_player_id, "camp_glass") and _ping_map_target().is_empty():
			var glass: Vector3 = _groundfall_camp._called.get_node("DailyDial").global_position
			return {"at": glass + Vector3.UP * 0.65, "verb": DailyDials.row("camp_glass").prompt, "action": &"interact", "daily_dial": true}
		# Right on top of the post or a nail beats a full pack's find and a rover farther off than it.
		if beside.is_empty() and find.is_empty() and _nails != null and _ping_map_target().is_empty():
			var dig: Dictionary = _nails.target()
			if not dig.is_empty() and not _rover_nearer_than(_away_m(dig), true):
				return dig
		if _snow and beside.is_empty() and find.is_empty():
			var snow := _snow.target()
			if not snow.is_empty() and not _rover_nearer_than(maxf(1, _away_m(snow)), true):
				return snow
		# A locked tractor shows no get-in verb; the lock line is in the hint line.
		if _walkers != null and _walkers.rover_in_reach() and not GameState.tractor_locked(_rover.rover_id):
			return {"at": _rover.global_position, "verb": VERB_ROVER, "action": &"get_out_in"}
		if _walkers != null:
			var other: RoverController = _walkers.nearby_other_rover()
			if other != null and CoopWalkers.free_seats(other.rover_id) > 0 and not GameState.tractor_locked(other.rover_id):
				if CoopWalkers.offer_borrow(other.rover_id):
					return {"at": other.global_position, "verb": "Borrow rover", "action": &"get_out_in"}
				return {"at": other.global_position, "verb": "Ride with %s" % CoopUI.player_name(CoopWalkers.driver_of(other.rover_id)), "action": &"get_out_in"}
		var last: Dictionary = beside if not beside.is_empty() else _ping_map_target()
		if last.is_empty():
			var kite: Dictionary = _kites.target() if find.is_empty() and _kites != null else {}
			# A find in a full pack, or one lying farther off than the telescope, does not hide it.
			if not scope.is_empty() and (find.is_empty() or _away_m(scope) < _away_m(find)) \
					and (kite.is_empty() or _away_m(scope) <= _away_m(kite)):
				return scope
			if not kite.is_empty():
				return kite
			if not find.is_empty():
				return find
			var nail: Dictionary = _nails.target() if _nails != null else {}
			if not nail.is_empty():
				return nail
			if not full_find.is_empty():
				return full_find
			var gnats: Dictionary = _gnats.target() if _gnats != null else {}
			# The scenery comes last: a look never hides something to do.
			return gnats if not gnats.is_empty() else _scenery_target()
		return last
	if GameState.rover_is_away(_rover.rover_id):
		return _frost_pool_target()
	# Each spot only when pressing the key there would do its verb (not be refused).
	var pad: ParkingPad = null
	if _notice_pad.rover_inside:
		pad = _notice_pad
	elif _cal_pad.rover_inside:
		pad = _cal_pad if _rover.is_stopped() and not GameState.field_cal_ready().is_empty() else null
	elif _tunnel_pad.rover_inside:
		pad = _tunnel_pad if _tunnel_open() else null
	elif _aquifer_pad != null and _aquifer_pad.rover_inside:
		pad = _aquifer_pad if _tunnel_open() else null
	elif _mine_pad != null and _mine_pad.rover_inside:
		pad = _mine_pad if _tunnel_open() and GameState.mine_gate_open else null
	elif _maybe_pad != null and _maybe_pad.rover_inside:
		pad = _maybe_pad if _rover.is_stopped() else null
	elif _ruin_pad != null and _ruin_pad.rover_inside:
		pad = _ruin_pad if _rover.is_stopped() else null
	elif _ice_pad != null and _ice_pad.rover_inside:
		pad = _ice_pad if _tunnel_open() else null
	elif _valles_pad != null and _valles_pad.rover_inside:
		pad = _valles_pad if _tunnel_open() else null
	elif _olympus_pad != null and _olympus_pad.rover_inside:
		pad = _olympus_pad if _tunnel_open() else null
	elif _polar_pad != null and _polar_pad.rover_inside:
		pad = _polar_pad if _tunnel_open() else null
	elif GameState.fuel_at_bram_bay(GameState.local_player_id):
		return {"at": BramBay.pose().origin, "verb": VERB_TRADE, "action": &"interact", "sheet": _stall}
	if pad == null:
		# A pad the rover is on takes the key even when it refuses: no talking there.
		if _rover_on_a_pad():
			return _frost_pool_target()
		var near: Dictionary = _frost_pool_or_npc()
		if not near.is_empty():
			return near
		var door_target: Dictionary = _dome_door_target()
		return door_target if not door_target.is_empty() else _claim_sight_target()
	return {"at": pad.global_position, "verb": VerbPrompt.verb_of(pad), "action": &"interact"}


## What the fuel-can key will do. E's verb stays on verb_target.
func event_fuel_target() -> Dictionary:
	return RoverFuel.can_verb(GameState.fuel_can_plan(GameState.local_player_id))


## Slice 372: the frost pool's verb, or else talking to Bram or Dr. Lin when one is near.
func _frost_pool_or_npc() -> Dictionary:
	var frost_pool: Dictionary = _frost_pool_target()
	if frost_pool.get("spot") == Fishing.FORD_POOL:
		var talk: Dictionary = _npc_target()
		if not talk.is_empty() and _away_m(talk) <= frost_pool.away_m:
			return talk
	return frost_pool if not frost_pool.is_empty() else _npc_target()


## The placed prop nearest to this player on foot, within PROP_REACH_M, as {at, verb,
## action, prop}, or {}. Last of all: a frozen pool or a person in reach keeps E.
func _prop_target(beside: Dictionary = {}) -> Dictionary:
	if not is_inside_tree() or not CoopWalkers.on_foot():
		return {}
	var near: Dictionary = _frost_pool_or_npc() if beside.is_empty() else beside
	if not near.is_empty() and near.get("spot") != Fishing.FORD_POOL:
		return {}
	var standing: Variant = GameState.standing_at(GameState.local_player_id)
	if not standing is Vector3:
		return {}
	var me := Vector2((standing as Vector3).x, (standing as Vector3).z)
	var best: Inspectable = null
	var best_m: float = minf(PROP_REACH_M, near.get("away_m", INF))
	for prop: Inspectable in get_tree().get_nodes_in_group(Inspectable.GROUP):
		var away_m: float = prop.away_from(me)
		# How far it is goes first: nearly every prop on the farm is out of reach.
		if away_m <= best_m and prop.enabled and prop.is_visible_in_tree() and is_ancestor_of(prop):
			best = prop
			best_m = away_m
	if best == null:
		return {}
	return {"at": best.global_position, "verb": best.verb if best.verb != "" else VERB_LOOK, "action": &"interact", "prop": best, "away_m": best_m}


func _scenery_target() -> Dictionary:
	if _build_on or _on_errand() or not is_inside_tree() or VerbPrompt.screen_held(get_tree()):
		return {}
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite():
		return {}
	var point: Dictionary = _scenery.nearest(at, PROP_REACH_M)
	if point.is_empty():
		return {}
	return {"at": ClaimPatch.ground(point.at), "verb": VERB_LOOK, "action": &"interact", "scenery": point}


func _click_scenery_prompt(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_look_around()


func _look_around() -> bool:
	var target: Dictionary = verb_target()
	if target.has("scenery"):
		_show_inspect(_scenery.inspect(target.scenery, _npc_view))
		return true
	# Don't give the on-foot refusal on a quick second press.
	return target.is_empty() and _scenery.quiet(ClaimCase.foot_of(GameState, GameState.local_player_id))


## The nearest ripe crop a walker can pick by hand, or {}.
func _ripe_crop_target() -> Dictionary:
	var me: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if GameState.plantings.is_empty() or not me.is_finite():
		return {}
	var here: Vector2i = Terrain.cell_at(me)
	var best: Dictionary = {}
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			var cell := Vector3i(here.x + x, 0, here.y + z)
			if not GameState.is_crop_ready(cell):
				continue
			var middle: Vector2 = (Vector2(here + Vector2i(x, z)) + Vector2(0.5, 0.5)) * Terrain.CELL_M
			var away_m: float = me.distance_to(middle)
			if away_m <= CROP_REACH_M and (best.is_empty() or away_m < best.away_m):
				best = {"at": ClaimPatch.ground(middle) + Vector3.UP * 0.5, "verb": "Harvest %s" % GameState.crop_name(GameState.plantings[cell].crop_id), "action": &"interact", "crop": cell, "away_m": away_m}
	return best


## Whether a rover this walker could get into is less than `away_m` from them.
func _rover_nearer_than(away_m: float, offering: bool = false) -> bool:
	if _walkers == null:
		return false
	var other: RoverController = _walkers.nearby_other_rover()
	var own_ok: bool = _walkers.rover_in_reach() and (not offering or not GameState.tractor_locked(_rover.rover_id))
	var other_ok: bool = other != null and (not offering or (CoopWalkers.free_seats(other.rover_id) > 0 and not GameState.tractor_locked(other.rover_id)))
	return ((own_ok and _away_m({"at": _rover.global_position}) < away_m)
			or (other_ok and _away_m({"at": other.global_position}) < away_m))


## How far (x, z) this player stands from a verb target. Water says so itself ("away_m", to
## its edge), since its mark is out in the middle.
func _away_m(target: Dictionary) -> float:
	if target.has("away_m"):
		return target["away_m"]
	var standing: Variant = GameState.standing_at(GameState.local_player_id)
	if not standing is Vector3:
		return INF
	var at: Vector3 = target["at"]
	return Vector2((standing as Vector3).x, (standing as Vector3).z).distance_to(Vector2(at.x, at.z))


## True while this player's rover sits on a pad whose interact press answers (or refuses).
func _rover_on_a_pad() -> bool:
	for pad: ParkingPad in [_notice_pad, _cal_pad, _tunnel_pad, _aquifer_pad, _mine_pad, _ruin_pad, _maybe_pad, _ice_pad, _valles_pad, _olympus_pad, _polar_pad, _bram_bay]:
		if pad != null and pad.rover_inside:
			return true
	return false


## Slice 372: Bram or Dr. Lin within NPC_TALK_REACH_M of where this player stands, as
## {at, verb, action, npc}, or {}. Not for a passenger: they hop off first.
func _npc_target() -> Dictionary:
	if CoopWalkers.is_riding(GameState.local_player_id):
		return {}
	var standing: Variant = GameState.standing_at(GameState.local_player_id)
	if not standing is Vector3:
		return {}
	var at := Vector2((standing as Vector3).x, (standing as Vector3).z)
	var id: String = _npc_view.nearest(at, NPC_TALK_REACH_M) if _npc_view != null else ""
	var figure: Node3D = _npc_view.figure(id) if id != "" else null
	# Slice 381: Roz stands at her claim; she answers when no walking figure is nearer.
	if _claim_patch != null and at.distance_to(ClaimCase.ROZ_AT) <= ClaimCase.ROZ_TALK_M and (figure == null
			or at.distance_to(ClaimCase.ROZ_AT) < at.distance_to(Vector2(figure.global_position.x, figure.global_position.z))):
		id = "roz"
		figure = _claim_patch.roz
	# Slice 391: Rick stands by the pump house.
	if _river_pump_site != null and _river_pump_site.rill.visible and at.distance_to(DownstreamCase.RILL_AT) <= DownstreamCase.TALK_M and (figure == null
			or at.distance_to(DownstreamCase.RILL_AT) < at.distance_to(Vector2(figure.global_position.x, figure.global_position.z))):
		id = "rill"
		figure = _river_pump_site.rill
	# Slice 481: Odile Brack sits in the lifeguard's chair at Pucker Lake.
	if _pucker_lake != null and _pucker_lake.odile != null and at.distance_to(PuckerCase.ODILE_AT) <= PuckerCase.TALK_M and (figure == null
			or at.distance_to(PuckerCase.ODILE_AT) < at.distance_to(Vector2(figure.global_position.x, figure.global_position.z))):
		id = PuckerCase.NPC
		figure = _pucker_lake.odile
	if id == "":
		return {}
	# The prompt goes up with Odile's name, over the umbrella.
	var up_m: float = PuckerLook.TAG_LIFT_M if id == PuckerCase.NPC else 0.0
	var skips: bool = id == PuckerCase.NPC and _pucker_lake.opening() != null
	var verb: String = _pucker_lake.view.odile_click.verb if skips else NpcTalk.verb(id)
	return {"at": figure.global_position + Vector3.UP * up_m, "verb": verb, "action": &"interact", "npc": id}


## Slice 381: E's use of Roz's claim where this player stands on foot, as
## {at, verb, action, claim}, or {} (ClaimPatch.use_at says which).
func _claim_target() -> Dictionary:
	if _claim_patch == null or not CoopWalkers.on_foot():
		return {}
	var standing: Variant = GameState.standing_at(GameState.local_player_id)
	if not standing is Vector3:
		return {}
	var use: Dictionary = ClaimPatch.use_at(GameState.claim_state, Vector2((standing as Vector3).x, (standing as Vector3).z))
	if use.is_empty():
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "claim": use["claim"]}


## The claim use E would do now ("" for none): only when verb_target settles on it.
func _claim_chosen() -> String:
	var target: Dictionary = _claim_target()
	if target.is_empty():
		return ""
	return target["claim"] if verb_target().get("claim", "") == target["claim"] else ""


## Slice 384: E's use of the drill rig where this player stands on foot, as
## {at, verb, action, well}, or {} (WellSite.use_at says which).
func _well_target() -> Dictionary:
	if _well_site == null or not CoopWalkers.on_foot():
		return {}
	var standing: Variant = GameState.standing_at(GameState.local_player_id)
	if not standing is Vector3:
		return {}
	var use: Dictionary = WellSite.use_at(GameState.well_state, Vector2((standing as Vector3).x, (standing as Vector3).z), GameState.claim_state)
	if use.is_empty():
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "well": use["well"]}


## The rig use E would do now ("" for none): only when verb_target settles on it.
func _well_chosen() -> String:
	var target: Dictionary = _well_target()
	if target.is_empty():
		return ""
	return target["well"] if verb_target().get("well", "") == target["well"] else ""


## Slice 389: E's use of the river pump or flow meter where this player stands on foot,
## as {at, verb, action, river}, or {} (RiverPumpSite.use_at says which).
func _river_target() -> Dictionary:
	if _river_pump_site == null or not CoopWalkers.on_foot():
		return {}
	var standing: Variant = GameState.standing_at(GameState.local_player_id)
	if not standing is Vector3:
		return {}
	var at := Vector2((standing as Vector3).x, (standing as Vector3).z)
	var use: Dictionary = RiverPumpSite.use_at(at)
	if use.is_empty():
		return {}
	# Slice 391: Rick stands close by. Nearer to them than to the spot, E talks to them instead.
	var to_rill: float = at.distance_to(DownstreamCase.RILL_AT)
	if to_rill <= DownstreamCase.TALK_M and to_rill < at.distance_to(use["at"]):
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "river": use["spot"]}


## The river spot E would open now ("" for none): only when verb_target settles on it.
func _river_chosen() -> String:
	var target: Dictionary = _river_target()
	if target.is_empty():
		return ""
	return target["river"] if verb_target().get("river", "") == target["river"] else ""


## Whether a river spot is one of the water plant's (slice 390), which open its own panel.
static func _plant_spot(spot: String) -> bool:
	return spot in ["filter", "panel", "tank"]


## Slice 385: E at the capped well, before and after the pump goes up.
func _barrel_target() -> Dictionary:
	if _barrel_site == null or not CoopWalkers.on_foot():
		return {}
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	var use: Dictionary = BarrelSite.use_at(GameState.barrel_state, at, GameState.well_state)
	if use.is_empty():
		return {}
	if GameState.marmalade_state.get("drum_at") == "pad" and MarmaladeRun.loader(GameState, GameState.local_player_id) != "":
		use.barrel = "load"
		use.verb = MarmaladeRun.line("verb_load")
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "barrel": use["barrel"]}


## Slice 425: E on foot at the Ice Point's hatch, or at a stop post (the timetable).
func _coffee_target() -> Dictionary:
	if not CoopWalkers.on_foot():
		return {}
	var hatch: Dictionary = CoffeeTruckUI.hatch_target()
	return hatch if not hatch.is_empty() else CoffeeTruckUI.post_target()


## Slice 406: E at one of Orin's crosses, a pin's foot, the mark or the open tin.
func _survey_target() -> Dictionary:
	if not CoopWalkers.on_foot() or not SurveyCase.open(GameState):
		return {}
	var use: Dictionary = SurveyCase.use_at(GameState.survey_state, ClaimCase.foot_of(GameState, GameState.local_player_id))
	if use.is_empty():
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "survey": use["survey"]}


func _use_survey(job: String) -> void:
	var answer: Variant
	match job:
		"sight":
			answer = await FarmCommands.request(&"survey_sight")
		"foot":
			answer = await FarmCommands.request(&"survey_look")
		"dig":
			answer = await FarmCommands.request(&"survey_dig")
		_:
			SurveyUI.open_for(self)
			return
	if not is_inside_tree():
		return
	_hud.push_log(WellUI.said_by(answer))
	if job == "dig" and bool(GameState.survey_state.found):
		SurveyUI.open_for(self)  # the page is worth reading at once


## Slice 408: E by one of the Quills: say hello, chat with the captain, or open the clock console.
func _second_target() -> Dictionary:
	if not CoopWalkers.on_foot() or not SecondCase.open(GameState):
		return {}
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	var use: Dictionary = SecondCase.use_at(GameState.second_state, at)
	if use.is_empty():
		return {}
	if use.who == BreakfastCase.KEEPER and GalleryQuests.pim_in_gallery(GameState):
		# Ballast's reach overlaps the board. The captain stands farther away.
		var ballast := SecondCase.spot(SecondCase.CLOCK_KEEPER)
		if at.distance_to(ballast) > SecondCase.REACH_M:
			return {}
		use = SecondCase.use_at(GameState.second_state, ballast)
	if use.who == BreakfastCase.KEEPER and PimMapQuest.takes_talk(GameState):
		use.second = "map"
		use.verb = PimMapQuest.line("verb")
	elif use.who == BreakfastCase.KEEPER and IceEchoQuest.can_ask(GameState) \
			and (not BreakfastCase.has_log(GameState) or QuestPin.pinned() == IceEchoQuest.ID):
		use.second = "ice_map"
		use.verb = IceEchoQuest.line("verb")
	elif use.who == BreakfastCase.KEEPER and BreakfastCase.has_log(GameState):
		use.second = "breakfast"
		use.verb = BreakfastCase.line("verb")
	elif use.who == SecondCase.CLOCK_KEEPER and BreakfastCase.shares(GameState):
		use.second = "relay"
		use.verb = BreakfastCase.line("relay_verb")
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "second": use["second"], "who": use["who"]}


func _use_second(use: Dictionary) -> void:
	match str(use["second"]):
		"ice_map":
			IceEchoQuest.open(self, false)
		"map":
			PimMapUI.show_page(self)
		"breakfast":
			BreakfastUI.open_for(self)
		"relay":
			_hud.push_log(BreakfastCase.relay_call())
		"clock":
			ClockUI.open_for(self)
		"talk":
			ConversationUI.open_for(self, SecondCase.NPC)
		_:
			var answer: Variant = await FarmCommands.request(&"second_meet", [str(use["who"])])
			if is_inside_tree():
				_hear({"ondine": "Captain Ondine Quill", "pim": "Pim", "ballast": "Ballast"}.get(str(use["who"]), ""), answer)


## Slice 453: E at a stand of the star scope, or at Pim's sign once it is up.
func _star_target() -> Dictionary:
	if not CoopWalkers.on_foot() or not StarCase.open(GameState):
		return {}
	var use: Dictionary = StarCase.use_at(GameState.second_state, ClaimCase.foot_of(GameState, GameState.local_player_id))
	if use.is_empty():
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "star": use["star"]}


func _use_star(use: Dictionary) -> void:
	match str(use["star"]):
		"scope":
			StarUI.open_for(self)
		"sign":
			_hud.push_log(StarCase.read_sign(GameState.second_state))
		_:
			var answer: Variant = await FarmCommands.request(&"star_borrow", [])
			if is_inside_tree():
				_hud.push_log(WellUI.said_by(answer))


## Which way the scope's next stand is, for whoever is near it on foot or in their rover.
func _star_hint() -> String:
	if not StarCase.open(GameState) or GameState.rover_is_away(_rover.rover_id):
		return ""
	var me: Vector2 = _walkers.own_at()
	if me == Vector2.INF:
		me = Vector2(_rover.global_position.x, _rover.global_position.z)
	var next: Dictionary = StarCase.next_spot(GameState.second_state, me)
	if next.is_empty() or me.distance_to(next["at"]) > SURVEY_HINT_M or me.distance_to(next["at"]) <= StarCase.REACH_M:
		return ""
	return PlaceBearing.line(next["name"], me, next["at"])


## Slice 456: E at Ballast while its log is the errand and ever after, or at the board that
## stays. Before the Second Opinion's own targets, so Ballast's log wins at Ballast.
func _liar_target() -> Dictionary:
	if not CoopWalkers.on_foot() or not LiarCase.open(GameState):
		return {}
	var use: Dictionary = LiarCase.use_at(GameState.second_state, ClaimCase.foot_of(GameState, GameState.local_player_id))
	if use.is_empty():
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "liar": use["liar"]}


## Slice 483: E on foot at a stream that runs into Pucker Lake, or where the settling pan goes,
## while that job is the errand. Nowhere else by the lake: there E is fishing, or Odile.
func _pucker_target() -> Dictionary:
	if not CoopWalkers.on_foot():
		return {}
	var use: Dictionary = PuckerCase.use_at(GameState, ClaimCase.foot_of(GameState, GameState.local_player_id))
	if use.is_empty():
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "pucker": use}


## The job goes to the host at the press, so walking off during the count loses nothing.
func _use_pucker(use: Dictionary) -> void:
	if _pucker_asking or PuckerStopwatch.running(get_tree()):
		return
	_pucker_asking = true
	var answer: String = WellUI.said_by(await FarmCommands.request(&"pucker_do", [use["job"], use["value"]]))
	_pucker_asking = false
	if not is_inside_tree():
		return
	if answer != "":
		_hud.push_log(answer, true)
	elif use["job"] in ["flow", "ph"]:
		PuckerStopwatch.play(self, use["job"], use["value"])


## Slice 473: E at a Quill for a number, at the datum to set the stone, and then at the stone
## and at what stays.
func _somewhere_target() -> Dictionary:
	if not CoopWalkers.on_foot() or not SomewhereCase.open(GameState):
		return {}
	var use: Dictionary = SomewhereCase.use_at(GameState.second_state, ClaimCase.foot_of(GameState, GameState.local_player_id))
	if use.is_empty():
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "somewhere": use["somewhere"]}


func _use_somewhere(target: Dictionary) -> void:
	if str(target["somewhere"]) == "stone" and SomewhereCase.stage(GameState.second_state) == "stone":
		var answer: Variant = await FarmCommands.request(&"somewhere_stone", [])
		if is_inside_tree():
			_hud.push_log(WellUI.said_by(answer))
		return
	SomewhereUI.open_for(self)


## Which way the next step of the last quest is, for whoever is near the ship.
func _somewhere_hint() -> String:
	if not SomewhereCase.open(GameState) or GameState.rover_is_away(_rover.rover_id):
		return ""
	var me: Vector2 = _walkers.own_at()
	if me == Vector2.INF:
		me = Vector2(_rover.global_position.x, _rover.global_position.z)
	var next: Dictionary = SomewhereCase.next_spot(GameState.second_state)
	if next.is_empty() or me.distance_to(next["at"]) > SURVEY_HINT_M or me.distance_to(next["at"]) <= float(next["reach"]):
		return ""
	return PlaceBearing.line(next["name"], me, next["at"])


## Which way Ballast is while its log is the errand, for whoever is near the ship.
func _liar_hint() -> String:
	if not LiarCase.open(GameState) or GameState.rover_is_away(_rover.rover_id):
		return ""
	var me: Vector2 = _walkers.own_at()
	if me == Vector2.INF:
		me = Vector2(_rover.global_position.x, _rover.global_position.z)
	var next: Dictionary = LiarCase.next_spot(GameState.second_state)
	if next.is_empty() or me.distance_to(next["at"]) > SURVEY_HINT_M or me.distance_to(next["at"]) <= LiarCase.REACH_M:
		return ""
	return PlaceBearing.line(next["name"], me, next["at"])


## Slice 460: E at the ship's radio, at the place the hand set listens from, at a place Nana
## has just left, at the cave's mouth, or at what stays.
func _nana_target() -> Dictionary:
	if not CoopWalkers.on_foot() or not NanaCase.open(GameState):
		return {}
	var use: Dictionary = NanaCase.use_at(GameState.second_state, ClaimCase.foot_of(GameState, GameState.local_player_id))
	if use.is_empty():
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "nana": use["nana"], "index": int(use.get("index", -1))}


func _use_nana(target: Dictionary) -> void:
	match str(target.get("nana", "")):
		"radio":
			NanaUI.open_for(self)
		"sign":
			_hud.push_log(NanaCase.stays_line(NanaCase.of(GameState.second_state), int(target.get("index", -1))))
		_:
			var answer: Variant = await FarmCommands.request(&"nana_look", [])
			if is_inside_tree():
				_hud.push_log(WellUI.said_by(answer))


## Which way the radio, or the next place Nana has left, is.
func _nana_hint() -> String:
	if not NanaCase.open(GameState) or GameState.rover_is_away(_rover.rover_id):
		return ""
	var me: Vector2 = _walkers.own_at()
	if me == Vector2.INF:
		me = Vector2(_rover.global_position.x, _rover.global_position.z)
	var next: Dictionary = NanaCase.next_spot(GameState.second_state)
	if next.is_empty() or me.distance_to(next["at"]) > NanaCase.HINT_M or me.distance_to(next["at"]) <= NanaCase.REACH_M:
		return ""
	return PlaceBearing.line(next["name"], me, next["at"])


func _peas_target() -> Dictionary:
	if not CoopWalkers.on_foot() or not GameState.quest_state.has(PeasQuest.ID):
		return {}
	var foot: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	var row: Dictionary = GameState.side_state[PeasQuest.ID]
	var posy: Vector2 = GroundfallCamp.stand_at("posy")
	if foot.distance_to(posy) <= HillQuests.OFFER_M and GroundfallCamp.person_near(foot) == "posy":
		# The camp page keeps Posy's own talk beside her offers.
		if PeaLampQuest.can_ask() or GeraldQuest.can_ask():
			return {"at": ClaimPatch.ground(posy) + Vector3.UP, "verb": GroundfallUI.verb(), "action": &"interact", "groundfall": true}
	var at: Vector2 = posy
	var job: String = {"": "talk", "soaking": "watch", "sure": "tin", "sown": "posy_" + row.pick}.get(row.stage, "")
	if GroundfallCamp.person_near(foot) != "posy":
		job = ""
	if row.stage in ["heard", "soaking", "sprouted", "counted"] and foot.distance_to(PeasQuest.CLOTH) < foot.distance_to(posy):
		at = PeasQuest.CLOTH
		job = "tray"
	if row.pick == "some":
		var photo: Vector3 = _groundfall_camp._photo.global_position
		var frame := Vector2(photo.x, photo.z)
		if foot.distance_to(frame) < foot.distance_to(VoteCase.TABLE_AT):
			at = frame
			job = "frame"
	if job == "" or foot.distance_to(at) > HillQuests.OFFER_M:
		return {}
	var verb: String = PeasQuest.line(job) if job in ["frame", "tray"] else GroundfallUI.verb()
	return {"at": ClaimPatch.ground(at) + Vector3.UP, "verb": verb, "action": &"interact", "peas": job}

func _use_peas(job: String) -> void:
	if job == "tray":
		PeasQuest.open_card(self)
	elif job == "talk":
		var reply: Variant = await FarmCommands.request(&"side_step", [PeasQuest.ID, job])
		if is_inside_tree() and not _moving:
			_hear("Posy", reply)
	else:
		_hud.push_log(PeasQuest.line("photo" if job == "frame" else job))

## Slice 1130: Nettie, or a beetle on the ground.
func _use_tryout(aimed: Dictionary) -> void:
	var said: String = await _tryout.use(aimed, self)
	if said != "" and is_inside_tree() and not _moving:
		_hud.push_log(said)


## Slice 1198: the ring of stones by the Quiet House, while Winifred practices or her mail lies there.
func _mail_target() -> Dictionary:
	var row: Dictionary = GameState.side_state[MailDropQuest.ID]
	if row.stage == "" or not CoopWalkers.on_foot() or not MailDropQuest.at_ring(GameState, GameState.local_player_id, 0.0):
		return {}
	var mail: bool = row.stage == "kept"
	if not (MailDropQuest.mail_in_ring(row, GameClock.get_day_index()) if mail else MailDropQuest.offered(GameState)):
		return {}
	return {"at": ClaimPatch.ground(MailDropQuest.RING_AT) + Vector3.UP, "verb": MailDropQuest.line("use_mail" if mail else "use_ring"), "action": &"interact", "mail": true}


func _use_mail() -> void:
	var row: Dictionary = GameState.side_state[MailDropQuest.ID]
	if row.stage == "kept":
		_hud.push_log(MailDropQuest.mail_line(row, GameClock.get_day_index()))
	else:
		MailDropQuest.open(self, false)


## Slice 607: Ferro, the crack, the barometer or Dov, when the hill's quest waits there.
func _hill_target() -> Dictionary:
	if not CoopWalkers.on_foot():
		return {}
	var spot: Dictionary = HillQuests.wanted(GameState, GameState.local_player_id)
	if spot.is_empty():
		return {}
	return {"at": ClaimPatch.ground(spot["at"]) + Vector3.UP, "verb": spot["verb"], "action": &"interact", "hill": spot["job"]}


func _boat_target() -> Dictionary:
	if _boat == null or not CoopWalkers.on_foot():
		return {}
	var spot: Dictionary = RiverBoat.wanted(GameState, GameState.local_player_id)
	if spot.is_empty():
		return {}
	return {"at": ClaimPatch.ground(spot["at"]) + Vector3.UP, "verb": spot["verb"], "action": &"interact", "boat": spot["job"]}


func _use_hill(job: String) -> void:
	if job == "page":
		SideCardUI.open_for(self, HillQuests.ID, HillQuests.barometer_card)
		return
	var who: String = "Ferro" if GameState.side_state[HillQuests.ID].stage == "" else "Dov and Quade"
	var answer: Variant = await FarmCommands.request(&"side_step", [HillQuests.ID, job])
	if is_inside_tree() and not _moving:
		for line: String in WellUI.said_by(answer).split("\n"):  # Dov, and then Quade.
			_hud.push_log(line)
		if job == "talk" and answer is Dictionary and answer.get("ok", false):
			SideCardUI.open_words(self, who, WellUI.said_by(answer))


func _patch_target() -> Dictionary:
	var who: String = GameState.local_player_id
	var spot: Dictionary = DipstickQuest.wanted(GameState, who, PatchQuests.wanted(GameState, who))
	if spot.is_empty(): return {}
	return {"at": ClaimPatch.ground(spot.at) + Vector3.UP, "verb": spot.verb, "action": &"interact", "patch": spot.job}


func _use_patch(job: String) -> void:
	if _moving or _patch_pending or QuestsUI.other_panel_open(get_tree()): return
	if job == "edda":
		if GameState.side_state[DipstickQuest.ID].stage == "given":
			_hear("Edda", DipstickQuest.line("seat"))
		else:
			_patch_pending = true
			var said: Variant = await FarmCommands.request(&"side_step", [DipstickQuest.ID, "talk"])
			_patch_pending = false
			if is_inside_tree() and not _moving: _hear("Edda", said)
		return
	var row: Dictionary = GameState.side_state[PatchQuests.ID]
	if job in ["look", "sign"]:
		_hud.push_log(PatchQuests.sign(row) if job == "sign" else PatchQuests.line("shut"))
		return
	if job == "gauge" or (job == "talk" and row.stage == "told"):
		SideCardUI.open_for(self, PatchQuests.ID, PatchQuests.card.bind("gauge" if job == "gauge" else "stake"))
		return
	_patch_pending = true
	var args: Array = [] if job == "enter" else [PatchQuests.ID, "open" if job == "lift" else "talk"]
	var answer: Variant = await FarmCommands.request(&"nought_enter" if job == "enter" else &"side_step", args)
	_patch_pending = false
	if not is_inside_tree() or _moving: return
	if job == "enter" and answer is Dictionary and answer.get("ok", false):
		_moving = true
		WalkAreaScene.begin(NumberNought.ID, _rover.global_transform)
		SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)
	else:
		for line: String in WellUI.said_by(answer).split("\n"): _hud.push_log(line)
		if job == "talk" and answer is Dictionary and answer.get("ok", false):
			SideCardUI.open_words(self, "Roz and Chet", WellUI.said_by(answer))


## The crack or the rope, if the player on foot is near one.
func _cupboard_target() -> Dictionary:
	var me: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	for at: Vector2 in [CupboardCrack.MOUTH, CupboardCrack.ROPE]:
		if me.distance_to(at) <= AiringCupboard.REACH:
			var rope: bool = at == CupboardCrack.ROPE
			var verb: String = "rope" if rope else ("enter" if AiringCupboard.is_open(GameState) else "look")
			return {"at": ClaimPatch.ground(at) + Vector3.UP, "verb": AiringCupboard.line(verb), "action": &"interact", "cupboard": rope}
	return {}


## The host decides; the screen changes only on its yes.
func _ask_into_cupboard(rope: bool) -> void:
	if rope:
		_hud.push_log(AiringCupboard.line("below"))
		return
	var answer: Variant = await FarmCommands.request(&"cupboard_enter", [])
	if not is_inside_tree() or _moving:
		return
	if answer is Dictionary and answer.get("ok", false):
		_moving = true
		WalkAreaScene.begin(AiringCupboard.ID, _rover.global_transform)
		SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)
	else:
		_hud.push_log(WellUI.said_by(answer))


func _snow_bank_target() -> Dictionary:
	var me: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not me.is_finite() or me.distance_to(SnowBank.MOUTH) > WalkArea.REACH_M:
		return {}
	var verb: String = WhiteWalk.line("enter" if WhiteWalk.is_open(GameState) else "look")
	return {"at": ClaimPatch.ground(SnowBank.MOUTH) + Vector3.UP, "verb": verb, "action": &"interact", "snow_bank": true}


func _circus_target() -> Dictionary:
	var me: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not me.is_finite() or me.distance_to(CircusFront.FRONT) > WalkArea.REACH_M:
		return {}
	return {"at": ClaimPatch.ground(CircusFront.FRONT) + Vector3.UP, "verb": CircusTank.line("enter" if CircusTank.is_open(GameState) else "read_sign"),
		"action": &"interact", "circus": true}


func _ask_into_circus() -> void:
	if _asking_circus or _moving or _circus_target().is_empty():
		return
	_asking_circus = true
	var answer: Variant = await FarmCommands.request(&"circus_enter", [])
	_asking_circus = false
	if not is_inside_tree() or _moving:
		return
	if answer is Dictionary and answer.get("ok", false):
		_moving = true
		WalkAreaScene.begin(CircusTank.ID, _rover.global_transform)
		SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)
	else:
		_hud.push_log(WellUI.said_by(answer))


func _ask_into_white_walk() -> void:
	if _asking_bank or _moving or _snow_bank_target().is_empty():
		return
	_asking_bank = true
	var answer: Variant = await FarmCommands.request(&"white_walk_enter", [])
	_asking_bank = false
	if not is_inside_tree() or _moving:
		return
	if answer is Dictionary and answer.get("ok", false):
		_moving = true
		WhiteWalk.come_in(GameState, _rover.global_transform)
		SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)
	else:
		_hud.push_log(WellUI.said_by(answer))


## Slice 565: the Society's rover to a standing stone, on the host's yes.
func _ride_to(post: int) -> void:
	var answer: Variant = await FarmCommands.request(&"umbra_ride", [post])
	if not is_inside_tree() or _moving:
		return
	if answer is Dictionary and answer.get("ok", false):
		_moving = true
		WalkAreaScene.begin(UmbraStone.id_of(post), _rover.global_transform)
		SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)
	else:
		_hud.push_log(WellUI.said_by(answer))


## Slice 462: E at the mouth of the singing cave, or at Nana Bea by the ship.
func _echo_target() -> Dictionary:
	if not CoopWalkers.on_foot():
		return {}
	var use: Dictionary = EchoCase.use_at(GameState.second_state, EchoCase.open(GameState), ClaimCase.foot_of(GameState, GameState.local_player_id))
	if use.is_empty():
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "echo": use["echo"]}


func _use_echo(what: String) -> void:
	match what:
		"door":
			_ask_into_cave()
		"home":
			EchoUI.open_home(self)
		"talk":
			if not TuneQuest.at_chair(GameState, GameState.local_player_id):
				return
			var rope: bool = FlagRopeQuest.offered(GameState) and GameState.side_state[FlagRopeQuest.ID].stage == ""
			if SpeedingQuest.offered(GameState) and (not rope or QuestPin.pinned() == SpeedingQuest.ID):
				_open_ticket()
			elif rope:
				_open_rope()
			else:
				_talk_to_nana()


func _open_rope() -> void:
	SideCardUI.open_for(self, FlagRopeQuest.ID, func(row: Dictionary) -> Dictionary:
		var page := FlagRopeQuest.card(row, true)
		if SpeedingQuest.offered(GameState):
			page.extra[SpeedingQuest.line("ticket")] = func(card: Node) -> void:
				card.tree_exited.connect(_open_ticket, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
				card.queue_free()
		return page)


func _open_ticket() -> void:
	if SpeedingQuest.offered(GameState) and not QuestsUI.other_panel_open(get_tree()):
		add_child(preload("res://scripts/ui/rover_dial.gd").new())


func _talk_to_nana() -> void:
	var words: String = EchoCase.said_today(GameClock.get_day_index())
	if GameState.quest_state.has(TuneQuest.ID):
		var stage: String = GameState.side_state[TuneQuest.ID].stage
		if stage == "":
			var reply: Variant = await FarmCommands.request(&"side_step", [TuneQuest.ID, "talk"])
			if not is_inside_tree():
				return
			words = WellUI.said_by(reply)
		else:
			# Her day's words still follow, as they did before the quest.
			_hud.push_log(TuneQuest.line("stir" if stage == "played" else "knees"))
	_hud.push_log(words)
	ConversationUI.open_for(self, EchoCase.NANA)


func _echo_hint() -> String:
	if not EchoCase.open(GameState) or GameState.rover_is_away(_rover.rover_id):
		return ""
	var me: Vector2 = _walkers.own_at()
	if me == Vector2.INF:
		me = Vector2(_rover.global_position.x, _rover.global_position.z)
	var next: Dictionary = EchoCase.next_spot(GameState.second_state)
	if next.is_empty() or me.distance_to(next["at"]) > EchoCase.HINT_M or me.distance_to(next["at"]) <= EchoCase.REACH_M:
		return ""
	return PlaceBearing.line(next["name"], me, next["at"])


## In at the cave's mouth, once the host says so. The rover waits where it is.
func _ask_into_cave() -> void:
	var answer: Variant = await FarmCommands.request(&"echo_enter", [])
	if not is_inside_tree() or _moving:
		return
	if answer is Dictionary and answer.get("ok", false):
		_moving = true
		WalkAreaScene.begin(SingingCave.ID, _rover.global_transform)
		SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)
	else:
		_hud.push_log(WellUI.said_by(answer))


## Out again: on foot at the mouth, with the rover where it was parked.
func _leave_cave() -> void:
	if not GameState.rover_is_away(_rover.rover_id):
		_rover.global_transform = ZoneDepth.arrive_at
	var mouth: Vector2 = EchoCase.mouth(GameState.second_state)
	if GameState.place_of(GameState.local_player_id) != ZonePresence.FARM or not mouth.is_finite():
		return
	var at: Vector3 = SingingCave.door_spot(GameState.dug, mouth)
	if FarmCommands.guest:
		CoopWalkers.went_out(at.x, at.z)
	else:
		CoopWalkers.stand(GameState.local_player_id, at)


## Slice 455: E at the ping set's case, at the spot marked on its map, or at Nana Bea's pod.
func _ping_target() -> Dictionary:
	if not CoopWalkers.on_foot() or not PingCase.open(GameState):
		return {}
	var use: Dictionary = PingCase.use_at(GameState.second_state, ClaimCase.foot_of(GameState, GameState.local_player_id))
	if use.is_empty():
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "ping": use["ping"]}


## With the ping set in hand and nothing else in reach, E opens its map.
func _ping_map_target() -> Dictionary:
	if not PingCase.looking(GameState):
		return {}
	var me: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	return {"at": ClaimPatch.ground(me) + Vector3.UP, "verb": PingCase.line("verb_map"), "action": &"interact", "ping": "map"} if me.is_finite() else {}


func _use_ping(what: String) -> void:
	var answer: Variant = null
	match what:
		"map":
			PingUI.open_for(self)
			return
		"borrow":
			answer = await FarmCommands.request(&"ping_borrow", [])
		"look":
			answer = await FarmCommands.request(&"ping_look", [])
		_:
			answer = await FarmCommands.request(&"ping_note", [])
	if is_inside_tree():
		_hud.push_log(WellUI.said_by(answer))


## Which way the case, the marked spot or the pod is. The last two can be right across the
## farm, and walking there is the errand, so they show from anywhere.
func _ping_hint() -> String:
	if not PingCase.open(GameState) or GameState.rover_is_away(_rover.rover_id):
		return ""
	var me: Vector2 = _walkers.own_at()
	if me == Vector2.INF:
		me = Vector2(_rover.global_position.x, _rover.global_position.z)
	var next: Dictionary = PingCase.next_spot(GameState.second_state)
	if next.is_empty() or me.distance_to(next["at"]) <= PingCase.REACH_M or PingCase.stage(GameState.second_state) == "" and me.distance_to(next["at"]) > SURVEY_HINT_M:
		return ""
	return PlaceBearing.line(next["name"], me, next["at"])


## Which way the Quills' ship is, for whoever is near it on foot or in their rover.
func _second_hint() -> String:
	if not SecondCase.open(GameState) or GameState.rover_is_away(_rover.rover_id):
		return ""
	var me: Vector2 = _walkers.own_at()
	if me == Vector2.INF:
		me = Vector2(_rover.global_position.x, _rover.global_position.z)
	var next: Dictionary = SecondCase.next_spot(GameState.second_state, me)
	if next.is_empty() or me.distance_to(next["at"]) > SURVEY_HINT_M or me.distance_to(next["at"]) <= SecondCase.REACH_M:
		return ""
	return PlaceBearing.line(next["name"], me, next["at"])


## Which way the gauges of an open house call are, for whoever is near them on foot or in their rover.
func _house_call_hint() -> String:
	if not HouseCall.is_open(GameState) or GameState.rover_is_away(_rover.rover_id):
		return ""
	var me: Vector2 = _walkers.own_at()
	if me == Vector2.INF:
		me = Vector2(_rover.global_position.x, _rover.global_position.z)
	var at: Vector2 = HouseCall.spot(HouseCall.row_of(GameState))
	if me.distance_to(at) > SURVEY_HINT_M or me.distance_to(at) <= HouseCall.num("reach_m"):
		return ""
	return PlaceBearing.line(HouseCall.line("hint"), me, at)


## Which way the next cross or the mark is, for whoever is near it on foot or in their rover.
func _survey_hint() -> String:
	if not SurveyCase.open(GameState) or GameState.rover_is_away(_rover.rover_id):
		return ""
	var me: Vector2 = _walkers.own_at()
	if me == Vector2.INF:
		me = Vector2(_rover.global_position.x, _rover.global_position.z)
	var next: Dictionary = SurveyCase.next_spot(GameState.survey_state, me)
	if next.is_empty() or me.distance_to(next["at"]) > SURVEY_HINT_M:
		return ""
	return PlaceBearing.line(next["name"], me, next["at"])


## Slice 444: E on foot in front of the farm notice board reads it, as the tractor does on its
## pad. A person standing nearer keeps E.
func _board_target() -> Dictionary:
	if not CoopWalkers.on_foot():
		return {}
	var foot: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not NoticeBoard.foot_near(foot):
		return {}
	var board: Dictionary = {"at": NoticeBoard.FARM_POSITION + Vector3.UP * 1.5, "verb": VERB_NOTICE, "action": &"interact", "board": true}
	var person: Dictionary = _npc_target()
	return board if person.is_empty() or _away_m(board) <= _away_m(person) else {}


## Slice 407: E at BNH's buying meter by the notice board.
func _short_target() -> Dictionary:
	if _buying_meter == null or not CoopWalkers.on_foot():
		return {}
	var use: Dictionary = BuyingMeter.use_at(GameState.short_stage, ClaimCase.foot_of(GameState, GameState.local_player_id))
	if use.is_empty():
		return {}
	return {"at": ClaimPatch.ground(use["at"]) + Vector3.UP, "verb": use["verb"], "action": &"interact", "short": true}


func _dome_door_target() -> Dictionary:
	# While Bram's job at this door waits, E is his (_on_foot_key); Tab still goes in.
	if not _door_target().is_empty() or not GameState.dome_door_check(GameState.local_player_id).ok:
		return {}
	var door: Vector2 = GameState.dome_door_spot()
	return {"at": ClaimPatch.ground(door) + Vector3.UP, "verb": "Enter dome", "action": &"swap_scene", "dome_door": true}


## Slice 405: E on foot at the dome door, once Bram has asked about it.
func _door_target() -> Dictionary:
	if not CoopWalkers.on_foot() or DoorGreaseUI.reach_problem() != "":
		return {}
	return {"at": ClaimPatch.ground(DoorGrease.spot()) + Vector3.UP, "verb": DoorGrease.line("verb_" + GameState.door_stage), "action": &"interact", "door": true}


## Slice 416: E on foot at the laundry pod's hatch, once Odalys has called about it.
func _groundfall_target() -> Dictionary:
	var peas: Dictionary = _peas_target()
	if not peas.is_empty():
		return peas
	if not CoopWalkers.on_foot() or GroundfallUI.reach_problem() != "" or not _hill_target().is_empty():
		return {}
	return {"at": ClaimPatch.ground(GroundfallCase.HATCH_AT) + Vector3.UP, "verb": GroundfallUI.verb(), "action": &"interact", "groundfall": true}


## Slice 420: the knocking pipe, then the way down to B Shift.
func _b_shift_target() -> Dictionary:
	if not CoopWalkers.on_foot() or SticksUI.reach_problem() != "":
		return {}
	return {"at": ClaimPatch.ground(SticksCase.HATCH_AT) + Vector3.UP, "verb": SticksUI.verb(), "action": &"interact", "b_shift": true}


## Down the ladder. The rover waits where it is, as it does outside the Maybe.
func _enter_b_shift() -> void:
	if _moving:
		return
	_moving = true
	WalkAreaScene.begin(BShift.ID, _rover.global_transform)
	SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)


## E at the open hatch climbs straight down, once the host says so.
func _ask_into_b_shift() -> void:
	var answer: Variant = await FarmCommands.request(&"sticks_step", ["enter", int(GameState.sticks_state.get("step", 0))])
	if not is_inside_tree():
		return
	if answer is Dictionary and answer.get("ok", false):
		_enter_b_shift()
	else:
		_hud.push_log(WellUI.said_by(answer))


## Back at the top of the ladder: on foot by the hatch, with the rover where it was parked.
func _climb_out_of_b_shift() -> void:
	if not GameState.rover_is_away(_rover.rover_id):
		_rover.global_transform = ZoneDepth.arrive_at
	if GameState.place_of(GameState.local_player_id) != ZonePresence.FARM:
		return
	if FarmCommands.guest:
		CoopWalkers.went_out(SticksCase.DOOR_AT.x, SticksCase.DOOR_AT.y)
	else:
		CoopWalkers.stand(GameState.local_player_id, BShift.door_spot(GameState.dug))


## Slice 422: E on foot at the Quiet House's front door goes in.
func _quiet_target() -> Dictionary:
	if not CoopWalkers.on_foot() or QuietCase.reach_problem(GameState, GameState.local_player_id) != "":
		return {}
	return {"at": ClaimPatch.ground(QuietCase.HATCH_AT) + Vector3.UP, "verb": QuietCase.line("verb"), "action": &"interact", "quiet": true}


## In at the front door, once the host says so. The rover waits where it is.
func _ask_into_quiet_house() -> void:
	var answer: Variant = await FarmCommands.request(&"quiet_step", ["enter", int(GameState.quiet_state.get("step", 0))])
	if not is_inside_tree() or _moving:
		return
	if answer is Dictionary and answer.get("ok", false):
		_moving = true
		WalkAreaScene.begin(QuietHouse.ID, _rover.global_transform)
		SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)
	else:
		_hud.push_log(WellUI.said_by(answer))


## Out again: on foot in front of the door, with the rover where it was parked.
func _leave_quiet_house() -> void:
	if not GameState.rover_is_away(_rover.rover_id):
		_rover.global_transform = ZoneDepth.arrive_at
	if GameState.place_of(GameState.local_player_id) != ZonePresence.FARM:
		return
	if FarmCommands.guest:
		CoopWalkers.went_out(QuietCase.DOOR_AT.x, QuietCase.DOOR_AT.y)
	else:
		CoopWalkers.stand(GameState.local_player_id, QuietHouse.door_spot(GameState.dug))


## Slice 1237: E on foot at the door of The Maybe or of the colony ruin goes in.
func _walk_in_target() -> Dictionary:
	if not CoopWalkers.on_foot() or not CoopWalkers.is_out_on_farm(GameState.local_player_id):
		return {}
	var door: Dictionary = FootDoor.door_near(ClaimCase.foot_of(GameState, GameState.local_player_id))
	if door.is_empty():
		return {}
	return {"at": ClaimPatch.ground(door.at) + Vector3.UP, "verb": door.verb, "action": &"interact", "walk_in": door.area}


## Out of The Maybe or the ruin, the way this player came in: on foot in front of the door, or in
## the rover where it was parked.
func _leave_by_door(area_id: String) -> void:
	if not GameState.rover_is_away(_rover.rover_id):
		_rover.global_transform = ZoneDepth.arrive_at
	if not FootDoor.on_foot or GameState.place_of(GameState.local_player_id) != ZonePresence.FARM:
		return
	var at: Vector3 = FootDoor.spot_of(area_id, GameState.dug)
	if FarmCommands.guest:
		CoopWalkers.went_out(at.x, at.z)
	else:
		CoopWalkers.stand(GameState.local_player_id, at)


## Slice 510: E on foot at Burrow End's door. While the lamp is dark, the answer says so.
func _burrow_target() -> Dictionary:
	if not CoopWalkers.on_foot() or BurrowCase.reach_problem(GameState, GameState.local_player_id) != "":
		return {}
	return {"at": ClaimPatch.ground(BurrowCase.HATCH_AT) + Vector3.UP, "verb": BurrowCase.line("verb"), "action": &"interact", "burrow": true}


func _open_umbra() -> void:
	var open: bool = UmbraQuests.opened(GameState)
	if open and _society == null:
		_society = UmbraCast.new(_umbra_camp, $WorldView/WorldViewport/World/Sun)
	_umbra_camp.set_open(open)


func _umbra_talk(what: int) -> void:
	if what == UmbraQuests.BOARD or (what == UmbraQuests.HESTER and UmbraTalk.business(GameState, "hester")):
		UmbraTalkUI.open_for(self, what)
	elif what in [UmbraQuests.HESTER, UmbraQuests.DESMOND]:
		ConversationUI.open_for(self, UmbraTalk.PEOPLE[what])
	else:
		var reply: Dictionary = await FarmCommands.request(&"umbra_do", [what])
		_society.speak(what, reply.get("said", WellUI.said_by(reply)))


func _open_lake_camp_job(target: Variant) -> bool:
	match target:
		"eclipse_sheet":
			LakeJobs.open(self, UmbraCrescentQuest.ID)
		"nap_door":
			LakeJobs.open(self, UmbraBlanketQuest.ID)
		_:
			return false
	return true


## E goes to the nearest person, board or meter.
func _umbra_target() -> Dictionary:
	if not CoopWalkers.on_foot() or _society == null or not _umbra_camp.is_open():
		return {}
	var foot: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not UmbraCamp.covers(foot, UmbraMeters.num("reach_m")):
		return {}
	var spots: Array = [[UmbraQuests.BOARD, UmbraQuests.spot(UmbraQuests.BOARD), UmbraQuests.words("board")]]
	if GameState.umbra_stage != "":
		spots.append(["card", UmbraMeters.card_at(), UmbraMeters.line("verb_card")])
		spots.append(["rover", UmbraStone.stand_spot(), UmbraStone.line("verb")])
	if UmbraMeters.stage_index(GameState.umbra_state) >= UmbraCase.ORDER.find("viewed"):
		spots.append(["rack", UmbraMeters.rack_at(), UmbraMeters.line("verb_rack")])
	for i: int in _society.people.size():
		if _society.people[i].visible:
			var tag: NameTag = _society.people[i].get_node("NameTag")
			spots.append([i, UmbraQuests.spot(i), UmbraQuests.words("talk").format({"name": tag.words})])
	if LakeJobs.offered(GameState, UmbraCrescentQuest.ID):
		spots.append(["eclipse_sheet", UmbraCrescentQuest.spot(), NpcTalk.verb("imogen")])
	if SideCase.stage_of(GameState, UmbraBlanketQuest.ID) == "done" and foot.distance_to(UmbraBlanketQuest.door_spot()) <= 1.25:
		spots.append(["nap_door", UmbraBlanketQuest.door_spot(), UmbraBlanketQuest.line("door")])
	var nearest: Dictionary = {}
	for spot: Array in spots:
		if UmbraMeters.reach_problem(GameState, GameState.local_player_id, spot[1]) != "":
			continue
		var at: Vector3 = ClaimPatch.ground(spot[1]) + Vector3.UP
		if nearest.is_empty() or _nearer_to_me(at, nearest["at"]):
			nearest = {"at": at, "verb": spot[2], "action": &"interact", "umbra": spot[0]}
	return nearest


## Only the host opens the door, so a guest starts walking once the pass is there.
func _ask_into_burrow_end() -> void:
	var answer: Variant = await FarmCommands.request(&"burrow_step", ["enter"])
	if not is_inside_tree() or _moving:
		return
	if answer is Dictionary and answer.get("ok", false):
		_moving = true
		WalkAreaScene.begin(BurrowEnd.ID, _rover.global_transform)
		SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)
	else:
		_hud.push_log(WellUI.said_by(answer))


## Out again: on foot before the door, with the rover where it was left.
func _leave_burrow_end() -> void:
	if not GameState.rover_is_away(_rover.rover_id):
		_rover.global_transform = ZoneDepth.arrive_at
	if GameState.place_of(GameState.local_player_id) != ZonePresence.FARM:
		return
	if FarmCommands.guest:
		CoopWalkers.went_out(BurrowCase.DOOR_AT.x, BurrowCase.DOOR_AT.y)
	else:
		CoopWalkers.stand(GameState.local_player_id, BurrowEnd.door_spot(GameState.dug))


## Slice 417: E on foot at the camp's radio, once the ring has called.
## The walker this PC moves, or null: the bridge lifts it out of the deck.
func _own_walker() -> CharacterBody3D:
	return _walkers.pet_target(GameState.local_player_id) as Walker if CoopWalkers.on_foot() and is_instance_valid(_walkers) else null


func _bridge_target() -> Dictionary:
	if not CoopWalkers.on_foot() or BridgeUI.reach_problem() != "":
		return {}
	return {"at": SticksBridge.work_at(), "verb": BridgeUI.verb(), "action": &"interact", "bridge": true}


## The project board by Station Square, and the footbridge it can build (StationProjects).
func _projects_target() -> Dictionary:
	if not CoopWalkers.on_foot():
		return {}
	var me: String = GameState.local_player_id
	if StationProjects.by_board(GameState, me):
		return {"at": ClaimPatch.ground(StationProjects.board_at()) + Vector3.UP, "verb": StationProjects.prompt(StationProjects.word("verb_board")), "action": &"interact", "project": ""}
	var verb: String = StationProjects.site_verb(GameState, StationProjects.FOOTBRIDGE, StationProjects.site_state(GameState, me, StationProjects.FOOTBRIDGE))
	if verb == "":
		return {}
	var at: Vector2 = ClaimCase.foot_of(GameState, me)
	return {"at": Vector3(at.x, Footbridge.ground(at, GameState.dug) + 1.0, at.y), "verb": StationProjects.prompt(verb), "action": &"interact", "project": StationProjects.FOOTBRIDGE}


func _use_project(id: String) -> void:
	if id == "":
		ProjectBoardUI.open_for(self)
		return
	var told: String = await StationProjects.press_site(GameState, id)
	if is_inside_tree() and told != "":
		_show_inspect(told)


func _ring_target() -> Dictionary:
	if not CoopWalkers.on_foot() or RingUI.reach_problem() != "":
		return {}
	return {"at": ClaimPatch.ground(RingCase.RADIO_AT) + Vector3.UP, "verb": RingUI.verb(), "action": &"interact", "ring": true}


## Slice 418: E on foot at the camp table, once the vote has come to the ground.
func _vote_target() -> Dictionary:
	if not CoopWalkers.on_foot() or VoteUI.reach_problem() != "":
		return {}
	return {"at": ClaimPatch.ground(VoteCase.TABLE_AT) + Vector3.UP, "verb": VoteUI.verb(), "action": &"interact", "vote": true}


func _drum_sale_target() -> Dictionary:
	var me: String = GameState.local_player_id
	if not MarmaladeRun.at_bay(GameState, me):
		return {}
	# Only the player whose own rover carries the drum sells; a passenger keeps hop-off.
	var carrier: String = str(GameState.marmalade_state.get("drum_at", ""))
	if GameState.rover_for(me) != carrier or (CoopWalkers.is_riding(me) and CoopWalkers.riding_rover(me) != carrier):
		return {}
	return {"at": RoverAutopilot.stop_position("bram_bay"), "verb": MarmaladeRun.line("verb_sell"), "action": &"interact", "barrel": "sell"}


func _use_barrel(job: String) -> void:
	var answer: Variant
	match job:
		"load":
			answer = await FarmCommands.request(&"marmalade_load", [GameState.marmalade_state.get("round", -1)])
		"sell":
			var batch: Dictionary = GameState.marmalade_state
			answer = await FarmCommands.request(&"marmalade_sell", [batch.round, batch.drum_at])
		_:
			BarrelUI.open_for(self)
			return
	if is_inside_tree():
		_hud.push_log(WellUI.said_by(answer))


func _barrel_chosen() -> String:
	return str(verb_target().get("barrel", ""))


## Whether `a` is nearer than `b` to where this player stands (flat distance).
func _nearer_to_me(a: Vector3, b: Vector3) -> bool:
	var standing: Variant = GameState.standing_at(GameState.local_player_id)
	if not standing is Vector3:
		return false
	var me := Vector2((standing as Vector3).x, (standing as Vector3).z)
	return me.distance_to(Vector2(a.x, a.z)) < me.distance_to(Vector2(b.x, b.z))


## Slice 381: V's prompt from this player's stopped rover where V reads for the claim.
func _claim_sight_target() -> Dictionary:
	if _claim_patch == null or not _rover.is_stopped():
		return {}
	var sight: Dictionary = ClaimPatch.sight_at(GameState.claim_state, Vector2(_rover.global_position.x, _rover.global_position.z))
	if sight.is_empty():
		return {}
	return {"at": _rover.global_position, "verb": sight.verb, "action": &"survey", "rover_id": _rover.rover_id}


func _use_claim(kind: String) -> void:
	_claim_used = kind
	if kind in ["hook", "board"]:
		ClaimUI.open_for(self, kind)
		return
	if _claim_asking:
		return  # A guest's second press before the host has answered the first.
	_claim_asking = true
	var why: String = ""
	match kind:
		"scoop":
			why = await FarmCommands.request(&"claim_scoop")
		"plant":
			why = await FarmCommands.request(&"claim_plant")
		"pull":
			why = await FarmCommands.request(&"claim_pull")
	_claim_asking = false
	if is_inside_tree():
		var said: String = ClaimPatch.use_log(kind, why)
		if said != "":
			_hud.push_log(said)


## V where it reads for the claim: a line to the seam, or the check post from the mark.
func _claim_survey() -> void:
	if not _rover.is_stopped():
		_hud.push_log("CLAIM: stop the rover first.")  # [PLACEHOLDER]
		return
	var record: Dictionary = await FarmCommands.request(&"claim_survey")
	if record.is_empty() or not is_inside_tree():
		return
	_survey_line.forget()
	for said: String in ClaimPatch.survey_log(record):
		_hud.push_log(said)


## Somebody's words go on a speech card, and stay in the log as well.
func _hear(who: String, answer: Variant) -> void:
	var words: String = WellUI.said_by(answer)
	_hud.push_log(words)
	if not (answer is Dictionary and not answer.get("ok", true)):
		SideCardUI.open_words(self, who, words)


## The character the interact key would talk to now ("" for none): only when it is the
## verb verb_target settles on, so the prompt and the key always agree.
func _npc_chosen() -> String:
	var target: Dictionary = _npc_target()
	if target.is_empty():
		return ""
	return target["npc"] if verb_target().get("npc", "") == target["npc"] else ""


## Opens the conversation with Bram or Dr. Lin (NpcTalk).
func _talk_to_npc(id: String) -> void:
	NpcTalk.talk(self, id)


## Slice 326: the frozen pool's verb; last in verb_target so the rover and pad verbs win.
func _frost_pool_target() -> Dictionary:
	if CoopWalkers.is_riding(GameState.local_player_id):
		return {}
	var who: String = GameState.local_player_id
	if not GameState.fishing_poles.has(who) and Fishing.at_rack(GameState, who):
		return {"at": ClaimPatch.ground(Fishing.RACK) + Vector3.UP, "verb": "Take a spare pole", "action": &"interact", "rack": true}
	if Fishing.at_bench(GameState, who):
		return {"at": ClaimPatch.ground(Fishing.BENCH) + Vector3.UP, "verb": "Rod bench", "action": &"interact", "rod_bench": true}
	var frost_pool: Dictionary = _frost_pool_in_reach()
	if frost_pool.is_empty():
		return {}
	if not CoopWalkers.is_out_on_farm(GameState.local_player_id):
		return {"at": frost_pool.at, "verb": Fishing.GET_OUT, "action": &"get_out_in"}
	var words: String = "Fish" if GameState.fishing_poles.has(who) else Fishing.NEED_POLE
	return {"at": frost_pool["at"], "verb": words, "spot": frost_pool.spot, "action": &"interact", "away_m": frost_pool["away_m"]}


## True when the key would fish the frost pool: it is the verb verb_target settles on
## (so riders, and the rover and pad verbs, win over it).
func _frost_pool_chosen() -> bool:
	var frost_pool: Dictionary = _frost_pool_in_reach()
	return not frost_pool.is_empty() and verb_target().get("spot", "") == frost_pool.spot


## True when the tunnel mouth would take the rover: open, and no one else drives.
func _tunnel_open() -> bool:
	return not _moving and not TunnelRecall.closed(GameClock.elapsed_days) 			and CoopRovers.driver(GameState.rover_here(GameState.local_player_id)) in ["", GameState.local_player_id]


func _say_prompt(person: String, now: int) -> void:
	if person == _prompt_person and (person == "" or now - _prompt_said_at < PROMPT_AGAIN_MS):
		return
	_prompt_person = person
	_prompt_said_at = now
	FarmCommands.request(&"npc_prompt", [person])


## Reuse the prompt decision so a nearer person or machine can win E.
func _show_pickups(signs: PickupGlint) -> void:
	var who := GameState.local_player_id
	if not GnatView.G.outside(GameState, who):
		return
	var foot := ClaimCase.foot_of(GameState, who)
	# A pickup just changed the finds, so the old choice may be stale.
	_pickup_target = verb_target()
	_forage.mark_finds(signs, foot, _pickup_target)
	for slot: int in _mugs.left:
		var point := _mugs.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("mug") == slot)
	for slot: int in _frost.left:
		var point := _frost.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("frost") == slot)
	for slot: int in _dew.left:
		var point := _dew.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("dew") == slot)
	for slot: int in _pollen.left:
		var point := _pollen.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("pollen") == slot)
	for slot: int in _wash.left:
		var point := _wash.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("wash") == slot)
	for slot: int in _boats.left:
		var point := _boats.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("puff") == slot)
	for slot: int in _eggs.left:
		var point := _eggs.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("egg") == slot)
	for slot: int in _cores.left:
		var point := _cores.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("core") == slot)
	for slot: int in _asterisk.left:
		var point := _asterisk.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("asterisk") == slot)
	for slot: int in _display.left:
		var point := _display.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("display") == slot)
	for slot: int in _grit.left:
		var point := _grit.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("grit") == slot)
	for slot: int in _radios.left:
		var point := _radios.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("radio") == slot)
	for slot: int in _rabbits.left:
		var point := _rabbits.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("rabbit") == slot)
	for slot: int in _tortoises.left:
		var point := _tortoises.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("tortoise") == slot)
	for slot: int in _knocks.left:
		var point := _knocks.left[slot]
		signs.mark_ground(point, foot, _pickup_target.get("knock") == slot)
	for slot: int in _sand.left:
		var at: Vector2 = _sand.left[slot]
		signs.mark_ground(at, foot, _pickup_target.get("shape") == slot)
	# A buried nail is a secret until the finder has all five lamps.
	var nail: int = _nails.target().get("nails", -1)
	if nail >= 0 and GameState.survey_total < SurveyNails.LIMIT and not _nails.pending.get(nail, [0, false])[1]:
		signs.mark_ground(_nails.sites[nail], foot, _pickup_target.get("nails") == nail)
	if _bottles != null:
		_bottles.mark_bottles(signs, foot)
	if _skipping != null:
		_skipping.beach.mark_stones(signs, foot)
	_gnats.mark_flies(signs, foot, _pickup_target)


## Which find each ring batch shows as the one E would take.
func _chosen_pickup(verb: Dictionary) -> Array:
	var bottle: int = _bottles.target() if _bottles != null else -1
	var stone: int = _skipping.beach.target().get("slot", -1) if _skipping != null else -1
	return [verb.get("core"), verb.get("frost"), verb.get("asterisk"), verb.get("display"), verb.get("grit"), verb.get("radio"), verb.get("rabbit"), verb.get("tortoise"), verb.get("dew"), verb.get("pollen"), verb.get("wash"), verb.get("puff"), verb.get("egg"), verb.get("mug"), verb.get("knock"), verb.get("shape"), verb.get("forage"), verb.get("nails"), verb.get("gnat"), bottle, stone]


## Slice 1173: what the key does here, for the farm line. verb_target() is a long search, so while
## _process works out the line it asks once and keeps the answer for this frame's prompt.
func _line_target() -> Dictionary:
	if not _asking_line:
		return verb_target()
	if _kept_target.is_empty():
		_kept_target = verb_target()
		_kept_standing = GameState.standing_at(GameState.local_player_id)
	return _kept_target


## The same for the prompt, which comes after every node's _process. Only a parked vehicle, the
## fuel pump and the tractor errand's place are taken from the farm line: people and animals walk
## in their own _process, so their answer, and any answer after this player moved, is asked again.
func _prompt_target() -> Dictionary:
	var kept: Dictionary = _kept_target
	_kept_target = {}
	if kept.is_empty() or not CoopWalkers.on_foot() or _kept_standing != GameState.standing_at(GameState.local_player_id):
		return verb_target()
	var stays: bool = kept.get("action") == &"get_out_in" or kept["at"] == FarmFuel.PUMP_SPOT or kept == _tractor_target()
	return kept if stays else verb_target()


func _update_frame_prompt() -> void:
	_update_verb_prompt(Time.get_ticks_msec(), _prompt_target())


## Folding the labels leaves every action on its own key.
func _update_verb_prompt(now: int = Time.get_ticks_msec(), verb: Dictionary = verb_target()) -> void:
	# Slice 443: until the first drive the errand is the one thing to do, so nothing asks this
	# player to look closer or to see to the fuel.
	var chosen: Array = _chosen_pickup(verb)
	if chosen != _chosen_pickups and _glints != null:
		_chosen_pickups = chosen
		_glints.refresh()  # Walked into or out of reach: do not wait for the next tick.
	_pickup_target = verb
	if _toolbar != null:
		_show_tools(verb)
	# Only the actual E target gets the extra half meter.
	var person: String = verb.get("npc", "") if CoopWalkers.on_foot() else ""
	if not NpcRounds.has(person):
		person = ""
	_say_prompt(person, now)
	_verb_prompt.mouse_filter = Control.MOUSE_FILTER_STOP if verb.has("scenery") else Control.MOUSE_FILTER_IGNORE
	_offers = here_actions(verb)
	# A sight or a weighing already has the main label. Only the tractor lines fold.
	if verb.get("action") == &"survey":
		_offers.erase(verb)
		if verb.has("reason"):
			verb = {"at": verb.at, "verb": verb.reason, "action": &""}
	_point_verb(_verb_prompt, {} if verb.get("verb", "") == VERB_LOOK and _on_errand() else verb, Vector2.ZERO)
	var first: Dictionary = {} if _offers.is_empty() else _offers[0]
	for action: StringName in OFFER_ACTIONS:
		if action != first.get("action", &""):
			_offer_prompt(action).clear()
	# Slice 1271: never more than two key prompts at once. The actions menu lists the others.
	var tail: String = RoverFuel.more_text(_offers.size())
	if first.is_empty():
		return
	var extra: VerbPrompt = _offer_prompt(first.action)
	if first.has("reason"):
		first = {"at": first.at, "verb": first.reason, "action": &""}
	_point_verb(extra, first, Vector2(0, -48), tail)
	if not extra.visible or not _verb_prompt.visible:
		return
	# At the top edge the offer may have to sit below the main verb.
	var main: Rect2 = _verb_prompt.get_rect().grow(6)
	if main.intersects(extra.get_rect()):
		extra.point_at(_clear_of(extra, main, extra.get_rect().get_center().x), first.verb, first.action, tail)


func here_actions(verb: Dictionary = verb_target()) -> Array[Dictionary]:
	var who: String = GameState.local_player_id
	var tank: Dictionary = GameState.fuel_gauge_target(GameState.local_player_id)
	var can: Dictionary = {}
	if _fuel_allowed(tank):
		can = RoverFuel.can_verb(GameState.fuel_can_at(who, tank.get("rover_id", "")))
	else:
		tank = {}
	var rows: Array[Dictionary] = _fuel.here_actions(tank, can, _setup_target())
	if verb.get("action") == &"survey":
		verb.player = who
		var why: String = _here_problem(verb)
		if why == "":
			rows.push_front(verb)
		else:
			verb.reason = why
			rows.append(verb)
	return rows


func _here_problem(row: Dictionary) -> String:
	if row.action != &"survey" or row.player != GameState.local_player_id:
		return _fuel.problem(row)
	if row.has("group_id"):
		if row.group_id != _weigh_animal_in_reach().get("group_id"):
			return "That animal is out of reach."
		return GameState.scale_problem()
	if _rover.rover_id != row.rover_id or CoopWalkers.away_from_own_rover() or _claim_sight_target().get("verb") != row.verb:
		return ClaimCase.line("nothing_to_sight")
	var why: String = TagOut.refusal(GameState, GameState.STEERING_ID)
	return why if why != "" else OrePocket.problem(GameState.get_sensor(GameState.STEERING_ID))


func _offer_prompt(action: StringName) -> VerbPrompt:
	match action:
		&"fuel_can":
			return _fuel_prompt
		&"dip_fuel_tank":
			return _dip_prompt
		&"calibrate_fuel_gauge":
			return _calibrate_prompt
	return _setup_prompt


## Where to point `extra` so it sits right above `main`, or below it when the top edge is in the way.
func _clear_of(extra: VerbPrompt, main: Rect2, x: float) -> Vector2:
	var bottom: float = main.position.y
	if bottom - extra.size.y < VerbPrompt.EDGE_PX:
		bottom = main.end.y + extra.size.y
	return Vector2(x, bottom + VerbPrompt.LIFT_PX)


## Wheel service needs a driver. On foot that key is free, even beside a full rack.
func _setup_target() -> Dictionary:
	if not CoopWalkers.on_foot() or not _rover.is_stopped():
		return {}
	var rid: String = _rover.rover_id
	var offer: String = GameState.tractor_offer(rid)
	if offer == "" or GameState.tractor_problem(rid, GameState.local_player_id) != "":
		return {}
	return {"at": _rover.global_position, "verb": offer, "action": &"wheel_service", "rover_id": rid}


## True for the host from a new farm to the first drive.
func _on_errand() -> bool:
	return GameState.tractor_job < GameState.TRACTOR_JOB_DONE and GameState.local_player_id == GameState.HOST_PLAYER_ID


## No fuel verb is offered on the errand, nor to a friend standing at the locked tractor.
func fuel_prompts_shown() -> bool:
	var tank: Dictionary = GameState.fuel_gauge_target(GameState.local_player_id)
	return _fuel_allowed(tank)


func _fuel_allowed(tank: Dictionary) -> bool:
	return not _on_errand() and not GameState.tractor_locked(str(tank.get("rover_id", "")))


## Above the hint line, and above the lake's caption while that shows.
func _prompt_floor() -> float:
	var picture: Node = _pucker_lake.opening() if _pucker_lake != null else null
	return maxf(_hint_clear(), picture.caption_height()) if picture != null else _hint_clear()


func _point_verb(prompt: VerbPrompt, target: Dictionary, shift: Vector2, tail: String = "") -> void:
	var camera: Camera3D = _world_camera
	var view: PhoneWorldView = _world_view
	if prompt == null or target.is_empty() or camera == null:
		if prompt != null:
			prompt.clear()
		return
	var at: Vector3 = (target["at"] as Vector3) + Vector3(0.0, VERB_HEIGHT_M, 0.0)
	if camera.is_position_behind(at):
		prompt.clear()
		return
	prompt.corner = _hud.strip.corner_rect() if _hud.put_away else Rect2()
	prompt.limit = view.clear_rect().size
	prompt.floor_px = _prompt_floor()
	if _pitch != null and _pitch.visible:
		prompt.floor_px += _pitch.size.y + VerbPrompt.EDGE_PX
	if _fetch != null and _fetch.visible:
		prompt.floor_px += _fetch.size.y + VerbPrompt.EDGE_PX
	prompt.label_origin = view.position
	prompt.point_at(view.position + camera.unproject_position(at) + shift, String(target["verb"]), target["action"] as StringName, tail)
	if not GameState.fetch_runs.is_empty():
		for pet: PetFollower in _pet_followers.values():
			pet.clear_prompt(prompt)


## The local player on foot and every rover in the scene, as circles Vector3(x, z, radius). The iced
## coffee truck's solid is switched off while it overlaps one, so it never pushes anybody.
func _coffee_truck_guard_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var me: String = GameState.local_player_id
	if CoopWalkers.is_out_on_farm(me):
		var spot: Vector3 = CoopWalkers.spot(CoopWalkers.out[me])
		out.append(Vector3(spot.x, spot.z, Walker.RADIUS_M))
	out.append_array(_rover_spots())
	return out


## Every rover in the scene, parked ones too, as circles the size of its real body: three along
## its length and a small one in each corner.
func _rover_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var rovers: Array[RoverController] = other_rover_nodes()
	if is_instance_valid(_rover):
		rovers.append(_rover)
	for rover: RoverController in rovers:
		var ahead: Vector3 = rover.global_transform.basis.z.normalized()
		var half: Vector2 = StonePieces.ROVER_HALF
		for along: float in [0.0, half.y - half.x, half.x - half.y]:
			var spot: Vector3 = rover.global_position + ahead * along
			out.append(Vector3(spot.x, spot.z, half.x))
		var corner: Vector2 = half - Vector2.ONE * ROVER_CORNER_M
		for side: Vector2 in [corner, -corner, Vector2(corner.x, -corner.y), Vector2(-corner.x, corner.y)]:
			var spot: Vector3 = rover.global_position + ahead * side.y + Vector3(ahead.z, 0.0, -ahead.x) * side.x
			out.append(Vector3(spot.x, spot.z, ROVER_CORNER_M))
	return out

func _process(delta: float) -> void:
	var targets: Dictionary = {}
	for player: String in GameState.player_pets:
		if GameState.place_of(player) != ZonePresence.FARM or CoopWalkers.is_in_area(player):
			continue
		if player != GameState.local_player_id and not CoopSession.players.has(player):
			continue
		var target := _walkers.pet_target(player)
		if is_instance_valid(target):
			targets[player] = target
	PetFollower.sync(_walkers, _pet_followers, targets, null, delta)
	StormCloud.on_farm(_walkers, delta)
	# After every node's _process (the camera moves in its own), so the label is
	# placed with this frame's view.
	_kept_target = {}
	_update_frame_prompt.call_deferred()
	if _tractor_shown_step != GameState.tractor_job:
		_refresh_tractor_markers()
	_tend_tractor_way(delta)
	var driving: bool = not CoopWalkers.away_from_own_rover() and not GameState.rover_is_away(_rover.rover_id)
	_hud.set_driving(driving)
	var door: Dictionary = GameState.dome_door_check(GameState.local_player_id)
	_hud.set_dome_usable(door.ok, door.line)
	_hud.set_clock(GameClock.format_now())
	_update_build_preview()
	if GameState.rover_is_away(_rover.rover_id):
		_hud.set_battery_away()
		_hud.set_fuel_away()
	else:
		if driving: _hud.set_speed(_rover.speed_mps())
		_hud.set_battery(GameState.rover_charge(_rover.rover_id))
		_hud.set_fuel(GameState.rover_fuel_reading(_rover.rover_id), GameState.fuel_can_on_rover(_rover.rover_id) > RoverFuel.RESIDUE)
	_hud.set_molt(GameState.molt_text() if GameState.has_skill_unlock("molt_on_phone") else "")
	_hud.set_storm_badge(StormForecast.badge_now())
	# Bram's number tags follow the device in use.
	if _bram_bay.rover_inside and Controls.shown_pad() != _bram_pad:
		_refresh_bram()
	if _inspect_left > 0.0:
		_inspect_left -= delta
		return
	var look: String = FirstLook.due(_rover, $WorldView/WorldViewport/World/TillOutline)
	if look != "":
		_show_inspect(look)
		return
	# One message at a time. What the mouse has just been moved onto comes first; once it has been
	# read, a resting mouse gives the line back to whatever the farm has to say.
	var hovered: Clickable = Clickable.hovered
	var hover_text: String = hovered.hint if is_instance_valid(hovered) else ""
	_mouse_still_s += delta
	var mouse: Vector2 = Pads.mouse_at(get_viewport(), _mouse_at)
	if mouse != _mouse_at:
		_mouse_at = mouse
		_mouse_still_s = 0.0
	_hover_left -= delta
	if hover_text != _hover_said:
		_hover_said = hover_text
		_hover_left = _reading_time(hover_text) if _mouse_still_s < MOUSE_MOVED_S else 0.0
	_asking_line = true
	var farm_line: String = _farm_line() if _hover_left <= 0.0 or hover_text == "" else ""
	_asking_line = false
	var color: Color = hint_color(hover_text) if farm_line == "" and hover_text != "" else ScopeTheme.INK
	# A color set again is a theme change for the label, even when it is the same color.
	if _hover_hint.get_theme_color(&"font_color") != color:
		_hover_hint.add_theme_color_override(&"font_color", color)
	_hover_hint.text = farm_line if farm_line != "" else hover_text


## The one thing the bottom line says: an empty tank, the tractor errand, what is in front of the
## player, where the rover went, the next place of an open quest, and last how far the rover is.
##
## The first line that isn't empty is the answer, so the ones after it are not worked out.
func _farm_line() -> String:
	var host: bool = GameState.local_player_id == GameState.HOST_PLAYER_ID
	var line: String = _flat_text()
	# The host's errand is their own job. A guest's line only tells how their rover drives, so it can wait.
	if line == "" and host:
		line = _errand_line()
	if line == "":
		line = _terminal_prompt()
	if line == "":
		line = _weigh_prompt()
	if line != "":
		return line
	var caption: String = walker_caption()
	if PlaceBearing.drops_caption(GameState.tractor_job, host, caption):
		caption = ""
	var far: String = ""
	if caption.begins_with(FarmWalkers.AWAY_PREFIX):
		far = caption
		caption = ""
	if caption != "":
		return caption
	if not host:
		line = _errand_line()
	if line != "":
		return line
	for ask: Callable in [_rover.away_text, _first_plant_hint, _survey_hint, _second_hint, _house_call_hint, _star_hint, _ping_hint, _liar_hint, _nana_hint, _echo_hint, _somewhere_hint]:
		line = ask.call()
		if line != "":
			return line
	return far


func _errand_line() -> String:
	var errand: String = tractor_hint_line()
	if errand == "":
		return ""
	# Slice 349: with SHOW THE WAY off the hint says how far the errand's place is.
	var pad: String = PlaceBearing.errand_line(GameState.tractor_job, GameState.local_player_id == GameState.HOST_PLAYER_ID, _walkers.own_at(), GameState.tractor_errand_at())
	return errand + ". " + pad if pad != "" else errand


## The errand's hint, or "" for the host while something else on screen already names that
## step's key: one prompt for one action, on the keyboard and on a pad. Picking up and fitting
## have the floating label. Getting in has the walkers' caption, which walker_caption() drops
## in turn while the floating label says it.
func tractor_hint_line() -> String:
	var line: String = GameState.tractor_hint(GameState.local_player_id)
	if line == "" or GameState.local_player_id != GameState.HOST_PLAYER_ID:
		return line
	if GameState.tractor_job == GameState.TRACTOR_JOB_BOARD:
		return "" if _walkers.hint() == "%s: %s" % [Controls.prompt(&"get_out_in"), FarmWalkers.GET_IN_CAPTION] else line
	var target: Dictionary = _tractor_target()
	if target.is_empty() or _verb_prompt == null or not _verb_prompt.visible:
		return line
	return "" if target == _line_target() else line


## Which key tills and plants, until the first cell is planted: only from the seat of a rover
## that is here.
func _first_plant_hint() -> String:
	if CoopWalkers.away_from_own_rover() or _rover.away_text() != "" or _rover.soil_grid == null:
		return ""
	var cell: Vector3i = _rover.cell_under()
	var hint: String = GameState.first_plant_hint(GameState.local_player_id, _rover.soil_grid.get_cell_item(cell))
	var why: String = GameState.field_problem(cell)
	return why if hint != "" and why in [GameState.FIELD_LANE, GameState.RESTING_SOIL] else hint


## The walkers' caption line, or "" when the world prompt on screen already says the
## same (get in, ride with, hop off): one prompt, not two. Locked and "No free seat" lines
## have no world prompt, and the caption returns whenever the prompt is hidden or names
## another verb. How far the rover is steps aside for any world prompt.
func walker_caption() -> String:
	var caption: String = _walkers.hint()
	if caption == "" or _verb_prompt == null or not _verb_prompt.visible:
		return caption
	if caption.begins_with(FarmWalkers.AWAY_PREFIX):
		return ""
	# Only a line that starts with this key can say the same as the prompt.
	var key: String = Controls.prompt(&"get_out_in")
	if not caption.begins_with("%s: " % key):
		return caption
	var target: Dictionary = _line_target()
	if target.get("action", &"") != &"get_out_in":
		return caption
	var verb: String = String(target.get("verb", ""))
	if caption == "%s: %s" % [key, verb] or (verb == VERB_ROVER and caption == "%s: %s" % [key, FarmWalkers.GET_IN_CAPTION]):
		return ""
	return caption


## The hover label's colour for `text`: the band colour when the text names a
## band (IN TOLERANCE teal, GUARD BAND amber, OUT OF TOLERANCE red), else plain ink.
static func hint_color(text: String) -> Color:
	for band: int in [DriftingSensor.Band.OUT_OF_TOLERANCE, DriftingSensor.Band.GUARDBAND, DriftingSensor.Band.IN_BAND]:
		if text.contains(DriftingSensor.band_label(band)):
			return DriftingSensor.band_color(band)
	return ScopeTheme.INK


func _show_inspect(text: String) -> void:
	_hover_hint.text = text
	_hover_hint.add_theme_color_override(&"font_color", hint_color(text))
	_inspect_left = _reading_time(text)


static func _reading_time(text: String) -> float:
	return maxf(INSPECT_SECONDS, text.length() * INSPECT_SECONDS_PER_CHAR)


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
	if _refuse_on_foot():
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


## The phone's LOOM button, and its key.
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


func _on_wrap_encoder_pressed() -> void:
	var reason: String = await FarmCommands.request(&"wrap_steering_filaments")
	if is_inside_tree():
		_hud.push_log("Steering encoder wrapped." if reason == "" else reason, reason != "")


## Seats a spool in the relay. While an open quest step carries Thread the
## Spool for this player (quests design section 7.4), the game is played first.
## The host seats the same spool whatever the score: a skip, the game switched
## off and a poor try all send the same seat. The host refuses a seat for a
## player on foot or with no spool to seat, and both are checked here before
## the game opens. Unlike a block stack, it seats a spool with the rover away
## or moving, so the plain seat asks for neither.
func _on_slot_spool_pressed() -> void:
	if _refuse_on_foot():
		return
	if _spool_game != null and _spool_game.is_playing():
		return
	var arguments: Array = []
	var seat: String = ""
	var due: bool = QuestEngine.has_minigame_step(GameState, MinigameScore.THREAD_THE_SPOOL, "", GameState.local_player_id)
	if due and GameState.can_slot_spool() and MinigameSettings.mode() != MinigameSettings.Mode.OFF:
		# The game takes the rover's controls for its 8 s: a rover that is here
		# and rolling is stopped first, as for Wring the Blocks.
		if _rover.away_text() == "" and not _rover.is_stopped():
			_hud.push_log("SILK SPOOL: stop the rover first.")
			return
		if _spool_game == null:
			_spool_game = SPOOL_SCENE.instantiate()
			_hud.get_parent().add_child(_spool_game)
		# The clock is in the seed: the next spool does not sway the same way.
		var motion_seed: int = hash([GameState.optical_silk_spools, Time.get_ticks_usec()])
		var share: float = MinigameScore.sweet_share(GameState, GameState.local_player_id, MinigameScore.THREAD_SKILL)
		var score: int = await _play_farm_minigame(
			_spool_game, MinigameScore.THREAD_THE_SPOOL, motion_seed,
			func(seed_value: int) -> void: _spool_game.play(share, MinigameSettings.mode(), seed_value, "The relay's slot"))
		if not is_inside_tree():
			return
		if score >= 0:
			# With no game played nothing more is sent: the seat is as it always was.
			arguments = [score, _round_helper]
			seat = " " + MinigameScore.seat_text(score)
	var replaced: bool = GameState.relay_slotted
	var local_reason: String = FarmCommands.local_refusal(&"slot_spool_into_relay", arguments) if FarmCommands.guest else ""
	var installed: bool = bool(await FarmCommands.request(&"slot_spool_into_relay", arguments))
	if not installed and is_inside_tree():
		# A key with the phone put away has no button to show why, so say it.
		_hud.push_log(FarmCommands.no_spool_text(local_reason), true)
	if installed and is_inside_tree():
		if FarmCommands.guest:
			# The relay itself may not have reached this copy yet.
			_hud.push_log("Silk spool installed.%s" % seat)
			return
		_hud.push_log("%s installed%s. Uplink lag × %s.%s" % [
			"Damaged silk spool" if GameState.slotted_spool_damaged else "Optical silk spool",
			", the old one taken out" if replaced else "", SP811.number(GameState.get_relay_lag_multiplier(), 2), seat])


## Plays `game` with an un-scored practice swing before the player's first real
## round on this machine (docs/design/quests_levels_story.md section 7.5).
## `counts` is false when no quest step can accept the score (practice only,
## e.g. Wring the Blocks outside Orin's ask): practice rounds never get a helper.
## Restores `RoverController.input_blocked` even on an early exit.
func _play_farm_minigame(game: Control, game_id: String, motion_seed: int, play_round: Callable, can_continue: Callable = Callable(), counts: bool = true) -> int:
	var place: String = CoopWatch.ROVER if game_id == MinigameScore.SET_THE_ZERO else CoopWatch.place_for(game_id)
	var was_blocked: bool = RoverController.input_blocked
	RoverController.input_blocked = true
	_round_helper = ""
	if not MinigameSettings.practiced(game_id):
		game.set(&"practice", true)
		game.set(&"helper_name", "")
		play_round.call(motion_seed)
		CoopWatch.begin(game, game_id, place)
		await Signal(game, &"finished")
		game.set(&"practice", false)
		if not is_inside_tree() or (can_continue.is_valid() and not bool(can_continue.call())):
			RoverController.input_blocked = was_blocked
			return MinigameScore.SKIPPED
		MinigameSettings.mark_practiced(game_id)
		motion_seed = hash([motion_seed, 1])
	game.set(&"practice", false)
	if counts:
		var claimed: String = MinigameHelper.find_helper(GameState.local_player_id, place, null, null, null, null, null, _local_farm_position())
		var started: Variant = await FarmCommands.request(&"start_minigame", [place, claimed])
		if not is_instance_valid(game) or not is_inside_tree() or (can_continue.is_valid() and not bool(can_continue.call())):
			RoverController.input_blocked = was_blocked
			return MinigameScore.SKIPPED
		_round_helper = str((started as Dictionary).get("helper", "")) if started is Dictionary and (started as Dictionary).get("ok", false) else ""
		game.set(&"helper_name", CoopUI.player_name(_round_helper) if _round_helper != "" else "")
	else:
		game.set(&"helper_name", "")
	play_round.call(motion_seed)
	CoopWatch.begin(game, game_id, place)
	var score: int = await Signal(game, &"finished")
	game.set(&"helper_name", "")
	RoverController.input_blocked = was_blocked
	return score


## Live world position of the local player on the farm, or null when unavailable.
func _local_farm_position() -> Variant:
	if CoopWalkers.on_foot():
		return null  # The helper lookup already has the walker position.
	if _rover != null and _rover.away_text() == "":
		return _rover.global_position
	return null


func _on_silk_changed(_spools: int) -> void:
	_refresh_relay_hud()


func _on_relay_changed(_slotted: bool) -> void:
	_gossamer_up = GameState.gossamer_link_up()
	_refresh_relay_hud()
	_rover.broadcast_state()  # lag readout picks up the relay multiplier


## A live phone line: logged, and marked shown so the next scene does not replay it.
func _log_phone_line(text: String, waits: bool = false) -> void:
	if text == GameState.TRACTOR_BOARDED_LINE and GameState.local_player_id == GameState.HOST_PLAYER_ID:
		text = GameState.tractor_controls_line()
	if waits:
		_hud.list_waiting(text)
	else:
		_hud.push_log(text)
	GameState.phone_mark_shown()


func _on_quests_changed() -> void:
	_refresh_relay_hud()
	var up: bool = GameState.gossamer_link_up()
	if up != _gossamer_up:
		_gossamer_up = up
		_rover.broadcast_state()


func _refresh_relay_hud() -> void:
	_hud.set_relay(GameState.relay_slotted, GameState.slotted_spool_damaged, GameState.spool_count_text(), GameState.can_slot_spool(), GameState.gossamer_status_text(), GameState.gossamer_link_up(), GameState.relay_silk_word())
	_hud.set_encoder_wrap(GameState.terracotta_wrap_open(), GameState.whole_spools_of(StringName(GameState.TERRACOTTA_KNEE)) > 0)


## "[ lowers and ] raises" (or the pad buttons): which key moves the set point which way.
static func set_point_keys_text() -> String:
	return "%s lowers and %s raises the set point. Even a moment outside the moisture band cuts the price for good." % [
		Controls.prompt(&"setpoint_down"), Controls.prompt(&"setpoint_up")]


func _on_soil_tilled(cell: Vector3i) -> void:
	_hud.push_log("Tilled cell (%s, %s). %s again plants %s (%s CR seed%s). %s changes the seed. %s" % [
		SP811.integer(cell.x), SP811.integer(cell.z), Controls.prompt(&"rover_till"), GameState.crop_name(GameState.current_seed()),
		SP811.integer(GameState.seed_cost(GameState.current_seed())),
		ElevatorLasts.price_words(GameState.elevator_state, GameState.current_seed()), Controls.prompt(&"cycle_seed"),
		set_point_keys_text()])


## Space on tilled soil: harvest a ready crop, report a growing one, or plant.
func _on_tilled_cell_used(cell: Vector3i, seed_id: String, offset_steps: int, shown_cost: int) -> void:
	if GameState.is_crop_ready(cell):
		var entry: Dictionary = await FarmCommands.request(&"harvest_crop", [cell])
		if not is_inside_tree():
			return
		if not entry.has("crop_id"):
			_hud.push_log("HARVEST FAILED: %s" % entry.get("reason", "Nothing is ready here."))
			return
		var grade: String = ("square: %s" % Glitches.why(GameState, GameState.SOIL_PROBE_ID, GameClock.get_day_index()) if entry.get("square", false) # [PLACEHOLDER]
			else ZoneSign.line("priced") if ZoneSign.marks_down(GameState, entry)
			else "in spec" if entry["in_spec"]
			else "OFF SPEC: the soil left its moisture band on %s days" % SP811.integer(entry["out_of_band_days"]))
		# A guest's copy of the bin may lag the host's.
		_hud.push_log("HARVESTED %s, %s.%s" % [GameState.crop_name(entry["crop_id"]), grade, "" if FarmCommands.guest
			else " Bin: %s items for Lin at Bram's bay." % SP811.integer(GameState.harvest_bin.size())])
	elif GameState.plantings.has(cell):
		_hud.push_log(GameState.crop_status_text(cell) + ". " + set_point_keys_text())
	else:
		var why: String = GameState.field_problem(cell)
		if why != "":
			_hud.push_log(why)
			return
		var problem: String = await FarmCommands.request(&"plant_crop", [cell, seed_id, offset_steps, shown_cost])
		if not is_inside_tree():
			return
		if problem.is_empty():
			_hud.push_log("PLANTED " + GameState.planting_reply(cell, seed_id))
		else:
			_hud.push_log("PLANT FAILED: " + problem, true)


func _on_till_rejected(reason: String) -> void:
	_hud.push_log(reason if reason in [GameState.FIELD_LANE, GameState.RESTING_SOIL] else "TILL FAILED: %s" % reason)


func _on_dig_rejected(reason: String) -> void:
	_hud.push_log(reason if reason == BuiltWheels.NO_DIGGER else "DIG FAILED: %s" % reason + (" Dig on the hills outside." if reason == RoverController.ROCK_REFUSAL else ""))


## Each press answers for itself. The tractor stands still, so its hint line would stay quiet.
func _on_shovel_refused(reason: String) -> void:
	_hud.push_log(reason + (" Dig on the hills outside." if reason == RoverController.ROCK_REFUSAL else ""))


func _on_fill_rejected(reason: String) -> void:
	_hud.push_log(reason if reason == BuiltWheels.NO_DIGGER else "FILL FAILED: %s" % reason)


const GAUGE_KIND_TEXT: Dictionary = {
	GaugeSet.NEW: "a new size for the set",
	GaugeSet.BETTER: "it improves the set",
	GaugeSet.DUPLICATE: "a duplicate, kept as a spare",
}


## More new blocks than this at once are summed up in one log line.
const BLOCKS_TOLD_ONE_BY_ONE: int = 3


func _on_blocks_changed() -> void:
	var fresh: Array[Vector2i] = []
	for cell: Vector2i in GameState.found_blocks:
		if not cell in _blocks_told:
			fresh.append(cell)
	if fresh.size() > BLOCKS_TOLD_ONE_BY_ONE:
		# A farm that arrived all at once (a load or a join): one line, not a
		# line and three set placements per block.
		_hud.push_log("%d REFERENCE BLOCKS ON RECORD." % fresh.size())
		_blocks_told.append_array(fresh)
		fresh.clear()
	for cell: Vector2i in fresh:
		var block: Dictionary = ReferenceBlock.at(GameState.world_seed, cell)
		if not block.is_empty():
			var kind: StringName = GaugeSet.finding(GameState.world_seed, _blocks_told, block)
			_hud.push_log("FOUND A REFERENCE BLOCK: %s° angle, ±%s° (k = %s). %s checks a sensor with it." % [
				SP811.number(block["certified"], 0), SP811.number(block["u"], 2), SP811.number(block["k"], 0), Controls.prompt(&"check_block")])
			var told: Array = []
			told.assign(_blocks_told)
			told.append(cell)
			var took: int = GaugeSet.size_taken(GameState.world_seed, told, cell)
			_hud.push_log("%sGAUGE BLOCK %s in, grade %s: %s." % ["LOW-EXPANSION " if LowExpansionBlocks.is_low_expansion(cell) else "",
					SP811.number(GaugeSet.size_in(took), 4), GaugeSet.GRADES[block["grade"]], GAUGE_KIND_TEXT[kind]])
		_blocks_told.append(cell)
	_hud.set_gauge_set(GaugeSet.text(GameState.gauge_pieces()))


func _on_pockets_changed() -> void:
	for cell: Vector2i in GameState.found_pockets:
		if not cell in _pockets_told:
			_pockets_told.append(cell)
			if Fishing.on_counter(GameState, cell) or KeptSpots.sand().has(cell):
				continue  # moved from under the counter or the sand, not dug (RiverSave._clear_ore)
			_hud.push_log("FOUND AN ORE POCKET: +%s crystal ore" % SP811.integer(OrePocket.ORE))


func _on_stone_changed() -> void:
	# Taking a piece up has its own line.
	if GameState.stone > _stone_told and GameState.stone_pieces.size() >= _pieces_told:
		_hud.push_log("STONE +%d%s" % [GameState.stone - _stone_told,
				"" if FarmCommands.guest else " (%d)" % GameState.stone])
	_stone_told = GameState.stone
	_pieces_told = GameState.stone_pieces.size()


## N: the next kind of piece for B to build.
func _cycle_stone_kind() -> void:
	_stone_kind = StonePieces.next_kind(_stone_kind)
	_hud.push_log("STONE PIECE: %s (%d stone)" % [StonePieces.kind_name(_stone_kind), StonePieces.cost(_stone_kind)])


func _build_pressed(event: InputEvent) -> bool:
	return event.is_action_pressed(&"build_next") or event.is_action_pressed(&"build_rotate") or event.is_action_pressed(&"build_remove") or event.is_action_pressed(BUILD_REPAIR) or event.is_action_pressed(&"place_stone")


## The cell in front of the rover, or one step in front of the walker when this
## player is on foot (the walker's own cell is refused: someone stands there).
func _build_cell() -> Vector2i:
	if CoopWalkers.on_foot():
		var pose: Variant = CoopWalkers.out.get(GameState.local_player_id, [])
		if pose is Array and (pose as Array).size() >= 4:
			var yaw: float = float((pose as Array)[3])
			var ahead := Vector2(-sin(yaw), -cos(yaw)) * BUILD_AHEAD_M
			return Terrain.cell_at(Vector2((pose as Array)[0], (pose as Array)[2]) + ahead)
	return _rover.dig_cell()


func _build_origin(target: Vector2i, kind: String, rot: int) -> Vector2i:
	var heading := -_rover.global_transform.basis.z
	var forward := Vector2(heading.x, heading.z)
	if CoopWalkers.on_foot():
		var pose: Array = CoopWalkers.out.get(GameState.local_player_id, [])
		if pose.size() >= 4:
			var yaw := float(pose[3])
			forward = Vector2(-sin(yaw), -cos(yaw))
	return Structures.placement_origin(target, kind, rot, forward)


func _lost_carry() -> bool:
	if not _build_carrying:
		return false
	var current: Dictionary = GameState.structures.get(_build_carry, {})
	if current.get("kind", "") != _build_kind:
		return true
	# The host keeps the original record. FarmSync gives guests fresh copies.
	return current != _build_record if FarmCommands.guest else not is_same(current, _build_record)


func _move_arguments(at: Vector2i) -> Array:
	return [Vector3i(_build_carry.x, 0, _build_carry.y), Vector3i(at.x, 0, at.y),
		_build_rot, _build_kind, _build_record.get("day_built", 0)]


func _update_build_preview() -> void:
	if _lost_carry():
		_build_carrying = false
		_build_on = false  # A lost move must never turn into a purchase.
	if _structures_view == null:
		return
	if not _build_on:
		_build_key = ""
		_structures_view.set_ghost(Vector2i.ZERO, "", 0, false, false)
		_hud.set_build("")
		return
	var target := _build_cell()
	var kind: String = _build_kind
	var rot: int = _build_rot
	var at := _build_origin(target, kind, rot)
	var skip := _build_carry if _build_carrying else Structures.NO_ORIGIN
	# An upgrade uses the aimed cell, a new piece uses the facing edge.
	# Recheck both every BUILD_RECHECK_MS as rovers and walkers move.
	var key := "%s|%s|%s|%d|%s|%d" % [target, at, kind, rot, skip, GameState.structures.size()]
	var now := Time.get_ticks_msec()
	if key == _build_key and now - _build_checked_ms < BUILD_RECHECK_MS:
		return
	_build_key = key
	_build_checked_ms = now
	var base := ""
	if not _build_carrying:
		var existing := Structures.find_origin(target, GameState.structures)
		if existing != Structures.NO_ORIGIN and Structures.upgrade_to(GameState.structures[existing].kind) == kind:
			base = GameState.structures[existing].kind
			at = existing
			rot = int(GameState.structures[existing].get("rot", 0))
			skip = existing
	if _build_carrying and FarmCommands.guest and not FarmCommands.is_within_reach(&"move_structure", _move_arguments(at), GameState.local_player_id):
		_build_why = FarmCommands.FAR_REFUSAL
	else:
		_build_why = GameState.preview_structure(Vector3i(at.x, 0, at.y), kind, rot, "", skip)
	var why: String = _build_why
	_structures_view.set_ghost(at, kind, rot, why == "", true)
	_hud.set_build(_build_hud(kind, why, base), why)


func _build_hud(kind: String, why: String, base: String = "") -> String:
	var spec: Dictionary = Structures.spec_of(kind)
	var name: String = str(spec.get("name", kind))
	var cost := Structures.upgrade_cost(base) if base != "" else Structures.cost_of(kind)
	var line: String = "BUILD MODE: %s  ·  %s  ·  Building %s" % [name, Structures.cost_text(cost), SP811.integer(Structures.level_of(kind))]
	if Showpieces.has_kind(kind):
		line = "BUILD MODE: %s, paid for" % name  # [PLACEHOLDER]
	if _build_carrying:
		line = "BUILD MODE: moving %s" % name
	if why != "":
		line += "  ·  " + why
	else:
		var repair: String = _repair_words()
		if repair != "":
			line += "  ·  " + repair
	return line


## The repair row of the actions menu. It has no key of its own: Shift with the take-down key repairs.
const BUILD_REPAIR: StringName = &"build_repair"


## The repair verb with the player's own key, as _build_remove_or_repair reads it: Shift held
## with the take-down key. A pad has no Shift, and with no key set there is none to hold: then
## it names the actions menu's row.
static func _repair_words() -> String:
	if Controls.shown_pad():
		return "To repair: %s, then REPAIR STRUCTURE" % ActionsMenuUI.CHORD_TEXT
	if Controls.key_label(&"build_remove") == "":
		return "To repair: %s, then REPAIR STRUCTURE" % Controls.prompt(&"open_actions")
	return "Shift+%s repairs" % Controls.prompt(&"build_remove")


func _handle_build(event: InputEvent) -> void:
	var toggle := event.is_action_pressed(&"build_mode")
	if not (toggle and _build_on) and _rover.away_text() != "" and not CoopWalkers.on_foot():
		_say_if_away()
		return
	if toggle:
		_build_on = not _build_on
		_build_carrying = false
		_update_build_preview()
		return
	if event.is_action_pressed(&"build_next"):
		# What Kestrel sold and stands nowhere comes after what can be built.
		var order: Array[String] = Structures.kinds() + Showpieces.in_the_shed(GameState.showpieces, GameState.structures)
		_build_kind = order[(order.find(_build_kind) + 1) % order.size()]
		_build_rot = 0
		_build_carrying = false
		_update_build_preview()
		return
	if event.is_action_pressed(&"build_rotate"):
		_build_rot = 1 - _build_rot
		_update_build_preview()
		return
	if event.is_action_pressed(&"build_remove") or event.is_action_pressed(BUILD_REPAIR):
		_build_remove_or_repair(event)
		return
	if event.is_action_pressed(&"place_stone"):
		_build_place()


func _build_stopped() -> bool:
	return CoopWalkers.on_foot() or _rover.is_stopped()


func _build_remove_or_repair(event: InputEvent) -> void:
	if not _build_stopped():
		_hud.push_log("BUILD: stop the rover first.")
		return
	var at: Vector2i = _build_cell()
	var key := event as InputEventKey
	var repair: bool = event.is_action_pressed(BUILD_REPAIR) or (key != null and key.shift_pressed)
	var problem: String
	if repair:
		problem = await FarmCommands.request(&"repair_structure", [Vector3i(at.x, 0, at.y)])
	else:
		var origin := Structures.find_origin(at, GameState.structures)
		if origin == Structures.NO_ORIGIN:
			problem = "Nothing is built here."
		else:
			problem = await FarmCommands.request(&"remove_structure", [Vector3i(at.x, 0, at.y),
				Vector3i(origin.x, 0, origin.y), GameState.structures[origin].kind])
	if not is_inside_tree():
		return
	if problem != "":
		_hud.push_log("BUILD REFUSED: %s" % problem)
	else:
		_hud.push_log("BUILD: repaired." if repair else "BUILD: taken down.")
	_build_carrying = false
	_update_build_preview()


func _carried_build_kind() -> String:
	return str(GameState.structures.get(_build_carry, {}).get("kind", _build_kind))


func _build_label() -> String:
	if not _build_on:
		return ""
	var kind: String = _build_kind
	var verb: String = "BUILD"
	if _build_carrying:
		kind = _carried_build_kind()
		verb = "PLACE"
	else:
		var existing: Vector2i = Structures.find_origin(_build_cell(), GameState.structures)
		if existing != Structures.NO_ORIGIN:
			var here: String = GameState.structures[existing].kind
			if Structures.upgrade_to(here) == kind:
				verb = "UPGRADE TO"
			else:
				verb = "MOVE"
				kind = here
	return "%s %s" % [verb, str(Structures.spec_of(kind).get("name", kind)).to_upper()]


func _build_place() -> void:
	if _lost_carry():
		_update_build_preview()
		return
	if not _build_stopped():
		_hud.push_log("BUILD: stop the rover first.")
		return
	var at: Vector2i = _build_cell()
	if _build_carrying:
		at = _build_origin(at, _build_kind, _build_rot)
		var moved: String = await FarmCommands.request(&"move_structure", _move_arguments(at))
		if not is_inside_tree():
			return
		if moved != "":
			_hud.push_log("BUILD REFUSED: %s" % moved)
		else:
			_build_carrying = false
			_hud.push_log("BUILD: moved.")
		_update_build_preview()
		return
	var existing: Vector2i = Structures.find_origin(at, GameState.structures)
	if existing != Structures.NO_ORIGIN:
		var rec: Dictionary = GameState.structures[existing]
		var target: String = Structures.upgrade_to(str(rec.get("kind", "")))
		if target != "" and target == _build_kind:
			var upgraded: String = await FarmCommands.request(&"upgrade_structure", [Vector3i(at.x, 0, at.y)])
			if not is_inside_tree():
				return
			_hud.push_log("BUILD: upgraded." if upgraded == "" else "BUILD REFUSED: %s" % upgraded)
			_build_key = ""  # An upgrade keeps the same structure count.
			_update_build_preview()
			return
		_build_carrying = true
		_build_carry = existing
		_build_record = rec
		_build_kind = str(rec.get("kind", _build_kind))
		_build_rot = int(rec.get("rot", 0))
		_hud.push_log("BUILD: carry it, then place it.")
		_update_build_preview()
		return
	at = _build_origin(at, _build_kind, _build_rot)
	var problem: String = await FarmCommands.request(&"place_structure", [Vector3i(at.x, 0, at.y), _build_kind, _build_rot])
	if not is_inside_tree():
		return
	if problem != "":
		_hud.push_log("BUILD REFUSED: %s" % problem)
	elif Showpieces.has_kind(_build_kind):
		_hud.push_log("BUILD: %s is up. Press it." % Showpieces.title(_build_kind))  # [PLACEHOLDER]
		_build_on = false  # there is only one of it
		_build_kind = Structures.kinds()[0]
	else:
		_hud.push_log("BUILD: placed a %s." % Structures.spec_of(_build_kind).get("name", _build_kind))
	_update_build_preview()


## The Long List's PUT IT UP: build mode with that showpiece in hand.
func _put_up_showpiece(id: String) -> void:
	if _rover.away_text() != "" and not CoopWalkers.on_foot():
		_say_if_away()
		return
	_build_on = true
	_build_carrying = false
	_build_kind = id
	_build_rot = 0
	_hud.push_log("BUILD: %s. %s puts it up, %s turns it." % [Showpieces.title(id), Controls.prompt(&"place_stone"), Controls.prompt(&"build_rotate")])  # [PLACEHOLDER]
	_update_build_preview()


## The farm sign says what this PC's shelf calls the farm. The host paints it, and friends are sent it.
func _paint_farm_sign() -> void:
	if GameState.showpieces.has(Showpieces.SIGN) and _farm_has_a_name():
		GameState.paint_farm_sign(_farm_name())


## The plates on what the farm gave the station carry the same name, sign or no sign.
func _name_station_gifts() -> void:
	if not GameState.station_gifts.is_empty() and _farm_has_a_name():
		GameState.name_station_gifts(_farm_name())


## Whether this PC keeps the farm on its shelf: a guest's doesn't.
func _farm_has_a_name() -> bool:
	return not FarmCommands.guest and SaveGame.open_path != "" and not SaveGame.playtest()


func _farm_name() -> String:
	return str(SaveGame.shelf.known(SaveGame.shelf.id_of(SaveGame.open_path))["name"])


## B: builds the chosen piece on the cell in front of the stopped rover, or takes
## up the piece there.
func _place_stone() -> void:
	if _rover.away_text() != "":
		_say_if_away()
		return
	if not _rover.is_stopped():
		_hud.push_log("STONE: stop the rover first.")
		return
	var at: Vector2i = _rover.dig_cell()
	var taking: bool = GameState.stone_pieces.has(at)
	var kind: int = GameState.stone_pieces.get(at, _stone_kind)
	var problem: String = await FarmCommands.request(&"place_stone", [Vector3i(at.x, 0, at.y), StonePieces.TAKE_UP if taking else _stone_kind])
	if not is_inside_tree():
		return
	if problem != "":
		_hud.push_log("STONE REFUSED: %s" % problem)
	elif taking:
		_hud.push_log("TOOK UP A %s: +%d stone%s" % [StonePieces.kind_name(kind).to_upper(), StonePieces.cost(kind),
				"" if FarmCommands.guest else ", %d left" % GameState.stone])
	else:
		_hud.push_log("BUILT A %s: %d stone spent%s" % [StonePieces.kind_name(kind).to_upper(), StonePieces.cost(kind),
				"" if FarmCommands.guest else ", %d left" % GameState.stone])


## V: a survey from the standing rover reads a bearing to the nearest ore pocket.
func _survey() -> void:
	if _rover.away_text() != "":
		_say_if_away()
		return
	if ClaimCase.survey_kind(GameState.claim_state, Vector2(_rover.global_position.x, _rover.global_position.z)) != "":
		_claim_survey()  # slice 381: at the mark, or in Roz's field while the lines are wanted
		return
	if not _rover.is_stopped():
		_hud.push_log("ORE SURVEY: stop the rover first.")
		return
	var record: Dictionary = await FarmCommands.request(&"survey_ore")
	if record.is_empty() or not is_inside_tree():
		return
	if not record.get("no_answer", false):
		_survey_line.forget()
	if record.get("refused", false):
		_hud.push_log("ORE SURVEY REFUSED: %s" % str(record["reason"]))
	elif not record["found"]:
		_hud.push_log("ORE SURVEY: no ore pocket within %s m" % SP811.number(OrePocket.RANGE_M, 0), true)
	else:
		_survey_line.show_bearing(Vector2(record["from"][0], record["from"][1]), record["bearing"])
		_hud.push_log("ORE SURVEY: %s° clockwise from north, up-right (±%s° if steering is in MPE)" % [
			SP811.number(record["bearing"], 1), SP811.number(record["mpe"], 1)])


func _block_instrument() -> String:
	var at := Vector2(_rover.global_position.x, _rover.global_position.z)
	return DISH_ID if at.distance_to(Terrain.RELAY) <= DISH_REACH_M else GameState.STEERING_ID


func _sync_tools() -> void:
	_toolbar.sync(not CoopWalkers.away_from_own_rover() and not GameState.rover_is_away(_rover.rover_id))
	# The tools are made anew when a farm loads.
	if not _toolbar.tools.seat_refused.is_connected(_say_now_and_then):
		_toolbar.tools.seat_refused.connect(_say_now_and_then)


## The tool the next E press uses, shared by the bar and the press itself. Where the old
## interact code still has something to do or say (rejoining the rover, a pad's answer or
## refusal, the tubes), Hands keeps the press: a tool never swallows it.
func _tool_for(target: Dictionary) -> FarmTools.Tool:
	var tool: FarmTools.Tool = _toolbar.tools.for_press(target)
	if tool != FarmTools.Tool.HANDS and _legacy_press_owns_e():
		return FarmTools.Tool.HANDS
	return tool


func _legacy_press_owns_e() -> bool:
	if _by_tubes():
		return true
	return not CoopWalkers.away_from_own_rover() and (_rover.away_text() != "" or _rover_on_a_pad())


func _show_tools(target: Dictionary) -> void:
	_sync_tools()
	var tools: FarmTools = _toolbar.tools
	var off: Dictionary[FarmTools.Tool, String] = {}
	var cell: Vector3i = _rover.cell_under()
	var instrument: String = _block_instrument()
	for tool: FarmTools.Tool in tools.slots:
		var why: String = FarmTools.problem(tool, cell, _rover.is_stopped(), instrument)
		if why != "":
			off[tool] = why
	var picked: FarmTools.Tool = _tool_for(target)
	var line: String = ""
	if picked in FarmTools.RIDES:
		var ride_label: String = FarmTools.NAMES[picked]
		if ride_label != ride_label.to_upper():
			ride_label = ride_label.to_lower()
		line = "Step off" if CoopWalkers.rolling.has(GameState.local_player_id) else "Ride " + ride_label
		if FirstWheels.powered(FarmTools.RIDES[picked]):
			var percent: int = GameState.ride_percent(GameState.local_player_id, FarmTools.RIDES[picked])
			line += ", %d %%" % percent + (" low" if percent <= 20 else "")
	else:
		match picked:
			FarmTools.Tool.HANDS:
				if not target.is_empty():
					pass
				elif _by_tubes() or (_rover.away_text() != "" and not CoopWalkers.away_from_own_rover()):
					line = "Go to the rover"
				elif not _rover_on_a_pad() or CoopWalkers.away_from_own_rover():
					line = "Nothing in reach"
			FarmTools.Tool.PROBE:
				line = "Read soil probe"
			FarmTools.Tool.SEEDS:
				var seed: String = tools.crop
				line = "Plant %s (%s CR)" % [GameState.crop_name(seed), SP811.integer(GameState.seed_cost(seed))] + _seed_key()
			FarmTools.Tool.CHECK:
				line = "Check dish" if instrument == DISH_ID else "Check steering"
			FarmTools.Tool.STACK:
				line = "Wring blocks"
			FarmTools.Tool.SURVEY:
				var at := Vector2(_rover.global_position.x, _rover.global_position.z)
				line = "Survey ore" if ClaimCase.survey_kind(GameState.claim_state, at) == "" else "Survey claim"
	if tools.picked() == FarmTools.Tool.SHOVEL:
		var blocked: bool = not _shovel.pose.is_empty() and GameState.dig_problem(_shovel.pose.cell, true) != ""
		line = off.get(FarmTools.Tool.SHOVEL, "%s %s   %s Fill" % [Controls.prompt(&"rover_dig"), "Dig blocked" if blocked else "Dig", Controls.prompt(&"rover_fill")])
	elif picked == FarmTools.Tool.HANDS and line == "Nothing in reach" and not CoopWalkers.away_from_own_rover():
		line = _seat_line(cell)
	elif line != "":
		line = VerbPrompt.text_for(off.get(picked, line))
	var who := GameState.local_player_id
	if CoopWalkers.driving.has(who) and GameState.carts.has(who):
		var charge := ceili(100.0 * (1.0 - GameState.carts[who].used / GolfCart.RANGE_M))
		line = "Cart %d %%" % charge if charge else "Cart 0 %. Slow until tomorrow."
	_toolbar.present(_world_view.clear_rect(), line, off)


## The key for another crop, after the crop it would plant: a quest can ask for one that isn't up.
static func _seed_key() -> String:
	return "   " + VerbPrompt.text_for("Change seed", &"cycle_seed")


## What the till key does to the cell under the rover, or the digger's keys away from the field.
## "" when neither has a job here, and while the bottom line teaches the first tilling and planting.
func _seat_line(cell: Vector3i) -> String:
	if _flat_text() != "" or _first_plant_hint() != "":
		return ""
	var verb: String = ""
	if GameState.plantings.has(cell):
		verb = ("Harvest %s" if GameState.is_crop_ready(cell) else "Check on %s") % GameState.crop_name(GameState.plantings[cell].crop_id)
	elif GameState.field_problem(cell) == "":
		var seed: String = GameState.current_seed()
		verb = "Plant %s (%s CR)" % [GameState.crop_name(seed), SP811.integer(GameState.seed_cost(seed))] if GameState.tilled_cells.has(cell) else "Till the soil"
	if verb != "":
		return VerbPrompt.text_for(verb, &"rover_till") + (_seed_key() if verb.begins_with("Plant ") else "")
	return "%s Dig   %s Fill" % [Controls.prompt(&"rover_dig"), Controls.prompt(&"rover_fill")] if _rover.has_digger() else ""


## Q: puts the dish (at the relay) or the rover's steering encoder against a block.
func _check_with_block() -> void:
	if _rover.away_text() != "":
		_say_if_away()
		return
	if not _rover.is_stopped():
		_hud.push_log("BLOCK CHECK: stop the rover first.")
		return
	var id: String = _block_instrument()
	var record: Dictionary = await FarmCommands.request(&"check_with_block", [id])
	if record.is_empty() or not is_inside_tree():
		return
	if record.get("refused", false):
		_hud.push_log("BLOCK CHECK REFUSED: %s" % str(record["reason"]))
		return
	var sensor: DriftingSensor = GameState.get_sensor(id)
	var places: int = roundi(-log(maxf(sensor.resolution, 0.01)) / log(10.0))
	var verdict: String = {
		ReferenceBlock.VERDICT_WITHIN: "WITHIN MPE",
		ReferenceBlock.VERDICT_OUTSIDE: "OUTSIDE MPE",
	}.get(record["verdict"], "CAN'T TELL IF WITHIN MPE")
	_hud.push_log("BLOCK CHECK %s  Block %s°  Reads %s°  Error (%s ± %s)°  %s (MPE ±%s°)" % [
		GameState.instrument_name(id).to_upper(), SP811.number(record["certified"], 0),
		SP811.number(record["reading"], places), SP811.signed(record["error"], 2),
		SP811.number(record["error_u"], 2), verdict, SP811.number(record["mpe"], 2)])


## True when Wring the Blocks has an open quest step that can accept the score;
## otherwise the round is practice only and never gets a co-op helper.
static func wring_counts_for_helper(farm: Node, player_id: String) -> bool:
	return QuestEngine.has_minigame_step(farm, MinigameScore.WRING_THE_BLOCKS, "", player_id)


## J: wrings a stack of gauge blocks to a length (Wring the Blocks, quests
## design section 7.1). The host builds it whatever the score: a skip, the
## game switched off and a poor try all send the same build.
func _build_block_stack() -> void:
	if _wring_game != null and _wring_game.is_playing():
		return
	if _rover.away_text() != "":
		_say_if_away()
		return
	if not _rover.is_stopped():
		_hud.push_log("BLOCK STACK: stop the rover first.")
		return
	var stack: Dictionary = GameState.block_stack_target(GameState.local_player_id)
	if stack.is_empty():
		_hud.push_log("BLOCK STACK: you need at least two gauge blocks. Dig for more.")
		return
	var score: int = MinigameScore.SKIPPED
	var helper_id: String = ""
	var due: bool = wring_counts_for_helper(GameState, GameState.local_player_id)
	if MinigameSettings.mode() != MinigameSettings.Mode.OFF:
		if _wring_game == null:
			_wring_game = WRING_SCENE.instantiate()
			_hud.get_parent().add_child(_wring_game)
		# The clock is in the seed: the same length again is not the same slide.
		var motion_seed: int = hash([int(stack["target"]), Time.get_ticks_usec()])
		var share: float = MinigameScore.sweet_share(GameState, GameState.local_player_id, MinigameScore.WRING_SKILL)
		var subject: String = "Orin's length: %s" % GaugeStack.length_text(int(stack["target"]))
		score = await _play_farm_minigame(
			_wring_game, MinigameScore.WRING_THE_BLOCKS, motion_seed,
			func(seed_value: int) -> void: _wring_game.play(share, MinigameSettings.mode(), seed_value, stack, subject),
			Callable(), due)
		if not is_inside_tree():
			return
		if due and score >= 0:
			helper_id = _round_helper
	# The length played goes with the score: the host builds today's, and counts
	# no score earned on another (the day can turn at 06:00 mid-game).
	var record: Dictionary = await FarmCommands.request(&"build_block_stack", [int(stack["target"]), score, helper_id])
	if record.is_empty() or not is_inside_tree():
		return
	if record.get("refused", false):
		_hud.push_log("BLOCK STACK REFUSED: %s" % str(record["reason"]))
		return
	if record.get("changed", false):
		_hud.push_log("BLOCK STACK: Orin's length changed while you were working. You built %s from %s blocks, so this try isn't graded." % [
			GaugeStack.length_text(int(record["target"])), SP811.integer((record["sizes"] as Array).size())])
		return
	var graded: String = MinigameScore.grade_text(WringTheBlocks.GAME_NAME, int(record["score"]))
	if graded == "" and score >= 0:
		# No open ask of Orin's carries the game: the host kept no score.
		graded = MinigameScore.grade_text(WringTheBlocks.GAME_NAME, score) + " Practice: nothing is kept."
	_hud.push_log("BLOCK STACK: %s from %s blocks.%s" % [
		GaugeStack.length_text(int(record["target"])), SP811.integer((record["sizes"] as Array).size()),
		"" if graded == "" else " " + graded])


## Digging that finds nothing used to be silent. Blocks and ore pockets are
## announced by their own lines, which follow this one.
func _say_dug() -> void:
	var total: int = _total_dug()
	var own: bool = Time.get_ticks_msec() - _dig_pressed_msec < OWN_DIG_MS
	if total > _dug_depth and own:
		_dig_pressed_msec = -OWN_DIG_MS
		_hud.push_log("Dug one step. Press %s to fill it." % Controls.prompt(&"rover_fill"))
	_dug_depth = total


func _total_dug() -> int:
	var total: int = 0
	for depth: int in GameState.dug.values():
		total += depth
	return total


func _show_dug() -> void:
	_rover.ground.show_dug(GameState.dug)
	_rover.keep_above_ground()
	for peer: RoverController in _other_rovers.values():
		if is_instance_valid(peer):
			peer.keep_above_ground()
	if _walkers != null:
		_walkers.keep_above_ground()
	if _animals != null:
		_animals.keep_above_ground()


func _on_farm_loaded_rovers() -> void:
	_dig_pressed_msec = -OWN_DIG_MS
	_rack_visit += 1
	_pickup_target = {}
	_chosen_pickups = []
	_bind_driven_rover()


func _bind_driven_rover() -> void:
	_rover.set_rover_id(CoopWalkers.driven_rover(GameState.local_player_id))
	_sync_other_rovers()


## Spawns or removes peer RoverController nodes so the farm scene shows every
## known player's rover alongside the local player's %Rover.
func _sync_other_rovers() -> void:
	if _rover == null or _rover.get_parent() == null:
		return
	var ids: Array[String] = GameState.farm_rover_ids()
	var own_id: String = _rover.rover_id
	for rid: String in _other_rovers.keys():
		if rid == own_id or not rid in ids:
			var old_peer: RoverController = _other_rovers[rid] as RoverController
			_other_rovers.erase(rid)
			if is_instance_valid(old_peer):
				old_peer.queue_free()
	var parent: Node = _rover.get_parent()
	for rid: String in ids:
		if rid == own_id or _other_rovers.has(rid):
			continue
		var peer: RoverController = RoverController.spawn_peer_from(_rover, rid)
		parent.add_child(peer)
		_other_rovers[rid] = peer


## The RoverController node for `player_id` on this farm, or null.
func rover_node_for(player_id: String) -> RoverController:
	return rover_node_for_id(GameState.rover_for(player_id))


## The RoverController node for `rover_id` on this farm, or null.
func rover_node_for_id(rover_id: String) -> RoverController:
	if _rover != null and _rover.rover_id == rover_id:
		return _rover
	var peer: Variant = _other_rovers.get(rover_id)
	return peer as RoverController if peer is RoverController and is_instance_valid(peer) else null


## All other players' RoverController nodes currently shown on this farm.
func other_rover_nodes() -> Array[RoverController]:
	var found: Array[RoverController] = []
	for peer: Variant in _other_rovers.values():
		if peer is RoverController and is_instance_valid(peer):
			found.append(peer as RoverController)
	return found


## How far up the hint line reaches, with the toolbar it stands on.
func _hint_clear() -> float:
	return HINT_CLEAR_PX + FarmToolbar.height()


func _fit_hint() -> void:
	var high: float = _hover_hint.offset_bottom - _hover_hint.offset_top
	_hover_hint.offset_bottom = _hint_foot - FarmToolbar.height()
	_hover_hint.offset_top = _hover_hint.offset_bottom - high
	_hover_hint.anchor_right = 1.0 if _hud.put_away else _hud.anchor_left
	_hover_hint.offset_right = _hint_right
	if PhoneZoom.is_small() and _north != null:
		# The phone and the N beside it are drawn larger here, so the line ends where the N is drawn.
		_hover_hint.anchor_right = 1.0
		_hover_hint.offset_right = _north.global_position.x - NorthMark.GAP_PX - get_viewport().get_visible_rect().size.x


func _use_tool(target: Dictionary) -> bool:
	if CoopWalkers.driving.has(GameState.local_player_id):
		if target.has("npc") or target.has("prop") or target.has("sheet") or _terminal_in_reach():
			return false
		_say_now_and_then(GolfCart.OUT)
		return true
	if target.get("action") == &"interact":
		CoopWalkers.step_off(GameState.local_player_id)
	if _toolbar == null or not _toolbar.free_to_use():
		return false
	_sync_tools()
	var tool: FarmTools.Tool = _tool_for(target)
	if tool in [FarmTools.Tool.HANDS, FarmTools.Tool.SHOVEL]:
		CoopWalkers.step_off(GameState.local_player_id)
		return false
	var why: String = FarmTools.problem(tool, _rover.cell_under(), _rover.is_stopped(), _block_instrument())
	if why != "":
		_say_now_and_then(why)
		return true
	if tool in FarmTools.RIDES:
		CoopWalkers.toggle_ride(GameState.local_player_id, FarmTools.RIDES[tool])
		return true
	match tool:
		FarmTools.Tool.PROBE:
			_read_probe()
		FarmTools.Tool.SEEDS:
			_rover.queue_command(RoverController.Command.PLANT, GameState.current_seed(), GameState.planting_offset_steps)
		FarmTools.Tool.CHECK:
			_check_with_block()
		FarmTools.Tool.STACK:
			_build_block_stack()
		FarmTools.Tool.SURVEY:
			_survey()
	return true


func _gather_target(use: Dictionary) -> bool:
	return use.has("forage") or use.has("shape") or use.has("knock") or use.has("mug") or use.has("wash") or use.has("egg") or use.has("core") or use.has("frost") or use.has("asterisk") or use.has("display") or use.has("grit") or use.has("radio") or use.has("rabbit") or use.has("tortoise") or use.has("dew") or use.has("pollen") or use.has("puff") or use.has("snow")


func _pick_forage() -> void:
	var use := verb_target()
	if use.has("snow"):
		_snow.use(use)
		return
	if use.has("shape") or use.has("knock") or use.has("mug") or use.has("wash") or use.has("egg") or use.has("core") or use.has("frost") or use.has("asterisk") or use.has("display") or use.has("grit") or use.has("radio") or use.has("rabbit") or use.has("tortoise") or use.has("dew") or use.has("pollen") or use.has("puff"):
		var page: GatherPanel = (CoreHalvesUI.new() if use.has("core") else FrostZippersUI.new() if use.has("frost") else AsteriskSaysUI.new() if use.has("asterisk") else LinsDisplayUI.new() if use.has("display") else GritSieveUI.new() if use.has("grit") else SayAgainChetUI.new() if use.has("radio") else RabbitCrossingUI.new() if use.has("rabbit") else TortoiseSunUI.new() if use.has("tortoise") else DewTraysUI.new() if use.has("dew") else PollenPuffsUI.new() if use.has("pollen") else WashLineUI.new() if use.has("wash") else PuffBoatUI.new() if use.has("puff") else EggUI.new() if use.has("egg") else MugUI.new() if use.has("mug") else KnockUI.new() if use.has("knock") else ShapeUI.new())
		_hover_hint.get_parent().add_child(page)
		if _hover_hint.visible:
			_hover_hint.hide()
			page.done.connect(_hover_hint.show.unbind(1))
		if page is CoreHalvesUI:
			page.start(use.core, _cores.day)
		elif page is FrostZippersUI:
			page.start(use.frost, _frost.day)
		elif page is AsteriskSaysUI:
			page.start(use.asterisk, _asterisk.day)
		elif page is LinsDisplayUI:
			page.start(use.display, _display.day)
		elif page is GritSieveUI:
			page.start(use.grit, _grit.day)
		elif page is SayAgainChetUI:
			page.start(use.radio, _radios.day)
		elif page is RabbitCrossingUI:
			page.start(use.rabbit, _rabbits.day)
		elif page is TortoiseSunUI:
			page.start(use.tortoise, _tortoises.day)
		elif page is DewTraysUI:
			page.start(use.dew, _dew.day)
		elif page is PollenPuffsUI:
			page.start(_pollen, use.pollen, _own_walker() as Walker)
		elif page is WashLineUI:
			page.start(use.wash, _wash.day)
		elif page is PuffBoatUI:
			page.start(use.puff, _boats.day)
		elif page is EggUI:
			page.start(use.egg, _eggs.day)
		elif page is MugUI:
			page.start(use.mug, _mugs.day)
		elif page is KnockUI:
			page.start(use.knock, _knocks.day)
		else:
			(page as ShapeUI).start(use.shape, _sand.day, use.mastered)
		var words: String = await page.done
		if words != "" and is_inside_tree():
			_hud.push_log(words)
		return
	var message: String = await _forage.pick_up(verb_target())
	if is_inside_tree() and message != "":
		_hud.push_log(message)


func _input(event: InputEvent) -> void:
	# Take a slot click before the scenery behind it can hear it.
	if _toolbar != null and (event is InputEventMouseButton or event is InputEventJoypadMotion):
		_sync_tools()
		if _toolbar.switch(event, _world_view.clear_rect(), _bram_bay.rover_inside):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _verb_prompt != null and _verb_prompt.visible and _verb_prompt.get_global_rect().has_point(event.position) and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree()) and (verb_target().has("castle") or verb_target().has("nails") or _gather_target(verb_target())):
		get_viewport().set_input_as_handled()
		CoopWalkers.step_off(GameState.local_player_id)
		if verb_target().has("castle"):
			_bucket.open()
			return
		if _gather_target(verb_target()):
			_pick_forage()
		else:
			_nails.use()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and _verb_prompt != null and _verb_prompt.visible and _verb_prompt.get_global_rect().has_point(event.position) \
			and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree()):
		if _open_lake_camp_job(verb_target().get("umbra")):
			get_viewport().set_input_as_handled()
			return
	if PlaytestNotes.is_typing():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _gnats != null and not QuestsUI.other_panel_open(get_tree()):
		var aimed: Dictionary = verb_target()
		if aimed.has("gnat") and _gnats.clicked(_world_camera, event.position - _world_view.position, aimed.gnat):
			if aimed.gnat == _gnats.NO_JAR:
				# Never taken from a button or a thing under the pointer.
				var over: Control = get_viewport().gui_get_hovered_control()
				if Clickable.hovered == null and (over == null or over == _world_view):
					_gnats.use(aimed.gnat)
				return
			get_viewport().set_input_as_handled()
			CoopWalkers.step_off(GameState.local_player_id)
			_gnats.use(aimed.gnat)
			return
	if event.is_action_pressed(&"rover_dig") and not CoopWalkers.away_from_own_rover() and not RoverController.input_blocked and not (is_inside_tree() and get_tree().paused):
		_dig_pressed_msec = Time.get_ticks_msec()


## A line for someone within reach of the shuttle terminal who is not pointing at it
## (a controller has no pointer): the key that opens it.
func _terminal_prompt() -> String:
	if _larder_crate_in_reach():
		return "Larder harvest crate: press %s." % Controls.prompt(&"interact")
	if not _terminal_in_reach():
		return ""
	return "Shuttle terminal: press %s." % Controls.prompt(&"interact")


## True when the terminal stands clear (not under stone) and the local player is within reach of it.
func _terminal_in_reach() -> bool:
	return (_shuttle_ui != null and _landing != null and _landing.terminal_click != null and _landing.terminal_click.enabled
			and Shuttle.terminal_near(GameState.standing_at(GameState.local_player_id)))


## Opens the shuttle terminal's panel, or says to walk up to it.
func _open_shuttle_terminal() -> void:
	if _terminal_in_reach():
		_shuttle_ui.open()
	else:
		_hud.push_log("SHUTTLE TERMINAL: " + Shuttle.text("far_text"))


## True while the harvest crate waits and the local player is within reach of the crate itself,
## whether or not the terminal is also in reach. Same pose source as _terminal_in_reach.
## Nobody carries a crate from the seat of a cart.
func _larder_crate_in_reach() -> bool:
	return not CoopWalkers.driving.has(GameState.local_player_id) and GameState.larder_harvest_waiting() and LarderWing.crate_near(GameState.standing_at(GameState.local_player_id))


## Asks the host to hand over the crate. A refusal shows its own line and stops there: it does not
## fall through to the terminal's "too far" text.
func _collect_larder_harvest() -> void:
	var problem: String = str(await FarmCommands.request(&"larder_harvest"))
	if not is_inside_tree() or problem == "":
		return
	_hud.push_log("LARDER: " + problem, true)


func _nearby_tame_species() -> String:
	var at: Variant = GameState.standing_at(GameState.local_player_id)
	for group: String in GameState.animal_group_ids():
		if Pets.near_wild_group(group, at, GameState):
			return Pets.for_animal(group)
	return ""


func _animal_in_reach() -> Dictionary:
	if _animals == null or CoopWalkers.driving.has(GameState.local_player_id):
		return {}
	var at: Variant = GameState.standing_at(GameState.local_player_id)
	if not at is Vector3:
		return {}
	return _animals.interact_target(at)


## The surface water the local player stands beside, as a verb target with its fishing spot.
func _frost_pool_in_reach() -> Dictionary:
	var at: Variant = GameState.standing_at(GameState.local_player_id)
	if not at is Vector3:
		return {}
	var me := Vector2((at as Vector3).x, (at as Vector3).z)
	var pool: Dictionary = FrostDressing.pool_near(me, FROST_FISH_REACH_M)
	if pool.is_empty():
		if Fishing.by_river(me):
			return {"at": at, "verb": "Fish", "spot": Fishing.WEST_RIVER, "away_m": maxf(0.0, WestRiver.shore_m(me))}
		# Leave the interact key to Odile at the chair.
		if Fishing.by_pucker(me) and me.distance_to(PuckerCase.ODILE_AT) > PuckerCase.TALK_M:
			return {"at": at, "verb": "Fish", "spot": Fishing.PUCKER_LAKE, "away_m": maxf(0.0, PuckerLake.shore_m(me))}
		if Fishing.by_ford(me) and CoopWalkers.is_out_on_farm(GameState.local_player_id):
			return {"at": at, "verb": "Fish", "spot": Fishing.FORD_POOL, "away_m": Ford.gap_m(me)}
		return {}
	var shape: Vector4 = pool["shape"]
	return {"at": Vector3(shape.x, (at as Vector3).y, shape.y), "verb": "Fish", "spot": "frost_hole",
		"away_m": maxf(0.0, me.distance_to(Vector2(shape.x, shape.y)) - shape.z)}


const RodBench := preload("res://scripts/ui/rod_bench_ui.gd")
var _rod_bench: RodBench
var _rack_visit: int = 0


func _take_pole() -> void:
	var visit: int = _rack_visit
	var answer: Variant = await FarmCommands.request(&"take_spare_pole")
	if visit != _rack_visit or not is_inside_tree():
		return
	if FarmCommands.guest and FarmCommands._no_answer.get(&"take_spare_pole", false):
		_hud.push_log("No answer from the host. Check your Tool Roll for the pole.")
	elif answer != "":
		_hud.push_log(str(answer))
	else:
		_hud.push_log("It's a loaner. You can build your own at the bench.")


func _fish_frost_pool() -> void:
	var spot_id: String = str(_frost_pool_in_reach().get("spot", "frost_hole"))
	if not Fishing.at_spot(GameState, GameState.local_player_id, spot_id):
		return
	var why: String = Fishing.cast_reason(spot_id)
	if why != "":
		_hud.push_log(why)
		return
	FishingUI.open_fishing(_hud.get_parent(), spot_id)


func _weigh_animal_in_reach() -> Dictionary:
	if _animals == null:
		return {}
	var at: Variant = GameState.standing_at(GameState.local_player_id)
	if not at is Vector3:
		return {}
	return _animals.weigh_target(at)


func _weigh_prompt() -> String:
	var weigh: Dictionary = _weigh_animal_in_reach()
	if weigh.is_empty() or _animal_in_reach().is_empty() or not GameState.wildlife_survey_active():
		return ""
	return "%s: press %s." % [String(weigh["verb"]), Controls.prompt(&"survey")]


func _weigh_animal(target: Dictionary) -> void:
	var group_id: String = str(target.get("group_id", ""))
	if group_id == "":
		return
	var spec: Dictionary = GameState.animal_group(group_id)
	var singular: String = str(spec.get("singular", spec.get("name", group_id)))
	var res: Variant = await FarmCommands.request(&"weigh_animal", [group_id])
	if not res is Dictionary:
		return
	var d: Dictionary = res as Dictionary
	if d.get("accepted", false):
		_hud.push_log("SURVEY: %s weighed %s kg — accepted." % [
			singular.capitalize(), SP811.number(float(d.get("reading_kg", 0.0)), 2)])
	elif d.has("reading_kg"):
		_hud.push_log("SURVEY: %s read %s kg — rejected. %s" % [
			singular.capitalize(), SP811.number(float(d.get("reading_kg", 0.0)), 2), str(d.get("reason", ""))])
	else:
		_hud.push_log("SURVEY: " + str(d.get("reason", "Could not weigh.")), true)


func _interact_animal(target: Dictionary) -> void:
	var group_id: String = str(target.get("group_id", ""))
	if group_id == "":
		return
	var spec: Dictionary = GameState.animal_group(group_id)
	var group_name: String = str(spec.get("name", group_id)).to_lower()
	match str(target.get("kind", "")):
		"find":
			var res: Variant = await FarmCommands.request(&"collect_animal_find", [group_id])
			if res is Dictionary and res.get("ok", false):
				var amount: int = int(res.get("amount", 1))
				var what: String = ""
				match str(res.get("kind", "")):
					"crystal_ore":
						what = "crystal ore"
					"credits":
						what = "CR"
				if what != "":
					_hud.push_log("ANIMALS: Found %s %s." % [SP811.integer(amount), what])
		"collect":
			var count: int = int(await FarmCommands.request(&"collect_animal_gifts", [group_id]))
			if count > 0:
				var gift_key: String = "gift_name" if count == 1 else "gift_plural"
				var gift_name: String = str(spec.get(gift_key, spec.get("gift_name", "gift"))).to_lower()
				_hud.push_log("ANIMALS: Collected %s %s." % [SP811.integer(count), gift_name])
		"tame":
			TamingUI.open(_hud.get_parent(), target.species, "tame")
		"feed":
			var problem: String = str(await FarmCommands.request(&"feed_animals", [group_id]))
			if problem == "":
				_hud.push_log("ANIMALS: Left feed for the %s." % group_name)
			else:
				_hud.push_log("ANIMALS: " + problem, true)


func _rack_click(camera: Camera3D, event: InputEvent, at: Vector3, _normal: Vector3, _shape: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var ray := PhysicsRayQueryParameters3D.create(at + camera.global_basis.z * 40, at - camera.global_basis.z)
		if camera.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == _kites.rack and verb_target().has("kite"):
			_fly_kite()

func _fly_kite() -> void:
	if QuestsUI.other_panel_open(get_tree()):
		return
	if Kites.storm(GameState):
		_hud.push_log(Kites.DUST)
		return
	var page: KiteUI = KiteUI.new()
	page.name = "KitePicker"
	page.view = _kites
	add_child(page)

func _unhandled_input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing() or (_stall != null and _stall.visible) or (_job_board != null and _job_board.visible) or (_basket != null and _basket.visible):
		return
	# Debug builds only: F8 paints the ground by biome (biomes.md section 6, step 4).
	# Caught here, outside the world viewport, and handed to the ground.
	var key := event as InputEventKey
	if OS.is_debug_build() and key and key.pressed and not key.echo and key.physical_keycode == KEY_F8:
		get_viewport().set_input_as_handled()
		_rover.ground.show_biomes(not _rover.ground.is_showing_biomes())
		for label: String in ["FarmEdges", "FarmBorders", "GroundPieces"]:
			var edges := $WorldView/WorldViewport/World.get_node_or_null(label) as FarmEdges
			if edges != null:
				edges.visible = not _rover.ground.is_showing_biomes()
		return
	if _toolbar != null and not event is InputEventJoypadMotion and event.is_pressed() and not event.is_echo() and _toolbar.free_to_use():
		_sync_tools()
		if CoopWalkers.on_foot() and (event.is_action_pressed(&"rover_dig") or event.is_action_pressed(&"rover_fill")):
			get_viewport().set_input_as_handled()
			var why := CoopWalkers.shovel_problem(GameState.local_player_id)
			if why != "":
				_on_shovel_refused(why)
			elif _toolbar.tools.pick(FarmTools.Tool.SHOVEL):
				_shovel.press(event.is_action_pressed(&"rover_fill"))
			return
		if event is InputEventKey and _toolbar.switch(event, _world_view.clear_rect(), _bram_bay.rover_inside and not CoopWalkers.away_from_own_rover()):
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(&"rover_till") and not CoopWalkers.away_from_own_rover():
			var cell: Vector3i = _rover.cell_under()
			var plant: bool = GameState.field_problem(cell) == "" and GameState.tilled_cells.has(cell) and not GameState.plantings.has(cell)
			_toolbar.tools.pick(FarmTools.Tool.SEEDS if plant else FarmTools.Tool.HANDS)
		for shortcut: StringName in FarmTools.SHORTCUTS:
			if event.is_action_pressed(shortcut):
				_toolbar.tools.pick(FarmTools.SHORTCUTS[shortcut])
				break
	var away: bool = _rover.away_text() != ""
	if event.is_action_pressed(&"interact") and not QuestsUI.other_panel_open(get_tree()):
		var nearby: Dictionary = verb_target()
		if nearby.has("castle"):
			get_viewport().set_input_as_handled()
			_bucket.open()
			return
		if _use_tool(nearby):
			get_viewport().set_input_as_handled()
			return
		var sheet: OfferSheet = nearby.get("sheet")
		if sheet != null:
			get_viewport().set_input_as_handled()
			if sheet.open() and _armed_standard != "":
				_armed_standard = ""
				_bram_line = "Take your time, Doc."
				_refresh_bram()
			return
		if nearby.has("crop"):
			get_viewport().set_input_as_handled()
			_on_tilled_cell_used(nearby.crop, "", 0, 0)
			return
	if event.is_action_pressed(&"interact") and not _tractor_target().is_empty() and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_tractor_interact()
	elif event.is_action_pressed(&"get_out_in") and not QuestsUI.other_panel_open(get_tree()):
		# D-pad up also moves focus in a panel: an open one keeps the press.
		get_viewport().set_input_as_handled()
		_get_out_or_in()
	elif event.is_action_pressed(&"interact") and (_terminal_in_reach() or _larder_crate_in_reach()):
		# At the landing pad's terminal or harvest crate, on foot or in the rover: the same key as the
		# dome's console, handled before the on-foot refusal below.
		get_viewport().set_input_as_handled()
		if _larder_crate_in_reach():
			_collect_larder_harvest()
		else:
			_open_shuttle_terminal()
	elif event.is_action_pressed(&"interact") and not _animal_in_reach().is_empty():
		get_viewport().set_input_as_handled()
		_interact_animal(_animal_in_reach())
	elif event.is_action_pressed(&"interact") and _claim_chosen() != "" and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 381: on foot at Roz's claim
		_use_claim(_claim_chosen())
	elif event.is_action_pressed(&"interact") and _well_chosen() != "" and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 384: the drill rig screen
		WellUI.open_for(self)
	elif event.is_action_pressed(&"interact") and _river_chosen() != "" and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 389: the river pump panel; slice 390: the water plant's
		if _plant_spot(_river_chosen()):
			WaterPlantUI.open_for(self)
		else:
			RiverPumpUI.open_for(self)
	elif event.is_action_pressed(&"interact") and verb_target().has("door") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 405: the dome door test
		DoorGreaseUI.open_for(self)
	elif event.is_action_pressed(&"interact") and verb_target().has("diner") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		preload("res://scripts/ui/buyer_page.gd").open(self, "diner")
	elif event.is_action_pressed(&"interact") and verb_target().has("tryout") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 1130
		_use_tryout(verb_target())
	elif event.is_action_pressed(&"interact") and verb_target().has("coffee") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 425: the Ice Point
		CoffeeTruckUI.open_for(self, str(verb_target()["coffee"]))
	elif event.is_action_pressed(&"interact") and verb_target().has("daily_dial") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		DailyDialUI.open_for(self, "camp_glass")
	elif event.is_action_pressed(&"interact") and verb_target().has("groundfall") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 416: the laundry pod, its Air Card, and the camp
		GroundfallUI.open_for(self)
	elif event.is_action_pressed(&"interact") and verb_target().has("b_shift") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 420: the knocking pipe, then the ladder
		if SticksCase.is_open(GameState):
			_ask_into_b_shift()
		else:
			SticksUI.open_for(self, SticksUI.HATCH, _enter_b_shift)
	elif event.is_action_pressed(&"interact") and verb_target().has("quiet") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 422: the Quiet House
		_ask_into_quiet_house()
	elif event.is_action_pressed(&"interact") and verb_target().has("walk_in") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 1237: The Maybe and the ruin, on foot
		_go_inside(verb_target()["walk_in"])
	elif event.is_action_pressed(&"interact") and verb_target().has("burrow") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 510: Burrow End
		_ask_into_burrow_end()
	elif event.is_action_pressed(&"interact") and verb_target().has("umbra") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		var target: Variant = verb_target()["umbra"]
		match target:
			"card": UmbraMeterUI.open_for(self)
			"rack": UmbraStripUI.open_for(self)
			"rover": UmbraRideUI.open_for(self, _ride_to)
			_:
				if not _open_lake_camp_job(target):
					_umbra_talk(target)
	elif event.is_action_pressed(&"interact") and verb_target().has("ring") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 417: the camp radio, and Evenkeel at the other end
		RingUI.open_for(self)
	elif event.is_action_pressed(&"interact") and verb_target().has("bridge") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 421: the cold gap, and the bridge over it
		BridgeUI.open_for(self)
	elif event.is_action_pressed(&"interact") and verb_target().has("project") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_use_project(verb_target()["project"])
	elif event.is_action_pressed(&"interact") and verb_target().has("vote") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 418: the camp table
		VoteUI.open_for(self)
	elif event.is_action_pressed(&"interact") and _barrel_chosen() != "" and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 385: the tank scale and pump
		_use_barrel(_barrel_chosen())
	elif event.is_action_pressed(&"interact") and str(verb_target().get("star", "")) != "" and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 453: the star scope and Pim's sign
		_use_star(verb_target())
	elif event.is_action_pressed(&"interact") and str(verb_target().get("liar", "")) != "" and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 456: Ballast's log and the board that stays
		LiarUI.open_for(self)
	elif event.is_action_pressed(&"interact") and verb_target().has("lot") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		var spot: Dictionary = verb_target()
		if spot.has("said"):
			_hear(spot.who, spot.said)
		else:
			_lots.open(spot)
	elif event.is_action_pressed(&"interact") and verb_target().has("meeting") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		var line := await _meetings.meet(verb_target())
		if is_inside_tree() and line != "":
			_hud.push_log(line)
	elif event.is_action_pressed(&"interact") and verb_target().has("crockery") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		add_child(CrockeryUI.new())
	elif event.is_action_pressed(&"interact") and verb_target().has("nails") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_nails.use()
	elif event.is_action_pressed(&"interact") and _gather_target(verb_target()) and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_pick_forage()
	elif event.is_action_pressed(&"interact") and verb_target().has("pucker") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 483: a stream's bucket or meter, and the pan
		_use_pucker(verb_target()["pucker"])
	elif event.is_action_pressed(&"interact") and verb_target().has("somewhere") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 473: the true address and the family's choice
		_use_somewhere(verb_target())
	elif event.is_action_pressed(&"interact") and verb_target().has("peas") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_use_peas(verb_target()["peas"])
	elif event.is_action_pressed(&"interact") and verb_target().has("mail") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 1198
		_use_mail()
	elif event.is_action_pressed(&"interact") and verb_target().has("hill") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_use_hill(verb_target()["hill"])
	elif event.is_action_pressed(&"interact") and verb_target().has("boat") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_boat.open(verb_target()["boat"], _hud.get_parent())
	elif event.is_action_pressed(&"interact") and verb_target().has("cupboard") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_ask_into_cupboard(verb_target()["cupboard"])
	elif event.is_action_pressed(&"interact") and verb_target().has("patch") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_use_patch(verb_target()["patch"])
	elif event.is_action_pressed(&"interact") and verb_target().has("snow_bank") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_ask_into_white_walk()
	elif event.is_action_pressed(&"interact") and verb_target().has("circus") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_ask_into_circus()
	elif event.is_action_pressed(&"interact") and str(verb_target().get("echo", "")) != "" and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 462: into the singing cave, and Nana Bea by the ship
		_use_echo(str(verb_target()["echo"]))
	elif event.is_action_pressed(&"interact") and str(verb_target().get("nana", "")) != "" and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 460: the radio, the places Nana left and the cave
		_use_nana(verb_target())
	elif event.is_action_pressed(&"interact") and str(verb_target().get("ping", "")) != "" and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 455: the ping set, the marked spot and the pod
		_use_ping(str(verb_target()["ping"]))
	elif event.is_action_pressed(&"interact") and str(verb_target().get("second", "")) != "" and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 408: the Quills and their clock
		_use_second(verb_target())
	elif event.is_action_pressed(&"interact") and str(verb_target().get("survey", "")) != "" and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 406: Orin's survey pins
		_use_survey(str(verb_target()["survey"]))
	elif event.is_action_pressed(&"interact") and verb_target().has("board") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 444: the board read on foot
		_read_notice_board()
	elif event.is_action_pressed(&"interact") and verb_target().has("short") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()  # slice 407: BNH's buying meter
		ShortUI.open_for(self)
	elif event.is_action_pressed(&"interact") and verb_target().has("rack") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_take_pole()
	elif event.is_action_pressed(&"interact") and verb_target().has("rod_bench") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		if _rod_bench == null:
			_rod_bench = RodBench.new()
			_hud.get_parent().add_child(_rod_bench)
		_rod_bench.open()
	elif event.is_action_pressed(&"interact") and _frost_pool_chosen() and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_fish_frost_pool()
	elif event.is_action_pressed(&"survey") and not _weigh_animal_in_reach().is_empty():
		get_viewport().set_input_as_handled()
		_weigh_animal(_weigh_animal_in_reach())
	elif event.is_action_pressed(&"check_battery"):
		# On foot or riding: the host answers from the FM-3 (slice 271).
		get_viewport().set_input_as_handled()
		_check_battery()
	elif event.is_action_pressed(&"wheel_service") and not _setup_target().is_empty() and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_open_setup(_rover.rover_id)
	elif event.is_action_pressed(&"dip_fuel_tank"):
		get_viewport().set_input_as_handled()
		_use_fuel_gauge(&"dip_fuel_tank")
	elif event.is_action_pressed(&"calibrate_fuel_gauge"):
		get_viewport().set_input_as_handled()
		_use_fuel_gauge(&"calibrate_fuel_gauge")
	elif event.is_action_pressed(&"fuel_can"):
		get_viewport().set_input_as_handled()
		_use_fuel_can()
	elif event.is_action_pressed(&"fuel_can_rack"):
		get_viewport().set_input_as_handled()
		_use_fuel_can(true)
	elif event.is_action_pressed(&"install_spool"):
		# The phone's own buttons (slice 355): each key calls what its button calls, so the
		# refusals (on foot, no spool, a locked Loom, a job that can't be taken) are the button's.
		get_viewport().set_input_as_handled()
		if not _reveal_row(&"spool"):
			_on_slot_spool_pressed()
	elif event.is_action_pressed(&"wrap_encoder"):
		get_viewport().set_input_as_handled()
		if not _reveal_row(&"wrap"):
			_on_wrap_encoder_pressed()
	elif event.is_action_pressed(&"open_loom"):
		get_viewport().set_input_as_handled()
		_on_loom_pressed()
	elif _job_index(event) >= 0 and _job_index(event) < GameState.job_board.size():
		# Only an offer that is on the board has a button, so only it has a key.
		get_viewport().set_input_as_handled()
		_pick_job(_job_index(event))
	elif event.is_action_pressed(&"build_mode") or (_build_on and _build_pressed(event)):
		# Before the on-foot swallow: a walker can raise a structure where they stand.
		get_viewport().set_input_as_handled()
		_handle_build(event)
	elif event.is_action_pressed(&"interact") and _by_tubes() and not CoopWalkers.driving.has(GameState.local_player_id):
		get_viewport().set_input_as_handled()
		_enter_zone(TUNNELS_ZONE)
	elif event.is_action_pressed(&"interact") and CoopWalkers.on_foot() and _npc_chosen() != "" and not QuestsUI.other_panel_open(get_tree()):
		# Slice 372: before the on-foot swallow, after everything else a walker's E does.
		get_viewport().set_input_as_handled()
		_talk_to_npc(_npc_chosen())
	elif event.is_action_pressed(&"interact") and verb_target().has("prop") and not QuestsUI.other_panel_open(get_tree()):
		# On foot at a placed prop: the same as clicking it.
		get_viewport().set_input_as_handled()
		(verb_target()["prop"] as Inspectable).activate()
	elif event.is_action_pressed(&"interact") and verb_target().has("gnat") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_gnats.use(verb_target().gnat)
	elif event.is_action_pressed(&"interact") and verb_target().has("kite"):
		get_viewport().set_input_as_handled()
		_fly_kite()
	elif event.is_action_pressed(&"interact") and verb_target().has("eyepiece") and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		var sky: String = StarPictures.sky(GameState)
		if sky != "":
			_hud.push_log(sky)
		else:
			var lens := StarPicturesUI.new()
			lens.sky_closed.connect(_hud.push_log)
			add_child(lens)
	elif event.is_action_pressed(&"interact") and CoopWalkers.on_foot() and _look_around():
		get_viewport().set_input_as_handled()
	elif CoopWalkers.away_from_own_rover():
		if CoopWalkers.on_foot() and event.is_action_pressed(&"rover_lights") and not _bram_bay.rover_inside and not QuestsUI.other_panel_open(get_tree()):
			# L is also sell_lin: with the rover in Bram's bay the refusal below says why it can't sell.
			# On foot comes first: the headlights are the rover's, and no one is in it.
			get_viewport().set_input_as_handled()
			_refuse_on_foot()
		else:
			for pressed: StringName in FARM_KEYS + ON_FOOT_REFUSED:
				if event.is_action_pressed(pressed):
					get_viewport().set_input_as_handled()
					var about: StringName = _on_foot_key(pressed)
					if about == &"swap_scene":
						_go_to_dome()
					else:
						_refuse_on_foot(about)
					break
	elif away and event.is_action_pressed(&"interact"):
		# The rover is already in the tunnels: joining it is no new trip, so no
		# soft-gate warning here (it was given, or skipped, when it went in).
		# Shut after the rescue hour all the same: the dome's door says no then too.
		get_viewport().set_input_as_handled()
		if TunnelRecall.closed(GameClock.elapsed_days):
			_hud.push_log("TUNNEL MOUTH: " + TunnelRecall.text("closed_text"))
		else:
			SceneSwitcher.airlock_to(SceneSwitcher.scene_for_zone(GameState.rover_zone))
	elif away and not event is InputEventJoypadMotion and ROVER_KEYS.any(func(key: StringName) -> bool: return event.is_action_pressed(key)):
		get_viewport().set_input_as_handled()
		_say_if_away()
	elif event.is_action_pressed(&"interact") and _notice_pad.rover_inside:
		get_viewport().set_input_as_handled()
		_read_notice_board()
	elif event.is_action_pressed(&"interact") and _cal_pad.rover_inside:
		get_viewport().set_input_as_handled()
		_try_field_cal()
	elif event.is_action_pressed(&"interact") and _tunnel_pad.rover_inside:
		get_viewport().set_input_as_handled()
		_enter_zone(TUNNELS_ZONE)
	elif event.is_action_pressed(&"interact") and _aquifer_pad.rover_inside:
		get_viewport().set_input_as_handled()
		_enter_zone(AQUIFER_ZONE)
	elif event.is_action_pressed(&"interact") and _mine_pad.rover_inside:
		get_viewport().set_input_as_handled()
		_enter_zone(MINE_ZONE)
	elif event.is_action_pressed(&"interact") and _ruin_pad.rover_inside:
		get_viewport().set_input_as_handled()
		_enter_ruin()
	elif event.is_action_pressed(&"interact") and _maybe_pad.rover_inside:
		get_viewport().set_input_as_handled()
		if _moving or _refuse_on_foot():
			return
		if not MaybeShed.parked_at_entrance(_rover.global_position, 0.0 if _rover.is_stopped() else INF):
			_hud.push_log("Stop the rover on the pad first.")  # [PLACEHOLDER]
			return
		_go_inside(MaybeShed.ID)
	elif event.is_action_pressed(&"interact") and _ice_pad.rover_inside:
		get_viewport().set_input_as_handled()
		_enter_zone(ICE_ZONE)
	elif event.is_action_pressed(&"interact") and _valles_pad.rover_inside:
		get_viewport().set_input_as_handled()
		_enter_zone(VALLES_ZONE)
	elif event.is_action_pressed(&"interact") and _olympus_pad.rover_inside:
		get_viewport().set_input_as_handled()
		_enter_zone(OLYMPUS_ZONE)
	elif event.is_action_pressed(&"interact") and _polar_pad.rover_inside:
		get_viewport().set_input_as_handled()
		_enter_zone(POLAR_ZONE)
	elif event.is_action_pressed(&"interact") and not away and _npc_chosen() != "" and not QuestsUI.other_panel_open(get_tree()):
		# Slice 372: in your own rover off every pad, Bram or Dr. Lin close by.
		get_viewport().set_input_as_handled()
		_talk_to_npc(_npc_chosen())
	elif event.is_action_pressed(&"sell_lin") and _bram_bay.rover_inside and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_sell_to_lin()
	elif event.is_action_pressed(&"wheel_service") and (_in_bay() or _bram_bay.rover_inside):
		get_viewport().set_input_as_handled()
		if not _reveal_row(&"wheels"):
			_try_wheel_service()
	elif event.is_action_pressed(&"open_robots") and _bram_bay.rover_inside and not QuestsUI.other_panel_open(get_tree(), _robots_ui):
		get_viewport().set_input_as_handled()
		_robots_ui.open()
	elif event.is_action_pressed(&"rover_lights") and not away and not QuestsUI.other_panel_open(get_tree()):
		# After sell_lin: L in Bram's bay still sells to Lin.
		get_viewport().set_input_as_handled()
		_say_now_and_then(HEADLIGHTS_AUTOMATIC)
	elif event.is_action_pressed(&"rover_dig"):
		get_viewport().set_input_as_handled()
		_rover.queue_command(RoverController.Command.DIG)
	elif event.is_action_pressed(&"rover_fill"):
		get_viewport().set_input_as_handled()
		_rover.queue_command(RoverController.Command.FILL)
	elif event.is_action_pressed(&"place_stone"):
		get_viewport().set_input_as_handled()
		_place_stone()
	elif event.is_action_pressed(&"stone_kind"):
		get_viewport().set_input_as_handled()
		_cycle_stone_kind()
	elif event.is_action_pressed(&"check_block"):
		get_viewport().set_input_as_handled()
		_check_with_block()
	elif event.is_action_pressed(&"block_stack"):
		get_viewport().set_input_as_handled()
		_build_block_stack()
	elif event.is_action_pressed(&"survey"):
		get_viewport().set_input_as_handled()
		_survey()
	elif event.is_action_pressed(&"cycle_seed"):
		get_viewport().set_input_as_handled()
		var seed: String = GameState.cycle_seed()
		_hud.push_log("SEED: %s, %s days, soil moisture target %s %%. %s" % [
			GameState.crop_name(seed),
			SP811.integer(int(GameState.crop(seed).get("growth_days", 0))),
			SP811.number(float(GameState.crop(seed).get("soil_moisture_target", 0.0)) * 100.0, 0),
			FarmTools.seed_price_line(seed)])
	elif not away and _setpoint_step(event) != 0:
		get_viewport().set_input_as_handled()
		if event is InputEventJoypadButton:
			_pad_setpoint(_setpoint_step(event))
		else:
			_step_setpoint(_setpoint_step(event))
	elif _bram_bay.rover_inside and _buy_index(event) >= 0:
		# [1], [2], ... buy Bram's Tier 1 standards in catalog order.
		var index: int = _buy_index(event)
		var catalog: Array[String] = GameState.bram_catalog()
		if GameState.tier1_unlocked and index >= 0 and index < catalog.size():
			get_viewport().set_input_as_handled()
			if not _reveal_row(&"buy", index):
				_try_buy_standard(catalog[index])
	elif event.is_action_pressed(&"interact") and not away and not QuestsUI.other_panel_open(get_tree()):
		# The last interact case (slice 338): in your own rover with nothing in reach.
		get_viewport().set_input_as_handled()
		_say_now_and_then(NOTHING_TO_USE)


## Says a hint line for a press, but not again until the rover has moved HINT_AGAIN_M
## from where it was said or HINT_AGAIN_MSEC has passed (slice 338).
func _say_now_and_then(line: String) -> void:
	var at: Vector3 = _rover.global_position
	var now: int = Time.get_ticks_msec()
	var last: Array = _hints_said.get(line, [])
	if not last.is_empty() and (last[0] as Vector3).distance_to(at) <= HINT_AGAIN_M and now - int(last[1]) < HINT_AGAIN_MSEC:
		return
	_hints_said[line] = [at, now]
	_hud.push_log(line)


func _adjust_setpoint(cell: Vector3i, step: int) -> void:
	var setpoint: float = await FarmCommands.request(&"adjust_setpoint", [cell, step])
	if not is_inside_tree():
		return
	if setpoint < 0.0:
		_hud.push_log("The set point didn't change.")
	elif FarmCommands.guest:
		# The crop itself may not have reached this copy yet.
		_hud.push_log("Irrigation set point %s %%" % SP811.number(setpoint * 100.0, 0))
	else:
		_hud.push_log(GameState.crop_status_text(cell))


## LB and RB together open the actions menu, so a shoulder press waits a moment
## and gives way if the menu opened.
func _pad_setpoint(step: int) -> void:
	var token: int = ActionsMenuUI.chord_token
	var cell: Vector3i = _rover.cell_under()
	await get_tree().create_timer(ActionsMenuUI.NUDGE_WAIT_S).timeout
	# Overtaken by the menu, or the situation changed.
	if (is_inside_tree() and token == ActionsMenuUI.chord_token and not QuestsUI.other_panel_open(get_tree())
			and not CoopWalkers.away_from_own_rover() and _rover.away_text() == "" and _rover.cell_under() == cell):
		_step_setpoint(step)


func _step_setpoint(step: int) -> void:
	var cell: Vector3i = _rover.cell_under()
	if GameState.plantings.has(cell):
		_adjust_setpoint(cell, step)
	else:
		GameState.adjust_planting_offset(step)
		_hud.push_log(GameState.planting_offset_text())


## -1 for set point down ([ or LB), 1 for up (] or RB), else 0.
func _setpoint_step(event: InputEvent) -> int:
	if event.is_action_pressed(&"setpoint_down") or _is_key(event, KEY_BRACKETLEFT):
		return -1
	if event.is_action_pressed(&"setpoint_up") or _is_key(event, KEY_BRACKETRIGHT):
		return 1
	return 0


## Which of Bram's standards a press buys: 0 for [1], and so on; -1 for no buy press.
func _buy_index(event: InputEvent) -> int:
	for i: int in BUY_ACTIONS.size():
		if event.is_action_pressed(BUY_ACTIONS[i]):
			return i
	return -1


## Only for the brackets: on German QWERTZ they are AltGr+8 and AltGr+9, which
## the keys' own actions don't see.
func _is_key(event: InputEvent, keycode: Key) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return false
	# The key's label, or the character it typed: on German QWERTZ, [ and ]
	# are AltGr+8 and AltGr+9, whose keycode stays 8 and 9.
	return key.keycode == keycode or (key.unicode > 0
		and String.chr(key.unicode).to_upper().unicode_at(0) == keycode)


func _sell_to_lin() -> void:
	# A guest's copy of the bin may lag: the host says whether it is empty.
	if not FarmCommands.guest and GameState.harvest_bin.is_empty():
		_hud.push_log("LIN: " + GameState.lin_bin_quote(GameState.local_player_id))
		return
	var local_reason: String = FarmCommands.local_refusal(&"sell_harvest_to_lin") if FarmCommands.guest else ""
	var paid: int = await FarmCommands.request(&"sell_harvest_to_lin")
	if FarmCommands.guest and paid <= 0 and is_inside_tree():
		# 0 may be an empty bin, a host refusal or a local one: say only what is true.
		if local_reason == "":
			local_reason = FarmCommands.reach_reason(GameState.local_player_id, &"sell_harvest_to_lin", [])
		_hud.push_log("LIN: " + FarmCommands.nothing_sold_text(local_reason, GameState.local_player_id), true)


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


## A key brings the phone out for a row only when that row can be pressed from the seat: on foot
## or riding another's rover the key keeps the refusal it always gave.
func _reveal_row(kind: StringName, index: int = 0) -> bool:
	if CoopWalkers.on_foot() or CoopWalkers.is_riding(GameState.local_player_id):
		return false
	return _hud.reveal(kind, index)


func _pick_job(index: int, offer_id: String = "") -> void:
	# A named offer that moved needs the host's answer, even with the phone put away.
	var changed: bool = offer_id != "" and _hud.job_offer_id(index) != offer_id
	if changed or not _reveal_row(&"job", index):
		_try_accept_job(index, offer_id)


func _try_accept_job(index: int, offer_id: String = "") -> void:
	if _refuse_on_foot():
		return
	if not _hud.takes_jobs():
		_hud.push_log(FieldPhoneHUD.BOARD_ONLY, true)
		return
	if offer_id == "":
		offer_id = _hud.job_offer_id(index)
	var problem: String = await FarmCommands.request(&"accept_job", [index, offer_id])
	if is_inside_tree() and problem != "":
		_hud.push_log("JOB NOT ACCEPTED: " + problem, true)


func _on_ore_mined(_fissure_id: StringName) -> void:
	_hud.push_log("Drilled 1 crystal ore." + ("" if FarmCommands.guest else " Carrying %d." % GameState.crystal_ore))


func _on_boulder_hit(hits: int) -> void:
	if hits < GameState.BOULDER_HITS:
		_hud.push_log("Boulder: %d of %d hits." % [hits, GameState.BOULDER_HITS])
	else:
		_hud.push_log("Boulder broken.")


func _on_credibility_changed(_points: int) -> void:
	_hud.set_credibility(GameState.credibility_text(), GameState.contract_phone_text(), GameState.lab_card_text())
	if _bram_bay.rover_inside:
		_refresh_bram()


func _on_skill_leveled(player_id: String, skill_id: String, level: int) -> void:
	if player_id == "" or player_id == GameState.local_player_id:
		_hud.push_log(GameState.skill_up_text(skill_id, level))


func _on_credits_changed(amount: int) -> void:
	_hud.set_credits(amount)
	if _bram_bay.rover_inside:
		_refresh_bram()


## Bram's price shows the discount while one is held.
func _on_one_use_changed() -> void:
	if _bram_bay.rover_inside:
		_refresh_bram()


func _on_ore_changed(ore: int) -> void:
	_hud.set_ore(ore)
	if _bram_bay.rover_inside:
		_refresh_bram()


const NO_FIELD_STANDARD: String = "FIELD CAL PAD: you don't have a reference standard for these instruments yet."


func _on_rover_entered_cal_pad() -> void:
	var offered: Array[String] = GameState.field_cal_ready()
	if offered.is_empty():
		_hud.push_log(NO_FIELD_STANDARD)
		return
	var names: PackedStringArray = []
	for id: String in offered:
		names.append(GameState.instrument_name(id).to_lower())
	var line: String = "FIELD CAL PAD: press " + Controls.prompt(&"interact") + " to calibrate %s." % " and ".join(names)
	if not GameState.is_in_service(GameState.TIRE_ID):
		line += " The tire gauge needs the WD-1 reference gauge. Bram sells it."
	elif GameState.get_sensor(GameState.TIRE_ID).overhaul == "pending":
		line += " This uses the tire gauge's paid try. Play at the bench to improve it."
	elif GameState.get_sensor(GameState.TIRE_ID).grade_due():
		line += " Here the tire gauge gets Standard. Try the bench for a higher grade."
	_hud.push_log(line)


func _try_field_cal() -> void:
	if not _rover.is_stopped():
		_hud.push_log("FIELD CAL PAD: stop the rover on the pad first.")
		return
	var offered: Array[String] = GameState.field_cal_ready()
	if offered.is_empty():
		_hud.push_log(NO_FIELD_STANDARD)
		return
	for id: String in offered:
		# It may have driven off while the host answered.
		if not _cal_pad.rover_inside or not _rover.is_stopped():
			_hud.push_log("FIELD CAL PAD: stop the rover on the pad first.")
			return
		await _field_cal_one(id)
		if not is_inside_tree():
			return


func _field_cal_one(id: String) -> void:
	var sensor: DriftingSensor = GameState.get_sensor(id)
	var record: Dictionary = await FarmCommands.request(&"calibrate_at_bench", [id])
	if record.is_empty() or not is_inside_tree():
		return
	var label: String = GameState.instrument_name(id).to_upper()
	if record.get("refused", false):
		_hud.push_log("FIELD CAL %s REFUSED: %s" % [label, str(record["reason"])])
		return
	if record.has("unit_grade"):
		var by: String = " Graded by %s." % record.graded_name if record.graded_name != "" else ""
		_hud.push_log("Tire gauge unit grade: %s." % record.unit_grade + by)
	var verdict: String = ("NOT TRACEABLE (standard %s)" % record["standard_problem"] if record.get("standard_problem", "") != ""
		else str(record["result"]).to_upper())
	_hud.push_log("FIELD CAL %s %s  As-found %s  As-left %s  Due %s.  It took %s." % [
		label, verdict, sensor.format_value(record["as_found"]), sensor.format_value(record["as_left"]),
		DriftingSensor.record_due_words(record),
		Shuttle.span_text(record.get("bench_minutes", 0.0) / 60.0)])


func _on_rover_exited_bay() -> void:
	_armed_standard = ""
	if _robots_ui.visible:
		_robots_ui._close()  # takes its on-screen keyboard with it
	_hud.hide_bram()


func _on_rover_entered_bay() -> void:
	_armed_standard = ""
	var cost: int = GameState.treads_ore_cost()
	if GameState.has_wide_treads:
		_bram_line = GameState.bram_line("greetings")
	elif GameState.crystal_ore >= cost:
		_bram_line = "You've got the ore, Doc. I've got the treads."
	else:
		_bram_line = "Wide treads take %d crystal ore, Doc. You've got %d." % [cost, GameState.crystal_ore]
	_bram_line += " Press %s for the stall." % Controls.prompt(&"interact")
	var lin_greeted: bool = not GameState.harvest_bin.is_empty()
	if GameState.owned_standards.has("torque_standard") or not GameState.robots.is_empty():
		_hud.push_log("BRAM: robots are built here. Press " + Controls.prompt(&"open_robots") + ".")
	if GameState.wheels_due() and _in_bay():
		_hud.push_log("BRAM: wheel nuts are due a re-torque. Press " + Controls.prompt(&"wheel_service") + ".")
	_refresh_bram()
	# Once a day each (GameState.talked_today, synced): no message when it would give nothing.
	# talk_to_npc has its own wait flag, so a trade pressed meanwhile is not held up.
	if not GameState.talked_today("bram", GameState.local_player_id):
		await FarmCommands.request(&"talk_to_npc", ["bram"])
	if lin_greeted and not GameState.talked_today("lin", GameState.local_player_id):
		await FarmCommands.request(&"talk_to_npc", ["lin"])
	# The conversation can change Lin's mood and therefore the price of the bin.
	if is_inside_tree() and _bram_bay.rover_inside and not GameState.harvest_bin.is_empty():
		_hud.push_log("LIN: %s items in your bin, %s CR for the lot. %s Press %s to sell." % [
			SP811.integer(GameState.harvest_bin.size()), SP811.integer(GameState.harvest_bin_value()), GameState.lin_bin_quote(GameState.local_player_id), Controls.prompt(&"sell_lin")])


## The number key's tag on one of Bram's buttons: "  [3]" on the keyboard, nothing
## on a pad (its buttons would grow, and the actions menu lists the buys).
func _buy_tag(index: int) -> String:
	if Controls.shown_pad():
		return ""
	return "  [%s]" % Controls.key_label(ActionsMenuUI.BUY_ACTIONS[index])


func _refresh_bram() -> void:
	_bram_pad = Controls.shown_pad()
	_hud.show_bram(_bram_line, GameState.treads_ore_cost(), GameState.crystal_ore, GameState.has_wide_treads)
	_hud.show_fuel_can()
	var due := GameState.wheels_due()
	var park_own := due and CoopWalkers.borrowed.has(GameState.local_player_id) and not _in_bay()
	_hud.show_wheel_service(GameState.BRAM_PARK if park_own else GameState.wheel_service_text(), due and not park_own)
	var offers: Array[Dictionary] = []
	if GameState.tier1_unlocked:
		var catalog: Array[String] = GameState.bram_catalog()
		for i: int in catalog.size():
			var id: String = catalog[i]
			var sensor: DriftingSensor = GameState.get_sensor(id)
			var owned: bool = GameState.owned_standards.has(id)
			var verb: String = "CONFIRM: BUY" if id == _armed_standard else "BUY"
			# Shut by its tier (a lab level, or what the tier has always asked):
			# the line says so, and the number key gives Bram's full reason.
			var gate: String = "" if owned else GameState.tier_lab_note(id)
			if gate == "" and not owned and GameState.tier_problem(id) != "":
				gate = "not open yet"
			var text: String = "%s %s: %s%s" % [verb, sensor.short_name.to_upper(), GameState.standard_price_text(id, GameState.local_player_id).to_upper(), _buy_tag(i)]
			if owned:
				text = "%s: ON THE COLONY" % sensor.short_name.to_upper()
			elif gate != "":
				text = "%s: %s%s" % [sensor.short_name.to_upper(), gate.to_upper(), _buy_tag(i)]
			offers.append({
				"id": id,
				"text": text,
				"disabled": owned or gate != "" or GameState.credits < GameState.standard_price_credits(id, GameState.local_player_id) or GameState.crystal_ore < sensor.price_ore,
			})
	offers.append(_studs_offer())
	_hud.show_standards(offers, "" if GameState.tier1_unlocked else "Tier 1 standards: pass one audit clean and Bram will sell them.")


## Bram's ice studs, as a button among the standards (no number key: those are the catalog's).
const STUDS_OFFER_ID: String = "ice_studs"


func _studs_offer() -> Dictionary:
	var text: String = "ICE STUDS: ON THE ROVER"
	if not GameState.has_ice_studs:
		var verb: String = "CONFIRM: BUY " if _armed_standard == STUDS_OFFER_ID else "BUY "
		text = verb + IceSlick.studs_offer_text().to_upper()
	return {
		"id": STUDS_OFFER_ID,
		"text": text,
		"disabled": GameState.has_ice_studs or GameState.credits < IceSlick.STUD_COST_CREDITS,
	}


func _try_buy_studs() -> void:
	var problem: String = IceSlick.studs_problem(GameState.has_ice_studs, GameState.credits)
	if problem.is_empty() and _armed_standard != STUDS_OFFER_ID:
		_armed_standard = STUDS_OFFER_ID
		_bram_line = "Ice studs are %s CR. Press again to buy them." % SP811.integer(IceSlick.STUD_COST_CREDITS)
		_refresh_bram()
		return
	_armed_standard = ""
	if problem.is_empty():
		problem = await FarmCommands.request(&"buy_ice_studs", [])
		if not is_inside_tree() or not _bram_bay.rover_inside:
			return
	if problem.is_empty():
		_bram_line = "Your ice studs are on, Doc. You won't slide around out there now."
	else:
		_bram_line = problem
		_hud.push_log("BRAM: " + problem, true)
	_refresh_bram()


func _try_buy_standard(standard_id: String) -> void:
	if _refuse_on_foot(&"buy_standard", [standard_id]):
		return
	if not _bram_bay.rover_inside:
		return
	if standard_id == STUDS_OFFER_ID:
		_try_buy_studs()
		return
	var problem: String = GameState.standard_purchase_problem(standard_id, GameState.local_player_id)
	if problem.is_empty() and _armed_standard != standard_id:
		# First press: show the price and wait for a second press.
		_armed_standard = standard_id
		_bram_line = "The %s is %s. Press again to buy it." % [
			GameState.get_sensor(standard_id).short_name, GameState.standard_price_text(standard_id, GameState.local_player_id)]
		_refresh_bram()
		return
	_armed_standard = ""
	if problem.is_empty():
		problem = await FarmCommands.request(&"buy_standard", [standard_id])
		if not is_inside_tree() or not _bram_bay.rover_inside:
			return
	if problem.is_empty():
		_bram_line = "Handle it like it's worth more than your rover. It nearly is."
	else:
		# Replace any "press again" prompt so it can't outlive the armed offer.
		_bram_line = problem
		_hud.push_log("BRAM: " + problem, true)
	_refresh_bram()


func _try_trade() -> void:
	if _refuse_on_foot():
		return
	if not _bram_bay.rover_inside or GameState.has_wide_treads:
		return
	_armed_standard = ""
	var problem: String = await FarmCommands.request(&"buy_wide_treads")
	if not is_inside_tree() or not _bram_bay.rover_inside:
		return
	if problem.is_empty():
		_bram_line = "Fresh treads, wide stance. Try not to till a boulder with them."
	else:
		_bram_line = problem
		_hud.push_log("BRAM: " + problem, true)
	_refresh_bram()


func _play_setup(game: SetTheZero) -> Array:
	var share: float = MinigameScore.sweet_share(GameState, GameState.local_player_id)
	var score: int = await _play_farm_minigame(
		game, MinigameScore.SET_THE_ZERO, Time.get_ticks_usec(),
		func(seed_value: int) -> void: game.play(share, MinigameSettings.mode(), seed_value, "Set the toe-in to roll straight."),
		func() -> bool: return not _setup_target().is_empty())
	if not is_inside_tree() or _setup_target().is_empty():
		return []
	return [score, _round_helper]


## `in_place` says whether the game may go on: the wheel service asks for the rover in the bay as the
## host counts it, the robots' joint setup for the rover in the bay's box.
func _play_torque(game: TorqueToSpec, motion_seed: int, subject: String, in_place: Callable) -> int:
	var share: float = MinigameScore.sweet_share(GameState, GameState.local_player_id)
	return await _play_farm_minigame(
		game, MinigameScore.TORQUE_TO_SPEC, motion_seed,
		func(seed_value: int) -> void: game.play(share, MinigameSettings.mode(), seed_value, subject),
		in_place)


func _play_joint_setup(game: TorqueToSpec) -> Array:
	var score: int = await _play_torque(game, Time.get_ticks_usec(), "The robot's joint bolts", func() -> bool: return _bram_bay.rover_inside)
	if not is_inside_tree() or not _bram_bay.rover_inside:
		return []
	return [score, _round_helper]


## Bram works on this player's own wheels, even when they arrived in a friend's tractor.
func _in_bay() -> bool:
	return GameState.bram_rover_parked(GameState.local_player_id)


## Bram re-torques the wheel nuts: one press, and only when they are due. While
## this player has an open quest step that carries Torque to Spec, the player
## does the five nuts first; the service is the same whatever the score.
func _try_wheel_service() -> void:
	if _refuse_on_foot():
		return
	if not _in_bay():
		if _bram_bay.rover_inside:
			_hud.push_log(GameState.BRAM_PARK, true)
		return
	if _torque_game != null and _torque_game.is_playing():
		return
	_armed_standard = ""
	var problem: String = await _service_at_stall()
	if not is_inside_tree():
		return
	if not _in_bay():
		return
	if problem.is_empty():
		_bram_line = "You did all five nuts in star order, each to the click. You're good for another %s m." % SP811.integer(roundi(GameState.wheel_service_due_m()))
	else:
		_bram_line = problem
		_hud.push_log("BRAM: " + problem, true)
	_refresh_bram()


func _ride_at_stall(kind: String = BuiltWheels.TRAIL) -> Array:
	return await _board_at_stall(false, kind)


func _board_at_stall(pins: bool = false, kind: String = BuiltWheels.TRAIL) -> Array:
	if _torque_game == null:
		_torque_game = TORQUE_SCENE.instantiate()
		_hud.get_parent().add_child(_torque_game)
	var ticket: int = _stall.visit
	var day_open := GameClock.get_day_index()
	var here: Callable = func() -> bool:
		return _stall.visible and _stall.visit == ticket and GameClock.get_day_index() == day_open \
			and _stall.can_open() and GameState.local_player_id not in CoopBeds.in_bed
	_stall.sheet.hide()
	_stall.hidden.connect(_torque_game.skip)
	# A guest gets no day_started. guest_time_shown runs every frame, so only a new day closes the round.
	var guest_morning := func() -> void:
		if _stall.visit == ticket and GameClock.get_day_index() != day_open:
			_stall.close()
	GameClock.day_started.connect(_stall.close.unbind(1))
	GameClock.guest_time_shown.connect(guest_morning)
	_torque_game.bucket_pins = pins
	_torque_game.setup_hint = "Skip to keep your %s." % ("grade" if pins else ("speed" if kind == BuiltWheels.MINE_CART else "range"))
	var subject: String = "The digger's bucket pins" if pins else "The %s's wheel nuts" % BuiltWheels.label(kind)
	var score: int = await _play_torque(_torque_game, Time.get_ticks_usec(), subject, here)
	if not is_inside_tree():
		return []
	_torque_game.setup_hint = ""
	_torque_game.bucket_pins = false
	GameClock.day_started.disconnect(_stall.close.unbind(1))
	GameClock.guest_time_shown.disconnect(guest_morning)
	_stall.hidden.disconnect(_torque_game.skip)
	_stall.sheet.show()
	if not here.call():
		if _stall.visible and ticket == _stall.visit:
			_stall.close()
		if not _stall.visible:
			_stall.unblock()
		return []
	_stall.message.grab_focus()
	return [score, _round_helper]


func _service_at_stall() -> String:
	var arguments: Array = []
	var torque: String = ""
	var due: bool = QuestEngine.has_minigame_step(GameState, MinigameScore.TORQUE_TO_SPEC, "", GameState.local_player_id)
	if due and GameState.wheels_due() and _in_bay() and MinigameSettings.mode() != MinigameSettings.Mode.OFF:
		# The game takes the rover's controls: a rover that is rolling through
		# the bay is stopped first, as for Thread the Spool.
		if _rover.away_text() == "" and not _rover.is_stopped():
			return "Stop the rover first."
		if _torque_game == null:
			_torque_game = TORQUE_SCENE.instantiate()
			_hud.get_parent().add_child(_torque_game)
		# The clock is in the seed: the next service's nuts do not click the same.
		var motion_seed: int = hash([roundi(GameState.wheel_meters), Time.get_ticks_usec()])
		var at_stall: bool = _stall != null and _stall.visible
		if at_stall:
			_stall.sheet.hide()
		var score: int = await _play_torque(_torque_game, motion_seed, "The rover's wheel nuts", _in_bay)
		if not is_inside_tree():
			return ""
		if at_stall:
			_stall.sheet.show()
			if not _stall.visible:
				# The stall closed under the game, and the game gave back the block it saw.
				_stall.unblock()
				return "Left the stall. Nothing was serviced."
			_stall.message.grab_focus()
		if not GameState.bram_rover_parked(GameState.local_player_id):
			return "The rover left the bay. Nothing was serviced."
		if score >= 0:
			# With no game played nothing more is sent: the service is as it always was.
			arguments = [score, _round_helper]
			torque = " " + MinigameScore.service_text(score)
	var problem: String = await FarmCommands.request(&"service_wheels", arguments)
	if not is_inside_tree():
		return problem
	if problem.is_empty() and torque != "":
		_hud.push_log("WHEEL NUTS:%s" % torque)
	return problem


func _on_wheels_changed() -> void:
	if _bram_bay.rover_inside:
		_refresh_bram()


func _go_to_dome() -> void:
	var refusal: String = SceneSwitcher.enter_dome()
	if refusal != "":
		_hud.push_log(refusal, true)


## F: out of the stopped rover, back in from nearby, ride another rover, or hop off.
func _cart_key(who: String, id: String = "") -> void:
	if id == "":
		id = GolfCart.ID + who
	var own := GameState.local_player_id
	var aboard: bool = not CoopWalkers.driving.has(own)
	var before: Array = CoopWalkers.out.get(own, [])
	CoopWalkers.asking = true
	if who != own:
		var hop := CoopWalkers.is_riding(own)
		var reply: String = await FarmCommands.request(&"hop_off_rover", [0.0, 0.0]) if hop else await FarmCommands.request(&"ride_rover", [id])
		CoopWalkers.asking = false
		if reply != "" and is_inside_tree():
			_say_now_and_then(reply)
		elif is_inside_tree() and hop:
			# The host has placed its own walker already. Looking again would find it in the way.
			var drop: Vector3 = CoopWalkers._clear_side_spot(id, 0) if FarmCommands.guest else CoopWalkers.spot(CoopWalkers.out[own])
			CoopWalkers.went_hopped_off(drop.x, drop.z)
		elif is_inside_tree():
			CoopWalkers.went_riding(id)
			_robots_ui.hide()
		return
	if aboard and FarmCommands.guest:
		CoopWalkers.drive_cart(own, id, true)
	var result: String = await FarmCommands.request(&"drive_cart", [id, aboard])
	if not is_inside_tree() or not CoopWalkers.asking:
		return
	CoopWalkers.asking = false
	if result == "" and not aboard:
		CoopWalkers.got_out_of_cart()
	if result != "":
		if aboard and FarmCommands.guest and result not in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
			CoopWalkers.driving.erase(own)
			CoopWalkers.out[own] = before
		_say_now_and_then(result)


func _get_out_or_in() -> void:
	_tunnel_warned_day = -1
	if CoopWalkers.asking:
		return
	var own: String = GameState.local_player_id
	if CoopWalkers.is_riding(own):
		var ride_id: String = CoopWalkers.riding_rover(own)
		if GolfCart.owner_of(ride_id) != "":
			_cart_key(GolfCart.owner_of(ride_id), ride_id)
			return
		var ride_node: RoverController = rover_node_for_id(ride_id)
		if ride_node == null or GameState.rover_is_away(ride_id):
			_hud.push_log("ROVER: The rover is not on the farm.", true)
			return
		if not ride_node.is_stopped():
			_hud.push_log("ROVER: Stop the rover first.")
			return
		var drop: Vector3 = _walkers.clear_spot(ride_node)
		if not drop.is_finite():
			_hud.push_log("ROVER: There is no room to get out here.", true)
			return
		CoopWalkers.asking = true
		var hop_err: String = await FarmCommands.request(&"hop_off_rover", [drop.x, drop.z])
		CoopWalkers.asking = false
		if hop_err == "" and is_inside_tree():
			CoopWalkers.went_hopped_off(drop.x, drop.z)
			_hud.push_log("On foot. " + Controls.prompt(&"get_out_in") + " gets back in the rover.")
		elif is_inside_tree():
			_hud.push_log("ROVER: " + hop_err, true)
		return
	if CoopWalkers.on_foot():
		var cart: Dictionary = _walkers.cart_target() if _walkers else {}
		if not cart.is_empty():
			_cart_key(cart.cart, cart.id)
			return
		if _walkers != null and (not _walkers.rover_in_reach() or GameState.tractor_locked(_rover.rover_id)):
			var other: RoverController = _walkers.nearby_other_rover()
			if other != null:
				var id: String = other.rover_id
				CoopWalkers.asking = true
				if CoopWalkers.offer_borrow(id):
					var reply: String = await FarmCommands.request(&"borrow_tractor", [id])
					if reply != CoopWalkers.ALREADY_DRIVING or not is_inside_tree():
						CoopWalkers.asking = false
						if reply != "" and is_inside_tree():
							_hud.push_log(reply)
						return
				var ride_err: String = await FarmCommands.request(&"ride_rover", [id])
				CoopWalkers.asking = false
				if ride_err == "" and is_inside_tree():
					CoopWalkers.went_riding(id)
					_robots_ui.hide()
					_hud.push_log("Riding with %s. %s hops off." % [CoopUI.player_name(CoopWalkers.driver_of(id)), Controls.prompt(&"get_out_in")])
				elif is_inside_tree():
					_hud.push_log("ON FOOT: " + ride_err, true)
				return
		CoopWalkers.asking = true
		var refused: String = await FarmCommands.request(&"get_into_rover")
		CoopWalkers.asking = false
		if refused == "":
			CoopWalkers.went_in()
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
	var problem: String = await FarmCommands.request(&"get_out_of_rover", [at.x, at.z])
	CoopWalkers.asking = false
	if problem == "" and is_inside_tree():
		CoopWalkers.went_out(at.x, at.z)
		if _rover.rover_id != GameState.rover_for(own):
			_bind_driven_rover()
		_robots_ui.hide()
		_hud.push_log("On foot. " + Controls.prompt(&"get_out_in") + " gets back in the rover.")
	elif is_inside_tree():
		_hud.push_log("ROVER: " + problem, true)


## Farm work is done from the rover. True, and says so, if the player is out or riding.
func _refuse_on_foot(action: StringName = &"", arguments: Array = []) -> bool:
	if CoopWalkers.is_riding(GameState.local_player_id):
		_hud.push_log(CoopWalkers.RIDING_REFUSAL, true)
		return true
	if CoopWalkers.on_foot():
		_hud.push_log(FarmCommands.on_foot_line(action, arguments, GameState.local_player_id), true)
		return true
	return false


## What a farm key pressed on foot is about: E beside the tractor is about the tractor, and
## at the dome's door about the dome.
func _on_foot_key(key: StringName) -> StringName:
	if key != &"interact":
		return key
	if _door_target().is_empty() and GameState.dome_door_check(GameState.local_player_id).ok:
		return &"swap_scene"
	return &"" if _away_m({"at": _rover.global_position}) <= CoopWalkers.REACH_M else key


## Says where the rover is if it is not here.
func _say_if_away() -> void:
	if _rover.away_text() != "":
		_hud.push_log(_rover.away_text(), true)


## Slice 324: park at the colony ruin's airlock and walk in. The rover stays parked on the
## farm; the walk area's exit brings the farm back with the rover at this pose. This is the
## driver's way in. Someone on foot uses the door itself (_walk_in_target).
func _enter_ruin() -> void:
	if _moving or _refuse_on_foot():
		return
	if not ColonyRuin.parked_at_entrance(_rover.global_position, 0.0 if _rover.is_stopped() else INF):
		_hud.push_log("%s: stop the rover on the pad first." % ColonyRuin.ENTRANCE_LABEL)
		return
	_go_inside(ColonyRuin.ID)


func _go_inside(area_id: String) -> void:
	if _moving:
		return
	_moving = true
	WalkAreaScene.begin(area_id, _rover.global_transform)
	SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)


## The ruin's outcrop and airlock, and its parking pad (slice 324).
func _build_colony_ruin() -> void:
	var world: Node3D = $WorldView/WorldViewport/World
	world.add_child(ColonyRuin.build_entrance())
	_crockery = CrockeryView.new()
	world.add_child(_crockery)
	_ruin_pad = ColonyRuin.build_pad()
	world.add_child(_ruin_pad)


## Takes the rover in and goes with it: into the tunnels at the mouth, or down the
## Aquifer's sinkhole.
func _by_tubes() -> bool:
	return CoopWalkers.is_out_on_farm(GameState.local_player_id) and GameState.within_reach(CoopWalkers.spot(CoopWalkers.pose_of(GameState.local_player_id)), GameState.TUNNEL_PAD)


func _enter_zone(zone: StringName) -> void:
	if _moving:
		return
	# Soft gate (zones doc section 7.1): under the band's start, say so and wait
	# for a second E. Not a wall. A guest's copy has the same lab level, so it is
	# asked on its own screen before the command goes to the host.
	# Skipped when the host will refuse anyway (the mouth is closed after the
	# rescue hour, or someone else drives): the player then sees only that refusal.
	var refused: bool = TunnelRecall.closed(GameClock.elapsed_days) or (not _by_tubes() and not CoopRovers.driver(GameState.rover_here(GameState.local_player_id)) in ["", GameState.local_player_id])
	var warning: String = "" if refused else ZoneData.warning_text(zone, GameState.lab_level())
	var label: String = "SINKHOLE" if zone == AQUIFER_ZONE else ("MINE GATE" if zone == MINE_ZONE else ("ICE RAMP" if zone == ICE_ZONE else ("CANYON ROAD" if zone == VALLES_ZONE else ("CLIMB TRACK" if zone == OLYMPUS_ZONE else ("POLAR TRACK" if zone == POLAR_ZONE else "TUNNEL MOUTH")))))
	# A sealed gate says so and nothing else happens (no warning, no command).
	if zone == MINE_ZONE and not GameState.mine_gate_open:
		_hud.push_log(label + ": " + MineDepth.GATE_SEALED_TEXT)
		return
	if warning != "" and _tunnel_warned_day != int(GameClock.elapsed_days):
		_tunnel_warned_day = int(GameClock.elapsed_days)
		_hud.push_log("%s: %s Press %s again to go in, or leave the pad to stay." % [label, warning, Controls.prompt(&"interact")])
		return
	_tunnel_warned_day = -1
	if zone == VALLES_ZONE and not GameState.zones_unlocked.has(String(zone)):
		_hud.push_log(label + ": " + VallesDepth.first_drive_text())  # the long drive, said once
	if zone == OLYMPUS_ZONE and not GameState.zones_unlocked.has(String(zone)):
		_hud.push_log(label + ": " + OlympusDepth.first_drive_text())
	if zone == POLAR_ZONE and not GameState.zones_unlocked.has(String(zone)):
		_hud.push_log(label + ": " + PolarDepth.first_drive_text())
	_moving = true
	if zone == TUNNELS_ZONE:
		var reply: String = await FarmCommands.request(&"walk_tubes")
		if not is_inside_tree():
			return
		if reply != "":
			_moving = false
			_hud.push_log(label + ": " + reply)
		else:
			_move_granted = true
			_on_rover_place_changed()
		return
	var problem: String = await FarmCommands.request(&"move_rover_aquifer" if zone == AQUIFER_ZONE else (&"move_rover_mine" if zone == MINE_ZONE else (&"move_rover_ice" if zone == ICE_ZONE else (&"move_rover_valles" if zone == VALLES_ZONE else (&"move_rover_olympus" if zone == OLYMPUS_ZONE else (&"move_rover_polar" if zone == POLAR_ZONE else &"move_rover"))))), [true])
	if not is_inside_tree():
		return
	if problem != "":
		_moving = false
		_hud.push_log(label + ": " + problem, true)
		return
	_move_granted = true
	_on_rover_place_changed()


func _late_tube_entry(action: StringName, _args: Array, answer: Variant) -> void:
	if action == &"walk_tubes" and answer is String and answer == "" and not _moving:
		_moving = true
		_move_granted = true
		_on_rover_place_changed()


## A guest's copy of the farm may come after the host's yes.
func _on_rover_place_changed() -> void:
	if _move_granted and (GameState.rover_zone == ZoneDepth.ZONE or _rover.away_text() != ""):
		_move_granted = false
		SceneSwitcher.go_to(SceneSwitcher.scene_for_zone(GameState.rover_zone))
	elif not _moving:
		_say_if_away()


## Puts the farm notice board (a lava hub board's look, NoticeBoard.FARM_POSITION)
## in the world with a pad by it: park the rover there, or walk up, and press interact.
## Others at the relay, the rover or the Bram bay show their mini-game over it.
func _build_watch_board() -> void:
	var world: Node3D = $WorldView/WorldViewport/World
	var board := WatchBoard.new()
	var places: Dictionary = {
		CoopWatch.ROVER: [_rover, 3.0, WatchBoard.FARM_PIXEL],
		CoopWatch.BRAM_BAY: [_bram_bay, 4.0, WatchBoard.FARM_PIXEL],
	}
	var relay: Node3D = world.get_node_or_null("SatelliteRelay")
	if relay != null:
		places[CoopWatch.RELAY] = [relay, 6.0, WatchBoard.FARM_PIXEL]
	board.setup(places)
	board.rover_for_player = rover_node_for
	world.add_child(board)


func _build_notice_board() -> void:
	var world: Node3D = $WorldView/WorldViewport/World
	var board: Node3D = LavaHubProps.board_node("FARM NOTICE BOARD")
	board.position = NoticeBoard.FARM_POSITION
	board.add_child(QuestBoardMarker.new())
	world.add_child(board)
	_notice_pad = ParkingPad.new()
	_notice_pad.name = "NoticeBoardPad"
	_notice_pad.collision_layer = 0
	_notice_pad.collision_mask = 2
	_notice_pad.position = NoticeBoard.FARM_POSITION
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = NoticeBoard.PAD_SIZE
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, 0.0)
	_notice_pad.add_child(shape)
	world.add_child(_notice_pad)


## The Flooded Aquifer's sinkhole south of the plateau [PLACEHOLDER spot: GameState.
## AQUIFER_PAD]: a dark hollow with a wet rim, and the pad the rover parks on.
func _build_sinkhole() -> void:
	var world: Node3D = $WorldView/WorldViewport/World
	var rim_material := StandardMaterial3D.new()
	rim_material.albedo_color = ScopeTheme.TERRA_DARK.lerp(ScopeTheme.TEAL, 0.2)
	rim_material.roughness = 0.6
	var hollow_material := StandardMaterial3D.new()
	hollow_material.albedo_color = ScopeTheme.GLASS_DEEP
	hollow_material.roughness = 0.2
	var rim := CSGCylinder3D.new()
	rim.name = "SinkholeRim"
	rim.radius = 2.6
	rim.height = 0.12
	rim.sides = 16
	rim.material = rim_material
	rim.position = GameState.AQUIFER_PAD + Vector3(0.0, 0.06, 0.0)
	world.add_child(rim)
	var hollow := CSGCylinder3D.new()
	hollow.name = "SinkholeHollow"
	hollow.radius = 1.8
	hollow.height = 0.14
	hollow.sides = 16
	hollow.material = hollow_material
	hollow.position = GameState.AQUIFER_PAD + Vector3(0.0, 0.07, 0.0)
	world.add_child(hollow)
	_aquifer_pad = ParkingPad.new()
	_aquifer_pad.name = "SinkholePad"
	_aquifer_pad.collision_layer = 0
	_aquifer_pad.collision_mask = 2
	_aquifer_pad.position = GameState.AQUIFER_PAD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 4.0)
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, 0.0)
	_aquifer_pad.add_child(shape)
	world.add_child(_aquifer_pad)


## The Colony Mine's gate on the plateau road [PLACEHOLDER spot: GameState.MINE_PAD]: two
## timber posts, a lintel and two steel leaves that stand shut until Bram's key opens them.
func _build_mine_gate() -> void:
	var world: Node3D = $WorldView/WorldViewport/World
	var gate := Node3D.new()
	gate.name = "MineGate"
	gate.position = GameState.MINE_PAD
	for side: float in [-1.0, 1.0]:
		var post := TunnelLook.part(TunnelLook.box(Vector3(0.5, 3.2, 0.5)), Vector3(side * 2.2, 1.6, 0.0), TunnelLook.flat_mat(TunnelLook.TIMBER))
		CuteProps.farm_post(post, 3.2, 0.54)
		gate.add_child(post)
	var beam := TunnelLook.part(TunnelLook.box(Vector3(5.2, 0.45, 0.6)), Vector3(0.0, 3.3, 0.0), TunnelLook.flat_mat(TunnelLook.TIMBER_LIGHT))
	CuteProps.header(beam, 5.2, 0.45, CuteProps.CORAL, CuteProps.Sign.BEACONS)
	gate.add_child(beam)
	_mine_gate_panels = Node3D.new()
	_mine_gate_panels.name = "Leaves"
	for side: float in [-1.0, 1.0]:
		var leaf := TunnelLook.part(TunnelLook.box(Vector3(1.9, 2.8, 0.18)), Vector3(side * 1.0, 1.4, 0.0), TunnelLook.flat_mat(TunnelLook.STEEL))
		CuteProps.gate_leaf(leaf, side)
		_mine_gate_panels.add_child(leaf)
	CuteProps.gate_lock(_mine_gate_panels)
	gate.add_child(_mine_gate_panels)
	_mine_gate_label = TunnelLook.label("", Vector3(0.0, 3.9, 0.0), TunnelLook.BRASS)
	gate.add_child(_mine_gate_label)
	world.add_child(gate)
	_mine_pad = ParkingPad.new()
	_mine_pad.name = "MineGatePad"
	_mine_pad.collision_layer = 0
	_mine_pad.collision_mask = 2
	_mine_pad.position = GameState.MINE_PAD + GameState.MINE_TRIGGER_OFFSET
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = GameState.MINE_TRIGGER_SIZE
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, 0.0)
	_mine_pad.add_child(shape)
	world.add_child(_mine_pad)
	_refresh_mine_gate()


## The Polar Ice Caves' ramp at the map's north edge [PLACEHOLDER spot: GameState.ICE_PAD]: a
## sloped slab of pale ice between two steel posts, and the pad the rover parks on. No key.
func _build_ice_ramp() -> void:
	var world: Node3D = $WorldView/WorldViewport/World
	var ramp := Node3D.new()
	ramp.name = "IceRamp"
	ramp.position = GameState.ICE_PAD
	for side: float in [-1.0, 1.0]:
		var post := TunnelLook.part(TunnelLook.box(Vector3(0.4, 3.0, 0.4)), Vector3(side * 2.4, 1.5, 0.0), TunnelLook.flat_mat(TunnelLook.STEEL))
		ramp.add_child(post)
		CuteProps.ice_post(post)
	var wall := IceLook.add_ice_wall(ramp, Vector3(0.0, 0.0, -1.0), Vector2(5.0, 1.6), 2.4)
	var slab: MeshInstance3D = TunnelLook.part(TunnelLook.box(Vector3(4.0, 0.3, 3.0)), Vector3(0.0, 0.3, 1.2), TunnelLook.flat_mat(IceLook.ICE_BLUE))
	slab.rotation_degrees = Vector3(12.0, 0.0, 0.0)
	ramp.add_child(slab)
	CuteProps.ice_ramp(wall, slab)
	ramp.add_child(TunnelLook.label("POLAR ICE CAVES", Vector3(0.0, 3.6, 0.0), IceLook.ICE_PALE))
	world.add_child(ramp)
	_ice_pad = ParkingPad.new()
	_ice_pad.name = "IceRampPad"
	_ice_pad.collision_layer = 0
	_ice_pad.collision_mask = 2
	_ice_pad.position = GameState.ICE_PAD + GameState.ICE_TRIGGER_OFFSET
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = GameState.ICE_TRIGGER_SIZE
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, 0.0)
	_ice_pad.add_child(shape)
	world.add_child(_ice_pad)


## Valles Marineris' canyon road at the map's east edge [PLACEHOLDER spot: GameState.VALLES_PAD]: two
## banded posts of the canyon's rock and the pad the rover parks on. No key (soft gate).
func _build_valles_road() -> void:
	var world: Node3D = $WorldView/WorldViewport/World
	var road := Node3D.new()
	road.name = "CanyonRoad"
	road.position = GameState.VALLES_PAD
	RoadLandmarks.ledges(world)
	road.add_child(RoadLandmarks.valles())
	road.add_child(TunnelLook.label("VALLES MARINERIS", Vector3(0.0, 3.6, 0.0), VallesLook.BAND_PALE))
	world.add_child(road)
	_valles_pad = ParkingPad.new()
	_valles_pad.name = "CanyonRoadPad"
	_valles_pad.collision_layer = 0
	_valles_pad.collision_mask = 2
	_valles_pad.position = GameState.VALLES_PAD + GameState.ICE_TRIGGER_OFFSET
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = GameState.ICE_TRIGGER_SIZE
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, 0.0)
	_valles_pad.add_child(shape)
	world.add_child(_valles_pad)


## The Olympus Mons caves' climb track at the south edge [PLACEHOLDER spot: GameState.OLYMPUS_PAD]: two
## dark basalt pillars and the pad the rover parks on. No key (soft gate).
func _build_olympus_track() -> void:
	var world: Node3D = $WorldView/WorldViewport/World
	var track := Node3D.new()
	track.name = "ClimbTrack"
	track.position = GameState.OLYMPUS_PAD
	track.add_child(RoadLandmarks.olympus())
	track.add_child(TunnelLook.label("OLYMPUS MONS", Vector3(0.0, 3.6, 0.0), OlympusLook.EMBER_PALE))
	world.add_child(track)
	_olympus_pad = ParkingPad.new()
	_olympus_pad.name = "ClimbTrackPad"
	_olympus_pad.collision_layer = 0
	_olympus_pad.collision_mask = 2
	_olympus_pad.position = GameState.OLYMPUS_PAD + GameState.ICE_TRIGGER_OFFSET
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = GameState.ICE_TRIGGER_SIZE
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, 0.0)
	_olympus_pad.add_child(shape)
	world.add_child(_olympus_pad)


## The Polar Caps' track at the west edge [PLACEHOLDER spot: GameState.POLAR_PAD]: two ice spires and
## the pad the rover parks on. No key (soft gate).
func _build_polar_track() -> void:
	var world: Node3D = $WorldView/WorldViewport/World
	var track := Node3D.new()
	track.name = "PolarTrack"
	track.position = GameState.POLAR_PAD
	track.add_child(RoadLandmarks.polar())
	track.add_child(TunnelLook.label("POLAR CAPS", Vector3(0.0, 3.6, 0.0), PolarLook.ICE_PALE_BLUE))
	world.add_child(track)
	_polar_pad = ParkingPad.new()
	_polar_pad.name = "PolarTrackPad"
	_polar_pad.collision_layer = 0
	_polar_pad.collision_mask = 2
	_polar_pad.position = GameState.POLAR_PAD + GameState.ICE_TRIGGER_OFFSET
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = GameState.ICE_TRIGGER_SIZE
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, 0.0)
	_polar_pad.add_child(shape)
	world.add_child(_polar_pad)


## Shows the gate shut or open from the farm's `mine_gate_open`.
func _refresh_mine_gate() -> void:
	if _mine_gate_panels == null:
		return
	_mine_gate_panels.visible = not GameState.mine_gate_open
	_mine_gate_label.text = "COLONY MINE" if GameState.mine_gate_open else "COLONY MINE: SEALED"


## Host: while The Sticky Catch is open, MASA says once on a morning the Cobalt Sentinel is
## out that it is, on every phone, and never where. The farm says it, at dawn or when the
## host is next on it: the day in the line is what keeps it to one.
func _tell_sentinel() -> void:
	# Not once it has been seen: the player knows by then, and the tunnels' hint has said what to do.
	if FarmCommands.guest or not GameState.sentinel_out or GameState.sentinel_sighted \
			or not GameState.quest_state.has(SENTINEL_QUEST) or QuestEngine.is_done(GameState, SENTINEL_QUEST):
		return
	var line: String = PlayerText.clean("DAY %d  [MASA] %s" % [GameClock.get_day_index(), QuestEngine.phone_line(SENTINEL_LINE)])
	var told: String = "%d %s" % [GameState.world_seed, line]
	# A farm saved before the line got shorter has the older words, with the same opening.
	var opening: String = PlayerText.clean("DAY %d  [MASA] %s" % [GameClock.get_day_index(), SENTINEL_OPENING])
	if _sentinel_told == told or GameState.phone_log.any(func(old: String) -> bool: return old == line or old.begins_with(opening)):
		return
	_sentinel_told = told
	GameState.post_phone(line)


## The soil probe was read (E on foot, or a click): its text and the plot's readout, and the read is
## counted (FarmCommands read_probe) for the Read the Probe starter job. A refusal
## is shown too.
func _read_probe() -> void:
	if _toolbar != null:
		_sync_tools()
		_toolbar.tools.pick(FarmTools.Tool.PROBE)
	_show_inspect(GameState.soil_probe_card())
	var refused: Variant = await FarmCommands.request(&"read_probe")
	if is_inside_tree() and refused is String and refused != "":
		_hud.push_log(refused, true)


## Checks the rover battery with the FM-3 (FarmCommands check_rover_battery) and
## puts the reading, or why not, in the phone log. Works on foot and riding.
func _check_battery() -> void:
	var answer: Variant = await FarmCommands.request(&"check_rover_battery")
	if not is_inside_tree():
		return
	if answer is Dictionary:
		var result: Dictionary = answer
		if bool(result.get("refused", false)):
			_hud.push_log("BATTERY: " + str(result.get("reason", "Cannot check the battery.")), true)
		else:
			_hud.push_log("BATTERY: " + str(result.get("text", "")))
	elif answer is String and answer != "":
		_hud.push_log(answer, true)


func _open_setup(rid: String) -> void:
	var page: TractorSetup = TractorSetup.new()
	page.rover_id = rid
	page.play = _play_setup
	_hud.get_parent().add_child(page)


func _buy_can_from_phone() -> void:
	var answer: String = str(await FarmCommands.request(&"buy_fuel_can", [_hud.fuel_can_offer()]))
	# A refusal or a missing answer leaves the offer up to try again. Leaving the bay ends it too.
	if is_inside_tree() and answer == "": _hud.finish_offer(&"can")
	if answer != "" and is_inside_tree():
		_hud.refresh_fuel_can()
		_hud.push_log(answer, true)


func _use_here(offer: Dictionary) -> void:
	if offer.action == &"survey":
		if offer.has("group_id"):
			_weigh_animal(offer)
		else:
			_claim_survey()
	elif offer.action == &"fuel_can":
		_use_fuel_can(false, offer.plan)
	elif offer.action == &"wheel_service":
		_open_setup(offer.rover_id)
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
			var target: RoverController = rover_node_for_id(_fuel.dipped)
			if target != null:
				target.show_dipstick()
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
		if plan.get("action") == &"buy_fuel_can":
			plan["args"] = [_hud.fuel_can_offer()]
	if plan.get("action") == &"buy_fuel_can" and _reveal_row(&"can"):
		return
	if plan.is_empty():
		_hud.push_log("No fuel can in reach.", true)
		return
	var answer: String = str(await FarmCommands.request(plan["action"], plan["args"]))
	if not is_inside_tree() or generation != _fuel.generation:
		return
	if plan.action == &"buy_fuel_can":
		if answer == "":
			_hud.finish_offer(&"can")
		else:
			_hud.refresh_fuel_can()
	if answer != "":
		_hud.push_log(answer, true)


## Interact at the farm notice board: the host takes any starter job offered (a
## guest asks for it) and the board's lines go to the phone log. A refusal is one
## plain line (the host's answer begins with "BOARD:" when it was allowed). A
## guest reads its own copy of the quests, which the host keeps up to date; with
## none yet, what the host answered.
func _read_notice_board() -> void:
	var answer: String = str(await FarmCommands.request(&"read_farm_board"))
	if not is_inside_tree():
		return
	if not answer.begins_with("BOARD:"):
		_hud.push_log(answer, true)
		return
	var own: Variant = GameState.player_quest_state.get(GameState.local_player_id, {})
	var lines: Array[String] = NoticeBoard.farm_lines(QuestEngine.quests(), GameState.quest_state, own if own is Dictionary else {}, true)
	if FarmCommands.guest and GameState.quest_state.is_empty():
		lines.assign(answer.split("\n"))
	if QuestSeen.has_unseen(QuestLog.open_of(GameState, GameState.local_player_id)):
		lines.append("Open Quests [%s] to see what is new." % Controls.prompt(&"open_quests"))
	for line: String in lines:
		_hud.push_log(line)
