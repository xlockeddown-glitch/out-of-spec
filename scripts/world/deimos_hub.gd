class_name DeimosHub
extends PhobosHub
## The Deimos hub (docs/design/zones.md section 13, step 17, second half): quiet, tidy
## and a little odd, a place hidden on purpose. A smoother, paler, dustier deck than
## Phobos under a black sky with Mars, the parked shuttle, a small cream outpost hab, the
## return-shuttle console, the notice board, one locked smuggler cache and the terraform
## test pod. Kestrel's trade is the cache's story. Walking has Deimos' low gravity
## (MoonGravity); every shape, colour and line is a [PLACEHOLDER], boxes and drums only,
## no art files.
##
## The cache and the pod are signs to inspect, nothing more: no crate opens, there is no
## new species, find or quest (later PRs). Booking, the way home, the trip's end and the
## guest following the host are all PhobosHub's, here with `_moon()` as Deimos. The board
## says whether the shuttle window is up, which is the reason a booking can be refused.

## The moon this hub is.
const DEIMOS: String = Shuttle.DEIMOS

## Where the parts stand: name -> position. The console and board keep Phobos' places.
const DEIMOS_SPOTS: Dictionary[String, Vector3] = {
	"Console": Vector3(-6.0, 0.0, 3.0),
	"Board": Vector3(-3.0, 0.0, -8.6),
	"Cache": Vector3(10.0, 0.0, -8.0),
	"Pod": Vector3(16.0, 0.0, -2.5),
}

## The pits and the tan dust drifts are MoonPlans' (slice 306). Each drift sits on its own height (DUST_BASE_M plus
## DUST_STEP_M a disc), so no two flat tops meet, and the craters sit above them all [PLACEHOLDER].
## They stand out at the rim, clear of every site, the pad, the craters and the walked trail.
const DUST_BASE_M: float = 0.05
const DUST_STEP_M: float = 0.006
## The craters' lift over the deck: above every dust top, and a step apart.
const CRATER_LIFT_M: float = 0.05
const CRATER_STEP_M: float = 0.004

const VERB_OPEN: String = "Open" # [PLACEHOLDER]
const SIGN_CASES: String = "STRAY CASES"
const CACHE_OPENED_TEXT: String = "The crate is open. Something warm inside."
## Hatch down to Deimos depth 1 ("Deep stores"), clear of the camp, cache, pod, and shuttle pad [PLACEHOLDER].
const DEEP_HATCH_AT := Vector3(15.0, 0.0, 6.0)
const DEEP_HATCH_ARRIVE_OFFSET := Vector3(-2.0, 0.0, 0.0)
## Set by DeimosDeep when climbing back up the ladder to the hub.
static var arrive_at_deep_hatch: bool = false

var stray_click: Clickable
var cache_click: Inspectable
var pod_click: Inspectable
## The expedition camp's click target (zones step 18): no collision body, layer 8 only.
var camp_click: Clickable
var jump: DeimosJump
var deep_hatch_click: Clickable
var _cache_padlock: Node3D
var _cache_trim_lock: Node3D
var _cache_lid_shut: Node3D
var _cache_open_group: Node3D
var _cache_art: Node3D
var _cache_day: int = -1


func _moon() -> String:
	return DEIMOS


func _add_animal() -> void:
	animal = CrateCrab.new(self, "crate_crab", CrateCrab.AT)
	animal.settle(CrateCrab.BOX)


func _title() -> String:
	return Shuttle.text("deimos_hub_title")


func _spots() -> Dictionary[String, Vector3]:
	return DEIMOS_SPOTS


## The painted board: the short notice only (the window line would go stale on a panel).
func _board_painted() -> String:
	return Shuttle.text("deimos_board_notice")


## The notice, then the shuttle window as it stands now, read fresh each time the board
## is clicked: a shut window is said here. Then the quests here and the line of the day.
func _board_text() -> String:
	return "\n".join(["%s %s" % [Shuttle.text("deimos_board_notice"),
		Shuttle.text("deimos_board_window") % Shuttle.window_line(DEIMOS, GameClock.elapsed_days)]] + _board_lines())


