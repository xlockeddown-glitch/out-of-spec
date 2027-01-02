class_name MoonMouse
extends MoonAnimal
## The mouse on the farm's own moon. It jumps, and one times the hop: how long it is in the air says how high it
## got, because this moon pulls on everything alike. The watch starts by itself and the player stops it.

const SCALE: float = 0.055
const SHOW_S: float = 2.6
const HELMET_S: float = 1.7
## The top of a walker's helmet.
const HELMET_M: float = 1.86
const FEINT_S: float = 1.5
const REST: float = -2.35

var rig: Node3D
var watch: HopWatch
var read_ms: int = -1
var was_down: bool = false
var _head: Node3D
var _eyes: Node3D
var _shut: Node3D
var _tail: Node3D
var _ears: Array[Node3D] = []
var _paws: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _turn: float = REST
var _aside: Vector3 = Vector3.ZERO
var _spot: Vector3 = Vector3.ZERO


func _ready() -> void:
	rig = Node3D.new()
	rig.name = "Rig"
	rig.scale = Vector3.ONE * SCALE
	add_child(rig)
	Art.piece(rig, "Body", Art.mouse_body)
	_tail = Art.piece(rig, "Tail", Art.mouse_tail, Vector3(0, 3.0, 4.0))
	for s: int in [-1, 1]:
		_feet.append(Art.piece(rig, "Foot", Art.mouse_foot, Vector3(s * 3.3, 0, -0.6)))
		_paws.append(Art.piece(rig, "Paw", Art.mouse_paw, Vector3(s * 4.3, 8.4, -2.4)))
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 10.4, -0.4)
	rig.add_child(_head)
	Art.piece(_head, "Face", Art.mouse_head)
	_eyes = Art.piece(_head, "Eyes", Art.mouse_eyes)
	_shut = Art.piece(_head, "EyesShut", Art.mouse_eyes_shut)
	for s: int in [-1, 1]:
		_ears.append(Art.piece(_head, "Ear", Art.mouse_ear, Art.MOUSE_EARS * Vector3(s, 1, 1)))
		Art.bubble(_head, "EarGlass", 9.4, Art.MOUSE_EARS * Vector3(s, 1, 1) + Vector3(s * 0.5, 2.3, 0))
	Art.bubble(_head, "Glass", 14.2, Vector3(0, 3.9, -0.5))
	watch = HopWatch.new()
	watch.stopped.connect(press)
	hub.get_node(^"UI").add_child(watch)


func use() -> void:
	if stage == Stage.PLAY:
		press()
		return
	super()
	if stage == Stage.READY:
		read_ms = -1
		watch.open(words().stop)
		var off := MinigameSettings.mode() == MinigameSettings.Mode.OFF
		watch.button.visible = not off
		if off:
			tell(words().ready_off)


## The key is on the watch while it runs. Words over the mouse would hide its landing.
func has_prompt() -> bool:
	return stage != Stage.PLAY


func pick() -> Clickable:
	if stage == Stage.PLAY and read_ms < 0 and MinigameSettings.mode() != MinigameSettings.Mode.OFF and is_free():
		return click
	return super()


## While the watch runs, the key stops it, whatever a pad has picked out.
func _unhandled_input(event: InputEvent) -> void:
	if stage == Stage.PLAY and read_ms < 0 and MinigameSettings.mode() != MinigameSettings.Mode.OFF \
			and event.is_action_pressed(&"interact") and is_free():
		get_viewport().set_input_as_handled()
		press()


func arm() -> void:
	click.verb = words().stop if stage == Stage.PLAY else words().verb
	click.hint = click.verb
	click.enabled = stage == Stage.IDLE or (stage == Stage.PLAY and read_ms < 0 and MinigameSettings.mode() != MinigameSettings.Mode.OFF)


## How close to landing the watch has to stop, in seconds. Wider for RELAXED, tighter for SHARP.
static func good_s() -> float:
	return float(MoonMeetings.words("moon_mouse").good_s) * MinigameSettings.sweet_factor(MinigameSettings.mode())


## Maps this player's own setting to the standard window the host checks, without changing the protocol.
func _adjusted_ms(raw_ms: int) -> int:
	var target: int = int(plan.get("answer", 0))
	if MinigameSettings.mode() == MinigameSettings.Mode.OFF:
		return target
	var host_good: int = roundi(float(words().good_s) * 1000.0)
	var my_good: int = roundi(good_s() * 1000.0)
	var off: int = raw_ms - target
	if absi(off) <= my_good:
		return target + clampi(off, -host_good, host_good)
	if absi(off) <= host_good:
		return target + (host_good + 1 if off >= 0 else -(host_good + 1))
	return raw_ms


## Stops the watch. Before the jump there is nothing to stop.
func press() -> void:
	if stage != Stage.PLAY or read_ms >= 0:
		return
	# With the game off the watch stops itself, at the landing and not before.
	var off := MinigameSettings.mode() == MinigameSettings.Mode.OFF
	if off and _clock < air_s():
		return
	read_ms = int(plan.answer) if off else roundi(_clock * 1000.0)
	arm()
	watch.show_time(read_ms / 1000.0, false)
	ask(_adjusted_ms(read_ms))


