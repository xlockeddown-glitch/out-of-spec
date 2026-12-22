class_name WalkerModel
extends Node3D
## The Remote Operator on foot. In the cute look a scruffy field tech with a hood, goggles,
## a scarf and a big pack with a gauge (OperatorArt). In the classic look original voxels in code: a
## colored suit, gray boots, a dark pack, teal visor [PLACEHOLDER]. Faces -Z with the origin
## at the feet when standing and at the hips when seated. WalkerMotion moves its joints.

const VOXEL_M: float = 0.2
## The host's suit, and the solo one: blue, the opposite of the orange ground of Mars.
const SUIT := Color("#4a86dc")
## Guests' suits, in order of preference [PLACEHOLDER]. They differ in lightness
## as well as hue, and none is teal, amber or red, which the HUD uses.
const GUEST_SUITS: Array[Color] = [Color("#a62f78"), Color("#d9b8f2"), Color("#2f7a3a"), Color("#e8e6df")]
const DARK := Color("#1d222b")
## Boots, lighter than the dark gear so they read against the ground [PLACEHOLDER].
const BOOT := Color("#6b7686")
const VISOR := Color("#38e1c6")
const GEAR := Color("#3a4250")
const MAST := Color("#c8ccd2")
## The two legs swap this often, in meters walked [PLACEHOLDER].
const STEP_M: float = 0.7
const SWING_M: float = 0.2
## Arms swing against the legs, this many radians at most [PLACEHOLDER].
const ARM_SWING: float = 0.45

## Every size and angle from here to METER_LEAN_RAD is a [PLACEHOLDER].
## Standing hip height in voxels and seated joint angles.
const HIP_VOXELS: float = 3.0
const CUTE_HIP_VOXELS: float = 2.3
const CUTE_BOOT := Color("#7d5540")
## The middle of a glove, down from the shoulder or, on the cute figure, from the elbow.
const PALM := Vector3(0.0, -2.0, 0.0)
const CUTE_PALM := Vector3(0.0, -1.2, 0.0)
## The name tag, the same on the farm, in a cave and on a moon: as big as the words of a signal,
## and between the tallest hat and a signal (PingMarkers.HEAD_M). It never bobs [PLACEHOLDER].
const NAME_TAG_M: float = 2.3
const NAME_TAG_PIXEL: float = WatchBoard.FARM_PIXEL
## The same for somebody in the dome, seen from a few metres off.
const NAME_TAG_CLOSE_M: float = 1.92
const NAME_TAG_CLOSE_PIXEL: float = WatchBoard.DOME_PIXEL
const NAME_TAG_FONT: int = 28
const NAME_TAG_OUTLINE: int = 10
## Everyone with a name tag. Where two would cover each other on the screen, the later one in the
## scene stands a row higher, and keeps it until they are this far clear [PLACEHOLDER].
const NAMED: StringName = &"named_walkers"
const ROW_M: float = 0.42
const CLEAR_M: float = 0.3
const LIFT_PER_S: float = 10.0
## The size of the pack on a seat, so it fits between the deck, the backrest and the fuel can.
const SEATED_PACK := Vector3(0.49, 0.58, 0.54)
## How much of their length coats keep on a seat, so the hem clears it, and the height they hang from.
const SEATED_HEM: float = 0.75
const COLLAR_M: float = 0.9
## The big round boots would sink into a seat by this much.
const SEATED_BOOT_LIFT_M: float = 0.07
const SEATED_LEG_RAD: float = PI / 2.0
const SEATED_ARM_RAD: float = 0.35
## The bend of the cute figure's elbows at rest, and more of it on a steering wheel.
const ELBOW_RAD: float = 0.16
const SEATED_ELBOW_RAD: float = 0.75
## The meter leans back this much from upright, so its screen faces the reader.
const METER_LEAN_RAD: float = 0.35
## The dial on the pack leans back to face the high camera, as it is drawn in the model.
const DIAL_TILT_RAD: float = 0.3
## A suit this bright counts as pale.
const PALE: float = 0.55
const CLASSIC_METER: String = "res://assets/voxels/field_meter_fm3.glb"
## A reading of any of these counts raises the meter (GameState.action_counts).
const READINGS: Array[String] = [GameState.READ_PROBE_COUNT, GameState.BATTERY_CHECK_COUNT, GameState.FUEL_DIP_COUNT]

