class_name ShowTank
extends Node3D
## One of Kestrel's show tarantulas (SpecialPets) in her glass tank. The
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
## How each species is painted: the bed of her tank, and for PlushLooks the front of the body, back, legs and
## the light marks on them.
const PAINT: Dictionary[String, Dictionary] = {
	"goliath_birdeater": { "bed": Color(0.25, 0.17, 0.11), "front": Color(0.42, 0.28, 0.18), "back": Color(0.33, 0.20, 0.13),
		"leg": Color(0.44, 0.29, 0.19), "mark": Color(0.62, 0.47, 0.35), "stout": 1.3 },
	"gooty_sapphire": { "bed": Color(0.33, 0.24, 0.16), "front": Color(0.42, 0.52, 0.80), "back": Color(0.20, 0.30, 0.62),
		"leg": Color(0.16, 0.32, 0.80), "mark": Color(0.93, 0.89, 0.66), "stout": 0.95 },
	"greenbottle_blue": { "bed": Color(0.66, 0.50, 0.34), "front": Color(0.13, 0.36, 0.34), "back": Color(0.80, 0.36, 0.12),
		"leg": Color(0.13, 0.25, 0.66), "mark": Color(0.10, 0.19, 0.50), "stout": 1.0 },
}
## She stays this far off the glass, m.
const OFF_GLASS_M: float = 0.012

var id: String = ""
## Length, headroom over the bed, depth, m.
var inside: Vector3
var spider: Node3D
## Out by day as well: "primarily nocturnal but are frequently active during the day" (Tarantula Cribs'
## care guide for C. cyaneopubescens, read 2026-12-22). The other two keep to their hole by day.
const DAY_TOO: Array[String] = ["greenbottle_blue"]
## Her two places and how far she has walked between them.
var _by_night: Transform3D
var _by_day: Transform3D
var _is_out: bool = true
var _way: float = -1.0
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
	for group: Node3D in [_frame, _floor, _water, _home]:
		add_child(group)
	TankCareArt.show_tank(self)
	spider = _plush(id)
	spider.name = "Tarantula"
	add_child(spider)
	spider.scale = Vector3.ONE * span_m() / TankRoom.leg_span(spider)
	match id:
		"goliath_birdeater":
			spider.position = _on_floor(0.15, 0.08)
			spider.rotation.y = -0.95
		"gooty_sapphire":
			spider.position = Vector3(0.0, floor_y() + inside.y * 0.4, -inside.z * 0.08)
			# Her back to the room and her head up.
			spider.basis = Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP) * spider.basis
		"greenbottle_blue":
			spider.position = _on_floor(0.17, 0.17)
			spider.rotation.y = 1.15
	_keep_in()


func _on_floor(x: float, z: float) -> Vector3:
	return Vector3(x * inside.x, floor_y(), z * inside.z)


# --- Her -----------------------------------------------------------------------

## Her alone, a plush toy in her PAINT: she stands on y 0 and faces +Z, and moves by herself
## (PlushSpider).
func _plush(species_id: String) -> Node3D:
	var her := Node3D.new()
	var toy: PlushSpider = PlushSpider.make(species_id)
	toy.rotation.y = PI  # a plush faces -Z
	# No shadow, like the rest of her tank.
	for layer: Node in toy.find_children("*", "GeometryInstance3D", true, false):
		(layer as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	her.add_child(toy)
	return her


## A plush is long from nose to tail: she moves over until none of her is in the glass.
func _keep_in() -> void:
	var toy := spider.get_child(0) as PlushSpider
	if toy == null:
		return
	var box: AABB = spider.transform * toy.transform * toy.build().mesh.get_aabb()
	for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		var half: float = inside[axis] / 2.0 - OFF_GLASS_M
		spider.position[axis] += maxf(-half - box.position[axis], 0.0) - maxf(box.end[axis] - half, 0.0)
