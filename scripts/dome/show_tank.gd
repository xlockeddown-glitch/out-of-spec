class_name ShowTank
extends Node3D
## One of Kestrel's show tarantulas (SpecialPets) in her glass tank, built from plain shapes. The
## tank's inside is data/show_tarantulas.json's, and she is a third of it from foot to foot the way
## she lives (TankRoom.SPANS, Ryan's rule): along the floor for one of the ground, upward for one of
## the trees, and both ways for one that does either. The Long List's stand and the dome (ShowTanks)
## show the same tank. Only a look: no climate, no silk, no molt. She faces +Z, and the tank's foot
## is y 0. The colours follow her real ones; every other size here is a [PLACEHOLDER].

const FRAME := Color(0.24, 0.17, 0.12)
const RIM := Color(0.45, 0.42, 0.38)
const WOOD := Color(0.52, 0.38, 0.25)
const HOLE := Color(0.06, 0.045, 0.04)
const LEAF := Color(0.40, 0.30, 0.16)
const LEAF_GREEN := Color(0.32, 0.38, 0.20)
const WATER := Color(0.50, 0.74, 0.88)
const GLASS := Color(0.80, 0.90, 0.95, 0.03)
const WEB := Color(0.92, 0.94, 0.98, 0.20)
const STRAND := Color(0.95, 0.96, 0.98, 0.55)
## The tray under the bed, the bed itself, and the lid, m.
const TRAY_M: float = 0.05
const BED_M: float = 0.05
const LID_M: float = 0.045
const POST_M: float = 0.022
## How each species is painted: bed, front of the body, back, legs, the light marks on them.
const PAINT: Dictionary[String, Dictionary] = {
	"goliath_birdeater": { "bed": Color(0.25, 0.17, 0.11), "front": Color(0.42, 0.28, 0.18), "back": Color(0.33, 0.20, 0.13),
		"leg": Color(0.44, 0.29, 0.19), "mark": Color(0.62, 0.47, 0.35), "stout": 1.3 },
	"gooty_sapphire": { "bed": Color(0.33, 0.24, 0.16), "front": Color(0.42, 0.52, 0.80), "back": Color(0.20, 0.30, 0.62),
		"leg": Color(0.16, 0.32, 0.80), "mark": Color(0.93, 0.89, 0.66), "stout": 0.95 },
	"greenbottle_blue": { "bed": Color(0.66, 0.50, 0.34), "front": Color(0.13, 0.36, 0.34), "back": Color(0.80, 0.36, 0.12),
		"leg": Color(0.13, 0.25, 0.66), "mark": Color(0.10, 0.19, 0.50), "stout": 1.0 },
}
## Her legs, front pair first: how far round from straight ahead, degrees, and how long, in shares of the longest.
const LEG_WAYS: Array[Vector2] = [Vector2(32.0, 1.0), Vector2(68.0, 0.9), Vector2(112.0, 0.88), Vector2(148.0, 1.0)]
## Now and then she lifts a front leg, and lets it down again: from dusk on, and by day too where she is
## one of DAY_TOO.
const LIFT_EVERY_S: float = 7.0
const LIFT_S: float = 1.6
const LIFT_DEG: float = 26.0
## A plush one stays this far off the glass, m.
const OFF_GLASS_M: float = 0.012

var id: String = ""
## Length, headroom over the bed, depth, m.
var inside: Vector3
var spider: Node3D
## Out by day as well: "primarily nocturnal but are frequently active during the day" (Tarantula Cribs'
## care guide for C. cyaneopubescens, read 2026-12-22). The other two keep to their hole by day.
const DAY_TOO: Array[String] = ["greenbottle_blue"]
var _lifts: Array[Node3D] = []
## Where she is by night, as _furnish_*() puts her, and by day; which it is, and how far she is between.
var _by_night: Transform3D
var _by_day: Transform3D
var _is_out: bool = true
var _way: float = -1.0
var _clock_s: float = 0.0
## What the strands of her web are drawn with.
var _strand: StandardMaterial3D
## Her tank's solid parts, by what the closer look (TankCloseup) does with them: the frame goes, for
## it is all round her as the glass is, and the floor under her stays. Her dish is a little taller than the floor may be.
var _frame := Node3D.new()
var _floor := Node3D.new()
var _water := Node3D.new()
var _home := Node3D.new()


