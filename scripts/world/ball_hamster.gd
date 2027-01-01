class_name BallHamster
extends MoonAnimal
## The hamster that lives in a glass ball at Phobos Station. It puts seeds in its cheeks, and one says how many are in
## there now.

const Looks: GDScript = preload("res://scripts/world/hub_animal_models.gd")
const SCALE: float = 0.055
const BALL_UP_U: float = 20.4
## The ways its front and the cards face: toward the camera.
const REST: float = -2.356
## Of the cards, from the middle of the ball.
const CARDS_M: float = 2.0
const CARD_GAP_M: float = 1.05
const BOWL_U := Vector3(0, 9.9, -8.6)
const MOUTH_U := Vector3(0, 19.2, -6.6)
const SHOW_S: float = 3.6
## How near one has to be for its key [PLACEHOLDER].
const KEY_M: float = 4.2

var cards: Array[Node3D] = []
var card_clicks: Array[Clickable] = []
var numbers: Array[Label3D] = []
var picked: int = -1
## The seeds in its cheeks so far.
var held: int = 0
var sign: Label3D
var _home: Node3D
var _hamster: Node3D
var _head: Node3D
var _eyes: Node3D
var _eyes_shut: Node3D
var _cheeks: Array[Node3D] = []
var _paws: Array[Node3D] = []
var _seeds: Array[Node3D] = []
var _marker: Node3D
var _step: int = 0
var _put: bool = false
var _full: Array[float] = [0.0, 0.0]


func _ready() -> void:
	near_m = KEY_M
	_home = Node3D.new()
	_home.name = "Ball"
	_home.scale = Vector3.ONE * SCALE
	_home.rotation.y = REST
	add_child(_home)
	Art.piece(_home, "Stand", Looks.stand)
	Art.piece(_home, "Bedding", Looks.bedding)
	_hamster = Node3D.new()
	_hamster.name = "Hamster"
	_home.add_child(_hamster)
	Art.piece(_hamster, "Body", Looks.hamster_body)
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 9.4, -0.6)
	_hamster.add_child(_head)
	Art.piece(_head, "Face", Looks.hamster_head)
	_eyes = Art.piece(_head, "Eyes", Looks.hamster_eyes)
	_eyes_shut = Art.piece(_head, "EyesShut", Looks.hamster_eyes_shut)
	for s: int in [-1, 1]:
		_cheeks.append(Art.piece(_head, "Cheek%d" % s, Looks.cheek_left if s < 0 else Looks.cheek_right, Vector3(s * 3.3, 1.6, -2.0)))
		_paws.append(Art.piece(_hamster, "Paw%d" % s, Looks.hamster_paw, Vector3(s * 3.4, 7.6, -5.0)))
		_seeds.append(Art.piece(_home, "Seed%d" % s, Looks.one_seed))
	Art.bubble(_home, "Glass", Looks.BALL_U, Vector3.UP * BALL_UP_U)
	for i: int in MoonMeetings.CARDS:
		var card: Node3D = Art.piece(self, "Card%d" % i, Looks.card, TO_CAMERA * CARDS_M + ACROSS * CARD_GAP_M * (i - 1))
		card.scale = Vector3.ONE * SCALE
		card.rotation.y = REST
		card.visible = false
		var number := Label3D.new()
		number.position = Vector3(0, 11.2, -1.3)
		number.rotation.y = PI
		number.pixel_size = 0.1
		number.font_size = 72
		number.outline_size = 0
		number.modulate = Looks.INK
		card.add_child(number)
		cards.append(card)
		numbers.append(number)
	_marker = Node3D.new()
	add_child(_marker)
	make_plan()


func settle(size: Vector3) -> void:
	super(size)
	sign = make_sign(3.1)
	make_solid(1.7)
	var look: String = words().look
	for i: int in cards.size():
		var card := make_click(cards[i].position + Vector3.UP * 0.5, Vector3(0.9, 1.1, 0.9), look)
		card.name = "CardClick%d" % i
		card.enabled = false
		card.clicked.connect(pick_card.bind(i))
		card_clicks.append(card)