var speed_mps: float = 0.0

var _seated: bool = false
var _hip_voxels: float = HIP_VOXELS
## The look it was built in.
var _cute: bool = CuteLook.enabled()
var _leg_y: float
var _shadow: Node3D
var _upper: Node3D = Node3D.new()
var _legs: Array[MeshInstance3D] = []
var _arms: Array[Node3D] = []
var _suit_materials: Array[StandardMaterial3D] = []
var _pads_materials: Array[StandardMaterial3D] = []
var _suit: Color = SUIT
## The picker's parts, and the boxes they add (Loadout). The defaults add none.
var _parts: Dictionary = Loadout.default_parts()
var _dressing: Array[MeshInstance3D] = []
var _coat_color_id: String = ""
var _coat_root: Node3D = null
## The sleeves of the coat in a personal color, on the arms of the cute figure.
var _coat_sleeves: Array[MeshInstance3D] = []
var _name_tag: Label3D = null
var _seen_close: bool = false
## How far the tag is up, and is going up, to clear the others.
var _tag_lift_m: float = 0.0
var _tag_row_m: float = 0.0
var _carrier: String
var _fuel_can: Node3D
var _motion := WalkerMotion.new()
## Joints of the cute figure, null in the classic look: the head turns on the neck, and the
## pack rocks on the shoulders with a wrench loose in its holster.
var _head: Node3D = null
var _pack: Node3D = null
## Holds the coat, coverall or vest in the cute look.
var _hem: Node3D = null
var _elbows: Array[Node3D] = []
var _wrench: Node3D = null
## The needle of the dial on the pack.
var _needle: Node3D = null
var _eyes: Array[MeshInstance3D] = []
## The goggles and the hair that blows out of the hood. Hats cover both.
var _under_hats: Array[MeshInstance3D] = []
## What the hands hold hangs here, in the middle of each glove.
var _hands: Array[Node3D] = []
## The meter it reads, in its left hand. Made when it is first shown.
var _meter: Node3D = null
var _readings: int = 0


func _init(player_id: String = "") -> void:
	add_child(_upper)
	if _cute:
		_build_cute()
	else:
		_build_classic()
	# Only walkers have a carrier. Seated passengers and picker previews do not.
	if player_id != "":
		_carrier = player_id
		GameState.fuel_changed.connect(_refresh_can)
		GameState.farm_loaded.connect(_refresh_can)
		GameState.farm_loaded.connect(_forget_readings)
		_refresh_can()
		_forget_readings()