func _news_key() -> String:
	return "deimos_board_news"


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = MoonLook.DEIMOS_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = MoonLook.DEIMOS_AMBIENT
	env.ambient_light_energy = 0.7
	var world_env := WorldEnvironment.new()
	world_env.name = "Sky"
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42.0, -25.0, 0.0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)
	# The deck: one flat slab, smoother pale blue-grey, with tan dust drifts and subtle craters.
	var floor_body := StaticBody3D.new()
	floor_body.name = "Deck"
	floor_body.collision_layer = 1
	var floor_shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(90.0, 1.0, 90.0)
	floor_shape.shape = slab
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	add_child(_unseen(_part("DeckPlate", Vector3(0.0, -0.05, 0.0), Vector3(72.0, 0.1, 72.0), MoonLook.DEIMOS_DECK)))
	var drifts: Array[Vector3] = MoonPlans.dust(GameState.world_seed)
	for i: int in drifts.size():
		var dust: Vector3 = drifts[i]
		var top: float = DUST_BASE_M + DUST_STEP_M * float(i)
		add_child(_unseen(_drum("Dust", Vector3(dust.x, top - 0.02, dust.y), dust.z, 0.04, MoonLook.DEIMOS_DUST if i % 2 == 0 else MoonLook.DEIMOS_DUST_LIGHT, 14)))
	var pits: Array[Vector3] = MoonPlans.craters(DEIMOS, GameState.world_seed)
	MoonGround.add(self, MoonGround.DEIMOS, pits, drifts)
	for i: int in pits.size():
		MoonLook.add_crater(self, Vector3(pits[i].x, 0.0, pits[i].y), pits[i].z, MoonLook.DEIMOS_CRATER, MoonLook.DEIMOS_RIM, 201 + i, CRATER_LIFT_M + CRATER_STEP_M * float(i))
	MoonLook.add_outer_rocks(self, 202, MoonLook.DEIMOS_BOULDER, MoonLook.DEIMOS_RIM, true)
	# A hex lander pad where the shuttle sits, with amber markings and approach beacons.
	MoonLook.add_lander_pad(self, Vector3(-14.0, 0.0, 1.0), true, MoonLook.DEIMOS_PAD)
	MoonLook.add_pad_edge_lights(self, Vector3(-14.0, 0.0, 1.0), true)
	# Mars: a flat-shaded sphere on the horizon, behind the outpost, with sky stars and faint horizon glow.
	MoonLook.add_starfield(self, MoonLook.STAR_SEED_DEIMOS, MoonLook.STAR_COUNT_DEIMOS)
	MoonLook.add_mars_horizon_glow(self, Vector3(60.0, 14.0, -95.0), 40.0, MoonLook.MARS_GLOW_DEIMOS, MoonLook.MARS_GLOW_ALPHA_DEIMOS)
	MoonLook.add_mars(self, Vector3(60.0, 14.0, -95.0), 40.0, MoonLook.DEIMOS_MARS)
	# The parked shuttle, paler than at Phobos.
	shuttle = ShuttleModel.add(self, Vector3(-14.0, 0.0, 1.0), MoonLook.DEIMOS_HULL, MoonLook.DEIMOS_WING)
	shuttle.suit(MoonLook.DEIMOS_PAD)
	# The outpost hab: a small cream drum with a terracotta skirt, structural ribs, a door and a dish.
	var hab := Vector3(4.0, 0.0, -15.0)
	add_child(_drum("HabSkirt", hab + Vector3(0.0, 0.7, 0.0), 4.6, 1.4, MoonLook.DEIMOS_HAB_SKIRT, 12, true))
	add_child(_drum("HabBody", hab + Vector3(0.0, 2.4, 0.0), 4.4, 2.0, MoonLook.DEIMOS_HAB_BODY, 12, true))
	add_child(_drum("HabRoof", hab + Vector3(0.0, 3.6, 0.0), 3.2, 0.5, MoonLook.DEIMOS_HAB_ROOF, 12))
	add_child(_part("HabDish", hab + Vector3(0.0, 4.3, 0.0), Vector3(1.4, 0.2, 1.4), MoonLook.DEIMOS_AMBIENT))
	add_child(_part("HabDoor", hab + Vector3(-1.2, 1.3, 4.3), Vector3(1.0, 2.2, 0.2), MoonLook.DEIMOS_AMBIENT))
	add_child(_part("HabPortA", hab + Vector3(1.8, 2.5, 4.0), Vector3(0.8, 0.8, 0.2), MoonLook.COCKPIT_GLASS))
	MoonLook.add_deimos_hab_detail(self, hab)
	MoonLook.add_utility_props(self, true)
	var camp_at: Vector3 = Camp.position(DEIMOS)
	var clear_spots: Array[Vector3] = [
		ARRIVE_AT,
		camp_at,
		camp_at + Vector3(-1.8, 0.0, -1.6),
		camp_at + Vector3(1.8, 0.0, 1.6),
		DEEP_HATCH_AT,
		DEEP_HATCH_AT + DEEP_HATCH_ARRIVE_OFFSET,
	]
	for spot: Vector3 in DEIMOS_SPOTS.values():
		clear_spots.append(spot)
	clear_spots.append_array(DeimosJump.clear_spots())
	MoonLook.add_regolith_scatter(
		self,
		MoonLook.SCATTER_SEED_DEIMOS,
		MoonLook.SCATTER_DRIFTS_DEIMOS,
		MoonLook.SCATTER_ROCKS_DEIMOS,
		MoonLook.DRIFT_DEIMOS,
		MoonLook.DRIFT_DEIMOS_LIGHT,
		MoonLook.DEIMOS_BOULDER,
		MoonLook.DEIMOS_RIM,
		clear_spots,
		true
	)
	MoonLook.add_deimos_camp_dressing(self, camp_at)
	console_click = _make_console()
	board_click = _make_board()
	board_click.hint = Shuttle.text("deimos_hint_board")
	cache_click = _make_cache()
	pod_click = _make_pod()
	console_click.clicked.connect(_on_console)
	board_click.clicked.connect(_on_board)
	cache_click.clicked.connect(_on_cache)
	pod_click.inspected.connect(_toast)
	GameState.deimos_cache_changed.connect(_refresh_cache)
	GameState.quests_changed.connect(_refresh_cache)
	_refresh_cache()
	# The expedition camp (Camp.MOON_SPOTS): the camp props show once a quest opens it.
	add_child(CampProps.new(DEIMOS))
	camp_click = _clickable(Clickable.new(), Camp.position(DEIMOS) + Vector3(0.0, 0.6, 0.0), Vector3(4.0, 1.4, 3.0), "", VERB_CAMP, _can_prompt_camp)
	camp_click.name = "CampClick"
	camp_click.clicked.connect(_on_camp)
	GameState.camps_changed.connect(_refresh_camp_hint)
	_refresh_camp_hint()
	deep_hatch_click = _make_deep_hatch()
	deep_hatch_click.clicked.connect(_on_deep_hatch)
	MoonProps.dress_deimos(self, Vector3(4.0, 0.0, -15.0), DEIMOS_SPOTS["Pod"], DEEP_HATCH_AT)
	if _cache_art != null:
		# Its straps fit the old crates and stay shut; only the shadow it carries is still drawn.
		CaveProps.undraw(get_node_or_null(^"CacheDress"))
	for node: Node3D in get_node("RegolithScatter").get_children():
		var mesh := (node if node is MeshInstance3D else node.get_child(0)) as MeshInstance3D
		if not StrayShelf.clear(mesh.transform * mesh.get_aabb()):
			node.free()
	_add_scatter()
	add_child(StrayShelf.new())
	stray_click = _clickable(Clickable.new(), StrayCases.AT + Vector3.UP * 1.65, Vector3(2.85, 3.35, 1.8),
		StrayCases.SIGN, "Open a stray case", _case_waiting)
	stray_click.rotation.y = PI / 4
	stray_click.clicked.connect(_open_case)
	# In front of the trolley, under the cases.
	add_child(_label(SIGN_CASES, StrayCases.AT + Basis(Vector3.UP, PI / 4) * Vector3(0.0, 0.45, 1.5)))
	jump = DeimosJump.add(self)


