class_name Terrarium
extends Node3D
## Greybox enclosure visuals, driven entirely by GameState:
##   - status LED follows what the climate instruments read (red blinks when out of tolerance)
##   - heat lamp turns harsh amber when they read out of tolerance
##   - tarantula: sulks while the true climate is out, whatever they read (SpiderMood)
##   - tarantula: Active -> Pre-Molt (dimmed and squashed, greybox or voxel model)
##     -> Molted (exuvia + spool; the spider itself is hidden)
##     -> the exuvia stays GameState.EXUVIA_LINGER_DAYS after pickup, and the
##        spider stays hidden (in its burrow) until it goes

## The spider began to sulk, or stopped.
signal sulk_changed(sulking: bool)

const LAMP_WARM := Color(1.0, 0.72, 0.42)
const LAMP_HARSH := Color(1.0, 0.45, 0.08)
const BODY_ACTIVE := Color(0.32, 0.22, 0.15)
const BODY_PRE_MOLT := Color(0.16, 0.12, 0.1)
const BLINK_HZ: float = 2.5

## The caught tarantula whose own tank this is, empty until the catch. "" is the
## main terrarium.
@export var species_id: String = ""
@export var status_led: GeometryInstance3D
@export var heat_lamp: OmniLight3D
## Every GeometryInstance3D child of this node gets the shared body material;
## the voxel model's meshes get the pre-molt dim overlay instead.
@export var tarantula: Node3D
@export var exuvia: Node3D
@export var spool_pickup: Clickable

var _led_mat := StandardMaterial3D.new()
var _body_mat := StandardMaterial3D.new()
## Dims the voxel spider in pre-molt by the same per-channel ratio the greybox
## body goes through (BODY_PRE_MOLT / BODY_ACTIVE, taken in linear light because
## the multiply blend works on linear values), so both read equally dim.
var _dim_mat := StandardMaterial3D.new()
var _time: float = 0.0
var _bed: ModelSlot
var _mood: SpiderMood
## The model that turns away, and the tarantula node's usual place.
var _model: Node3D
var _home: Vector3
## Degrees the tarantula node is turned while content, so that it faces the room.
var _content_turn: float = 0.0
## Degrees she is tipped up while content: a tree spider sits on her cork.
var _climb: float = 0.0
## The corner she sulks in.
var _corner: Vector3
var _molt_scale: Vector3 = Vector3.ONE
## 0.0 content, 1.0 sulking.
var _sulk: float = 0.0
var _hop_left: float = 0.0
var _was_sulking: bool = false
var _first_look: bool = true
## The stickers the Curlyhair has taken (Glitches), and their little pile. The main terrarium only.
var _hoard: Array[String] = []
var _pile: Node3D
var _hoard_wait: float = 0.0
## Where each one lies on the bed, and how it is turned. [PLACEHOLDER]
const HOARD_SPOTS: Array[Array] = [[Vector3(-0.14, 0.36, 0.3), -22.0], [Vector3(0.56, 0.36, 0.24), 16.0]]
const HOARD_STICKER_M: float = 0.2
const HOARD_CHECK_S: float = 0.5


func _ready() -> void:
	_led_mat.emission_enabled = true
	_dim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dim_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	var active_lin := BODY_ACTIVE.srgb_to_linear()
	var pre_molt_lin := BODY_PRE_MOLT.srgb_to_linear()
	_dim_mat.albedo_color = Color(pre_molt_lin.r / active_lin.r,
		pre_molt_lin.g / active_lin.g, pre_molt_lin.b / active_lin.b).linear_to_srgb()
	_led_mat.emission_energy_multiplier = ModelSlot.EMIT_ENERGY
	if status_led:
		status_led.material_override = _led_mat
	if tarantula:
		# The cute look has its own spider for every species (PlushSpider).
		var plush: bool = PlushSpider.dress(tarantula, species_id if species_id != "" else String(GameState.dome_species_id))
		if plush:
			pass
		elif RareSpiderLook.has_look(species_id):
			for child: Node in tarantula.get_children():
				if child is Node3D:  # the tank's own rig too, which is no GeometryInstance3D
					(child as Node3D).visible = false
			tarantula.add_child(RareSpiderLook.build(species_id))
		else:
			for child: Node in tarantula.get_children():
				if child is GeometryInstance3D:
					(child as GeometryInstance3D).material_override = _body_mat
		_find_model()
	_mood = SpiderMood.new(species_id)
	if species_id == "":
		GameState.molt_changed.connect(_on_molt_changed)
	else:
		GameState.enclosures_changed.connect(_apply_molt_visuals)
	GameState.substrates_changed.connect(_show_bed)
	_apply_molt_visuals()
	GameClock.day_started.connect(_on_day_started)


func _is_empty() -> bool:
	return species_id != "" and not GameState.is_caught(species_id)


