class_name WalkerModel
extends Node3D
## The Remote Operator on foot, original voxels in code: a colored suit, gray
## boots, a dark pack, teal visor [PLACEHOLDER]. Faces -Z with the origin at
## the feet when standing and at the hips when seated.

const VOXEL_M: float = 0.2
## The host's suit, and the solo one.
const SUIT := Color("#d9772b")
## Guests' suits, in order of preference [PLACEHOLDER]. They differ in lightness
## as well as hue, and none is teal, amber or red, which the HUD uses.
const GUEST_SUITS: Array[Color] = [Color("#2b4fb0"), Color("#d9b8f2"), Color("#2f7a3a"), Color("#e8e6df")]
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

## Standing hip height in voxels and seated joint angles [PLACEHOLDER].
const HIP_VOXELS: float = 3.0
const SEATED_BOOT_LIFT_M: float = 0.04
const SEATED_LEG_RAD: float = PI / 2.0
const SEATED_ARM_RAD: float = 0.35

var speed_mps: float = 0.0

var _seated: bool = false
var _hip_voxels: float = HIP_VOXELS
var _leg_y: float
var _shadow: Node3D
var _upper: Node3D = Node3D.new()
var _legs: Array[MeshInstance3D] = []
var _arms: Array[Node3D] = []
var _suit_materials: Array[StandardMaterial3D] = []
var _pads_materials: Array[StandardMaterial3D] = []
var _suit: Color = SUIT
var _walked_m: float = 0.0
## The picker's parts, and the boxes they add (Loadout). The defaults add none.
var _parts: Dictionary = Loadout.default_parts()
var _dressing: Array[MeshInstance3D] = []
var _coat_color_id: String = ""
var _coat_root: Node3D = null
var _name_tag: Label3D = null
var _carrier: String
var _fuel_can: Node3D


func _init(player_id: String = "") -> void:
	# Place and size in voxels: 4 wide, 8 tall, 3 deep.
	add_child(_upper)
	if CuteLook.enabled():
		_hip_voxels *= 0.6
		_upper.position.y = (_hip_voxels - HIP_VOXELS) * VOXEL_M
	for x: float in [-1.0, 1.0]:
		var leg: MeshInstance3D = _made(Vector3(x * 0.75, _hip_voxels / 2.0, 0.0), Vector3(1.0, _hip_voxels, 1.0), SUIT)
		if CuteLook.enabled():
			leg.mesh = _limb_mesh(1.38, _hip_voxels)
		add_child(leg)
		_leg_y = leg.position.y
		var boot_size := Vector3(1.1, 1.0, 1.3)
		var boot_drop := 0.5
		if CuteLook.enabled():
			boot_size = Vector3(1.78, 1.28, 2.02)
			boot_drop = boot_size.y * 0.5
		leg.add_child(_made(Vector3(0.0, boot_drop - _hip_voxels / 2.0, -0.1), boot_size, BOOT))
		_legs.append(leg)
		# The arm hangs from the shoulder, so it swings about it.
		var arm := Node3D.new()
		arm.position = Vector3(x * 1.625, 5.0, 0.0) * VOXEL_M
		_upper.add_child(arm)
		if CuteLook.enabled():
			var sleeve := _made(Vector3(0, -0.85, 0), Vector3.ONE, SUIT)
			sleeve.mesh = _limb_mesh(1.24, 2.35)
			arm.add_child(sleeve)
			arm.add_child(_oval(Vector3(0, -2, 0), Vector3(1.3, 1.28, 1.48), DARK))
			arm.add_child(_oval(Vector3(-x * 0.4, -1.9, -0.35), Vector3.ONE * 0.64, DARK))
			arm.add_child(_oval(Vector3(0, 0, 0), Vector3(1.34, 1.08, 1.5), SUIT, true))
		else:
			arm.add_child(_made(Vector3(0.0, -1.0, 0.0), Vector3(0.75, 2.0, 1.0), SUIT))
			arm.add_child(_made(Vector3(0.0, -2.1, 0.0), Vector3(0.8, 0.5, 1.1), DARK))
			arm.add_child(_made(Vector3(0.0, 0.1, 0.0), Vector3(1.0, 0.6, 1.3), SUIT, true))
		_arms.append(arm)
	_box(Vector3(0.0, 4.25, 0.0), Vector3(2.5, 2.5, 1.5), SUIT)
	_box(Vector3(0.0, 4.5, 1.25), Vector3(2.0, 2.0, 1.0), DARK)
	for x: float in [-0.8, 0.8]:
		_box(Vector3(x, 4.4, 1.95), Vector3(0.6, 1.5, 0.5), GEAR)
	if CuteLook.enabled():
		_box(Vector3(0.8, 7.4, 2.0), Vector3(0.18, 4.8, 0.18), MAST)
		_upper.add_child(_oval(Vector3(0.8, 9.65, 2.0), Vector3.ONE * 0.7, Color("#FFC857")))
		var diameter := 2.5 * 1.45
		var head_y := 5.35 + diameter * 0.5
		_upper.add_child(_oval(Vector3(0, head_y, 0), Vector3.ONE * diameter, SUIT))
		_upper.add_child(_oval(Vector3(0, head_y, -1.35), Vector3(3.2, 2.15, 1.45), VISOR))
		_upper.add_child(_oval(Vector3(-0.65, head_y + 0.4, -1.97), Vector3(0.6, 0.24, 0.15), Color("#FFF5DF")))
		# Soft contact shadow, a little wider than the boots so they sit in it.
		_shadow = CuteLook.add_blob_shadow(self, Vector2(0.62, 0.62), 0.6)
	else:
		_box(Vector3(0.6, 6.0, 1.4), Vector3(0.2, 2.0, 0.2), MAST)
		_box(Vector3(0.6, 7.1, 1.4), Vector3(0.4, 0.3, 0.4), DARK)
		_box(Vector3(0.0, 6.75, 0.0), Vector3(2.5, 2.5, 2.5), SUIT)
		_box(Vector3(0.0, 6.75, -1.15), Vector3(2.0, 1.2, 0.5), VISOR)

	# Only walkers have a carrier. Seated passengers and picker previews do not.
	if player_id != "":
		_carrier = player_id
		GameState.fuel_changed.connect(_refresh_can)
		GameState.farm_loaded.connect(_refresh_can)
		_refresh_can()


