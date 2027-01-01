class_name BeltClaim
extends PhobosHub
## A free-float claim. The hub base supplies the HUD and return-flight handling.
## Prop geometry, colours and control tuning are [PLACEHOLDER].

const SCENE_PATH: String = "res://scenes/belt_claim.tscn"
const GRIP_COLOUR := Color(0.21, 0.78, 0.76)
const SAMPLE_COLOUR := Color(0.95, 0.66, 0.23)
const HATCH_COLOUR := Color(0.35, 0.52, 0.75)

## A hold's rock. Its yaw follows the hold's x, so the beacon offsets below must fit every yaw.
const ROCK_SIZE := Vector3(3.8, 1.4, 3.1)  # [PLACEHOLDER]
## The claim's rock is lighter than the hub's, and a cool rim light skims its top, so it reads
## against the black sky [PLACEHOLDER].
const CLAIM_ROCK := Color(0.52, 0.49, 0.47)
## The rock's worn edge, and its small pits: where (x, z) and how wide (radius, m).
const WORN_EDGE := Color(0.76, 0.71, 0.65)
const WORN_PITS: Array[Vector3] = [Vector3(-0.95, -0.62, 0.24), Vector3(0.72, 0.95, 0.17), Vector3(-1.02, 0.30, 0.16)]
const PIT_SIDES := 18
## A pit from its middle out: how far (radii), how high over the stone (m; under 0.02, so
## that a beacon on the stone still stands clear), how its wall leans, how pale it is.
const PIT_FORM: Array[Vector4] = [Vector4(0.02, 0.006, 0.0, 0.10), Vector4(0.50, 0.007, -0.25, 0.10), Vector4(0.78, 0.013, -0.75, 0.38),
	Vector4(0.98, 0.016, -0.10, 0.85), Vector4(1.18, 0.012, 0.30, 0.62), Vector4(1.60, -0.04, 0.20, 0.46)]
static var _worn: Dictionary[ArrayMesh, ArrayMesh] = {}
# The four rocks turn with the five possible hold offsets.
static var _pit_meshes: Dictionary[ArrayMesh, Dictionary] = {}
## The committed ore chunk (10 x 8 x 10 voxels) and its voxel size: about 0.8 m across.
const ORE_CHUNK_PATH: String = "res://assets/voxels/zone_belt_ore_chunk.glb"
const ORE_CHUNK_VOXEL_M: float = 0.08
const RIM_LIGHT_COLOUR := Color(0.70, 0.80, 1.0)
const RIM_LIGHT_ENERGY: float = 1.1
## Lift beacon on the tether station's rock, relative to the last hold: off the station box
## (x -1.8, 1 m wide) and the rock's top (y -0.3, a 1.4 m rock centred 1 m below the hold), so it
## stands on the rock rather than in it. Seeded by the hold only, so host and guest match.
const BEACON_OFFSET := Vector3(-0.8, -0.3, 0.95)  # [PLACEHOLDER]
## The way-up beacon, from the first hold: on the rock top, clear of the hatch (z within 0.7) and grip.
const WAY_UP_OFFSET := Vector3(0.0, -0.3, 1.0)  # [PLACEHOLDER]
## Drawing only: how far a target's middle is above its rock's crown, how far its stand leans in along x,
## and how far out from its middle the braces take hold, so their ends stay inside it.
const STANDS: Dictionary[String, Vector3] = {"Sample": Vector3(0.55, -0.12, 0.18), "Hatch": Vector3(0.75, -0.75, 0.35),
	"Drop": Vector3(0.75, 0.75, 0.12), "Station": Vector3(0.75, 0.75, 0.33)}

static var local_depth: int = 1
## Extra lockout over the host gap: the host stamps on receipt, this clock on send [PLACEHOLDER].
const MISS_MARGIN_MS: int = 300
const VERB_PUSH: String = "Push off"
const VERB_BACK: String = "Go back"
const VERB_ON: String = "Go on"
const VERB_TAKE: String = "Take it"
const VERB_DROP: String = "Let ore go"
const VERB_REPAIR: String = "Repair it"
const VERB_FETCH: String = "Fetch it"
var drift: DriftWalker
var _suit: WalkerModel
var _claim: Node3D
var _day: int
## The grips, by hold.
var _grips: Array[Clickable] = []
var _samples: Dictionary[String, Clickable] = {}
## The slice 52 targets: the drifting kit (rebuilt from the host's record), the station.
var _floats: Array[Node] = []
var _station: Clickable


