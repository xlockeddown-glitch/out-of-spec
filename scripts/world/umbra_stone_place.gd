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
uniform sampler2D relief : filter_linear_mipmap, repeat_enable, hint_default_black;
varying vec3 spot;
vec3 dice(vec2 cell) {
	return fract(sin(vec3(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)), dot(cell, vec2(419.2, 371.9)))) * 437.5);
}
// Round grains, one to a cell, more of them the stonier it is: their slope, their tone, and the shade at their foot.
vec4 gravel(vec2 at, float much) {
	vec4 sum = vec4(0.0);
	if (much < 0.02) {
		return sum;
	}
	vec2 cell = floor(at);
	vec3 luck = dice(cell);
	float wide = mix(0.2, 0.42, luck.z);
	vec2 off = at - cell - mix(vec2(wide), vec2(1.0 - wide), luck.xy);
	off += 0.05 * sin(off.yx * 9.0 + luck.xy * 6.0);
	float out_by = length(off) / wide;
	float here = step(fract(luck.z * 7.3), much * 0.85);
	float body = smoothstep(1.0, 0.86, out_by) * here;
	sum.xy = off / wide * 0.75 * body;
	sum.z = mix(-0.22, 0.42, fract(luck.x * 5.1)) * body;
	sum.w = smoothstep(1.4, 0.95, out_by) * here * (1.0 - body);
	return sum;
}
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
	up.xz -= vec2(0.92, 0.39) * cos(way) * 0.34 * drift * (1.0 - UV.x);
	// Small dents everywhere, and a bed of gravel where it is stony (UV.x).
	vec4 dents = texture(relief, at / 3.1);
	float near = tracks * (1.0 - far);
	up.xz -= (dents.xy - 0.5) * 0.4 * near;
	paint *= 1.0 + (dents.z - 0.5) * 0.12 * near;
	vec4 grit = gravel(at * 5.2, UV.x) + gravel(at.yx * 8.7 + 3.0, UV.x) * vec4(0.7, 0.7, 0.8, 0.8);
	up.xz += grit.xy * near;
	paint *= 1.0 + (grit.z - 0.35 * grit.w) * near;
	paint *= 1.0 + 0.05 * cos(way + 1.2) * drift * (1.0 - UV.x);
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
var _form: UmbraGround


# --- The ground ------------------------------------------------------------------------

## How high the ground lies at `at`, meters from the stone. Never under 0 where one can walk.
static func height(at: Vector2, for_post: int) -> float:
	var tall: float = 0.2 * (sin(at.x * 0.35 + 0.6) * cos(at.y * 0.42) + 1.0)
	# Flat round the rover and the landing.
	tall *= smoothstep(2.2, 5.0, at.distance_to(Vector2(5, 4)))
	tall += 0.85 * ridge_part(at)
	var off: Vector2 = (at.abs() - FLOOR_HALF).max(Vector2.ZERO)
	if off != Vector2.ZERO:
		# The rise is lower on the camera's side, where it would stand before the view.
		var side: float = lerpf(0.4, 1.0, smoothstep(-6.0, 6.0, at.dot(AWAY)))
		tall += smoothstep(0.0, 5.0, off.length()) * side * (0.9 + 0.25 * sin(at.x * 0.7) * cos(at.y * 0.6))
	return tall + _far(at, for_post)


## The ridge reaches no farther than this from its middle line, m.
const RIDGE_MOST_M: float = 3.01


## The low ridge in the west, 0 to 1.
static func ridge_part(at: Vector2) -> float:
	if absf(at.x + 8.4) > RIDGE_MOST_M or absf(at.y) >= 13.0:
		return 0.0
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


## Sample the drawn triangle under each tire or foot, relative to its parent.
func _drop_at(at: Vector3) -> Callable:
	return func(x: float, z: float) -> float: return _form.drawn(Vector2(at.x + x, at.z + z)) - at.y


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
	add_child(UmbraSounds.at_stone(self, _cell(UmbraStone.SHELF),
		func() -> Vector3: return _scene.walker.global_position if _scene.walker != null else Vector3.INF))
	GameState.umbra_changed.connect(_refresh)
	_refresh()


## A bent skin through rows of points, top row first and left to right as seen from outside.
func _skin(st: SurfaceTool, rows: Array[PackedVector3Array], tints: Array[PackedColorArray]) -> void:
	var wide: int = rows[0].size()
	# Rock crowns meet at a single point. A fan saves one empty triangle per side.
	var pole: bool = rows[0][0] == rows[0][1]
	if pole:
		st.set_color(tints[0][0])
		st.add_vertex(rows[0][0])
		_verts += 1
	for i: int in range(int(pole), rows.size()):
		for j: int in rows[i].size():
			st.set_color(tints[i][j])
			st.add_vertex(rows[i][j])
	if pole:
		for j: int in wide - 1:
			st.add_index(_verts - 1)
			st.add_index(_verts + j + 1)
			st.add_index(_verts + j)
	var rings: int = rows.size() - int(pole)
	for i: int in rings - 1:
		for j: int in wide - 1:
			var a: int = _verts + i * wide + j
			for index: int in [a, a + 1, a + wide + 1, a, a + wide + 1, a + wide]:
				st.add_index(index)
	_verts += rings * wide


func _begin() -> SurfaceTool:
	_verts = 0
	return UmbraCamp._begin()


func _finish(st: SurfaceTool, node_name: String) -> MeshInstance3D:
	var out: MeshInstance3D = UmbraCamp._finish(self, st, node_name)
	out.material_override = ground_mat
	return out


