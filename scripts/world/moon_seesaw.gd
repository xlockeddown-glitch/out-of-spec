class_name MoonSeesaw
extends Node3D
## The seesaw on the farm's own moon. One stands on each end, or a sack of moon stones does. Whoever comes down throws
## the other one up, and a push just as they touch down makes the next hop higher, up to the bells.
## The host says whose hop it is (GameState.seesaw); every screen draws the hop by its own clock from when it hears.
## +X is along the plank.

const Models: GDScript = preload("res://scripts/world/moon_play_models.gd")
const PIVOT_M: float = 0.44
## The top of a pad over the plank's middle line, and how far the plank rocks.
const PAD_M: float = 0.24
const ROCK_RAD: float = 0.2
const HIGH_END_M: float = 1.0
const ROCK_S: float = 0.14
const NEAR_M: float = 2.9
const OFF_AFTER_S: float = 0.5
const ENDS: Array[float] = [-1.0, 1.0]

var hub: OwnMoonHub
var click: Clickable
var sacks: Array[Node3D] = []
var bells: Array[Node3D] = []
var lamps: Array[Node3D] = []
## Seconds into this hop.
var clock: float = 0.0
## How the push of this hop went: "" not yet, "good", "early" or "late".
var pushed: String = ""
var _plank: Node3D
var _seen_n: int = -1
var _sent: bool = false
## A push that got lost is sent again from here on, on `clock`.
var _again_s: float = 0.0
var _asking: bool = false
## Whoever only sits is told once that it was too late, until they push again.
var _told_late: bool = false
var _rang: bool = false
var _seated: bool = false
var _seat_s: float = 0.0
var _life: float = 0.0
var _ring_s: float = INF
var _ring_end: int = 0
var _squash: Array[float] = [0.0, 0.0]
## The model squashed on each end, to be put right when its player gets off.
var _models: Array[Node3D] = [null, null]


static func add(to_hub: OwnMoonHub, at: Vector3) -> MoonSeesaw:
	var made := MoonSeesaw.new()
	made.name = "Seesaw"
	made.hub = to_hub
	made.position = at
	made.rotation.y = PI / 4
	to_hub.add_child(made)
	made._build()
	return made


func _build() -> void:
	Models.piece(self, "Stand", Models.stand)
	_plank = Node3D.new()
	_plank.name = "Plank"
	_plank.position.y = PIVOT_M
	add_child(_plank)
	Models.piece(_plank, "Board", Models.plank)
	Models.piece(self, "Arch", Models.arch, Vector3(0, 0, -0.75))
	var high: float = Models.arch_m()
	for side: float in ENDS:
		sacks.append(Models.piece(self, "Sack", Models.sack))
		bells.append(Models.piece(self, "Bell", Models.bell, Vector3(side * arm(), high - 0.2, -0.75)))
	var top := int(MoonPlay.number("seesaw", "top"))
	for i: int in top:
		var at := Vector3(-2.72, lerpf(0.9, high * 0.86, float(i) / (top - 1)), -0.55)
		Models.piece(self, "Lamp", Models.lamp, at)
		lamps.append(Models.piece(self, "LampLit", Models.lamp_lit, at))
	click = hub._clickable(Clickable.new(), position + Vector3.UP * 0.9, Vector3(4.3, 1.8, 1.4), MoonPlay.word("seesaw_hint"), MoonPlay.word("seesaw_verb"), func() -> bool: return pick() == click)
	click.name = "SeesawClick"
	click.rotation.y = PI / 4
	click.clicked.connect(use)
	hub.add_child(hub._label(MoonPlay.word("seesaw_sign"), position + Vector3.UP * (high + 0.6)))
	GameState.seesaw_changed.connect(_heard)
	_heard()
	_place()


func arm() -> float:
	return MoonPlay.number("seesaw", "arm_m")


func my_seat() -> int:
	return MoonPlay.seat_of(GameState, GameState.local_player_id)


func riders() -> Array:
	return GameState.seesaw.get("riders", ["", ""])


func flyer() -> int:
	return int(GameState.seesaw.get("flyer", 0))


func air_s() -> float:
	return MoonPlay.air_s(int(GameState.seesaw.get("level", 0)))


func is_free() -> bool:
	return not hub._leaving and not hub._busy and not hub.walker.asleep and hub._has_trip() and not RoverController.input_blocked \
			and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree())


func is_near() -> bool:
	var off: Vector3 = hub.walker.global_position - global_position
	return Vector2(off.x, off.z).length() <= NEAR_M


