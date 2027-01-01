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
const FIZZ_AT := Vector2(-3.2, -8.5)
## On the open ground right of the bench: behind the counter the awning hid them.
const OTTO_AT := Vector2(-8.0, -2.0)
const PRU_AT := Vector2(6.9, 6.6)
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
const GRIP_NEAR_M: float = 1.8
const VIEW_M: float = 24.0
const SUN_DEG := Vector3(-48.0, 108.0, 0.0)
const FAR_M: float = 75.0
## How near one is when Bunting turns round, and when they cannot hold it in any more.
const LOOK_M: float = 9.0
const HAIL_M: float = 6.0

const Tall := preload("res://scripts/quest/footnote_quests.gd")
const ZipLine := preload("res://scripts/world/zip_line.gd")
## Fizz has told this visit about his ten customers.
var _fizz_boasted: bool = false
## Fizz brings up a waiting quest on every other talk, so that the rest of his talk can still be heard.
var _fizz_asked: String = ""  ## The quest he offered last time, or "" if you just chatted.
var _heard_stops: Dictionary[String, bool] = {}
var zip_line := ZipLine.new()
var survey := FizzStand.new()
var goat_boards: GoatBoards
var weigh_plank := WeighPlank.new()
var big_loud: BigLoud
var loud_clicks: Dictionary[String, Clickable] = {}
var mountain: ReturnsMountain
var _keyboard_target: Clickable
var bunting: NpcFigure
var bunting_click: Clickable
var people: Dictionary[String, NpcFigure] = {}
var person_clicks: Dictionary[String, Clickable] = {}
var place_clicks: Dictionary[String, Clickable] = {}
var look: ComicLook
var window: FieldHouse
var _honest := false
var slam_card: SlamCard
var _stand: Node3D
var _poses: Dictionary[String, Dictionary] = {}
var _bodies: Dictionary[String, StaticBody3D] = {}
var _last_days: float = -1.0
var _stands: Dictionary[String, Node3D] = {}
var _spot_names: Dictionary[String, String] = {}
var _hailed_people: Dictionary[String, bool] = {}
var _where: Dictionary[String, Vector3] = {}
## The day's top hats, and the shelf for what was under them.
var drift: TopHatField


func _moon() -> String:
	return Shuttle.HULLABALOO


## Hullabaloo takes only the console of the moons' new props (MoonProps.PIECES).
func _prop_hub() -> StringName:
	return &"hullabaloo"


func _title() -> String:
	return Shuttle.text("hullabaloo_hub_title")


