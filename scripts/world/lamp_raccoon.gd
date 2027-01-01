class_name LampRaccoon
extends MoonAnimal
## The raccoon at Deimos Outpost that collects lamps from lost cargo. It touches its three lamps in some order, and one
## touches them in the same order.

const Looks: GDScript = preload("res://scripts/world/hub_animal_models.gd")
const SCALE: float = 0.055
const LAMP_SCALE: float = 0.043
const REST: float = -2.356
## From one lamp to the next, and from the raccoon to the row of them.
const GAP_M: float = 1.35
const ROW_M: float = 1.05
const LIT_S: float = 0.45
const SHOW_S: float = 3.4
## How near one has to be for its key [PLACEHOLDER].
const KEY_M: float = 4.2

var lamps: Array[Node3D] = []
var lamp_clicks: Array[Clickable] = []
## The lamps that were touched in this turn.
var touched: Array[int] = []
var sign: Label3D
var _lights: Array[StandardMaterial3D] = []
var _lit: Array[float] = [0.0, 0.0, 0.0]
var _body: Node3D
var _head: Node3D
var _eyes: Node3D
var _eyes_shut: Node3D
var _tail: Node3D
var _paws: Array[Node3D] = []
var _marker: Node3D
var _step: int = 0
var _hit: bool = false
var _asked: bool = false
var _along: float = 0.0
var _turn: float = REST


func _ready() -> void:
	near_m = KEY_M
	_body = Node3D.new()
	_body.name = "Raccoon"
	_body.scale = Vector3.ONE * SCALE
	add_child(_body)
	Art.piece(_body, "Body", Looks.raccoon_body)
	_tail = Art.piece(_body, "Tail", Looks.raccoon_tail, Vector3(0, 2.4, 4.6))
	for s: int in [-1, 1]:
		_paws.append(Art.piece(_body, "Paw%d" % s, Looks.raccoon_paw, Vector3(s * 4.9, 9.4, -1.4)))
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 11.8, -0.4)
	_body.add_child(_head)
	Art.piece(_head, "Face", Looks.raccoon_head)
	_eyes = Art.piece(_head, "Eyes", Looks.raccoon_eyes)
	_eyes_shut = Art.piece(_head, "EyesShut", Looks.raccoon_eyes_shut)
	Art.bubble(_head, "Glass", 15.4, Vector3(0, 4.9, -0.4))
	for i: int in MoonMeetings.LAMPS:
		var lamp: Node3D = Art.piece(self, "Lamp%d" % i, Looks.lamp_case, TO_CAMERA * ROW_M + spot(i))
		lamp.scale = Vector3.ONE * LAMP_SCALE
		lamp.rotation.y = REST
		Art.piece(lamp, "Frame", Looks.lamp_frame)
		var light := StandardMaterial3D.new()
		light.albedo_color = Looks.LAMPS[i].darkened(0.5)
		light.roughness = 0.35
		light.emission_enabled = true
		light.emission = Looks.LAMPS[i]
		light.emission_energy_multiplier = 0.0
		var glass := MeshInstance3D.new()
		glass.name = "Light"
		var round := SphereMesh.new()
		round.radius = 3.1
		round.height = 6.6
		round.radial_segments = 20
		round.rings = 10
		round.material = light
		glass.mesh = round
		glass.position = Vector3.UP * 12.8
		lamp.add_child(glass)
		lamps.append(lamp)
		_lights.append(light)
	_marker = Node3D.new()
	add_child(_marker)
	make_plan()


## Where it stands for lamp `which`, left to right in the picture.
static func spot(which: int) -> Vector3:
	return ACROSS * GAP_M * (which - 1)


func settle(size: Vector3) -> void:
	super(size)
	sign = make_sign(2.3)
	make_solid(0.8)
	var look: String = words().look
	for i: int in lamps.size():
		var lamp := make_click(lamps[i].position + Vector3.UP * 0.5, Vector3(0.95, 1.1, 0.95), look)
		lamp.name = "LampClick%d" % i
		lamp.enabled = false
		lamp.clicked.connect(touch.bind(i))
		lamp_clicks.append(lamp)


## The time one lamp takes. The games' own setting makes it longer or shorter.
func beat_s() -> float:
	return plan.beat_s / maxf(MinigameSettings.speed_factor(MinigameSettings.mode()), 0.4)


func pick() -> Clickable:
	return super() if stage != Stage.CHOOSE or _asked else nearest_click(lamp_clicks)


func arm() -> void:
	super()
	for lamp: Clickable in lamp_clicks:
		lamp.enabled = stage == Stage.CHOOSE and not _asked


func touch(which: int) -> void:
	if stage != Stage.CHOOSE or _asked or not is_free():
		return
	if distance() > near_m:
		tell(too_far())
		return
	_lit[which] = LIT_S
	touched.append(which)
	var right: bool = plan.order[touched.size() - 1] == which
	# The first wrong lamp ends it, so nobody goes on for nothing.
	if right and touched.size() < plan.order.size():
		return
	_asked = true
	_clock = 0.0
	arm()
	ask(MoonMeetings.order_code(touched))