func _refresh_can() -> void:
	var carried: bool = not _seated and GameState.fuel_can_in_hand(_carrier) > 0.0
	if carried and _fuel_can == null:
		_fuel_can = RoverFuel.make_can()
		# Turn the narrow edge towards the leg and put the handle in the glove.
		_fuel_can.rotation.y = PI / 2.0
		_fuel_can.position = Vector3(0.05, -0.89, 0.075)
		_arms[1].add_child(_fuel_can)
	if _fuel_can != null:
		_fuel_can.visible = carried


func _process(delta: float) -> void:
	if _seated:
		return
	_walked_m += speed_mps * delta
	step(0.0 if speed_mps < 0.1 else (1.0 if fmod(_walked_m, STEP_M * 2.0) < STEP_M else -1.0))


## 1 or -1 for which leg is in front, 0 to stand.
func step(front: float) -> void:
	if _seated:
		return
	_legs[0].position.z = -front * SWING_M
	_legs[1].position.z = front * SWING_M
	# Each arm goes forward with the opposite leg.
	_arms[0].rotation.x = -front * ARM_SWING
	_arms[1].rotation.x = front * ARM_SWING


## Place the hips at the seat surface and rotate the legs forward about them.
func set_seated(on: bool) -> void:
	if _seated == on:
		return
	_seated = on
	if _carrier != "":
		_refresh_can()
	var hip_height: float = _hip_voxels * VOXEL_M
	var half_leg: Vector3 = Vector3.DOWN * (hip_height / 2.0)
	var seated_center: Vector3 = half_leg.rotated(Vector3.RIGHT, SEATED_LEG_RAD)
	_upper.position.y = -hip_height if on else 0.0
	if CuteLook.enabled():
		_upper.position.y += (_hip_voxels - HIP_VOXELS) * VOXEL_M
		# The big round boots would sink into the seat.
		seated_center.y += SEATED_BOOT_LIFT_M
	if _shadow != null:
		_shadow.visible = not on
	if _coat_root != null:
		_coat_root.position.y = _upper.position.y
	for leg: MeshInstance3D in _legs:
		# A positive X rotation takes the downward leg toward -Z.
		leg.rotation.x = SEATED_LEG_RAD if on else 0.0
		leg.position.y = seated_center.y if on else _leg_y
		leg.position.z = seated_center.z if on else 0.0
	for arm: Node3D in _arms:
		arm.rotation.x = SEATED_ARM_RAD if on else 0.0


