class_name BeltHub
extends PhobosHub
## The asteroid belt hub (docs/design/belt_and_outer_moons.md section 10, slice 49): a tin
## outpost on a slab of rock in the dark, built from boxes only (no art files). A dock where
## the long-haul shuttle puts you down, a notice board, the camp where you sleep (and where a
## guest who reconnects lands), and a return console that calls the recovery flight home.
##
## It is PhobosHub's hub with `_moon()` as the belt: the trip's end (the return morning, the
## recovery flight) sends the screen home through `_on_trips_changed`, and a guest that is
## here with no trip is asked about as on a moon. What differs from a moon: there is no walk
## home (the console calls the paid recovery flight, `call_recovery_flight`), the walker has
## the farm's pull (MoonGravity gives a non-moon the farm's), and the camp is opened by the
## booking (GameState.book_long_haul), not a quest. Every shape, colour and line is a
## [PLACEHOLDER].

const CuteProps = preload("res://scripts/world/cute_props.gd")

## The place this hub is.
const BELT: String = "asteroid_belt"

## Where the parts stand: name -> position. The camp is Camp.position(_moon()).
const BELT_SPOTS: Dictionary[String, Vector3] = {
	"Console": Vector3(-6.0, 0.0, 3.0),
	"Board": Vector3(-3.0, 0.0, -8.6),
	"Dock": Vector3(-14.0, 0.0, 1.0),
	"Hatch": Vector3(6.0, 0.0, 4.0), # [PLACEHOLDER]
	"Shop": Vector3(3.0, 0.0, -6.0), # [PLACEHOLDER]
	"Can": Vector3(2.0, 0.0, 8.0), # [PLACEHOLDER] the sealed spider can (slice 54), clear of the bench
	"Balance": Vector3(-2.0, 0.0, 8.0), # [PLACEHOLDER] the weighing bench (slice 53)
}
## One of everything found drifting here (slice 1051) [PLACEHOLDER]. Not in BELT_SPOTS: Frostline stands on those too.
const RACK_AT := Vector3(-8.6, 0.0, -8.8)
## The dock gantry's centre, from the pad's [PLACEHOLDER]: past the end of the ship the camera sees
## least of, so it frames the ship and hides none of it.
const GANTRY_OFFSET := Vector3(-7.2, 2.0, 0.0)
## Where the walker steps off the shuttle: beside the dock, clear of its boxes [PLACEHOLDER].
const DOCK_ARRIVE_AT := Vector3(-9.0, 0.0, 5.0)
## The outpost hab's middle.
const HAB_AT := Vector3(10.0, 0.0, -12.0)
## The middle of the station cat's warm pipes, which come out of the hab's side.
const CAT_AT := Vector3(15.0, 0.0, -13.0)
## The deck's half width (m): the rim stands here so nobody walks off the rock.
const HALF_M: float = 25.0

## Deck dressing (slice 291) [PLACEHOLDER]: loose rocks, and committed env
## props (the craters are MoonPlans') as [model, x, z, metres per voxel], all in the edge band and off the walking spots.
const DRESS_ROCKS: int = 26
const DRESS_PROPS: Array = [
	["env_old_lander_debris", 18.0, -17.0, 0.0625],
	["env_survey_stake_flag", -16.0, -19.5, 0.0625],
	["env_survey_stake_flag", 21.5, 8.0, 0.0625],
	["env_survey_stake_flag", -9.0, 21.5, 0.0625],
	["env_crater_rim_small", 13.0, 21.0, 0.0625],
	["env_crater_rim_small", -22.0, -9.0, 0.0625],
]

const DECK_SKY := Color(0.02, 0.02, 0.04)
const DECK_AMBIENT := Color(0.46, 0.46, 0.52)
const DECK_ROCK := Color(0.30, 0.28, 0.27)
const DECK_ROCK_DARK := Color(0.2, 0.19, 0.19)
const DECK_PLATE := Color(0.42, 0.42, 0.45)
const HULL := Color(0.72, 0.7, 0.62)
const HULL_WING := Color(0.5, 0.5, 0.48)
const HAB := Color(0.55, 0.57, 0.6)

## The camp's click target: no collision body, layer 8 only (as Deimos').
static var arrive_at_claim_hatch: bool = false
## True while a hatch request waits for the host: the scene's (belt, 0) report must not
## race it and drag the host back to the hub after it accepted the move (ZonePresence).
static var hatch_pending: bool = false

# Outpost prompt verbs [PLACEHOLDER].
const VERB_RECOVERY: String = "Call recovery"
const VERB_TRADE: String = "Trade"
const VERB_WEIGH: String = "Weigh"
const VERB_CHECK_SCALE: String = "Check scale"
## Its signs, in the words of the hints. [PLACEHOLDER]
const SIGN_CLAIMS: String = "CLAIMS"
const SIGN_BENCH: String = "BALANCE AND SCALE"

