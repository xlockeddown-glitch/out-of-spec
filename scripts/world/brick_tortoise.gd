class_name BrickTortoise
extends RoomAnimal
## The tortoise of Hairbreadth. It shows the bricks on its back, sneezes them off, and one puts them back in order from
## the head to the tail.

const Models: GDScript = preload("res://scripts/world/brick_tortoise_models.gd")
const HOME := Vector3(-10.3, 0.0, 2.3)
const LOOK: float = 0.18
const SNEEZE_S: float = 1.5
const FALL_AT_S: float = 0.75
const FALL_S: float = 0.7
const SHOW_S: float = 3.4
const TOP_M: float = 0.755
const ROW_M: float = 0.225
const ASIDE_M := Vector2(-0.95, 1.25)
const ASIDE_MPS: float = 1.7
const FREE_X := Vector2(-11.3, -8.5)
## Where the bricks land, from the tortoise.
const SPOTS: Array[Vector3] = [Vector3(0.12, 0, 1.75), Vector3(1.25, 0, 0.75), Vector3(-1.2, 0, 1.0), Vector3(1.3, 0, -0.45)]

var bricks: Array[MeshInstance3D] = []
var brick_clicks: Array[Clickable] = []
## The bricks put back so far, from the head on.
var picks: Array[int] = []
var _rig: Node3D
var _head: Node3D
var _face: Node3D
var _face_shut: Node3D
var _legs: Array[Node3D] = []
var _flying: Dictionary[int, Array] = {} # which brick: [from, to, seconds so far, height]
var _look_rad: float = 0.0
## How far it has to walk to the side, along ACROSS from HOME, so that the player does not stand in the way of its back.
var _aside: float = 0.0
var _shuffles: bool = false


## It goes to one side when the player would hide it, and home when nobody is there.
func _step_aside(delta: float) -> void:
	if stage == Stage.IDLE:
		if player().global_position.distance_to(HOME) > 2.2 and not is_hidden_at(HOME):
			_aside = 0.0
	elif _clock <= delta and stage in [Stage.READY, Stage.SHOW] and is_hidden_at(global_position):
		var by := (player().global_position - HOME).dot(ACROSS)
		_aside = by + CLEAR_M if by + CLEAR_M <= ASIDE_M.y else maxf(by - CLEAR_M, ASIDE_M.x)
	var to := HOME + ACROSS * _aside
	_shuffles = position.distance_to(to) > 0.01
	position = position.move_toward(to, ASIDE_MPS * delta)


func _init(in_scene: WalkAreaScene) -> void:
	super(in_scene, "brick_tortoise", HOME)
	near_m = 2.6
	settle(Vector3(1.3, 1.4, 1.6))


func _ready() -> void:
	_rig = Node3D.new()
	_rig.name = "Rig"
	_rig.rotation.y = LOOK
	add_child(_rig)
	Models.piece(_rig, "Shell", Models.shell)
	Models.piece(_rig, "Tail", Models.tail, Vector3(0, 0.28, -0.56))
	for at: Vector3 in [Vector3(0.34, 0, 0.42), Vector3(-0.34, 0, 0.42), Vector3(0.34, 0, -0.42), Vector3(-0.34, 0, -0.42)]:
		_legs.append(Models.piece(_rig, "Leg", Models.leg, at))
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 0.34, 0.62)
	_rig.add_child(_head)
	Models.piece(_head, "Skull", Models.head)
	_face = Models.piece(_head, "Face", Models.face)
	_face_shut = Models.piece(_head, "FaceShut", Models.face_shut)
	for i: int in MoonMeetings.BRICKS:
		bricks.append(Models.piece(_rig, "Brick%d" % i, [Models.brick_0, Models.brick_1, Models.brick_2, Models.brick_3][i]))
		var on := make_click(Vector3.ZERO, Vector3(0.75, 0.8, 0.75), words().lift)
		on.name = "BrickClick%d" % i
		on.clicked.connect(lift.bind(i))
		brick_clicks.append(on)
	MaybeYardProps.solid_box(self, 0.95, 1.5)
	sign = make_sign(1.75)
	make_plan()
	if click != null:
		arm()


func make_plan() -> void:
	super()
	if not bricks.is_empty():
		_put_all()


## Everything back where it belongs, in today's order.
func _put_all() -> void:
	picks.clear()
	_flying.clear()
	for i: int in bricks.size():
		bricks[i].visible = i in plan.order
		if i in plan.order:
			bricks[i].position = slot(plan.order.find(i))
			bricks[i].rotation = Vector3.ZERO


## The place on its back that is number `nth` from the head.
func slot(nth: int) -> Vector3:
	return Vector3(0, TOP_M, 0.5 * ROW_M * (plan.order.size() - 1) - nth * ROW_M)


