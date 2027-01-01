class_name MoonHub
extends BeltHub
## Frostline Base shares the long-haul dock, camp, board and recovery console.
## All shelter geometry, colors and text are [PLACEHOLDER].

const SHELTER_AT := Vector3(10.0, 0.0, -12.0)
const SHELTER_HALF := Vector2(2.5, 2.0)
const ICE := Color(0.67, 0.81, 0.88)
const ICE_PLATE := Color(0.39, 0.57, 0.66)

const VERB_CHECK_DOSE: String = "Check dose" # [PLACEHOLDER]
const SIGN_ICE: String = "ICE HATCH" # [PLACEHOLDER]

## The shelf with one of everything found in the ice bubbles here (slice 1052) [PLACEHOLDER].
const SHELF_AT := Vector3(17.0, 0.0, -8.0)
## How far the middle of a bubble keeps from the trail [PLACEHOLDER].
const TRAIL_CLEAR_M: float = 1.3

var shelter_click: Clickable
var clock_click: Clickable
var lamp_click: Clickable
var ice_click: Clickable
var bucket_click: Clickable
var pea_click: Clickable
var _hatch_timed_out: bool = false


func _moon() -> String:
	return Shuttle.OUTER_MOONS


## Frostline Base takes only some of the belt's new props (MoonProps.PIECES); its shop, hatch and shelter are
## its own (FrostlineProps).
func _prop_hub() -> StringName:
	return &"frostline"


func _title() -> String:
	return Shuttle.text("moon_hub_title")


func _board_painted() -> String:
	return Shuttle.text("moon_board_notice")


func _news_key() -> String:
	return "moon_board_news"


func _ground() -> StringName:
	return MoonGround.ICE


func _deck_color() -> Color:
	return ICE


func _plate_color() -> Color:
	return ICE_PLATE


func _pad_look() -> Dictionary:
	return MoonLook.FROST_PAD


func _dress_own_props() -> void:
	FrostlineProps.dress(self, BELT_SPOTS["Shop"], BELT_SPOTS["Hatch"], SHELTER_AT, _spots()["Board"])
	clock_click = FrostlineClock.dress(self, _clock_in_reach)
	var lamps := FrostlineLamps.new()
	lamps.name = "PathLamps"
	add_child(lamps)
	var at := GlowQuest.AT + Vector3.UP * 0.75
	add_child(_label("PATH LAMPS", GlowQuest.AT + Vector3.UP * 2.2))
	var verb := GlowQuest.line("inspect")
	lamp_click = _clickable(Clickable.new(), at, Vector3(2.9, 1.6, 1.4), verb, verb, _near_lamps)
	lamp_click.rotation_degrees.y = 34
	(lamp_click.get_child(0) as CollisionShape3D).position.x = 0.55
	lamp_click.clicked.connect(func() -> void:
		if not _near_lamps():
			_toast(GlowQuest.line("near"))
		elif GameState.side_state[GlowQuest.ID].stage == "":
			_toast(GlowQuest.line("printed"))
		else:
			GlowQuest.open(self, true))
	var map := preload("res://scripts/world/ice_map.gd").new()
	add_child(map)
	add_child(_label("PIM'S FLAG", map.position + Vector3.UP * 4.65))
	var check := IceEchoQuest.line("inspect")
	ice_click = _clickable(Clickable.new(), map.position + Vector3.UP * 1.45, Vector3(5.2, 3, 2.5), check, check, _near_ice)
	ice_click.rotation = map.rotation
	ice_click.clicked.connect(func() -> void:
		if not _near_ice():
			_toast(IceEchoQuest.line("near"))
		elif GameState.side_state[IceEchoQuest.ID].stage == "":
			_toast(IceEchoQuest.line("idle_ask" if IceEchoQuest.can_ask(GameState) else "idle"))
		else:
			IceEchoQuest.open(self, true))
	add_child(map.bucket())
	add_child(_label("PIM'S BUCKET", IceEchoQuest.bucket() + Vector3.UP * 2.6))
	bucket_click = _clickable(Clickable.new(), IceEchoQuest.bucket() + Vector3.UP * 0.7, Vector3(3, 1.8, 2.2), check, check, _near_bucket)
	bucket_click.rotation = map.rotation
	bucket_click.clicked.connect(func() -> void:
		if not _near_bucket():
			_toast(IceEchoQuest.line("go"))
		elif GameState.side_state[IceEchoQuest.ID].stage in IceEchoQuest.TALKS:
			IceEchoQuest.open(self, true, true)
		else:
			_toast(IceEchoQuest.line("bucket")))
	add_child(preload("res://scripts/world/pea_lamp.gd").new())
	var stand := PeaLampQuest.stop()
	add_child(_label("PLANT LAMPS", stand + Vector3.UP * 3.85))
	var look := PeaLampQuest.line("verb")
	pea_click = _clickable(Clickable.new(), stand + Vector3.UP * 1.6, Vector3(3.2, 3.2, 1.4), look, look, _near_pea)
	pea_click.rotation_degrees.y = 45
	pea_click.clicked.connect(func() -> void:
		if not _near_pea():
			_toast(PeaLampQuest.line("near"))
		elif GameState.side_state[PeaLampQuest.ID].stage == "":
			_toast(PeaLampQuest.line("idle"))
		else:
			SideCardUI.open_for(self, PeaLampQuest.ID, PeaLampQuest.card))