static func make(species_id: String) -> ShowTank:
	var made := ShowTank.new()
	made.id = species_id
	made.name = "ShowTank"
	var size: Array = SpecialPets.row(species_id)["inside_m"]
	made.inside = Vector3(float(size[0]), float(size[1]), float(size[2]))
	made._build()
	made._set_places()
	return made


## The longest line across her that this tank has three of, m.
func span_m() -> float:
	return room_m() / (TankRoom.SPANS * TankRoom.SPARE)


## The room the rule goes by.
func room_m() -> float:
	match str(SpecialPets.row(id)["habit"]):
		"tree":
			return inside.y
		"both":
			return minf(inside.x, inside.y)
	return inside.x


## The tank from outside.
func outside() -> Vector3:
	return Vector3(inside.x + POST_M * 2.0, floor_y() + inside.y + LID_M, inside.z + POST_M * 2.0)


func floor_y() -> float:
	return TRAY_M + BED_M


## Her water dish, which stays in the closer look.
func dish() -> Node3D:
	return _water


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_keep_habits(delta)
	if GameSettings.reduced_effects() or not _is_out:
		return
	_clock_s = fmod(_clock_s + delta, LIFT_EVERY_S * 100.0)
	var beat: int = floori(_clock_s / LIFT_EVERY_S)
	var t: float = fmod(_clock_s, LIFT_EVERY_S) / LIFT_S
	for i: int in _lifts.size():
		_lifts[i].rotation.x = -deg_to_rad(LIFT_DEG) * (sin(t * PI) if t < 1.0 and beat % _lifts.size() == i else 0.0)


## In her hole by day, out of it from dusk on (SpiderHabits), with a slow walk between them that never
## starts while the lens is close to her.
func _keep_habits(delta: float) -> void:
	var out: bool = id in DAY_TOO or SpiderHabits.part_now(id) != SpiderHabits.Part.DAY
	if _way < 0.0 or (GameSettings.reduced_effects() and (out != _is_out or _way < 1.0)):
		_is_out = out
		_way = 1.0
	elif out != _is_out and not SpiderHabits.lens_near(self):
		_is_out = out
		_way = 0.0
	elif _way == 1.0:
		return
	_way = minf(_way + delta * SpiderHabits.SPANS_S * span_m() / maxf(_by_day.origin.distance_to(_by_night.origin), 0.001), 1.0)
	spider.transform = (_by_day if _is_out else _by_night).interpolate_with(_by_night if _is_out else _by_day, _way)
	if not _is_out:
		for hip: Node3D in _lifts:
			hip.rotation.x = 0.0


## Her two places, once the tank is furnished.
func _set_places() -> void:
	_by_night = spider.transform
	_by_day = _by_night
	match id:
		"goliath_birdeater":
			# Under the slab, in the mouth of her burrow, with her face and front legs out.
			_by_day = Transform3D(Basis(Vector3.UP, 0.25).scaled_local(spider.scale), _on_floor(-0.27, 0.09))
		"gooty_sapphire":
			_by_day.origin.y = floor_y() + inside.y * 0.7  # over the hole, in her web


# --- The tank ------------------------------------------------------------------

