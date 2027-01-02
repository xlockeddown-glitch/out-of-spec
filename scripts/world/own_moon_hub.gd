class_name OwnMoonHub
extends PhobosHub
## The farm's own moon, landed on (OwnMoon, part 2): a rock so small that all of it is in the picture, black
## sky behind it and Mars filling a corner. The shuttle takes up a good part of it. The first one there plants
## the flag, and from then on a plaque says who came on the first landing. Every time there is a pebble to kick,
## which goes round the moon and comes back, and a mouse whose hops can be timed (MoonMouse).
##
## Booking (GameState.book_own_moon), the way home, the trip's end and a guest following the host are as on the
## other moons (PhobosHub). The little dents in the dust use the same daily book as the other moons.

## Where things stand (x, z); the ground says how high. Part 3's four are only level ground so far.
const FLAG_AT := Vector2(2.8, -0.6)
const SHELF_AT := Vector2(-0.2, 1.0)
const PEBBLE_AT := Vector2(6.9, -0.6)
const MOUSE_AT := Vector2(0.8, 5.0)
const ARRIVE_FLAT := Vector2(-4.0, 3.9)
## The flag and the pebble are used from close by: the usual reach is half of this moon.
const NEAR_M: float = 3.2
## The picture: how much of the world it shows, how much of a walker's way it goes along with, and where its
## middle is while they stand in the middle. Any wider, and a friend's name is too small at 720 lines.
const VIEW_M: float = 26.5
const FOLLOW: float = 0.42
const LOOK_AT := Vector3(0.0, 2.2, 0.0)
const SLOPE_DEG: float = 52.0
const SNAP_M: float = 0.35
## The sky behind it, in the camera's own directions: right, up and behind, m.
const MARS_AT := Vector3(16.0, 13.0, -70.0)
const MARS_M: float = 11.5
const MARS_GLOW: float = 0.12
const STARS: int = 170
const STAR_FIELD := Vector2(46.0, 30.0)
const STAR_BACK_M: float = 96.0
const STONES: int = 34
const SUN_DEG := Vector3(-40.0, -12.0, 0.0)

var flag: OwnMoonFlag
var flag_click: Clickable
var pebble: OwnMoonPebble
var pebble_click: Clickable
var mouse: MoonMouse
var seesaw: MoonSeesaw
var _flag_sign: Label3D
var _rock: String = ""
var _places: Dictionary[String, Vector3] = {}
var _stone_spots: Array[Vector2] = []


## Shows the moon whole: it goes only part of the way with whoever walks on it.
class Eye extends IsoCamera:
	## While the mouse is played with: how far it has gone over to `spot`, 0 to 1.
	var close: float = 0.0
	var spot: Vector3 = Vector3.ZERO

	func _desired_position() -> Vector3:
		var middle := LOOK_AT + (target.global_position - LOOK_AT) * FOLLOW
		return middle.lerp(spot, close) + global_transform.basis.z * distance_m


func _moon() -> String:
	return Shuttle.OWN


func _title() -> String:
	return str(GameState.own_moon.get("name", ""))


func _spots() -> Dictionary[String, Vector3]:
	if _places.is_empty():
		_rock = str(GameState.own_moon.get("rock", OwnMoon.rocks()[0]))
		_places = { "Flag": OwnMoonGround.on(_rock, FLAG_AT), "Pebble": OwnMoonGround.on(_rock, PEBBLE_AT), "Mouse": OwnMoonGround.on(_rock, MOUSE_AT),
			"Arrive": OwnMoonGround.on(_rock, ARRIVE_FLAT) }
		for spot: String in OwnMoonGround.LEVELS:
			_places[spot] = OwnMoonGround.on(_rock, OwnMoonGround.LEVELS[spot][0])
	return _places


# --- Build ----------------------------------------------------------------------

func _prop_family() -> StringName:
	return &""


func _prop_hub() -> StringName:
	return &"own_moon"


func _build_world() -> void:
	var spots: Dictionary[String, Vector3] = _spots()
	_build_sky()
	add_child(OwnMoonGround.body(_rock))
	var ground := MeshInstance3D.new()
	ground.name = "Rock"
	ground.mesh = OwnMoonGround.mesh(_rock)
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = 0.95
	ground.material_override = skin
	add_child(ground)
	_build_stones()
	shuttle = ShuttleModel.add(self, spots["Ship"], MoonLook.PHOBOS_HULL, MoonLook.PHOBOS_WING)
	shuttle.dust_col = OwnMoonModel.LOOKS.get(_rock, OwnMoonModel.LOOKS["snowball"])["ground"]
	console_click = _make_console()
	console_click.clicked.connect(_on_console)
	_build_flag()
	_build_pebble()
	finds = DustDents.new(self)
	finds.settle(false)
	finds.scatter()
	GameState.own_moon_changed.connect(_refresh_flag.bind(false))
	_refresh_flag(true)


