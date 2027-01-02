class_name SpiderHabits
extends RefCounted
## Where a tarantula is by day, at dusk and at night, as real ones live. By day she sits still: a ground
## one beside her hide, a burrower in the bedroom at the end of her tunnel, a tree one in her silk tube
## high on the bark. At dusk she comes out, later in the night a ground one or a climber moves
## once more, and before sunrise she goes back in. In between she doesn't take a step.
## Sources, read 2026-12-22: Shillington and McEwen 2006, Journal of Arachnology 34:261 (a female of the
## Curlyhair's genus: at her burrow's mouth from soon after sunset, half out, "often motionless for more
## than an hour at a time", in again around sunrise, never seen by day); British Tarantula Society, "The
## Basics" (active at night, a dark shelter for the day); PLOS One, PMC11620463 (Brazilian blacks: still
## most of the time, by night as much as by day).
##
## The place is worked out from the species, the day and the hour, so every screen shows the same, and it
## is never saved. It is a look and no rule: no care value asks for it. A molt, a sulk and a roach in with
## her come first (Terrarium): then a burrower is at her door, half out of it, and the others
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

## The right end of the hide at the back left, in the tank's voxels from the middle.
const HIDE_END: float = -1.0
## From her middle to the glass or the hide beside her, in her leg spans: she stands with her legs askew.
const BESIDE: float = 0.44
## How far her middle stays from the back glass, in leg spans: her back feet reach half a span and a little more.
const BACK_ROOM: float = 0.5
const TURN_DAY: float = -14.0
## Where a ground one stands first when she comes out, in shares of the inside, as TankRoom.STANDS_AT.
const DUSK_AT := Vector2(0.0, 0.06)
const TURN_DUSK: float = 24.0
## How far she is down in her burrow's mouth when she is out, in her leg spans: her body half out, her legs
## on the rim. [PLACEHOLDER]
const SUNK: float = 0.1
## How high on her cork a climber is, in shares of the headroom, and her silk tube. [PLACEHOLDER]
const PERCHES: Dictionary[Part, float] = { Part.DAY: 0.7, Part.DUSK: 0.46, Part.NIGHT: 0.3 }
const TUBE_TALL: float = 0.37
## The tube's outline from its mouth up: how far along it, and how wide there in her leg spans.
const TUBE: Array[Vector2] = [Vector2(0.0, 0.5), Vector2(0.06, 0.46), Vector2(0.25, 0.45), Vector2(0.5, 0.48), Vector2(0.72, 0.45), Vector2(0.88, 0.33), Vector2(1.0, 0.1)]
const TUBE_SIDES: int = 32
const TUBE_FOLDS: int = 8
## Not pure white: the home's own lamp is right over it, and by day it would glare over her face.
const TUBE_COLOR := Color(0.84, 0.83, 0.79)
## The web that holds it on both sides: how far along the tube each corner is, and how far out it reaches.
const WEB: Array[Vector2] = [Vector2(0.28, 0.1), Vector2(0.45, 0.3), Vector2(0.6, 0.2), Vector2(0.74, 0.42), Vector2(0.86, 0.3), Vector2(0.98, 0.6)]
## How much the web's edge hangs in between two corners, as a part of its reach.
const WEB_SAG: float = 0.25
## The web pulls up and out, in tube heights per span.
const WEB_LIFT: float = 0.3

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
## Where her way bends between the two: a burrower's follows her tunnel.
var _bends := PackedVector3Array()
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
			return _in_burrow(tank, feet, TankRoom.BURROW_BED) if part == Part.DAY \
				else _in_burrow(tank, feet, TankRoom.BURROW_MOUTH) + Vector3.DOWN * span * SUNK
	if part == Part.DAY:
		return _beside_hide(tank, span, BESIDE)
	if part == Part.DUSK and not species_id in CALM:
		return foot + Vector3(size.x * DUSK_AT.x, 0.0, size.z * DUSK_AT.y)
	return TankRoom.on_the_floor(tank)


