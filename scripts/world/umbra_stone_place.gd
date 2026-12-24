class_name UmbraStonePlace
extends Node3D
## What stands and shines at a standing stone (slice 565): the ground, the stone and its ring, the
## rover, the shelf, the Sun card, and the farm's own daylight at this post's own time.
## The stone is the middle of the place, (0, 0). Looks and sizes are [PLACEHOLDER].

const FLOOR_HALF := Vector2(9, 7)  # The walkable ground, each way from the stone.
const GROUND_HALF_M: float = 42.0
const FINE_M: float = 12.0  # The grid is fine this far out, then widens.
const STONE_TALL_M: float = 2.6
const STONE_SUNK_M: float = 0.25
const STONE_YAW: float = 0.6  # The letter looks toward the camera.
const STONE_LEAN: float = 0.07
const RING_M: float = 5.0
const RING_LAMPS: int = 10
const SUNK_M: float = 0.08
const SHELF_BACK := Vector3(0, 0, -0.65)  # Behind the spot, so the walker can stand on it.
const CARD_BACK := Vector3(0, 0, -0.6)
const TRACK_HALF_M: float = 0.72
const AWAY := Vector2(-0.70710678, -0.70710678)  # Up the screen: where the far view lies.

## The letters as lines in a square from -1 to 1.
const LETTERS: Dictionary[int, Array] = {
	UmbraSky.EAST: [[Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)], [Vector2(-1, 0), Vector2(0.7, 0)]],
	UmbraSky.NORTH: [[Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]],
	UmbraSky.SOUTH: [[Vector2(0.95, 0.65), Vector2(0.5, 0.95), Vector2(-0.4, 0.97), Vector2(-0.95, 0.6), Vector2(-0.7, 0.15),
		Vector2(0.6, -0.15), Vector2(0.95, -0.55), Vector2(0.45, -0.95), Vector2(-0.45, -0.97), Vector2(-0.95, -0.65)]]}
const LETTER_HALF := Vector2(0.27, 0.42)
const LETTER_UP_M: float = 1.4

## Vertex alpha says how much of a spot is the western ridge. `ridge` is the ridge's light over the
## ground's: the shadow comes from the west and gets there first. Far ground fades into the sky's colour.
const GROUND_CODE: String = "shader_type spatial;
uniform float ridge = 1.0;
uniform float level = 1.0;
uniform vec3 haze : source_color;
uniform float tracks = 0.0;
varying vec3 spot;
void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float across = spot.x - 6.0 - 0.02 * (spot.z - 4.0) * (spot.z - 4.0);
	float rut = smoothstep(0.17, 0.10, abs(abs(across) - 0.72)) * smoothstep(3.0, 4.2, spot.z);
	rut *= 0.24 + 0.08 * sin(spot.z * 26.0);
	float far = smoothstep(17.0, 34.0, length(spot.xz));
	vec3 paint = pow(COLOR.rgb, vec3(2.2)) * (1.0 - rut * tracks) * mix(1.0, ridge, COLOR.a);
	// Wind ripples in the sand, in drifts, none in a wheel's rut or by the ring: their slope turns the light.
	vec2 at = spot.xz;
	float way = dot(at, vec2(0.92, 0.39)) * 9.0 + 1.6 * sin(at.y * 0.7 + at.x * 0.25) + 0.7 * sin(at.y * 1.9);
	float drift = smoothstep(-0.1, 0.7, sin(at.x * 0.43 + 1.3) * cos(at.y * 0.37 + 0.4) + 0.35 * sin(at.x * 0.9 - at.y * 0.8));
	drift *= tracks * smoothstep(4.6, 6.5, length(at)) * (1.0 - far) * (1.0 - smoothstep(1.3, 0.9, abs(across)) * smoothstep(2.0, 4.0, at.y));
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	up.xz -= vec2(0.92, 0.39) * cos(way) * 0.22 * drift;
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ALBEDO = paint * (1.0 - far);
	EMISSION = haze * level * far;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"

var post: int = UmbraSky.EAST
var sun: DayNight
var storm: StormLook
var card: UmbraSunCard
var click: Clickable
var _card_click: Clickable
var _pad_prompt: bool
var ground_mat: ShaderMaterial
var _scene: WalkAreaScene
var _sky: WorldEnvironment
var _meter: MeshInstance3D
var _busy: bool = false
var _hold_until: int = 0
var _verts: int = 0


# --- The ground ------------------------------------------------------------------------