## Whether this hop's push is this player's: their own, or the sack's that they play with.
func is_my_turn() -> bool:
	return my_seat() >= 0 and riders()[flyer()] in ["", GameState.local_player_id]


func can_push() -> bool:
	return my_seat() >= 0 and flyer() == my_seat() and pushed == "" and not _sent and MinigameSettings.mode() != MinigameSettings.Mode.OFF


## From a seat the key always pushes, whatever the mouse rests on.
func pick() -> Clickable:
	if not is_free():
		return null
	if my_seat() >= 0:
		return click if can_push() else null
	return click if Clickable.hovered in [null, click] and is_near() and "" in riders() else null


func use() -> void:
	if not is_free():
		return
	if my_seat() >= 0:
		push()
		return
	if not is_near():
		hub._toast(Shuttle.text("hub_too_far"))
		return
	if "" not in riders():
		hub._toast(MoonPlay.word("seesaw_full"))
		return
	if _asking:
		return
	_asking = true
	var problem: String = await FarmCommands.request(&"sit_seesaw", [free_seat()])
	_asking = false
	if not is_inside_tree():
		return
	if problem != "":
		hub._toast(problem)
	elif MinigameSettings.mode() == MinigameSettings.Mode.OFF:
		hub._toast(MoonPlay.word("seesaw_ready_off"))
	else:
		hub._toast(MoonPlay.word("seesaw_ready") % Controls.prompt(&"interact"))


## The free end nearer to the player.
func free_seat() -> int:
	var near := 0 if to_local(hub.walker.global_position).x < 0.0 else 1
	return near if riders()[near] == "" else 1 - near


## The player's push. Only the first of a hop counts.
func push() -> void:
	if not can_push():
		return
	_told_late = false
	var off := clock - air_s()
	if absf(off) <= MoonPlay.window_s(MinigameSettings.mode()):
		pushed = "good"
	else:
		pushed = "early" if off < 0.0 else "late"
		_say_off(pushed)


## Says that a push was early or late. Not on the hop after the bell, which comes down just the same however one pushes.
func _say_off(how: String) -> bool:
	if int(GameState.seesaw.get("level", 0)) >= int(MoonPlay.number("seesaw", "top")):
		return false
	hub._toast(MoonPlay.word("seesaw_" + how))
	return true


func _heard() -> void:
	var now: Dictionary = GameState.seesaw
	var n: int = now.get("n", -1)
	if n != _seen_n:
		_seen_n = n
		clock = 0.0
		pushed = ""
		_sent = false
		_again_s = 0.0
		_rang = false
		if not now.is_empty():
			_squash[1 - flyer()] = 1.0
	var seated := my_seat() >= 0
	if seated == _seated:
		return
	_seated = seated
	_told_late = false
	_seat_s = 0.0
	var walker: PhobosWalker = hub.walker
	walker.set_physics_process(not seated)
	walker.velocity = Vector3.ZERO
	walker.model.speed_mps = 0.0
	if not seated:
		walker.model.scale = Vector3.ONE
		var aside := to_global(Vector3(clampf(to_local(walker.global_position).x, -arm(), arm()) * 0.9, 0, 1.25))
		walker.global_position = OwnMoonGround.on(hub._rock, Vector2(aside.x, aside.z)) + Vector3.UP * 0.05


func _exit_tree() -> void:
	if _seated and my_seat() >= 0:
		FarmCommands.request(&"leave_seesaw")


## The pad of one end, from the seesaw's middle, for a plank rocked by `rock`.
func pad_at(end: int, rock: float) -> Vector3:
	var out := Vector2(ENDS[end] * arm(), PAD_M).rotated(rock)
	return Vector3(out.x, PIVOT_M + out.y, 0)


## How high over its pad the flyer is now.
func lift_m() -> float:
	if GameState.seesaw.is_empty():
		return 0.0
	var all := air_s()
	return 4.0 * MoonPlay.hop_m(int(GameState.seesaw.level)) * maxf(clock * (all - clock), 0.0) / (all * all)


## The plank goes down under who just landed, which throws the other one up.
func rock() -> float:
	var full: float = ROCK_RAD if GameState.seesaw.is_empty() or flyer() == 1 else -ROCK_RAD
	if GameState.seesaw.is_empty():
		return -full
	return full if GameSettings.reduced_effects() else lerpf(-full, full, smoothstep(0.0, ROCK_S, clock))


