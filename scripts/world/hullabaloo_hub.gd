class_name HullabalooHub
extends PhobosHub
## Hullabaloo, landed on (slice 427): the town of Ta-Dah under what there is of its dome, the ring road,
## the rim outside, and Bunting Okafor-Lund, who has been waiting to tell somebody about it all.
##
## Booking, the way home, the trip's end and a guest following the host are as on the other moons
## (PhobosHub). Bunting is one of the farm's characters (GameState.npc_reach_problem lets one talk to them
## only up here). ReturnsMountain looks after the day's boxes and the Brag Shelf by the bench.
##
## The Brochure Field makes this one place look printed (ComicLook). It is this player's own picture:
## their "Brochure Style" setting picks it, and it is neither saved with the farm nor sent to anybody.

## The pad's own paint and number, and the hat Deimos lends it [PLACEHOLDER].
const PAD_LOOK := { "grit": HullabalooTown.GROUND_HIGH, "plates": Color("#1F7F78"), "marks": Color("#C62F78"), "number": 5, "hat": "deimos", "drifts": "a" }
## Where things stand, as (right, away) in the picture (HullabalooTown.spot).
const PAD_AT := Vector2(30.0, 0.0)
const ARRIVE_FLAT := Vector2(20.6, -0.4)
const BUNTING_AT := Vector2(14.4, -2.2)
const PLACES: Dictionary[String, Vector2] = {
	"Bench": Vector2(-13.0, -2.4), "Junk": Vector2(-8.25, -10.25), "FieldHouse": Vector2(4.6, 13.0), "Gantry": Vector2(0.0, 0.0),
	"Goat": Vector2(9.0, -11.0), "Homes": Vector2(-7.0, 9.6), "FreeA": Vector2(9.4, -23.0), "FreeB": Vector2(-5.5, 26.0),
	"FreeC": Vector2(-23.0, 1.5),
}
## From where each place is read when not from its middle, and how high its sign hangs, m.
const READ_AT: Dictionary[String, Vector2] = { "FieldHouse": Vector2(4.6, 8.8), "Bench": Vector2(-13.0, -3.8) }
const SIGN_UP: Dictionary[String, float] = { "Bench": 3.7, "Junk": 4.2, "FieldHouse": 6.1, "Gantry": 8.6, "Goat": 3.0 }
## Signs, the goat and Bunting are used from close by.
const NEAR_M: float = 5.5
const VIEW_M: float = 24.0
const SUN_DEG := Vector3(-48.0, 108.0, 0.0)
const FAR_M: float = 75.0
## How near one is when Bunting turns round, and when they cannot hold it in any more.
const LOOK_M: float = 9.0
const HAIL_M: float = 6.0
const BENCH_UI := "res://scripts/ui/curio_bench_ui.gd"

var mountain: ReturnsMountain
var _keyboard_target: Clickable
var bunting: NpcFigure
var bunting_click: Clickable
var place_clicks: Dictionary[String, Clickable] = {}
var look: ComicLook
var slam_card: SlamCard
var _stand: Node3D
var _hailed: bool = false
var _where: Dictionary[String, Vector3] = {}


func _moon() -> String:
	return Shuttle.HULLABALOO


func _title() -> String:
	return Shuttle.text("hullabaloo_hub_title")


func _spots() -> Dictionary[String, Vector3]:
	if _where.is_empty():
		_where = { "Console": HullabalooTown.spot(Vector2(20.4, -3.4)), "Board": HullabalooTown.spot(Vector2(13.6, 4.6)),
			"Arrive": HullabalooTown.spot(ARRIVE_FLAT), "Bunting": HullabalooTown.spot(BUNTING_AT) }
		for key: String in PLACES:
			_where[key] = HullabalooTown.spot(READ_AT.get(key, PLACES[key]))
	return _where


func _board_text() -> String:
	return "\n".join([_board_painted()] + _board_lines())


func _board_painted() -> String:
	return Shuttle.text("hullabaloo_board_notice")


func _news_key() -> String:
	return "hullabaloo_board_news"


func _console_label() -> String:
	return Hullabaloo.line("console")


func _console_hint() -> String:
	return Hullabaloo.line("console_hint")


# --- Build ----------------------------------------------------------------------

func _build_world() -> void:
	_build_sky()
	var town := HullabalooTown.build(self)
	var pad: Vector3 = HullabalooTown.spot(PAD_AT)
	MoonLook.add_lander_pad(self, pad, false, PAD_LOOK)
	shuttle = ShuttleModel.add(self, pad, MoonLook.PHOBOS_HULL, MoonLook.PHOBOS_WING)
	shuttle.suit(PAD_LOOK)
	console_click = _make_console()
	console_click.clicked.connect(_on_console)
	board_click = _make_board()
	board_click.hint = Shuttle.text("hullabaloo_hint_board")
	board_click.clicked.connect(_on_board)
	for key: String in PLACES:
		_build_place(key)
	mountain = ReturnsMountain.new()
	mountain.build(self, town)
	_build_bunting()


func _build_sky() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color("#F2C25B")
	paint.sky_horizon_color = Color("#FBE3AE")
	paint.ground_bottom_color = Color("#F2C25B")
	paint.ground_horizon_color = Color("#FBE3AE")
	env.sky.sky_material = paint
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#C9BEDD")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.name = "Sky"
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = SUN_DEG
	sun.light_energy = 1.25
	sun.shadow_enabled = CuteLook.enabled()
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = FAR_M
	sun.directional_shadow_fade_start = 1.0
	add_child(sun)