## A refused belt report means this screen and the host disagree: take the host's depth.
## In a claim scene that rebuilds the claim, or goes to the hub for 0; at the hub it goes down
## to the claim for depth above 0. `scene` is the running scene (the tree's by default).
## `host_depth` is the depth the host's refusal carried (-1: none, read this machine's table).
static func adopt_host_depth(scene: Node = null, host_depth: int = -1) -> void:
	var depth: int = host_depth
	if depth < 0:
		if GameState.place_of(GameState.local_player_id) != BeltDepth.ZONE:
			return
		depth = GameState.depth_of(GameState.local_player_id)
	if depth > BeltDepth.MAX_DEPTH:
		return
	if scene == null:
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		scene = tree.current_scene if tree != null else null
	var claim: BeltClaim = scene as BeltClaim
	var hub: BeltHub = scene as BeltHub
	if depth > 0:
		local_depth = depth
		if claim != null and not claim._leaving:
			if claim.drift != null and claim.drift.depth != depth:
				claim._build_claim(false)
		elif hub != null and not hub._leaving:
			hub._leaving = true
			hub._go_to(SCENE_PATH)
	elif claim != null and not claim._leaving:
		claim._leaving = true
		BeltHub.arrive_at_claim_hatch = true
		claim._go_to(SceneSwitcher.BELT_SCENE)


## Changes scene through `change_scene` when a test set one.
func _go_to(path: String) -> void:
	if change_scene.is_valid():
		change_scene.call(path)
	else:
		SceneSwitcher.go_to(path)


func _moon() -> String:
	return BeltDepth.ZONE


func _room() -> String:
	return CoopWalkers.moon_room(BeltDepth.ZONE, local_depth)


func _title() -> String:
	return Shuttle.text("belt_hub_title")


func _build_world() -> void:
	drift = DriftWalker.new()
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = BeltHub.DECK_SKY
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = BeltHub.DECK_AMBIENT
	add_child(environment)
	var rim := DirectionalLight3D.new()
	rim.name = "RimLight"
	rim.light_color = RIM_LIGHT_COLOUR
	rim.light_energy = RIM_LIGHT_ENERGY
	rim.rotation_degrees = Vector3(-35.0, 150.0, 0.0)
	add_child(rim)
	MoonLook.add_starfield(self, 4303, 110)
	_build_claim(false)


func _build_walker() -> void:
	add_child(drift)
	_suit = WalkerModel.new(GameState.local_player_id)
	drift.add_child(_suit)
	_dress_walker()
	GameState.loadouts_changed.connect(_dress_walker)
	drift.missed.connect(_on_missed)
	drift.caught.connect(_on_caught.unbind(1))
	camera = IsoCamera.new()
	camera.target = drift
	add_child(camera)
	camera.current = true
	MoonWalkers.join(self, _room, drift, _suit)
	GameState.belt_finds_changed.connect(_show_samples)
	GameState.floaters_changed.connect(_show_hazards)
	GameState.lifts_changed.connect(_show_hazards)


func _dress_walker() -> void:
	_suit.dress_suit(GameState.local_player_id)
	_suit.set_loadout(GameState.loadout_of()["parts"])
	drift.anchored = GameState.has_gear(BeltHazards.ANCHOR_LINE, GameState.local_player_id)  # the line caps a miss's cost