func _small_finds() -> DriftField:
	return IceBubbleField.new(self, _moon(), SHELF_AT)


## A bubble grows out of the reach of everything else with a key: what each thing needs, and a bubble's own reach. The
## clock reads from REACH_M away, so there is none near it and none behind it, where the way there would pass it.
func _standing() -> Array[Vector3]:
	var full := super()
	var keep := func(at: Vector3, away: float) -> void: full.append(Vector3(at.x, at.z, away))
	keep.call(SHELF_AT, DriftField.RACK_REACH_M + DriftField.REACH_M + 0.1)
	keep.call(SHELF_AT + Vector3(-2.2, 0, -2.2), 3.0) # out of sight behind it
	keep.call(WEASEL_AT, SnowWeasel.KEY_M + DriftField.REACH_M + 0.1)
	keep.call(FrostlineClock.AT, REACH_M + 0.2)
	keep.call(FrostlineClock.AT + FrostlineClock.PAIR, 4.5)
	keep.call(Vector3(-7.0, 0, -17.0), 9.0)
	keep.call(Vector3(-19.0, 0, -19.0), 4.0)
	keep.call(SuitPatches.AT, SuitPatches.REACH + DriftField.REACH_M)
	keep.call(GlowQuest.AT, float(GlowQuest.tune().reach_m) + DriftField.REACH_M + 0.2)
	for i: int in 4: # the lamps in their row
		keep.call(GlowQuest.AT + Vector3(1.18 + 1.25 * i, 0, -0.6 - 0.8 * i), 2.4)
	keep.call(IceEchoQuest.flag(), float(IceEchoQuest.tune().reach_m) + DriftField.REACH_M + 0.2)
	keep.call(IceEchoQuest.bucket(), float(IceEchoQuest.tune().reach_m) + DriftField.REACH_M + 0.2)
	keep.call(PeaLampQuest.stop(), float(PeaLampQuest.tune().reach_m) + DriftField.REACH_M + 0.2)
	for spot: Vector2 in FarTalks.cells(_moon()): # somebody may stand there to talk (slice 1081)
		keep.call(Vector3(spot.x, 0, spot.y), WalkArea.REACH_M + DriftField.REACH_M + 0.1)
	return full


## Nor does one grow on the trail, where people walk.
func free_ground() -> Callable:
	var clear: Callable = super()
	return func(at: Vector2) -> bool: return clear.call(at) and ZoneTrailsOpen.away_from_trail(self, at) >= TRAIL_CLEAR_M


func _near_bucket() -> bool:
	return _near_ice(IceEchoQuest.bucket())


func _near_ice(at := IceEchoQuest.flag()) -> bool:
	return walker != null and not _busy and not _leaving and not hatch_pending and not _hint_asleep \
		and Vector2(walker.position.x - at.x, walker.position.z - at.z).length() <= IceEchoQuest.tune().reach_m


func _near_pea() -> bool:
	if walker == null or _busy or _leaving or hatch_pending or _hint_asleep:
		return false
	var offset := walker.position - PeaLampQuest.stop()
	return Vector2(offset.x, offset.z).length() <= PeaLampQuest.tune().reach_m