func go(to: Stage) -> void:
	if to == Stage.READY:
		_step = 0
		_hit = false
		_asked = false
		touched.clear()
	super(to)


func finish() -> void:
	super()
	_asked = false
	touched.clear()
	make_plan()


func _move(delta: float) -> void:
	sign.visible = shows_sign()
	var near := distance() < NOTICE_M
	var calm := GameSettings.reduced_effects()
	var to := 0.0
	var up := 0.0
	var turned := heading(global_position, REST)
	turned = REST + clampf(wrapf(turned - REST, -PI, PI), -0.8, 0.8)
	var press := 0.0
	var clap := 0.0
	var bow := 0.0
	var wag := 2.0
	var shut := blinks()
	match stage:
		Stage.IDLE:
			if day != GameClock.get_day_index():
				make_plan()
			press = 0.0 if near or calm else 0.25 + 0.25 * sin(_life * 3.0)
		Stage.READY:
			up = 0.0 if calm else sin(beat(_clock, 0.0, 0.35) * PI) * 0.12
			if _clock >= 0.9:
				go(Stage.PLAY)
		Stage.PLAY:
			var which: int = plan.order[_step]
			var share: float = _clock / beat_s()
			turned = REST
			to = which - 1.0
			press = sin(smoothstep(0.3, 0.9, share) * PI)
			if not _hit and share >= 0.5:
				_hit = true
				_lit[which] = minf(LIT_S, beat_s() * 0.5)
			if share >= 1.0:
				_step += 1
				_hit = false
				go(Stage.PLAY)
				if _step >= plan.order.size():
					go(Stage.CHOOSE)
					tell(words().choose)
		Stage.CHOOSE:
			if _asked and _answered and _clock >= LIT_S:
				_answered = false
				show_reply(Vector3.UP * 1.6)
			elif not _asked and MinigameSettings.mode() == MinigameSettings.Mode.OFF and (calm or fposmod(_clock, 0.9) > 0.4):
				# With the games' timing switched off the next lamp of its order lights up by itself.
				var next: int = plan.order[touched.size()]
				_lit[next] = maxf(_lit[next], 0.2)
		Stage.SHOW:
			up = absf(sin(_clock * 7.0)) * 0.13 * float(_clock < 1.3 and good)
			if good:
				wag = 9.0
				match plan.id:
					"clap":
						clap = 0.5 + 0.5 * sin(_clock * 15.0)
					"bow":
						bow = 0.5 * sin(beat(_clock, 0.4, 2.2) * PI)
					"mask", "sleepy":
						clap = 0.6 if plan.id == "mask" else 0.0
						shut = shut or (_clock > 0.8 and plan.id == "sleepy") or (_clock > 0.6 and _clock < 1.5)
					"hurry":
						up = absf(sin(_clock * 15.0)) * 0.06
					"paws":
						clap = 0.45 + 0.12 * sin(_clock * 8.0)
						shut = _clock > 0.5 and _clock < 2.6
					"fixed", "twice":
						# All of its lamps at once, or each one two times.
						for i: int in 3:
							_lit[i] = maxf(_lit[i], 0.1) if plan.id == "fixed" or fposmod(_clock, 0.6) < 0.35 else _lit[i]
			if _clock > SHOW_S:
				finish()
	_along = move_toward(_along, to, delta * 5.0)
	# It hops over to another lamp.
	var hop := 0.0 if calm else sin(clampf(absf(_along - to), 0.0, 1.0) * PI) * 0.16
	_turn = MeetingsView.move_toward_angle(_turn, turned, delta * TURN_RAD_S)
	_body.position = ACROSS * GAP_M * _along + Vector3.UP * (up + hop)
	_body.rotation = Vector3(-bow, _turn, 0)
	_head.rotation = Vector3(-0.08 - 0.25 * press - bow * 0.5, 0.0, 0.0 if calm else sin(_life * 1.1) * 0.09)
	_eyes.visible = not shut
	_eyes_shut.visible = shut
	_tail.rotation = Vector3(0, sin(_life * (1.0 if calm else wag)) * 0.28, 0)
	for i: int in 2:
		var side := -1.0 if i == 0 else 1.0
		var one := press if i == 1 or stage != Stage.PLAY else press * 0.3
		_paws[i].rotation = Vector3(0.2 + 1.35 * maxf(one, clap), 0, side * lerpf(0.3, -0.45, clap))
	for i: int in _lights.size():
		_lit[i] = maxf(_lit[i] - delta, 0.0)
		var on := smoothstep(0.0, 0.1, _lit[i])
		_lights[i].albedo_color = Looks.LAMPS[i].darkened(0.5 * (1.0 - on))
		_lights[i].emission_energy_multiplier = 0.12 + 1.3 * on
		lamps[i].scale = Vector3.ONE * LAMP_SCALE * (1.0 + 0.1 * on)


func view_m() -> float:
	return 6.0


func _aim(camera: IsoCamera, share: float) -> void:
	_marker.global_position = hub.walker.global_position.lerp(global_position + Vector3.UP * 0.5 + TO_CAMERA * 0.5, share)
	camera.target = _marker if share > 0.0 else hub.walker