func _build() -> void:
	var paint: Dictionary = PAINT[id]
	var out: Vector3 = outside()
	for group: Node3D in [_frame, _floor, _water, _home]:
		add_child(group)
	PetModel._box(Vector3(0.0, TRAY_M / 2.0, 0.0), Vector3(out.x, TRAY_M, out.z), FRAME, _floor)
	PetModel._box(Vector3(0.0, TRAY_M + BED_M / 2.0, 0.0), Vector3(inside.x, BED_M, inside.z), paint["bed"], _floor)
	var high: float = BED_M + inside.y
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			PetModel._box(Vector3(x * (inside.x + POST_M) / 2.0, TRAY_M + high / 2.0, z * (inside.z + POST_M) / 2.0),
				Vector3(POST_M, high, POST_M), FRAME, _frame)
	var lid := Node3D.new()
	lid.position.y = TRAY_M + high + LID_M / 2.0
	_frame.add_child(lid)
	# A frame with a mesh in it, so that the dome's light still comes in.
	for side: float in [-1.0, 1.0]:
		PetModel._box(Vector3(0.0, 0.0, side * (out.z - 0.05) / 2.0), Vector3(out.x, LID_M, 0.05), FRAME, lid)
		PetModel._box(Vector3(side * (out.x - 0.05) / 2.0, 0.0, 0.0), Vector3(0.05, LID_M, out.z - 0.1), FRAME, lid)
	PetModel._box(Vector3(0.0, LID_M / 2.0, 0.0), Vector3(0.12, 0.02, 0.03), RIM, lid)
	var pane: StandardMaterial3D = _clear(GLASS)
	_sheet("Glass", Vector3(0.0, TRAY_M + high / 2.0, inside.z / 2.0), Vector3(inside.x, high, 0.004), pane)
	for x: float in [-1.0, 1.0]:
		_sheet("Glass", Vector3(x * inside.x / 2.0, TRAY_M + high / 2.0, 0.0), Vector3(0.004, high, inside.z), pane)
	JoinedParts.clear(self, pane, "Glass")  # all three of one color, so which is drawn first is all the same
	# The back is painted, so she stands out from whatever the tank hangs before.
	_sheet("Back", Vector3(0.0, TRAY_M + high / 2.0, -inside.z / 2.0 - 0.004), Vector3(inside.x, high, 0.008), TunnelLook.flat_mat((paint["bed"] as Color).darkened(0.45)))
	spider = _plush(id) if CuteLook.enabled() else tarantula(id)
	spider.name = "Tarantula"
	add_child(spider)
	spider.scale = Vector3.ONE * span_m() / TankRoom.leg_span(spider)
	match id:
		"goliath_birdeater":
			_furnish_burrow()
		"gooty_sapphire":
			_furnish_trunk()
		"greenbottle_blue":
			_furnish_log()
	_keep_in()
	_join()


## About 75 shapes become a handful of meshes. What lifts by itself stays a mesh of its own.
func _join() -> void:
	for hip: Node3D in _lifts:
		JoinedParts.solid(hip)
	if not _lifts.is_empty():  # a plush one is one coat already
		JoinedParts.solid(spider, _lifts)
	for group: Node3D in [_frame, _floor, _water, _home]:
		JoinedParts.solid(group)
	if _strand != null:
		JoinedParts.clear(self, _strand, "Web")


func _on_floor(x: float, z: float) -> Vector3:
	return Vector3(x * inside.x, floor_y(), z * inside.z)


## Ground: a burrow under a slab of bark on the left, leaves, and her in front of it.
func _furnish_burrow() -> void:
	var soil: Color = PAINT[id]["bed"]
	var at: Vector3 = _on_floor(-0.31, -0.12)
	PetModel._ball(at, Vector3(0.36, 0.28, 0.28), soil.lightened(0.05), _home)
	PetModel._ball(at + Vector3(0.05, 0.035, 0.1), Vector3(0.2, 0.15, 0.09), HOLE, _home)
	var bark: MeshInstance3D = PetModel._box(at + Vector3(0.04, 0.145, 0.05), Vector3(0.28, 0.03, 0.2), WOOD, _home)
	bark.rotation = Vector3(0.25, 0.2, -0.12)
	for i: int in 9:
		var leaf: MeshInstance3D = PetModel._box(_on_floor([-0.42, -0.3, -0.2, -0.08, 0.02, 0.1, 0.38, 0.44, -0.12][i], [0.3, 0.4, 0.28, 0.4, -0.36, -0.42, -0.36, 0.36, -0.3][i]) + Vector3(0.0, 0.006, 0.0),
			Vector3(0.075, 0.008, 0.045), LEAF_GREEN if i % 4 == 0 else LEAF, _floor)
		leaf.rotation.y = i * 1.3
	_dish(_on_floor(0.4, -0.3))
	spider.position = _on_floor(0.15, 0.08)
	spider.rotation.y = -0.95


