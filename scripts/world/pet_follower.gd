class_name PetFollower
extends Node3D
## Each screen moves its own companion along the host's fetch path.

const Paws := preload("res://scripts/world/soft_paws.gd")
const Passenger := preload("res://scripts/walker/tractor_passenger.gd")

# [PLACEHOLDER] Follow distance, snap distance, motion and bubble appearance.
const FOLLOW_OFFSET := Vector3(0.55, 0.0, 0.95)
const ROVER_OFFSET := Vector3(0.95, 0.0, 2.1)
## Right, left and rear seats, leaving the driver's pet its usual spot.
const PASSENGER_X: Array[float] = [1.9, -1.9, -0.95]
const SNAP_DISTANCE := 7.0
const FOLLOW_RATE := 7.0
const SPEECH_INTERVAL := Vector2(15.0, 27.0)
const SPEECH_DURATION := 2.8

var species_id: String
var _toy: Node3D
var _cheer: ZoomLabel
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
	if not _visual.is_in_group(HeroNotice.ALIVE):
		add_to_group(HeroNotice.ALIVE)
	_add_bubble()
	if _visual is PlushSpider:
		_hop = 0.0
	elif _visual is PetModel:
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
	# The three remaining companions are the same adults as in the tanks.
	var spider := PlushSpider.make(id)
	spider.scale *= 1.62
	return spider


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
	var run: Dictionary = GameState.fetch_runs.get(player, {})
	if area == null and run.get("kind") == species_id and run.age < 12:
		_fetch(target, player, run, delta)
		return
	if _toy != null and _toy.visible:
		_toy.hide()
		_cheer.hide()
		_speech_left = 0
		_placed = false
	var moment: PetMoment = CoopWalkers.pet_poses.get(player)
	if moment != null and not moment.courting() and moment.species == species_id:
		_reacting = true
		_bubble.hide()
		global_position = target.global_position + PetMoment.SIDE * 1.4
		if GameState.place_of(player) == ZonePresence.FARM:
			global_position.y = Footbridge.ground(Vector2(global_position.x, global_position.z), GameState.dug)
		rotation.y = PI * 0.75
		moment.point = global_position
		PlushSpider.walk(_visual, 0.0, false)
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
	var behind := ROVER_OFFSET if target is RoverController else FOLLOW_OFFSET
	var rider := target as Passenger
	if rider != null and is_instance_valid(rider.rover):
		target = rider.rover
		behind = Vector3(PASSENGER_X[rider.seat_index], 0.0, ROVER_OFFSET.z)
	var offset := behind.rotated(Vector3.UP, target.global_rotation.y)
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
	var snap: bool = not _placed or previous.distance_to(at) > SNAP_DISTANCE
	if snap:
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
		global_position.y = Footbridge.ground(Vector2(global_position.x, global_position.z), GameState.dug)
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
	var mark: Dictionary = CoopPing.marks.get(player, {})
	if mark.get("kind") == CoopPing.WAVE and not GameSettings.reduced_effects():
		var hop: float = clampf((Time.get_ticks_msec() - mark.made) / 500.0, 0, 1)
		if hop < 1:
			_visual.position.y = 1.2 * hop * (1.0 - hop)
	if not moving and CoopWalkers.lines.has(player):
		var line: Dictionary = CoopWalkers.lines[player]
		var toward: Vector3 = line.water - global_position
		rotation.y = atan2(-toward.x, -toward.z)
		if not GameSettings.reduced_effects() and line.phase.trim_prefix("hot_") in ["catch", "prize"]:
			var t: float = clampf((Time.get_ticks_msec() - line.start) / 480.0, 0, 1)
			_visual.position.y += 0.8 * t * (1.0 - t)
	if _visual is PlushSpider:
		# One planted half-step covers twice the stride. Pace 1 is a full walk.
		var walk_mps: float = 2.0 * PlushSpider.STRIDE * _visual.scale.z * PlushSpider.STEP_RATE / PI
		var pace: float = 0.0 if snap or delta <= 0.0 else minf(travel.length() / (delta * walk_mps), 1.0)
		PlushSpider.walk(_visual, pace, true)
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


const FETCH_LINES := {
	"hen": ["Bok! Forgot something.", "Bok bok ha!"],
	"rabbit": ["My ears got here first!", "Hee hee. It hops too!"],
	"goat": ["Have a rock! Oh, the toy.", "Maa ha ha!"],
	"curlyhair": ["I put it on a string.", "Tickle tickle!"],
	"cobalt_sentinel": ["Eight taps for luck.", "Tap tap tee hee!"],
	"crystal_weaver": ["Watch it spin!", "A giggle in silk."],
	"two_rats": ["Your turn. My turn!", "Two little snorts."],
	"tortoise": ["A new speed record.", "Ho. Ho. Ho."],
	"robot_vacuum": ["Crumb much too big.", "Beep. Giggle. Beep."],
}


func _make_toy() -> void:
	_cheer = ZoomLabel.new()
	_cheer.by_screen = true
	ZoomLabel.dress(_cheer, ScopeTheme.INK)
	add_child(_cheer)
	_toy = Node3D.new()
	add_child(_toy)
	RoundKit.node(_toy, "Ball", "fetch_ball", func(k: RoundKit) -> void:
		k.lathe([Vector2(0, -0.23), Vector2(0.17, -0.19), Vector2(0.23, -0.09),
			Vector2(0.24, 0), Vector2(0.23, 0.09), Vector2(0.17, 0.19), Vector2(0, 0.23)],
			[ScopeTheme.RED, ScopeTheme.RED, CuteLook.CREAM, CuteLook.CREAM, ScopeTheme.RED, ScopeTheme.RED]))
	RoundKit.node(_toy, "Thread", "fetch_silk", func(k: RoundKit) -> void:
		k.rod(Vector3.ZERO, Vector3(0, 0.12, -0.94), 0.028, ScopeTheme.INK))
	RoundKit.node(_toy, "Rock", "fetch_rock", func(k: RoundKit) -> void:
		k.box(Vector3(0.4, 0.34, 0.46), CuteLook.CLAY, Vector3.ZERO, Vector3(10, 30, 15)))