func _build_claim(from_deeper: bool) -> void:
	if is_instance_valid(_claim):
		_forget(_claim)
		remove_child(_claim)
		_claim.queue_free()
	_claim = Node3D.new()
	add_child(_claim)
	_samples.clear()
	_grips.clear()
	_day = GameClock.get_day_index()
	var layout: Dictionary = BeltDepth.layout(GameState.world_seed, local_depth, _day)
	drift.depth = local_depth
	drift.holds.assign(layout["holds"])
	var last: int = drift.holds.size() - 1
	for index: int in drift.holds.size():
		var at: Vector3 = drift.holds[index]
		var rock: Node3D = rock_for(at, index)
		_claim.add_child(rock)
		_add_ore_chunk(at, index)
		_grips.append(_add_target("Grip", at, Vector3(0.85, 0.35, 0.85), GRIP_COLOUR, "belt_claim_hold", _push_to.bind(index),
			VERB_PUSH, _may_push_to.bind(index)))
	_add_hatch(0, local_depth - 1, "belt_claim_hub" if local_depth == 1 else "belt_claim_up")
	WayUpBeacon.add_at(_claim, drift.holds[0] + WAY_UP_OFFSET)
	if local_depth < BeltDepth.MAX_DEPTH:
		_add_hatch(last, local_depth + 1, "belt_claim_down")
	for sample: Dictionary in layout["finds"]:
		var index: int = sample["hold"]
		var id: String = sample["id"]
		var at: Vector3 = drift.holds[index] + Vector3(1.3, 0.25, 0.0)
		_samples[id] = _add_target("Sample", at, Vector3(0.65, 0.5, 0.65), SAMPLE_COLOUR,
			"belt_claim_take", _take_sample.bind(id, index), VERB_TAKE, _may_use.bind(index))
	_floats.clear()
	_station = null
	_add_target("Drop", drift.holds[0] + Vector3(-1.8, 0.45, 0.0), Vector3(0.7, 0.5, 0.7), HATCH_COLOUR,
		"belt_drop_hint", _drop_ore.bind(0), VERB_DROP, _may_use.bind(0))
	if local_depth == BeltHazards.STATION_DEPTH:
		_station = _add_target("Station", drift.holds[last] + Vector3(-1.8, 0.45, 0.0), Vector3(1.0, 1.0, 1.0), HATCH_COLOUR,
			"belt_station_hint", _repair_station.bind(last), VERB_REPAIR, _may_use.bind(last))
		var cost: Vector2i = BeltHazards.station_cost()
		_station.hint = Shuttle.text("belt_station_hint") % [SP811.integer(cost.x), SP811.integer(cost.y)]
		LiftBeacon.add_at(_claim, drift.holds[last] + BEACON_OFFSET, GameState.is_lift_repaired(BeltDepth.ZONE, local_depth))
	drift.hold_on(last if from_deeper else 0)
	_word_grips()
	_show_samples()
	_show_hazards()


func _add_hatch(index: int, depth: int, hint_key: String) -> void:
	var at: Vector3 = drift.holds[index] + Vector3(1.8, 0.45, 0.0)
	_add_target("Hatch", at, Vector3(1.2, 0.9, 1.4), HATCH_COLOUR, hint_key, _move_claim.bind(depth, index),
		VERB_BACK if depth < local_depth else VERB_ON, _may_use.bind(index))


func _add_target(part_name: String, at: Vector3, size: Vector3, colour: Color, hint_key: String, action: Callable,
		verb: String, can_use: Callable) -> Clickable:
	var click := Clickable.new()
	_claim.add_child(click)
	_clickable(click, at, size, Shuttle.text(hint_key), verb, can_use)
	click.add_child(target_model(part_name, size, colour))
	if STANDS.has(part_name):
		var stand := MeshInstance3D.new()
		stand.name = "Stand"
		stand.mesh = BeltLook.stand(STANDS[part_name].x, STANDS[part_name].y, STANDS[part_name].z, colour)
		click.add_child(stand)
	click.clicked.connect(action)
	return click


## A hold's asteroid: a worn rock that fills ROCK_SIZE, yawed by the hold's x as the old prism was.
## Seeded by the hold's place only, so host and guest see the same rock.
static func rock_for(at: Vector3, index: int) -> Node3D:
	var rock := MeshInstance3D.new()
	var plain: ArrayMesh = BeltLook.asteroid(roundi(at.x * 10.0) + index * 31, ROCK_SIZE, rock_tones())
	if not _worn.has(plain):
		_worn[plain] = _worn_rock(plain)
	rock.mesh = _worn[plain]
	rock.name = "Rock"
	rock.position = at + Vector3.DOWN
	rock.rotation.y = at.x * 0.3
	# Turned back by the rock's yaw: the pits keep clear of the grip and the beacons, which do not turn with it.
	var pits := MeshInstance3D.new()
	pits.name = "Pits"
	var turns: Dictionary = _pit_meshes.get_or_add(plain, {})
	if not turns.has(rock.basis):
		turns[rock.basis] = _pits(plain, rock.basis)
	pits.mesh = turns[rock.basis]
	pits.rotation.y = -rock.rotation.y
	pits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rock.add_child(pits)
	return rock


