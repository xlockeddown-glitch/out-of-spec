class_name MeetingsView
extends Node3D

static var _models: Dictionary[String, Mesh] = {}
var farm: Node
var day: int = -1
var groups: Array[Dictionary] = []
var _near: Array[Dictionary] = []
var _last := Vector2.INF
var _asking: bool = false


func _ready() -> void:
	GameClock.day_started.connect(_layout.unbind(1))
	GameState.world_seed_changed.connect(_layout)
	for changed: Signal in [GameState.structures_changed, GameState.crops_changed, GameState.stone_changed, GameState.terrain_changed]:
		changed.connect(_cover)
	_layout()


# Keep the rounded models and their colours, with one surface per family.
static func _model(spec: Dictionary) -> Mesh:
	var key: String = spec.animal
	if not _models.has(key):
		var path: String = GameState.animal_group("dome_" + key).model_path
		var source := MapFillNear._model((load(CuteLook.model_path(path)) as PackedScene).instantiate())
		var arrays := source.surface_get_arrays(0)
		# Merge nearby points while retaining each face's smooth normals and colours.
		var step: float = {"goat": 0.86, "hen": 0.64, "rabbit": 0.72}[key]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var sums: Dictionary[Vector3, Vector4] = {}
		for point: Vector3 in vertices:
			var cell := (point / step).round()
			sums[cell] = sums.get(cell, Vector4.ZERO) + Vector4(point.x, point.y, point.z, 1)
		for i: int in vertices.size():
			var sum := sums[(vertices[i] / step).round()]
			vertices[i] = Vector3(sum.x, sum.y, sum.z) / sum.w
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i: int in range(0, indices.size(), 3):
			var a := vertices[indices[i]]
			var b := vertices[indices[i + 1]]
			var c := vertices[indices[i + 2]]
			if a != b and b != c and a != c:
				kept.append_array(indices.slice(i, i + 3))
		arrays[Mesh.ARRAY_INDEX] = kept
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, source.surface_get_material(0))
		_models[key] = mesh
	return _models[key]


func _layout() -> void:
	for old: Dictionary in groups:
		old.node.free()
	day = GameClock.get_day_index()
	groups = Meetings.for_day(GameState.world_seed, day)
	for m: Dictionary in groups:
		var spec: Dictionary = Meetings.KINDS[m.kind]
		var drawing := MultiMeshInstance3D.new()
		drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = _model(spec)
		batch.instance_count = spec.count
		drawing.multimesh = batch
		add_child(drawing)
		drawing.visible = false
		m.node = drawing
		m.poses = []
		m.size = GameState.animal_group("dome_" + spec.animal).model_scale
		m.shown = float(spec.night == GameState.forage_night())
		m.wait = 0.0
		if m.kind in ["lookout", "far_hen"]:
			var stone := RoundKit.node(drawing, "Stone", "meeting_" + m.kind, _rock.bind(m.kind))
			stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.stone = stone
	_cover()


static func _rock(kit: RoundKit, kind: String) -> void:
	kit.can(1.0, 0.82, 0.35, Color("#da9361") if kind == "far_hen" else Color("#90829c"))


func _cover() -> void:
	for m: Dictionary in groups:
		m.covered = GameState.meeting_covered(m.at)
	_last = Vector2.INF


func target() -> Dictionary:
	var who := GameState.local_player_id
	var at := ClaimCase.foot_of(GameState, who)
	for m: Dictionary in _near:
		var spec: Dictionary = Meetings.KINDS[m.kind]
		if m.covered or m.shown < 1 or spec.night != GameState.forage_night() or GameState.met_today(m.id, who):
			continue
		if at.distance_to(m.at) <= Forage.REACH_M + spec.radius:
			var words: Dictionary = DataManager.get_value(&"animals", "meetings/" + m.kind)
			return {"at": ForageView._ground(m.at), "verb": words.name + "  " + words.verb,
				"action": &"interact", "meeting": m, "day": day}
	return {}


func meet(use: Dictionary) -> String:
	if _asking:
		return ""
	_asking = true
	var m: Dictionary = use.meeting
	var answer: String = await FarmCommands.request(&"meet_animal", [m.id, use.day])
	_asking = false
	var lines: Array = DataManager.get_value(&"animals", "meetings/" + m.kind + "/lines")
	if is_inside_tree() and lines.any(func(line: String) -> bool: return answer.begins_with(line)):
		var above: Vector3 = m.poses.front().origin if not m.poses.is_empty() else ForageView._ground(m.at)
		var puff := RoundKit.node(self, "Puff", "meeting_puff", _puff, above + Vector3.UP * 1.9)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tween := puff.create_tween()
		if GameSettings.reduced_effects():
			tween.tween_interval(0.6)
		else:
			tween.tween_property(puff, "position:y", 0.55, 0.8).as_relative()
			tween.parallel().tween_property(puff, "scale", Vector3.ONE * 0.02, 0.45).set_delay(0.35)
		tween.tween_callback(puff.queue_free)
	return answer


