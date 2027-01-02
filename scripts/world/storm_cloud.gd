class_name StormCloud
extends Node3D
## Tibby's first cloud, which likes whoever helped last. Every screen draws it from the side
## quest's own book, so nothing is sent. Numbers are [PLACEHOLDER].

const NAME: String = "StormFollower"
const OUT: Array[String] = ["loose", "timed", "lagged"]
const DRAWN_M: float = 1.4  ## How wide the yard's cloud is drawn,
const WIDE_M: float = 1.0  ## and how wide the one is that follows.
const MIDDLE_M: float = 0.86  ## The drawn cloud hangs this far under its own middle.
const CAMERA_YAW: float = PI / 4.0  ## The camera never turns, so the storm knows where it is seen from.
const BESIDE_M: float = 0.95  ## Left or right of the head on the screen,
const BEYOND_M: float = 0.3  ## and farther from the camera, so it never hangs before a face.
const TURN_SIDE: float = 0.35  ## Walking this much across the screen sends it to the trailing side.
const LEAN: float = 0.45  ## It looks at the camera, and this far toward where its friend goes.
const TILT: float = -0.4  ## Its face looks up a little, for the camera looks down.
const HEAD_M: float = 1.55
const DRIVE_M: float = 2.4  ## Over a rover's body, not in it.
const BOB_M: float = 0.06
const SPARK_EVERY := Vector2(20.0, 40.0)
const SPARK_S: float = 0.2
const WHITE := Color("#f4f6fa")
const STORM := Color("#b0a2d2")
const RIM := Color("#f3ecff")  ## The storm's lit tops.
const GLOW: float = 0.26  ## Its own faint light, to be seen at night. It lights nothing else.
const SPARK := Color("#ffe27a")
const RAIN := Color("#8fcdf0")

const DOME_NAME: String = "DomeCloud"
const RAIN_NAME: String = "DomeCloudRain"
const ROOF_M: float = 7.6 * LabDome.SCALE  ## The dome's top, measured from its mesh.
const CLEAR_M: float = 1.5
const DOME_SIZE: float = 1.7 * LabDome.SCALE  ## Drawn larger over the dome, which is wide and seen from far off.
const LOW_M: float = 0.33 * DOME_SIZE  ## How far that cloud reaches under its middle.
const RAIN_COUNT: int = 60
const RAIN_WIDE := Vector2(0.62, 0.3) * DOME_SIZE  ## Half its width and depth: under the cloud, not around it.
const RAIN_FALL_S: float = 0.9

var _drawn: Node3D
var _eyes: Array[Node3D] = []
var _eye_tall: float = 1.0
var _spark: Node3D
var _phase: float = 0.0
var _spark_in: float = randf_range(SPARK_EVERY.x, SPARK_EVERY.y)
var _spark_left: float = 0.0
var _placed: bool = false
var _side: float = -1.0  ## -1 left on the screen, 1 right.

static var _storm_look: StandardMaterial3D


## Whom the storm follows now, or "".
static func friend() -> String:
	var row: Dictionary = YardQuests.row_now()
	return row.by if row.stage in OUT else ""


## In the shed and the yard. `people`: player -> who is drawn in this room.
static func in_room(scene: WalkAreaScene, people: Dictionary, delta: float) -> void:
	if scene.area.id in [MaybeShed.ID, MaybeYard.ID]:
		_keep(scene, people.get(friend()), scene.area, delta)


## On the farm, by the pets' own rule.
static func on_farm(walkers: FarmWalkers, delta: float) -> void:
	var who: String = friend()
	var beside: Node3D = null
	if who != "" and GameState.place_of(who) == ZonePresence.FARM and not CoopWalkers.is_in_area(who) \
			and (who == GameState.local_player_id or CoopSession.players.has(who)):
		beside = walkers.pet_target(who)
	_keep(walkers, beside, null, delta)
	_keep_dome(walkers)