## The belt's stone as the claim shows it: its edge worn pale. Only its colors change, so its shape and what stands
## on it stay.
static func _worn_rock(plain: ArrayMesh) -> ArrayMesh:
	var made := ArrayMesh.new()
	for s: int in plain.get_surface_count():
		var parts: Array = plain.surface_get_arrays(s)
		var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = parts[Mesh.ARRAY_NORMAL]
		var tints: PackedColorArray = parts[Mesh.ARRAY_COLOR]
		for i: int in points.size():
			var out: float = Vector2(points[i].x / ROCK_SIZE.x, points[i].z / ROCK_SIZE.z).length() * 2.0
			tints[i] = tints[i].lerp(WORN_EDGE, 0.62 * smoothstep(0.66, 0.84, out) * smoothstep(0.05, 0.45, normals[i].y))
		parts[Mesh.ARRAY_COLOR] = tints
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
		made.surface_set_material(s, plain.surface_get_material(s))
	return made


## The small pits in the crown of `plain`, each a worn rim round a dark floor. The stone's own points lie too far
## apart for them, so they are a skin of their own, just proud of it.
static func _pits(plain: ArrayMesh, turn: Basis) -> ArrayMesh:
	var stone: PackedVector3Array = plain.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var index := PackedInt32Array()
	for pit: Vector3 in WORN_PITS:
		# As high as the stone gets under it, so that none of the floor sinks in.
		var high: float = 0.0
		for stony: Vector3 in stone:
			var p: Vector3 = turn * stony
			if p.y > 0.0 and Vector2(p.x - pit.x, p.z - pit.y).length() < pit.z + 0.12:
				high = maxf(high, p.y)
		var first: int = points.size()
		for ring: int in PIT_FORM.size():
			var row: Vector4 = PIT_FORM[ring]
			for i: int in PIT_SIDES:
				var way := Vector2.from_angle(TAU * i / PIT_SIDES)
				var worn: float = 1.0 + 0.10 * sin(2.0 * way.angle() + pit.x * 9.0) + 0.03 * sin(5.0 * way.angle() + pit.y * 7.0)
				points.append(Vector3(pit.x + way.x * pit.z * row.x * worn, high + row.y, pit.y + way.y * pit.z * row.x * worn))
				normals.append(Vector3(way.x * row.z, 1.0, way.y * row.z).normalized())
				tints.append(CLAIM_ROCK.darkened(0.40).lerp(WORN_EDGE, row.w))
				if ring > 0:
					var a: int = first + (ring - 1) * PIT_SIDES
					var b: int = (i + 1) % PIT_SIDES
					index.append_array([a + i, a + i + PIT_SIDES, a + b, a + b, a + i + PIT_SIDES, a + b + PIT_SIDES])
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = points
	parts[Mesh.ARRAY_NORMAL] = normals
	parts[Mesh.ARRAY_COLOR] = tints
	parts[Mesh.ARRAY_INDEX] = index
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	made.surface_set_material(0, plain.surface_get_material(0))
	return made


## CLAIM_ROCK as three tones (darker grit, the base, a pale vein).
static func rock_tones() -> Array[Color]:
	return [CLAIM_ROCK, CLAIM_ROCK.darkened(0.22), CLAIM_ROCK.lightened(0.14)]


## The click target's look: a model that fills the click box and keeps the target's colour.
static func target_model(part_name: String, size: Vector3, colour: Color) -> Node3D:
	var node := MeshInstance3D.new()
	node.mesh = BeltLook.target(part_name, size, colour)
	node.name = part_name
	return node