## The host judged the time as adjusted; the words give the time the watch shows.
func _as_seen(judged: String, said: String) -> String:
	if not said.begins_with(judged):
		return said
	var asked := _adjusted_ms(read_ms)
	return MoonMeetings.reply(plan, asked, read_ms).line + said.substr(judged.length())


func give_up() -> void:
	watch.close()
	super()


func air_s() -> float:
	return float(plan.get("answer", 0)) / 1000.0


func _wait_s() -> float:
	return plan.wait_ms / 1000.0 + (FEINT_S if plan.id == "feint" else 0.0)


## Straight up and down again under this moon's pull.
static func lift_m(at_s: float, all_s: float) -> float:
	return maxf(0.5 * MoonGravity.OWN_FALL_MPS2 * at_s * (all_s - at_s), 0.0)


## Where it is around the moon after `share` of the way, from where it stood. As OwnMoonPebble goes, but by its feet.
func round_the_moon(share: float) -> Vector3:
	var middle: float = OwnMoonGround.TOP_M - OwnMoonGround.DOME_M
	var up: float = global_position.y - middle
	var over: float = OwnMoonPebble.LIFT_M * smoothstep(0.0, OwnMoonPebble.LIFT_BY, minf(share, 1.0 - share))
	var way := Vector3(1, 0, -1).normalized()
	return way * OwnMoonPebble.OUT_M * sin(TAU * share) + Vector3.UP * ((up + over) * cos(TAU * share) - up)


func _move(delta: float) -> void:
	var squash := 0.0
	var lean := 0.0
	var roll := 0.0
	var spin := 0.0
	var asleep := false
	var wave := 0.0
	var tuck := 0.0
	var at := Vector3.ZERO
	var near := distance() < NOTICE_M
	match stage:
		Stage.IDLE:
			if hub._leaving:
				watch.close()
			# A small float now and then. This moon lets go of everybody a little.
			var hop := fposmod(_life, 6.4)
			var up_s := 0.9 if near else 0.7
			if hop < up_s and not GameSettings.reduced_effects():
				at.y = lift_m(hop, up_s) * 1.4
				tuck = sin(hop / up_s * PI)
			elif hop > 6.15:
				squash = beat(hop, 6.15, 6.4) * 0.14
			squash += sin(_life * 2.6) * 0.012
		Stage.READY:
			var left := _wait_s() - _clock
			if plan.id == "feint" and _clock < FEINT_S:
				# Down, up on its toes, and nothing.
				squash = 0.26 * sin(beat(_clock, 0.1, 0.8) * PI) - 0.13 * sin(beat(_clock, 0.8, 1.4) * PI)
			else:
				squash = 0.28 * smoothstep(0.0, 0.5, _clock - (FEINT_S if plan.id == "feint" else 0.0))
				roll = sin(_clock * 26.0) * 0.035 * float(left < 0.7)
			if left <= 0.0:
				go(Stage.PLAY)
				_clock = -left
				_bump()
		Stage.PLAY:
			var all := air_s()
			var share := clampf(_clock / all, 0.0, 1.0)
			at.y = lift_m(_clock, all)
			squash = -0.13 * (1.0 - smoothstep(0.0, 0.16, share)) + 0.05 * sin(share * PI)
			tuck = sin(share * PI)
			match plan.id:
				"spin":
					spin = TAU * smoothstep(0.12, 0.88, share)
				"wave":
					wave = smoothstep(0.28, 0.38, share) - smoothstep(0.68, 0.78, share)
				"helmet":
					at += _to_helmet() * smoothstep(0.0, 1.0, share)
				"round":
					at = round_the_moon(share)
					lean = -TAU * share
				"asleep":
					asleep = share > 0.52
					roll = 1.35 * smoothstep(0.52, 0.95, share)
			if share >= 1.0 and not was_down:
				was_down = true
				_bump()
			if read_ms < 0:
				var auto := MinigameSettings.mode() == MinigameSettings.Mode.OFF
				watch.button.visible = not auto
				watch.show_time(_clock, not auto)
				if (auto and share >= 1.0) or _clock > all + words().forget_s:
					press()
			if share >= 1.0:
				# Down again. It waits for the watch with its head on one side.
				squash = 0.2 * (1.0 - smoothstep(0.0, 0.3, _clock - all))
				if _answered:
					watch.close()
					show_reply(at + Vector3.UP * 1.5)
		Stage.SHOW:
			var bounce := absf(sin(_clock * 6.0)) * 0.13 * float(good and _clock < 1.6)
			at.y = bounce
			squash = -bounce * 0.5
			wave = float(good and _clock < 1.6 and plan.id in ["plain", "wave", "feint"])
			if plan.id == "helmet":
				wave = 0.0
				at = _to_helmet()
				if _clock > HELMET_S:
					var back := beat(_clock, HELMET_S, SHOW_S)
					at = at * (1.0 - back) + Vector3.UP * sin(back * PI) * 0.5
			elif plan.id == "asleep":
				var up := beat(_clock, 0.9, 1.15)
				asleep = up == 0.0
				roll = 1.35 * (1.0 - up)
				at.y = sin(beat(_clock, 0.9, 1.5) * PI) * 0.45
			if _clock > SHOW_S:
				finish()
	if stage != Stage.PLAY:
		was_down = false
		_answered = _answered and is_playing()
	_pose(delta, at, squash, lean, roll, spin, asleep, wave, tuck, near)