var table_click: Clickable
var kettle_room: KettleRoom
var kettle_click: Clickable
var _kettle_state: String = ""
## The day's small finds around here, and the rack for them: dusty lumps, or ice bubbles at Frostline.
var drift: DriftField
var cat: StationCat
var camp_click: Clickable
var dock_click: Clickable
## The shop's gear clicks by gear id (their hints say what is owned).
var _shop_clicks: Dictionary[String, Clickable] = {}
## Whether the local player was in bed when the camp hint was last worded.
var _hint_asleep: bool = false
## Guests follow the host's clock without a day_started signal.
var _console_day: int = 0


func _moon() -> String:
	return BELT


func _title() -> String:
	return Shuttle.text("belt_hub_title")


func _spots() -> Dictionary[String, Vector3]:
	return BELT_SPOTS


func _console_label() -> String:
	return Shuttle.text("belt_console_label")


func _console_verb() -> String:
	return VERB_RECOVERY


func _can_prompt_console() -> bool:
	if not super():
		return false
	var trip: Dictionary = GameState.shuttle_trips[GameState.local_player_id]
	var end: float = float(trip["ends_at"])
	return end > Shuttle.recovery_landing(GameClock.elapsed_days, end) + Shuttle.EPSILON_H / 24.0


func _console_hint() -> String:
	if not _has_trip():
		return Shuttle.text("recovery_none_text")
	var end: float = float(GameState.shuttle_trips[GameState.local_player_id]["ends_at"])
	var landing: float = Shuttle.recovery_landing(GameClock.elapsed_days, end)
	if end <= landing + Shuttle.EPSILON_H / 24.0:
		return Shuttle.text("recovery_again_text") % [Shuttle.clock_text(end), SP811.integer(floori(end) + 1)]
	var cost: Dictionary = Shuttle.recovery_cost(_moon(), 1, GameState.credits)
	return Shuttle.text("belt_hint_console") % [Shuttle.clock_text(landing), SP811.integer(int(cost["charged"]))]


func _refresh_console_hint(_value: int = 0) -> void:
	_console_day = GameClock.get_day_index()
	console_click.hint = _console_hint()


## The painted board: the short notice only (the return day would go stale on a panel).
func _board_painted() -> String:
	return Shuttle.text("belt_board_notice")


## The notice, then when the flight home lands for the local player, read fresh at each click.
## Then the quests here and the line of the day.
func _board_text() -> String:
	return "\n".join(["%s %s" % [_board_painted(), return_line()]] + _board_lines())


func _news_key() -> String:
	return "belt_board_news"


