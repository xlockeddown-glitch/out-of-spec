class_name WaterBear
extends MoonAnimal
## The water bear on Phobos. It is frozen stiff, and one warms it with a lamp: the key switches the lamp on and off, and
## while the thermometer is in the green its legs come out, two at a time. When it gets too warm it pulls two back in.

const Props: GDScript = preload("res://scripts/world/far_animal_models.gd")
const AT := Vector3(11.0, 0.0, 1.5)
## The box one clicks on.
const BOX := Vector3(2.2, 1.6, 2.2)
const SCALE: float = 0.055
## It looks at the camera.
const REST: float = -2.35
const PAIRS: int = 4
const START_S: float = 0.5
const SULK_S: float = 1.2
const SHIVER_S: float = 0.9
const SHOW_S: float = 3.8
## How fast it curls up again when nobody warms it (pairs of legs a second).
const CURL_PER_S: float = 1.6
## The most of the thermometer that can be green, so there is always some of it that is too warm.
const MOST_GREEN: float = 0.5
const LAMP_AT: float = -1.35
const GAUGE_AT: float = 1.2
const HIPS: Array[Vector3] = [Vector3(4.3, 3.6, -5.4), Vector3(4.9, 3.6, -1.8), Vector3(4.8, 3.6, 1.8), Vector3(3.2, 3.6, 5.8)]

var rig: Node3D
var lamp_click: Clickable
var sign: Label3D
var lamp_on: bool = false
## 0 is frozen and 1 is too warm.
var heat: float = 0.0
## How many pairs of legs are out.
var out: float = 0.0
var patience: int = 0
var _sulk_s: float = 0.0
var _shiver_s: float = 0.0
var _body: Node3D
var _head: Node3D
var _hat: Node3D
var _legs: Array[Node3D] = []
var _ice: Array[Node3D] = []
var _hood: Node3D
var _glow: MeshInstance3D
var _light: OmniLight3D
var _green: Node3D
var _red: Node3D
var _marker: Node3D
var _turn: float = REST
var _beside: Vector3


func _ready() -> void:
	near_m = 3.8
	# It stands beside the trail, so the trail is laid as if it were not there.
	set_meta(ZoneTrailsOpen.DAILY_META, true)
	rig = Node3D.new()
	rig.name = "Rig"
	rig.scale = Vector3.ONE * SCALE
	add_child(rig)
	_body = Art.piece(rig, "Body", Props.bear_body)
	for i: int in PAIRS:
		_ice.append(Art.piece(rig, "Ice", Props.bear_ice))
		for s: int in [-1, 1]:
			_legs.append(Art.piece(rig, "Leg", Props.bear_leg))
	_head = Node3D.new()
	_head.name = "Head"
	rig.add_child(_head)
	Art.piece(_head, "Face", Props.bear_head)
	Art.piece(_head, "Eyes", Props.bear_eyes)
	Art.piece(_head, "EyesShut", Props.bear_eyes_shut)
	_hat = Art.piece(_head, "Hat", Props.bear_hat)
	var lamp := Node3D.new()
	lamp.name = "Lamp"
	lamp.position = ACROSS * LAMP_AT - TO_CAMERA * 0.25
	# Its neck bends over to the bear.
	lamp.rotation.y = atan2(lamp.position.x, lamp.position.z)
	add_child(lamp)
	Art.piece(lamp, "Stand", Props.lamp_stand)
	_hood = Node3D.new()
	_hood.position = Vector3(0, 1.3, -0.3)
	_hood.rotation.x = 0.75
	lamp.add_child(_hood)
	Art.piece(_hood, "Hood", Props.lamp_hood)
	_glow = Art.piece(_hood, "Bulb", Props.lamp_bulb)
	var gauge := Node3D.new()
	gauge.name = "Gauge"
	gauge.position = ACROSS * GAUGE_AT
	gauge.rotation.y = REST
	add_child(gauge)
	Art.piece(gauge, "Board", Props.gauge)
	_green = Art.piece(gauge, "Green", Props.gauge_green, Vector3(0, 0, -0.056))
	_red = Art.piece(gauge, "Red", Props.gauge_red, Vector3(0, Props.TUBE_LOW_M - 0.06, -0.074))
	_marker = Node3D.new()
	add_child(_marker)
	MaybeYardProps.solid_box(self, 1.3, 1.3)
	make_plan()
	_pose(1.0)