func spot(which: int) -> Vector3:
	# Between the houses and the canal, wherever it stands.
	var at := SPOTS[plan.falls[plan.order.find(which)]]
	at.x = clampf(position.x + at.x, FREE_X.x, FREE_X.y) - position.x
	return _rig.transform.affine_inverse() * (at + Vector3.UP * 0.01)


func is_down(which: int) -> bool:
	return stage == Stage.CHOOSE and which in plan.order and which not in picks


func arm() -> void:
	super()
	for i: int in brick_clicks.size():
		brick_clicks[i].enabled = is_down(i)
		brick_clicks[i].collision_layer = 8 if is_down(i) else 0


## The brick the key would put back: the nearest one.
func nearest() -> int:
	var best := -1
	var best_d := near_m
	for which: int in plan.order:
		if is_down(which):
			var off := player().global_position - bricks[which].global_position
			off.y = 0.0
			if off.length() < best_d:
				best_d = off.length()
				best = which
	return best


func pick() -> Clickable:
	if stage != Stage.CHOOSE:
		return super()
	var which := nearest()
	return brick_clicks[which] if which >= 0 and is_free() else null


func target() -> Dictionary:
	var out := super()
	if stage == Stage.CHOOSE and not out.is_empty():
		out.at = player().global_position
	return out


func lift(which: int) -> void:
	if not is_down(which) or not is_free():
		return
	var off := player().global_position - bricks[which].global_position
	if Vector2(off.x, off.z).length() > near_m + 0.6:
		tell(too_far())
		return
	_fly(which, slot(picks.size()), 0.55)
	picks.append(which)
	arm()
	scene._hint_dirty = true
	if picks.size() == plan.order.size():
		ask(MoonMeetings.order_code(picks))


func _fly(which: int, to: Vector3, high: float) -> void:
	_flying[which] = [bricks[which].position, to, 0.0, high]


## How long it shows its back.
func look_s() -> float:
	var mode := MinigameSettings.mode()
	return float(words().look_s) * (2.0 if mode == MinigameSettings.Mode.OFF else MinigameSettings.sweet_factor(mode))


func finish() -> void:
	super()
	make_plan()