## When this player's flight home lands (their row's end), or that none is booked.
func return_line() -> String:
	var trip: Variant = GameState.shuttle_trips.get(GameState.local_player_id)
	if not trip is Dictionary or str((trip as Dictionary).get("moon", "")) != _moon():
		return Shuttle.text("belt_board_none")
	var ends: float = float((trip as Dictionary).get("ends_at", 0.0))
	return Shuttle.text("belt_board_return") % [SP811.integer(floori(ends) + 1), Shuttle.clock_text(ends)]


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = DECK_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = DECK_AMBIENT
	env.ambient_light_energy = 0.7
	var world_env := WorldEnvironment.new()
	world_env.name = "Sky"
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-35.0, 40.0, 0.0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	add_child(sun)
	MoonLook.add_starfield(self, 4303, 110)
	# The deck: one flat slab of rock with a plate of bolted panels on it, and a low rim.
	var floor_body := StaticBody3D.new()
	floor_body.name = "Deck"
	floor_body.collision_layer = 1
	var floor_shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(HALF_M * 2.0, 1.0, HALF_M * 2.0)
	floor_shape.shape = slab
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	add_child(_unseen(_part("DeckRock", Vector3(0.0, -0.1, 0.0), Vector3(HALF_M * 2.0, 0.2, HALF_M * 2.0), _deck_color())))
	add_child(_unseen(_part("DeckPlate", Vector3(-2.0, 0.02, 0.0), Vector3(30.0, 0.06, 22.0), _plate_color())))
	_build_rim()
	MoonGround.add(self, _ground(), MoonPlans.craters(_moon(), GameState.world_seed))
	_build_ground_dressing()
	_build_drifters()
	_build_dock()
	_build_hab()
	console_click = _make_console()
	_console_day = GameClock.get_day_index()
	GameState.credits_changed.connect(_refresh_console_hint)
	GameState.shuttle_trips_changed.connect(_refresh_console_hint)
	GameClock.day_started.connect(_refresh_console_hint)
	board_click = _make_board()
	board_click.hint = Shuttle.text("belt_hint_board")
	console_click.clicked.connect(_on_console)
	board_click.clicked.connect(_on_board)
	dock_click.clicked.connect(_on_dock)
	_build_hatch()
	_build_shop()
	_build_can()
	_build_balance()
	MoonProps.dress_belt(self, HAB_AT, BELT_SPOTS["Shop"], BELT_SPOTS["Hatch"], BELT_SPOTS["Can"], BELT_SPOTS["Balance"])
	_dress_own_props()
	# The camp (Camp.MOON_SPOTS): its props show once the booking has opened it.
	add_child(CampProps.new(_moon()))
	camp_click = _clickable(Clickable.new(), Camp.position(_moon()) + Vector3(0.0, 0.6, 0.0), Vector3(4.0, 1.4, 3.0), "", VERB_CAMP, _can_prompt_camp)
	camp_click.name = "CampClick"
	camp_click.clicked.connect(_on_camp)
	GameState.camps_changed.connect(_refresh_camp_hint)
	_refresh_camp_hint()
	if _moon() == BELT:
		var table := WeightTable.new()
		table.name = "WeightTable"
		add_child(table)
		var verb: String = "Find the false weight"
		table_click = _clickable(Clickable.new(), FalseWeight.TABLE + Vector3.UP*1.3, Vector3(2.3,2.5,2.3), verb, verb, _near_table)
		table_click.enabled = false
		table_click.clicked.connect(_open_table)
		kettle_room = KettleRoom.new()
		add_child(kettle_room)
		kettle_room.said.connect(_toast)
		kettle_click = _clickable(Clickable.new(), KettleRoom.MIDDLE + Vector3.UP * 3.2, Vector3(1.6, 0.6, 1.6), StationProjects.row(KettleRoom.PROJECT).name, StationProjects.prompt(StationProjects.word("verb_ruin")), _near_kettle)
		# The prompt marks the first box, up by the sign, so it never covers the gauge. The second is the floor.
		var floor_box := CollisionShape3D.new()
		floor_box.shape = BoxShape3D.new()
		floor_box.shape.size = Vector3(3.6, 1.6, 3.6)
		floor_box.position.y = -2.4
		kettle_click.add_child(floor_box)
		kettle_click.enabled = false
		kettle_click.clicked.connect(_use_kettle)
		cat = StationCat.new(self, "station_cat", CAT_AT)
		cat.settle(Vector3(1.3, 2.4, 2.2))
	drift = _small_finds()
	drift.settle()
	# Small clutter with no collision (ZoneScatter); the Outer Moons deck, built from this one, gets none.
	var clutter: Array[Dictionary] = ZoneScatter.zone_props(_moon(), 0, GameState.world_seed, 0)
	if not clutter.is_empty():
		ZoneScatter.build_scatter(self, clutter, ZoneScatter.MOON_GRID_SIZE, ZoneScatter.CELL_M)
	# The faint wayfinding trail (slice 211), round the props built above.
	ZoneTrailsOpen.add(self, _moon(), GameState.world_seed)
	if _moon() == BELT:
		chance_person = ChancePerson.new(BELT)
		add_child(chance_person)
	drift.scatter()


## Props only a hub built from this one has. Called before the trail is laid, so the dashes go round them.
func _dress_own_props() -> void:
	pass


## The belt's claim hatch (slice 51). The Outer Moons hub has no depths yet and leaves it out.
func _build_hatch() -> void:
	var hatch_at: Vector3 = BELT_SPOTS["Hatch"] + Vector3.UP
	var hatch_size := Vector3(2.6, 2.0, 1.4) # [PLACEHOLDER]
	add_child(_voxel_part("ClaimHatch", "gate", hatch_at, hatch_size, HAB, true))
	add_child(_label(SIGN_CLAIMS, hatch_at + Vector3.UP * 1.6))
	hatch_click = _clickable(Clickable.new(), hatch_at, hatch_size, Shuttle.text("belt_claim_hatch"), VERB_DOWN, _can_prompt_hatch)
	hatch_click.clicked.connect(_on_hatch)
	# A hub freed mid-request never resumes its coroutine: the flag must not outlive it.
	hatch_pending = false
	tree_exiting.connect(func() -> void:
		if _leaving:
			ZonePresence.discard_hub_report()  # off to the claim: the claim says where the player is
		hatch_pending = false)


func _can_prompt_hatch() -> bool:
	return not _busy and not hatch_pending and _in_reach("Hatch")


## The outpost shop (slice 52): a counter with the three pieces of zone gear on it.
func _build_shop() -> void:
	var at: Vector3 = BELT_SPOTS["Shop"]
	add_child(_voxel_part("ShopCounter", "counter", at + Vector3(0.0, 0.5, 0.0), Vector3(5.4, 1.0, 1.2), HULL_WING, true)) # [PLACEHOLDER]
	add_child(_label(Shuttle.text("belt_hint_shop").to_upper(), at + Vector3(0.0, 2.2, 0.0)))
	for i: int in Loadout.GEAR_IDS.size():
		var id: String = Loadout.GEAR_IDS[i]
		var spot: Vector3 = at + Vector3(-1.8 + 1.8 * float(i), 1.3, 0.0)
		add_child(_voxel_part("Shop_%s" % id, "gear", spot, Vector3(0.6, 0.5, 0.6), MoonLook.CREAM, false))
		var click: Clickable = _clickable(Clickable.new(), spot, Vector3(1.2, 1.0, 1.2), _shop_hint(id), VERB_TRADE, _can_prompt_shop.bind(id))
		click.clicked.connect(_on_shop.bind(id))
		_shop_clicks[id] = click
	GameState.loadouts_changed.connect(_refresh_shop)