## Trees: a standing trunk with a hole in it and her web round that, and her flat on the bark, head up.
func _furnish_trunk() -> void:
	var wide: float = inside.x * 0.62
	var front: float = -inside.z * 0.08
	for i: int in 3:
		var tall: float = inside.y * [0.9, 0.97, 0.84][i]
		var deep: float = inside.z * [0.3, 0.34, 0.27][i]
		PetModel._box(Vector3(wide / 3.0 * (i - 1), floor_y() + tall / 2.0, front - deep / 2.0), Vector3(wide / 3.0, tall, deep), WOOD.darkened(0.12 * (i % 2)), _home)
	var hole := Vector3(wide * 0.04, floor_y() + inside.y * 0.78, front)
	PetModel._ball(hole, Vector3(0.1, 0.13, 0.02), HOLE, _home)
	_sheet("Web", hole + Vector3(0.0, -0.01, 0.014), Vector3(0.12, 0.15, 0.002), _clear(WEB)).rotation.z = 0.5
	_strand = _clear(STRAND)
	for i: int in 7:
		_sheet("Web", hole + Vector3(0.0, -0.01, 0.018), Vector3(0.21 - 0.012 * i, 0.0025, 0.002), _strand).rotation.z = i * PI / 7.0 + 0.2
	_dish(_on_floor(0.3, 0.28))
	spider.position = Vector3(0.0, floor_y() + inside.y * 0.4, front)
	# Her back to the room and her head up: forward is up, and up is out of the bark.
	spider.basis = Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP) * spider.basis


## Dry scrub: a fallen log with a hole at its end, and sheets of web from it to the glass.
func _furnish_log() -> void:
	var lies: float = -inside.z * 0.22
	var from := Vector3(-inside.x * 0.46, floor_y() + 0.08, lies)
	var to := Vector3(inside.x * 0.4, floor_y() + 0.075, lies - 0.02)
	PetModel._bar(from, to, 0.14, WOOD, _home)
	PetModel._bar(Vector3(0.05, floor_y() + 0.12, lies), Vector3(0.16, floor_y() + inside.y * 0.72, lies - 0.03), 0.045, WOOD.darkened(0.12), _home)
	PetModel._ball(Vector3(-inside.x * 0.2, floor_y() + 0.09, lies + 0.07), Vector3(0.09, 0.09, 0.02), HOLE, _home)
	# A funnel of web out of the hole, and strands from the log up the branch and to the glass.
	var silk: StandardMaterial3D = _clear(WEB)
	for i: int in 3:
		var ring := CylinderMesh.new()
		ring.bottom_radius = 0.036 + 0.007 * i
		ring.top_radius = ring.bottom_radius + 0.007
		ring.height = 0.035
		ring.cap_top = false
		ring.cap_bottom = false
		ring.radial_segments = 14
		var part: MeshInstance3D = _sheet("Web", Vector3(-inside.x * 0.2, floor_y() + 0.085, lies + 0.085 + 0.033 * i), Vector3.ONE, silk)
		part.mesh = ring
		part.rotation.x = PI / 2.0
	_strand = _clear(STRAND)
	for i: int in 9:
		var low := Vector3(-inside.x * (0.44 - 0.07 * i), floor_y() + 0.15, lies + 0.02)
		var high := Vector3(lerpf(-inside.x * 0.49, 0.13, i / 8.0), floor_y() + inside.y * (0.34 + 0.05 * (i % 3)), lies - 0.03)
		var line: MeshInstance3D = _sheet("Web", (low + high) / 2.0, Vector3(0.0025, 0.0025, low.distance_to(high)), _strand)
		line.basis = Basis.looking_at((high - low).normalized(), Vector3.BACK)
	for i: int in 3:
		var across: MeshInstance3D = _sheet("Web", Vector3(-inside.x * 0.2, floor_y() + 0.2 + 0.045 * i, lies), Vector3(inside.x * (0.52 - 0.06 * i), 0.0025, 0.0025), _strand)
		across.rotation.z = 0.08 * (i - 1)
	_dish(_on_floor(-0.34, 0.32))
	spider.position = _on_floor(0.17, 0.17)
	spider.rotation.y = 1.15


func _dish(at: Vector3) -> void:
	PetModel._ball(at + Vector3(0.0, 0.006, 0.0), Vector3(0.085, 0.03, 0.085), ScopeTheme.ENAMEL_LIP, _water)
	PetModel._ball(at + Vector3(0.0, 0.017, 0.0), Vector3(0.066, 0.014, 0.066), WATER, _water)