func _build_ground() -> void:
	_form = UmbraGround.new(post, _scene.area)
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = _form.ground()
	ground.material_override = ground_mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var own: ShaderMaterial = ground_mat
	ground_mat = own.duplicate()  # The rocks' copy: a wheel leaves no track on a rock.
	own.set_shader_parameter(&"tracks", 1.0)
	own.set_shader_parameter(&"relief", GroundRelief.picture())
	_mats = [own, ground_mat]
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = _form.solid()
	body.add_child(shape)
	add_child(body)


## The two copies of the ground's paint, both told of the light.
var _mats: Array[ShaderMaterial] = []


## Rocks on the rise round the edge, and small stones a foot steps over inside it.
func _build_rocks() -> void:
	var low: Array[Array] = []
	var st: SurfaceTool = _begin()
	_form.shape(func(rows: Array[PackedVector3Array], tints: Array[PackedColorArray]) -> void: _skin(st, rows, tints),
		func(rows: Array[PackedVector3Array], tints: Array[PackedColorArray]) -> void: low.append([rows, tints]))
	_finish(st, "Rocks")
	# What a foot steps over throws no shadow worth drawing it twice for.
	st = _begin()
	for one: Array in low:
		_skin(st, one[0], one[1])
	_finish(st, "Pebbles").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## How deep the letter is cut at a point of the stone's face, 0 to 1.
func _cut(x: float, y: float) -> float:
	var at := Vector2(x, y - LETTER_UP_M)
	var near: float = INF
	for stroke: Array in LETTERS[post]:
		for k: int in stroke.size() - 1:
			near = minf(near, at.distance_to(Geometry2D.get_closest_point_to_segment(at, stroke[k] * LETTER_HALF, stroke[k + 1] * LETTER_HALF)))
	return smoothstep(0.1, 0.05, near)


func _build_stone() -> void:
	const FRONT: int = 26
	const BACK: int = 10
	var noise := FastNoiseLite.new()
	noise.seed = 24 + post
	noise.frequency = 0.9
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var tint := Color("#8f7f74")
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	var tall: float = STONE_TALL_M + STONE_SUNK_M
	# Spend the fine rows on the carving. The crown rolls over in seven steps.
	for i: int in 34:
		var y: float
		if i < 7:
			y = STONE_TALL_M - 0.64 * (1.0 - cos(PI * i / 14.0))
		elif i <= 27:
			y = lerpf(1.96, 0.84, (i - 7) / 20.0)
		else:
			y = lerpf(0.84, -STONE_SUNK_M, (i - 27) / 6.0)
		var up: float = (y + STONE_SUNK_M) / tall
		var crown: float = sin(PI * i / 14.0) if i < 7 else 1.0
		var half: float = 0.68 * (1.0 - 0.24 * up) * crown
		var row := PackedVector3Array()
		var paint := PackedColorArray()
		# The front from left to right in fine steps, then round the back.
		for j: int in FRONT + BACK + 1:
			var front: bool = j <= FRONT
			var angle: float = PI * (float(j) / FRONT if front else 1.0 + float(j - FRONT) / BACK)
			var u: float = -cos(angle)
			var deep: float = sin(angle) * (0.56 + 0.11 * u * u)
			var cut: float = _cut(u * half, y) if front else 0.0
			var worn: float = 1.0 + 0.1 * noise.get_noise_3d(u, y, deep)
			row.append(Vector3(u * half * worn, y, deep * half * worn - cut * 0.06))
			var shade: float = 0.22 * (1.0 - up) + cut * 0.55 + 0.07 * noise.get_noise_3d(u, y, deep)
			paint.append(Color(tint.lightened(0.12 * up).darkened(maxf(0.0, shade)), 0.0))
		row[-1] = row[0]
		paint[-1] = paint[0]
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
	var lens: ArrayMesh = RoundKit.made("umbra_ring_lens", func(k: RoundKit) -> void:
		k.lathe([Vector2(0, -0.07), Vector2(0.047, -0.052), Vector2(0.058, -0.012),
			Vector2(0.041, 0.047), Vector2(0, 0.07)], [Color.WHITE], Vector3.ZERO, Vector3.ZERO, 8))
	for k: int in RING_LAMPS:
		var angle: float = TAU * (k + 0.5) / RING_LAMPS
		var lamp := MeshInstance3D.new()
		lamp.name = "RingLamp%d" % k
		lamp.mesh = lens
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
	RoundKit.node(rover, "Shape", "umbra_stone_%d_rover" % post, UmbraLedgeArt.rover.bind(rover, _drop_at(rover.position)))
	ClaimPatch.solid(rover, UmbraCamp.ROVER_BODY)


func _build_shelf() -> void:
	var shelf: Node3D = _part("Shelf", _cell(UmbraStone.SHELF) + SHELF_BACK)
	RoundKit.node(shelf, "Shape", "umbra_stone_%d_shelf" % post, UmbraLedgeArt.shelf.bind(_drop_at(shelf.position)))
	_meter = RoundKit.node(shelf, "Meter", "umbra_stone_%d_meter" % post, UmbraLedgeArt.post_meter)
	ClaimPatch.solid(shelf, Vector3(0.5, 1.2, 0.3))
	click = _scene._click(_cell(UmbraStone.SHELF), "", _press, "umbra:meter", true)


func _build_card() -> void:
	var stand: Node3D = _part("SunCard", _cell(UmbraStone.CARD) + CARD_BACK)
	RoundKit.node(stand, "Shape", "umbra_stone_%d_card" % post, UmbraLedgeArt.card.bind(stand, _drop_at(stand.position)))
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