func is_seated() -> bool:
	return _seated


## Dresses the model in `color`. Shoulder pads are a darker shade of it.
func set_suit(color: Color) -> void:
	_suit = color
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
		for spec: Dictionary in Loadout.part(slot, cleaned[slot])["look"]:
			var at: Vector3 = spec["at"]
			var parent: Node3D = _upper
			if slot == Loadout.LOWER:
				# Leg gear swings with its leg.
				var side: int = 0 if at.x < 0.0 else 1
				parent = _legs[side]
				if CuteLook.enabled():
					at.y *= _hip_voxels / HIP_VOXELS
				at -= Vector3(-0.75 if side == 0 else 0.75, _hip_voxels / 2.0, 0.0)
			var box: MeshInstance3D = _made(at, spec["size"], spec["color"])
			parent.add_child(box)
			_dressing.append(box)


func loadout() -> Dictionary:
	return _parts


func suit() -> Color:
	return _suit


## Applies a personal lab coat color (Cosmetics.COAT_COLORS, unlocked at any skill 50).
## Built as an open-front coat (back panel + left/right panels) leaving a 1.2-voxel
## vertical chest stripe of the suit color visible so co-op players stay distinct,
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
	if clean == "":
		return
	var tint: Color = Cosmetics.coat_color(clean)
	_coat_root = Node3D.new()
	_coat_root.name = "LabCoatColor"
	_coat_root.position.y = _upper.position.y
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
	add_child(_coat_root)


func coat_color() -> String:
	return _coat_color_id


## Sets the floating co-op name tag above the character (name + total-level title).
## Empty string hides it.
func set_name_tag(text: String) -> void:
	if text == "":
		if _name_tag != null:
			_name_tag.visible = false
		return
	if _name_tag == null:
		_name_tag = Label3D.new()
		_name_tag.name = "NameTag"
		_name_tag.pixel_size = 0.004
		_name_tag.font_size = 28
		_name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name_tag.modulate = ScopeTheme.INK
		_name_tag.position = Vector3(0.0, 9.6, 0.0) * VOXEL_M
		_upper.add_child(_name_tag)
	if _name_tag.text != text:
		_name_tag.text = text
	_name_tag.visible = true


func name_tag_text() -> String:
	return _name_tag.text if _name_tag != null and _name_tag.visible else ""


## The suit for a player, from the roster as every screen has it (the host first,
## the others in the order they joined). The host is orange. A guest has a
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


func _box(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var made: MeshInstance3D = _made(at, size, color)
	_upper.add_child(made)
	return made


func _limb_mesh(diameter: float, length: float) -> CapsuleMesh:
	var limb := CapsuleMesh.new()
	limb.radius = diameter * VOXEL_M * 0.5
	limb.height = length * VOXEL_M
	limb.radial_segments = 16
	limb.rings = 6
	return limb


func _oval(at: Vector3, size: Vector3, color: Color, pad: bool = false) -> MeshInstance3D:
	var oval := _made(at, Vector3.ONE, color, pad)
	var sphere := SphereMesh.new()
	sphere.radius = VOXEL_M * 0.5
	sphere.height = VOXEL_M
	sphere.radial_segments = 24
	sphere.rings = 12
	oval.mesh = sphere
	oval.scale = size
	return oval


func _made(at: Vector3, size: Vector3, color: Color, pad: bool = false) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	if color == SUIT:
		(_pads_materials if pad else _suit_materials).append(material)
	if pad:
		material.albedo_color = color.darkened(0.25)
	var made := MeshInstance3D.new()
	if CuteLook.enabled():
		made.mesh = CuteLook.box_mesh(size * VOXEL_M, 0.42 if color == BOOT else 0.2)
		made.material_override = material
		material.roughness = 0.75
		if color == VISOR:
			material.roughness = 0.25
	else:
		var mesh := BoxMesh.new()
		mesh.size = size * VOXEL_M
		mesh.material = material
		made.mesh = mesh
	made.position = at * VOXEL_M
	return made