func _move(delta: float) -> void:
	var calm := GameSettings.reduced_effects()
	sign.visible = shows_sign()
	var lean := 0.0
	var nod := 0.0
	var turned := 0.0
	var out := 0.0
	var step := 0.0
	var rise := 0.0
	var at := Vector3.ZERO
	var spin := LOOK
	var shut := blinks()
	for which: int in _flying.keys():
		var way: Array = _flying[which]
		way[2] += delta
		var share := clampf(way[2] / FALL_S, 0.0, 1.0)
		bricks[which].position = (way[0] as Vector3).lerp(way[1], share) + Vector3.UP * sin(share * PI) * float(way[3])
		bricks[which].rotation.x = 0.0 if calm else -TAU * smoothstep(0.0, 1.0, share)
		if share >= 1.0:
			bricks[which].rotation = Vector3.ZERO
			_flying.erase(which)
	_step_aside(delta)
	if _shuffles:
		step = 0.5
	match stage:
		Stage.IDLE:
			turned = clampf(_to_player(), -0.9, 0.9) if distance() < NOTICE_M else (0.0 if calm else sin(_life * 0.5) * 0.35)
			nod = 0.0 if calm else sin(_life * 1.3) * 0.04
		Stage.READY:
			# One brick after the other hops, from the head to the tail.
			turned = 0.9 * beat(_clock, 0.0, 0.4)
			var each: float = look_s() / plan.order.size()
			for i: int in plan.order.size():
				var hop := 0.0 if calm else sin(beat(_clock, i * each, i * each + minf(each, 0.5)) * PI)
				bricks[plan.order[i]].position = slot(i) + Vector3.UP * hop * 0.2
			if _clock >= look_s():
				go(Stage.PLAY)
		Stage.PLAY:
			nod = _sneeze(_clock)
			shut = _clock > 0.25 and _clock < 1.0
			if _clock >= FALL_AT_S and _clock - delta < FALL_AT_S:
				MeetingsView.puff(self, _head.global_position - global_position + Vector3(0, 0.1, 0.5))
				for which: int in plan.order:
					_fly(which, spot(which), 0.7)
			if _clock >= SNEEZE_S:
				go(Stage.CHOOSE)
				tell(words().choose)
		Stage.CHOOSE:
			turned = clampf(_to_player(), -0.9, 0.9)
			# The next one to put back hops a little: the right one when one plays without games, and else the nearest.
			var hops: int = plan.order[picks.size()] if MinigameSettings.mode() == MinigameSettings.Mode.OFF and picks.size() < plan.order.size() else nearest()
			for which: int in plan.order:
				if not is_down(which) or _flying.has(which):
					continue
				var up := 0.0 if which != hops else (0.1 if calm else 0.05 + absf(sin(_life * 5.0)) * 0.14)
				bricks[which].position = spot(which) + Vector3.UP * up
			if _answered and _flying.is_empty():
				_answered = false
				show_reply(Vector3.UP * 1.3)
				if not good:
					for which: int in plan.order:
						_fly(which, slot(plan.order.find(which)), 0.6)
		Stage.SHOW:
			if not good:
				spin = LOOK + (0.0 if calm else sin(beat(_clock, 0.0, 0.7) * PI * 8.0) * 0.08)
			else:
				match plan.id:
					"spin":
						spin = LOOK + TAU * smoothstep(0.2, 2.2, _clock)
						step = beat(_clock, 0.2, 2.2)
					"lap":
						var way := TAU * smoothstep(0.2, 2.8, _clock)
						at = Vector3(1.0 - cos(way), 0, sin(way)) * 0.42
						spin = LOOK + way
						step = beat(_clock, 0.2, 2.8)
					"asleep":
						out = -0.42 * smoothstep(0.3, 0.9, _clock)
						rise = -0.13 * smoothstep(0.5, 1.1, _clock)
						shut = _clock > 0.3
					"bow":
						lean = 0.16 * sin(beat(_clock, 0.3, 2.4) * PI)
						nod = 0.5 * sin(beat(_clock, 0.3, 2.4) * PI)
						shut = _clock > 0.7 and _clock < 2.0
					"again":
						nod = _sneeze(_clock - 0.5)
						shut = _clock > 0.7 and _clock < 1.5
						var jump := sin(beat(_clock, 1.25, 1.6) * PI) * 0.12
						for i: int in plan.order.size():
							bricks[plan.order[i]].position = slot(i) + Vector3.UP * jump
					"stretch":
						out = 0.14 * sin(beat(_clock, 0.2, 2.9) * PI)
						turned = 2.0 * smoothstep(0.3, 0.9, _clock) * (1.0 - smoothstep(2.3, 2.9, _clock))
						nod = -0.1 + (0.0 if calm else 0.22 * sin(beat(_clock, 1.2, 2.2) * TAU * 2.0))
					"hop":
						rise = 0.28 * sin(beat(_clock, 0.5, 1.0) * PI)
						var late := 0.07 * sin(beat(_clock, 0.9, 1.2) * PI)
						for i: int in plan.order.size():
							bricks[plan.order[i]].position = slot(i) + Vector3.UP * late
			if _clock > SHOW_S:
				finish()
	_rig.position = at + Vector3.UP * (rise if rise > 0.0 else 0.0)
	_rig.rotation = Vector3(lean, spin, 0)
	var dip := minf(rise, 0.0)
	(_rig.get_node(^"Shell") as Node3D).position.y = dip
	(_rig.get_node(^"Tail") as Node3D).position.y = 0.28 + dip
	if dip < 0.0:
		for i: int in plan.order.size():
			bricks[plan.order[i]].position = slot(i) + Vector3.UP * dip
	_look_rad = lerp_angle(_look_rad, turned, 1.0 - exp(-7.0 * delta))
	_head.position = Vector3(0, 0.34 + dip * 0.9, 0.62 + out)
	_head.rotation = Vector3(nod, _look_rad, 0)
	_face.visible = not shut
	_face_shut.visible = shut
	for i: int in 4:
		var swing := 0.0 if step <= 0.0 or step >= 1.0 else sin(_life * 11.0 + (PI if i in [1, 2] else 0.0))
		_legs[i].rotation.x = swing * 0.3
		_legs[i].position.y = maxf(swing, 0.0) * 0.05
		_legs[i].scale = Vector3.ONE * (1.0 + dip * 2.2)
	for which: int in brick_clicks.size():
		brick_clicks[which].position = _rig.transform * bricks[which].position + Vector3.UP * 0.25


## Its head goes back, and then down hard.
static func _sneeze(at: float) -> float:
	return -0.55 * smoothstep(0.0, 0.6, at) + 1.0 * smoothstep(0.64, 0.76, at) - 0.45 * smoothstep(0.9, 1.4, at)


## The turn of the head that looks at the player.
func _to_player() -> float:
	var off := player().global_position - global_position
	return wrapf(atan2(off.x, off.z) - LOOK, -PI, PI)


func view_m() -> float:
	return 7.2


func middle() -> Vector3:
	return global_position + Vector3(0.1, 0.35, 0.3)
