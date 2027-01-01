extends WalkerModel
## The seat travels with its passenger. Both disappear together, even if the
## tractor is replaced while changing scenes or making another player's rover.

const ORANGE := Color("#ff8748")
const GOLD := Color("#ffc857")
const TEAL := Color("#408992")
const STEEL := Color("#4a5068")
## Where the main characters' feet and hands go, in the figure's own units: the tread and the handle of
## the jump seat, and the steering wheel of the golf cart.
const TREAD_Y: float = -0.05
const HANDLE := Vector3(0.25, 0.445, -0.36)
const WHEEL := Vector3(0.29, 0.36, -0.315)

var seat := Node3D.new()
var rover: RoverController
var seat_index: int = -1
var _bracket := Node3D.new()
var _last_height: float = INF
var _spring: float = 0.0
var _lean: float = 0.0
var _turn: float = 0.0
var _standing: WalkerModel
var _boarding_s: float = 0.0
## What the right hand of a main character holds, mirrored for the left. ZERO is the lap.
var _holds_at := HANDLE


func _init(body_id: String = "") -> void:
	super("", body_id)
	set_seated(true)
	seat.name = &"JumpSeat"
	_figure.add_child(seat)
	# The grip and tread fit the rider. The bracket still fits the tractor.
	_bracket.scale = Vector3.ONE / FIGURE_SCALE
	_part(&"Cushion", Vector3(0, -0.08, 0.11), Vector3(0.86, 0.16, 0.66), TEAL)
	_part(&"Pan", Vector3(0, -0.16, 0.11), Vector3(0.9, 0.08, 0.69), ORANGE)
	# A thin shell behind the pad clears the drum on the rear deck.
	_part(&"Back", Vector3(0, 0.16, 0.45), Vector3(0.86, 0.56, 0.06), ORANGE)
	_part(&"Pad", Vector3(0, 0.22, 0.41), Vector3(0.76, 0.36, 0.06), TEAL)
	_part(&"Step", Vector3(0, -0.12, -0.44), Vector3(1.06, 0.1, 0.53), GOLD)
	_part(&"Tread", Vector3(0, -0.07, -0.45), Vector3(0.72, 0.04, 0.49), STEEL)
	for side: float in [-0.49, 0.49]:
		_part(&"Post", Vector3(side, 0.18, -0.36), Vector3(0.075, 0.56, 0.075), ORANGE)
	_part(&"Handle", Vector3(0, 0.445, -0.36), Vector3(1.06, 0.08, 0.08), GOLD)
	_part(&"Grip", Vector3(0, 0.445, -0.36), Vector3(0.84, 0.09, 0.09), STEEL)
	seat.add_child(_bracket)


## The seat is there for whoever sits on it, also when it changes its body.
func set_seated(on: bool) -> void:
	if on == is_seated():
		return
	super(on)
	if not on:
		return
	if _hero != null:
		_hero.rest_feet(TREAD_Y)
	else:
		# Only jump seats have a tread. Turn the soles flat under the knees.
		for side: int in 2:
			var leg: MeshInstance3D = _legs[side]
			leg.scale = Vector3.ONE
			leg.position.y = 0.16
			for boot: Node3D in [leg.get_child(0), leg.get_child(1)]:
				boot.rotation.x = -PI / 2.0
				boot.position = Vector3(0, -0.18, 0.09)
			pose_arm(side, 0.84, 0.0, 1.36, 0.0)
	_hem.scale = Vector3(1.0, 0.56, 0.73)
	_hem.position.y = COLLAR_M * (1.0 - _hem.scale.y)
	_sit()


func _part(label: StringName, at: Vector3, size: Vector3, color: Color, parent: Node3D = seat) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = CuteLook.box_mesh(size, 0.38)
	part.material_override = TunnelLook.flat_mat(color)
	part.position = at
	parent.add_child(part)