func _fetch(target: Node3D, player: String, run: Dictionary, delta: float) -> void:
	if _toy == null:
		_make_toy()
	_toy.show()
	_reacting = true
	if _ball != null:
		_ball.hide()
	if _tail != null:
		_tail.hide()
	var still := GameSettings.reduced_effects()
	var age: float = run.age
	var center := PetFetch.toss(run)
	var leg := (center - 0.9) * 0.5
	var back := clampf((age - leg) / leg, 0, 1)
	var t := 0.0 if still else age
	var home: Vector2 = run.home
	var end: Vector2 = run.toy
	var give := PetFetch.give_at(run)
	var forget := species_id in ["hen", "goat"] and back > 0 and back < 0.36
	var progress := back
	if species_id in ["hen", "goat"] and back > 0:
		progress = minf(back, 0.36 - back) * 1.5 if forget else (back - 0.36) / 0.64
	var at := home.lerp(end, age / leg) if age <= leg else end.lerp(give, progress)
	var before := global_position
	global_position = GolfCart.ground(GameState, at)
	var way := end - home if age < leg or (forget and back > 0.18) else home - end
	rotation.y = atan2(-way.x, -way.y) if not way.is_zero_approx() else 0.0
	var moving := back < 1 and not still
	var travel := before.distance_to(global_position) if moving else 0.0
	_visual.position = Vector3.ZERO
	_visual.rotation = Vector3.ZERO
	if _visual is Paws:
		_visual.advance(delta, travel)
		_visual.ground(global_position)
	elif _visual is PetModel:
		_visual.pace = 1.0 if moving else 0.0
	else:
		PlushSpider.walk(_visual, 1.0 if moving else 0.0, moving)
	var carry := Vector3(0, 0.56, -0.57)
	if back > 0 and moving:
		match species_id:
			"hen": _visual.rotation.z = 0.19 * sin(t * 15)
			"rabbit": _visual.position.y = 0.48 * absf(sin(t * 8))
			"goat": _visual.rotation.x = -0.22 * sin(t * 9)
			"cobalt_sentinel": _visual.rotation.y = 0.32 * sin(back * TAU * 4)
			"crystal_weaver": _visual.rotation.y = TAU * smoothstep(0.2, 0.72, back)
			"two_rats": carry.x = 0.32 * sin(t * 8)
			"tortoise": _visual.rotation.x = 0.18
	var silk := species_id == "curlyhair" and back > 0 and back < 1
	if silk:
		carry = Vector3(0, 0.24, 0.94)
	# No room at all, even at the shore: take it straight from the hand.
	var land := GolfCart.ground(GameState, end) + Vector3.UP * (0.76 if home == end else 0.24)
	var hand := target.global_position + Vector3.UP * 1.05
	if run.caught != "" and run.caught != player:
		var friend := ClaimCase.foot_of(GameState, run.caught)
		if friend.is_finite():
			hand = GolfCart.ground(GameState, friend) + Vector3.UP * 1.05
	var ball := _toy.get_node("Ball") as Node3D
	var rock := _toy.get_node("Rock") as Node3D
	var thread := _toy.get_node("Thread") as Node3D
	ball.visible = species_id != "robot_vacuum" or back == 0 or back == 1
	rock.visible = forget and species_id == "goat"
	thread.visible = silk
	thread.position = carry
	rock.position = carry
	ball.rotation.x = t * 12
	ball.position = carry + _visual.position
	if back == 0 or forget:
		var flight := 1.0 if still else clampf(age / 0.72, 0, 1)
		ball.global_position = hand.lerp(land, flight) + Vector3.UP * 1.65 * sin(PI * flight)
	elif back == 1:
		var flight := 1.0 if still else clampf((age - center + 0.9) / 0.96, 0, 1)
		ball.global_position = ball.global_position.lerp(hand, flight) + Vector3.UP * 1.1 * sin(PI * flight)
		if age > center + PetFetch.width(run) and run.caught == "" and not still:
			var drop := clampf(age - center - PetFetch.width(run), 0, 0.9)
			ball.position = Vector3(0, 0.24 + 0.75 * absf(cos(8 * drop)) * (1 - drop), -0.85)
	_bubble.hide()
	_cheer.position = Vector3.UP * (2.68 if back == 1 else 1.55)
	_cheer.visible = back > 0
	_cheer.text = FETCH_LINES[species_id][0]
	if run.caught != "":
		_cheer.text = "Got it!" if run.mode == PetFetch.OFF else "Caught! %d in a row." % run.streak
		if run.caught != player:
			_cheer.text = "You two! %d in a row." % run.streak
	elif age > center + PetFetch.width(run):
		_cheer.text = FETCH_LINES[species_id][1]
	if run.find != "":
		_cheer.text += "\n" + run.find + "!"


func clear_prompt(prompt: VerbPrompt) -> void:
	if _cheer == null or not _cheer.visible or not prompt.visible:
		return
	var camera := prompt.label_camera
	var box := _cheer.box_on(camera)
	box.position += prompt.label_origin
	var cover := prompt.get_rect().grow(10)
	if box.intersects(cover):
		var lift := (box.end.y - cover.position.y) * ZoomLabel.view_height_m(camera, _cheer.global_position) / camera.get_viewport().get_visible_rect().size.y
		_cheer.global_position += camera.global_basis.y * lift
