class_name PetFollower
extends Node3D
## A scene-local cosmetic companion. The host syncs only the active species.

const Paws := preload("res://scripts/world/soft_paws.gd")

# [PLACEHOLDER] Follow distance, snap distance, motion and bubble appearance.
const FOLLOW_OFFSET := Vector3(0.55, 0.0, 0.95)
const SNAP_DISTANCE := 7.0
const FOLLOW_RATE := 7.0
const SPEECH_INTERVAL := Vector2(15.0, 27.0)
const SPEECH_DURATION := 2.8

var species_id: String
var _ball: Node3D
var _tail: Node3D
var _reacting: bool
var _visual: Node3D
var _bubble: Label3D
var _phase: float
var _speech_in: float
var _speech_left: float
var _line: int
var _placed: bool
## How much of the usual hop it has: a thing on wheels has none.
var _hop: float = 1.0


static func sync(parent: Node3D, followers: Dictionary, targets: Dictionary, area: WalkArea, delta: float) -> void:
	for player: String in followers.keys():
		var existing: PetFollower = followers[player]
		if not targets.has(player) or not GameState.pet_out_allowed(area, player) \
				or existing.species_id != GameState.active_pet(player):
			existing.hide()
			existing.queue_free()
			followers.erase(player)
	for player: String in targets:
		var id := GameState.active_pet(player)
		if id == "" or not GameState.pet_out_allowed(area, player):
			continue
		var follower: PetFollower = followers.get(player)
		if follower == null:
			follower = PetFollower.new()
			follower.species_id = id
			parent.add_child(follower)
			followers[player] = follower
		follower.follow(targets[player], area, delta, player)


## True while this player's companion is beside them: on the farm, or in a cave that lets it in.
static func is_out(player: String) -> bool:
	if player != GameState.local_player_id and not CoopSession.players.has(player):
		return false
	var where: Dictionary = CoopWalkers.in_area.get(player, {})
	if where.is_empty() and GameState.place_of(player) != ZonePresence.FARM:
		return false
	return GameState.pet_out_allowed(null if where.is_empty() else WalkArea.get_area(where["area"]), player)


func _ready() -> void:
	_visual = model(species_id)
	add_child(_visual)
	_add_bubble()
	if _visual is PetModel:
		_hop = (_visual as PetModel).hop
		_bubble.position.y = (_visual as PetModel).tall_m * PetModel.FARM_SCALE + 0.35


## What a companion looks like, as large as it is on the farm: it stands on y 0 and faces -Z.
static func model(id: String) -> Node3D:
	var row := Pets.species(id)
	if Pets.is_bought(id):
		var bought: PetModel = PetModel.make(id)
		bought.scale = Vector3.ONE * PetModel.FARM_SCALE
		return bought
	var animal: StringName = row["source_animals"][0]
	var wild := DataManager.get_record(&"animals", animal, "groups")
	if not wild.is_empty():
		return Paws.new(id, wild.model_scale)
	var model_path: String = row.get("model_path", "")
	var scene: PackedScene = null
	if not model_path.is_empty() and ResourceLoader.exists(model_path):
		scene = load(model_path) as PackedScene
	var visual: Node3D = scene.instantiate() as Node3D if scene != null else null
	if visual == null:
		visual = TarantulaRig.new()
		visual.scale = Vector3.ONE * 1.4
	else:
		visual.scale = Vector3.ONE * float(row.get("model_scale", 0.1))
	if row.has("accent"):
		var crystal := MeshInstance3D.new()
		var gem := BoxMesh.new()
		gem.size = Vector3(0.055, 0.045, 0.055)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color.html(row["accent"])
		gem.material = material
		crystal.mesh = gem
		crystal.position = Vector3(0.0, 0.055, 0.025)
		crystal.rotation.y = PI / 4.0
		visual.add_child(crystal)
	return visual


func _add_bubble() -> void:
	_bubble = Label3D.new()
	_bubble.position.y = 0.7
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.font_size = 32
	_bubble.pixel_size = 0.006
	_bubble.hide()
	add_child(_bubble)
	_speech_in = randf_range(SPEECH_INTERVAL.x, SPEECH_INTERVAL.y)