func _place() -> void:
	var tilt := rock()
	_plank.rotation.z = tilt
	var who: Array = riders()
	var empty: bool = GameState.seesaw.is_empty()
	for end: int in 2:
		var at := pad_at(end, tilt)
		if not empty and end == flyer():
			at.y += lift_m()
		var give: float = _squash[end] * 0.13
		# With nobody on it the sack holds the left end down.
		sacks[end].visible = (who[end] == "") and not (empty and end == 1)
		sacks[end].position = at
		sacks[end].scale = Vector3(1.0 + give, 1.0 - give * 1.4, 1.0 + give)
		if who[end] == "":
			_let_go(end)
			continue
		var walkers := hub.get_node_or_null(^"MoonWalkers") as MoonWalkers
		var body: Node3D = hub.walker if who[end] == GameState.local_player_id else walkers.shown_as(who[end]) if walkers != null else null
		if body == null:
			_let_go(end)
			continue
		body.global_position = to_global(at)
		# They look at each other, and a little toward the camera.
		body.global_rotation.y = global_rotation.y + (-PI / 2 - 0.5 if end == 0 else PI / 2 + 0.5)
		var model: Node3D = hub.walker.model if body == hub.walker else body
		_models[end] = model
		model.scale = Vector3(1.0 + give * 0.5, 1.0 - give, 1.0 + give * 0.5)
	var level: int = GameState.seesaw.get("level", 0)
	for i: int in lamps.size():
		lamps[i].visible = not empty and i < level


func _let_go(end: int) -> void:
	if is_instance_valid(_models[end]):
		_models[end].scale = Vector3.ONE
	_models[end] = null


func _process(delta: float) -> void:
	_life += delta
	clock += delta
	_ring_s += delta
	_seat_s += delta
	for end: int in 2:
		_squash[end] = 0.0 if GameSettings.reduced_effects() else move_toward(_squash[end], 0.0, delta * 3.0)
	click.verb = MoonPlay.word("seesaw_push" if my_seat() >= 0 else "seesaw_verb")
	click.hint = click.verb if my_seat() >= 0 else MoonPlay.word("seesaw_hint")
	_place()
	for end: int in 2:
		var swing := 0.0 if GameSettings.reduced_effects() or end != _ring_end else sin(_ring_s * 13.0) * 0.5 * exp(-_ring_s * 1.5)
		bells[end].rotation.z = swing
	if GameState.seesaw.is_empty():
		return
	if not _rang and int(GameState.seesaw.level) >= int(MoonPlay.number("seesaw", "top")) and clock >= air_s() * 0.5:
		_rang = true
		_ring_s = 0.0
		_ring_end = flyer()
		_sound(&"stamp")
		MeetingsView.puff(self, pad_at(flyer(), rock()) + Vector3.UP * (lift_m() + 2.0))
		if my_seat() >= 0:
			hub._toast(MoonPlay.word("seesaw_bell"))
	if my_seat() < 0:
		return
	if _seat_s > OFF_AFTER_S and is_free() and Input.get_vector(&"rover_steer_left", &"rover_steer_right", &"rover_forward", &"rover_reverse").length() > 0.5:
		get_off()
		return
	_maybe_send()


## Tells the host that this hop is over: at once after a push, else when it is too late for one.
func _maybe_send() -> void:
	if _sent or not is_my_turn() or clock < maxf(air_s(), _again_s):
		return
	var own := flyer() == my_seat()
	var off: bool = MinigameSettings.mode() == MinigameSettings.Mode.OFF
	if own and not off and pushed == "" and clock < air_s() + MoonPlay.window_s(MinigameSettings.mode()):
		return
	if own and not off and pushed == "":
		pushed = "late"
		if not _told_late:
			_told_late = _say_off(pushed)
	_sent = true
	_sound(&"thump")
	var n: int = GameState.seesaw.n
	var problem: String = await FarmCommands.request(&"push_seesaw", [n, not own or off or pushed == "good"])
	if is_inside_tree() and problem != "" and GameState.seesaw.get("n", -1) == n:
		_sent = false
		_again_s = clock + 1.0


func get_off() -> void:
	if _asking:
		return
	_asking = true
	await FarmCommands.request(&"leave_seesaw")
	_asking = false


func _sound(what: StringName) -> void:
	var sounds := hub.get_node_or_null(^"PlaceSounds") as PlaceSounds
	if sounds != null:
		sounds.ask(what)
