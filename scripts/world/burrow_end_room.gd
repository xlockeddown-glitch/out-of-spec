class_name BurrowEndRoom
extends Node3D
## What stands in Burrow End (slice 510): a red-lit porch behind an airlock, six beds of soil behind
## knee-high glass, then Taddy Marrow's bench, cards, stove and chairs, one named
## node for each thing. Positions, sizes and colours are [PLACEHOLDER].
## Young ones who have moved in (slice 512) are drawn in their bay, and "Watch" brings the camera down.

const PLASTER := Color("#8a6a52")
const FRAME := Color("#d9d0ba")
const SOIL := Color("#3f2a20")
const WOOD := Color("#935435")
const CREAM := Color("#fff0ce")
const IRON := Color("#3b3d42")
const CLAY := Color("#b5694a")
const DARK := Color("#2a1e1c")
const CLOTH: Array[Color] = [Color("#8f6f62"), Color("#7f9b86")]  # One chair is worn. The other looks new.
const RED := Color("#ff4a34")
const WARM := Color("#ffbf7a")
const ROOM := Vector2(26.0, 14.0)  # The floor, m.
const WALL_M: float = 3.2
const RIM_M: float = 0.2
const BACK_Z: float = -ROOM.y * 0.5
const LEFT_X: float = -ROOM.x * 0.5
const AIRLOCK_X: float = -6.0
const AIRLOCK_M: float = 2.2
## The beds: where along the walk, how far to each side of it, and how big.
const BAY_X: Array[float] = [-3.0, 1.0, 5.0]
const BAY_Z: float = 5.0
const BAY_M: float = 4.0
const SOIL_M: float = 0.6  # Deep. A little stands over the floor.
const SOIL_TOP_M: float = 0.3
const GLASS_M: float = 0.55
const EMBER := Color("#ff8a3c")
const LAMPLIGHT := Color("#ffdcae")
const STOVE_LIGHT: float = 2.2
const BENCH_LIGHT: float = 3.0

const GROUP: StringName = &"burrow_end_room"
## The young in the bays (slice 512, BurrowHomes), across. Larger than life, as in the dome.
const YOUNG_M: float = 0.4
const WATCH_M: float = 7.0
const TURN_SPEED: float = 5.0  # Radians a second.
const SILK := Color("#ede4d5")
## Where each of a group sits round the starter burrow before the walk: in a ring, none touching, the
## shared door in sight between them.
const TOGETHER: Array[Vector2] = [Vector2(0.0, 0.52), Vector2(0.0, -0.52), Vector2(0.45, 0.26),
	Vector2(-0.45, -0.26), Vector2(0.45, -0.26), Vector2(-0.45, 0.26)]

var _scene: WalkAreaScene
## One group per kind. Remember the last pose to leave resting spiders alone.
var _homes: Dictionary[String, Dictionary] = {}
var _watched: String = ""
var _watched_walk: bool = false
## The camera's target, smoothing, height and offset from before "Watch".
var _camera_was: Array = []


func build(scene: WalkAreaScene) -> void:
	name = "BurrowEndRoom"
	_scene = scene
	add_to_group(GROUP)
	# The whole room fits. Keep it still as the player walks.
	if is_instance_valid(scene.camera):
		scene.camera.target = self
		scene.camera.follow_smoothing = 0.0
		scene.camera.v_offset = 1.4
		scene.camera.show_height(22.0)
	_walls()
	_porch()
	_red_lamp()
	for i: int in BAY_X.size() * 2:
		_bay(i)
	show_beds()
	GameState.burrow_end_changed.connect(show_beds)
	_put(self, "bench", "Bench", _spot("bench") + Vector3(2.0, 0, 0))
	# Framed cards in two rows. The one in the middle, bigger than the rest, is the player's.
	_put(self, "cards", "Cards", Vector3(_spot("cards").x, 1.8, BACK_Z + 0.06))
	_put(self, "stove", "Stove", _spot("stove") + Vector3(0, 0, 2.0))
	# Turn the cushions toward the bays. Their model faces +Z, already turned 0.95 rad.
	for id: String in ["chair1", "chair2"]:
		var chair := _put(self, id, "Chair1" if id == "chair1" else "Chair2", scene.area.cell_to_world(BurrowVisits.PLACES[id]))
		chair.rotation.y = BurrowEndVisit.CHAIR_TURN + PI - 0.95
		_footstool(id)
	for x: float in [0.0, 9.0]:
		_light(self, Vector3(x, 2.8, 0), WARM, 0.9 if x == 0.0 else 1.5, 9.0)
	# Two small lights for the keeper's end. They end short of the beds, where only red light is kind.
	_light(self, _spot("stove") + Vector3(-0.75, 0.85, 2.35), EMBER, STOVE_LIGHT, 4.5, "StoveLight")
	_light(self, _spot("bench") + Vector3(1.4, 2.2, -2.6), LAMPLIGHT, BENCH_LIGHT, 5.5, "BenchLight")