## Hangs the modelled parts on the joints they move with. A part stands at its own joint,
## measured from the ground, and the upper body's voxels sit lower on the short legs.
func _build_cute() -> void:
	_hip_voxels = CUTE_HIP_VOXELS
	_upper.position.y = _upper_rest_y()
	for side: int in 2:
		var end: String = OperatorArt.SIDES[side]
		var leg: MeshInstance3D = _dyed(OperatorArt.made("leg%s_suit" % end))
		add_child(leg)
		_leg_y = leg.position.y
		for piece: String in ["boot%s", "boot%s_detail", "leg%s_detail"]:
			leg.add_child(OperatorArt.made(piece % end, leg.position))
		_legs.append(leg)
		var shoulder: Vector3 = _shoulder(side)
		var arm: Node3D = _joint(_upper, "Arm" + end, shoulder + _upper_from_ground())
		arm.add_child(_dyed(OperatorArt.made("arm%s_suit" % end, shoulder)))
		arm.add_child(OperatorArt.made("arm%s_detail" % end, shoulder))
		_arms.append(arm)
		var bend: Vector3 = _bend(side)
		var elbow: Node3D = _joint(arm, "Elbow" + end, bend - shoulder)
		elbow.add_child(_dyed(OperatorArt.made("forearm%s_suit" % end, bend)))
		elbow.add_child(OperatorArt.made("forearm%s_detail" % end, bend))
		elbow.rotation.x = ELBOW_RAD
		_elbows.append(elbow)
		_hands.append(_joint(elbow, "Hand" + end, CUTE_PALM * VOXEL_M))
	var trunk: Vector3 = -_upper_from_ground()
	_upper.add_child(_dyed(OperatorArt.made("torso_suit", trunk)))
	_upper.add_child(OperatorArt.made("torso_detail", trunk))
	_upper.add_child(OperatorArt.made("scarf", trunk))
	var neck: Vector3 = OperatorArt.at("hood_suit")
	_head = _joint(_upper, "Head", neck - trunk)
	_head.add_child(_dyed(OperatorArt.made("hood_suit", neck)))
	_head.add_child(OperatorArt.made("head_detail", neck))
	for bare: String in ["goggles", "hair_out"]:
		_under_hats.append(OperatorArt.made(bare, neck))
		_head.add_child(_under_hats[-1])
	for look: String in ["eyes", "eyes_shut"]:
		_eyes.append(OperatorArt.made(look, neck))
		_head.add_child(_eyes[-1])
	pose_eyes(false)
	var hook: Vector3 = OperatorArt.at("pack")
	_hem = _joint(_upper, "Hem", Vector3.ZERO)
	_pack = _joint(_upper, "Pack", hook - trunk)
	_pack.add_child(OperatorArt.made("pack", hook))
	_wrench = OperatorArt.made("wrench", hook)
	_pack.add_child(_wrench)
	_needle = OperatorArt.made("needle", hook)
	_pack.add_child(_needle)
	pose_needle(0.0)
	# Soft contact shadow, a little wider than the boots so they sit in it.
	_shadow = CuteLook.add_blob_shadow(self, Vector2(0.62, 0.62), 0.6)


## Place and size in voxels: 4 wide, 8 tall, 3 deep.
func _build_classic() -> void:
	for x: float in [-1.0, 1.0]:
		var leg: MeshInstance3D = _made(Vector3(x * 0.75, _hip_voxels / 2.0, 0.0), Vector3(1.0, _hip_voxels, 1.0), SUIT)
		add_child(leg)
		_leg_y = leg.position.y
		leg.add_child(_made(Vector3(0.0, 0.5 - _hip_voxels / 2.0, -0.1), Vector3(1.1, 1.0, 1.3), BOOT))
		_legs.append(leg)
		# The arm hangs from the shoulder, so it swings about it.
		var arm: Node3D = _joint(_upper, "ArmL" if x < 0.0 else "ArmR", Vector3(x * 1.625, 5.0, 0.0) * VOXEL_M)
		arm.add_child(_made(Vector3(0.0, -1.0, 0.0), Vector3(0.75, 2.0, 1.0), SUIT))
		arm.add_child(_made(Vector3(0.0, -2.1, 0.0), Vector3(0.8, 0.5, 1.1), DARK))
		arm.add_child(_made(Vector3(0.0, 0.1, 0.0), Vector3(1.0, 0.6, 1.3), SUIT, true))
		_hands.append(_joint(arm, "HandL" if x < 0.0 else "HandR", PALM * VOXEL_M))
		_arms.append(arm)
	_box(Vector3(0.0, 4.25, 0.0), Vector3(2.5, 2.5, 1.5), SUIT)
	_box(Vector3(0.0, 4.5, 1.25), Vector3(2.0, 2.0, 1.0), DARK)
	for x: float in [-0.8, 0.8]:
		_box(Vector3(x, 4.4, 1.95), Vector3(0.6, 1.5, 0.5), GEAR)
	_box(Vector3(0.6, 6.0, 1.4), Vector3(0.2, 2.0, 0.2), MAST)
	_box(Vector3(0.6, 7.1, 1.4), Vector3(0.4, 0.3, 0.4), DARK)
	_box(Vector3(0.0, 6.75, 0.0), Vector3(2.5, 2.5, 2.5), SUIT)
	_box(Vector3(0.0, 6.75, -1.15), Vector3(2.0, 1.2, 0.5), VISOR)


