class_name PlushLooks
extends RefCounted
## What each tarantula species looks like as a plush toy, and the one mesh that
## is built for it: a round fluffy abdomen, short chunky legs in socks, two big eyes among
## eight, and pedipalps held up like hands. A species' own marks are part of its coat, so the
## fur takes their colour. One mesh per species and form, shared by every spider of that kind.

enum Form { ADULT, MALE, YOUNG }

## The bones. Each leg has a thigh and a shin, each pedipalp an arm and a hand.
const BODY: int = 0
const ABDOMEN: int = 1
const PALP: int = 2
const LEG: int = 6
const BONES: int = 22
const LEGS: int = 8

## Where the hips are along the body, and how far forward each leg reaches, front to back.
const HIP_Z: PackedFloat32Array = [-0.2, -0.12, -0.03, 0.05]
const REACH_DEG: PackedFloat32Array = [58.0, 24.0, -16.0, -54.0]
const HIP_OUT: float = 0.14
const HIP_UP: float = 0.18
const KNEE_UP: float = 0.27
const KNEE_OUT: float = 0.13
const FOOT_OUT: float = 0.27
const FOOT_UP: float = 0.065
const ANKLE_UP: float = 0.012
const THIGH_THICK: float = 0.058
const SHIN_THICK: float = 0.054

const ABDOMEN_AT := Vector3(0.0, 0.27, 0.27)
const ABDOMEN_SIZE := Vector3(0.26, 0.23, 0.28)
const PROSOMA_AT := Vector3(0.0, 0.2, -0.11)
const PROSOMA_SIZE := Vector3(0.2, 0.15, 0.2)
const SHOULDER := Vector3(0.15, 0.14, -0.22)
const ELBOW := Vector3(0.215, 0.15, -0.33)
const PALM := Vector3(0.205, 0.25, -0.375)

const EYE := Color(0.03, 0.03, 0.05)
const SHINE := Color(0.86, 0.9, 0.94)
const CREAM := Color(0.96, 0.82, 0.6)
## A mark sewn on top stands this proud of the coat, so the fur under it stays under it.
const SEWN_ON: float = 0.02
## How long the fur of a leg is, in parts of the longest.
const LEG_FUZZ: float = 0.5
## Where along the shin the sock begins.
const SOCK_FROM: float = 0.72

## The plush looks, by species id. Colors are bolder than a real one's: they have to
## read from across the dome. [PLACEHOLDER]
static var _looks: Dictionary[String, Look] = {}
static var _built: Dictionary[String, Build] = {}


## One species' coat. A zone list paints a ball in slices along `axis` ("y": top to bottom,
## "z": front to back): each is [how far the slice reaches (0.0 to 1.0), colour, kind].
class Look:
	var abdomen := Color(0.33, 0.2, 0.14)
	var prosoma := Color(0.5, 0.32, 0.19)
	var leg := Color(0.29, 0.18, 0.13)
	var knee := Color.TRANSPARENT
	var sock := PlushLooks.CREAM
	var muzzle := Color(0.66, 0.46, 0.28)
	var spinneret := Color.TRANSPARENT
	var size: float = 1.0
	var leg_long: float = 1.0
	var leg_thick: float = 1.0
	var abdomen_size := Vector3.ONE
	var fluff: float = 1.0
	var abdomen_axis: String = "y"
	var abdomen_zones: Array = []
	var prosoma_axis: String = "y"
	var prosoma_zones: Array = []
	## Bands on every thigh and shin: [from, to, colour] or [from, to, colour, kind].
	var thigh_bands: Array = []
	var shin_bands: Array = []
	## Small things on top of the coat: &"curls", &"gems", &"cracks", &"reticle", &"ice".
	var extra: StringName = &""
	var extra_color := Color.WHITE
	## The marks a test can ask for by name.
	var marks: PackedStringArray = []