func _to_helmet() -> Vector3:
	return hub.walker.global_position + Vector3.UP * HELMET_M - global_position


func _pose(delta: float, at: Vector3, squash: float, lean: float, roll: float, spin: float, asleep: bool, wave: float, tuck: float, near: bool) -> void:
	var calm := GameSettings.reduced_effects()
	# Out from under somebody's feet.
	var want := Vector3.ZERO
	if stage in [Stage.IDLE, Stage.READY] and distance() < 1.0:
		want = global_position - hub.walker.global_position
		want.y = 0.0
		want = (want.normalized() if want.length() > 0.05 else Vector3.RIGHT) * 1.1
	_aside = _aside.lerp(want, 1.0 - exp(-6.0 * delta))
	var idle_turn := REST + (0.0 if calm else sin(_life * 0.5) * 0.9)
	_turn = MeetingsView.move_toward_angle(_turn, heading(global_position + _aside, idle_turn), delta * TURN_RAD_S)
	rig.position = _aside + at
	# It rolls over about its middle, not about its feet.
	var middle := Vector3.UP * 5.5 * SCALE
	var turned := Basis(Vector3.UP, _turn + spin) * Basis(Vector3.RIGHT, lean) * Basis(Vector3.BACK, roll)
	rig.basis = turned.scaled_local(Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5) * SCALE)
	rig.position += middle * 0.9 - turned * middle * 0.9 if absf(roll) > 0.1 or lean != 0.0 else Vector3.ZERO
	_spot = rig.position
	var shut := asleep or (blinks() and stage != Stage.PLAY)
	_eyes.visible = not shut
	_shut.visible = shut
	var tilt := 0.0 if calm else sin(_life * 0.9) * 0.07
	if stage == Stage.PLAY and read_ms < 0 and was_down:
		tilt = 0.32
	_head.rotation = Vector3(-0.1 if near else sin(_life * 0.7) * 0.1, 0.0 if near else sin(_life * 0.83) * 0.4, tilt)
	for i: int in 2:
		var s := float(i * 2 - 1)
		var flick := maxf(sin(_life * 1.7 + i * 2.1) - 0.93, 0.0) * 5.0
		_ears[i].rotation = Vector3(-0.1 + tuck * 0.25, s * -0.18, s * (-0.24 + flick - tuck * 0.12 + (0.35 if asleep else 0.0)))
		_feet[i].rotation.x = -tuck * 0.75
		_feet[i].position.y = -tuck * 0.9
		var swing := 0.35 + tuck * 0.5
		_paws[i].rotation = Vector3(swing, 0, s * 0.18)
	if wave > 0.0:
		_paws[1].rotation = Vector3(0.3, 0, lerpf(0.18, 2.45 + sin(_life * 11.0) * 0.4, wave))
	_tail.rotation = Vector3(-tuck * 0.5, sin(_life * 1.9) * 0.22, 0)


func _bump() -> void:
	var own := hub as OwnMoonHub
	if own != null:
		own._thump()


## Close enough for its face, and far enough for all of the hop. For the long one the whole moon is in the picture.
func view_m() -> float:
	if plan.get("id", "") == "round" and stage in [Stage.PLAY, Stage.SHOW]:
		return lerpf(9.5, OwnMoonHub.VIEW_M, sin(clampf(_clock / air_s(), 0.0, 1.0) * PI) if stage == Stage.PLAY else 0.0)
	var top := 0.5 * MoonGravity.OWN_FALL_MPS2 * pow(air_s() * 0.5, 2)
	return 7.5 + top * 1.5 * smoothstep(0.0, 1.0, _clock) if stage == Stage.PLAY else 7.5 + top * 0.6


func _aim(camera: IsoCamera, share: float) -> void:
	var eye := camera as OwnMoonHub.Eye
	if eye == null:
		return
	eye.close = share
	var here := global_position + Vector3.UP * 1.0
	if plan.get("id", "") != "round":
		here += Vector3(_spot.x, _spot.y * 0.55, _spot.z)
	elif stage == Stage.PLAY:
		here = here.lerp(OwnMoonHub.LOOK_AT, sin(clampf(_clock / air_s(), 0.0, 1.0) * PI))
	# The words are at the bottom, so the mouse stands a little higher.
	eye.spot = here - Vector3.UP * 0.6