func follow(tractor: Node3D, slot: int) -> void:
	rover = tractor as RoverController
	seat.visible = rover != null
	if tractor is GolfCart or tractor is WalkerModel:
		var bike: bool = tractor is WalkerModel
		var hips := Motorcycle.SIDECAR_SEAT if bike else GolfCart.SEAT
		var size: float = Motorcycle.SIDECAR_SCALE if bike else 0.78
		if slot < 0:
			hips.x *= -1
		var under: Transform3D = tractor.global_transform if bike else tractor.body.global_transform
		global_transform = under.translated_local(hips).scaled_local(Vector3.ONE * size)
		if _hero != null:
			_settle_in(-0.2 / size / FIGURE_SCALE, WHEEL if slot < 0 else Vector3.ZERO)
			_turn = 0.0
			return
		for side: int in 2:
			pose_arm(side, 0.84 if slot < 0 else 0.48, 0, 1.36 if slot < 0 else 0.96, 0)
			var boot := _legs[side].get_child(1) as MeshInstance3D
			var sole := (_figure.transform * _legs[side].transform * boot.transform * boot.get_aabb()).position.y
			_legs[side].position.y += (-0.2 / size - sole) / FIGURE_SCALE
		_turn = 0.0
		return
	if not tractor is RoverController:
		return
	if _hero != null:
		_settle_in(TREAD_Y, HANDLE)
	if slot != seat_index:
		seat_index = slot
		for old: Node in _bracket.get_children():
			old.free()
		# Reach the cab above the power unit or the tallest tyres.
		if slot == 2:
			_part(&"Mount", Vector3(0, -0.16, 0.53), Vector3(0.26, 0.1, 1.08), STEEL, _bracket)
		else:
			var side: float = -1.0 if slot == 0 else 1.0
			_part(&"Mount", Vector3(side * 0.43, -0.015, 0.79), Vector3(0.98, 0.09, 0.18), STEEL, _bracket)
			_part(&"Elbow", Vector3(0, -0.1, 0.79), Vector3(0.14, 0.24, 0.16), GOLD, _bracket)
			_part(&"Socket", Vector3(0, -0.19, 0.48), Vector3(0.16, 0.12, 0.8), GOLD, _bracket)
	global_transform = tractor.passenger_place(slot)
	# The cab rolls out of a bend. Lean back into it, reversed when facing aft.
	_turn = tractor._lean_roll * (0.36 if slot == 2 else -0.36)
	if _name_tag != null:
		var above: Vector3 = global_basis.y * 1.2
		_name_tag.global_position = global_position + above + Vector3.UP * (0.64 + _name_tag.lift_m)


## Feet on a floor `low` over the seat and hands round `held`, for a main character.
func _settle_in(low: float, held: Vector3) -> void:
	if _hero.floor_y != low or _holds_at != held:
		_holds_at = held
		_hero.rest_feet(low)
		_sit()


## The waders include their own soles, so they follow the boots.
func _wear_cute(slot: StringName, part_id: StringName) -> void:
	super(slot, part_id)
	if _hero == null and slot == Loadout.LOWER and part_id == &"botanist_waders":
		for leg: MeshInstance3D in _legs:
			var shoe: Node3D = leg.get_child(0)
			var wader: Node3D = leg.get_child(-1)
			wader.transform = shoe.transform.translated_local(Vector3(0, 0.34, 0.04))


## Use the previous walker for one short step beside the tractor. A late
## join sees the seated pose straight away. No interpolation through air.
func board(last: WalkerModel, at: Vector3, middle: Vector3) -> void:
	if not at.is_finite():
		last.hide()
		last.queue_free()
		return
	_standing = last
	if last.get_parent() != get_parent():
		last.reparent(get_parent())
	last.speed_mps = 0.0
	last.global_position = at
	last.look_at(Vector3(middle.x, at.y, middle.z))
	last.reset_physics_interpolation()
	_boarding_s = 0.12
	hide()


func _exit_tree() -> void:
	if is_instance_valid(_standing):
		_standing.queue_free()


func _process(delta: float) -> void:
	if GameClock.paused or get_tree().paused:
		return
	if _standing != null:
		_boarding_s -= delta
		if _boarding_s > 0.0:
			return
		_standing.hide()
		_standing.queue_free()
		_standing = null
		reset_physics_interpolation()
		show()
	var height: float = global_position.y
	if GameSettings.reduced_effects() or not is_finite(_last_height):
		_lean = 0.0
		_spring = 0.0
	else:
		var ease: float = 1.0 - exp(-12.0 * delta)
		_lean = lerpf(_lean, _turn, ease)
		_spring = lerpf(_spring, clampf((_last_height - height) / maxf(delta, 0.001) * 0.03, -0.016, 0.016), ease)
	_last_height = height
	_sit()


## Give at the waist. The hips and boots stay planted.
func _sit() -> void:
	var pose := Basis(Vector3.BACK, _lean).scaled_local(Vector3(1, 1.0 + _spring, 1))
	_bend_over(pose)
	for side: int in 2 if _hero != null else 0:
		_hold(side, _holds_at * Vector3(1.0 if side == 1 else -1.0, 1, 1))


## Turns everything above the hips to `pose` about the hips.
func _bend_over(pose: Basis) -> void:
	var hips := Vector3.UP * 0.54
	var up := Vector3.ZERO
	if _hero != null:
		hips = Vector3.UP * (HIP_VOXELS * VOXEL_M)
		up = Vector3.UP * _hero.number("sit_up")
	_upper.transform = Transform3D(pose, up - pose * hips)
	_place_coat()


## Puts a hand of a main character round `point` in the figure, or in its lap for ZERO.
func _hold(side: int, point: Vector3) -> void:
	var hands := _motion as HeroMotion
	if point == Vector3.ZERO:
		hands.lay_hand(self, side, _hero.lap(side))
	else:
		hands.grip(self, side, point)