## A built mesh and where its joints are at rest, in the spider's own space (it faces -z and
## stands on y = 0).
class Build:
	var mesh: ArrayMesh
	var triangles: int = 0
	var hips: PackedVector3Array = []
	var knees: PackedVector3Array = []
	var ankles: PackedVector3Array = []
	var shoulders: PackedVector3Array = []
	var elbows: PackedVector3Array = []
	var neck := Vector3.ZERO
	var marks: PackedStringArray = []
	var size: float = 1.0
	## How thick a shin is under its fur, and how long that fur is (0.0 to 1.0).
	var shin_thick: float = 0.0
	var leg_fuzz: float = 0.0


static func has_look(species_id: String) -> bool:
	return _all().has(species_id)


static func ids() -> Array[String]:
	return _all().keys()


## A species' look. One that has none of its own wears the Curlyhair's coat without the curls.
static func of(species_id: String) -> Look:
	return _all().get(species_id, _all()["plain"])


static func build(species_id: String, form: Form, material: Material) -> Build:
	var key: String = "%s/%d" % [species_id if has_look(species_id) else "plain", form]
	if not _built.has(key):
		_built[key] = _build(of(species_id), form, material)
	return _built[key]


static func _all() -> Dictionary[String, Look]:
	if not _looks.is_empty():
		return _looks
	var slate := Color(0.2, 0.24, 0.31)
	var amber: Color = ScopeTheme.AMBER
	var enamel: Color = ScopeTheme.ENAMEL_TOP
	var terra: Color = ScopeTheme.TERRA
	var felt: float = PlushMesh.FELT

	_looks["plain"] = Look.new()

	var curly := Look.new()
	curly.extra = &"curls"
	curly.extra_color = Color(0.93, 0.68, 0.3)
	curly.fluff = 1.15
	curly.marks = ["curls"]
	_looks["curlyhair"] = curly

	var redknee := Look.new()
	redknee.abdomen = Color(0.15, 0.12, 0.13)
	redknee.prosoma = Color(0.86, 0.6, 0.36)
	redknee.prosoma_zones = [[0.3, Color(0.17, 0.13, 0.13), felt], [1.0, null, felt]]
	redknee.leg = Color(0.16, 0.13, 0.14)
	redknee.knee = Color(0.96, 0.4, 0.13)
	redknee.thigh_bands = [[0.62, 1.0, Color(0.96, 0.4, 0.13)]]
	redknee.shin_bands = [[0.0, 0.3, Color(0.96, 0.4, 0.13)]]
	redknee.muzzle = Color(0.3, 0.22, 0.2)
	redknee.sock = Color(0.99, 0.84, 0.62)
	redknee.extra = &"curls"
	redknee.extra_color = Color(0.85, 0.36, 0.2)
	redknee.marks = ["knees", "curls"]
	_looks["mexican_redknee"] = redknee

	var black := Look.new()
	black.abdomen = Color(0.1, 0.1, 0.13)
	black.prosoma = Color(0.16, 0.16, 0.21)
	black.leg = Color(0.11, 0.11, 0.15)
	black.muzzle = Color(0.24, 0.24, 0.31)
	black.sock = Color(0.55, 0.56, 0.68)
	black.fluff = 1.3
	black.abdomen_size = Vector3(1.05, 1.05, 1.03)
	black.marks = ["velvet"]
	_looks["brazilian_black"] = black

	# A climber: dark velvet all over but for her feet.
	var pinktoe := Look.new()
	pinktoe.abdomen = Color(0.13, 0.1, 0.15)
	pinktoe.prosoma = Color(0.25, 0.2, 0.28)
	pinktoe.leg = Color(0.15, 0.12, 0.17)
	pinktoe.shin_bands = [[0.72, 1.0, Color(0.98, 0.5, 0.64)]]
	pinktoe.muzzle = Color(0.36, 0.28, 0.38)
	pinktoe.sock = Color(1.0, 0.56, 0.7)
	pinktoe.fluff = 1.2
	pinktoe.abdomen_size = Vector3(0.96, 1.0, 1.06)
	pinktoe.marks = ["velvet", "pink feet"]
	_looks["pinktoe"] = pinktoe

	var cobalt := Look.new()
	cobalt.abdomen = Color(0.2, 0.27, 0.5)
	cobalt.prosoma = Color(0.32, 0.45, 0.72)
	cobalt.leg = Color(0.1, 0.3, 0.92)
	cobalt.knee = Color(0.25, 0.5, 1.0)
	cobalt.muzzle = Color(0.5, 0.62, 0.9)
	cobalt.sock = Color(0.8, 0.92, 1.0)
	cobalt.marks = ["blue legs"]
	_looks["cobalt_sentinel"] = cobalt

	var terracotta := Look.new()
	terracotta.abdomen = Color(0.45, 0.33, 0.27)
	terracotta.prosoma = Color(0.64, 0.5, 0.4)
	terracotta.leg = Color(0.37, 0.28, 0.24)
	terracotta.knee = terra
	terracotta.thigh_bands = [[0.6, 1.0, terra]]
	terracotta.shin_bands = [[0.0, 0.34, terra]]
	terracotta.abdomen_axis = "z"
	terracotta.abdomen_zones = [[0.74, null, felt], [1.0, terra.darkened(0.1), felt]]
	terracotta.marks = ["knees"]
	_looks["terracotta_knee"] = terracotta

	var weaver := Look.new()
	var emerald := Color(0.16, 0.86, 0.52)
	weaver.abdomen = Color(0.4, 0.42, 0.45)
	weaver.prosoma = Color(0.55, 0.57, 0.6)
	weaver.leg = Color(0.33, 0.36, 0.4)
	weaver.shin_bands = [[0.3, 0.62, emerald.darkened(0.15)]]
	weaver.muzzle = Color(0.62, 0.66, 0.68)
	weaver.sock = Color(0.78, 1.0, 0.88)
	weaver.extra = &"gems"
	weaver.extra_color = emerald
	weaver.marks = ["gems", "emerald bands"]
	_looks["crystal_weaver"] = weaver

	var silk := Look.new()
	var silver := Color(0.88, 0.9, 0.98)
	silk.abdomen = Color(0.23, 0.21, 0.31)
	silk.abdomen_axis = "z"
	silk.abdomen_zones = [[0.3, null, felt], [0.38, silver, felt], [0.52, null, felt], [0.6, silver, felt],
		[0.74, null, felt], [0.82, silver, felt], [1.0, null, felt]]
	silk.prosoma = Color(0.36, 0.33, 0.47)
	silk.leg = Color(0.25, 0.23, 0.34)
	silk.muzzle = Color(0.5, 0.47, 0.62)
	silk.sock = silver
	silk.spinneret = silver
	silk.marks = ["silk rings"]
	_looks["orbital_silk_spinner"] = silk

	var vent := Look.new()
	vent.abdomen = Color(0.19, 0.19, 0.23)
	vent.prosoma = Color(0.27, 0.27, 0.32)
	vent.prosoma_zones = [[0.36, ScopeTheme.ENAMEL_INSET, felt], [1.0, null, felt]]
	vent.leg = ScopeTheme.ENAMEL_LIP
	vent.muzzle = ScopeTheme.ENAMEL_INSET
	vent.sock = terra
	vent.fluff = 0.6
	vent.extra = &"cracks"
	vent.extra_color = terra.lightened(0.1)
	vent.marks = ["cracks", "slag"]
	_looks[RareSpiderLook.VENT_ID] = vent

	var banded := Look.new()
	banded.abdomen = slate
	banded.abdomen_axis = "z"
	banded.abdomen_zones = [[0.34, null, felt], [0.38, enamel, felt], [0.58, amber, felt], [0.62, enamel, felt], [1.0, null, felt]]
	banded.prosoma = Color(0.33, 0.39, 0.49)
	# The band again as a collar and on the legs: it has to read from the front too.
	banded.prosoma_axis = "z"
	banded.prosoma_zones = [[0.45, null, felt], [0.62, amber, felt], [1.0, null, felt]]
	banded.leg = Color(0.24, 0.29, 0.37)
	banded.thigh_bands = [[0.5, 0.86, amber]]
	banded.shin_bands = [[0.5, 0.64, enamel]]
	banded.muzzle = Color(0.48, 0.55, 0.66)
	banded.sock = enamel
	banded.leg_long = 1.12
	banded.abdomen_size = Vector3(0.94, 0.94, 0.98)
	banded.marks = ["band", "collar", "leg bands"]
	_looks[RareSpiderLook.BANDED_ID] = banded

	var rime := Look.new()
	var frost: Color = ScopeTheme.INK
	rime.abdomen = Color(0.2, 0.3, 0.44)
	rime.abdomen_zones = [[0.2, frost, felt], [0.27, Color(0.62, 0.8, 0.92), felt], [1.0, null, felt]]
	rime.prosoma = Color(0.3, 0.42, 0.58)
	rime.prosoma_zones = [[0.34, enamel, felt], [1.0, null, felt]]
	rime.leg = Color(0.24, 0.34, 0.5)
	rime.shin_bands = [[0.5, 0.72, Color(0.8, 0.9, 0.97)]]
	rime.muzzle = Color(0.55, 0.68, 0.82)
	rime.sock = frost
	rime.extra = &"ice"
	rime.extra_color = Color(0.75, 0.93, 1.0)
	rime.marks = ["frost cap", "frost ridge", "ice"]
	_looks[RareSpiderLook.RIME_ID] = rime

	var glint := Look.new()
	glint.abdomen = Color(0.15, 0.17, 0.24)
	glint.prosoma = Color(0.23, 0.26, 0.35)
	glint.prosoma_zones = [[0.36, amber, PlushMesh.METAL], [1.0, null, felt]]
	glint.leg = Color(0.18, 0.21, 0.29)
	glint.thigh_bands = [[0.74, 0.94, amber, PlushMesh.METAL]]
	glint.muzzle = Color(0.4, 0.44, 0.55)
	glint.sock = enamel
	glint.extra = &"reticle"
	glint.extra_color = amber
	glint.marks = ["glint plate", "reticle", "speck"]
	_looks[RareSpiderLook.GLINT_ID] = glint

	var titan := Look.new()
	titan.abdomen = ScopeTheme.ENAMEL_LIP
	titan.abdomen_zones = [[0.3, terra, felt], [0.34, terra.darkened(0.3), felt], [1.0, null, felt]]
	titan.prosoma = ScopeTheme.ENAMEL_INSET
	titan.prosoma_zones = [[0.3, terra, felt], [1.0, null, felt]]
	titan.leg = Color(0.4, 0.35, 0.28)
	titan.muzzle = ScopeTheme.ENAMEL_TOP
	titan.size = RareSpiderLook.TITAN_SCALE
	titan.leg_long = 0.94
	titan.leg_thick = 1.3
	titan.abdomen_size = Vector3(1.12, 1.1, 1.1)
	titan.marks = ["dorsal plate", "big"]
	_looks[RareSpiderLook.TITAN_ID] = titan

	var drifter := Look.new()
	var tin := Color(0.58, 0.62, 0.7)
	drifter.abdomen = Color(0.86, 0.88, 0.9)
	drifter.abdomen_axis = "z"
	drifter.abdomen_zones = [[0.3, null, felt], [0.35, tin, felt], [0.62, null, felt], [0.67, tin, felt], [1.0, null, felt]]
	drifter.prosoma = Color(0.93, 0.92, 0.88)
	drifter.leg = Color(0.76, 0.8, 0.85)
	drifter.muzzle = Color(0.98, 0.95, 0.88)
	drifter.sock = Color(0.93, 0.55, 0.33)
	drifter.leg_long = 1.3
	drifter.leg_thick = 0.86
	drifter.abdomen_size = Vector3(0.86, 0.88, 0.86)
	drifter.marks = ["pale", "long legs", "can ribs"]
	_looks["tin_can_drifter"] = drifter

	var ember := Look.new()
	var white := Color(0.95, 0.98, 1.0)
	var glow := Color(1.0, 0.45, 0.1)
	ember.abdomen = Color(0.2, 0.17, 0.2)
	ember.abdomen_axis = "z"
	ember.abdomen_zones = [[0.7, null, felt], [0.76, Color(0.6, 0.2, 0.1), felt], [1.0, glow, felt]]
	ember.prosoma = Color(0.3, 0.25, 0.28)
	ember.prosoma_zones = [[0.34, white, felt], [1.0, null, felt]]
	ember.leg = Color(0.2, 0.17, 0.2)
	ember.knee = white
	ember.thigh_bands = [[0.42, 0.54, glow], [0.68, 1.0, white]]
	ember.shin_bands = [[0.0, 0.3, white]]
	ember.muzzle = Color(0.42, 0.34, 0.36)
	ember.sock = white
	ember.marks = ["frost knees", "ember"]
	_looks["frostline_ember_knee"] = ember

	# Kestrel's three show tarantulas, each in her own colours (ShowTank.PAINT).
	for id: String in ShowTank.PAINT:
		var paint: Dictionary = ShowTank.PAINT[id]
		var mark: Color = paint["mark"]
		var show := Look.new()
		show.abdomen = paint["back"]
		show.prosoma = paint["front"]
		show.leg = paint["leg"]
		show.knee = mark
		show.muzzle = (paint["leg"] as Color).darkened(0.15)
		match id:
			"goliath_birdeater":
				# The biggest there is: broad, thick-legged and shaggy.
				show.abdomen_size = Vector3(1.2, 1.1, 1.12)
				show.leg_thick = 1.25
				show.fluff = 1.25
				show.shin_bands = [[0.0, 0.2, mark]]
				show.sock = mark.lightened(0.3)
				show.marks = ["stout", "pale knees"]
			"gooty_sapphire":
				# Slim and long in the leg, banded pale, with the pale fern down her back.
				show.leg_long = 1.12
				show.leg_thick = 0.9
				show.thigh_bands = [[0.5, 0.78, mark]]
				show.shin_bands = [[0.0, 0.24, mark]]
				show.sock = (paint["front"] as Color).lightened(0.5)
				show.extra = &"fern"
				show.extra_color = mark
				show.marks = ["fern", "pale bands"]
			"greenbottle_blue":
				# Three colours: a teal front, a fluffy orange back and blue legs.
				show.fluff = 1.35
				show.spinneret = (paint["back"] as Color).darkened(0.2)
				show.sock = (paint["back"] as Color).lightened(0.45)
				show.marks = ["orange back", "blue legs"]
		_looks[id] = show
	return _looks