func make_plan() -> void:
	super()
	for i: int in numbers.size():
		numbers[i].text = str(plan.cards[i])


## The time one seed takes. The games' own setting makes it longer or shorter.
func beat_s() -> float:
	return plan.beat_s / maxf(MinigameSettings.speed_factor(MinigameSettings.mode()), 0.4)


func pick() -> Clickable:
	return super() if stage != Stage.CHOOSE or picked >= 0 else nearest_click(card_clicks)


func arm() -> void:
	super()
	for card: Clickable in card_clicks:
		card.enabled = stage == Stage.CHOOSE and picked < 0


func pick_card(which: int) -> void:
	if stage != Stage.CHOOSE or picked >= 0 or not is_free():
		return
	if distance() > near_m:
		tell(too_far())
		return
	picked = which
	arm()
	ask(plan.cards[which])


func go(to: Stage) -> void:
	if to == Stage.READY:
		_step = 0
		held = 0
		_put = false
	super(to)


func finish() -> void:
	super()
	picked = -1
	held = 0
	make_plan()


func _move(delta: float) -> void:
	sign.visible = shows_sign()
	var near := distance() < NOTICE_M
	var calm := GameSettings.reduced_effects()
	var lean := 0.0
	var turned := 0.0
	var tilt := 0.0
	var up := 0.0 if calm else absf(sin(_life * 2.0)) * 0.12
	var reach := 0.0
	var long := 1.0
	var asleep := false
	for seed: Node3D in _seeds:
		seed.visible = false
	match stage:
		Stage.IDLE:
			if day != GameClock.get_day_index():
				make_plan()
			reach = 0.0 if near or calm else 0.45 + 0.2 * sin(_life * 7.0)
		Stage.READY:
			lean = 0.12
			if _clock >= 0.9:
				go(Stage.PLAY)
		Stage.PLAY:
			var share: float = _clock / beat_s()
			var puts: int = plan.puts[_step]
			if puts > 0:
				lean = 0.3 * sin(clampf(share * 2.0, 0.0, 1.0) * PI)
				reach = smoothstep(0.1, 0.55, share) - smoothstep(0.75, 1.0, share)
				_carry(puts, share)
			else:
				# One slips out again and lands in the bedding, where everyone can see it.
				lean = -0.1
				_drop(share)
			if not _put and share >= (0.66 if puts > 0 else 0.12):
				_put = true
				held += puts
			if share >= 1.0:
				_step += 1
				_put = false
				go(Stage.PLAY)
				if _step >= plan.puts.size():
					go(Stage.CHOOSE)
					tell(words().choose)
		Stage.CHOOSE:
			if picked >= 0 and _answered:
				_answered = false
				show_reply(Vector3.UP * 2.0)
		Stage.SHOW:
			up = absf(sin(_clock * 7.0)) * 1.3 * float(_clock < 1.4 and good)
			if good:
				match plan.id:
					"hips":
						turned = 1.1 * smoothstep(0.3, 0.8, _clock)
						long = 1.0 + 0.55 * smoothstep(0.5, 1.1, _clock)
					"pairs":
						reach = 1.0
					"drop":
						lean = 0.42
					"hurry":
						up = absf(sin(_clock * 16.0)) * 0.5
					"sleepy":
						asleep = _clock > 0.9
						lean = 0.3 * smoothstep(0.9, 1.5, _clock)
						up = 0.0
					"share":
						reach = 1.0
						_hold_out(smoothstep(0.4, 0.9, _clock))
					"nest":
						turned = PI * 0.8 * smoothstep(0.3, 0.9, _clock)
						lean = 0.35 + 0.12 * sin(_clock * 13.0)
						reach = 0.6 + 0.4 * sin(_clock * 13.0)
					"heavy":
						tilt = 0.2 * sin(_clock * 4.0) * (1.0 - smoothstep(2.4, 3.2, _clock))
			if _clock > SHOW_S:
				finish()
	var to_you := wrapf(heading(global_position, REST) - REST, -PI, PI)
	var looks := clampf(to_you, -0.7, 0.7) if near and stage in [Stage.IDLE, Stage.CHOOSE] else 0.0
	var soft := 1.0 - exp(-9.0 * delta)
	_hamster.position = Vector3(0, Looks.FLOOR_U + up, 0)
	_hamster.rotation = Vector3(0, lerp_angle(_hamster.rotation.y, looks * 0.5 + turned, soft), tilt)
	_head.rotation = _head.rotation.lerp(Vector3(-lean, looks * 0.5, 0.0 if calm else sin(_life * 1.2) * 0.06), soft)
	var shut := asleep or blinks()
	_eyes.visible = not shut
	_eyes_shut.visible = shut
	for i: int in 2:
		# Each cheek holds half of them, and the right one has the odd seed.
		_full[i] = lerpf(_full[i], float((held + i) / 2), soft)
		var wide := 0.62 + 0.2 * _full[i]
		_cheeks[i].scale = Vector3(wide, 0.7 + 0.15 * _full[i], (0.7 + 0.16 * _full[i]) * long)
		_paws[i].rotation = Vector3(0.5 + 1.75 * clampf(reach, 0.0, 1.0), 0, (1.0 if i == 0 else -1.0) * lerpf(0.1, 0.45, clampf(reach, 0.0, 1.0)))
	var out := 0.0
	if stage == Stage.CHOOSE:
		out = 1.0 if calm else smoothstep(0.0, 0.25, _clock)
	elif stage == Stage.SHOW:
		out = 1.0 - (0.0 if calm else smoothstep(SHOW_S - 0.3, SHOW_S, _clock))
	for i: int in cards.size():
		cards[i].visible = out > 0.02
		cards[i].scale = Vector3.ONE * SCALE * maxf(out, 0.02)
		var right: bool = plan.cards[i] == plan.answer
		var hops := stage == Stage.SHOW and right
		cards[i].position.y = absf(sin(_clock * 6.0)) * 0.22 * float(_clock < 2.1) if hops else 0.0
		if stage == Stage.CHOOSE and right and MinigameSettings.mode() == MinigameSettings.Mode.OFF:
			# With the games' timing switched off it points out the right card.
			cards[i].position.y = 0.0 if calm else absf(sin(_clock * 4.0)) * 0.22
			cards[i].scale *= 1.2
		if stage == Stage.SHOW and not hops:
			cards[i].scale *= 0.8


