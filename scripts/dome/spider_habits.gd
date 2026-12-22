class_name SpiderHabits
extends RefCounted
## Where a tarantula is by day, at dusk and at night, as real ones live. By day she sits still: a ground
## one beside her hide, a burrower in her burrow with only her leg tips out, a tree one in her silk tube
## at the foot of the cork. At dusk she comes out, later in the night a ground one or a climber moves
## once more, and before sunrise she goes back in. In between she doesn't take a step.
## Sources, read 2026-12-22: Shillington and McEwen 2006, Journal of Arachnology 34:261 (a female of the
## Curlyhair's genus: at her burrow's mouth from soon after sunset, half out, "often motionless for more
## than an hour at a time", in again around sunrise, never seen by day); British Tarantula Society, "The
## Basics" (active at night, a dark shelter for the day); PLOS One, PMC11620463 (Brazilian blacks: still
## most of the time, by night as much as by day).
##
## The place is worked out from the species, the day and the hour, so every screen shows the same, and it
## is never saved. It is a look and no rule: no care value asks for it. A molt, a sulk and a roach in with
## her come first (Terrarium): then a burrower is at her door, where no wall is in her way, and the others
## are where TankRoom.home() has them.

enum Part { DAY, DUSK, NIGHT }

## Hours after her own dusk (SpiderCare's, and a little later for each) until she moves on, and how early
## before dawn she is in again. [PLACEHOLDER]
const LATER_H: float = 3.0
const LATER_SPREAD_H: float = 1.0
const EARLY_H: float = 1.0
## These move once an evening and then stay: the study found no more of a stir by night than by day.
const CALM: Array[String] = ["brazilian_black"]
## Seconds between a look round, by day and by night, for the one with legs that move. [PLACEHOLDER]
const RESTS_DAY := Vector2(180.0, 420.0)
const RESTS_NIGHT := Vector2(20.0, 60.0)
## How far she walks in a second, in her leg spans, and the bob of one whose legs don't move. [PLACEHOLDER]
const SPANS_S: float = 0.25
const BOB: float = 0.02
const BOBS_PER_SPAN: float = 6.0
## The share of a walk in which she turns to where she goes, and back to the room at its end.
const TURNING: float = 0.25
## With the lens nearer than this she stays where she is until it is gone, m. The room's own is over 6 m away.
const LENS_M: float = 3.5

## The right end of what stands at the back left of each tank model, in its voxels from the middle.
const HIDE_ENDS: Dictionary[String, float] = { "terrarium.glb": -1.0, "sentinel_crib.glb": -0.75 }
## From her middle to the glass or the hide beside her, in her leg spans: she stands with her legs askew.
const BESIDE: float = 0.44
const TURN_DAY: float = -14.0
## Where a ground one stands first when she comes out, in shares of the inside, as TankRoom.STANDS_AT.
const DUSK_AT := Vector2(0.0, 0.06)
const TURN_DUSK: float = 24.0
## The burrow, in her leg spans: how much wider than she is, how much of her legs is out of its mouth by day, how far her
## middle is before the mouth by night, how far she is off the back glass, its boards' thickness; and its
## height against hers. [PLACEHOLDER]
const ROUND_HER: float = 0.14
const TIPS: float = 0.1
const OUT: float = 0.06
const OFF_GLASS: float = 0.05
## How far the silk at her door reaches out of it, in her leg spans. [PLACEHOLDER]
const DOORSTEP: float = 0.3
const BOARD: float = 0.05
const BURROW_TALL: float = 1.2
const BARK := Color(0.45, 0.31, 0.21)
const DARK := Color(0.05, 0.035, 0.03)
## How high on her cork a climber is, in shares of the headroom, and her silk tube. [PLACEHOLDER]
const PERCHES: Dictionary[Part, float] = { Part.DAY: 0.17, Part.DUSK: 0.42, Part.NIGHT: 0.64 }
const TUBE_TALL: float = 0.23
const TUBE_WIDE := Vector2(0.4, 0.52)
const TUBE := Color(0.93, 0.94, 0.96, 0.42)

## What a look at one says while she is out of plain sight. [PLACEHOLDER]
const LOOKS: Dictionary[TankRoom.Habit, String] = {
	TankRoom.Habit.BURROW: "In her burrow. She comes out at dusk.",
	TankRoom.Habit.TREE: "In her silk tube. She comes out at dusk.",
}