## A voxel part with the same box for collision as `_part` would give it (the look is the voxel prop).
func _voxel_part(part_name: String, kind: String, at: Vector3, size: Vector3, colour: Color, solid: bool) -> Node3D:
	var node: MeshInstance3D = VoxelRock.prop(kind, size, colour)
	node.name = part_name
	node.position = at
	if solid:
		var body := StaticBody3D.new()
		body.input_ray_pickable = false
		body.collision_layer = 1
		var shape := CollisionShape3D.new()
		var hull := BoxShape3D.new()
		hull.size = size
		shape.shape = hull
		body.add_child(shape)
		node.add_child(body)
	return node


## Craters, loose rocks and survey debris round the deck's edge, clear of the walking spots, the
## pad and the camp (visual only, no collision). Deterministic: the same on every screen.
func _build_ground_dressing() -> void:
	var group := Node3D.new()
	group.name = "DeckDressing"
	add_child(group)
	var pits: Array[Vector3] = MoonPlans.craters(_moon(), GameState.world_seed)
	for i: int in pits.size():
		var crater: Vector3 = pits[i]
		MoonLook.add_crater(group, Vector3(crater.x, 0.0, crater.y), crater.z, DECK_ROCK_DARK, DECK_ROCK.lightened(0.15), 31 + i)
	var rocks: Array[Dictionary] = deck_rocks(pits)
	for i: int in rocks.size():
		var entry: Dictionary = rocks[i]
		var w: float = entry["wide"]
		var h: int = entry["hash"]
		var rock: Node3D = VoxelRock.rock(Vector3(w, w * 0.6, w * 0.85), [DECK_ROCK.lightened(0.2), DECK_ROCK, DECK_ROCK_DARK], h, VoxelRock.Style.ASTEROID, 0.15)
		rock.name = "DeckRock%d" % i
		rock.position = entry["at"] + Vector3(0.0, w * 0.3, 0.0)
		rock.rotation_degrees.y = float(h % 90)
		group.add_child(rock)
	for i: int in DRESS_PROPS.size():
		var entry: Array = DRESS_PROPS[i]
		var scene: PackedScene = load(CuteLook.model_path("res://assets/voxels/%s.glb" % String(entry[0]))) as PackedScene
		if scene == null:
			continue
		var prop: Node3D = scene.instantiate() as Node3D
		prop.name = "Dress_%s" % String(entry[0])
		prop.scale = Vector3.ONE * float(entry[3])
		prop.position = Vector3(float(entry[1]), 0.0, float(entry[2]))
		prop.rotation_degrees.y = float(i) * 47.0
		group.add_child(prop)