## A thing in town with something to say.
func _build_place(key: String) -> void:
	var said: Dictionary = Hullabaloo.place(key)
	if SIGN_UP.has(key):
		add_child(_label(str(said.get("sign", "")), HullabalooTown.spot(PLACES[key], SIGN_UP[key])))
	# Keep the sign's pick area above the cartons and the stall's beside the shelf.
	var size := Vector3(2.6, 2.4, 2.6)
	var at: Vector3 = _spots()[key] + Vector3.UP * 1.2
	if key == "Junk":
		at.y = 2.7
		size = Vector3(2.8, 3.2, 1.2)
	elif key == "Bench":
		at = HullabalooTown.spot(PLACES[key], 1.6)
		size = Vector3(3.4, 3.2, 1.4)
	var click: Clickable = _clickable(Clickable.new(), at, size, PlayerText.clean(str(said.get("hint", ""))),
		str(said.get("verb", VERB_READ)), _in_reach.bind(key))
	if key in ["Junk", "Bench"]:
		click.rotation_degrees.y = HullabalooTown.TURN_DEG
	click.name = key + "Click"
	click.clicked.connect(_on_place.bind(key))
	place_clicks[key] = click


func _build_bunting() -> void:
	_stand = Node3D.new()
	_stand.name = "Bunting"
	_stand.position = _spots()["Bunting"]
	_stand.rotation_degrees.y = HullabalooTown.TURN_DEG + 180.0
	add_child(_stand)
	bunting = NpcFigure.make(Hullabaloo.BUNTING)
	_stand.add_child(bunting)
	ClaimPatch.solid(_stand, Vector3(0.9, 2.2, 0.9))
	if CuteLook.enabled():
		CuteLook.add_blob_shadow(_stand, Vector2(0.75, 0.75))
	bunting_click = _clickable(Clickable.new(), _spots()["Bunting"] + Vector3.UP * 1.1, Vector3(1.8, 2.4, 1.8), Hullabaloo.line("talk_hint"),
		NpcTalk.verb(Hullabaloo.BUNTING), func() -> bool: return not _busy and _in_reach("Bunting"))
	bunting_click.name = "BuntingClick"
	bunting_click.clicked.connect(_on_bunting)
	GameState.npc_moods_changed.connect(_refresh_mood)
	_refresh_mood()


func _refresh_mood() -> void:
	bunting.set_mood(NpcTalk.mood_of(Hullabaloo.BUNTING))


func _build_walker() -> void:
	super()
	walker.edge_m = HullabalooTown.WALK_M
	walker.position = _spots()["Arrive"]
	camera.ortho_size_m = VIEW_M
	camera.size = VIEW_M
	camera.far = FAR_M
	camera.global_position = camera._desired_position()
	look = ComicLook.enter(camera, self)


## The words lie over bright ground here, so they get a dark edge.
func _build_hud() -> void:
	super()
	_verb_prompt.label_camera = camera
	_hint.offset_right = -16.0
	slam_card = SlamCard.new()
	$UI.add_child(slam_card)
	for words: Label in [_clock, _hint]:
		words.add_theme_constant_override(&"outline_size", 6)
		words.add_theme_color_override(&"font_outline_color", ScopeTheme.SHADOW)


func _process(delta: float) -> void:
	super(delta)
	if _leaving:
		return
	if _keyboard_target != null and _toast_left <= 0.0:
		_hint.text = _keyboard_target.hint
	var away_m: float = distance_to("Bunting")
	if away_m <= LOOK_M:
		ClaimPatch.turn_to(_stand, walker.global_position, delta)
	if away_m <= HAIL_M and not _hailed:
		_hailed = true
		slam_card.offer(DataManager.get_record(&"slam_cards", bunting.npc_id, "cards"))
		var sounds := get_node_or_null(^"PlaceSounds") as PlaceSounds
		if sounds != null:
			sounds.ask(&"horn")


# --- Use ------------------------------------------------------------------------

## With just the keyboard, walking up to a box selects it. Leave the mouse
## and the pad in charge when either is pointing at something.
func _keyboard_pick() -> Clickable:
	if Clickable.hovered != null:
		return Clickable.hovered
	var best: Clickable
	var near_m: float = NEAR_M
	for click: Clickable in _verb_checks:
		if not click.enabled or not click.is_visible_in_tree():
			continue
		var off: Vector3 = click.global_position - walker.global_position
		var away_m := Vector2(off.x, off.z).length()
		if away_m < near_m and _can_prompt(click):
			best = click
			near_m = away_m
	return best


func _update_verb_prompt(pick: Clickable) -> void:
	_keyboard_target = null
	if pick == null and not Controls.shown_pad() and not _pad_pointer.is_paused():
		_keyboard_target = _keyboard_pick()
		pick = _keyboard_target
	super(pick)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_action_pressed(&"interact") and not VerbPrompt.screen_held(get_tree()):
		if _pad_pointer.active_selection() == null:
			var pick := _keyboard_pick()
			if pick != null:
				get_viewport().set_input_as_handled()
				pick.activate()
				return
	super(event)


func _in_reach(part_name: String) -> bool:
	return distance_to(part_name) <= NEAR_M


func _on_place(key: String) -> void:
	if _leaving or _busy or not _near(key):
		return
	if key == "Junk":
		_toast(mountain.notice())
		return
	if key == "Bench" and ResourceLoader.exists(BENCH_UI):
		var screen := load(BENCH_UI) as GDScript
		if screen != null and screen.open_for(self):
			return
	_toast(PlayerText.clean(str(Hullabaloo.place(key).get("says", ""))))


func _on_bunting() -> void:
	if _busy or _leaving or not _near("Bunting"):
		return
	NpcTalk.talk(self, Hullabaloo.BUNTING)