## Her place now, in the tank's parent, and how far she is turned from facing the room, degrees.
var at: Vector3
var turn: float = 0.0
## How fast her legs go: 0.0 stands.
var pace: float = 0.0
## The part of the day whose place she is at or walks to, or -1 where she is while something else wants her.
var shown: int = -1

var _species: String
var _habit: TankRoom.Habit
var _tank: ModelSlot
var _span: float
var _feet: Rect2
var _askew: float = 0.0
var _from: Vector3
var _from_turn: float = 0.0
var _way: float = 1.0
var _first: bool = true


# --- The rule --------------------------------------------------------------------

## Which place is hers at this hour of this day.
static func part_at(species_id: String, day: int, hour: float) -> Part:
	var dawn: float = SpiderCare.num("dawn_hour")
	var since: float = fposmod(hour - dawn, GameClock.HOURS_PER_DAY)
	var out: float = SpiderCare.num("dusk_hour") - dawn + SpiderCare.num("dusk_spread_hours") * SpiderCare._draw(species_id + " out", day)
	if since < out or since >= GameClock.HOURS_PER_DAY - EARLY_H * SpiderCare._draw(species_id + " in", day):
		return Part.DAY
	return Part.DUSK if since < out + LATER_H + LATER_SPREAD_H * SpiderCare._draw(species_id + " on", day) else Part.NIGHT


static func part_now(species_id: String) -> Part:
	return part_at(species_id, GameClock.get_day_index(), GameClock.get_hour())


## The floor her legs cover when she faces the room, in metres from her own node: a rig's hips are not in
## its middle. `turned` is how many degrees her node is turned for that.
static func feet_of(model: Node3D, turned: float) -> Rect2:
	var to_room: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(turned)), Vector3.ZERO) \
		* model.transform * model.global_transform.affine_inverse()
	var out := Rect2()
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh.mesh != null:
			for corner: Vector3 in mesh.mesh.get_faces():
				var at_room: Vector3 = to_room * mesh.global_transform * corner
				out = out.expand(Vector2(at_room.x, at_room.z))
	return out


## Her place for that part of the day, in the tank's parent. `span` is her leg span in metres.
static func place(tank: ModelSlot, species_id: String, span: float, feet: Rect2, part: Part) -> Vector3:
	var size: Vector3 = TankRoom.inside(tank)
	var foot: Vector3 = tank.position + Vector3(0.0, TankRoom.floor_y(tank), 0.0)
	match TankRoom.habit_of(species_id):
		TankRoom.Habit.TREE:
			return foot + Vector3(size.x * TankRoom.CORK_X, size.y * PERCHES[part], 0.0)
		TankRoom.Habit.BURROW:
			# By night she sits half out of it, and stays.
			var in_there: Vector3 = _beside_hide(tank, span, _half(span, feet) / span)
			in_there.x -= feet.get_center().x
			in_there.z = tank.position.z - size.z / 2.0 + span * OFF_GLASS - feet.position.y
			return in_there if part == Part.DAY else in_there + Vector3(0.0, 0.0, _mouth(span, feet) + span * OUT - feet.get_center().y)
	if part == Part.DAY:
		return _beside_hide(tank, span, BESIDE)
	if part == Part.DUSK and not species_id in CALM:
		return foot + Vector3(size.x * DUSK_AT.x, 0.0, size.z * DUSK_AT.y)
	return TankRoom.on_the_floor(tank)


## How far a burrow's mouth is before her node by day.
static func _mouth(span: float, feet: Rect2) -> float:
	return feet.end.y - span * TIPS


## Half a burrow's width, in metres.
static func _half(span: float, feet: Rect2) -> float:
	return (feet.size.x + span * ROUND_HER) / 2.0


## Halfway between a burrow's right wall and the glass, on the floor in the middle of the tank's depth: a
## burrower's sulk and her old skin have their room there.
static func right_of_burrow(tank: ModelSlot, span: float, feet: Rect2) -> Vector3:
	var wall: float = _beside_hide(tank, span, 0.0).x + _half(span, feet) * 2.0
	var glass: float = tank.position.x + TankRoom.inside(tank).x / 2.0
	return Vector3((wall + glass) / 2.0, tank.position.y + TankRoom.floor_y(tank), tank.position.z)


## Against the back glass, `off` leg spans right of the end of what stands at the back left.
static func _beside_hide(tank: ModelSlot, span: float, off: float) -> Vector3:
	var voxel: Vector3 = tank.scale.abs() * tank.model_scale
	return tank.position + Vector3(HIDE_ENDS.get(tank.model_path.get_file(), -1.0) * voxel.x + span * off,
		TankRoom.floor_y(tank), span * BESIDE - TankRoom.inside(tank).z / 2.0)