## The loose rocks round the deck's edge, off its `pits`: { "at": Vector3, "wide": float (m), "hash": int }.
## The camp stands in the same place on the Belt and the Outer Moons (Camp.MOON_SPOTS), so both decks share these.
static func deck_rocks(pits: Array[Vector3]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var keep: Array[Vector3] = [DOCK_ARRIVE_AT, Camp.position(BELT)]
	for spot: Vector3 in BELT_SPOTS.values():
		keep.append(spot)
	var dock: Vector3 = BELT_SPOTS["Dock"]
	var step: int = 0
	while out.size() < DRESS_ROCKS and step < 400:
		var h: int = MoonLook.hash_int(step, 17, 91)
		step += 1
		# A ring of ground 4.5 to 8 m in from the rim (the deck's edge band), all the way round.
		var angle: float = float(h % 360) * TAU / 360.0
		var reach: float = HALF_M - 1.8 - float((h >> 9) % 40) * 0.1
		var at := Vector3(cos(angle), 0.0, sin(angle)) * reach
		at.x = clampf(at.x * 1.0, -HALF_M + 1.8, HALF_M - 1.8)
		at.z = clampf(at.z * 1.0, -HALF_M + 1.8, HALF_M - 1.8)
		if _dressing_blocked(at, keep, dock, pits):
			continue
		var w: float = 0.7 + float((h >> 12) % 6) * 0.28
		out.append({ "at": at, "wide": w, "hash": h })
	return out


static func _dressing_blocked(at: Vector3, keep: Array[Vector3], dock: Vector3, pits: Array[Vector3]) -> bool:
	# A loose rock never sits in a pit or on its rim (slice 309).
	for pit: Vector3 in pits:
		if Vector2(at.x - pit.x, at.z - pit.y).length() < pit.z + MoonPlans.RIM_REACH_M + 1.0:
			return true
	if Vector2(at.x - dock.x, at.z - dock.z).length() < 10.0:
		return true
	for spot: Vector3 in keep:
		if Vector2(at.x - spot.x, at.z - spot.z).length() < 6.0:
			return true
	# The hab and the plate's walking floor.
	return Vector2(at.x - 10.0, at.z + 12.0).length() < 8.0


## The sealed can (slice 54): a squat tin drum on a plinth with a warm window. One spider a day.
func _build_can() -> void:
	var at: Vector3 = BELT_SPOTS["Can"]
	add_child(_part("CanPlinth", at + Vector3(0.0, 0.25, 0.0), Vector3(2.2, 0.5, 2.2), DECK_ROCK_DARK, true)) # [PLACEHOLDER]
	add_child(_part("CanBody", at + Vector3(0.0, 1.2, 0.0), Vector3(1.6, 1.4, 1.6), HULL_WING, true))
	add_child(_part("CanWindow", at + Vector3(0.0, 1.3, 0.85), Vector3(0.8, 0.5, 0.1), MoonLook.WINDOW_GLOW))
	var click: Clickable = _clickable(Clickable.new(), at + Vector3(0.0, 1.2, 0.0), Vector3(2.0, 1.6, 2.0), Shuttle.text("belt_can_hint"), VERB_LOOK, _in_reach.bind("Can"))
	click.name = "CanClick"
	add_child(_label(Shuttle.text("belt_can_hint").to_upper(), at + Vector3(0.0, 2.4, 0.0)))
	click.clicked.connect(_on_can)

## The weighing bench (slice 53): a table with a spring and a mass, boxes only. Two ways to weigh
## the day's sample: the hanging scale reads nothing here, the inertial balance times a swing.
func _build_balance() -> void:
	var at: Vector3 = BELT_SPOTS["Balance"]
	add_child(_part("BalanceBench", at + Vector3(0.0, 0.45, 0.0), Vector3(2.0, 0.9, 1.0), DECK_ROCK_DARK, true)) # [PLACEHOLDER]
	add_child(_part("BalanceSpring", at + Vector3(0.4, 1.05, 0.0), Vector3(0.12, 0.3, 0.12), HULL_WING))
	add_child(_part("BalanceMass", at + Vector3(0.4, 1.3, 0.0), Vector3(0.4, 0.2, 0.4), HULL_WING))
	add_child(_part("ScaleHook", at + Vector3(-0.5, 1.4, 0.0), Vector3(0.1, 0.8, 0.1), HULL_WING))
	var balance: Clickable = _clickable(Clickable.new(), at + Vector3(0.4, 1.2, 0.0), Vector3(0.9, 0.9, 0.9), Shuttle.text("belt_weigh_hint"), VERB_WEIGH,
		func() -> bool: return not _busy and _in_reach("Balance") and GameState.belt_weigh_day != GameClock.get_day_index())
	balance.name = "BalanceClick"
	balance.clicked.connect(_on_balance.bind(GameState.INERTIAL_BALANCE_ID))
	var scale_click: Clickable = _clickable(Clickable.new(), at + Vector3(-0.5, 1.2, 0.0), Vector3(0.6, 1.2, 0.6), Shuttle.text("belt_scale_hint"), VERB_CHECK_SCALE,
		func() -> bool: return not _busy and _in_reach("Balance"))
	scale_click.name = "ScaleClick"
	scale_click.clicked.connect(_on_balance.bind(GameState.HANGING_SCALE_ID))
	add_child(_label(SIGN_BENCH, at + Vector3(0.0, 2.7, 0.0)))
	RedTag.hang(self, GameState.INERTIAL_BALANCE_ID, at + Vector3(0.3, 1.25, 0.26), 1.2)
	RedTag.hang(self, GameState.HANGING_SCALE_ID, at + Vector3(-0.5, 1.35, 0.12), 1.2)


func _on_balance(instrument_id: String) -> void:
	if _busy or _leaving or not _near("Balance"):
		return
	_busy = true
	var answer: Variant = await FarmCommands.request(&"weigh_belt_sample", [instrument_id])
	_busy = false
	if not is_inside_tree():
		return
	var result: Dictionary = answer if answer is Dictionary else {}
	if bool(result.get("accepted", false)):
		_toast(Shuttle.text("belt_weigh_ok") % SP811.number(float(result.get("reading_kg", 0.0)), 2))
	else:
		_toast(str(result.get("reason", Shuttle.text("belt_weigh_wrong"))))


func _on_can() -> void:
	if _busy or _leaving or not _near("Can"):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"catch_belt_spider", [])
	_busy = false
	if is_inside_tree():
		_toast(problem if problem != "" else Shuttle.text("belt_can_caught"))


func _refresh_shop() -> void:
	for id: String in _shop_clicks:
		(_shop_clicks[id] as Clickable).hint = _shop_hint(id)


func _can_prompt_shop(gear_id: String) -> bool:
	return not _busy and _in_reach("Shop") and not GameState.has_gear(gear_id, GameState.local_player_id) \
		and GameState.credits >= BeltHazards.price(gear_id)