static func _build(look: Look, form: Form, material: Material) -> Build:
	var out := Build.new()
	out.marks = look.marks
	out.size = look.size
	var m := PlushMesh.new()
	var young: bool = form == Form.YOUNG
	var male: bool = form == Form.MALE
	# A young one is rounder, with a big head and big eyes; a male is slighter, with long legs.
	var abdomen_r: Vector3 = ABDOMEN_SIZE * look.abdomen_size * (0.8 if male else 1.0)
	if young:
		abdomen_r = Vector3.ONE * 0.21 * look.abdomen_size
	var abdomen_c := Vector3(0.0, 0.04 + abdomen_r.y, ABDOMEN_AT.z - ABDOMEN_SIZE.z + abdomen_r.z)
	var head: float = 1.22 if young else 1.0
	var prosoma_r: Vector3 = PROSOMA_SIZE * head * (Vector3(1.0, 1.12, 1.0) if young else Vector3.ONE)
	var prosoma_c: Vector3 = PROSOMA_AT + Vector3(0.0, prosoma_r.y - PROSOMA_SIZE.y, 0.0)
	var eye: float = 1.3 if young else 1.0
	var reach: float = look.leg_long * (0.8 if young else 1.12 if male else 1.0)
	var thick: float = look.leg_thick * (1.12 if young else 0.92 if male else 1.0)
	out.neck = Vector3(0.0, 0.24, 0.03)
	out.shin_thick = SHIN_THICK * thick
	out.leg_fuzz = LEG_FUZZ * look.fluff
	# A point of the face, moved with the head as it grows.
	var face: Callable = func(at: Vector3) -> Vector3:
		return prosoma_c + (at - PROSOMA_AT) * head

	m.bone = ABDOMEN
	m.fuzz = look.fluff
	_zoned(m, abdomen_c, abdomen_r, look.abdomen_axis, look.abdomen_zones, look.abdomen, 16, 10)
	_extras(m, look, abdomen_c, abdomen_r)
	m.kind = PlushMesh.FELT
	m.fuzz = 0.4
	var spin: Color = look.spinneret if look.spinneret.a > 0.0 else look.muzzle
	for side: float in [-1.0, 1.0]:
		var root: Vector3 = abdomen_c + Vector3(0.035 * side, -0.07, abdomen_r.z - 0.03)
		m.limb(root, root + Vector3(0.015 * side, 0.02, 0.075), 0.027, 0.02, spin, 6)

	m.bone = BODY
	m.fuzz = look.fluff
	_zoned(m, prosoma_c, prosoma_r, look.prosoma_axis, look.prosoma_zones, look.prosoma, 14, 8)
	for side: float in [-1.0, 1.0]:
		var mirror := Vector3(side, 1.0, 1.0)
		m.kind = PlushMesh.FELT
		m.fuzz = 0.45
		m.ball(face.call(Vector3(0.06, 0.11, -0.29) * mirror), Vector3(0.06, 0.072, 0.058) * head, look.muzzle, 8, 5)
		# Eight eyes: two large in front with a catch-light, six small around them.
		m.fuzz = 0.0
		m.kind = PlushMesh.EYE
		var big: Vector3 = face.call(Vector3(0.085, 0.25, -0.265) * mirror)
		m.ball(big, Vector3.ONE * 0.058 * eye, EYE, 10, 6)
		for small: Array in [[Vector3(0.033, 0.318, -0.225), 0.021], [Vector3(0.152, 0.265, -0.2), 0.023], [Vector3(0.065, 0.34, -0.16), 0.018]]:
			m.ball(face.call((small[0] as Vector3) * mirror), Vector3.ONE * float(small[1]) * eye, EYE, 6, 4)
		m.kind = PlushMesh.SHINE
		m.ball(big + Vector3(0.02, 0.03, -0.042) * eye, Vector3.ONE * 0.02 * eye, SHINE, 6, 4)
		m.ball(big + Vector3(-0.022, -0.014, -0.05) * eye, Vector3.ONE * 0.009 * eye, SHINE, 4, 2)
		# Pedipalps, held up like hands. A male's end in boxing gloves.
		m.kind = PlushMesh.FELT
		m.fuzz = 0.6
		var side_at: int = 0 if side < 0.0 else 1
		var shoulder: Vector3 = face.call(SHOULDER * mirror)
		var elbow: Vector3 = face.call(ELBOW * mirror)
		var palm: Vector3 = face.call(PALM * mirror)
		out.shoulders.append(shoulder)
		out.elbows.append(elbow)
		m.bone = PALP + side_at * 2
		m.limb(shoulder, elbow, 0.042, 0.042, look.leg, 8)
		m.bone = PALP + side_at * 2 + 1
		m.limb(elbow, palm, 0.042, 0.042, look.leg, 8)
		m.fuzz = 0.45
		m.ball(palm, Vector3.ONE * (0.072 if male else 0.055), look.sock, 8, 5)
		m.bone = BODY

	# Eight short legs in socks.
	for side: float in [-1.0, 1.0]:
		for i: int in HIP_Z.size():
			var leg: int = (0 if side < 0.0 else 4) + i
			var yaw: float = deg_to_rad(REACH_DEG[i])
			var way := Vector3(side * cos(yaw), 0.0, -sin(yaw))
			var hip := Vector3(HIP_OUT * side, HIP_UP, HIP_Z[i])
			var knee: Vector3 = Vector3(HIP_OUT * side, KNEE_UP * (0.92 if young else 1.0), HIP_Z[i]) + way * KNEE_OUT * reach
			var foot: Vector3 = Vector3(HIP_OUT * side, FOOT_UP * thick, HIP_Z[i]) + way * FOOT_OUT * reach
			var ankle: Vector3 = foot + Vector3.UP * ANKLE_UP
			out.hips.append(hip)
			out.knees.append(knee)
			out.ankles.append(ankle)
			m.kind = PlushMesh.FELT
			m.fuzz = LEG_FUZZ * look.fluff
			m.bone = LEG + leg * 2
			_banded(m, hip, knee, THIGH_THICK * thick, look.leg, look.thigh_bands, look.fluff)
			m.bone = LEG + leg * 2 + 1
			m.ball(knee, Vector3.ONE * 0.064 * thick, look.knee if look.knee.a > 0.0 else look.leg, 6, 3)
			# The sock comes up the shin, so no leg fur shows through its own.
			_banded(m, knee, ankle, SHIN_THICK * thick, look.leg, look.shin_bands + [[SOCK_FROM, 1.0, look.sock]], look.fluff)
			m.kind = PlushMesh.FELT
			m.fuzz = 0.6
			m.ball(foot, Vector3(0.08, 0.068, 0.08) * thick, look.sock, 8, 4)
	out.triangles = m.triangles()
	out.mesh = m.commit(material)
	return out