func _spots() -> Dictionary[String, Vector3]:
	if _where.is_empty():
		_where = { "Console": HullabalooTown.spot(Vector2(20.4, -3.4)), "Board": HullabalooTown.spot(Vector2(13.6, 4.6)),
			"Arrive": HullabalooTown.spot(ARRIVE_FLAT), "Bunting": HullabalooTown.spot(BUNTING_AT),
			"Pru": HullabalooTown.spot(PRU_AT), "Fizz": HullabalooTown.spot(FIZZ_AT), "Otto": HullabalooTown.spot(OTTO_AT),
			"BigLoud": HullabalooTown.spot(BigLoud.spot_at(BigLoud.STAND_DEG)),
			"LoudNear": HullabalooTown.spot(BigLoud.near_mark()), "LoudFar": HullabalooTown.spot(BigLoud.far_mark()) }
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
	window = town.window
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
	_build_person(Hullabaloo.BUNTING, "Bunting", Hullabaloo.line("talk_hint"))
	_build_person(Hullabaloo.FIZZ, "Fizz", Hullabaloo.line("fizz_hint"))
	_build_person(Hullabaloo.OTTO, "Otto", Hullabaloo.line("otto_hint"))
	_build_person(Hullabaloo.PRU, "Pru", Hullabaloo.line("pru_hint"))
	_stand = _stands[Hullabaloo.BUNTING]
	bunting = people[Hullabaloo.BUNTING]
	bunting_click = person_clicks[Hullabaloo.BUNTING]
	GameState.npc_moods_changed.connect(_refresh_mood)
	_refresh_mood()
	_build_big_loud()
	_field_click("Pole", Footnotes.POLE, Vector3(1.2, 1.6, 1.2))
	_field_click("Tip", Tall.TIP, Vector3(1.7, 0.6, 1.7))
	_field_click("Tower", Footnotes.TOWER, Vector3(3.6, 11, 3.6))
	_field_click("Grip", Footnotes.LAUNCH, Vector3(1.6, 2.6, 1.6))
	zip_line.build(self, town)
	goat_boards = GoatBoards.build(self, town)
	survey.build(self, town)
	weigh_plank.build(self, town)
	_spots()["LampCrate"] = HullabalooTown.spot(Lamps.AT)
	var box := _clickable(Clickable.new(), HullabalooTown.spot(Lamps.AT, 0.52), Vector3(1.3, 1.04, 0.95),
		Lamps.VERB, Lamps.VERB, can_mend)
	box.name = "LampCrateClick"
	box.rotation_degrees.y = HullabalooTown.TURN_DEG
	box.clicked.connect(_mend)
	_spots()["Chimes"] = HullabalooTown.spot(Chimes.AT)
	chime_click = _clickable(Clickable.new(), _spots().Chimes + Vector3.UP, Vector3(2.36, 2, 0.9),
		Chimes.VERB, Chimes.VERB, _offer_chimes)
	chime_click.name = "ChimeClick"
	chime_click.rotation_degrees.y = HullabalooTown.TURN_DEG
	chime_click.clicked.connect(_play)
	GameState.farm_loaded.connect(func() -> void: concert = null)
	drift = TopHatField.new(self)
	drift.settle()
	drift.scatter()

const Chimes := preload("res://scripts/world/play_it_back.gd")
const Music := preload("res://scripts/ui/chime_panel.gd")
var chime_click: Clickable
var concert: Music.Concert

func by_chimes() -> bool:
	return not _busy and not _leaving and not zip_line.riding and not CoopWalkers.is_riding(GameState.local_player_id) \
		and not SceneSwitcher.swap_pending() and _has_trip() and GameState.place_of(GameState.local_player_id) == Shuttle.HULLABALOO \
		and GameState.depth_of(GameState.local_player_id) == 0 and walker.global_position.distance_to(_spots().Chimes) <= Chimes.REACH

func _offer_chimes() -> bool:
	return not RoverController.input_blocked and not PlaytestNotes.is_typing() and by_chimes()

func _play() -> void:
	if not _offer_chimes() or QuestsUI.other_panel_open(get_tree()):
		return
	if concert == null or concert.day != GameClock.get_day_index():
		concert = Music.Concert.new()
	add_child(Music.new())


const Lamps := preload("res://scripts/world/lamp_strings.gd")
const Repair := preload("res://scripts/ui/lamp_repair.gd")

func can_mend() -> bool:
	return not _busy and not _leaving and not zip_line.riding and not CoopWalkers.is_riding(GameState.local_player_id) \
		and GameState.place_of(GameState.local_player_id) == Shuttle.HULLABALOO and _has_trip() \
		and walker.global_position.distance_to(_spots().LampCrate) <= Lamps.REACH

func _mend() -> void:
	if not can_mend() or QuestsUI.other_panel_open(get_tree()):
		return
	var mask := Lamps.today(GameState.lamp_strings, GameState.local_player_id, GameClock.get_day_index())
	var daily: int = Lamps.daily(GameState, GameState.local_player_id)
	for i: int in daily:
		if not mask & (1 << i):
			var page := Repair.new()
			page.slot = i
			add_child(page)
			return
	_toast("All three mended. Even the knots look tidy." if daily == Lamps.DAILY else "All %d mended. Even the knots look tidy." % daily)


func _field_click(key: String, at: Vector2, size: Vector3) -> void:
	_spots()[key] = HullabalooTown.spot(at)
	var click: Clickable = _clickable(Clickable.new(), _spots()[key] + Vector3.UP * size.y / 2, size,
		Tall.line(key), Tall.line(key), _in_reach.bind(key))
	click.rotation_degrees.y = SUN_DEG.y - 90 if key == "Tower" else HullabalooTown.TURN_DEG
	click.name = key + "Click"
	click.clicked.connect(_use_field.bind(key))