## How high the ground lies at `at`, meters from the stone. Never under 0 where one can walk.
static func height(at: Vector2, for_post: int) -> float:
	var tall: float = 0.2 * (sin(at.x * 0.35 + 0.6) * cos(at.y * 0.42) + 1.0)
	# Flat round the rover and the landing.
	tall *= smoothstep(2.2, 5.0, at.distance_to(Vector2(5, 4)))
	tall += 0.85 * ridge_part(at)
	var off: Vector2 = (at.abs() - FLOOR_HALF).max(Vector2.ZERO)
	# The rise is lower on the camera's side, where it would stand before the view.
	var side: float = lerpf(0.4, 1.0, smoothstep(-6.0, 6.0, at.dot(AWAY)))
	tall += smoothstep(0.0, 5.0, off.length()) * side * (0.9 + 0.25 * sin(at.x * 0.7) * cos(at.y * 0.6))
	return tall + _far(at, for_post)


## The low ridge in the west, 0 to 1.
static func ridge_part(at: Vector2) -> float:
	var wide: float = 2.1 + 0.9 * (exp(-pow((at.y + 4.0) / 1.6, 2.0)) + exp(-pow((at.y - 4.0) / 1.6, 2.0)))
	var off: float = clampf(absf(at.x + 8.4) / wide, 0.0, 1.0)
	return pow(cos(off * PI * 0.5), 2.0) * smoothstep(13.0, 7.0, absf(at.y))


## How much of a spot dims with the ridge: all of it in the far west, none by the stone.
static func ridge_weight(at: Vector2) -> float:
	return smoothstep(-3.5, -9.5, at.x)


## Each stone's own far view, up the screen: a ridge, dunes, a crater's rim.
static func _far(at: Vector2, for_post: int) -> float:
	var out: float = at.dot(AWAY)
	var along: float = at.dot(AWAY.orthogonal())
	match for_post:
		UmbraSky.EAST:
			return 2.8 * exp(-pow((out - 20.0 - 1.2 * sin(along * 0.2)) / 2.6, 2.0)) * (0.8 + 0.2 * sin(along * 0.5))
		UmbraSky.NORTH:
			return 1.3 * pow(0.5 + 0.5 * sin((out + 1.5 * sin(along * 0.25)) * 0.8), 2.0) * smoothstep(12.0, 17.0, out)
	var rim: float = at.distance_to(AWAY * 28.0) - 11.0
	return 1.8 * exp(-pow(rim / 1.8, 2.0)) - 1.2 * smoothstep(0.0, -4.0, rim)


## The western ridge's light over the ground's, 1 outside a pass. The shadow is there a card second
## sooner. With reduced effects both dim together.
static func ridge_ratio(days: float, for_post: int) -> float:
	if GameSettings.reduced_effects():
		return 1.0
	return UmbraPass.share(days + 1.0 / GameClock.DEFAULT_SECONDS_PER_DAY, for_post) / UmbraPass.share(days, for_post)


func _ground_at(at: Vector3) -> float:
	return height(Vector2(at.x, at.z), post)


## The ground's height at (x, z) of a thing that stands at `at`, for UmbraCamp's shapes.
func _drop_at(at: Vector3) -> Callable:
	return func(x: float, z: float) -> float: return _ground_at(at + Vector3(x, 0, z)) - at.y


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _ground_at(at), at.z)


# --- Building it -----------------------------------------------------------------------

func build(scene: WalkAreaScene) -> void:
	name = "UmbraStonePlace"
	process_priority = 1  # After the sun, a child: the ground's haze has this frame's light.
	_scene = scene
	post = UmbraStone.post_of(scene.area.id)
	_sky = scene.get_node("Sky")
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = Shader.new()
	ground_mat.shader.code = GROUND_CODE
	ground_mat.set_shader_parameter(&"haze", scene.area.look["bg"])
	_build_ground()
	_build_rocks()
	_build_stone()
	_build_ring()
	_build_rover()
	_build_shelf()
	_build_card()
	_build_light()
	GameState.umbra_changed.connect(_refresh)
	_refresh()


## A bent skin through rows of points, top row first and left to right as seen from outside.
func _skin(st: SurfaceTool, rows: Array[PackedVector3Array], tints: Array[PackedColorArray]) -> void:
	for i: int in rows.size():
		for j: int in rows[i].size():
			st.set_color(tints[i][j])
			st.add_vertex(rows[i][j])
	var wide: int = rows[0].size()
	for i: int in rows.size() - 1:
		for j: int in wide - 1:
			var a: int = _verts + i * wide + j
			for index: int in [a, a + 1, a + wide + 1, a, a + wide + 1, a + wide]:
				st.add_index(index)
	_verts += rows.size() * wide