func _near_lamps() -> bool:
	return walker != null and not _busy and not _leaving and not hatch_pending and not _hint_asleep \
		and Vector2(walker.position.x - GlowQuest.AT.x, walker.position.z - GlowQuest.AT.z).length() <= GlowQuest.tune().reach_m


func _clock_in_reach() -> bool:
	return walker != null and not _busy and not _leaving and not hatch_pending and not _hint_asleep \
		and Vector2(walker.position.x - FrostlineClock.AT.x, walker.position.z - FrostlineClock.AT.z).length() <= REACH_M


func _nearby_pick() -> Clickable:
	if weasel != null and weasel.pick() != null:
		return weasel.pick()
	var bubble: Clickable = drift.pick() if drift != null else null
	if bubble != null:
		return bubble
	for pick: Clickable in [clock_click, lamp_click, ice_click, bucket_click, pea_click]:
		if pick != null and Clickable.hovered in [null, pick] and not RoverController.input_blocked \
				and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree()) and _can_prompt(pick):
			return pick
	return super._nearby_pick()


func _playing_animal() -> MoonAnimal:
	return weasel if weasel != null and weasel.is_playing() else super()


# Anchor the prompt over the cap, clear of the hands. Repeat the handwriting at HUD size.
func _update_verb_prompt(pick: Clickable) -> void:
	if pick != null and pick in [ice_click, bucket_click] and camera != null and _can_prompt(pick):
		_verb_prompt.point_at(camera.unproject_position(pick.global_position + Vector3.UP * 3.2), pick.verb)
		return
	if pick == null or pick != clock_click or not _can_prompt(pick) or camera == null:
		super(pick)
		return
	var at := clock_click.global_position + Vector3.UP * 2.1
	var writing := get_node_or_null("FrostlineClock/Note/Writing") as Label3D
	var tail := ""
	if writing != null:
		at = writing.global_position + Vector3.UP * 3.45
		tail = "\n" + writing.text
	_verb_prompt.point_at(camera.unproject_position(at), pick.verb, &"interact", tail)


func _build_drifters() -> void:
	pass


## The hatch down to depth 1 (slice 58).
func _build_hatch() -> void:
	var hatch_at: Vector3 = BELT_SPOTS["Hatch"] + Vector3.UP
	var hatch_size := Vector3(2.6, 2.0, 1.4) # [PLACEHOLDER]
	add_child(_part("DepthHatch", hatch_at, hatch_size, HAB, true))
	add_child(_label(SIGN_ICE, hatch_at + Vector3.UP * 1.6))
	hatch_click = _clickable(Clickable.new(), hatch_at, hatch_size, Shuttle.text("moon_depth_hatch"), VERB_DOWN, _can_prompt_hatch)
	hatch_click.clicked.connect(_on_hatch)


## The base shop: the shielded bag, ice cleats and a heater cartridge.
func _build_shop() -> void:
	var at: Vector3 = BELT_SPOTS["Shop"]
	add_child(_part("ShopCounter", at + Vector3(0.0, 0.5, 0.0), Vector3(5.4, 1.0, 1.2), HULL_WING, true)) # [PLACEHOLDER]
	add_child(_label(Shuttle.text("belt_hint_shop").to_upper(), at + Vector3(0.0, 2.2, 0.0)))
	var ids: Array[String] = [BeltHazards.SHIELDED_BAG, BeltHazards.ICE_CLEATS]
	for i: int in ids.size():
		var id: String = ids[i]
		var spot: Vector3 = at + Vector3(-1.8 + 1.8 * float(i), 1.3, 0.0)
		add_child(_part("Shop_%s" % id, spot, Vector3(0.6, 0.5, 0.6), MoonLook.CREAM))
		var click: Clickable = _clickable(Clickable.new(), spot, Vector3(1.2, 1.0, 1.2), _shop_hint(id), VERB_TRADE, _can_prompt_shop.bind(id))
		click.clicked.connect(_on_shop.bind(id))
		_shop_clicks[id] = click
	var heater_at: Vector3 = at + Vector3(1.8, 1.3, 0.0)
	add_child(_part("Shop_heater", heater_at, Vector3(0.6, 0.5, 0.6), MoonLook.CREAM))
	var heater: Clickable = _clickable(Clickable.new(), heater_at, Vector3(1.2, 1.0, 1.2), Shuttle.text("moon_heater_hint") % SP811.integer(IceDepth.HEATER_COST_CREDITS), VERB_TRADE,
		func() -> bool: return not _busy and _in_reach("Shop") and MoonDepth.heater_problem(0, GameState.credits).is_empty())
	heater.clicked.connect(_on_heater)
	GameState.loadouts_changed.connect(_refresh_shop)