func _shop_hint(gear_id: String) -> String:
	var text: String = Shuttle.text("belt_gear_%s_text" % gear_id)
	if GameState.has_gear(gear_id, GameState.local_player_id):
		text = Shuttle.text("belt_gear_owned")
	return Shuttle.text("belt_gear_hint") % [BeltHazards.gear_name(gear_id), SP811.integer(BeltHazards.price(gear_id)), text]


func _on_shop(gear_id: String) -> void:
	if _busy or _leaving or not _near("Shop"):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"buy_zone_gear", [gear_id])
	_busy = false
	if is_inside_tree():
		_toast(problem if problem != "" else Shuttle.text("belt_gear_bought") % [BeltHazards.gear_name(gear_id), SP811.integer(BeltHazards.price(gear_id))])


func _build_walker() -> void:
	super()
	walker.position = BELT_SPOTS["Hatch"] + HATCH_ARRIVE_OFFSET if arrive_at_claim_hatch else DOCK_ARRIVE_AT
	arrive_at_claim_hatch = false


## Four low rim rocks round the deck's edge, solid, so the walker cannot leave the rock.
func _build_rim() -> void:
	var span: float = HALF_M * 2.0
	add_child(_unseen(_part("RimNorth", Vector3(0.0, 0.7, -HALF_M), Vector3(span, 1.4, 1.2), DECK_ROCK_DARK, true)))
	add_child(_unseen(_part("RimSouth", Vector3(0.0, 0.7, HALF_M), Vector3(span, 1.4, 1.2), DECK_ROCK_DARK, true)))
	add_child(_unseen(_part("RimWest", Vector3(-HALF_M, 0.7, 0.0), Vector3(1.2, 1.4, span), DECK_ROCK_DARK, true)))
	add_child(_unseen(_part("RimEast", Vector3(HALF_M, 0.7, 0.0), Vector3(1.2, 1.4, span), DECK_ROCK_DARK, true)))


## Tumbling boxes of rock past the edge: the belt itself, scenery only.
func _build_drifters() -> void:
	var rocks: Array[Vector3] = [
		Vector3(-34.0, 3.0, -20.0), Vector3(30.0, 5.0, -30.0), Vector3(38.0, -2.0, 14.0), Vector3(-30.0, 6.0, 26.0),
		Vector3(8.0, 8.0, -40.0), Vector3(-44.0, 1.0, 2.0), Vector3(20.0, 4.0, 38.0),
	]
	for i: int in rocks.size():
		var size: float = 2.5 + float(i % 3) * 1.6
		var tone: Color = DECK_ROCK if i % 2 == 0 else DECK_ROCK_DARK
		var rock: Node3D = VoxelRock.rock(Vector3(size, size * 0.8, size * 1.2), [tone.lightened(0.18), tone, tone.darkened(0.2)], 40 + i, VoxelRock.Style.ASTEROID, 0.3)
		rock.name = "Drifter%d" % i
		rock.position = rocks[i]
		rock.rotation_degrees = Vector3(20.0 * float(i), 35.0 * float(i), 12.0 * float(i))
		add_child(rock)


## The dock: a landing square, the parked long-haul shuttle and its gantry.
func _build_dock() -> void:
	var at: Vector3 = _spots()["Dock"]
	# The same marked pad and shuttle as Phobos and Deimos.
	MoonLook.add_lander_pad(self, at, false, _pad_look())
	MoonLook.add_pad_edge_lights(self, at, false)
	shuttle = ShuttleModel.add(self, at, HULL, HULL_WING)
	shuttle.suit(_pad_look())
	var gantry: Vector3 = at + GANTRY_OFFSET
	add_child(_part("DockGantry", gantry, Vector3(0.6, 4.0, 5.0), HAB, true))
	CuteProps.dock(get_node("DockGantry") as MeshInstance3D)
	add_child(_label("DOCK", gantry + Vector3.UP * 2.9))
	dock_click = _clickable(Clickable.new(), at + Vector3(0.0, 1.6, 0.0), Vector3(9.0, 3.4, 4.0), Shuttle.text("belt_hint_dock"), VERB_LOOK)
	dock_click.name = "Dock"


## The outpost hab: a flat grey box with a door, a window and a dish, tucked behind the camp.
func _prop_family() -> StringName:
	return &"belt"


func _prop_hub() -> StringName:
	return &"belt"


func _build_hab() -> void:
	var hab: Vector3 = HAB_AT
	add_child(_part("HabBody", hab + Vector3(0.0, 1.6, 0.0), Vector3(7.0, 3.2, 5.0), HAB, true))
	add_child(_part("HabRoof", hab + Vector3(0.0, 3.3, 0.0), Vector3(7.4, 0.3, 5.4), DECK_ROCK_DARK))
	add_child(_part("HabDoor", hab + Vector3(-1.6, 1.1, 2.55), Vector3(1.1, 2.2, 0.15), DECK_ROCK_DARK))
	add_child(_part("HabWindow", hab + Vector3(1.6, 1.9, 2.55), Vector3(1.6, 0.8, 0.15), MoonLook.WINDOW_GLOW))
	add_child(_part("HabDish", hab + Vector3(1.0, 3.9, 0.0), Vector3(1.4, 0.2, 1.4), MoonLook.CREAM))
	add_child(_part("HabMast", hab + Vector3(1.0, 3.7, 0.0), Vector3(0.12, 0.8, 0.12), DECK_ROCK_DARK))