func _nearby_pick() -> Clickable:
	var pick := super()
	return pick if pick != null or jump == null else jump.pick()


func _by_cases() -> bool:
	return not _busy and not _leaving and not _entering_deep and _has_trip() and StrayCases.near(walker.global_position) \
		and GameState.local_player_id not in CoopBeds.in_bed and not CoopWalkers.is_riding(GameState.local_player_id)


func _opened_today() -> int:
	return StrayCases.mask(GameState.stray_cases.get("players", {}).get(GameState.local_player_id, {}), GameClock.get_day_index())


func _case_waiting() -> bool:
	return _by_cases() and _opened_today() != 3


## The trolley answers the interact key: nothing else is pointed at, the keys are free and no animal's game is on.
func _case_in_reach() -> bool:
	return stray_click != null and _playing_animal() == null and Clickable.hovered in [null, stray_click] and not RoverController.input_blocked \
		and not PlaytestNotes.is_typing() and _case_waiting()


func _open_case() -> void:
	if QuestsUI.other_panel_open(get_tree()):
		return
	if not _by_cases():
		_toast("Stand beside the luggage trolley.")
		return
	var mask := _opened_today()
	if mask == 3:
		_toast("Both cases are open. Thanks for helping!")
		return
	var page := StrayCaseUI.new()
	page.which = mask & 1
	page.both = mask == 0
	add_child(page)