static func _keep(parent: Node3D, beside: Node3D, area: WalkArea, delta: float) -> void:
	var cloud := parent.get_node_or_null(NAME) as StormCloud
	if not is_instance_valid(beside):
		if cloud != null:
			parent.remove_child(cloud)
			cloud.queue_free()
		return
	if cloud == null:
		cloud = StormCloud.new()
		cloud.name = NAME
		parent.add_child(cloud)
	cloud.follow(beside, area, delta)


## One of the yard's clouds, its middle at 0. The eyes stay apart: they blink.
static func made(white: bool, frown: bool, string: bool = false) -> Node3D:
	var root := Node3D.new()
	var cloud := MaybeYardProps.storm_cloud()
	cloud.position.y = MIDDLE_M
	root.add_child(cloud)
	var parts: Array[Node] = cloud.get_children()
	for at: int in parts.size():
		if (at == 0 and not string) or (at in [8, 9] and not frown):
			cloud.remove_child(parts[at])
			parts[at].free()
		elif at in range(1, 6):
			(parts[at] as MeshInstance3D).material_override = TunnelLook.flat_mat(WHITE if white else STORM)
	var eyes: Array[Node3D] = [parts[6], parts[7]]
	var joined: MeshInstance3D = JoinedParts.solid(cloud, eyes)
	if not white:
		_storm_paint(joined)
	return root


## Pale tops on the lumps, and a faint light of its own.
static func _storm_paint(joined: MeshInstance3D) -> void:
	var arrays: Array = joined.mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for at: int in colors.size():
		if colors[at].v > 0.6:  # Not the brows and the mouth.
			colors[at] = STORM.lerp(RIM, smoothstep(0.5, 0.95, normals[at].y))
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	joined.mesh = mesh
	if _storm_look == null:
		_storm_look = joined.material_override.duplicate()
		_storm_look.emission_enabled = true
		_storm_look.emission = STORM
		_storm_look.emission_energy_multiplier = GLOW
	joined.material_override = _storm_look


func _ready() -> void:
	_drawn = made(false, true)
	_drawn.scale = Vector3.ONE * WIDE_M / DRAWN_M
	_drawn.rotation.x = TILT
	add_child(_drawn)
	for part: Node in _drawn.get_child(0).get_children():
		if part.name != &"Solid":
			_eyes.append(part)
			_eye_tall = (part as Node3D).scale.y
	_spark = Node3D.new()
	for bolt: Array in [[Vector3(0.03, -0.27, 0), 35.0], [Vector3(-0.01, -0.34, 0), -40.0], [Vector3(0.02, -0.41, 0), 35.0]]:
		_spark.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.025, 0.1, 0.025)), bolt[0], TunnelLook.glow_mat(SPARK, 1.2), Vector3(0, 0, bolt[1])))
	_spark.scale = Vector3.ONE * 1.6
	_spark.hide()
	add_child(_spark)


func follow(beside: Node3D, area: WalkArea, delta: float) -> void:
	var right := Vector3.RIGHT.rotated(Vector3.UP, CAMERA_YAW)
	var across: float = -beside.global_basis.z.dot(right)
	if absf(across) > TURN_SIDE:
		_side = -signf(across)
	var at: Vector3 = beside.global_position + _offset(beside.global_position, right, area)
	at.y += DRIVE_M if beside is RoverController else HEAD_M
	var yaw: float = CAMERA_YAW + LEAN * across
	# Through a door it is there at once, like a pet.
	if not _placed or global_position.distance_to(at) > PetFollower.SNAP_DISTANCE:
		global_position = at
		rotation.y = yaw
		_placed = true
	else:
		var near: float = 1.0 - exp(-PetFollower.FOLLOW_RATE * delta)
		global_position = global_position.lerp(at, near)
		rotation.y = lerp_angle(rotation.y, yaw, near)
	_sulk(delta)


## Beside its friend, on the other side when a wall is there, and over the head between two walls.
func _offset(from: Vector3, right: Vector3, area: WalkArea) -> Vector3:
	var beyond: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, CAMERA_YAW) * BEYOND_M
	for side: float in [_side, -_side]:
		var out: Vector3 = right * side
		var edge: Vector3 = from + beyond + out * (BESIDE_M + WIDE_M / 2.0)
		if area == null or not (area.is_solid(area.world_to_cell(edge)) or area.is_solid(area.world_to_cell(from + beyond + out * BESIDE_M))):
			return beyond + out * BESIDE_M
	return beyond + Vector3.UP * 0.9