func _refresh_can() -> void:
	var carried: bool = not _seated and GameState.fuel_can_in_hand(_carrier) > 0.0
	_motion.carries = carried
	if carried and _fuel_can == null:
		_fuel_can = RoverFuel.make_can()
		# Turn the narrow edge towards the leg and put the handle in the glove.
		_fuel_can.rotation.y = PI / 2.0
		_fuel_can.position = Vector3(0.05, -0.49, 0.075)
		_hands[1].add_child(_fuel_can)
	if _fuel_can != null:
		_fuel_can.visible = carried


func _forget_readings() -> void:
	_readings = _readings_taken()


## How many times this walker has read its probe, a battery or a tank. The counts rise only when
## the player reads one of these by hand. Loading or joining a farm starts them over with
## farm_loaded. The host's later copies of the farm don't send that, so guests see the meter.
func _readings_taken() -> int:
	if not GameState.action_counts.has(_carrier):
		return 0
	var taken: int = 0
	var counts: Dictionary = GameState.action_counts[_carrier]
	for reading: String in READINGS:
		if counts.has(reading):
			taken += int(counts[reading].get("count", 0))
	return taken


func _process(delta: float) -> void:
	var read_one: bool = false
	if _carrier != "":
		var taken: int = _readings_taken()
		read_one = taken > _readings
		_readings = taken
	# A walker in a menu, another level or a vehicle is hidden, and rests until it shows again.
	if is_inside_tree() and not is_visible_in_tree():
		return
	_clear_other_tags(delta)
	if _seated:
		return
	if read_one:
		_motion.read()
	_motion.advance(self, delta)


## Turns leg `side` (0 left, 1 right) about its hip, forward for a positive angle, with the
## foot `lift_m` off the ground.
func pose_leg(side: int, angle: float, lift_m: float) -> void:
	var leg: MeshInstance3D = _legs[side]
	var half: float = _leg_y
	var hang: Vector3 = Vector3(0.0, -half, 0.0).rotated(Vector3.RIGHT, angle)
	leg.rotation.x = angle
	leg.position.y = half * 2.0 + hang.y + lift_m
	leg.position.z = hang.z


## The classic arms are one piece.
func has_elbows() -> bool:
	return not _elbows.is_empty()


## Swings arm `side` forward by `angle` and away from the body by `outward`, with the elbow
## bent by `bend` more than the `rest` share of its natural bend. The classic arm is one
## piece, so it goes half that way itself.
func pose_arm(side: int, angle: float, outward: float, bend: float = 0.0, rest: float = 1.0) -> void:
	if _elbows.is_empty():
		angle += bend * 0.5
	else:
		_elbows[side].rotation.x = ELBOW_RAD * rest + bend
	_arms[side].rotation = Vector3(angle, 0.0, outward * (-1.0 if side == 0 else 1.0))


## Leans, squashes and lifts everything above the hips, about the hips.
func pose_upper(lift_m: float, turn: Vector3, stretch: Vector3) -> void:
	var hips := Vector3(0.0, HIP_VOXELS * VOXEL_M, 0.0)
	var pose := Basis.from_euler(turn).scaled_local(stretch)
	_upper.transform = Transform3D(pose, Vector3(0.0, _upper_rest_y() + lift_m, 0.0) + hips - pose * hips)
	_place_coat()


## The dyed coat panels follow the body, and the coat they lie on.
func _place_coat() -> void:
	if _coat_root != null:
		_coat_root.transform = _upper.transform * (_hem.transform if _hem != null else Transform3D.IDENTITY)


func pose_head(turn: Vector3) -> void:
	if _head != null:
		_head.rotation = turn


func pose_pack(turn: Vector3) -> void:
	if _pack != null:
		_pack.rotation = turn