func _update_verb_prompt(pick: Clickable) -> void:
	super(stray_click if pick == null and _case_in_reach() else pick)


func _unhandled_input(event: InputEvent) -> void:
	# As the words on the screen have it: what stands nearer, such as the raccoon, goes before the cases.
	if not _from_pad(event) and event.is_action_pressed(&"interact") and _pad_pointer.active_selection() == null and _case_in_reach() \
			and _key_pick() in [null, stray_click] and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		_open_case()
		return
	super(event)


func _only_pick() -> Clickable:
	return camp_click if _hint_asleep else super()


func _prop_family() -> StringName:
	return &"deimos"


func _prop_hub() -> StringName:
	return &"deimos"


func _build_walker() -> void:
	super()
	if arrive_at_deep_hatch:
		arrive_at_deep_hatch = false
		walker.position = DEEP_HATCH_AT + DEEP_HATCH_ARRIVE_OFFSET


func _make_deep_hatch() -> Clickable:
	var at: Vector3 = DEEP_HATCH_AT
	add_child(_part("DeepHatchPlate", at + Vector3(0.0, 0.06, 0.0), Vector3(2.4, 0.12, 2.4), MoonLook.HATCH_RIM))
	add_child(_part("DeepHatchLid", at + Vector3(0.0, 0.14, 0.0), Vector3(2.0, 0.06, 2.0), MoonLook.DEIMOS_CRATER))
	add_child(_drum("DeepHatchCollar", at + Vector3(0.0, 0.10, 0.0), 0.72, 0.12, MoonLook.DEIMOS_HAB_SKIRT, 12))
	add_child(_label("DEEP STORES", at + Vector3(0.0, 0.95, 0.0)))
	var click: Clickable = _clickable(Clickable.new(), at + Vector3(0.0, 0.35, 0.0), Vector3(2.6, 0.9, 2.6), DeimosDepth.HUB_HATCH_HINT, VERB_DOWN,
		func() -> bool: return not _busy and not _entering_deep and _near_deep_hatch() and GameState.lab_gate_open(DeimosDepth.DEEP_GATE))
	click.name = "DeepHatch"
	return click


func _near_deep_hatch() -> bool:
	var offset: Vector3 = walker.global_position - DEEP_HATCH_AT
	return Vector2(offset.x, offset.z).length() <= REACH_M


func _on_deep_hatch() -> void:
	if _leaving or _entering_deep:
		return
	if not _near_deep_hatch():
		_toast(Shuttle.text("hub_too_far"))
		return
	_entering_deep = true
	var problem: String = await FarmCommands.request(&"enter_deimos_deep")
	_entering_deep = false
	if not is_inside_tree() or _leaving:
		# Left another way while the host answered: take back the deck flag it set.
		if problem == "":
			FarmCommands.request(&"leave_deimos_deep")
		return
	if problem != "":
		_toast("WAY DOWN: " + problem)
		return
	_leaving = true
	if change_scene.is_valid():
		change_scene.call(DeimosDeep.SCENE_PATH)
	else:
		SceneSwitcher.go_to(DeimosDeep.SCENE_PATH)


## Whether the local player was in bed when the hint was last worded.
var _hint_asleep: bool = false


## The hint is worded again when the camp opens or shuts (camps_changed) and when the local
## player's bed changes (watched here, as CoopBeds has no signal for it): no data lookup
## on the frames between.
func _process(delta: float) -> void:
	if CoopBeds.in_bed.has(GameState.local_player_id) != _hint_asleep:
		_refresh_camp_hint()
	if GameClock.get_day_index() != _cache_day:
		_refresh_cache()
	super(delta)