func _use_field(key: String) -> void:
	if _busy or _leaving or not _near(key):
		return
	var row: Dictionary = GameState.side_state[Tall.ID]
	if key == "Grip":
		zip_line.start()
	elif not GameState.quest_state.has(Tall.ID) or row.stage == "":
		_toast(Tall.line("idle"))
	elif key == "Tower":
		SideCardUI.open_for(self, Tall.ID, Tall.card)
	elif row.stage == "asked":
		_take_reading(&"side_read", 1 if key == "Pole" else 2)
	elif key == "Tip" and row.stage == "solved":
		_take_reading(&"side_read", 3)
	else:
		_toast(Tall.reading(GameState, 1 if key == "Pole" else 2))


func _take_reading(action: StringName, arg: Variant) -> void:
	_busy = true
	var reply: Variant = await FarmCommands.request(action, [Tall.ID, arg])
	_busy = false
	if is_inside_tree():
		_toast(WellUI.said_by(reply))


func _go_home() -> void:
	zip_line.land()
	super()


func _build_big_loud() -> void:
	big_loud = BigLoud.new()
	big_loud.process_priority = process_priority - 1
	add_child(big_loud)
	_add_loud_click("BigLoud", Vector3(3.6, 7.0, 1.8), 4.5, LoudCase.line("hint"))
	for part: String in ["LoudNear", "LoudFar"]:
		_add_loud_click(part, Vector3(1.4, 0.8, 1.4), 0.4, LoudCase.line("mark_hint"))
	_follow_big_loud()


func _add_loud_click(part: String, size: Vector3, up: float, hint_text: String) -> void:
	var click: Clickable = _clickable(Clickable.new(), _spots()[part] + Vector3.UP * up, size, hint_text,
		LoudCase.line("verb"), func() -> bool: return not _busy and distance_to(part) <= _loud_reach(part))
	click.name = part + "Click"
	click.clicked.connect(_on_loud.bind(part))
	loud_clicks[part] = click


func _loud_reach(part: String) -> float:
	return NEAR_M if part == "BigLoud" else BigLoud.MARK_M


## Its click box and spot go where it goes; the marks are only there for the duel.
func _follow_big_loud() -> void:
	_spots()["BigLoud"] = big_loud.position
	var click: Clickable = loud_clicks["BigLoud"]
	var up: float = BigLoud.height_m(LoudCase.stage(GameState.hullabaloo_state)) * 0.56
	click.position = big_loud.position + Vector3.UP * up
	click.rotation.y = big_loud.rotation.y
	click.scale = Vector3.ONE * (up / 4.5)
	click.verb = LoudCase.line("verb" if LoudCase.open(GameState) and GameState.loud_stage != "shrunk" else "verb_listen")
	var marked: bool = LoudCase.standing(LoudCase.stage(GameState.hullabaloo_state))
	for part: String in ["LoudNear", "LoudFar"]:
		loud_clicks[part].enabled = marked
		loud_clicks[part].visible = marked


func _on_loud(part: String) -> void:
	if _leaving or _busy or not loud_clicks[part].enabled:
		return
	if distance_to(part) > _loud_reach(part):
		_toast(Shuttle.text("hub_too_far"))
		return
	# The reading is taken where one stands, whatever was clicked.
	var stands: StringName = DuelUI.BY_BIG_LOUD
	if distance_to("LoudNear") <= BigLoud.MARK_M:
		stands = DuelUI.NEAR_MARK
	elif distance_to("LoudFar") <= BigLoud.MARK_M:
		stands = DuelUI.FAR_MARK
	if not DuelUI.open_for(self, stands):
		_toast(LoudCase.line("loud_" + LoudCase.stage(GameState.hullabaloo_state)))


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
	sun.shadow_enabled = true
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
	if key == "FieldHouse":
		click.verb = PlayerText.clean(KnobCase.line("verb"))
		click.hint = PlayerText.clean(KnobCase.line("window"))
	if key in ["Junk", "Bench", "FieldHouse"]:
		click.rotation_degrees.y = HullabalooTown.TURN_DEG
	click.name = key + "Click"
	click.clicked.connect(_on_place.bind(key))
	place_clicks[key] = click


