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
var _molt_scale: Vector3 = Vector3.ONE
## 0.0 content, 1.0 sulking.
var _sulk: float = 0.0
var _hop_left: float = 0.0
var _was_sulking: bool = false
var _first_look: bool = true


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
		if RareSpiderLook.has_look(species_id):
			for child: Node in tarantula.get_children():
				if child is GeometryInstance3D:
					(child as GeometryInstance3D).visible = false
			tarantula.add_child(RareSpiderLook.build(species_id))
		else:
			for child: Node in tarantula.get_children():
				if child is GeometryInstance3D:
					(child as GeometryInstance3D).material_override = _body_mat
		_find_model()
	_mood = SpiderMood.new(species_id)
	GameState.calibration_recorded.connect(_on_calibration_recorded)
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


# --- The Spiders Notice First ---

## True while the spider is to be seen and sulking.
func is_sulking() -> bool:
	return _mood != null and _mood.sulking and _can_sulk()


## What a look at the spider says of its mood, or "".
func mood_text() -> String:
	return _mood.look_text() if is_sulking() else ""


## Before a molt it is dim, flat and still already, and after one it hides: neither is a sulk.
func _can_sulk() -> bool:
	return tarantula != null and tarantula.visible and _molt_scale == Vector3.ONE


func _on_calibration_recorded(record: Dictionary) -> void:
	if record.get("instrument_id", "") in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		_mood.start_afresh()


func _find_model() -> void:
	_home = tarantula.position
	for child: Node in tarantula.get_children():
		if child is ModelSlot or child is TarantulaRig or child.name == &"RareSpider":
			_model = child as Node3D  # the last: a rare look is added after the rig
	# These two models are placed with their backs to the room.
	if _model != null and is_zero_approx(_model.rotation.y):
		_content_turn = 180.0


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
	var sulk: Dictionary = SpiderMood.sulk_of(species_id)
	var w: float = smoothstep(0.0, 1.0, _sulk)
	var away: float = deg_to_rad(sulk["turn"]) - (_model.rotation.y if _model != null else 0.0)
	tarantula.rotation.y = lerp_angle(deg_to_rad(_content_turn), away, w)
	tarantula.scale = _molt_scale.lerp(sulk["size"], w)
	tarantula.position = _home + (sulk["at"] as Vector3) * w \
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