## The camp's hover hint: said only once the camp is open (while it is shut the spot is
## bare floor), and "get up" while the local player is in bed.
func _refresh_camp_hint() -> void:
	if camp_click == null:
		return
	_hint_asleep = CoopBeds.in_bed.has(GameState.local_player_id)
	if not GameState.camps_open.has(DEIMOS):
		camp_click.verb = VERB_CAMP
		camp_click.hint = Shuttle.text("camp_shut_hint")
	else:
		camp_click.verb = VERB_GET_UP if _hint_asleep else VERB_SLEEP
		camp_click.hint = Shuttle.text("camp_hint_up" if _hint_asleep else "camp_hint")


## A click on the camp: turn in for the night, or get up. The host cannot know where a
## moon walker stands, so the walker's reach is checked here, as the console's is. The
## host decides the rest (an expedition, an open camp, a night's supplies).
func _on_camp() -> void:
	if _busy or not GameState.camps_open.has(DEIMOS):
		return
	if not Camp.near(DEIMOS, walker.global_position):
		_toast(Shuttle.text("camp_far_text"))
		return
	var asleep: bool = CoopBeds.in_bed.has(GameState.local_player_id)
	_busy = true
	var problem: String = await FarmCommands.request(&"get_up" if asleep else &"go_to_bed", [])
	_busy = false
	if is_inside_tree():
		_toast(problem if problem != "" else Shuttle.text("camp_up_text" if asleep else "camp_in_text"))


## A cylinder drum of `radius` and `height` (`sides` round; solid stops the walker).
func _drum(part_name: String, at: Vector3, radius: float, height: float, colour: Color, sides: int, solid: bool = false) -> Node3D:
	var drum := MeshInstance3D.new()
	drum.name = part_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	drum.mesh = mesh
	drum.material_override = _flat(colour)
	drum.position = at
	if solid:
		var body := StaticBody3D.new()
		body.input_ray_pickable = false
		body.collision_layer = 1
		var shape := CollisionShape3D.new()
		var hull := CylinderShape3D.new()
		hull.radius = radius
		hull.height = height
		shape.shape = hull
		body.add_child(shape)
		drum.add_child(body)
	return drum


## The cache: ochre crates in a tidy stack with a small padlock, on a swept square.
## Has a shut look (padlock + flush lid) and an opened look (propped lid, warm liner,
## unlatched padlock on the deck); zero extra colliders, palette constants only.
func _make_cache() -> Inspectable:
	var at: Vector3 = DEIMOS_SPOTS["Cache"]
	var ochre: Color = MoonLook.DEIMOS_CACHE
	MoonProps.place(self, "CacheSwept", MoonProps.cache_mat(), at)
	add_child(_part("CrateA", at + Vector3(-0.7, 0.5, 0.0), Vector3(1.2, 1.0, 1.0), ochre, true))
	add_child(_part("CrateB", at + Vector3(0.7, 0.45, 0.2), Vector3(1.0, 0.9, 1.0), ochre.darkened(0.15), true))
	add_child(_part("CrateC", at + Vector3(0.65, 0.4, -0.85), Vector3(1.1, 0.8, 0.9), ochre.lightened(0.1)))
	_cache_padlock = _part("CachePadlock", at + Vector3(-0.7, 0.7, 0.55), Vector3(0.22, 0.28, 0.1), MoonLook.SCREEN_GLOW)
	add_child(_cache_padlock)
	_cache_lid_shut = _part("CacheLidShut", at + Vector3(-0.7, 1.04, 0.0), Vector3(1.26, 0.08, 1.06), ochre.lightened(0.1))
	add_child(_cache_lid_shut)
	_cache_open_group = Node3D.new()
	_cache_open_group.name = "CacheOpened"
	var lid_open: Node3D = _part("CacheLidOpen", at + Vector3(-0.7, 1.48, -0.82), Vector3(1.26, 0.08, 1.06), ochre.lightened(0.1))
	lid_open.rotation_degrees = Vector3(58.0, 0.0, 0.0)
	_cache_open_group.add_child(lid_open)
	_cache_open_group.add_child(_part("CacheWarmLiner", at + Vector3(-0.7, 0.98, 0.0), Vector3(1.06, 0.08, 0.86), MoonLook.WINDOW_GLOW))
	_cache_open_group.add_child(_part("CacheLatchOpen", at + Vector3(-0.9, 0.09, 0.85), Vector3(0.22, 0.1, 0.28), MoonLook.DARK_METAL))
	_cache_open_group.visible = false
	add_child(_cache_open_group)
	var trim: Node3D = MoonLook.add_cache_detail(self, at)
	for child: Node in trim.get_children():
		var part: Node3D = child as Node3D
		if part == null:
			continue
		if part.position.y > 1.5:
			part.position = Vector3(0.65, 0.72, -0.85)
		elif part.position.z > 0.4:
			_cache_trim_lock = part
	_cache_art = CaveProps.model("moon_cache")
	if _cache_art != null:
		# The boxes keep their names, colliders and shut or open state; the model is what is seen.
		var boxes: Array[Node] = [get_node("CrateA"), get_node("CrateB"), get_node("CrateC"), _cache_padlock, _cache_lid_shut]
		for old: Node in boxes + _cache_open_group.get_children() + trim.get_children():
			CaveProps.undraw(old)
		_cache_art.name = &"CacheArt"
		_cache_art.position = at
		add_child(_cache_art)
	var click: Inspectable = get_node("CacheSign") as Inspectable
	_clickable(click, at + Vector3(0.0, 0.9, 0.0), Vector3(3.2, 2.0, 2.4), "", VERB_LOOK, _can_prompt_cache)
	return click