func _on_heater() -> void:
	if _busy or _leaving or not _near("Shop"):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"buy_heater")
	_busy = false
	if is_inside_tree() and problem != "":
		_toast(problem)


## Down the hatch: the host moves the player to depth 1, then the cave opens.
func _on_hatch() -> void:
	if _busy or _leaving or not _near("Hatch"):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"report_place", [_moon(), 1])
	_busy = false
	if not is_inside_tree() or _leaving:
		return
	if problem != "":
		if problem == ZonePresence.NO_ANSWER:
			_hatch_timed_out = true
		_toast(problem)
		return
	_enter_cave()


func _enter_cave() -> void:
	_leaving = true
	MoonCave.local_depth = 1
	_go_to(MoonCave.SCENE_PATH)


## Where the walker stands when it comes up the hatch.
static var arrive_at_cave_hatch: bool = false


func _build_walker() -> void:
	super()
	if arrive_at_cave_hatch:
		walker.position = BELT_SPOTS["Hatch"] + HATCH_ARRIVE_OFFSET
		arrive_at_cave_hatch = false


func _build_hab() -> void:
	add_child(_part("ShelterFloor", SHELTER_AT, Vector3(5.6, 0.12, 4.4), ICE_PLATE))
	# Leave the front and the top open so the walker is visible from the camera.
	add_child(_part("ShelterBack", SHELTER_AT + Vector3(0, 1.5, -2.2), Vector3(5.6, 3, 0.4), HAB, true))
	add_child(_part("ShelterWest", SHELTER_AT + Vector3(-2.7, 1.5, 0), Vector3(0.4, 3, 4.4), HAB, true))
	add_child(_part("ShelterEast", SHELTER_AT + Vector3(2.7, 1.5, 0), Vector3(0.4, 3, 4.4), HAB, true))
	add_child(_part("ShelterLintel", SHELTER_AT + Vector3(0, 3.1, 2.2), Vector3(5.8, 0.2, 0.6), ICE_PLATE))
	add_child(_label(Shuttle.text("moon_shelter_label"), SHELTER_AT + Vector3(0, 3.5, 2.3)))
	shelter_click = _clickable(Clickable.new(), SHELTER_AT + Vector3(0, 0.1, 0), Vector3(5, 0.2, 4), Shuttle.text("moon_shelter_hint"), VERB_CHECK_DOSE, _can_prompt_shelter)
	shelter_click.name = "Shelter"
	shelter_click.clicked.connect(_on_shelter)


func shelter_reading() -> float:
	var now: float = GameClock.elapsed_days
	var state: Array = GameState.dose_state.get(GameState.local_player_id, DoseRules.fresh(now))
	return DoseRules.reading(state, now, 0, true)


func _in_shelter() -> bool:
	var offset: Vector3 = walker.global_position - SHELTER_AT
	return absf(offset.x) <= SHELTER_HALF.x and absf(offset.z) <= SHELTER_HALF.y


func _can_prompt_shelter() -> bool:
	return not _busy and _in_shelter()


func _on_shelter() -> void:
	if _busy:
		return
	if not _in_shelter():
		_toast(Shuttle.text("moon_shelter_hint"))
		return
	var dose: float = shelter_reading()
	if dose > 0.0:
		# An accepted depth-zero report always clears dose on the host (_set_place runs on
		# every accepted report, even at an unchanged place). A guest's synced state can
		# arrive after the reply, so the reading is the confirmed reset, not a guess.
		_busy = true
		var problem: String = await FarmCommands.request(&"report_place", [_moon(), 0])
		_busy = false
		if not is_inside_tree():
			return
		if problem != "":
			_toast(problem)
			return
		var now: float = GameClock.elapsed_days
		dose = DoseRules.reading(DoseRules.shelter_reset(now), now, 0, true)
	_toast(Shuttle.text("moon_shelter_reading") % SP811.integer(roundi(dose)))
	_log_badge()