## A limb with the look's bands. A band of another kind (metal) is its own ring, with no fur.
static func _banded(m: PlushMesh, a: Vector3, b: Vector3, thick: float, color: Color, bands: Array, fluff: float) -> void:
	var soft: Array = bands.filter(func(band: Array) -> bool: return band.size() < 4)
	m.limb(a, b, thick, thick, color, 8, soft)
	for band: Array in bands:
		if band.size() < 4:
			continue
		m.kind = band[3]
		m.fuzz = 0.0
		var proud: float = thick + 0.03 * LEG_FUZZ * fluff + 0.004
		m.limb(a.lerp(b, band[0]), a.lerp(b, band[1]), proud, proud, band[2], 6)
		m.kind = PlushMesh.FELT
		m.fuzz = LEG_FUZZ * fluff


## A ball painted in slices along an axis.
static func _zoned(m: PlushMesh, c: Vector3, r: Vector3, axis: String, zones: Array, base: Color, around: int, rings: int) -> void:
	var fuzz: float = m.fuzz
	var turn := Basis.IDENTITY
	var size: Vector3 = r
	if axis == "z":
		# The poles front and back: the slices are hoops around the body, the first in front.
		turn = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
		size = Vector3(r.x, r.z, r.y)
	if zones.is_empty():
		zones = [[1.0, null, PlushMesh.FELT]]
	var from: float = 0.0
	for zone: Array in zones:
		var to: float = zone[0]
		m.kind = zone[2]
		m.fuzz = fuzz if m.kind == PlushMesh.FELT else 0.0
		m.ball(c, size, base if zone[1] == null else zone[1], around, maxi(1, roundi(float(rings) * (to - from))), turn, from, to)
		from = to
	m.kind = PlushMesh.FELT
	m.fuzz = fuzz