## Short legs reach straight out over these cushions, so nobody's feet hang in the air.
func _footstool(id: String) -> void:
	var stool := _named("Footstool" + id.right(1), _scene.area.cell_to_world(BurrowVisits.PLACES[id]))
	stool.rotation.y = BurrowEndVisit.CHAIR_TURN
	BurrowEndArt.footstool(stool, id)


func _spot(station: String) -> Vector3:
	return _scene.area.cell_to_world(BurrowEnd.CELLS[station])


## What the key does at `station`.
static func hint(station: String) -> String:
	var key: String = "stations/" + station
	if station == "chairs" and BurrowVisits.lin(GameState) == "chair2":
		key = "visit/sit"
	return "[%s] %s" % [Controls.prompt(&"interact"), BurrowCase.line(key)]


# --- Small parts -----------------------------------------------------------------------

func _named(node_name: String, at: Vector3 = Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	add_child(node)
	return node


func _box(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(tint))
	parent.add_child(part)
	return part


func _put(parent: Node3D, prop_id: String, node_name: String, at: Vector3 = Vector3.ZERO) -> BurrowEndProps:
	var prop: BurrowEndProps = BurrowEndProps.make(prop_id)
	prop.name = node_name
	prop.position = at
	parent.add_child(prop)
	return prop


func _light(parent: Node3D, at: Vector3, tint: Color, energy: float, reach: float, title: String = "") -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	if title != "":
		light.name = title
		light.omni_attenuation = 0.6  # Even, and no hot spot under it.
	parent.add_child(light)


func _words(parent: Node3D, text: String, at: Vector3, pixel: float, width_m: float) -> void:
	var label := Label3D.new()
	label.text = PlayerText.glue(text)
	label.font_size = 64
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = CREAM
	label.width = width_m / pixel
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = at
	parent.add_child(label)


# --- The room ----------------------------------------------------------------------------

func _walls() -> void:
	_box(self, Vector3(0, -0.21, 0), Vector3(ROOM.x + 0.4, 0.32, ROOM.y + 0.4), DARK)
	_box(self, Vector3(0, WALL_M * 0.5, BACK_Z - 0.1), Vector3(ROOM.x + 0.4, WALL_M, 0.2), PLASTER)
	_box(self, Vector3(LEFT_X - 0.1, WALL_M * 0.5, 0), Vector3(0.2, WALL_M, ROOM.y), PLASTER)
	_box(self, Vector3(0, RIM_M * 0.5, -BACK_Z + 0.1), Vector3(ROOM.x + 0.4, RIM_M, 0.2), PLASTER)
	_box(self, Vector3(-LEFT_X + 0.1, RIM_M * 0.5, 0), Vector3(0.2, RIM_M, ROOM.y), PLASTER)
	_put(self, "shell", "Shell")  # Ribs and panes on the walls, and the middle walk.


## The way in, the sign over it, and the airlock: glass, so the porch can be seen from the room.
func _porch() -> void:
	var porch: BurrowEndProps = _put(self, "porch", "Porch")
	_words(porch, BurrowCase.line("says/sign"), Vector3(_spot("sign").x - 0.28, 1.7, BACK_Z + 0.12), 0.004, 3.5)
	_back_door()


## The round door to Taddy's back room, where he keeps his gauges (slice 1200). It never opens in
## here: LabVisitUI shows what is behind it.
func _back_door() -> void:
	var root: Node3D = _named("BackDoor", Vector3(_spot("back_room").x + 0.4, 0, BACK_Z + 0.1))
	root.scale = Vector3.ONE * 0.9
	RoundKit.node(root, "Door", "burrow back door", func(kit: RoundKit) -> void:
		kit.can(0.84, 0.84, 0.1, WOOD.darkened(0.45), Vector3(0, 0.92, 0), Vector3(90, 0, 0), 28)
		kit.ring(0.82, 0.1, FRAME, Vector3(0, 0.92, 0.08), Vector3(90, 0, 0), 28)
		kit.can(0.74, 0.74, 0.1, Color("#5f8f7c"), Vector3(0, 0.92, 0.04), Vector3(90, 0, 0), 28)
		for x: float in [-0.25, 0.25]:
			kit.rod(Vector3(x, 0.28, 0.14), Vector3(x, 1.56, 0.14), 0.012, Color("#456b5e"))
		kit.can(0.2, 0.2, 0.06, WARM, Vector3(0, 1.22, 0.12), Vector3(90, 0, 0), 18, -1.0, RoundKit.GLOW)
		kit.ring(0.2, 0.035, FRAME, Vector3(0, 1.22, 0.17), Vector3(90, 0, 0), 18)
		kit.ball(Vector3(0.13, 0.13, 0.13), Color("#e0b352"), Vector3(0.48, 0.9, 0.2))
		kit.box(Vector3(1.2, 0.08, 0.5), CLAY, Vector3(0, 0.02, 0.28)))
	add_child(TunnelLook.label(BurrowCase.line("says/back_room_sign"), root.position + Vector3(0, 2.0, 0.1), CREAM))


func _red_lamp() -> void:
	var lamp: Node3D = _named("RedLamp", Vector3(-10.0, 2.6, 0))
	for z: float in [-3.0, 3.0]:
		_put(lamp, "red_lamp", "Lamp", Vector3(0, 0, z))
		_light(lamp, Vector3(0, 0, z), RED, 1.0, 6.0)


## Beds 1 to 3 lie north of the walk from west to east, and 4 to 6 south of it.
func _bay(i: int) -> void:
	var side: float = -1.0 if i < BAY_X.size() else 1.0
	var bay: Node3D = _named("Bay%d" % (i + 1), Vector3(BAY_X[i % BAY_X.size()], 0, side * BAY_Z))
	# The plain block only says where the soil is and is never drawn. What is seen is the uneven bed.
	var soil: MeshInstance3D = _box(bay, Vector3(0, SOIL_TOP_M - SOIL_M * 0.5, 0), Vector3(BAY_M - 0.2, SOIL_M, BAY_M - 0.2), SOIL)
	soil.name = "Soil"
	soil.visible = false
	MoonProps.place(bay, "Mound", DeepFittings.soil(), Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# One frame, used six times. It is turned so that its front is at the walk.
	_put(bay, "bay", "Glass").rotation.y = 0.0 if side > 0.0 else PI
	# A tried bed shows turned earth. A right one has the burrow's mouth and its name on a tag.
	var dug := Node3D.new()
	dug.name = "Dug"
	bay.add_child(dug)
	MoonProps.place(dug, "Burrow", DeepFittings.dug(), Vector3(BurrowHomes.START.x, SOIL_TOP_M, BurrowHomes.START.y))
	var tag := Node3D.new()
	tag.name = "Tag"
	# Keep the post and its shadow off the line in both rows of beds.
	tag.position = Vector3(-0.95, SOIL_TOP_M, -1.85)
	bay.add_child(tag)
	MoonProps.place(tag, "Post", DeepFittings.post(WOOD), Vector3.ZERO)
	# At the back edge and low: behind the young, and a person on the walk still shows over it.
	var board := Node3D.new()
	board.name = "Board"
	board.position = Vector3(0.65, 0.59, 0.05)
	board.rotation_degrees.x = -15.0
	tag.add_child(board)
	MoonProps.place(board, "Plate", DeepFittings.board(Vector2(3.0, 1.06), WOOD.darkened(0.35), WOOD.lightened(0.3)), Vector3.ZERO)
	_words(board, Substrates.species_name(BurrowSoil.KINDS[i]), Vector3(0, 0, 0.05), 0.0064, 2.9)
	(board.get_child(-1) as Label3D).line_spacing = -20.0  # Two lines on a low board.


## Each bay as its bed stands: bare soil, tried, or right.
func show_beds() -> void:
	var bays: Dictionary = GameState.burrow_end_state["bays"]
	for i: int in BurrowSoil.KINDS.size():
		var bay: Node = get_node("Bay%d" % (i + 1))
		var kind: String = BurrowSoil.KINDS[i]
		# The silk door replaces the temporary dug patch.
		(bay.get_node("Dug") as Node3D).visible = bays.has(kind) and not GameState.burrow_end_state["homes"].has(kind)
		(bay.get_node("Tag") as Node3D).visible = bays.has(kind) and BurrowSoil.is_right(GameState, kind)
	_update_homes()


# --- Who lives in the bays -------------------------------------------------------------------

## Builds a bay's young when its home changes, and otherwise only moves them.
func _update_homes() -> void:
	var homes: Dictionary = GameState.burrow_end_state["homes"]
	for kind: String in BurrowSoil.KINDS:
		var count: int = homes[kind]["count"] if homes.has(kind) else 0
		var built: Dictionary = _homes.get(kind, {})
		if built.get("count", 0) != count:
			if not built.is_empty():
				built["group"].free()
				_homes.erase(kind)
			if count > 0:
				built = _build_home(kind, count, homes[kind]["walk"])
		if count == 0:
			continue
		var began: bool = built["walk"] < 0.0 and homes[kind]["walk"] >= 0.0
		built["walk"] = homes[kind]["walk"]
		_pose(kind, built, homes[kind])
		if began and _walking(kind):
			_walk_began(kind)


func _build_home(kind: String, count: int, walk: float) -> Dictionary:
	var group := Node3D.new()
	group.name = "Home"
	get_node("Bay%d" % (BurrowSoil.KINDS.find(kind) + 1)).add_child(group)
	var collars: Array[Node3D] = [_collar(group, "Door", BurrowHomes.START, 0.24)]
	var veils: Array[MeshInstance3D] = []
	for mouth: Vector2 in BurrowHomes.mouths(count):
		var collar: Node3D = _collar(group, "Mouth%d" % collars.size(), mouth, 0.13)
		collars.append(collar)
		var veil: MeshInstance3D = TunnelLook.part(TunnelLook.cylinder(0.09, 0.01), Vector3.UP * 0.01, TunnelLook.flat_mat(SILK))
		veil.name = "Veil"
		collar.add_child(veil)
		veils.append(veil)
	# A strand per leg of the shared route. Its length follows the leader.
	var silk: Array[MeshInstance3D] = []
	var last: Vector2 = BurrowHomes.START
	for index: int in count:
		var step: Vector2 = BurrowHomes.PATH[index] - last
		var strand: MeshInstance3D = _box(group, Vector3.ZERO, Vector3(0.012, 0.004, 1.0), SILK)
		strand.rotation.y = atan2(step.x, step.y)
		silk.append(strand)
		last = BurrowHomes.PATH[index]
	var spiders: Array[Node3D] = []
	var lifts: Array[float] = []
	for index: int in count:
		var spider: Node3D = PairingTank.spider(kind, PlushLooks.Form.YOUNG)
		group.add_child(spider)
		spider.name = "Young%d" % (index + 1)
		lifts.append(_size_young(spider))
		spiders.append(spider)
	_homes[kind] = { "count": count, "group": group, "spiders": spiders, "lifts": lifts, "collars": collars,
		"silk": silk, "veils": veils, "day": 0, "walk": walk, "progress": -2.0, "out": false }
	return _homes[kind]


## A ring of silk round a small dark mouth.
func _collar(parent: Node3D, node_name: String, at: Vector2, radius: float) -> Node3D:
	var collar := Node3D.new()
	collar.name = node_name
	collar.position = Vector3(at.x, SOIL_TOP_M + 0.015, at.y)
	parent.add_child(collar)
	var ring := TorusMesh.new()
	ring.inner_radius = radius * 0.65
	ring.outer_radius = radius
	collar.add_child(TunnelLook.part(ring, Vector3.ZERO, TunnelLook.flat_mat(SILK)))
	collar.add_child(TunnelLook.part(TunnelLook.cylinder(radius * 0.65, 0.01), Vector3.ZERO, TunnelLook.flat_mat(DARK)))
	return collar


static func _lay_silk(silk: Array[MeshInstance3D], progress: float) -> void:
	var left: float = progress * BurrowHomes.line_length(silk.size()) if progress < 1.0 else 0.0
	var start: Vector2 = BurrowHomes.START
	for i: int in silk.size():
		var strand: MeshInstance3D = silk[i]
		strand.visible = left > 0.0
		if not strand.visible:
			continue
		var end: Vector2 = start.move_toward(BurrowHomes.PATH[i], left)
		var middle: Vector2 = (start + end) * 0.5
		strand.position = Vector3(middle.x, SOIL_TOP_M + 0.005, middle.y)
		strand.scale.z = maxf(0.001, start.distance_to(end))
		left -= start.distance_to(BurrowHomes.PATH[i])
		start = end


## Makes her YOUNG_M across, whatever units her look is built in. Returns how high to stand her so that
## her feet are on the soil.
static func _size_young(spider: Node3D) -> float:
	var back: Transform3D = spider.global_transform.affine_inverse()
	var whole := AABB()
	for part: Node in spider.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh.mesh != null and mesh.visible:
			var own: AABB = back * mesh.global_transform * mesh.get_aabb()
			whole = own if whole.size == Vector3.ZERO else whole.merge(own)
	var across: float = maxf(whole.size.x, whole.size.z)
	if across <= 0.0:
		return 0.0
	spider.scale = Vector3.ONE * (YOUNG_M / across)
	return -whole.position.y * YOUNG_M / across


## Where each is and whether she is in sight: together at the starter burrow, on the line, or at her
## own door. By day those at rest are inside. Only the ones stepping along the line run _process.
func _pose(kind: String, built: Dictionary, home: Dictionary) -> void:
	var gone: float = BurrowHomes.progress(home)
	var walking: bool = gone >= 0.0 and gone < 1.0
	# A line that is under way when the light comes still finishes.
	var out: bool = walking or SpiderHabits.part_now(kind) != SpiderHabits.Part.DAY
	var day: int = GameClock.get_day_index()
	if not walking and built["progress"] == gone and built["out"] == out and built["day"] == day:
		return
	built["progress"] = gone
	built["out"] = out
	built["day"] = day
	_lay_silk(built["silk"], gone if out else -1.0)
	var count: int = built["count"]
	var collars: Array[Node3D] = built["collars"]
	collars[0].visible = gone < 1.0
	for index: int in count:
		var spider: Node3D = built["spiders"][index]
		var at: Vector2 = BurrowHomes.START + TOGETHER[index]
		var heading: float = atan2(TOGETHER[index].x, TOGETHER[index].y)
		var shown: bool = out
		var stepping: bool = false
		var arrived: bool = false
		if gone >= 0.0:
			var step: Dictionary = BurrowHomes.walk_at(index, count, gone)
			at = step["position"]
			arrived = step["home"]
			stepping = walking and step["out"] and not arrived
			heading = step["heading"] + (PI if arrived else 0.0)  # At her door she turns to face out.
			shown = step["out"] and out
		var door: int = count - index  # The first takes the farthest mouth.
		collars[door].visible = arrived
		var closed: bool = gone >= 1.0 and BurrowBook.is_closed(kind, door, day)
		built["veils"][door - 1].visible = closed
		var already: bool = spider.visible and walking and gone > 0.0
		spider.visible = shown and not closed
		spider.position = Vector3(at.x, SOIL_TOP_M + built["lifts"][index], at.y)
		# The pairing tank's models face -Z.
		# On the line she turns, rather than snaps, at a corner and at her door.
		var turn: float = TURN_SPEED * get_process_delta_time() if already else TAU
		spider.rotation.y = rotate_toward(spider.rotation.y, heading + PI, turn)
		var pace: float = 0.6 if stepping else 0.0
		PlushSpider.walk(spider, pace, false)
		if spider is TarantulaRig:
			(spider as TarantulaRig).idles = false
			(spider as TarantulaRig).pace = pace
		spider.set_process(stepping)
		# A model's own parts animate too.
		spider.process_mode = Node.PROCESS_MODE_INHERIT if stepping else Node.PROCESS_MODE_DISABLED


func _walking(kind: String) -> bool:
	var home: Dictionary = GameState.burrow_end_state["homes"].get(kind, {})
	if home.is_empty():
		return false
	var gone: float = BurrowHomes.progress(home)
	return gone >= 0.0 and gone < 1.0


# --- Watching ------------------------------------------------------------------------------

static func _at_bays() -> bool:
	return BurrowSoil.reach_problem(GameState, GameState.local_player_id, "bays") == ""


## Whoever is at the beds gets the camera by itself; whoever is elsewhere in the house gets a line.
func _walk_began(kind: String) -> void:
	if not _at_bays():
		_scene._toast(BurrowCase.line("home/walk_elsewhere") % Substrates.species_name(kind))
		return
	var screen := get_tree().get_first_node_in_group(BurrowBedUI.GROUP) as BurrowBedUI
	if screen != null:
		screen.close()
	watch(kind)
	_scene._toast(BurrowCase.line("home/walk_started"))


## This player's camera on one bay while they stand at the beds, until stop_watching().
func watch(kind: String) -> void:
	if not _homes.has(kind) or not _at_bays() or not is_instance_valid(_scene.camera):
		return
	if _scene.visit != null:
		if is_instance_valid(_scene.visit.panel):
			return
		_scene.visit.stop()
	var camera: IsoCamera = _scene.camera
	if _watched == "":
		_camera_was = [camera.target, camera.follow_smoothing, camera.ortho_size_m, camera.v_offset]
	_watched = kind
	_watched_walk = _walking(kind)
	camera.target = get_node("Bay%d" % (BurrowSoil.KINDS.find(kind) + 1))
	camera.v_offset = 0.0
	if GameSettings.reduced_effects():
		camera.follow_smoothing = 0.0
		camera.show_height(WATCH_M)
	else:
		camera.follow_smoothing = 4.0


## Puts the camera back exactly as it was.
func stop_watching() -> void:
	if _watched == "":
		return
	_watched = ""
	var camera: IsoCamera = _scene.camera
	if not is_instance_valid(camera):
		return
	camera.target = _camera_was[0]
	camera.follow_smoothing = _camera_was[1]
	camera.show_height(_camera_was[2])
	camera.v_offset = _camera_was[3]


func _process(delta: float) -> void:
	var homes: Dictionary = GameState.burrow_end_state["homes"]
	for kind: String in _homes:
		if homes.has(kind):
			_pose(kind, _homes[kind], homes[kind])
	if _watched == "":
		return
	if not _at_bays() or not _homes.has(_watched):
		stop_watching()
	elif _watched_walk and not _walking(_watched):
		stop_watching()
		_scene._toast(BurrowBedUI.line("after_walk"))
	elif _scene.camera.follow_smoothing > 0.0:
		_scene.camera.show_height(lerpf(_scene.camera.ortho_size_m, WATCH_M, 1.0 - exp(-4.0 * delta)))


func _unhandled_input(event: InputEvent) -> void:
	if _watched != "" and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		stop_watching()
