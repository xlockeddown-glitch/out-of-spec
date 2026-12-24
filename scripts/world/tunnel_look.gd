class_name TunnelLook
extends RefCounted
## Shared colours, cached materials, and primitive-mesh builders for Lava Tubes
## hub and depth props (LavaHubProps, ZoneDepthProps), inspired by Ryan's tunnel
## concept art (support-beam arch, cave-in rubble, packed regolith, basalt, ice
## seam, ore vein). Uses ScopeTheme colours only; every colour and size below is
## a [PLACEHOLDER].

## Palette derived from ScopeTheme (no raw hex literals) [PLACEHOLDER].
const BASALT_DARK: Color = ScopeTheme.SHADOW
const BASALT_MID: Color = ScopeTheme.GLASS_LINE
## Wall and floor basalt tones meeting TunnelRock's luminance bands [PLACEHOLDER].
const WALL_BASALT := Color(0.26, 0.29, 0.34)
const FLOOR_BASALT := Color(0.35, 0.39, 0.45)
const STEEL: Color = ScopeTheme.INK_DIM
const TIMBER: Color = ScopeTheme.CARD_INK_MUTED
const TIMBER_LIGHT: Color = ScopeTheme.ENAMEL_LIP
const BRASS: Color = ScopeTheme.AMBER
const REGOLITH: Color = ScopeTheme.TERRA
const REGOLITH_DARK: Color = ScopeTheme.TERRA_DARK
const ICE: Color = ScopeTheme.INK
## Flooded Aquifer cold/wet palette tones [PLACEHOLDER].
const FROST := Color(0.76, 0.87, 0.92)
const WET_STONE := Color(0.18, 0.23, 0.28)
const SILT := Color(0.28, 0.26, 0.25)
const SILT_DARK := Color(0.20, 0.19, 0.20)
const WATER_SHALLOW := Color(0.24, 0.64, 0.68)
const WATER_DEEP := Color(0.09, 0.27, 0.36)
const HOSE := Color(0.22, 0.24, 0.27)
const CREAM: Color = ScopeTheme.ENAMEL_TOP
const CRYSTAL: Color = ScopeTheme.TEAL
const BROKEN_RED: Color = ScopeTheme.RED

## Shared material defaults [PLACEHOLDER].
const MATTE_ROUGHNESS: float = 0.9
## A sign's letters are ZoomLabel.SCREEN_EM_PX px tall at LabelZoom's own view height.
const LABEL_PIXEL_SIZE: float = 0.0145
const LABEL_FONT_SIZE: int = 32
## The props of the caves are round timber, and the rock that fell on them is a little darker than the walls.
const PROP_WOOD: Color = Color("#8F6A4C")
## An arch is pale peeled wood with dark bands, so it stands out from every cave wall.
const ARCH_WOOD: Color = Color("#DDBB88")
const ARCH_BAND: Color = Color("#8a4a3a")
const RUBBLE_TONES: Array[Color] = [Color("#6A5E86"), Color("#7C6FA0"), Color("#574C72")]

## Cached shared materials so props allocate no per-frame or duplicate materials.
static var _flat_cache: Dictionary = {}
static var _glow_cache: Dictionary = {}


static func quartz_base_color() -> Color:
	return CRYSTAL.darkened(0.45)


static func vent_hot_color() -> Color:
	return REGOLITH.lightened(0.15)


## Cached flat-matte StandardMaterial3D for `color`.
static func flat_mat(color: Color) -> StandardMaterial3D:
	if _flat_cache.has(color):
		return _flat_cache[color] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = MATTE_ROUGHNESS
	_flat_cache[color] = material
	return material


## Fresh (uncached) flat-matte StandardMaterial3D for callers that mutate alpha,
## roughness, or albedo per instance (e.g. FloodedAquifer pools).
static func flat_mat_unique(color: Color, roughness: float = MATTE_ROUGHNESS) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


## Emissive StandardMaterial3D for `color` and `energy`. Pass `shared = false`
## when a caller animates emission_energy_multiplier per instance (e.g. vents).
static func glow_mat(color: Color, energy: float, shared: bool = true) -> StandardMaterial3D:
	var key: String = "%s|%.3f" % [color.to_html(false), energy]
	if shared and _glow_cache.has(key):
		return _glow_cache[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.BLACK
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	if shared:
		_glow_cache[key] = material
	return material


static func box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return mesh


static func sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


static func part(mesh: Mesh, at: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation_degrees = rot_deg
	node.material_override = material
	return node


## A place sign (ZoomLabel): `color` is the place's own, kept as a tint of the letters.
static func label(text: String, at: Vector3, color: Color = CRYSTAL) -> Label3D:
	var node := ZoomLabel.new()
	node.text = text
	node.position = at
	node.pixel_size = LABEL_PIXEL_SIZE
	node.font_size = LABEL_FONT_SIZE
	ZoomLabel.dress(node, color)
	node.add_to_group(ZoomLabel.GROUP)
	return node


## A sign for a danger or a countdown: no place sign takes its room.
static func warning(text: String, at: Vector3, color: Color) -> Label3D:
	var node := label(text, at, color) as ZoomLabel
	node.warns = true
	return node


## Builds a timber support arch: round posts, a log over them, braces and dark collars (visual only,
## no collision; what lies under it stays free).
static func add_support_arch(parent: Node3D, at: Vector3, span_m: float, height_m: float, rot_y_deg: float = 0.0) -> Node3D:
	var arch := MeshInstance3D.new()
	arch.name = &"SupportArch"
	arch.position = at
	arch.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	arch.mesh = CaveRocks.support_arch(span_m, height_m, ARCH_WOOD, BASALT_MID, ARCH_BAND)
	parent.add_child(arch)
	return arch


## Builds a compact cave-in pile: broken rock on a bank of grit and two snapped timbers (visual only).
static func add_rubble_pile(parent: Node3D, at: Vector3, scale_factor: float = 1.0, tones: Array[Color] = RUBBLE_TONES) -> Node3D:
	var pile := MeshInstance3D.new()
	pile.name = &"RubblePile"
	pile.position = at
	pile.scale = Vector3.ONE * scale_factor
	pile.mesh = CaveRocks.rubble(tones, tones[0].darkened(0.15), PROP_WOOD)
	parent.add_child(pile)
	return pile