## The committed ore chunk model, one on each hold's rock, off the grip, find, hatch, drop and beacon spots
## (those sit on the hold's x axis at -1.8, 1.3 and 1.8, and the beacons on z 0.95 and 1.0).
func _add_ore_chunk(at: Vector3, index: int) -> void:
	var scene: PackedScene = load(CuteLook.model_path(ORE_CHUNK_PATH)) as PackedScene
	if scene == null:
		return
	var chunk: Node3D = scene.instantiate() as Node3D
	chunk.name = "OreChunk"
	chunk.scale = Vector3.ONE * ORE_CHUNK_VOXEL_M
	chunk.position = at + Vector3(0.3 * float(index % 3), -0.3, -0.8)
	chunk.rotation.y = float(index) * 1.3
	_claim.add_child(chunk)


## Each grip names the button for a hard push on the device in use. The grip in hand is nowhere to push to.
func _word_grips() -> void:
	var words: String = Shuttle.text("belt_claim_hold") % Controls.prompt(&"walk_run")
	for index: int in _grips.size():
		_grips[index].hint = words
		var away: bool = drift.mode != DriftWalker.Mode.HELD or drift.anchor != index
		if _grips[index].enabled != away:
			_grips[index].enabled = away


func _idle_hint() -> String:
	var hard: String = Controls.prompt(&"walk_run")
	if Controls.shown_pad():
		return Shuttle.text("belt_claim_controls_pad") % [Controls.prompt(&"interact"), hard, Controls.move_prompt()]
	return Shuttle.text("belt_claim_controls") % [hard, Controls.move_prompt()]


## There is always something beside the first and the last grip: how to get away from it is said too.
func _near_hint(pick: Clickable) -> String:
	return "%s. Press %s. %s" % [pick.hint, Controls.prompt(&"interact"), _idle_hint()]


func _here() -> Vector3:
	return drift.global_position


## A hard push presses the stick down, and that tilts it: only the tether is walking.
func _walking() -> bool:
	return drift.mode == DriftWalker.Mode.TETHERED and super()


## The button never pushes off by itself: the D-pad says where to.
func _counts_as_near(click: Clickable) -> bool:
	return not _grips.has(click)


func _on_caught() -> void:
	_word_grips()
	_pad_pointer.clear_selection()


func _process(delta: float) -> void:
	_word_grips()
	super(delta)
	if _leaving:
		return
	if not _busy and _day != GameClock.get_day_index():
		_build_claim(false)
	var stamp: float = float(GameState.cold_since.get(GameState.local_player_id, GameClock.elapsed_days))
	var used: float = BeltDepth.air_used(stamp, GameClock.elapsed_days)
	_clock.text += "   " + Shuttle.text("belt_claim_title") % [local_depth, "%d %%" % floori(used)]
	if used > 0.0:
		_tell_tip(&"belt_air")
	if BeltHazards.in_pass(local_depth, GameClock.elapsed_days):
		_tell_tip(&"debris")


func _physics_process(delta: float) -> void:
	if not _busy and not _leaving and _seen_trip:
		var keys: Vector2 = Vector2.ZERO
		if not PlaytestNotes.is_typing() and not RoverController.input_blocked and not RoverController.panel_has_stick(get_tree()):
			keys = Input.get_vector(&"rover_steer_left", &"rover_steer_right", &"rover_forward", &"rover_reverse")
		drift.tick(Walker.heading(keys, camera.global_basis), delta)


func _push_to(index: int) -> void:
	if _busy or _leaving or not _seen_trip:
		return
	var charge: float = 1.0 if not PlaytestNotes.is_typing() and Pads.running() else 0.5
	drift.push_off(drift.holds[index] - drift.position, charge)


func _may_push_to(index: int) -> bool:
	return not _busy and _seen_trip and drift.mode == DriftWalker.Mode.HELD and drift.anchor != index


func _may_use(index: int) -> bool:
	return not _busy and _holds(index)


func _holds(index: int) -> bool:
	return drift.mode == DriftWalker.Mode.HELD and drift.anchor == index


func _at_grip(index: int) -> bool:
	if _holds(index):
		return true
	_toast(Shuttle.text("belt_claim_reach"))
	return false