## Tips the wrench sideways in its holster.
func pose_wrench(sideways: float) -> void:
	if _wrench != null:
		_wrench.rotation.z = sideways


## Turns the needle over the face of the dial, which leans back.
func pose_needle(turn: float) -> void:
	if _needle != null:
		_needle.basis = Basis(Vector3.RIGHT, -DIAL_TILT_RAD) * Basis(Vector3.BACK, turn)


func pose_eyes(shut: bool) -> void:
	if not _eyes.is_empty():
		_eyes[0].visible = not shut
		_eyes[1].visible = shut


## Shows the meter in the left hand, upright however far the hand is raised.
func show_meter(on: bool) -> void:
	if on and _meter == null:
		if _cute:
			_meter = OperatorArt.made("meter")
		else:
			_meter = (load(CLASSIC_METER) as PackedScene).instantiate()
			_meter.scale = Vector3.ONE * 0.025
		_hands[0].add_child(_meter)
	if _meter == null:
		return
	_meter.visible = on
	if on:
		var raised: float = _arms[0].rotation.x + (_elbows[0].rotation.x if not _elbows.is_empty() else 0.0)
		# The classic meter is modelled lying on its back.
		_meter.rotation.x = -raised - METER_LEAN_RAD + (0.0 if _cute else PI / 2.0)


func _upper_rest_y() -> float:
	return (_hip_voxels - HIP_VOXELS) * VOXEL_M


## From a point measured from the ground to the same point in _upper.
func _upper_from_ground() -> Vector3:
	return Vector3(0.0, -_upper_rest_y(), 0.0)


## Puts every joint back as it was built.
func _rest() -> void:
	_motion.reset()
	pose_upper(0.0, Vector3.ZERO, Vector3.ONE)
	pose_head(Vector3.ZERO)
	pose_pack(Vector3.ZERO)
	pose_wrench(0.0)
	pose_needle(0.0)
	pose_eyes(false)
	show_meter(false)
	for side: int in 2:
		pose_leg(side, 0.0, 0.0)
		pose_arm(side, 0.0, 0.0)


## Place the hips at the seat surface and rotate the legs forward about them.
func set_seated(on: bool) -> void:
	if _seated == on:
		return
	_seated = on
	_rest()
	if _carrier != "":
		_refresh_can()
	var hip_height: float = _hip_voxels * VOXEL_M
	var half_leg: Vector3 = Vector3.DOWN * (hip_height / 2.0)
	var seated_center: Vector3 = half_leg.rotated(Vector3.RIGHT, SEATED_LEG_RAD)
	_upper.position.y = _upper_rest_y() - (hip_height if on else 0.0)
	if _cute:
		seated_center.y += SEATED_BOOT_LIFT_M
	if _shadow != null:
		_shadow.visible = not on
	if _hem != null:
		var kept: float = SEATED_HEM if on else 1.0
		_hem.transform = Transform3D(Basis.from_scale(Vector3(1.0, kept, 1.0)), Vector3(0.0, COLLAR_M * (1.0 - kept), 0.0))
	_place_coat()
	for leg: MeshInstance3D in _legs:
		# A positive X rotation takes the downward leg toward -Z.
		leg.rotation.x = SEATED_LEG_RAD if on else 0.0
		leg.position.y = seated_center.y if on else _leg_y
		leg.position.z = seated_center.z if on else 0.0
	if _pack != null:
		_pack.scale = SEATED_PACK if on else Vector3.ONE
		# The deck beside the seat leaves no room for the wrench.
		_wrench.visible = not on
	for side: int in 2:
		pose_arm(side, SEATED_ARM_RAD if on else 0.0, 0.0)
		if on and not _elbows.is_empty():
			_elbows[side].rotation.x = SEATED_ELBOW_RAD
	_place_name_tag()


func is_seated() -> bool:
	return _seated


## Dresses the model in `color`. Shoulder pads are a darker shade of it.
func set_suit(color: Color) -> void:
	_suit = color
	color = _cloth(color)
	for material: StandardMaterial3D in _suit_materials:
		material.albedo_color = color
	for material: StandardMaterial3D in _pads_materials:
		material.albedo_color = color.darkened(0.25)