## Her node's place with the middle of her feet at this spot of her burrow.
static func _in_burrow(tank: ModelSlot, feet: Rect2, voxels: Vector3) -> Vector3:
	return TankRoom.spot(tank, voxels) - Vector3(feet.get_center().x, 0.0, feet.get_center().y)


## On the surface between the burrow's mouth and the right glass, in the middle of the tank's depth: a
## burrower's sulk and her old skin have their room there.
static func right_of_burrow(tank: ModelSlot) -> Vector3:
	return TankRoom.spot(tank, Vector3((TankRoom.BURROW_BESIDE + TankRoom.INSIDE.x / 2.0) / 2.0, TankRoom.BURROW_MOUTH.y, 0.0))


## Against the back glass, `off` leg spans right of the end of what stands at the back left.
static func _beside_hide(tank: ModelSlot, span: float, off: float) -> Vector3:
	var voxel: Vector3 = tank.scale.abs() * tank.model_scale
	return tank.position + Vector3(HIDE_END * voxel.x + span * off,
		TankRoom.floor_y(tank), span * BACK_ROOM - TankRoom.inside(tank).z / 2.0)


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
		_bends = _tunnel(at, shown == Part.DAY)
	if _way >= 1.0:
		return false
	goal = _goal(shown)
	var road := PackedVector3Array([_from])
	road.append_array(_bends)
	road.append(goal)
	var far: float = _along(road, INF).x / _span
	_way = minf(_way + delta * SPANS_S / maxf(far, 0.05), 1.0)
	at = goal if _way == 1.0 else _along(road, _way * far * _span)
	pace = 0.0 if _way == 1.0 else 0.5
	turn = _turned(goal, _goal_turn(shown))
	if _way < 1.0:
		at += (Vector3.BACK if _habit == TankRoom.Habit.TREE else Vector3.UP) * _span * BOB * absf(sin(_way * far * BOBS_PER_SPAN * PI))
	return true