func _move_claim(depth: int, index: int) -> void:
	if _busy or _leaving or not _at_grip(index):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"change_belt_depth", [depth])
	_busy = false
	if not is_inside_tree() or _leaving:
		return
	if problem != "":
		_toast(problem)
		return
	if depth == 0:
		_leaving = true
		BeltHub.arrive_at_claim_hatch = true
		if change_scene.is_valid():
			change_scene.call(SceneSwitcher.BELT_SCENE)
		else:
			SceneSwitcher.go_to(SceneSwitcher.BELT_SCENE)
		return
	var from_deeper: bool = depth < local_depth
	local_depth = depth
	_build_claim(from_deeper)


func _take_sample(id: String, index: int) -> void:
	if _busy or _leaving or not _at_grip(index):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"take_belt_find", [id, _day])
	_busy = false
	if not is_inside_tree() or _leaving:
		return
	_toast(problem if problem != "" else Shuttle.text("belt_claim_reward") % SP811.integer(BeltDepth.reward_credits(local_depth)))


func _show_samples() -> void:
	var taken: Array[String] = GameState.belt_finds_taken_today()
	for id: String in _samples:
		var click: Clickable = _samples[id]
		click.visible = not id in taken
		click.enabled = click.visible


## Redraws the kit drifting in this claim from the host's record, and hides the station once mended.
func _show_hazards() -> void:
	if not is_instance_valid(_claim):
		return
	for node: Node in _floats:
		if is_instance_valid(node):
			_forget(node)
			node.queue_free()
	_floats.clear()
	for entry: Dictionary in GameState.floaters_now():
		if int(entry["depth"]) != local_depth:
			continue
		var at: Vector3 = BeltHazards.position_of(entry)
		var near: int = 0
		for index: int in drift.holds.size():
			if drift.holds[index].distance_to(at) < drift.holds[near].distance_to(at):
				near = index
		var click: Clickable = _add_target("Floater", at, Vector3(0.6, 0.6, 0.6), SAMPLE_COLOUR,
			"belt_float_hint", _fetch.bind(str(entry["id"]), near), VERB_FETCH, _may_use.bind(near))
		click.hint = Shuttle.text("belt_float_hint") % str(entry["item"]).replace("_", " ")
		_floats.append(click)
	if is_instance_valid(_station):
		_station.visible = not GameState.is_lift_repaired(BeltDepth.ZONE, local_depth)
		_station.enabled = _station.visible
		if is_instance_valid(_claim):
			LiftBeacon.set_repaired(_claim.get_node_or_null("LiftBeacon") as Node3D, not _station.visible)


func _drop_ore(index: int) -> void:
	if _busy or _leaving or not _at_grip(index):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"drop_item", ["crystal_ore"])
	_busy = false
	if is_inside_tree() and not _leaving:
		_toast(problem if problem != "" else Shuttle.text("belt_float_dropped"))


func _fetch(floater_id: String, index: int) -> void:
	if _busy or _leaving or not _at_grip(index):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"fetch_floater", [floater_id])
	_busy = false
	if is_inside_tree() and not _leaving:
		_toast(problem if problem != "" else Shuttle.text("belt_float_fetched"))


func _repair_station(index: int) -> void:
	if _busy or _leaving or not _at_grip(index):
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"repair_lift")
	_busy = false
	if is_inside_tree() and not _leaving:
		_toast(problem if problem != "" else Shuttle.text("belt_station_done"))


## The walker stays locked for at least the host's miss gap, so an honest second miss is never
## refused as too soon.
func _on_missed(_cost_min: int) -> void:
	_busy = true
	var started: int = Time.get_ticks_msec()
	var problem: String = await FarmCommands.request(&"miss_belt_catch")
	var left_ms: int = GameState.BELT_MISS_GAP_MS + MISS_MARGIN_MS - (Time.get_ticks_msec() - started)
	if left_ms > 0 and is_inside_tree() and not _leaving:
		await get_tree().create_timer(float(left_ms) / 1000.0).timeout
	_busy = false
	if is_inside_tree() and not _leaving:
		var tip: String = "" if problem != "" else HazardHints.tell(&"drift", GameState.local_player_id)  # first miss, once
		_toast(problem if problem != "" else Shuttle.text("belt_claim_miss") + ("\n" + tip if tip != "" else ""))