func _process(delta: float) -> void:
	_time += delta
	# What the instruments read, right or wrong: only the spider knows better.
	var band: int = SpiderMood.display_band(species_id)
	var alarm: bool = band == DriftingSensor.Band.OUT_OF_TOLERANCE
	var color: Color = DriftingSensor.band_color(band)
	if GameState.climate_tag_reason() != "":
		band = DriftingSensor.Band.IN_BAND  # steady, and in no band's color
		alarm = true  # no reading to trust, whatever it would have said
		color = Color.DIM_GRAY
	var lit: bool = band != DriftingSensor.Band.OUT_OF_TOLERANCE or fmod(_time * BLINK_HZ, 1.0) < 0.5
	_led_mat.albedo_color = color
	_led_mat.emission = color if lit else Color.BLACK
	if heat_lamp:
		heat_lamp.light_color = LAMP_HARSH if alarm else LAMP_WARM
	_feel(delta)
	_hoard_wait -= delta
	if species_id == "" and _hoard_wait <= 0.0:
		_hoard_wait = HOARD_CHECK_S
		show_hoard(GameState, GameClock.get_day_index())


# --- The hoard: overdue instruments' stickers in the Curlyhair's tank ---

## Lays out the stickers she has today. Only a picture: each date still counts where it did.
func show_hoard(farm: Node, day: int) -> void:
	var ids: Array[String] = Glitches.of(farm, day)["hoard"]
	if ids == _hoard:
		return
	_hoard = ids
	if _pile != null:
		_pile.queue_free()
		_pile = null
	if ids.is_empty():
		return
	_pile = Node3D.new()
	_pile.name = "StickerHoard"
	for i: int in mini(ids.size(), HOARD_SPOTS.size()):
		var face := Sprite3D.new()
		face.texture = CalSticker._disc_texture()
		face.pixel_size = HOARD_STICKER_M / face.texture.get_width()
		face.shaded = false
		face.position = HOARD_SPOTS[i][0]
		# Flat on the bed, propped up a little towards the room.
		face.rotation_degrees = Vector3(-62.0, HOARD_SPOTS[i][1], 0.0)
		var words := Label3D.new()
		words.text = "CAL\nDUE"
		words.font_size = 64
		words.outline_size = 0
		words.pixel_size = face.pixel_size * 0.33
		words.position.z = 0.004
		words.modulate = Color(0.24, 0.12, 0.1)
		face.add_child(words)
		_pile.add_child(face)
	add_child(_pile)


## What a look in the tank says of the stickers in it, or "".
func hoard_text() -> String:
	return Glitches.hoard_note(GameState, _hoard) if _is_home() else ""


# --- The Spiders Notice First ---

## True while the spider is to be seen and sulking.
func is_sulking() -> bool:
	return _mood != null and _mood.sulking and _can_sulk()


## What a look at the spider says of its mood, or "".
func mood_text() -> String:
	return _mood.look_text() if is_sulking() else ""


## Before a molt it is dim, flat and still already, and after one it hides: neither is a sulk.
## One that is away in the pairing tank has nobody here to sulk.
func _can_sulk() -> bool:
	return tarantula != null and tarantula.visible and _molt_scale == Vector3.ONE and _is_home()


func _is_home() -> bool:
	return not Pairing.in_tank(GameState, species_id if species_id != "" else String(GameState.dome_species_id))


func _find_model() -> void:
	_home = tarantula.position
	_corner = _home
	for child: Node in tarantula.get_children():
		if child is ModelSlot or child is TarantulaRig or child.name == &"RareSpider" or child is PlushSpider:
			_model = child as Node3D  # the last: a rare look is added after the rig
	# These two models are placed with their backs to the room.
	if _model != null and is_zero_approx(_model.rotation.y):
		_content_turn = 180.0
	_settle_in()
	PlushSpider.shed(exuvia, _model)


## Gives the spider the size and the place this tank has room for (TankRoom), and her old skin too.
func _settle_in() -> void:
	var tank := get_node_or_null("TankModel") as ModelSlot
	if tank == null or _model == null:
		return
	var species: String = String(GameState.dome_species_id) if species_id == "" else species_id
	_model.position = Vector3.ZERO
	TankRoom.settle(_model, tank, species)
	_home = TankRoom.home(tank, species)
	_corner = TankRoom.corner(tank, TankRoom.leg_span(_model))
	if TankRoom.habit_of(species) == TankRoom.Habit.TREE:
		# Flat on the cork, head up, with her back to the room.
		_model.rotation.y = 0.0
		_content_turn = 0.0
		_climb = 90.0
		add_child(TankRoom.cork(tank))
	if exuvia:
		for skin: Node in exuvia.get_children():
			if skin is ModelSlot:
				TankRoom.settle(skin as ModelSlot, tank, species)
		exuvia.position = TankRoom.on_the_floor(tank)


