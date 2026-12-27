class_name MiningEffects
extends Node3D
## The marker belongs to the clickable. The short performance outlives the deposit.
const HONEY := Color("#ffbc61")
const CREAM := Color("#fff4bf")
var model: WalkerModel
var phase: String
var age: float = 0
var piece: Node3D
var halves: Array[Node3D] = []
var _chips: Node3D
var _stars: Node3D
var _beats: Array[float] = []


static func mark(click: Clickable, shine: bool, row: Dictionary) -> void:
	var marker: Node3D = click.get_node_or_null(^"Shine")
	if shine and marker == null:
		var made := MiningEffects.new()
		made.name = "Shine"
		click.add_child(made)
		made.position.y = -0.27
		# It stays all day, so it is one glowing drawing and no lamp: a cave may hold a few.
		made._stars = RoundKit.node(made, "Glow", "mining_shine", func(k: RoundKit) -> void:
			_heart(k, RoundKit.GLOW)
			for i: int in 4:
				var at: Vector3 = _star_at(i)
				k.square_box(Vector3(0.2, 0.07, 0.07), CREAM, at, RoundKit.GLOW)
				k.square_box(Vector3(0.07, 0.26, 0.07), CREAM, at, RoundKit.GLOW))
		marker = made
	if marker != null:
		marker.visible = shine
		marker.set_process(shine and not GameSettings.reduced_effects())
	click.hint = "Something is shining in here. Mine %s." % row.display_name if shine else (
			"Mine %s · Hand Mining %d" % [row.display_name, int(row.min_level)])


static func _heart(k: RoundKit, kind: int) -> void:
	k.box(Vector3(0.4, 0.7, 0.4), HONEY, Vector3.ZERO, Vector3(9, 32, -16), 0.13, -1.0, kind)
	k.box(Vector3(0.2, 0.5, 0.2), CREAM, Vector3(-0.2, -0.1, 0), Vector3(0, 24, 23), -1.0, -1.0, kind)
	k.ball(Vector3(0.25, 0.18, 0.25), CREAM, Vector3(0.1, 0.3, 0), Vector3.ZERO, 12, kind)


static func _star_at(i: int) -> Vector3:
	return Vector3(0.42 * cos(i * 1.7), 0.2 + 0.17 * i, 0.36 * sin(i * 1.7))


## The prize inside a split deposit, with its own lamp for the moment it shows.
func _jewel() -> void:
	piece = RoundKit.node(self, "Heart", "mining_heart", func(k: RoundKit) -> void:
		_heart(k, RoundKit.MATTE))
	_stars = RoundKit.node(self, "Stars", "mining_stars", func(k: RoundKit) -> void:
		for i: int in 4:
			var at: Vector3 = _star_at(i)
			k.box(Vector3(0.18, 0.06, 0.06), CREAM, at)
			k.box(Vector3(0.06, 0.24, 0.06), CREAM, at))
	var light := OmniLight3D.new()
	light.light_color = HONEY
	light.omni_range = 1.8
	light.light_energy = 1.35
	light.position.y = 0.55
	add_child(light)


func begin(miner: WalkerModel, pose: String, kind: String, at: Vector3, mode: int = 0) -> void:
	model = miner
	position = at
	phase = pose
	if pose in MiningBar.STYLES:
		# The host calls the last swing only after it has paid.
		var bar := MiningBar.new(pose, mode)
		var start: float = 0
		while bar.index < MiningBar.BEATS[pose].size() - 1:
			_beats.append(start + bar.target() / bar.pace - 0.38)
			start += bar.duration() / bar.pace
			bar.index += 1
		phase = "ready"
	if phase != "ready" and not GameSettings.reduced_effects():
		_chips = RoundKit.node(self, "Chips", "pick_chips_" + kind, func(k: RoundKit) -> void:
			for i: int in 6:
				k.box(Vector3.ONE * 0.1, CrawlMarks.PAINT[kind], Vector3(cos(i), i * 0.08, sin(i)), Vector3(20, 32 * i, 38)))
	if pose == "split":
		_jewel()
		for side: int in [-1, 1]:
			var half := MeshInstance3D.new()
			half.mesh = CrawlMarks.ore(kind)
			half.scale.x = 0.55
			add_child(half)
			halves.append(half)
	_process(0)


func _process(delta: float) -> void:
	age += delta
	var still: bool = GameSettings.reduced_effects()
	if _stars != null and not still:
		_stars.position.y = 0.13 * sin(age * 2.8)
		_stars.rotation.y = age * 0.9
	if phase == "":
		return
	var limit: float = 10.0 if phase == "ready" else (2.4 if phase == "split" else 0.85)
	if not is_instance_valid(model) or age > limit or (
			model.global_position.distance_to(global_position) > WalkAreaScene.REACH_M + CoopWalkers.AREA_SLACK_M):
		stop()
		return
	if not still:
		for beat: float in _beats:
			if age >= beat and age < beat + 0.78:
				model.mine_pose("hit", age - beat, global_position)
				return
	model.mine_pose(phase, age, global_position)
	var t: float = age - 0.38
	if _chips != null:
		_chips.visible = not still and t > 0 and t < 0.45
		_chips.position.y = 0.35 + t * (3.0 - 8 * t)
		_chips.scale = Vector3.ONE * clampf(t * 2.5, 0.1, 1)
	if phase == "split":
		var spread: float = 1.0 if still else smoothstep(0, 0.42, t)
		piece.position.y = 0.2 + 0.5 * spread
		_stars.visible = spread > 0.3
		for i: int in 2:
			halves[i].position.x = (2 * i - 1) * (0.17 + 0.34 * spread)
			halves[i].rotation.z = (1 - 2 * i) * 0.32 * spread


func skip() -> bool:
	if phase != "split" or age < 1:
		return false
	stop()
	return true


func stop() -> void:
	if is_instance_valid(model):
		model.put_away_pick()
	hide()
	set_process(false)
	queue_free()