## Dresses the model in `parts` (Loadout): the head wear, upper body and lower body add
## their boxes to the suit. The same parts again change nothing.
func set_loadout(parts: Dictionary) -> void:
	var cleaned: Dictionary = Loadout.clean(parts)
	if cleaned == _parts:
		return
	_parts = cleaned
	for old: MeshInstance3D in _dressing:
		old.get_parent().remove_child(old)
		old.free()
	_dressing.clear()
	for slot: StringName in [Loadout.HEAD, Loadout.UPPER, Loadout.LOWER]:
		if _cute:
			_wear_cute(slot, cleaned[slot])
		else:
			_wear_classic(slot, cleaned[slot])


## The fitted pieces of a part: one on the head; one on the body with its sleeves on the arms
## and its blanket on the pack; or one on each leg.
func _wear_cute(slot: StringName, part_id: StringName) -> void:
	if slot == Loadout.HEAD:
		for bare: MeshInstance3D in _under_hats:
			bare.visible = not OperatorArt.has(part_id)
		_put_on(_head, part_id, OperatorArt.at("hood_suit"))
	elif slot == Loadout.UPPER:
		_put_on(_hem, part_id, -_upper_from_ground())
		_put_on(_pack, part_id + "_roll", OperatorArt.at("pack"))
		for side: int in 2:
			_put_on(_arms[side], part_id + "_sleeve" + OperatorArt.SIDES[side], _shoulder(side))
			_put_on(_elbows[side], part_id + "_cuff" + OperatorArt.SIDES[side], _bend(side))
	else:
		for side: int in 2:
			_put_on(_legs[side], part_id + OperatorArt.SIDES[side], _leg_joint(side))


func _put_on(joint: Node3D, piece: String, from: Vector3) -> void:
	if OperatorArt.has(piece):
		_dressing.append(OperatorArt.made(piece, from))
		joint.add_child(_dressing[-1])


func _leg_joint(side: int) -> Vector3:
	return OperatorArt.at("leg%s_suit" % OperatorArt.SIDES[side])


func _shoulder(side: int) -> Vector3:
	return OperatorArt.at("arm%s_suit" % OperatorArt.SIDES[side])


func _bend(side: int) -> Vector3:
	return OperatorArt.at("forearm%s_suit" % OperatorArt.SIDES[side])


func _wear_classic(slot: StringName, part_id: StringName) -> void:
	for spec: Dictionary in Loadout.part(slot, part_id)["look"]:
		var at: Vector3 = spec["at"]
		var parent: Node3D = _upper
		if slot == Loadout.LOWER:
			# Leg gear swings with its leg.
			var side: int = 0 if at.x < 0.0 else 1
			parent = _legs[side]
			at -= Vector3(-0.75 if side == 0 else 0.75, _hip_voxels / 2.0, 0.0)
		var box: MeshInstance3D = _made(at, spec["size"], spec["color"])
		parent.add_child(box)
		_dressing.append(box)


func loadout() -> Dictionary:
	return _parts


func suit() -> Color:
	return _suit