func _build_person(npc_id: String, spot_name: String, hint_text: String) -> void:
	var stand := Node3D.new()
	stand.name = spot_name
	stand.position = _spots()[spot_name]
	stand.rotation_degrees.y = HullabalooTown.TURN_DEG + 180.0
	add_child(stand)
	_stands[npc_id] = stand
	_spot_names[npc_id] = spot_name
	var figure := NpcFigure.make(npc_id)
	stand.add_child(figure)
	people[npc_id] = figure
	_poses[npc_id] = {}
	_bodies[npc_id] = ClaimPatch.solid(stand, Vector3(0.9, 2.2, 0.9))
	# A corner of the box must not swing into someone as the figure turns.
	_bodies[npc_id].top_level = true
	_bodies[npc_id].collision_layer = 0
	CuteLook.add_blob_shadow(stand, Vector2(0.75, 0.75))
	var click := _clickable(Clickable.new(), _spots()[spot_name] + Vector3.UP * 1.1, Vector3(1.8, 2.4, 1.8), PlayerText.clean(hint_text),
		NpcTalk.verb(npc_id), func() -> bool: return not _busy and _in_reach(spot_name))
	click.name = spot_name + "Click"
	click.clicked.connect(_on_person.bind(npc_id, spot_name))
	person_clicks[npc_id] = click


func _refresh_mood() -> void:
	for npc_id: String in people:
		people[npc_id].set_mood(NpcTalk.mood_of(npc_id))


func _build_walker() -> void:
	super()
	walker.hold = HullabalooTown.hold
	walker.position = _spots()["Arrive"]
	_follow_people(0.0)
	camera.ortho_size_m = VIEW_M
	camera.size = VIEW_M
	camera.far = FAR_M
	camera.global_position = camera._desired_position()
	look = ComicLook.enter(camera, self)


## Read the displayed clock on both host and guest, including jumps and
## arrivals. Only a transition starts a tween. Never replay it on entry.
func _field(state: Dictionary, days: float, arriving: bool = false) -> void:
	var plain := KnobCase.honest(state, days)
	if plain != _honest:
		_honest = plain
		look.set_amount(0.0 if plain else 1.0, 0.0 if arriving else KnobCase.num("fade_seconds"))
		if plain:
			_toast(PlayerText.clean(KnobCase.line("pru_hour") + "  " + KnobCase.line("otto_hour")))
	window.refresh(state, days, plain)


## The words lie over bright ground here, so they get a dark edge.
func _build_hud() -> void:
	super()
	_verb_prompt.label_camera = camera
	_hint.offset_right = -16.0
	slam_card = SlamCard.new()
	$UI.add_child(slam_card)
	_field(GameState.hullabaloo_state, GameClock.elapsed_days, true)
	for words: Label in [_clock, _hint]:
		words.add_theme_constant_override(&"outline_size", 6)
		words.add_theme_color_override(&"font_outline_color", ScopeTheme.SHADOW)


func _follow_people(delta: float) -> void:
	var days := GameClock.elapsed_days
	var jump := _last_days < 0.0 or days < _last_days or (days - _last_days) * GameClock.seconds_per_day > delta + 0.1
	var reduced := GameSettings.reduced_effects()
	for id: String in people:
		var pose: Dictionary = _poses[id]
		if days != _last_days or pose.is_empty():
			TownRounds.pose(id, days, pose)
		var stand: Node3D = _stands[id]
		var body: StaticBody3D = _bodies[id]
		var spot_name: String = _spot_names[id]
		var at := HullabalooTown.spot(pose.at)
		var moved := stand.position != at or body.position != at
		if moved:
			_where[spot_name] = at
			stand.position = at
			body.position = at
			person_clicks[id].position = at + Vector3.UP * 1.1
		people[id].speed_mps = TownRounds.SPEED_MPS if pose.walking and not reduced else 0.0
		var away := distance_to(spot_name)
		# Wait for this machine's walker to leave before making a new stop solid.
		if pose.walking or moved or body.collision_layer == 0:
			body.collision_layer = 1 if not pose.walking and away >= 1.0 else 0
		var turn := deg_to_rad(pose.deg - 90.0 + HullabalooTown.TURN_DEG)
		if not pose.walking and away <= LOOK_M and away > 0.1:
			var offset := walker.global_position - at
			turn = atan2(-offset.x, -offset.z)
		stand.rotation.y = turn if jump else lerp_angle(stand.rotation.y, turn, 1.0 - exp(-ClaimPatch.TURN_RATE * delta))
	_last_days = days