func follow(target: Node3D, area: WalkArea, delta: float, player: String = "") -> void:
	var moment: PetMoment = CoopWalkers.pet_poses.get(player)
	if moment != null and not moment.courting() and moment.species == species_id:
		_reacting = true
		_bubble.hide()
		global_position = target.global_position + PetMoment.SIDE * 1.4
		if GameState.place_of(player) == ZonePresence.FARM:
			global_position.y = Terrain.height(Vector2(global_position.x, global_position.z), GameState.dug)
		rotation.y = PI * 0.75
		moment.point = global_position
		moment.react(_visual)
		if moment.phase in ["play", "rare"] and _ball == null:
			_ball = RoundKit.node(self, "Pebble", "pet_pebble", func(k: RoundKit) -> void:
				k.box(Vector3(0.24, 0.2, 0.22), CuteLook.CREAM, Vector3.ZERO))
		if _ball != null:
			var t: float = moment.clock()
			_ball.visible = moment.phase == "play" or (moment.phase == "rare" and t >= 5)
			var flight: float = clampf((t - 1.6) / 1.95, 0, 1) if moment.phase == "play" else clampf((t - 5) / 1.5, 0, 1)
			if GameSettings.reduced_effects():
				flight = 1
			_ball.position = Vector3(0, 0.35 + 1.25 * sin(PI * flight), -1.1 * absf(2 * flight - 1))
		if moment.phase == "rare" and _tail == null:
			_tail = RoundKit.node(self, "Tail", "proud_tail", func(k: RoundKit) -> void:
				k.box(Vector3(0.14, 0.6, 0.14), CuteLook.CLAY, Vector3.ZERO)
				k.box(Vector3.ONE * 0.16, CuteLook.CREAM, Vector3.UP * 0.3),
				Vector3(0, 0.56, 0.44), Vector3(20, 0, 0))
		if _tail != null:
			_tail.visible = moment.phase == "rare"
		return
	if _reacting:
		_reacting = false
		_visual.rotation = Vector3.ZERO
		_visual.position = Vector3.ZERO
		if _tail != null:
			_tail.hide()
		if _ball != null:
			_ball.hide()
	var offset := FOLLOW_OFFSET.rotated(Vector3.UP, target.global_rotation.y)
	var at := target.global_position + offset
	if area != null:
		var target_cell := area.world_to_cell(target.global_position)
		if area.world_to_cell(at) != target_cell:
			at = target.global_position + offset * 0.4
		at.y = target.global_position.y
	var paws := _visual as Paws
	if paws != null and _placed and (GameClock.paused or GameClock.seconds_per_day <= 0 or not is_visible_in_tree()):
		return
	var previous := global_position
	if not _placed or previous.distance_to(at) > SNAP_DISTANCE:
		global_position = at
		_placed = true
		if paws != null:
			paws.reset()
			previous = at
	elif paws != null:
		var path := Vector2(at.x - previous.x, at.z - previous.z)
		if path.length() > 0.012:
			var yaw := atan2(-path.x, -path.y)
			rotation.y = rotate_toward(rotation.y, yaw, delta * 15)
			if absf(angle_difference(rotation.y, yaw)) < 0.0001:
				var step := path.length() * (1.0 - exp(-FOLLOW_RATE * delta))
				if paws.kind == "rabbit":
					step = paws.chase(delta, path.length())
				global_position = previous.lerp(at, step / path.length())
		# Height follows even while the feet are still or turning.
		global_position.y = lerpf(previous.y, at.y, 1.0 - exp(-FOLLOW_RATE * delta))
	else:
		global_position = previous.lerp(at, 1.0 - exp(-FOLLOW_RATE * delta))
	if area == null:
		global_position.y = Terrain.height(Vector2(global_position.x, global_position.z), GameState.dug)
	var travel := Vector2(global_position.x - previous.x, global_position.z - previous.z)
	var moving := travel.length_squared() > 0.0001
	if moving:
		rotation.y = atan2(-travel.x, -travel.y)
	_phase = fmod(_phase + delta * (12.0 if moving else 3.0), TAU)
	if paws != null:
		paws.advance(delta, travel.length())
		if area == null:
			paws.ground(global_position)
	else:
		_visual.position.y = absf(sin(_phase)) * (0.09 if moving else 0.015) * _hop
	if not moving and CoopWalkers.lines.has(player):
		var line: Dictionary = CoopWalkers.lines[player]
		var toward: Vector3 = line.water - global_position
		rotation.y = atan2(-toward.x, -toward.z)
		if not GameSettings.reduced_effects() and line.phase.trim_prefix("hot_") in ["catch", "prize"]:
			var t: float = clampf((Time.get_ticks_msec() - line.start) / 480.0, 0, 1)
			_visual.position.y += 0.8 * t * (1.0 - t)
	if _visual is TarantulaRig:
		(_visual as TarantulaRig).pace = 1.0 if moving else 0.0
	elif _visual is PetModel:
		(_visual as PetModel).pace = 1.0 if moving else 0.0
	_speech_left = maxf(_speech_left - delta, 0.0)
	_bubble.visible = _speech_left > 0.0
	_speech_in -= delta
	if _speech_in <= 0.0:
		var lines: Array = Pets.species(species_id)["speech"]
		_bubble.text = lines[_line % lines.size()]
		_line += 1
		_speech_left = SPEECH_DURATION
		_bubble.show()
		_speech_in = randf_range(SPEECH_INTERVAL.x, SPEECH_INTERVAL.y)