## The dose badge job (slice 59): the badge carried up from the depths is read here and logged against
## the shelter's reference. The host answers; a visit with nothing on the badge says nothing more.
func _log_badge() -> void:
	if not GameState.quest_state.has(GameState.DOSE_QUEST):
		return
	_busy = true
	var answer: Variant = await FarmCommands.request(&"log_dose_badge", [])
	_busy = false
	if not is_inside_tree():
		return
	var result: Dictionary = answer if answer is Dictionary else {}
	if bool(result.get("accepted", false)):
		_toast(Shuttle.text("moon_badge_ok") % [SP811.number(float(result.get("reading", 0.0)), 1), SP811.number(float(result.get("reference", 0.0)), 1)])
	elif result.get("reason", "") != Shuttle.text("moon_badge_none"):
		_toast(str(result.get("reason", Shuttle.text("moon_badge_wrong"))))


const Rail := preload("res://scripts/world/suit_rail.gd")
const Sewing := preload("res://scripts/ui/suit_sewing.gd")
var rail: Rail
var patch_click: Clickable
## On the open ground between the notice board and the shelter. The path lamps, the ice flag, the clock and the plant
## lamps are read from REACH_M away, so it stays out of their reach, and no walk to it goes through the lamps.
const WEASEL_AT := Vector3(1.0, 0.0, -15.0)
var weasel: SnowWeasel
var sewing: Sewing


func _build_hud() -> void:
	super()
	if get_script() != MoonHub:
		return
	rail = Rail.new()
	add_child(rail)
	weasel = SnowWeasel.new(self, "snow_weasel", WEASEL_AT)
	weasel.settle(Vector3(4.4, 1.2, 4.4))
	# Reaches over the basket in front too, so a click on it finds the prompt.
	patch_click = _clickable(Clickable.new(), SuitPatches.AT + Vector3.UP * 1.45 + rail.basis * Vector3(0, 0, 0.45), Vector3(4.2, 2.9, 1.9),
		"Patch an old suit", "Patch an old suit", _can_patch)
	patch_click.rotation.y = rail.rotation.y
	patch_click.clicked.connect(_patch)
	sewing = Sewing.new()
	sewing.hub = self
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	layer.add_child(sewing)


func at_rail() -> bool:
	return not _leaving and not _busy and _has_trip() and not walker.asleep and not SceneSwitcher.swap_pending() \
		and GameState.place_of(GameState.local_player_id) == _moon() and GameState.depth_of(GameState.local_player_id) == 0 \
		and walker.global_position.distance_to(SuitPatches.AT) <= SuitPatches.REACH


func _can_patch() -> bool:
	return at_rail() and not RoverController.input_blocked and not PlaytestNotes.is_typing() and not VerbPrompt.screen_held(get_tree())


func _patch() -> void:
	if _can_patch():
		sewing.open()


func _process(delta: float) -> void:
	super(delta)
	# The host's clock carries everyone's place even if the hatch answer was lost.
	if _hatch_timed_out and not _busy and not _leaving and FarmCommands.guest \
			and GameState.place_of(GameState.local_player_id) == _moon() and GameState.depth_of(GameState.local_player_id) == 1:
		_enter_cave()
		return
	if patch_click == null:
		return
	patch_click.enabled = _can_patch()
	if patch_click.enabled and not Controls.shown_pad() and _pad_pointer.active_selection() == null and Clickable.hovered in [null, patch_click]:
		_update_verb_prompt(patch_click)
	rail.sign.visible = not (patch_click.enabled and _verb_prompt.visible)


func _unhandled_input(event: InputEvent) -> void:
	if patch_click != null and not _from_pad(event) and event.is_action_pressed(&"interact") and _can_patch() \
			and _pad_pointer.active_selection() == null and Clickable.hovered in [null, patch_click]:
		get_viewport().set_input_as_handled()
		_patch()
		return
	super(event)
