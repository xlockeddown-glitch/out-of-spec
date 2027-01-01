class_name IceBubbleField
extends DriftField
## Frostline's ice bubbles (slice 1052): the belt's daily finds in another coat. They sit on the ground, and one sees
## what is inside before popping one. A popped bubble swells, breaks into shards, and the thing inside leaps up over
## the walker. Everything else is DriftField's.

const Look: GDScript = preload("res://scripts/world/ice_bubble_models.gd")
const MIDDLE_M: float = 0.6
## How big a find is inside its bubble, against how it is over the walker.
const INSIDE: float = 0.66
const POP_S: float = 0.42
## A new bubble only gets solid when the walker is this far from its middle, so nobody gets stuck in one.
const ROOM_M: float = 1.1


func _build_rack() -> void:
	Art.piece(_rack, "Frame", Look.shelf)


func _cover(parent: Node3D, index: int) -> Node3D:
	return Look.shell(parent, index)


func _find(parent: Node3D, kind: String) -> Node3D:
	return Look.find(parent, kind)


func _height() -> float:
	return MIDDLE_M


func _burst(at: Vector3) -> void:
	Look.burst(self, at)


func _clear() -> bool:
	return true


func _add_lump(index: int) -> void:
	super(index)
	var lump: Lump = lumps[-1]
	Art.piece(lump.root, "Frost", Look.frost_ring)
	# One walks round a bubble, not through it.
	var solid := StaticBody3D.new()
	solid.name = "Solid"
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = 0.5
	shape.shape.height = 1.2
	shape.position.y = MIDDLE_M
	shape.disabled = true
	solid.add_child(shape)
	lump.root.add_child(solid)


func lay_out() -> void:
	super()
	for lump: Lump in lumps:
		lump.root.get_node("Solid/Shape").set_deferred(&"disabled", true)


## A bubble stays where it is; what is inside turns a little to each side.
func _float() -> void:
	var still := GameSettings.reduced_effects()
	for i: int in lumps.size():
		var lump := lumps[i]
		var whole: bool = not lump.gone and lump.show_s < 0.0
		var shape: CollisionShape3D = lump.root.get_node("Solid/Shape")
		if shape.disabled == whole and (not whole or hub.walker != null and _distance(lump.home) > ROOM_M):
			shape.set_deferred(&"disabled", not whole)
		if not whole:
			continue
		var t: float = 0.0 if still else _life
		lump.root.position = lump.home
		lump.body.position = Vector3.UP * MIDDLE_M
		lump.body.rotation = Vector3.ZERO
		lump.dust.scale = Vector3.ONE
		lump.find.scale = Vector3.ONE * INSIDE
		lump.find.position.y = 0.03 * sin(t * 1.1 + i * 1.7)
		lump.find.rotation = Vector3(0, Art.FRONT_TURN + 0.4 * sin(t * 0.7 + i * 2.0), 0)


func _show(lump: Lump, delta: float) -> void:
	var was := lump.show_s
	lump.show_s += delta
	var now := lump.show_s
	var calm := GameSettings.reduced_effects()
	if now < POP_S:
		if not calm:
			var swell := now / POP_S
			lump.dust.scale = Vector3(1.0 + 0.14 * swell + 0.05 * sin(now * 40.0), 1.0 + 0.14 * swell - 0.05 * sin(now * 40.0), 1.0 + 0.14 * swell)
		return
	if was < POP_S:
		lump.dust.visible = false
		lump.find.position = Vector3.ZERO
		lump.find.rotation = Vector3.ZERO
		_burst(lump.body.global_position)
		hub._toast(lump.line)
	var up := 1.0 if calm else MoonAnimal.beat(now, POP_S, SHAKE_S)
	var over := hub.walker.global_position + Vector3.UP * OVER_M
	lump.body.global_position = lump.from.lerp(over, up) + Vector3.UP * 0.9 * sin(up * PI)
	lump.find.scale = Vector3.ONE * lerpf(INSIDE, 1.0, up)
	if up < 1.0:
		# One whole turn on the way up.
		lump.body.global_rotation = Vector3(0, Art.FRONT_TURN + TAU * up, 0)
		return
	_hold(lump, now)