func _build_sky() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = MoonLook.PHOBOS_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = MoonLook.PHOBOS_AMBIENT
	env.ambient_light_energy = 0.55
	var world_env := WorldEnvironment.new()
	world_env.name = "Sky"
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = SUN_DEG
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	# The camera only ever looks one way, so the sky hangs in its directions.
	var eye := IsoCamera.new()
	var sky := Node3D.new()
	sky.name = "Heavens"
	sky.rotation_degrees = Vector3(eye.pitch_deg, eye.yaw_deg, 0.0)
	eye.free()
	add_child(sky)
	MoonLook.add_mars_horizon_glow(sky, MARS_AT, MARS_M, MoonLook.MARS_GLOW_PHOBOS, MARS_GLOW)
	MoonLook.add_mars(sky, MARS_AT, MARS_M, MoonLook.PHOBOS_MARS)
	for part: Node in sky.find_children("*", "MeshInstance3D", true, false):
		var round_one: Mesh = (part as MeshInstance3D).mesh
		if round_one is SphereMesh or round_one is CylinderMesh:  # so near, its corners would show
			round_one.set(&"radial_segments", 72)
			round_one.set(&"rings", 36 if round_one is SphereMesh else 1)
		if round_one is CylinderMesh and (round_one as CylinderMesh).top_radius > MARS_M:
			(part as MeshInstance3D).mesh = _belt()  # the band's lids would show at the limb
			(part as MeshInstance3D).position = Vector3.ZERO
	var rng := RandomNumberGenerator.new()
	rng.seed = 6303
	for color: Color in [MoonLook.STAR_WHITE, MoonLook.STAR_WARM, MoonLook.STAR_COOL]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = TunnelLook.box(Vector3.ONE)
		@warning_ignore("integer_division")
		many.instance_count = STARS / 3
		for i: int in many.instance_count:
			var at := Vector3(rng.randf_range(-STAR_FIELD.x, STAR_FIELD.x), rng.randf_range(-STAR_FIELD.y, STAR_FIELD.y), -STAR_BACK_M)
			many.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.06, 0.2)), at))
		var stars := MultiMeshInstance3D.new()
		stars.name = "Stars"
		stars.multimesh = many
		stars.material_override = MoonLook.unshaded_mat(color)
		stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sky.add_child(stars)


## Loose stones of the moon's own kind, off everything that is used or built on. They stop nobody.
func _build_stones() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 71 + OwnMoon.rocks().find(_rock)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = OwnMoonModel.rock_mesh(_rock)
	var put: Array[Transform3D] = []
	while put.size() < STONES:
		var at: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU)) * 17.0 * sqrt(rng.randf())
		if OwnMoonGround.out_at(_rock, at) > 0.93 or not _is_free(at):
			continue
		var wide: float = rng.randf_range(0.18, 0.55) if at.length() < OwnMoonGround.WALK_M else rng.randf_range(0.6, 1.5)
		var turned := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU).scaled(Vector3.ONE * wide * 0.5)
		put.append(Transform3D(turned, OwnMoonGround.on(_rock, at) + Vector3.UP * wide * 0.12))
		_stone_spots.append(at)
	many.instance_count = put.size()
	for i: int in put.size():
		many.set_instance_transform(i, put[i])
	var stones := MultiMeshInstance3D.new()
	stones.name = "Stones"
	stones.multimesh = many
	stones.material_override = OwnMoonModel.rock(_rock, 1.0).material_override
	add_child(stones)


## The height of the ground under a place.
func ground_y(at: Vector3) -> float:
	return OwnMoonGround.height(_rock, Vector2(at.x, at.z))