static func turn_of(species_id: String, part: Part) -> float:
	if TankRoom.habit_of(species_id) != TankRoom.Habit.GROUND:
		return 0.0
	return TURN_DAY if part == Part.DAY else TURN_DUSK if part == Part.DUSK and not species_id in CALM else 0.0


# --- One spider ------------------------------------------------------------------

## `askew`: how many degrees her model stands turned from facing the room, which a burrow has no room for.
func _init(tank: ModelSlot, species_id: String, span: float, feet: Rect2, askew: float = 0.0) -> void:
	_tank = tank
	_species = species_id
	_habit = TankRoom.habit_of(species_id)
	_span = span
	_feet = feet
	_askew = askew
	at = _goal(-1)
	_from = at


## One frame. `calm`: nothing else wants her. `held`: something else moves her now, or the lens is at
## her, so she takes no first step. True if she is to be put at `at` again.
func step(delta: float, calm: bool, held: bool) -> bool:
	var wants: int = part_now(_species) if calm else -1
	var goal: Vector3 = _goal(wants)
	if _first or GameSettings.reduced_effects():
		var there: bool = at == goal and shown == wants and pace == 0.0
		if held and not _first:
			return false
		_first = false
		shown = wants
		at = goal
		turn = _goal_turn(wants)
		_way = 1.0
		pace = 0.0
		return not there
	if wants != shown and not held:
		_from = at
		_from_turn = turn
		shown = wants
		_way = 0.0
	if _way >= 1.0:
		return false
	goal = _goal(shown)
	var far: float = _from.distance_to(goal) / _span
	_way = minf(_way + delta * SPANS_S / maxf(far, 0.05), 1.0)
	at = _from.lerp(goal, _way)
	pace = 0.0 if _way == 1.0 else 0.5
	turn = _turned(goal, _goal_turn(shown))
	if _way < 1.0:
		at += (Vector3.BACK if _habit == TankRoom.Habit.TREE else Vector3.UP) * _span * BOB * absf(sin(_way * far * BOBS_PER_SPAN * PI))
	return true


## Seconds between a look round, for a rig.
func rests() -> Vector2:
	return RESTS_DAY if shown == Part.DAY else RESTS_NIGHT


## What a look at her says of where she is, or "".
func look_text() -> String:
	return LOOKS.get(_habit, "") if shown == Part.DAY else ""


func _goal(part: int) -> Vector3:
	if part < 0:
		if _habit != TankRoom.Habit.BURROW:
			return TankRoom.home(_tank, _species)
		part = Part.NIGHT
	return place(_tank, _species, _span, _feet, part as Part)


func _goal_turn(part: int) -> float:
	return -_askew if _habit == TankRoom.Habit.BURROW else 0.0 if part < 0 else turn_of(_species, part as Part)


## A ground one faces where she walks, and turns there and back on the way. The others back in and out.
func _turned(goal: Vector3, end: float) -> float:
	if _habit != TankRoom.Habit.GROUND or _from.is_equal_approx(goal):
		return lerpf(_from_turn, end, _way)
	var ahead: float = atan2(goal.x - _from.x, goal.z - _from.z)
	if _way < 1.0 - TURNING:
		return rad_to_deg(lerp_angle(deg_to_rad(_from_turn), ahead, smoothstep(0.0, TURNING, _way)))
	return rad_to_deg(lerp_angle(ahead, deg_to_rad(end), smoothstep(1.0 - TURNING, 1.0, _way)))


## Is a lens up close to this tank? Then nobody walks off from under it.
static func lens_near(tank: Node3D) -> bool:
	var camera: Camera3D = tank.get_viewport().get_camera_3d() if tank.is_inside_tree() else null
	return camera != null and camera.global_position.distance_to(tank.global_position) < LENS_M


# --- Her burrow or her silk tube ---------------------------------------------------

## What she hides in by day, in the tank's parent, or null for a ground one, who has the tank's own hide.
## `tall` is how high she stands, in metres.
static func retreat(tank: ModelSlot, species_id: String, span: float, feet: Rect2, tall: float) -> Node3D:
	match TankRoom.habit_of(species_id):
		TankRoom.Habit.TREE:
			return _tube(tank, species_id, span, feet)
		TankRoom.Habit.BURROW:
			return _burrow(tank, species_id, span, feet, tall)
	return null