## Applies a personal lab coat color (Cosmetics.COAT_COLORS, unlocked at any skill 50).
## Built as an open-front coat (back panel + left/right panels) leaving at least a
## 1-voxel vertical chest stripe of the suit color visible so co-op players stay distinct,
## while keeping the DARK back pack visible behind the back panel.
## Empty string clears the custom coat mesh.
func set_coat_color(color_id: String) -> void:
	var clean: String = color_id if Cosmetics.is_coat_color(color_id) else ""
	if clean == _coat_color_id:
		return
	_coat_color_id = clean
	if _coat_root != null:
		if _coat_root.get_parent() != null:
			_coat_root.get_parent().remove_child(_coat_root)
		_coat_root.free()
		_coat_root = null
	for sleeve: MeshInstance3D in _coat_sleeves:
		sleeve.free()
	_coat_sleeves.clear()
	if clean == "":
		return
	var tint: Color = Cosmetics.coat_color(clean)
	_coat_root = Node3D.new()
	_coat_root.name = "LabCoatColor"
	_place_coat()
	add_child(_coat_root)
	if _cute:
		for panel: String in ["back_panel", "left_panel", "right_panel"]:
			var cloth: MeshInstance3D = OperatorArt.made(panel, -_upper_from_ground())
			cloth.material_override = OperatorArt.edged(_material(tint))
			_coat_root.add_child(cloth)
		for side: int in 2:
			var end: String = OperatorArt.SIDES[side]
			_arms[side].add_child(OperatorArt.made("sleeve" + end, _shoulder(side)))
			_elbows[side].add_child(OperatorArt.made("cuff" + end, _bend(side)))
			for joint: Node3D in [_arms[side], _elbows[side]]:
				_coat_sleeves.append(joint.get_child(-1))
				_coat_sleeves[-1].material_override = OperatorArt.edged(_material(tint))
		return
	# Back panel behind the torso (+Z), stopping at z = 0.95 so the DARK pack (0.75..1.75) stays visible.
	var back: MeshInstance3D = _made(Vector3(0.0, 3.9, 0.775), Vector3(3.0, 3.25, 0.35), tint)
	back.name = "BackPanel"
	_coat_root.add_child(back)
	# Left and right side/front panels leaving x in [-0.6, +0.6] (1.2 voxels) open on the chest.
	var left: MeshInstance3D = _made(Vector3(-1.05, 3.9, 0.0), Vector3(0.9, 3.25, 1.9), tint)
	left.name = "LeftPanel"
	_coat_root.add_child(left)
	var right: MeshInstance3D = _made(Vector3(1.05, 3.9, 0.0), Vector3(0.9, 3.25, 1.9), tint)
	right.name = "RightPanel"
	_coat_root.add_child(right)


func coat_color() -> String:
	return _coat_color_id


## Sets the floating co-op name tag above the character (name + total-level title).
## Empty string hides it. `close` is for the dome's view, where the farm's size is far too big.
func set_name_tag(text: String, close: bool = false) -> void:
	if text == "":
		if _name_tag != null:
			_name_tag.visible = false
		return
	if _name_tag == null:
		_seen_close = close
		_name_tag = Label3D.new()
		_name_tag.name = "NameTag"
		_name_tag.pixel_size = NAME_TAG_CLOSE_PIXEL if close else NAME_TAG_PIXEL
		_name_tag.font_size = NAME_TAG_FONT
		_name_tag.outline_size = NAME_TAG_OUTLINE
		_name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name_tag.modulate = ScopeTheme.INK
		_name_tag.outline_modulate = Color.BLACK
		add_child(_name_tag)
		add_to_group(NAMED)
		_place_name_tag()
	if _name_tag.text != text:
		_name_tag.text = text
	_name_tag.visible = true


## Above the head, standing or seated. It hangs on the model itself, so it never bobs.
func _place_name_tag() -> void:
	if _name_tag != null:
		_name_tag.position.y = (NAME_TAG_CLOSE_M if _seen_close else NAME_TAG_M) - (_hip_voxels * VOXEL_M if _seated else 0.0) + _tag_lift_m