## Turns away in a sulk and back out of it. Reduced effects: straight to the pose, and no hop.
func _feel(delta: float) -> void:
	if tarantula == null:
		return
	_mood.update()
	var now: bool = is_sulking()
	var at_once: bool = _first_look or not _can_sulk() or GameSettings.reduced_effects()
	_first_look = false
	if now != _was_sulking:
		_was_sulking = now
		_hop_left = 0.0 if now or at_once else SpiderMood.HOP_S
		sulk_changed.emit(now)
	var target: float = 1.0 if now else 0.0
	if _sulk == target and _hop_left == 0.0:
		return
	_hop_left = maxf(_hop_left - delta, 0.0)
	_sulk = target if at_once else move_toward(_sulk, target, delta / SpiderMood.TURN_S)
	_pose()


## Puts the tarantula node where its molt and its mood want it.
func _pose() -> void:
	if tarantula == null:
		return
	# It looks around only while it is quite content.
	for rig: Node in tarantula.get_children():
		if rig is TarantulaRig:
			(rig as TarantulaRig).idles = _sulk == 0.0
	PlushSpider.feel(_model, _sulk)
	var sulk: Dictionary = SpiderMood.sulk_of(species_id)
	var w: float = smoothstep(0.0, 1.0, _sulk)
	var away: float = deg_to_rad(sulk["turn"]) - (_model.rotation.y if _model != null else 0.0)
	tarantula.rotation = Vector3(deg_to_rad(_climb) * (1.0 - w), lerp_angle(deg_to_rad(_content_turn), away, w), 0.0)
	tarantula.scale = _molt_scale.lerp(sulk["size"], w)
	tarantula.position = _home.lerp(_corner, float(sulk["into"]) * w if _climb == 0.0 else w) \
		+ Vector3.UP * SpiderMood.HOP_M * sin(PI * _hop_left / SpiderMood.HOP_S)


func _on_molt_changed(_progress: float, _stage: int) -> void:
	_apply_molt_visuals()


func _on_day_started(_day: int) -> void:
	_apply_molt_visuals()  # a lingering exuvia goes in the morning


func _apply_molt_visuals() -> void:
	_show_bed()
	if status_led:
		status_led.visible = not _is_empty()
	if heat_lamp:
		heat_lamp.visible = not _is_empty()
	var stage: int = (GameState.molt_stage if species_id == ""
		else GameState.enclosures.get(species_id, {}).get("molt_stage", GameState.MoltStage.ACTIVE))
	var pre_molt: bool = stage == GameState.MoltStage.PRE_MOLT
	var molted: bool = stage == GameState.MoltStage.MOLTED
	var husk: bool = (GameState.is_exuvia_visible() if species_id == ""
		else GameState.is_enclosure_exuvia_visible(species_id))
	_body_mat.albedo_color = BODY_PRE_MOLT if pre_molt else BODY_ACTIVE
	if tarantula:
		_molt_scale = Vector3(1.0, 0.7, 1.0) if pre_molt else Vector3.ONE
		tarantula.visible = not husk and not _is_empty()
		if not _can_sulk():
			_sulk = 0.0
		_pose()
		# The voxel model's meshes (MeshInstance3D); the greybox CSG parts use _body_mat.
		for node: Node in tarantula.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).material_overlay = _dim_mat if pre_molt else null
	if exuvia:
		exuvia.visible = husk
	if spool_pickup:
		spool_pickup.visible = molted
		spool_pickup.enabled = molted


## The bed shares the tank's origin, including the turned crib. Rebuild only
## when the bed changes, so a missing replacement can't leave the old model.
func _show_bed() -> void:
	var tank := get_node_or_null("TankModel") as ModelSlot
	if tank == null:
		return
	var key: String = "main" if species_id == "" else species_id
	var id: String = GameState.tank_substrates.get(key, "") if not _is_empty() else ""
	var crib: bool = tank.model_path.ends_with("/sentinel_crib.glb")
	var path: String = "res://assets/voxels/substrate_%s%s.glb" % [id, "_crib" if crib else ""] if id != "" else ""
	if _bed != null:
		if _bed.model_path == path:
			return
		remove_child(_bed)
		_bed.queue_free()
	_bed = ModelSlot.new()
	_bed.name = "SubstrateModel"
	_bed.transform = tank.transform
	_bed.model_scale = tank.model_scale * 0.5
	_bed.model_path = path
	_bed.visible = id != ""
	if id != "":
		var fallback := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(12, 0.25, 8) * tank.model_scale
		fallback.position.y = 3.0 * tank.model_scale
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("57793f") if id == "frontier_moss" else Color("b95c39")
		box.material = material
		fallback.mesh = box
		_bed.add_child(fallback)
	add_child(_bed)