func _sheet(named: String, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var made: MeshInstance3D = TunnelLook.part(TunnelLook.box(size), at, material)
	made.name = named
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
	return made


static func _clear(color: Color) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.albedo_color = color
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # lit, it would be a white haze over her
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	return made


# --- Her -----------------------------------------------------------------------

## Her alone, about 1 m from foot to foot: she stands on y 0 and faces +Z.
func tarantula(species_id: String) -> Node3D:
	var paint: Dictionary = PAINT[species_id]
	var stout: float = paint["stout"]
	var her := Node3D.new()
	PetModel._ball(Vector3(0.0, 0.115, 0.06), Vector3(0.21 * stout, 0.12, 0.23), paint["front"], her)
	PetModel._ball(Vector3(0.0, 0.135, -0.19), Vector3(0.25 * stout, 0.19 * stout, 0.32), paint["back"], her)
	PetModel._ball(Vector3(0.0, 0.175, 0.13), Vector3(0.05, 0.03, 0.04), HOLE, her)
	for side: float in [-1.0, 1.0]:
		PetModel._ball(Vector3(0.045 * side * stout, 0.095, 0.2), Vector3(0.08, 0.09, 0.12), (paint["leg"] as Color).darkened(0.15), her)
		# The feelers, a short pair in front, and the two spinnerets behind.
		PetModel._bar(Vector3(0.08 * side, 0.1, 0.16), Vector3(0.11 * side, 0.12, 0.27), 0.035 * stout, paint["leg"], her)
		PetModel._bar(Vector3(0.11 * side, 0.12, 0.27), Vector3(0.1 * side, 0.02, 0.33), 0.03 * stout, paint["leg"], her)
		PetModel._bar(Vector3(0.025 * side, 0.11, -0.33), Vector3(0.04 * side, 0.1, -0.4), 0.02, paint["back"], her)
	if species_id == "gooty_sapphire":
		# The pale band and its branches down her back.
		for i: int in 4:
			var along: float = 0.09 - 0.058 * i
			var top: float = 0.135 + 0.09 * sqrt(1.0 - pow(along / 0.16, 2.0))
			PetModel._box(Vector3(0.0, top, -0.19 + along), Vector3(0.05 + 0.055 * (i % 2), 0.012, 0.036), paint["mark"], her).rotation.x = -asin(along / 0.16) * 0.55 * -1.0
	for pair: int in LEG_WAYS.size():
		for side: float in [-1.0, 1.0]:
			_leg(her, pair, side, paint, stout)
	return her


## Her as a plush toy (the cute look), in the same colours: she stands on y 0 and faces +Z too,
## and moves by herself (PlushSpider).
func _plush(species_id: String) -> Node3D:
	var her := Node3D.new()
	var toy: PlushSpider = PlushSpider.make(species_id)
	toy.rotation.y = PI  # a plush faces -Z
	# No shadow, like the rest of her tank.
	for layer: Node in toy.find_children("*", "GeometryInstance3D", true, false):
		(layer as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	her.add_child(toy)
	return her


## A plush one is longer from nose to tail than the plain model: she moves over until none of her
## is in the glass.
func _keep_in() -> void:
	var toy := spider.get_child(0) as PlushSpider
	if toy == null:
		return
	var box: AABB = spider.transform * toy.transform * toy.build().mesh.get_aabb()
	for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		var half: float = inside[axis] / 2.0 - OFF_GLASS_M
		spider.position[axis] += maxf(-half - box.position[axis], 0.0) - maxf(box.end[axis] - half, 0.0)


func _leg(her: Node3D, pair: int, side: float, paint: Dictionary, stout: float) -> void:
	var way: float = deg_to_rad(LEG_WAYS[pair].x) * side
	var long: float = LEG_WAYS[pair].y
	var leg := Node3D.new()
	leg.name = "Leg"
	# From here the leg goes out along its own +Z.
	leg.position = Vector3(sin(way) * 0.08, 0.1, 0.06 + cos(way) * 0.06)
	leg.rotation.y = way
	her.add_child(leg)
	# It lifts at the hip, so the lift is a joint of its own.
	var hip := Node3D.new()
	leg.add_child(hip)
	var knee := Vector3(0.0, 0.1, 0.17 * long)
	var ankle := Vector3(0.0, -0.01, 0.35 * long)
	var foot := Vector3(0.0, -0.085, 0.42 * long)
	PetModel._bar(Vector3.ZERO, knee, 0.055 * stout, paint["leg"], hip)
	PetModel._bar(knee, ankle, 0.05 * stout, paint["leg"], hip)
	PetModel._bar(ankle, foot, 0.036 * stout, (paint["leg"] as Color).darkened(0.12), hip)
	PetModel._ball(knee, Vector3.ONE * 0.066 * stout, paint["mark"], hip)
	PetModel._ball(ankle, Vector3.ONE * 0.05 * stout, paint["mark"], hip)
	if pair == 0:
		_lifts.append(hip)