static func _puff(kit: RoundKit) -> void:
	for i: int in [-1, 1]:
		kit.ball(Vector3(0.28, 0.46, 0.25), Color("#ff93a4"), Vector3.RIGHT * i * 0.09, Vector3.BACK * -i * 35, 8)


func _process(delta: float) -> void:
	var who := GameState.local_player_id
	var foot := ClaimCase.foot_of(GameState, who)
	var seat: RoverController = farm.rover_node_for_id(CoopWalkers.riding_rover(who))
	if seat == null:
		seat = farm._rover
	var here := foot if foot.is_finite() else Vector2(seat.global_position.x, seat.global_position.z)
	if _last.distance_to(here) > 2:
		_last = here
		_near.clear()
		for m: Dictionary in groups:
			if not m.covered and here.distance_to(m.at) <= 60:
				_near.append(m)
			else:
				m.node.visible = false
	var cars: Array[RoverController] = farm.other_rover_nodes()
	cars.append(farm._rover)
	for m: Dictionary in _near:
		var distance := here.distance_to(m.at)
		var wanted: bool = Meetings.KINDS[m.kind].night == GameState.forage_night()
		if m.shown != float(wanted):
			var camera := get_viewport().get_camera_3d()
			if distance <= 12 and camera != null and camera.is_position_in_frustum(ForageView._ground(m.at)):
				m.wait += delta
				if m.wait >= 20:
					m.shown = move_toward(m.shown, float(wanted), minf(delta, m.wait - 20) * 1.5)
			else:
				m.shown = float(wanted)
		else:
			m.wait = 0.0
		m.node.visible = m.shown > 0 and distance <= 60
		if m.node.visible:
			_pose(m, foot, cars)


func _pose(m: Dictionary, foot: Vector2, cars: Array[RoverController]) -> void:
	var still := GameSettings.reduced_effects()
	var minutes := 0.0 if still else GameClock.get_hour() * 60.0
	var home: Vector2 = m.at
	var look := not still and foot.distance_to(home) <= 6 and not GameState.met_today(m.id, GameState.local_player_id)
	var batch: MultiMesh = m.node.multimesh
	m.poses.clear()
	var aside := 0.0
	var side := Vector2.RIGHT
	for car: RoverController in cars:
		var away := home - Vector2(car.global_position.x, car.global_position.z)
		if car.visible and away.length() < 8:
			side = Vector2(car.global_basis.x.x, car.global_basis.x.z).normalized()
			if away.dot(side) < -0.1:
				side = -side
			aside = 1.0 - smoothstep(4.6, 8.0, away.length())
			break
	if m.has("stone"):
		m.stone.transform = Transform3D(FarmEdges._lie(home).scaled_local(Vector3.ONE * m.shown), ForageView._ground(home))
	for i: int in batch.instance_count:
		var time := minutes
		var size: float = m.size * m.shown
		var lift := 0.0
		var shape := Vector3.ONE
		var tilt := 0.0
		var offset := Vector2.ZERO
		match m.kind:
			"chicks":
				time -= i * 1.6
				if i > 0:
					size *= 0.34
				if i == 3 and not still:
					var pause := fposmod(minutes, 8)
					time -= minf(pause, maxf(0, 3 - pause))
			"file":
				time -= i * 2.7
			"pair":
				offset.x = i * 0.95
				if int(minutes / 5) % 2 == i:
					shape.y = 0.69 + 0.05 * sin(minutes * 4)
			"night_rabbits":
				time -= i * 8
				if not still:
					lift = absf(sin(time * PI)) * 0.23
			"sleepers":
				offset.x = i * 0.86
				shape.y = 0.58 + 0.025 * sin(minutes * 0.7)
				tilt = (i * 2 - 1) * 0.14
		var at := Meetings.at_time(m, time) + offset
		var facing := Vector2.UP
		if Meetings.KINDS[m.kind].radius > 0:
			facing = (Meetings.at_time(m, time + 0.1) - at).normalized()
		elif m.has("stone"):
			facing = facing.rotated(0.9 * smoothstep(0.5, 0.95, sin(time * 0.5)))
			lift = 0.35 * m.shown * (1 - smoothstep(0.4, 0.8, aside))
		if aside > 0:
			var row := (i - (batch.instance_count - 1) * 0.5) * 1.45
			at = at.lerp(home + side * 2.3 + side.orthogonal() * row, aside)
			if not still:
				lift += absf(sin(aside * TAU)) * 0.36
		elif look:
			facing = foot - at
		var spin := Basis(Vector3.UP, atan2(-facing.x, -facing.y))
		var pose := FarmEdges._lie(at) * spin * Basis(Vector3.BACK, tilt)
		var transform_at := Transform3D(pose.scaled_local(shape * size), ForageView._ground(at) + Vector3.UP * lift)
		m.poses.append(transform_at)
		batch.set_instance_transform(i, transform_at)