func settle(size: Vector3) -> void:
	super(size)
	sign = make_sign(2.2)
	# Between the bear and its lamp: right above the bear it covers the tunnel's sign with the largest text.
	sign.position -= ACROSS * 0.9
	lamp_click = make_click(Vector3(0, 0.95, 0), Vector3(3.2, 1.9, 3.2), words().on)
	lamp_click.name = "LampClick"
	lamp_click.clicked.connect(switch)
	arm()


func pick() -> Clickable:
	if stage != Stage.PLAY:
		return super()
	return lamp_click if is_free() else null


func arm() -> void:
	super()
	if lamp_click != null:
		lamp_click.enabled = stage == Stage.PLAY


## While it is warmed, the key is for the lamp, whatever a pad has picked out.
func _unhandled_input(event: InputEvent) -> void:
	if stage == Stage.PLAY and event.is_action_pressed(&"interact") and is_free():
		get_viewport().set_input_as_handled()
		switch()


func switch() -> void:
	if stage != Stage.PLAY or not is_free() or _sulk_s > 0.0:
		return
	_light_up(not lamp_on)


func _light_up(on: bool) -> void:
	lamp_on = on
	# There is a light only while the lamp is on: the deck may have just two of its own.
	if _light != null and not on:
		_light.queue_free()
		_light = null
	elif _light == null and on:
		_light = OmniLight3D.new()
		_light.position = Vector3(0, -0.4, 0)
		_light.light_color = Color("#ffb45e")
		_light.omni_range = 2.6
		_hood.add_child(_light)
	lamp_click.verb = words().off if on else words().on
	lamp_click.hint = lamp_click.verb


## From where to where the thermometer is green. Wider for RELAXED, as in the other games of skill.
static func green() -> Vector2:
	var span: Array = MoonMeetings.words("water_bear").green
	var middle := (float(span[0]) + float(span[1])) * 0.5
	var half := minf((float(span[1]) - float(span[0])) * MinigameSettings.sweet_factor(MinigameSettings.mode()), MOST_GREEN) * 0.5
	return Vector2(middle - half, middle + half)


func is_green() -> bool:
	return heat >= green().x and heat <= green().y


func give_up() -> void:
	super()
	_light_up(false)


func _move(delta: float) -> void:
	_sulk_s = maxf(_sulk_s - delta, 0.0)
	_shiver_s = maxf(_shiver_s - delta, 0.0)
	sign.visible = shows_sign()
	match stage:
		Stage.IDLE:
			if day != GameClock.get_day_index():
				make_plan()
			heat = move_toward(heat, 0.0, delta * 0.5)
			out = move_toward(out, 0.0, delta * CURL_PER_S)
		Stage.READY:
			out = move_toward(out, 0.0, delta * CURL_PER_S)
			if _clock >= START_S and out == 0.0:
				patience = int(words().patience)
				_sulk_s = 0.0
				_shiver_s = 0.0
				go(Stage.PLAY)
				_light_up(true)
		Stage.PLAY:
			_warm(delta)
		Stage.CHOOSE:
			if _answered:
				_answered = false
				show_reply(Vector3.UP * 1.1)
		Stage.SHOW:
			if not good:
				out = move_toward(out, 0.0, delta * CURL_PER_S)
			if _clock > SHOW_S:
				finish()
	_pose(delta)


func _warm(delta: float) -> void:
	heat += delta / float(words().rise_s) if lamp_on else -delta / float(words().fall_s)
	heat = maxf(heat, 0.0)
	if MinigameSettings.mode() == MinigameSettings.Mode.OFF:
		# With the games off the lamp holds the right warmth itself.
		heat = minf(heat, (green().x + green().y) * 0.5)
	if heat >= 1.0:
		patience -= 1
		heat = green().y
		out = maxf(floorf(out) - 1.0, 0.0)
		_sulk_s = SULK_S
		_light_up(false)
		if patience <= 0:
			go(Stage.CHOOSE)
			ask(-1)
		else:
			tell(words().hot)
		return
	if not is_green():
		return
	var had := int(out)
	out = minf(out + delta / float(words().pair_s), PAIRS)
	if out >= PAIRS:
		_light_up(false)
		go(Stage.CHOOSE)
		ask(1)
	elif int(out) > had and plan.shivers[int(out) - 1] and MinigameSettings.mode() != MinigameSettings.Mode.OFF:
		# A shiver, and it is colder than it was.
		heat = maxf(heat - float(words().shiver_cools), 0.0)
		_shiver_s = SHIVER_S