func _process(delta: float) -> void:
	# The verb label is placed by the parent from this frame's click box.
	if not _leaving:
		_follow_people(delta)
	super(delta)
	if _leaving:
		return
	_field(GameState.hullabaloo_state, GameClock.elapsed_days)
	if _keyboard_target != null and _toast_left <= 0.0:
		_hint.text = _keyboard_target.hint
	_follow_big_loud()
	# Seen from the camera the tower stands before the grip: next to the grip, its card gives way.
	(get_node("TowerClick") as Clickable).enabled = distance_to("Grip") > GRIP_NEAR_M
	if distance_to("BigLoud") <= HAIL_M and not _hailed_people.get(BigLoud.CARD_ID, false):
		slam_card.offer(DataManager.get_record(&"slam_cards", BigLoud.CARD_ID, "cards"))
		if GameSettings.seen_slam_cards(GameState.local_player_id).has(BigLoud.CARD_ID):
			_hailed_people[BigLoud.CARD_ID] = true
	for npc_id: String in people:
		var spot_name: String = _spot_names[npc_id]
		var away_m: float = distance_to(spot_name)
		if away_m <= HAIL_M and not _hailed_people.get(npc_id, false):
			slam_card.offer(DataManager.get_record(&"slam_cards", npc_id, "cards"))
			# Only a card that took the screen (or was met before) counts as hailed.
			if GameSettings.seen_slam_cards(GameState.local_player_id).has(npc_id):
				_hailed_people[npc_id] = true
				if npc_id == Hullabaloo.BUNTING:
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


## A hat, unless somebody or something else is nearer.
func _nearby_pick() -> Clickable:
	var pick := super()
	if pick != null or drift == null:
		return pick
	var find := drift.pick()
	return find if find != null and _keyboard_pick() == find else null


func _update_verb_prompt(pick: Clickable) -> void:
	_keyboard_target = null
	if pick == null and not Controls.shown_pad() and not _pad_pointer.is_paused():
		_keyboard_target = _keyboard_pick()
		pick = _keyboard_target
	# Keep the verb above the headline and the two rows of counters.
	if pick == chime_click and pick != null and _can_prompt(pick):
		_verb_prompt.point_at(camera.unproject_position(_spots().Chimes + Vector3.UP * 6.5), pick.verb)
		return
	if survey.tops.has(pick) and _can_prompt(pick):
		_verb_prompt.point_at(camera.unproject_position(survey.tops[pick]), pick.verb)
		return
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
	# The grip hangs next to the tower: keep it from taking the tower card's prompt.
	return not zip_line.riding and distance_to(part_name) <= (GRIP_NEAR_M if part_name == "Grip" else NEAR_M)


func _on_place(key: String) -> void:
	if _leaving or _busy or not _near(key):
		return
	if key == "Goat" and goat_boards.goat.transform != goat_boards.pen:
		_toast(GoatPrint.line("away"))
		return
	if key == "Goat" and weigh_plank.weighing():
		_toast(WeighGoatQuest.line("away"))
		return
	if key == "Junk":
		_toast(mountain.notice())
		return
	if key == "FieldHouse" and DialUI.open_for(self):
		return
	if key == "Bench" and CurioBenchUI.open_for(self):
		return
	_toast(PlayerText.clean(str(Hullabaloo.place(key).get("says", ""))))