func _begin() -> SurfaceTool:
	_verts = 0
	return UmbraCamp._begin()


func _finish(st: SurfaceTool, node_name: String) -> MeshInstance3D:
	var out: MeshInstance3D = UmbraCamp._finish(self, st, node_name)
	out.material_override = ground_mat
	return out


func _build_ground() -> void:
	var lines: Array[float] = [0.0]
	var step: float = 0.5
	while lines[-1] < GROUND_HALF_M:
		if lines[-1] >= FINE_M:
			step *= 1.16
		lines.append(lines[-1] + step)
		lines.push_front(-lines[-1])
	var noise := FastNoiseLite.new()
	noise.seed = 565 + post
	noise.frequency = 0.16
	var base: Color = _scene.area.look["floor"]
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for z: float in lines:
		var row := PackedVector3Array()
		var tint := PackedColorArray()
		for x: float in lines:
			var at := Vector2(x, z)
			row.append(Vector3(x, height(at, post), z))
			var shade: float = 0.13 * noise.get_noise_2dv(at) + 0.05 * noise.get_noise_2dv(at * 5.0)
			var color: Color = base.lerp(_scene.area.look["wall"], ridge_part(at) * 0.85)
			color = color.lightened(shade) if shade > 0.0 else color.darkened(-shade)
			color.a = ridge_weight(at)
			tint.append(color)
		rows.append(row)
		tints.append(tint)
	var st: SurfaceTool = _begin()
	_skin(st, rows, tints)
	var ground: MeshInstance3D = _finish(st, "Ground")
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var own: ShaderMaterial = ground_mat
	ground_mat = own.duplicate()  # The rocks' copy: a wheel leaves no track on a rock.
	own.set_shader_parameter(&"tracks", 1.0)
	_mats = [own, ground_mat]
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = ground.mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)


## The two copies of the ground's paint, both told of the light.
var _mats: Array[ShaderMaterial] = []


## Rocks on the rise round the edge, and small stones a foot steps over inside it.
func _build_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 565 + post
	var st: SurfaceTool = _begin()
	var laid: int = 0
	while laid < 80:
		var small: bool = laid >= 50
		var at := Vector2(rng.randf_range(-15, 15), rng.randf_range(-13, 13))
		var near_camera: bool = at.dot(AWAY) < 0.0
		var wide: float = rng.randf_range(0.05, 0.14) if small else rng.randf_range(0.2, 0.4 if near_camera else 0.9)
		var off: Vector2 = (at.abs() - FLOOR_HALF).max(Vector2.ZERO)
		var on_track: bool = at.y > 2.0 and absf(at.x - 6.0 - 0.02 * pow(at.y - 4.0, 2.0)) < TRACK_HALF_M + 0.3 + wide
		if on_track or small != (off == Vector2.ZERO) or (not small and (off.length() < wide * 1.4 or off.length() > 5.0)):
			continue
		if small and at.length() < 1.6:
			continue
		_rock(st, rng, at, wide)
		laid += 1
	_finish(st, "Rocks")


func _rock(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector2, wide: float) -> void:
	# The whole foot is in the ground, so the lowest ground under its edge counts.
	var low: float = height(at, post)
	for k: int in 8:
		low = minf(low, height(at + Vector2.from_angle(TAU * k / 8.0) * wide * 1.2, post))
	var foot := Vector3(at.x, low - SUNK_M, at.y)
	var tint: Color = (_scene.area.look["wall"] as Color).darkened(rng.randf_range(0.0, 0.25))
	tint.a = ridge_weight(at)
	var turn: float = rng.randf() * TAU
	var tall: float = wide * rng.randf_range(0.7, 1.1)
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for i: int in 5:
		var row := PackedVector3Array()
		var tilt: float = PI * 0.5 * i / 4.0
		for j: int in 9:
			var angle: float = turn + TAU * (j % 8) / 8.0
			var bump: float = 1.0 + 0.16 * sin(angle * 2.0 + turn * 3.0) + 0.08 * sin(angle * 3.0 + i)
			row.append(foot + Vector3(sin(angle) * bump * wide * sin(tilt), cos(tilt) * tall + SUNK_M, cos(angle) * bump * wide * sin(tilt)))
		if i == 4:
			for j: int in 9:
				row[j].y = foot.y  # Straight down into the ground.
		rows.append(row)
		var paint := PackedColorArray()
		paint.resize(9)
		paint.fill(tint)
		tints.append(paint)
	_skin(st, rows, tints)