func _pose(delta: float) -> void:
	var calm := GameSettings.reduced_effects()
	var show := stage == Stage.SHOW and good
	var to_you := Vector3.ZERO
	if player() != null:
		to_you = player().global_position - global_position
		to_you.y = 0.0
	var at := Vector3.ZERO
	var turned := _turn
	if out > 0.2 and player() != null:
		turned = REST + clampf(wrapf(heading(global_position, REST) - REST, -PI, PI), -0.9, 0.9)
	else:
		turned = REST
	var gone := 0.0
	if show and plan.id == "hug":
		if _clock < delta * 1.5:
			_beside = to_you.limit_length(maxf(to_you.length() - 0.55, 0.0)).limit_length(3.0)
		gone = smoothstep(0.3, 1.3, _clock)
		at = _beside * gone
	elif show and plan.id == "lap":
		# Once around the lamp and back.
		gone = beat(_clock, 0.2, 2.6)
		var middle := ACROSS * LAMP_AT - TO_CAMERA * 0.25
		at = middle + (-middle).rotated(Vector3.UP, smoothstep(0.0, 1.0, gone) * TAU)
		if gone > 0.0 and gone < 1.0:
			var side := (at - middle).normalized().cross(Vector3.UP)
			turned = atan2(side.x, side.z)
	_turn = turned if delta >= 1.0 else MeetingsView.move_toward_angle(_turn, turned, delta * TURN_RAD_S * (2.0 if gone > 0.0 else 1.0))
	rig.position = at
	rig.rotation = Vector3(0, _turn, 0)
	rig.scale = Vector3.ONE * SCALE
	# Curled up it is short and lies on the ground. It gets longer and higher with every pair of legs.
	var open := out / PAIRS
	var long := lerpf(0.66, 1.0, open)
	var breath := 0.0 if calm else sin(_life * 1.9) * 0.02
	var high := lerpf(-1.1, 1.0, open)
	_body.scale = Vector3(1.0 + breath, lerpf(0.94, 1.0, open) + breath, long)
	_body.position = Vector3(0, high, 0)
	var walks := (show and gone > 0.0 and gone < 1.0) and not calm
	for i: int in PAIRS:
		var grown := smoothstep(0.0, 1.0, clampf(out - i, 0.0, 1.0))
		# A leg jumps out and is a little too big for a moment.
		var size := grown * (1.0 + 0.3 * sin(grown * PI))
		for side: int in 2:
			var leg := _legs[i * 2 + side]
			var s := side * 2 - 1
			leg.visible = grown > 0.02
			leg.scale = Vector3.ONE * maxf(size, 0.02)
			leg.position = Vector3(HIPS[i].x * s * lerpf(0.6, 1.0, grown), HIPS[i].y + high - 0.9, HIPS[i].z * long)
			var swing := sin(_life * 15.0 + i * 1.9 + side * PI) * 0.5 if walks else 0.0
			leg.rotation = Vector3(swing, 0, s * 0.14)
		_ice[i].visible = grown < 0.98
		_ice[i].scale = Vector3.ONE * maxf(1.0 - grown, 0.02)
		_ice[i].position = Vector3(0, [10.0, 10.9, 10.8, 9.7][i] * lerpf(0.94, 1.0, open) + high, (-5.2 + i * 3.5) * long)
	var nod := lerpf(0.42, 0.0, minf(out, 1.0))
	var tilt := 0.0
	var shut := out < 0.3 or blinks()
	_head.position = Vector3(0, lerpf(5.0, 7.6, open) + high, lerpf(-5.4, -8.6, open))
	_hat.position = Vector3(0, 4.3, -0.6)
	_hat.rotation = Vector3(-0.12, 0, 0.1)
	if stage == Stage.PLAY and _sulk_s > 0.0:
		# Too warm: it shakes its head.
		shut = true
		tilt = 0.0 if calm else sin(_sulk_s * 20.0) * 0.16
	elif stage == Stage.PLAY and out >= 0.3 and is_green():
		tilt = 0.0 if calm else sin(_life * 2.6) * 0.09
	if _shiver_s > 0.0 and not calm:
		rig.position.x += sin(_shiver_s * 70.0) * 0.016
	if show:
		shut = _show(calm, at)
	(_head.get_node(^"Eyes") as Node3D).visible = not shut
	(_head.get_node(^"EyesShut") as Node3D).visible = shut
	if not show or plan.id in ["hug", "lap"]:
		_head.rotation = Vector3(nod, 0, tilt)
	_lamp_and_gauge()