## Keep the rock scatter and all four possible visitor sites the same on every day.
class DustDents extends MoonFindField:
	var moon: OwnMoonHub

	func _init(in_hub: OwnMoonHub) -> void:
		super(in_hub, Shuttle.OWN, OwnMoonGround.on(in_hub._rock, SHELF_AT))
		moon = in_hub

	func _columns() -> int:
		return 5

	func _build_rack() -> void:
		Art.piece(_rack, "Frame", Art.dust_shelf)

	func _home(at: Vector2) -> Vector3:
		return OwnMoonGround.on(moon._rock, at)

	func _field_m() -> float:
		return OwnMoonGround.WALK_M - 1.0

	func free_ground() -> Callable:
		var visitors := FarTalks.cells(place)
		var ship: Vector2 = OwnMoonGround.LEVELS["Ship"][0]
		return func(at: Vector2) -> bool:
			if at.length() > _field_m() or not OwnMoonHub._is_free(at) or at.distance_to(SHELF_AT) < RACK_REACH_M + 0.6:
				return false
			if at.distance_to(MOUSE_AT) < ANIMAL_M or at.distance_to(PEBBLE_AT) < NEAR_M + 0.5:
				return false
			# Leave the cockpit clear and keep out of sight lines through the shuttle and flag.
			var off := at - ship
			if off.length() < 7.0 or (off.dot(OwnMoonGround.AWAY) > 0.0 and absf(off.dot(OwnMoonGround.RIGHT)) < 6.4):
				return false
			var behind := (at - FLAG_AT).dot(OwnMoonGround.AWAY)
			var across := (at - FLAG_AT).dot(OwnMoonGround.RIGHT)
			if behind > 0.0 and behind < 7.0 and across > -0.7 and across < OwnMoonFlag.cloth_size().x + 0.7:
				return false
			return not visitors.any(func(p: Vector2) -> bool: return at.distance_to(p) < VISITOR_M) \
					and not moon._stone_spots.any(func(p: Vector2) -> bool: return at.distance_to(p) < 1.1)

	func _cover(parent: Node3D, _index: int) -> Node3D:
		return Art.piece(parent, "Dent", Art.dust_dent)

	func _height() -> float:
		return 0.2

	func _clear() -> bool:
		return true

	func _float() -> void:
		pass # The dents stay put between deals.

	func lay_out() -> void:
		super()
		for lump: Lump in lumps:
			if lump.gone:
				continue
			lump.root.position = lump.home
			lump.body.transform = Transform3D.IDENTITY
			# Follow the local slope, including the sides of the moon's larger hollows.
			var p := lump.home
			var dx := moon.ground_y(p + Vector3.RIGHT * 0.5) - moon.ground_y(p - Vector3.RIGHT * 0.5)
			var dz := moon.ground_y(p + Vector3.BACK * 0.5) - moon.ground_y(p - Vector3.BACK * 0.5)
			lump.dust.quaternion = Quaternion(Vector3.UP, Vector3(-dx, 1, -dz).normalized())
			lump.shadow.quaternion = lump.dust.quaternion
			lump.dust.scale = Vector3.ONE
			lump.find.position = Vector3.UP * _height()
			lump.find.rotation.y = Art.FRONT_TURN
			lump.find.scale = Vector3.ONE * 0.38

	func _show(lump: Lump, delta: float) -> void:
		var was := lump.show_s
		lump.show_s += delta
		var now := lump.show_s
		var calm := GameSettings.reduced_effects()
		if now < NUDGE_S:
			if not calm:
				lump.dust.scale = Vector3.ONE * (1.0 - 0.45 * now / NUDGE_S)
			return
		if was < NUDGE_S:
			lump.dust.visible = false
			Art.puff(self, lump.home + Vector3.UP * _height())
			moon._thump()
			hub._toast(lump.line)
		var hop := 1.0 if calm else MoonAnimal.beat(now, NUDGE_S, NUDGE_S + MoonGravity.hop_s(place))
		var over := hub.walker.global_position + Vector3.UP * OVER_M
		lump.body.global_position = lump.home.lerp(over, hop) + Vector3.UP * (4.0 * hop * (1.0 - hop))
		lump.find.position.y = _height() * (1.0 - hop)
		lump.find.scale = Vector3.ONE * lerpf(0.38, 1.0, hop)
		if hop >= 1.0:
			lump.find.rotation.y = 0.0
			_hold(lump, now)


static func _is_free(at: Vector2) -> bool:
	for spot: String in OwnMoonGround.LEVELS:
		if at.distance_to(OwnMoonGround.LEVELS[spot][0]) < float(OwnMoonGround.LEVELS[spot][1]) + 1.6:
			return false
	return at.distance_to(FLAG_AT) > 3.4 and at.distance_to(PEBBLE_AT) > 2.0 and at.distance_to(ARRIVE_FLAT) > 2.0 \
			and at.distance_to(MOUSE_AT) > 2.2


## Mars' dark band as a strip of a ball a hair bigger than Mars, so its edges lie on the ground there.
static func _belt() -> ArrayMesh:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var on := func(turn: int, up: int) -> Vector3:
		return Vector3(0.0, 0.0, MARS_M * 1.004).rotated(Vector3.RIGHT, deg_to_rad(10.0 - 3.5 * up)).rotated(Vector3.UP, TAU * turn / 72.0)
	for turn: int in 72:
		for up: int in 4:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				strip.add_vertex(on.call(turn + corner.x, up + corner.y))
	return strip.commit()


func _build_flag() -> void:
	flag = OwnMoonFlag.new()
	flag.position = _spots()["Flag"]
	add_child(flag)
	_flag_sign = _label(OwnMoon.line("flag_sign"), _spots()["Flag"] + Vector3.UP * 1.5)
	add_child(_flag_sign)
	flag_click = _clickable(Clickable.new(), _spots()["Flag"] + Vector3.UP * 0.7, Vector3(2.4, 1.6, 2.4), OwnMoon.line("flag_hint"),
		OwnMoon.line("flag_verb"), func() -> bool: return not _busy and _by("Flag"))
	flag_click.name = "FlagClick"
	flag_click.clicked.connect(_on_flag)