## Seeds on their way from the bowl to its mouth, side by side when there are two.
func _carry(count: int, share: float) -> void:
	if share > 0.66:
		return
	var along := smoothstep(0.12, 0.62, share)
	for i: int in count:
		var aside := 0.0 if count == 1 else (i - 0.5) * 2.6
		_seeds[i].visible = true
		_seeds[i].scale = Vector3.ONE * 1.5
		_seeds[i].position = BOWL_U.lerp(MOUTH_U, along) + Vector3(aside, sin(along * PI) * 1.5, -sin(along * PI) * 2.2)
		_seeds[i].rotation = Vector3(0, 0, sin(share * 20.0) * 0.15)


func _drop(share: float) -> void:
	if share < 0.12:
		return
	var along := smoothstep(0.12, 0.6, share)
	_seeds[0].visible = true
	_seeds[0].scale = Vector3.ONE * 1.5
	_seeds[0].position = MOUTH_U.lerp(Vector3(6.4, Looks.FLOOR_U + 1.2, -7.4), along) + Vector3.UP * sin(along * PI) * 3.0
	_seeds[0].rotation = Vector3(0, 0, along * 7.6)


func _hold_out(share: float) -> void:
	_seeds[1].visible = true
	_seeds[1].scale = Vector3.ONE * 1.7
	_seeds[1].position = MOUTH_U.lerp(MOUTH_U + Vector3(0, -3.4, -4.2), share)
	_seeds[1].rotation = Vector3.ZERO


func view_m() -> float:
	return 6.4


func _aim(camera: IsoCamera, share: float) -> void:
	_marker.global_position = hub.walker.global_position.lerp(global_position + Vector3.UP * 0.75 + TO_CAMERA * 0.6, share)
	camera.target = _marker if share > 0.0 else hub.walker