## The dock says what it is; the shuttle does not go back from here (the console does).
func _on_dock() -> void:
	_toast(Shuttle.text("belt_hint_dock"))


## The console calls the recovery flight home (twice the fare, landing next morning or on the
## return morning if that comes first). The host does the paying and moves the row's end; this
## screen is sent home by the trip's end like any other.
func _on_console() -> void:
	if _busy or not _near("Console"):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"call_recovery_flight")
	_busy = false
	if is_inside_tree():
		_toast(problem if problem != "" else Shuttle.text("recovery_called_text"))


## While one plays with the cat, the words hang over its head.
func _update_verb_prompt(pick: Clickable) -> void:
	super(pick)
	if cat != null and pick == cat.pull_click and _verb_prompt.visible:
		_verb_prompt.point_at(camera.unproject_position(cat.words_at()), pick.verb)


## The cat, whoever is here to talk to, and the drifting lumps and their rack, next to what the other hubs have.
func _nearby_pick() -> Clickable:
	var pick: Clickable = cat.pick() if cat != null else null
	if pick == null:
		pick = super()
	return pick if pick != null or drift == null else drift.pick()


func _only_pick() -> Clickable:
	return camp_click if _hint_asleep else null


func _playing_animal() -> MoonAnimal:
	return cat if cat != null and cat.is_playing() else super()


func _small_finds() -> DriftField:
	return DriftField.new(self, BELT, RACK_AT)


## Says of a spot (Vector2) whether a lump may float there: nothing stands there, and it is not in a pit.
func free_ground() -> Callable:
	var full := _standing()
	return func(at: Vector2) -> bool:
		return full.all(func(thing: Vector3) -> bool: return at.distance_to(Vector2(thing.x, thing.y)) >= thing.z)


## What stands here as (x, z, how far to stay away).
func _standing() -> Array[Vector3]:
	var full: Array[Vector3] = []
	var keep := func(at: Vector3, away: float) -> void: full.append(Vector3(at.x, at.z, away))
	for spot: String in BELT_SPOTS:
		keep.call(BELT_SPOTS[spot], 8.0 if spot == "Dock" else 3.2)
	keep.call(BELT_SPOTS["Dock"] + GANTRY_OFFSET, 5.0)
	keep.call(Camp.position(_moon()), 4.5)
	for side: float in [-2.6, 2.6]: # the long shop counter
		keep.call(BELT_SPOTS["Shop"] + Vector3(side, 0, 0), 3.2)
	if _moon() == BELT:
		for spot: Array in ChanceTalk.value("places/%s/cells" % BELT, []):
			keep.call(Vector3(spot[0], 0, spot[1]), 3.2)
		keep.call(RACK_AT, 3.2)
		keep.call(CAT_AT, 3.6)
		keep.call(FalseWeight.TABLE, 4.2)
		keep.call(KettleRoom.MIDDLE, 4.6)
		keep.call(FalseWeight.TABLE + Vector3(-2.8, 0, 2.8), 3.6) # its stand
		keep.call(FalseWeight.TABLE + Vector3(-5.0, 0, 0.5), 3.0)
	keep.call(HAB_AT, 6.5)
	# The camera looks from the south-east, so the ground behind a tall thing is out of sight.
	keep.call(HAB_AT + Vector3(-3.5, 0, -3.5), 6.5)
	for prop: Array in DRESS_PROPS:
		keep.call(Vector3(prop[1], 0, prop[2]), 3.0)
	var pits := MoonPlans.craters(_moon(), GameState.world_seed)
	for pit: Vector3 in pits:
		full.append(Vector3(pit.x, pit.y, pit.z + MoonPlans.RIM_REACH_M + 0.8))
	for rock: Dictionary in deck_rocks(pits):
		keep.call(rock.at, rock.wide * 0.5 + 1.2)
	return full


func _near_table() -> bool:
	return table_click != null and not _busy and not _leaving and not hatch_pending and not _hint_asleep \
		and walker.global_position.distance_to(FalseWeight.TABLE) <= FalseWeight.REACH


## Kept up to date by _process: what this player can do at the kettle room, "" when they are away from it.
func _near_kettle() -> bool:
	return kettle_click != null and _kettle_state != "" and not _busy and not _leaving and not hatch_pending and not _hint_asleep


## Every push on the bellows counts, so this never waits for the last one to come back.
func _use_kettle() -> void:
	if not _near_kettle() or not _has_trip() or QuestsUI.other_panel_open(get_tree()):
		return
	var text: String = await StationProjects.press_site(GameState, StationProjects.KETTLE_ROOM)
	if is_inside_tree() and text != "":
		_toast(text)