## How deep the letter is cut at a point of the stone's face, 0 to 1.
func _cut(x: float, y: float) -> float:
	var at := Vector2(x, y - LETTER_UP_M)
	var near: float = INF
	for stroke: Array in LETTERS[post]:
		for k: int in stroke.size() - 1:
			near = minf(near, at.distance_to(Geometry2D.get_closest_point_to_segment(at, stroke[k] * LETTER_HALF, stroke[k + 1] * LETTER_HALF)))
	return smoothstep(0.1, 0.05, near)


func _build_stone() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 24 + post
	noise.frequency = 0.9
	var tint := Color("#8f7f74")
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	var tall: float = STONE_TALL_M + STONE_SUNK_M
	for i: int in 47:
		var up: float = 1.0 - i / 46.0
		var y: float = up * tall - STONE_SUNK_M
		var top: float = maxf(up - 0.78, 0.0) / 0.22
		var half: float = 0.68 * (1.0 - 0.24 * up) * sqrt(maxf(1.0 - top * top, 0.0))
		var row := PackedVector3Array()
		var paint := PackedColorArray()
		# The front from left to right in fine steps, then round the back.
		for j: int in 47:
			var front: bool = j <= 32
			var u: float = sin((j / 32.0 - 0.5) * PI) if front else sin((0.5 - (j - 32) / 14.0) * PI)
			var deep: float = pow(maxf(1.0 - pow(absf(u), 3.0), 0.0), 1.0 / 3.0) * 0.5 * (1.0 if front else -1.0)
			var cut: float = _cut(u * half, y) if front else 0.0
			var worn: float = 1.0 + 0.1 * noise.get_noise_3d(u, y, deep)
			row.append(Vector3(u * half * worn, y, deep * half * worn - cut * 0.06))
			paint.append(tint.darkened(clampf(cut * 0.55 + 0.12 * noise.get_noise_3d(u * 3.0, y * 3.0, deep), 0.0, 1.0)))
		row[46] = row[0]
		for j: int in 47:
			paint[j].a = 0.0
		rows.append(row)
		tints.append(paint)
	var st: SurfaceTool = _begin()
	_skin(st, rows, tints)
	var stone: MeshInstance3D = _finish(st, "Stone")
	stone.position.y = _ground_at(Vector3.ZERO)
	stone.basis = Basis(Vector3.FORWARD, STONE_LEAN) * Basis(Vector3.UP, STONE_YAW)


## The suit tent's ring, which holds the air: a low round hoop on the ground, with small lamps.
func _build_ring() -> void:
	var st: SurfaceTool = _begin()
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	var paint := PackedColorArray()
	paint.resize(65)
	paint.fill(Color(UmbraCamp.CANVAS, 0.0))
	for i: int in 6:
		var turn: float = PI * i / 5.0
		var row := PackedVector3Array()
		for j: int in 65:
			var angle: float = TAU * (j % 64) / 64.0
			var out: float = RING_M - cos(turn) * 0.13
			var at: Vector3 = _on_ground(Vector3(sin(angle) * out, 0, cos(angle) * out))
			row.append(at + Vector3.UP * (sin(turn) * 0.14 - 0.03))
		rows.append(row)
		tints.append(paint)
	_skin(st, rows, tints)
	_finish(st, "TentRing")
	for k: int in RING_LAMPS:
		var angle: float = TAU * (k + 0.5) / RING_LAMPS
		var lamp := MeshInstance3D.new()
		lamp.name = "RingLamp%d" % k
		var shape := CapsuleMesh.new()
		shape.radius = 0.05
		shape.height = 0.14
		shape.radial_segments = 8
		shape.rings = 2
		lamp.mesh = shape
		lamp.material_override = TunnelLook.glow_mat(UmbraCamp.LAMP, 1.8)
		lamp.position = _on_ground(Vector3(sin(angle), 0, cos(angle)) * RING_M) + Vector3.UP * 0.15
		add_child(lamp)


func _part(node_name: String, at: Vector3) -> Node3D:
	var part := Node3D.new()
	part.name = node_name
	part.position = _on_ground(at)
	add_child(part)
	return part


func _cell(cell: Vector2i) -> Vector3:
	return _scene.area.cell_to_world(cell)


func _build_rover() -> void:
	var rover: Node3D = _part("SocietyRover", _cell(UmbraStone.ROVER))
	var st: SurfaceTool = _begin()
	UmbraCamp.rover_shape(st, _drop_at(rover.position))
	UmbraCamp._finish(rover, st, "Shape")
	ClaimPatch.solid(rover, UmbraCamp.ROVER_BODY)


