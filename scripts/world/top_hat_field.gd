class_name TopHatField
extends DriftField
## Hullabaloo's top hats (slice 1056): the belt's daily finds in another coat. Each hat stands on a painted tub and hops
## now and then, because there is something under it. Lifted, it somersaults away in a cloud of confetti, and the thing
## under it leaps up over the walker. Everything else is DriftField's.

const Look: GDScript = preload("res://scripts/world/top_hat_models.gd")
## Right and away, in the town's own directions [PLACEHOLDER]: outside the wall, by the right gate.
const SHELF_AT := Vector2(18.6, 10.6)
const HAT_FIELD_M: float = 28.0
## The open ground round the town's wall, as (right, away, how wide from there) [PLACEHOLDER]. Inside the wall people walk
## about, and everything there has a key of its own. Here a hat is in nobody's way, and no
## sign hides it: test_top_hats.gd measures both.
const OPEN_GROUND: Array[Vector3] = [
	Vector3(19.9, -10, 1), Vector3(16, -17, 3.1), Vector3(18.5, -14, 2.2), Vector3(12.5, -18.5, 1.6),
	Vector3(3, -24, 2.5), Vector3(-6.5, -24, 1.7), Vector3(-7.5, -22, 1.6), Vector3(-19, -14, 3.3),
	Vector3(-21, -9, 2.5), Vector3(-23, -5.6, 2.2), Vector3(-21.8, 10.6, 2.3), Vector3(-23, 8, 2),
	Vector3(-15.4, 17.8, 1.35), Vector3(-15, 19.5, 1.8), Vector3(2, 24, 1.8), Vector3(6.5, 24.6, 1.2),
	Vector3(16, 18, 2.8), Vector3(18, 14, 2),
]
## How big a find is under its hat, against how it is over the walker.
const UNDER: float = 0.55
const LIFT_S: float = 0.36
const GONE_S: float = 1.15
## Every so often a hat hops.
const HOP_EVERY_S: float = 4.6
const HOP_S: float = 0.7


func _init(in_hub: PhobosHub) -> void:
	super(in_hub, Shuttle.HULLABALOO, HullabalooTown.spot(SHELF_AT))
	_rack.rotation_degrees.y = HullabalooTown.TURN_DEG


func _build_rack() -> void:
	Art.piece(_rack, "Frame", Look.hat_shelf)


func _cover(parent: Node3D, index: int) -> Node3D:
	return Look.hat(parent, index)


func _find(parent: Node3D, kind: String) -> Node3D:
	return Look.find(parent, kind)


func _height() -> float:
	return Look.TUB_HIGH


func _burst(at: Vector3) -> void:
	Look.burst(self, at)


func _field_m() -> float:
	return HAT_FIELD_M


func _add_lump(index: int) -> void:
	super(index)
	var lump: Lump = lumps[-1]
	var tub: Node3D = Art.piece(lump.root, "Tub", Look.hat_tub)
	tub.rotation.y = Art.FRONT_TURN
	_add_solid(lump, 1.2)


## On the zip line both hands are full.
func is_free() -> bool:
	return super() and not (hub as HullabalooHub).zip_line.riding and not CoopWalkers.is_riding(GameState.local_player_id)


## World (x, z) as right and away.
static func flat(at: Vector2) -> Vector2:
	return Vector2(at.x, -at.y).rotated(-deg_to_rad(HullabalooTown.TURN_DEG))


func free_ground() -> Callable:
	return func(at: Vector2) -> bool:
		var here := flat(at)
		return here.distance_to(SHELF_AT) >= RACK_REACH_M + REACH_M \
				and OPEN_GROUND.any(func(ring: Vector3) -> bool: return here.distance_to(Vector2(ring.x, ring.y)) <= ring.z)


## A hat stays where it is, and hops now and then.
func _float() -> void:
	var still := GameSettings.reduced_effects()
	for i: int in lumps.size():
		var lump := lumps[i]
		var whole: bool = not lump.gone and lump.show_s < 0.0
		_keep_solid(lump, whole)
		if not whole:
			continue
		var t: float = INF if still else fmod(_life + i * 1.9, HOP_EVERY_S)
		var hop := sin(clampf(t / HOP_S, 0.0, 1.0) * TAU * 1.5) if t < HOP_S else 0.0
		lump.root.position = lump.home
		lump.body.position = Vector3.UP * Look.TUB_HIGH
		lump.body.rotation = Vector3(0, Art.FRONT_TURN, 0)
		lump.dust.position = Vector3(0, 0.13 * absf(hop), 0)
		lump.dust.rotation = Vector3(0, 0, 0.17 * hop)
		lump.dust.scale = Vector3.ONE
		lump.find.scale = Vector3.ONE * UNDER
		lump.find.position = Vector3.UP * 0.34
		lump.find.rotation = Vector3.ZERO
		(lump.root.get_node("Tub") as Node3D).scale = Vector3.ONE


func _show(lump: Lump, delta: float) -> void:
	var was := lump.show_s
	lump.show_s += delta
	var now := lump.show_s
	var calm := GameSettings.reduced_effects()
	if now < LIFT_S:
		if not calm:
			lump.dust.rotation.z = sin(now * 42.0) * 0.16
			lump.dust.position.y = 0.05 * absf(sin(now * 42.0))
		return
	if was < LIFT_S:
		lump.find.visible = true
		lump.find.position = Vector3.ZERO
		_burst(lump.root.global_position + Vector3.UP * 1.1)
		hub._toast(lump.line)
	_fly(lump, now)
	(lump.root.get_node("Tub") as Node3D).scale = Vector3.ONE * maxf(1.0 - MoonAnimal.beat(now, KEEP_S, DONE_S), 0.01)
	var up := 1.0 if calm else MoonAnimal.beat(now, LIFT_S, SHAKE_S)
	var over := hub.walker.global_position + Vector3.UP * OVER_M
	lump.body.global_position = lump.from.lerp(over, up) + Vector3.UP * 0.7 * sin(up * PI)
	lump.find.scale = Vector3.ONE * lerpf(UNDER, 1.0, up)
	if up < 1.0:
		# One whole turn on the way up.
		lump.body.global_rotation = Vector3(0, Art.FRONT_TURN + TAU * up, 0)
		return
	_hold(lump, now)


## The hat turns over and over, away from the walker, and is gone.
func _fly(lump: Lump, now: float) -> void:
	if now >= GONE_S or GameSettings.reduced_effects():
		lump.dust.visible = false
		return
	var t := (now - LIFT_S) / (GONE_S - LIFT_S)
	var away := lump.home - hub.walker.global_position
	away.y = 0.0
	away = away.normalized() * 1.5
	lump.dust.global_basis = Basis(Vector3.UP, Art.FRONT_TURN) * Basis(Vector3.FORWARD, TAU * 1.5 * t) * Basis.from_scale(Vector3.ONE * (1.0 - 0.97 * smoothstep(0.7, 1.0, t)))
	lump.dust.global_position = lump.from + away * t + Vector3.UP * (4.6 * t - 2.8 * t * t)