## The bends between where she is and the end of her tunnel she goes to. Turned about halfway, she has
## only those left that are ahead of her.
func _tunnel(from: Vector3, home: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	if _habit != TankRoom.Habit.BURROW:
		return out
	for bend: Vector3 in TankRoom.BURROW_WAY:
		var there: Vector3 = _in_burrow(_tank, _feet, bend)
		if there.y < from.y if home else there.x < from.x:
			out.append(there)
	if home:
		out.reverse()
	return out


## The point `far` metres along the road, or for INF its length, as x.
static func _along(road: PackedVector3Array, far: float) -> Vector3:
	var whole: float = 0.0
	for i: int in road.size() - 1:
		var leg: float = road[i].distance_to(road[i + 1])
		if far <= whole + leg and leg > 0.0:
			return road[i].lerp(road[i + 1], (far - whole) / leg)
		whole += leg
	return road[-1] if is_finite(far) else Vector3(whole, 0.0, 0.0)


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


# --- Her silk tube -----------------------------------------------------------------

## What a climber hides in by day, in the tank's parent. The others have their hide or burrow in the home's
## own model: null.
static func retreat(tank: ModelSlot, species_id: String, span: float, feet: Rect2) -> Node3D:
	return _tube(tank, species_id, span, feet) if TankRoom.habit_of(species_id) == TankRoom.Habit.TREE else null


## A tube of silk high on her bark: folded, white at the sides and the back, and thin enough in front to see
## her in it. It has a round mouth, and a web on both sides holds it.
static func _tube(tank: ModelSlot, species_id: String, span: float, feet: Rect2) -> Node3D:
	var tall: float = TankRoom.inside(tank).y * TUBE_TALL
	var thin := SurfaceTool.new()
	thin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in TUBE.size() - 1:
		for i: int in TUBE_SIDES:
			_quad(thin, _on_tube(row, i, span, tall), _on_tube(row, i + 1, span, tall), _on_tube(row + 1, i, span, tall), _on_tube(row + 1, i + 1, span, tall))
	var pale := SurfaceTool.new()
	pale.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lip := TorusMesh.new()
	lip.inner_radius = span * (TUBE[0].y - 0.035)
	lip.outer_radius = span * (TUBE[0].y + 0.035)
	lip.rings = 20
	lip.ring_segments = 6
	pale.append_from(lip, 0, Transform3D(Basis.IDENTITY, Vector3.DOWN * tall / 2.0))
	for side: float in [-1.0, 1.0]:
		for i: int in WEB.size() - 1:
			var far: Array[Vector3] = []
			var near: Array[Vector3] = []
			for step: int in 5:
				var t: float = step / 4.0
				var at: Vector2 = WEB[i].lerp(WEB[i + 1], t)
				var wide: float = _wide(at.x)
				var y: float = (at.x - 0.5) * tall
				near.append(Vector3(side * wide * span * 0.96, y, 0.0))
				far.append(Vector3(side * (wide + at.y * (1.0 - WEB_SAG * sin(PI * t))) * span, y + at.y * WEB_LIFT * tall, -0.06 * span))
			for step: int in 4:
				_quad(thin, [near[step], _silk(0.55)], [far[step], _silk(0.08)], [near[step + 1], _silk(0.55)], [far[step + 1], _silk(0.08)])
				for out: float in [0.5, 0.92]:
					_thread(pale, near[step].lerp(far[step], out), near[step + 1].lerp(far[step + 1], out), span)
			_thread(pale, near[4], far[4], span)
	var whole := ArrayMesh.new()
	for one: SurfaceTool in [thin, pale]:
		var silk := StandardMaterial3D.new()
		silk.roughness = 1.0
		silk.metallic_specular = 0.0
		if one == thin:
			silk.vertex_color_use_as_albedo = true
			silk.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			silk.cull_mode = BaseMaterial3D.CULL_DISABLED
			one.generate_normals()
		else:
			silk.albedo_color = TUBE_COLOR
		one.set_material(silk)
		one.commit(whole)
	var sheet := MeshInstance3D.new()
	sheet.mesh = whole
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Flat enough to stay off the front glass.
	sheet.scale.z = 0.6
	var out := Node3D.new()
	out.name = "Retreat"
	out.add_child(sheet)
	out.position = place(tank, species_id, span, feet, Part.DAY)
	return out


static func _wide(along: float) -> float:
	for i: int in TUBE.size() - 1:
		if along <= TUBE[i + 1].x:
			return lerpf(TUBE[i].y, TUBE[i + 1].y, inverse_lerp(TUBE[i].x, TUBE[i + 1].x, maxf(along, 0.0)))
	return TUBE[-1].y


static func _silk(thick: float) -> Color:
	return Color(TUBE_COLOR, thick)


## A point of the tube and its color.
static func _on_tube(row: int, i: int, span: float, tall: float) -> Array:
	var around: float = TAU * (i % TUBE_SIDES) / TUBE_SIDES
	var fold: float = cos(around * TUBE_FOLDS + row * 0.6)
	var wide: float = TUBE[row].y * span * (1.0 + 0.05 * fold)
	# Open in front, so her face, her back and all her feet show.
	var front: float = smoothstep(-0.1, 0.35, cos(around))
	var color: Color = TUBE_COLOR.darkened(0.07 - 0.07 * fold)
	color.a = lerpf(0.92, 0.0, front) if row > 0 and row < TUBE.size() - 1 else 0.9
	return [Vector3(sin(around) * wide, (TUBE[row].x - 0.5) * tall, cos(around) * wide), color]


## Four points, each with its color: two below, two above.
static func _quad(into: SurfaceTool, a: Array, b: Array, c: Array, d: Array) -> void:
	for point: Array in [a, b, c, b, d, c]:
		into.set_color(point[1])
		into.add_vertex(point[0])


static func _thread(into: SurfaceTool, from: Vector3, to: Vector3, span: float) -> void:
	var thread := BoxMesh.new()
	thread.size = Vector3(span * 0.012, span * 0.012, from.distance_to(to))
	into.append_from(thread, 0, Transform3D(Basis.looking_at(to - from), (from + to) / 2.0))
