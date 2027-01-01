class_name OldShapesView
extends Node3D

var pieces: Array[MeshInstance3D] = []
var patches: Array[MeshInstance3D] = []
var lamps: Array[MeshInstance3D] = []
var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var forage: ForageView
var glimmer: MeshInstance3D
var day: int
var rare_rate: float = 1.0

func _ready() -> void:
	var bed := RoundKit.node(self, "SandBed", "sand_bed", _bed, ForageView._ground(OldShapes.BED))
	var sign := Label3D.new()
	sign.text = "OLD SHAPES"
	sign.rotation.x = -PI / 2
	sign.position = Vector3(0, 0.113, 0.82)
	sign.pixel_size = 0.005
	sign.modulate = CrockeryView.CREAM
	bed.add_child(sign)
	for i: int in 12:
		pieces.append(RoundKit.node(bed, "Stone", "shape%d" % i, stone.bind(i), _place(i)))
	for slot: int in 3:
		var p := Vector3(0.97 + slot * 0.18, 0.09, 0.78)
		lamps.append(RoundKit.node(bed, "Lamp", "sand_light", func(k: RoundKit) -> void: k.ball(Vector3(0.16, 0.11, 0.16), CrockeryView.HONEY), p))
		patches.append(MeshInstance3D.new())
		add_child(patches.back())
	for changed: Signal in [GameState.old_shapes_changed, GameState.farm_loaded, GameState.world_seed_changed, GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed]:
		changed.connect(refresh)
	GameState.skill_leveled.connect(_level_up)
	GameSettings.bus().reduced_effects_changed.connect(refresh.unbind(1))
	gone = ClearedSpots.of(self, 3, func() -> Dictionary: return OldShapes.today(GameState.old_shapes, day),
		func(slot: int) -> Node3D: return patches[slot])
	refresh()

static func _place(i: int) -> Vector3:
	return Vector3((i % 4 - 1.5) * 0.71, 0.09, (i / 4 - 1) * 0.52 - 0.12)

static func stone(k: RoundKit, index: int) -> void:
	for i: int in 48:
		if ShapeBar.ART[index][i] == "#":
			k.ball(Vector3(0.077, 0.059, 0.095), CrockeryView.PAINT[index], Vector3((i % 12 - 5.5) * 0.052, 0.018, (i / 12 - 1.5) * 0.077))

func _bed(k: RoundKit) -> void:
	k.box(Vector3(3, 0.14, 2), CrockeryView.CREAM, Vector3(0, 0.01, 0), Vector3.ZERO, 0.25)
	k.box(Vector3(1.6, 0.04, 0.3), CrockeryView.WOOD, Vector3(0, 0.09, 0.82))
	for i: int in 12:
		k.ball(Vector3(0.67, 0.025, 0.46), CrockeryView.WOOD, _place(i) - Vector3.UP * 0.015)

func _patch(k: RoundKit, done: bool) -> void:
	k.ball(Vector3(1.6, 0.39, 1.6), CrockeryView.CREAM)
	for i: int in 12:
		k.ball(Vector3(0.19, 0.19, 0.19), CrockeryView.WOOD, Vector3(0.7, 0.09, 0).rotated(Vector3.UP, i * TAU / 12))
	if done:
		k.ball(Vector3(1, 0.2, 0.8), CrockeryView.SEA, Vector3.UP * 0.17)
	var pole := Vector3(0.95, 0, 0) if done else Vector3.UP * 1.15
	var foot := Vector3(-0.46, 0.2, -0.32)
	k.rod(foot, foot + pole, 0.045, CrockeryView.INK)
	k.box(Vector3(0.54, 0.36, 0.1), CrockeryView.CORAL, foot + pole + (Vector3(0, 0, 0.17) if done else Vector3(0.22, -0.15, 0)), Vector3(90 if done else 0, 0, 0))

func _level_up(who: String, skill: String, _level: int) -> void:
	if who == GameState.local_player_id and skill == "archaeology" and rare_rate != GameState.skill_perk("rare_shape", GameState.local_player_id):
		refresh()

func refresh() -> void:
	rare_rate = GameState.skill_perk("rare_shape", GameState.local_player_id)
	day = GameClock.get_day_index()
	var book := OldShapes.today(GameState.old_shapes, day)
	var found: Array = book.get("found", [])
	for i: int in 12:
		pieces[i].visible = OldShapes.NOTES.keys()[i] in found
	left.clear()
	if glimmer:
		glimmer.hide()
		glimmer.queue_free()
		glimmer = null
	var sites := OldShapes.sites(GameState.world_seed, day)
	for slot: int in 3:
		lamps[slot].visible = found.size() >= 4 * (slot + 1)
		var patch := patches[slot]
		patch.visible = slot < sites.size() and OldShapes.open(GameState, sites[slot])
		if patch.visible:
			patch.position = ForageView._ground(sites[slot])
			patch.quaternion = Quaternion(Vector3.UP, ForageView.lean(sites[slot]))
			var done: bool = slot in book.get("done", {}).get(GameState.local_player_id, [])
			patch.mesh = RoundKit.made("sand_patch" + str(done), _patch.bind(done))
			if not done:
				left[slot] = sites[slot]
				if forage and OldShapes.layer(GameState.world_seed, day, slot, 1, false, rare_rate) == 3:
					glimmer = forage._shimmer(sites[slot])
					glimmer.position.y += 0.6
	gone.tidy()

func target() -> Dictionary:
	var who := GameState.local_player_id
	for slot: int in left:
		if OldShapes.near(GameState, who, left[slot]):
			var level := GameState.skill_level("archaeology", who)
			var band := OldShapes.layer(GameState.world_seed, day, slot, level, false, rare_rate)
			var quick: bool = band < 3 and level >= OldShapes.MASTER[band] and MinigameSettings.mode() != MinigameSettings.Mode.OFF
			return {"shape": slot, "at": patches[slot].position, "action": &"interact", "mastered": quick, "verb": OldShapes.VERBS[band] + (" (hold to play)" if quick else "")}
	return {}