## Half a round of cork bark against the back glass, dark inside, open to the room.
static func _burrow(tank: ModelSlot, species_id: String, span: float, feet: Rect2, tall: float) -> Node3D:
	var out := Node3D.new()
	out.name = "Retreat"
	out.position = place(tank, species_id, span, feet, Part.DAY) + Vector3(feet.get_center().x, 0.0, 0.0)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = BARK
	bark.roughness = 1.0
	var dark := StandardMaterial3D.new()
	dark.albedo_color = DARK
	dark.roughness = 1.0
	var back: float = feet.position.y - span * OFF_GLASS * 0.3
	var deep: float = _mouth(span, feet) - back
	var middle: float = back + deep / 2.0
	var half: float = _half(span, feet)
	var high: float = tall * BURROW_TALL
	var thick: float = span * BOARD
	var slant: float = half * 0.5
	# The walls, the back and the silk she lays at her door are one mesh, around her by day and by night, so
	# the closer look (TankCloseup) keeps them and takes only the roof off.
	var walls := ArrayMesh.new()
	var sides := SurfaceTool.new()
	for side: float in [-1.0, 1.0]:
		sides.append_from(_box(Vector3(thick, high * 0.6, deep)), 0, Transform3D(Basis.IDENTITY, Vector3(side * (half - thick / 2.0), high * 0.3, middle)))
	sides.set_material(bark)
	sides.commit(walls)
	var inner := SurfaceTool.new()
	inner.append_from(_box(Vector3((half - thick) * 2.0, high * 0.94, thick)), 0, Transform3D(Basis.IDENTITY, Vector3(0.0, high * 0.47, back + thick / 2.0)))
	inner.set_material(dark)
	inner.commit(walls)
	var silk := StandardMaterial3D.new()
	silk.albedo_color = TankSilk.COLOR
	silk.roughness = 1.0
	var door := SurfaceTool.new()
	door.append_from(_box(Vector3(half * 1.7, TankSilk.MAT_M / 2.0, deep + span * DOORSTEP)), 0,
		Transform3D(Basis.IDENTITY, Vector3(0.0, TankSilk.MAT_M / 4.0, middle + span * DOORSTEP / 2.0)))
	door.set_material(silk)
	door.commit(walls)
	_part(out, "Walls", walls)
	var roof := ArrayMesh.new()
	var boards := SurfaceTool.new()
	boards.append_from(_box(Vector3((half - slant) * 2.0, thick, deep)), 0, Transform3D(Basis.IDENTITY, Vector3(0.0, high, middle)))
	for side: float in [-1.0, 1.0]:
		var low := Vector2(half - thick / 2.0, high * 0.58)
		var top := Vector2(half - slant, high)
		boards.append_from(_box(Vector3(low.distance_to(top) + thick, thick, deep)), 0, Transform3D(
			Basis(Vector3.BACK, side * Vector2.LEFT.angle_to(top - low)), Vector3(side * (low.x + top.x) / 2.0, (low.y + top.y) / 2.0, middle)))
	boards.set_material(bark)
	boards.commit(roof)
	_part(out, "Roof", roof)
	return out


static func _box(size: Vector3) -> BoxMesh:
	var out := BoxMesh.new()
	out.size = size
	return out


static func _part(parent: Node3D, named: String, mesh: Mesh) -> void:
	var out := MeshInstance3D.new()
	out.name = named
	out.mesh = mesh
	parent.add_child(out)


## A funnel of silk on the foot of her cork, thin enough to see her in it.
static func _tube(tank: ModelSlot, species_id: String, span: float, feet: Rect2) -> Node3D:
	var silk := StandardMaterial3D.new()
	silk.albedo_color = TUBE
	silk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	silk.cull_mode = BaseMaterial3D.CULL_DISABLED
	silk.roughness = 1.0
	var funnel := CylinderMesh.new()
	funnel.bottom_radius = span * TUBE_WIDE.x
	funnel.top_radius = span * TUBE_WIDE.y
	funnel.height = TankRoom.inside(tank).y * TUBE_TALL
	funnel.cap_top = false
	funnel.cap_bottom = false
	funnel.radial_segments = 14
	funnel.rings = 0
	funnel.material = silk
	var sheet := MeshInstance3D.new()
	sheet.mesh = funnel
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Flat enough to stay off the front glass.
	sheet.scale.z = 0.6
	var out := Node3D.new()
	out.name = "Retreat"
	out.add_child(sheet)
	out.position = place(tank, species_id, span, feet, Part.DAY)
	out.position.y = TankRoom.floor_y(tank) + tank.position.y + funnel.height / 2.0
	return out