## Lifts the tag over the ones before it that it would cover. Someone whose signal is up over
## their head gives way instead: a row up is where the signal is, and it says their name.
func _clear_other_tags(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if name_tag_text() == "" or camera == null:
		return
	var own: Rect2 = _tag_on_screen(camera, 0.0)
	if _tag_row_m > 0.0:
		own = own.grow_individual(CLEAR_M, 0.0, CLEAR_M, CLEAR_M)
	var signals: bool = _signals()
	var others: Array[Rect2] = []
	for node: Node in get_tree().get_nodes_in_group(NAMED):
		if node == self:
			if signals:
				continue
			break
		var other := node as WalkerModel
		if other.name_tag_text() != "" and other.is_visible_in_tree() and other.get_viewport() == get_viewport() and not other._signals():
			others.append(other._tag_on_screen(camera, other._tag_row_m))
	var gives_way: bool = signals and others.any(own.intersects)
	_name_tag.modulate.a = 0.0 if gives_way else 1.0
	_name_tag.outline_modulate.a = _name_tag.modulate.a
	if gives_way:
		return
	# Each one it still covers puts it a row up, at most once for each.
	var from: float = own.position.y
	for i: int in others.size():
		for other: Rect2 in others:
			if own.intersects(other):
				own.position.y = other.end.y
	_tag_row_m = (own.position.y - from) / maxf(camera.global_basis.y.y, 0.3)
	_tag_lift_m = lerpf(_tag_lift_m, _tag_row_m, 1.0 - exp(-LIFT_PER_S * delta))
	_place_name_tag()


## True while a signal stands over this walker's head (Here is on the ground).
func _signals() -> bool:
	return CoopPing.marks.has(_carrier) and CoopPing.marks[_carrier]["kind"] != CoopPing.HERE


## Where the tag is on the camera's own plane, in metres, y up, with the tag `lift_m` up.
func _tag_on_screen(camera: Camera3D, lift_m: float) -> Rect2:
	var at: Vector3 = _name_tag.global_position + Vector3.UP * (lift_m - _tag_lift_m)
	var wide: float = _name_tag.get_aabb().size.x
	return Rect2(at.dot(camera.global_basis.x) - wide / 2.0, at.dot(camera.global_basis.y) - ROW_M / 2.0, wide, ROW_M)


func name_tag_text() -> String:
	return _name_tag.text if _name_tag != null and _name_tag.visible else ""


## The suit for a player, from the roster as every screen has it (the host first,
## the others in the order they joined). The host is blue. A guest has a
## preferred color from the number in its id, and when an earlier player already
## has that one it takes the next free one. So a leaver changes nobody's color
## unless two had shared a preference.
static func suit_for(player_id: String, roster: Array[String]) -> Color:
	if roster.is_empty() or roster[0] == player_id or not player_id in roster:
		return SUIT
	var taken: Array[int] = []
	for other: String in roster.slice(1):
		var at: int = _preferred(other)
		while at in taken and taken.size() < GUEST_SUITS.size():
			at = (at + 1) % GUEST_SUITS.size()
		if other == player_id:
			return GUEST_SUITS[at]
		taken.append(at)
	return SUIT


static func _preferred(player_id: String) -> int:
	var number: String = player_id.trim_prefix("player_")
	var n: int = number.to_int() if number.is_valid_int() else player_id.hash()
	# player_2, the first guest, gets the first suit.
	return posmod(n - 2, GUEST_SUITS.size())


func _joint(parent: Node3D, joint_name: String, at: Vector3) -> Node3D:
	var made := Node3D.new()
	made.name = joint_name
	made.position = at
	parent.add_child(made)
	return made


## Makes a modelled part take the suit's color.
func _dyed(part: MeshInstance3D) -> MeshInstance3D:
	if _suit_materials.is_empty():
		_suit_materials.append(OperatorArt.edged(_material(SUIT)))
	part.material_override = _suit_materials[0]
	return part


## The suit's color as the modelled clothes wear it: a pale suit is a shade deeper, or the
## sun would bleach it and its cream trim into one.
func _cloth(color: Color) -> Color:
	if color.get_luminance() < PALE or not _cute:
		return color
	return Color.from_hsv(color.h, minf(color.s * 1.3 + 0.02, 1.0), color.v * 0.9)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	return material


func _box(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var made: MeshInstance3D = _made(at, size, color)
	_upper.add_child(made)
	return made


func _made(at: Vector3, size: Vector3, color: Color, pad: bool = false) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	if color == SUIT:
		(_pads_materials if pad else _suit_materials).append(material)
	if pad:
		material.albedo_color = color.darkened(0.25)
	var mesh := BoxMesh.new()
	mesh.size = size * VOXEL_M
	mesh.material = material
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.position = at * VOXEL_M
	return made