func _build_pebble() -> void:
	pebble = OwnMoonPebble.make(_rock, _spots()["Pebble"])
	pebble.came_back.connect(_on_pebble_back)
	add_child(pebble)
	pebble_click = _clickable(Clickable.new(), _spots()["Pebble"] + Vector3.UP * 0.4, Vector3(1.3, 1.1, 1.3), OwnMoon.line("pebble_hint"),
		OwnMoon.line("pebble_verb"), func() -> bool: return not pebble.is_away() and _by("Pebble"))
	pebble_click.name = "PebbleClick"
	pebble_click.clicked.connect(_on_pebble)


func _new_camera() -> IsoCamera:
	return Eye.new()


func _build_walker() -> void:
	super()
	walker.edge_m = OwnMoonGround.WALK_M
	walker.floor_max_angle = deg_to_rad(SLOPE_DEG)
	walker.floor_snap_length = SNAP_M
	walker.position = _spots()["Arrive"] + Vector3.UP * 0.05
	camera.ortho_size_m = VIEW_M
	camera.size = VIEW_M
	camera.global_position = camera._desired_position()


## The words at the bottom lie over bright ground here, so they get a dark edge.
func _build_hud() -> void:
	super()
	for words: Label in [_clock, _hint]:
		words.add_theme_constant_override(&"outline_size", 6)
		words.add_theme_color_override(&"font_outline_color", ScopeTheme.SHADOW)
	mouse = MoonMouse.new(self, "moon_mouse", _spots()["Mouse"])
	mouse.settle(Vector3(1.5, 1.7, 1.5))
	seesaw = MoonSeesaw.add(self, _spots()["Seesaw"])


func _nearby_pick() -> Clickable:
	var pick := seesaw.pick() if seesaw != null else null
	if pick == null and mouse != null:
		pick = mouse.pick()
	return pick if pick != null else super()


func _playing_animal() -> MoonAnimal:
	return mouse if mouse != null and mouse.is_playing() else super()


## The ground has no inside to be in: whoever a slow frame or a friend's landing put under it is on it again.
func _physics_process(_delta: float) -> void:
	var at: Vector3 = walker.global_position
	var ground: float = OwnMoonGround.height(_rock, Vector2(at.x, at.z))
	if at.y < ground - 0.5:
		walker.global_position.y = ground + 0.05
		walker.velocity = Vector3.ZERO


# --- Use ------------------------------------------------------------------------

func _by(part_name: String) -> bool:
	return distance_to(part_name) <= NEAR_M


## The flag as the record has it. `now` is for a moon just opened: only a flag planted while one looks on
## goes up in front of them.
func _refresh_flag(now: bool) -> void:
	var first: Dictionary = OwnMoon.first_landing(GameState.own_moon)
	var up: bool = not first.is_empty()
	flag.refresh(int(first.get("day", 0)), now)
	_flag_sign.visible = not up
	flag_click.verb = VERB_READ if up else OwnMoon.line("flag_verb")
	flag_click.hint = OwnMoon.line("plaque_hint" if up else "flag_hint")
	if up and not now:
		_thump()


func _on_flag() -> void:
	if _busy or _leaving:
		return
	if not _by("Flag"):
		_toast(Shuttle.text("hub_too_far"))
		return
	if not OwnMoon.first_landing(GameState.own_moon).is_empty():
		_toast(OwnMoon.plaque_text(GameState.own_moon))
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"plant_moon_flag")
	_busy = false
	if is_inside_tree() and problem != "":
		_toast(problem)


func _on_pebble() -> void:
	if _leaving or pebble.is_away():
		return
	if not _by("Pebble"):
		_toast(OwnMoon.line("pebble_far"))
		return
	var way: Vector3 = pebble.global_position - walker.global_position
	if Vector2(way.x, way.z).length() < 0.25:
		way = -walker.global_basis.z
	if pebble.kick(way):
		pebble_click.enabled = false
		_thump()


func _on_pebble_back(seconds: float) -> void:
	pebble_click.enabled = true
	_thump()
	var said: Array = DataManager.get_value(OwnMoon.TABLE, "pebble", [])
	if not said.is_empty():
		_toast(PlayerText.clean(str(said[(pebble.rounds - 1) % said.size()])) % SP811.number(seconds, 1))


## No air to carry it: it is heard through one's boots.
func _thump() -> void:
	var sounds := get_node_or_null(^"PlaceSounds") as PlaceSounds
	if sounds != null:
		sounds.ask(&"thump")