## What it does once it is warm. Says whether its eyes are shut.
func _show(calm: bool, _at: Vector3) -> bool:
	var shut := blinks()
	_head.rotation = Vector3.ZERO
	match plan.id:
		"wave":
			# It sits up and waves with one leg after the other.
			var up := smoothstep(0.1, 0.6, _clock)
			rig.rotation = (Basis(Vector3.UP, _turn) * Basis(Vector3.RIGHT, up * 0.95)).get_euler()
			rig.position += Vector3.UP * up * 0.34
			_head.rotation.x = -up * 0.75
			for i: int in _legs.size():
				var on := 0.6 if calm else maxf(sin(_clock * 6.0 - i * 0.75), 0.0)
				_legs[i].rotation.z += (i % 2 * 2 - 1) * up * on * 1.5
		"hug":
			shut = _clock > 1.5
			_head.rotation = Vector3(-0.15, 0, 0.22 * smoothstep(1.2, 1.6, _clock))
		"roll":
			var over := smoothstep(0.2, 0.9, _clock)
			rig.rotation = (Basis(Vector3.UP, _turn) * Basis(Vector3.BACK, over * 2.75)).get_euler()
			rig.position += Vector3.UP * over * 0.56
			for i: int in _legs.size():
				_legs[i].rotation.x = 0.0 if calm else sin(_life * 6.0 + i * 1.3) * 0.4 * over
			shut = _clock > 1.0
		"sneeze":
			var back := smoothstep(0.4, 1.1, _clock) * (1.0 - smoothstep(1.15, 1.25, _clock))
			var ahead := smoothstep(1.15, 1.25, _clock) * (1.0 - smoothstep(1.5, 2.0, _clock))
			_head.rotation.x = back * -0.5 + ahead * 0.55
			_hat.position.y += ahead * 2.4
			shut = back > 0.3 or ahead > 0.1
		"yawn":
			var wide := smoothstep(0.3, 1.0, _clock) * (1.0 - smoothstep(2.1, 2.7, _clock))
			_head.rotation.x = -0.4 * wide
			(_head.get_node(^"Face") as Node3D).scale = Vector3(1.0, 1.0 + wide * 0.08, 1.0 + wide * 0.1)
			shut = wide > 0.2
		"hat":
			var off := smoothstep(0.3, 0.8, _clock) * (1.0 - smoothstep(2.2, 2.8, _clock))
			_hat.position += Vector3(0, 3.6, -1.6) * off
			_hat.rotation = Vector3(-0.12 - off * 0.5, 0, 0.1 - off * 0.35)
			_head.rotation.x = 0.55 * smoothstep(0.9, 1.3, _clock) * (1.0 - smoothstep(1.8, 2.2, _clock))
			shut = _head.rotation.x > 0.3
	if plan.id != "yawn":
		(_head.get_node(^"Face") as Node3D).scale = Vector3.ONE
	return shut


func _lamp_and_gauge() -> void:
	if lamp_on:
		_light.light_energy = 1.6 + (0.0 if GameSettings.reduced_effects() else sin(_life * 3.1) * 0.1)
	_glow.material_override = _hot_bulb() if lamp_on else null
	var span := green()
	_green.position.y = Props.TUBE_LOW_M + Props.TUBE_M * span.x
	_green.scale.y = Props.TUBE_M * (span.y - span.x)
	_red.scale.y = 0.06 + Props.TUBE_M * clampf(heat, 0.02, 1.0)


static var _hot: StandardMaterial3D


static func _hot_bulb() -> StandardMaterial3D:
	if _hot == null:
		_hot = StandardMaterial3D.new()
		_hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hot.albedo_color = Color("#ffe28a")
	return _hot


func view_m() -> float:
	return 6.0


func _aim(camera: IsoCamera, share: float) -> void:
	_marker.global_position = player().global_position.lerp(global_position + Vector3(0, 0.45, 0), share * 0.85)
	camera.target = _marker if share > 0.0 else player()