func _can_prompt_cache() -> bool:
	return not _busy and _in_reach("Cache")


## Updates the cache's shut/opened look and hover hint for today's state and label.
func _refresh_cache() -> void:
	var day: int = GameClock.get_day_index()
	_cache_day = day
	var opened: bool = GameState.deimos_cache_opened_today()
	if _cache_padlock != null:
		_cache_padlock.visible = not opened
	if _cache_trim_lock != null:
		_cache_trim_lock.visible = not opened
	if _cache_lid_shut != null:
		_cache_lid_shut.visible = not opened
	if _cache_open_group != null:
		_cache_open_group.visible = opened
	CaveProps.set_state(_cache_art, float(opened))
	if cache_click == null:
		return
	cache_click.verb = VERB_OPEN if not opened and GameState.has_kestrel_proof(GameState.local_player_id) else VERB_LOOK
	var mislabeled: bool = GameState.is_deimos_cache_mislabeled(day)
	if opened:
		cache_click.hint = "Smuggler Cache (wrong label, opened today)" if mislabeled else "Smuggler Cache (opened today)"
	elif mislabeled:
		cache_click.hint = "Smuggler Cache — label says 'DRILL SPARES' (wrong label)"
	else:
		cache_click.hint = "Smuggler Cache"


## Clicking the smuggler cache asks the host to open it (open_cache). On a wrong-label
## day the refusal or notice notes the mislabeled stencil; opening still works.
func _on_cache() -> void:
	if _busy or not _near("Cache"):
		return
	var mislabeled: bool = GameState.is_deimos_cache_mislabeled()
	_busy = true
	var reply: String = await FarmCommands.request(&"open_cache", [])
	_busy = false
	if not is_inside_tree():
		return
	_refresh_cache()
	if reply != "":
		_toast(("Wrong label (marked 'DRILL SPARES'). " + reply) if mislabeled else reply)
	elif GameState.deimos_cache_opened_today():
		_toast(CACHE_OPENED_TEXT)


## The test pod: a pale capsule box with a fogged window, a warm glow at its foot.
func _make_pod() -> Inspectable:
	var at: Vector3 = DEIMOS_SPOTS["Pod"]
	add_child(_part("PodShell", at + Vector3(0.0, 0.8, 0.0), Vector3(1.6, 1.6, 2.6), MoonLook.CREAM, true))
	add_child(_part("PodGlass", at + Vector3(0.0, 1.0, 1.33), Vector3(1.0, 0.7, 0.08), MoonLook.POD_GLASS))
	add_child(_part("PodWarmth", at + Vector3(0.0, 0.1, 1.5), Vector3(1.2, 0.1, 0.5), MoonLook.WINDOW_GLOW))
	MoonLook.add_pod_detail(self, at)
	var click: Inspectable = get_node("PodSign") as Inspectable
	_clickable(click, at + Vector3(0.0, 0.9, 0.5), Vector3(2.4, 1.8, 3.4), "", VERB_LOOK)
	return click