## The kettle room shows its prompt to the keyboard too, when nothing else is as near.
func _key_pick() -> Clickable:
	var pick: Clickable = super()
	return kettle_click if pick == null and kettle_click != null and kettle_click.enabled else pick


func _watch_kettle() -> void:
	_kettle_state = StationProjects.site_state(GameState, GameState.local_player_id, StationProjects.KETTLE_ROOM)
	var verb: String = StationProjects.site_verb(GameState, StationProjects.KETTLE_ROOM, _kettle_state)
	if verb != "":
		kettle_click.verb = StationProjects.prompt(verb)
	var live: bool = verb != "" and _near_kettle()
	if kettle_click.enabled != live:
		kettle_click.enabled = live


func _open_table() -> void:
	if _near_table() and _has_trip() and not QuestsUI.other_panel_open(get_tree()):
		get_node("UI").add_child(FalseWeightUI.new())

func _unhandled_input(event: InputEvent) -> void:
	if not _from_pad(event) and not PlaytestNotes.is_typing() and _near_table() and event.is_action_pressed(&"interact") and _pad_pointer.active_selection() == null and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_open_table()
	elif not _from_pad(event) and not PlaytestNotes.is_typing() and _near_kettle() and event.is_action_pressed(&"interact") and not event.is_echo() and _pad_pointer.active_selection() == null and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_use_kettle()
	else:
		super(event)

## The camp's hint is worded again when the camp opens or shuts (camps_changed) and when the
## local player's bed changes (watched here: CoopBeds has no signal for it).
func _process(delta: float) -> void:
	if table_click != null and table_click.enabled != _near_table():
		table_click.enabled = _near_table()
	if kettle_click != null:
		_watch_kettle()
	if CoopBeds.in_bed.has(GameState.local_player_id) != _hint_asleep:
		_refresh_camp_hint()
	if _console_day != GameClock.get_day_index():
		_refresh_console_hint()
	super(delta)
	if _near_table() and not Controls.shown_pad() and _toast_left <= 0 and _pad_pointer.active_selection() == null and Clickable.hovered == null:
		_hint.text = "%s   %s" % [Controls.prompt(&"interact"), table_click.verb]


func _refresh_camp_hint() -> void:
	if camp_click == null:
		return
	_hint_asleep = CoopBeds.in_bed.has(GameState.local_player_id)
	if not GameState.camps_open.has(_moon()):
		camp_click.verb = VERB_CAMP
		camp_click.hint = Shuttle.text("camp_shut_hint")
	else:
		camp_click.verb = VERB_GET_UP if _hint_asleep else VERB_SLEEP
		camp_click.hint = Shuttle.text("camp_hint_up" if _hint_asleep else "camp_hint")


## A click on the camp: turn in for the night, or get up. The host cannot know where the
## walker stands, so the reach is checked here; the host decides the rest (a long haul, an
## open camp, a night's supplies). The nights pass in bed and the return morning ends the trip.
func _on_camp() -> void:
	if _busy or not GameState.camps_open.has(_moon()):
		return
	if not Camp.near(_moon(), walker.global_position):
		_toast(Shuttle.text("camp_far_text"))
		return
	var asleep: bool = CoopBeds.in_bed.has(GameState.local_player_id)
	_busy = true
	var problem: String = await FarmCommands.request(&"get_up" if asleep else &"go_to_bed", [])
	_busy = false
	if is_inside_tree():
		_toast(problem if problem != "" else Shuttle.text("camp_up_text" if asleep else "camp_in_text"))


func _go_to(path: String) -> void:
	if change_scene.is_valid():
		change_scene.call(path)
	else:
		SceneSwitcher.go_to(path)


func _on_hatch() -> void:
	if _busy or _leaving or not _near("Hatch"):
		return
	_busy = true
	hatch_pending = true
	var problem: String = await FarmCommands.request(&"change_belt_depth", [1])
	_busy = false
	if problem != "" or not is_inside_tree() or _leaving:
		hatch_pending = false
	if not is_inside_tree() or _leaving:
		return
	if problem != "":
		_toast(problem)
		return
	# Accepted: the flag stays set until this scene exits (tree_exiting), so a held hub report
	# cannot undo the hatch before the claim scene reports.
	_leaving = true
	BeltClaim.local_depth = 1
	if change_scene.is_valid():
		change_scene.call(BeltClaim.SCENE_PATH)
	else:
		SceneSwitcher.go_to(BeltClaim.SCENE_PATH)


## Whose ground is laid here (MoonGround.LOOKS).
func _ground() -> StringName:
	return MoonGround.BELT


func _deck_color() -> Color:
	return DECK_ROCK


func _plate_color() -> Color:
	return DECK_PLATE


## The landing pad's own colours and number here.
func _pad_look() -> Dictionary:
	return MoonLook.BELT_PAD