## The small things on top of the abdomen's coat.
static func _extras(m: PlushMesh, look: Look, c: Vector3, r: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 461
	m.fuzz = 0.0
	m.kind = PlushMesh.FELT
	match look.extra:
		&"curls":
			# Loops of yarn standing out of the fur.
			for i: int in 13:
				var around: float = TAU * (float(i) + rng.randf() * 0.6) / 13.0 * 2.618
				var up: float = lerpf(0.05, 0.95, float(i) / 12.0)
				var out := Vector3(cos(around) * sqrt(1.0 - up * up), up, sin(around) * sqrt(1.0 - up * up))
				var across: Vector3 = out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized().rotated(out, rng.randf() * TAU)
				m.loop(c + out * r + out * 0.012, Basis(across, out, across.cross(out)), 0.036, 0.011, look.extra_color, 0.72, 4, 3)
		&"gems":
			m.kind = PlushMesh.GEM
			for at: Vector2 in [Vector2(0.0, 0.0), Vector2(0.5, 0.25), Vector2(-0.5, 0.2), Vector2(0.28, -0.5), Vector2(-0.3, -0.48), Vector2(0.0, 0.62), Vector2(0.62, -0.2), Vector2(-0.64, -0.14)]:
				var out: Vector3 = Vector3(at.x, sqrt(maxf(1.0 - at.length_squared(), 0.0)), at.y).normalized()
				var tall: float = 0.07 if at == Vector2.ZERO else 0.05
				m.gem(c + out * r + out * 0.02, PlushMesh.facing(Vector3.ZERO, (out / r).normalized()), Vector3(0.028, tall, 0.028), look.extra_color)
		&"ice":
			m.kind = PlushMesh.GEM
			for z: float in [-0.5, -0.1, 0.3, 0.66]:
				var out: Vector3 = Vector3(0.0, sqrt(1.0 - z * z), z)
				m.gem(c + out * r + out * 0.015, PlushMesh.facing(Vector3.ZERO, (out / r).normalized()), Vector3(0.022, 0.055 - absf(z) * 0.02, 0.022), look.extra_color)
		&"fern":
			# A pale stripe down her back with a leaf to each side of it, sewn on.
			for i: int in 5:
				var z: float = lerpf(-0.62, 0.62, float(i) / 4.0)
				var out := Vector3(0.0, sqrt(1.0 - z * z), z)
				var wide: float = 0.03 + 0.04 * float(i % 2)
				m.ball(c + out * r + out * SEWN_ON * 0.4, Vector3(wide, 0.016, 0.034), look.extra_color, 8, 3, PlushMesh.facing(Vector3.ZERO, (out / r).normalized()))
		&"cracks":
			# Painted lines, one long and two across. They do not glow.
			for line: Array in [[Vector2(0.0, -0.8), Vector2(0.06, 0.85)], [Vector2(-0.62, -0.2), Vector2(0.5, -0.36)], [Vector2(-0.45, 0.42), Vector2(0.6, 0.3)]]:
				var before := Vector3.ZERO
				for step: int in 7:
					var at: Vector2 = (line[0] as Vector2).lerp(line[1], float(step) / 6.0) + Vector2(0.05 if step % 2 == 0 else -0.05, 0.0).rotated(1.0)
					var out: Vector3 = Vector3(at.x, sqrt(maxf(1.0 - at.length_squared(), 0.0)), at.y).normalized()
					var here: Vector3 = c + out * r + out * SEWN_ON * 0.6
					if step > 0:
						m.limb(before, here, 0.012, 0.012, look.extra_color, 4)
					before = here
		&"reticle":
			# A brass ring and cross-hairs on her back, and a pale speck in the middle.
			m.kind = PlushMesh.METAL
			var top: Vector3 = c + Vector3.UP * (r.y * sqrt(1.0 - pow(0.1 / r.x, 2.0)) + 0.034)
			m.loop(top, Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), 0.1, 0.012, look.extra_color, 1.0, 12, 4)
			for way: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
				for side: float in [-1.0, 1.0]:
					m.limb(top + way * side * 0.07, top + way * side * 0.15 - Vector3.UP * 0.022, 0.009, 0.009, look.extra_color, 4)
			m.kind = PlushMesh.SHINE
			m.ball(c + Vector3.UP * (r.y + 0.03), Vector3.ONE * 0.022, ScopeTheme.ENAMEL_TOP, 6, 4)
	m.kind = PlushMesh.FELT
	m.fuzz = look.fluff
