class_name MeetingsView
extends Node3D

const CATCH_UP: float = 0.25
# Radians between neighbours on their circle.
const GAPS: Dictionary[String, float] = {"file": 0.707, "chicks": 0.419, "night_rabbits": TAU / 3}
const STONE_HEIGHT := 0.35
const Models: GDScript = preload("res://scripts/world/meeting_models.gd")
const EDGES: Array[Vector2] = [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
## How fast a line may swing round to the far side of a rover.
const SWING_RAD_S := 3.0

var farm: Node
var day: int = -1
var groups: Array[Dictionary] = []
var _near: Array[Dictionary] = []
var _last := Vector2.INF
var _asking: bool = false
var _patches: MultiMeshInstance3D
var _patch_poses: Array[Transform3D] = []


func _ready() -> void:
	var plane := PlaneMesh.new()
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color = Color(0, 0, 0, 0.65)
	shade.albedo_texture = CuteLook._blob_texture()
	shade.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	plane.material = shade
	_patches = _batch(self, plane, 0)
	GameState.world_seed_changed.connect(_layout)
	for changed: Signal in [GameState.structures_changed, GameState.crops_changed, GameState.stone_changed, GameState.terrain_changed]:
		changed.connect(_cover)
	_layout()


static func _batch(parent: Node3D, mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var drawing := MultiMeshInstance3D.new()
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = count
	drawing.multimesh = batch
	parent.add_child(drawing)
	return drawing


func _layout() -> void:
	_near.clear()
	for old: Dictionary in groups:
		old.node.free()
	day = GameClock.get_day_index()
	groups = Meetings.for_day(GameState.world_seed, day)
	var total := 0
	for m: Dictionary in groups:
		var spec: Dictionary = Meetings.KINDS[m.kind]
		total += spec.count
		var birds: bool = m.kind == "chicks"
		var kind: String = "sleepers" if m.kind == "sleepers" else spec.animal
		var mesh: ArrayMesh = Models.model(Callable(Models, kind))
		var drawing := _batch(self, mesh, 1 if birds else spec.count)
		if birds:
			m.chicks = _batch(drawing, Models.model(Models.chick), spec.count - 1)
		drawing.visible = false
		m.node = drawing
		m.poses = []
		m.size = GameState.animal_group("dome_" + spec.animal).model_scale
		m.patch_radius = {"goat": 7.4, "hen": 6.0, "rabbit": 8.1}[spec.animal]
		m.shown = float(spec.night == GameState.forage_night())
		m.wait = 0.0
		m.side = Vector2.ZERO
		m.row = Vector2.RIGHT
		m.paused = 0.0
		m.turn = 0.0
		m.swing = 0.0
		m.aside = 0.0
		m.sway = 0.0
		m.sway_left = 0.0
		m.hop = 1.0
		m.prev = -1.0
		if m.kind in ["lookout", "far_hen"]:
			var stone := RoundKit.node(drawing, "Stone", "meeting_" + m.kind, _rock.bind(m.kind))
			stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.stone = stone
	_patches.multimesh.instance_count = total
	_patches.multimesh.visible_instance_count = 0
	_cover()
	# A new day's groups that are in view grow in. Yesterday's shrank away before this call.
	var camera := get_viewport().get_camera_3d()
	for m: Dictionary in groups:
		if m.shown > 0 and _in_view(camera, m):
			m.shown = 0.0
			m.wait = 20.0


static func _rock(kit: RoundKit, kind: String) -> void:
	var tint := Color("#da9361") if kind == "far_hen" else Color("#90829c")
	# Leave a level crown wide enough for the hooves in any direction.
	var rows: Array[PackedVector3Array] = []
	var phase := 1.7 if kind == "lookout" else 0.0
	for step: Vector2 in [Vector2(0.92, -0.15), Vector2(1.04, 0.05), Vector2(0.97, 0.2),
			Vector2(0.82, 0.29), Vector2(0.62, STONE_HEIGHT), Vector2(0, STONE_HEIGHT)]:
		var row := PackedVector3Array()
		for i: int in 18:
			var angle := i * TAU / 18
			var reach := step.x * (1 + 0.11 * sin(angle * 3 + phase) + 0.05 * cos(angle * 5))
			var bump := 0.06 * sin(angle * 2 + phase) if step.x > 0.7 else 0.0
			row.append(Vector3(cos(angle) * reach, step.y + bump, sin(angle) * reach * 0.94))
		rows.append(row)
	var base := tint.darkened(0.28)
	kit.skin(rows, [base, base, tint.darkened(0.09), tint, tint])
	kit.ball(Vector3(0.5, 0.39, 0.57), tint, Vector3(0.88, 0.02, 0.33), Vector3.ZERO, 8)


## Whether any of the group's ground, with room for the whole line, is on screen.
func _in_view(camera: Camera3D, m: Dictionary) -> bool:
	if camera == null:
		return false
	var room: float = Meetings.KINDS[m.kind].radius + 3.5
	for edge: Vector2 in EDGES:
		if camera.is_position_in_frustum(ForageView._ground(m.at + edge * room)):
			return true
	return false


func _cover() -> void:
	for m: Dictionary in groups:
		m.covered = GameState.meeting_covered(m.at)
	_last = Vector2.INF


func target() -> Dictionary:
	if day != GameClock.get_day_index():
		return {}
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
		puff(self, above + Vector3.UP * 1.9)
	return answer


static func puff(parent: Node3D, at: Vector3) -> void:
	var cloud := RoundKit.node(parent, "Puff", "meeting_puff", _puff, at)
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tween := cloud.create_tween()
	if GameSettings.reduced_effects():
		tween.tween_interval(0.6)
	else:
		tween.tween_property(cloud, "position:y", 0.55, 0.8).as_relative()
		tween.parallel().tween_property(cloud, "scale", Vector3.ONE * 0.02, 0.45).set_delay(0.35)
	tween.tween_callback(cloud.queue_free)


static func _puff(kit: RoundKit) -> void:
	for i: int in [-1, 1]:
		kit.ball(Vector3(0.28, 0.46, 0.25), Color("#ff93a4"), Vector3.RIGHT * i * 0.09, Vector3.BACK * -i * 35, 8)


func _process(delta: float) -> void:
	var who := GameState.local_player_id
	var foot := ClaimCase.foot_of(GameState, who)
	var seat: Node3D = CoopWalkers.vehicle(CoopWalkers.riding_rover(who), farm.rover_node_for_id).node
	if seat == null:
		seat = farm._rover
	var here := foot if foot.is_finite() else Vector2(seat.global_position.x, seat.global_position.z)
	if _last.distance_to(here) > 2:
		_last = here
		_near.clear()
		for m: Dictionary in groups:
			if not m.covered and here.distance_to(m.at) <= 58:
				_near.append(m)
			else:
				m.node.visible = false
	# A guest follows the host's date without a day_started signal.
	var changing := day != GameClock.get_day_index()
	var cars: Array[RoverController] = farm.other_rover_nodes()
	cars.append(farm._rover)
	_patch_poses.clear()
	for m: Dictionary in _near:
		var wanted: bool = not changing and Meetings.KINDS[m.kind].night == GameState.forage_night()
		if m.shown != float(wanted):
			var camera := get_viewport().get_camera_3d()
			if _in_view(camera, m):
				m.wait += delta
				if m.wait >= 20:
					m.shown = move_toward(m.shown, float(wanted), minf(delta, m.wait - 20) * 1.5)
			else:
				m.shown = float(wanted)
		else:
			m.wait = 0.0
		m.node.visible = m.shown > 0
		if m.node.visible:
			_pose(m, foot, cars, delta)
	# Pack visible patches together so all the meetings share a single draw.
	for i: int in _patch_poses.size():
		_patches.multimesh.set_instance_transform(i, _patch_poses[i])
	_patches.multimesh.visible_instance_count = _patch_poses.size()
	if changing and not _near.any(func(m: Dictionary) -> bool: return m.node.visible):
		_layout()


func _pose(m: Dictionary, foot: Vector2, cars: Array[RoverController], delta: float) -> void:
	var still := GameSettings.reduced_effects()
	var clock := 0.0 if still else GameClock.get_hour() * 60.0
	var home: Vector2 = m.at
	var look := not still and foot.distance_to(home) <= 6 and not GameState.met_today(m.id, GameState.local_player_id)
	look = look and absf(CoopWalkers.out[GameState.local_player_id][4]) <= CoopWalkers.STOPPED_MPS
	var batch: MultiMesh = m.node.multimesh
	m.poses.clear()
	var aside := 0.0
	var wanted_side: Vector2 = m.side
	var closest := 8.0
	for car: RoverController in cars:
		var away := home - Vector2(car.global_position.x, car.global_position.z)
		if car.visible and away.length() < closest:
			closest = away.length()
			wanted_side = Vector2(car.global_basis.x.x, car.global_basis.x.z).normalized()
			aside = 1.0 - smoothstep(4.6, 8.0, closest)
			# Keep the side already taken, so turning the car or a nearer car never throws the line across.
			if aside > 0 and wanted_side.dot(m.side) < 0:
				wanted_side = -wanted_side
			if away.dot(wanted_side) < -0.1:
				wanted_side = -wanted_side
	if aside <= 0:
		m.side = Vector2.ZERO
		m.row = Vector2.RIGHT
		m.turn = 0.0
	elif m.side == Vector2.ZERO:
		m.side = wanted_side
	else:
		m.side = Vector2.from_angle(move_toward_angle(m.side.angle(), wanted_side.angle(), SWING_RAD_S * delta))
	var side: Vector2 = m.side
	# A walking group stands still while someone waits close by or a car is near. Afterward it walks
	# a little faster until it is back where the clock puts it, so friends see it in one place again.
	var step := fposmod(clock - m.prev, 1440.0) if m.prev >= 0 else 0.0
	# Sleep, a loaded save or reduced effects switching moves the clock far in one frame.
	var leapt: bool = m.prev < 0 or absf(wrapf(clock - m.prev, -720, 720)) >= 30
	if step > 720:
		step = 0.0  # A guest's clock can step back a little. That is not a whole day.
	m.prev = clock
	var waits: bool = Meetings.KINDS[m.kind].radius > 0 and (look or aside > 0)
	if waits and step < 30:
		m.paused = fposmod(m.paused + step, 24.0)
	elif not waits:
		m.paused = maxf(0, m.paused - step * CATCH_UP)
	m.hop = move_toward(m.hop, 0.0 if waits else 1.0, delta * 5)
	# They hop aside only while the car comes or goes, and stand on the ground beside a parked one.
	# Several draws can pass between moves of the car.
	m.sway_left = 0.1 if absf(aside - m.aside) > 0.02 * delta else maxf(0.0, m.sway_left - delta)
	m.sway = move_toward(m.sway, 1.0 if m.sway_left > 0 else 0.0, delta * 5)
	m.aside = aside
	if Meetings.KINDS[m.kind].radius > 0:
		if aside > 0:
			var middle_lag: float = GAPS[m.kind] * (Meetings.KINDS[m.kind].count - 1) * 0.5
			var circle: float = (clock - m.paused) * TAU / 24 - middle_lag
			# Keep turning the way it began, but never carry more than most of a lap.
			m.turn += angle_difference(circle + m.turn, side.angle())
			if absf(m.turn) > TAU * 0.75:
				m.turn -= signf(m.turn) * TAU
		m.swing = m.turn * aside if leapt else move_toward_angle(m.swing, m.turn * aside, SWING_RAD_S * delta)
	var minutes: float = clock - m.paused
	if m.has("stone"):
		m.stone.transform = Transform3D(FarmEdges._lie(home).scaled_local(Vector3.ONE * m.shown), ForageView._ground(home))
	var count: int = Meetings.KINDS[m.kind].count
	for i: int in count:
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
				offset.x = i * 0.94
				if int(minutes / 5) % 2 == i:
					shape.y = 0.69 + 0.05 * sin(minutes * 4)
			"night_rabbits":
				time -= i * 8
				if not still:
					lift = absf(sin(time * PI)) * 0.23 * m.hop
			"sleepers":
				offset.x = i * 0.94
				shape.y = 0.58 + 0.025 * sin(minutes * 0.7)
				tilt = (i * 2 - 1) * 0.14
		var at := Meetings.at_time(m, time) + offset
		var facing := Vector2.UP
		if Meetings.KINDS[m.kind].radius > 0:
			facing = (Meetings.at_time(m, time + 0.1) - at).normalized()
		elif m.has("stone"):
			facing = facing.rotated(0.9 * smoothstep(0.5, 0.95, sin(time * 0.5)))
			lift = STONE_HEIGHT * m.shown * (1 - smoothstep(0.65, 0.9, aside))
		if aside > 0 or m.swing != 0:
			# Swing a whole line together. Straight interpolation can cross the followers.
			var middle := (count - 1) * 0.5
			if Meetings.KINDS[m.kind].radius > 0:
				var lag := (minutes - time) * TAU / 24
				var gap: float = GAPS[m.kind]
				var circle := minutes * TAU / 24 - gap * middle
				var angle: float = circle + m.swing
				var spread := lerpf(gap * middle - lag, (middle - i) * 0.55, aside)
				at = home + Vector2.from_angle(angle + spread) * lerpf(at.distance_to(home), 3.0, aside)
			else:
				# Face the way the row already runs, so the pair never swaps places.
				var axis := side.orthogonal()
				if axis.dot(m.row) < 0:
					axis = -axis
				m.row = axis
				var row := Vector2.RIGHT.slerp(axis, aside) * (i - middle)
				at = home + side * 2.3 * aside + row * 0.94 + Vector2.RIGHT * middle * 0.94 * (1 - aside)
			if not still:
				lift += absf(sin(aside * TAU)) * 0.36 * m.sway
		elif look:
			facing = foot - (home + Vector2.RIGHT * 0.47 if m.kind == "sleepers" else at)
		var spin := Basis(Vector3.UP, atan2(-facing.x, -facing.y))
		var slope := FarmEdges._lie(at)
		if not GameState.dug.is_empty():
			slope.x.y = ForageView._ground(at + Vector2.RIGHT * 0.5).y - ForageView._ground(at - Vector2.RIGHT * 0.5).y
			slope.z.y = ForageView._ground(at + Vector2.DOWN * 0.5).y - ForageView._ground(at - Vector2.DOWN * 0.5).y
		var pose := slope * spin * Basis(Vector3.BACK, tilt)
		var ground := ForageView._ground(at)
		var transform_at := Transform3D(pose.scaled_local(shape * size), ground + Vector3.UP * lift)
		m.poses.append(transform_at)
		# Only the stone raises the shadow. Feet can hop above it.
		var chick: bool = m.kind == "chicks" and i > 0
		var radius: float = 8.5 if chick else m.patch_radius
		if m.has("stone") and home.distance_to(at) < 0.65 * m.shown:
			ground.y += STONE_HEIGHT * m.shown
		ground.y += CuteLook.BLOB_LIFT_M
		_patch_poses.append(Transform3D(slope.scaled_local(Vector3.ONE * radius * size), ground))
		if chick:
			m.chicks.multimesh.set_instance_transform(i - 1, transform_at)
		else:
			batch.set_instance_transform(i, transform_at)


static func move_toward_angle(from: float, to: float, most: float) -> float:
	var gap := angle_difference(from, to)
	return to if absf(gap) <= most else from + signf(gap) * most