func _on_person(npc_id: String, spot_name: String) -> void:
	if _busy or _leaving or not _near(spot_name):
		return
	if npc_id == Hullabaloo.FIZZ and not _has_story(npc_id):
		var glow: bool = GlowQuest.offered(GameState) and GameState.side_state[GlowQuest.ID].stage == ""
		var warmer: bool = WarmerQuest.wants_talk(GameState)
		if (glow or warmer) and QuestsUI.other_panel_open(get_tree()):
			return
		var offer: String = GlowQuest.ID if glow else (WarmerQuest.ID if warmer else "")
		_fizz_asked = "" if offer == _fizz_asked else offer
		if _fizz_asked != "":
			if glow:
				GlowQuest.open(self, false)
			else:
				SideCardUI.open_for(self, WarmerQuest.ID, WarmerQuest.card.bind(true))
			return
	if GameState.quest_state.has(Tall.ID) and HullabalooCase.conversation(GameState.hullabaloo_state).speaker != npc_id:
		var row: Dictionary = GameState.side_state[Tall.ID]
		if npc_id == Hullabaloo.BUNTING and row.stage == "":
			_take_reading(&"side_step", "talk")
			return
		if npc_id == Hullabaloo.OTTO and row.stage == "asked" and (row.found & 1) == 0:
			_take_reading(&"side_read", 0)
			return
	if npc_id == Hullabaloo.PRU and GameState.quest_state.has(GoatPrint.ID) and GameState.side_state[GoatPrint.ID].stage == "" \
			and KnobCase.stage(GameState.hullabaloo_state) == "chosen" and not QuestEngine.is_done(GameState, GoatPrint.ID):
		if zip_line.riding or QuestsUI.other_panel_open(get_tree()):
			return
		_busy = true
		var reply: Variant = await FarmCommands.request(&"side_step", [GoatPrint.ID, "talk"])
		_busy = false
		if is_inside_tree() and not _leaving:
			_toast(WellUI.said_by(reply))
		return
	if survey.visible and HullabalooCase.conversation(GameState.hullabaloo_state).speaker != npc_id \
			and not zip_line.riding and not QuestsUI.other_panel_open(get_tree()):
		var stage: String = GameState.side_state[FizzSurvey.ID].stage
		if npc_id == Hullabaloo.OTTO and stage == "":
			_busy = true
			var answer: Variant = await FarmCommands.request(&"side_step", [FizzSurvey.ID, "talk"])
			_busy = false
			if is_inside_tree() and not _leaving:
				_toast(WellUI.said_by(answer))
			return
		# Once per visit, right after Otto's offer; every other talk is the usual conversation.
		if npc_id == Hullabaloo.FIZZ and stage == "asked" and not _fizz_boasted:
			_fizz_boasted = true
			_toast(FizzSurvey.line("fizz"))
			return
	var stop: String = _poses[npc_id].stop
	if stop != "" and stop != "home" and not _heard_stops.has(stop) and not _has_story(npc_id):
		for row: Dictionary in TownRounds.stops(npc_id):
			if row.id == stop:
				_heard_stops[stop] = true
				_toast(row.line)
				return
	NpcTalk.talk(self, npc_id)


## Like ConversationUI, leave room for small talk after a story ends.
func _has_story(id: String) -> bool:
	var state := GameState.hullabaloo_state
	var who := GameState.local_player_id
	if HullabalooCase.conversation(state).speaker == id:
		return true
	if HullabalooCase.stage(state) not in ["", "shelved"] and HullabalooCase.talk_line(state, id) != "":
		return true
	if LoudCase.open(GameState) and (LoudCase.talk_line(state, id) != "" or (id == Hullabaloo.OTTO and LoudCase.stage(state) == "")):
		return true
	if KnobCase.open(GameState) and not QuestEngine.is_done(GameState, KnobCase.QUEST_ID, who) and KnobCase.talk_line(state, id) != "":
		return true
	return NpcMoods.errand_line(GameState, id, who) != "" or not GameState.npc_mood_quest(id, GameState.local_player_id).is_empty()