## The bob, the spark and the blink. With reduced effects there is none of it.
func _sulk(delta: float) -> void:
	var still: bool = GameSettings.reduced_effects()
	_phase = fmod(_phase + delta * 1.6, TAU)
	_drawn.position.y = 0.0 if still else sin(_phase) * BOB_M
	_spark_left = 0.0 if still else maxf(_spark_left - delta, 0.0)
	if not still:
		_spark_in -= delta
		if _spark_in <= 0.0:
			_spark_in = randf_range(SPARK_EVERY.x, SPARK_EVERY.y)
			_spark_left = SPARK_S
	_spark.visible = _spark_left > 0.0
	for eye: Node3D in _eyes:
		eye.scale.y = _eye_tall * (0.15 if _spark.visible else 1.0)


# --- After the choice ----------------------------------------------------------------------

## Whether one white cloud lives over the dome.
static func over_dome() -> bool:
	var row: Dictionary = YardQuests.row_now()
	return row.stage == "settled" and row.pick == "dome"


static func dome_at() -> Vector3:
	var ground: float = Terrain.height(PlaceLabels.DOME_AT, GameState.dug)
	return Vector3(PlaceLabels.DOME_AT.x, ground + ROOF_M + CLEAR_M + LOW_M, PlaceLabels.DOME_AT.y)


static func _keep_dome(parent: Node3D) -> void:
	var cloud: Node3D = parent.get_node_or_null(DOME_NAME)
	var rain := parent.get_node_or_null(RAIN_NAME) as Shower
	if not over_dome():
		if cloud != null:
			parent.remove_child(cloud)
			cloud.queue_free()
		if rain != null:
			parent.remove_child(rain)
			rain.queue_free()
		return
	if cloud == null:
		cloud = made(true, true)  # The one that followed: it kept its frown.
		cloud.name = DOME_NAME
		cloud.scale = Vector3.ONE * DOME_SIZE
		parent.add_child(cloud)
		cloud.global_position = dome_at()
	if YardQuests.tuesday():
		if rain == null:
			rain = Shower.new()
			rain.name = RAIN_NAME
			parent.add_child(rain)
			rain.global_position = dome_at() + Vector3.DOWN * LOW_M
	elif rain != null:
		parent.remove_child(rain)
		rain.queue_free()


## Drops that fall from the cloud's underside to the roof. All of it is one draw.
class Shower extends MultiMeshInstance3D:
	var _s: float = 0.0

	func _ready() -> void:
		var drop := SphereMesh.new()
		drop.radius = 0.025
		drop.height = 0.16
		drop.radial_segments = 6
		drop.rings = 3
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = drop
		multimesh.instance_count = RAIN_COUNT
		material_override = TunnelLook.flat_mat(RAIN)
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		custom_aabb = AABB(Vector3(-RAIN_WIDE.x, -CLEAR_M, -RAIN_WIDE.y), Vector3(RAIN_WIDE.x * 2.0, CLEAR_M, RAIN_WIDE.y * 2.0))
		_fall()

	func _process(delta: float) -> void:
		if not GameSettings.reduced_effects():  # Else the drops hang still.
			_s += delta
			_fall()

	func drop_at(index: int) -> Vector3:
		var turn: float = index * 2.4  # The golden angle: no rows and no rings.
		var out: float = sqrt((index + 0.5) / RAIN_COUNT)
		var down: float = fposmod(index * 0.381 + _s / RAIN_FALL_S, 1.0)
		return Vector3(cos(turn) * out * RAIN_WIDE.x, -down * CLEAR_M, sin(turn) * out * RAIN_WIDE.y)

	func _fall() -> void:
		for index: int in RAIN_COUNT:
			multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, drop_at(index)))