func _build_shelf() -> void:
	var shelf: Node3D = _part("Shelf", _cell(UmbraStone.SHELF) + SHELF_BACK)
	var drop: Callable = _drop_at(shelf.position)
	var st: SurfaceTool = _begin()
	for x: float in [-0.22, 0.22]:
		UmbraCamp._tube(st, Vector3(x, float(drop.call(x, 0.0)) - SUNK_M, 0), Vector3(x, 1.0, 0), Vector2(0.035, 0.035), UmbraCamp.METAL)
	UmbraCamp._tube(st, Vector3(-0.3, 1.0, 0), Vector3(0.3, 1.0, 0), Vector2(0.15, 0.025), UmbraCamp.WOOD)
	UmbraCamp._finish(shelf, st, "Shape")
	st = _begin()
	UmbraCamp.meter_shape(st, Vector3(0, 1.15, 0))
	_meter = UmbraCamp._finish(shelf, st, "Meter")
	ClaimPatch.solid(shelf, Vector3(0.5, 1.2, 0.3))
	click = _scene._click(_cell(UmbraStone.SHELF), "", _press, "umbra:meter", true)


func _build_card() -> void:
	var stand: Node3D = _part("SunCard", _cell(UmbraStone.CARD) + CARD_BACK)
	var st: SurfaceTool = _begin()
	UmbraCamp.card_shape(st, _drop_at(stand.position))
	UmbraCamp._finish(stand, st, "Shape")
	card = UmbraSunCard.new(null, Callable())
	card.post = post
	card.near = _near_card
	add_child(card)
	_card_click = _scene._click(_cell(UmbraStone.CARD), "", UmbraNowUI.open_for.bind(_scene, post), "umbra:now", true)


func _near_card() -> bool:
	return _scene._dist(_cell(UmbraStone.CARD)) <= UmbraSky.num("pass_light/show_m")


func _build_light() -> void:
	sun = DayNight.new()
	sun.name = "Sun"
	sun.post = post
	sun.shadow_enabled = true
	sun.shadow_blur = CuteLook.SHADOW_BLUR
	sun.environment_node = _sky
	add_child(sun)
	storm = StormLook.new()
	storm.name = "StormLook"
	storm.post = post
	storm.environment_node = _sky
	add_child(storm)
	storm.set_process(false)  # Its own frame asks the farm's ground; _process drives it by this one.


# --- The meter -------------------------------------------------------------------------

func is_out() -> bool:
	return int(GameState.umbra_state["out"]) & (1 << post) != 0


func _refresh() -> void:
	_meter.visible = is_out()
	_pad_prompt = Controls.shown_pad()
	_card_click.hint = "[%s] %s" % [Controls.prompt(&"interact"), UmbraQuests.line("card")]
	click.hint = "[%s] %s" % [Controls.prompt(&"interact"),
		UmbraStone.line("take" if is_out() else "put").format({ "letter": UmbraStone.word(post, "meter") })]
	_scene._hint_dirty = true


func _press() -> void:
	if _busy or Time.get_ticks_msec() < _hold_until:
		return
	_busy = true
	var answer: Variant = await FarmCommands.request(&"umbra_set", [post, not is_out()])
	_busy = false
	# The host has its answer at once: a double press must not take the meter straight in again.
	_hold_until = Time.get_ticks_msec() + UmbraPage.HOLD_MS
	if is_inside_tree():
		_scene._toast(WellUI.said_by(answer))


# --- The light -------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _pad_prompt != Controls.shown_pad():
		_refresh()
	_storm_frame(delta)
	var hour: float = GameClock.get_hour()
	var by_day: bool = hour > sun._dawn_hour and hour < sun._dusk_hour
	var ratio: float = ridge_ratio(GameClock.elapsed_days, post) if by_day else 1.0
	for mat: ShaderMaterial in _mats:
		mat.set_shader_parameter(&"ridge", ratio)
		mat.set_shader_parameter(&"level", _sky.environment.background_energy_multiplier)


func _storm_frame(delta: float) -> void:
	var on: bool = StormLook.storm_today()
	if on:
		var focus: Vector3 = _on_ground(_scene.walker.global_position)
		storm._fog_begin_m = StormLook.fog_begin_for(_scene.camera.distance_m)
		storm._focus_ground = focus
		storm._dust.global_position = focus + Vector3.UP * (StormLook.HAZE_MIN_M + StormLook.HAZE_MAX_M) * 0.5
		storm._sheet_ground_y.fill(focus.y)
		storm._devil_ground_y = focus.y
		storm._animate(delta)
		storm._update_fog_energy()
	storm.apply(on)
