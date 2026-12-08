class_name PolarLook
extends RefCounted
## The Polar Caps' look: a whiter palette than the Ice Caves', layered ice and snow, and
## primitive-mesh builders for a stack of ice layers, a spire and the old-climate core rack at the
## spiral's centre. Primitives only, no art files; never mutates TunnelLook's cached materials.
## Every colour, size and hash choice is a [PLACEHOLDER].

const SNOW_WHITE := Color(0.96, 0.98, 1.0)
const ICE_WHITE := Color(0.86, 0.93, 0.97)
const ICE_PALE_BLUE := Color(0.70, 0.84, 0.93)
const ICE_DEEP_BLUE := Color(0.46, 0.62, 0.78)
const DUST_GREY := Color(0.62, 0.66, 0.70)
const CORE_AMBER := Color(0.98, 0.78, 0.42)
const FLOOR_SNOW := Color(0.84, 0.90, 0.95)
const LAYER_TONES: Array[Color] = [ICE_WHITE, ICE_PALE_BLUE, SNOW_WHITE, DUST_GREY, ICE_DEEP_BLUE]
const ROCK_ROUGHNESS: float = 0.35
const ICE_ALPHA: float = 0.86


## Deterministic integer hash from coordinates and salt (no global RNG) [PLACEHOLDER].
static func hash_int(x: int, y: int, salt: int = 0) -> int:
	return IceLook.hash_int(x, y, salt)


## A fresh (uncached) glossy ice material.
static func ice_mat(color: Color, alpha: float = 1.0, roughness: float = 0.25) -> StandardMaterial3D:
	return IceLook.ice_mat(color, roughness, alpha)


## A stack of ice layers `size` wide and deep, `height` tall, each layer a slab of a different tone
## and a little out of true with the one below it, like a cut face of the cap. Visual only; stand
## it off the walk, never on the stem or the troughs' middle.
static func add_ice_layers(parent: Node3D, at: Vector3, size: Vector2, height: float, salt: int = 0) -> Node3D:
	var stack := Node3D.new()
	stack.name = "IceLayers"
	stack.position = at
	parent.add_child(stack)
	var layers: int = 4
	var thick: float = height / float(layers)
	for i: int in layers:
		var h: int = hash_int(roundi(at.x * 2.0), roundi(at.z * 2.0), 61 + salt + i)
		var shrink: float = 1.0 - 0.07 * float(i) - float(h % 7) * 0.01
		stack.add_child(TunnelLook.part(
			TunnelLook.box(Vector3(size.x * shrink, thick * 0.94, size.y * shrink)),
			Vector3(float(h % 5 - 2) * 0.05, thick * (float(i) + 0.5), float((h / 5) % 5 - 2) * 0.05),
			ice_mat(LAYER_TONES[(h / 3) % LAYER_TONES.size()], ICE_ALPHA)
		))
	return stack


## A spire's snow base, and the floor footprint it takes (the base and a margin), which the trail
## (ZoneTrails) routes round [PLACEHOLDER].
const SPIRE_BASE_RADIUS_M := 0.7
const SPIRE_FOOTPRINT_M := Vector2(SPIRE_BASE_RADIUS_M * 2.0 + 0.2, SPIRE_BASE_RADIUS_M * 2.0 + 0.2)


## A tall ice spire: a pale cone on a wider base, a little light-blue at the tip. Visual only.
static func add_spire(parent: Node3D, at: Vector3, height: float, salt: int = 0) -> Node3D:
	var spire := Node3D.new()
	spire.name = "IceSpire"
	spire.position = at
	parent.add_child(spire)
	var h: int = hash_int(roundi(at.x * 2.0), roundi(at.z * 2.0), 67 + salt)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = 0.55 + float(h % 4) * 0.08
	cone.height = height
	spire.add_child(TunnelLook.part(cone, Vector3(0.0, height * 0.5, 0.0), ice_mat(ICE_WHITE, 0.9), Vector3(0.0, float(h % 90), 0.0)))
	spire.add_child(TunnelLook.part(TunnelLook.cylinder(SPIRE_BASE_RADIUS_M, 0.12), Vector3(0.0, 0.06, 0.0), ice_mat(SNOW_WHITE, 0.95, 0.5)))
	return spire


## The core rack at the spiral's centre: a frame holding a row of old-climate ice cores, each a
## clear tube with an amber band for the year it records. Visual only [PLACEHOLDER].
static func add_core_rack(parent: Node3D, at: Vector3) -> Node3D:
	var rack := Node3D.new()
	rack.name = "CoreRack"
	rack.position = at
	parent.add_child(rack)
	var steel: StandardMaterial3D = IceLook.matte_mat(IceLook.DRILL_STEEL, 0.6)
	rack.add_child(TunnelLook.part(TunnelLook.box(Vector3(2.0, 0.08, 0.5)), Vector3(0.0, 0.04, 0.0), steel))
	rack.add_child(TunnelLook.part(TunnelLook.box(Vector3(2.0, 0.06, 0.5)), Vector3(0.0, 1.2, 0.0), steel))
	for i: int in 5:
		var x: float = -0.8 + 0.4 * float(i)
		rack.add_child(TunnelLook.part(TunnelLook.cylinder(0.09, 1.1), Vector3(x, 0.65, 0.0), ice_mat(ICE_WHITE, 0.7, 0.12)))
		rack.add_child(TunnelLook.part(TunnelLook.cylinder(0.095, 0.08), Vector3(x, 0.4 + 0.12 * float(i % 3), 0.0), IceLook.glow_mat(CORE_AMBER, 0.8)))
	return rack


## A flat drift of snow on the floor at `at`: a low, wide, pale disc. Visual only.
static func add_snow_drift(parent: Node3D, at: Vector3, radius: float) -> Node3D:
	var drift := Node3D.new()
	drift.name = "SnowDrift"
	drift.position = at
	parent.add_child(drift)
	drift.add_child(TunnelLook.part(TunnelLook.cylinder(radius, 0.12), Vector3(0.0, 0.06, 0.0), ice_mat(SNOW_WHITE, 1.0, 0.7)))
	return drift


## Adds a snow cap and footplates to NoticeSign without altering its base structure, position or label.
static func add_sign_trim(board: Node3D) -> void:
	board.add_child(TunnelLook.part(TunnelLook.box(Vector3(2.14, 0.07, 0.26)), Vector3(0.0, 1.75, 0.0), ice_mat(SNOW_WHITE, 0.96, 0.6)))
	for x: float in [-0.82, 0.82]:
		board.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.36, 0.05, 0.36)), Vector3(x, 0.025, 0.0), ice_mat(ICE_PALE_BLUE, 0.9)))
