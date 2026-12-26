class_name SurveyNailsView
extends Node3D

signal message(line: String)

const Art: GDScript = preload("res://scripts/world/survey_nails_art.gd")
const DIG: String = "Dig up the nail"
const NEXT: String = "A new day! Yesterday's nails have closed."
const TICK := preload("res://assets/sounds/place_thump.wav")
const HUM := preload("res://assets/sounds/place_hum.wav")
var sound := AudioStreamPlayer.new()
var lamps := MeshInstance3D.new()
var thread := MeshInstance3D.new()
var names := ZoomLabel.new()
var hook: MeshInstance3D
var nails: Array[MeshInstance3D] = []
var sites: Array[Vector2] = []
var day: int = -1
var ids: String = ""
var nearest: int = -1
var _last_layout: Array = []
var level: int = 0
var sample_in: float = 0.0
var tick_in: float = 0.0
var pending: Array[int] = []
var asking: bool = false


func _ready() -> void:
	name = "LostNails"
	process_mode = PROCESS_MODE_ALWAYS
	add_child(sound)
	add_child(lamps)
	lamps.rotation.y = PI / 4
	lamps.hide()
	var post := _stand("Post", SurveyNails.POST, Vector3(0.62, 1.9, 0.62), Art.post)
	hook = RoundKit.node(post, "Finder", "survey_finder", Art.finder, Vector3(0, 1.53, 0.44), Vector3(0, 180, 0))
	var sign := ZoomLabel.new()
	sign.text = "LOST NAILS"
	sign.font_size = 56
	sign.pixel_size = 0.007
	sign.position = Vector3(0.16, 2.42, 0.36)
	ZoomLabel.dress(sign, Art.CREAM)
	sign.add_to_group(ZoomLabel.GROUP)
	post.add_child(sign)
	var board := _stand("Board", SurveyNails.BOARD, Vector3(3.6, 2.95, 0.68), Art.board)
	thread.transform = RoundKit.pose(Vector3(0, 1.98, 0), Art.TILT)
	board.add_child(thread)
	names.position = Vector3(0, 3.94, 0)
	names.font_size = 40
	names.pixel_size = 0.008
	ZoomLabel.dress(names, Art.BRASS)
	names.add_to_group(ZoomLabel.GROUP)
	board.add_child(names)
	for i: int in SurveyNails.COUNT:
		var nail := RoundKit.node(self, "Nail%d" % i, "survey_nail", Art.nail)
		var tag := Label3D.new()
		ZoomLabel.dress(tag, Art.CREAM)
		tag.position.y = 1.05
		tag.font_size = 38
		tag.pixel_size = 0.008
		nail.add_child(tag)
		nails.append(nail)
	for changed: Signal in [GameState.nails_changed, GameState.loadouts_changed, GameState.structures_changed, GameState.crops_changed,
			GameState.terrain_changed, GameState.stone_changed, GameState.world_seed_changed]:
		changed.connect(refresh)
	GameState.farm_loaded.connect(_loaded)
	GameClock.day_started.connect(refresh.unbind(1))
	CoopSession.lost.connect(hang)
	FarmCommands.answered.connect(_answered)
	refresh()


func _stand(title: String, at: Vector2, size: Vector3, draw: Callable) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.position = ForageView._ground(at)
	body.collision_mask = 0
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y / 2
	body.add_child(shape)
	RoundKit.node(body, "Wood", "survey_" + title, draw)
	return body


func _loaded() -> void:
	hang()
	pending.clear()
	refresh()


func _answered(action: StringName, _args: Array, answer: Variant) -> void:
	if action == &"go_to_bed" and answer is String and answer == "":
		hang()


func _exit_tree() -> void:
	hang()


func hang() -> void:
	CoopWalkers.finders.erase(GameState.local_player_id)
	hook.show()
	lamps.hide()
	sound.stop()
	level = 0
	nearest = -1


func refresh() -> void:
	day = GameClock.get_day_index()
	var row: Dictionary = GameState.survey_rows.get(GameState.local_player_id, {})
	ids = row.get("days", {}).get(day, "")
	var layout: Array = [day, GameState.world_seed, GameState.structures, GameState.stone_pieces, GameState.dug, GameState.plantings.keys()]
	if layout != _last_layout:
		sites = SurveyNails.spots(GameState, day)
		_last_layout = layout.duplicate(true)
	sample_in = 0
	nearest = -1
	if ids.length() == SurveyNails.COUNT:
		level = 0
		lamps.hide()
		sound.stop()
	var step := SurveyNails.stage(GameState.survey_total)
	thread.mesh = RoundKit.made("thread%d" % step, Art.thread.bind(step)) if step > 0 else null
	var leaders: Array = GameState.survey_rows.keys()
	leaders.sort_custom(func(a: String, b: String) -> bool: return GameState.survey_rows[a].total > GameState.survey_rows[b].total)
	names.text = "\n".join(leaders.slice(0, 3).map(func(who: String) -> String: return CoopUI.player_name(who))) if step == 5 else ""
	for i: int in nails.size():
		var nail := nails[i]
		nail.visible = i < sites.size() and str(i) in ids
		if nail.visible:
			nail.position = ForageView._ground(sites[i])
			var index: int = row.total - ids.length() + ids.find(str(i))
			nail.get_child(0).text = str(SurveyNails.number(GameState.world_seed, index))
	if not asking and not pending.is_empty():
		if day != pending[1]:
			pending.clear()
			message.emit(NEXT)
		elif str(pending[0]) in ids:
			_finish("")


func _walking() -> bool:
	var who := GameState.local_player_id
	return CoopWalkers.is_out_on_farm(who) and not CoopWalkers.is_riding(who) and GameState.place_of(who) == ZonePresence.FARM and who not in CoopBeds.in_bed


func _blocked() -> bool:
	return RoverController.input_blocked or PlaytestNotes.is_typing() or VerbPrompt.screen_held(get_tree()) or get_tree().has_group(ConversationUI.GROUP)


func target() -> Dictionary:
	if not _walking() or asking:
		return {}
	var at := ClaimCase.foot_of(GameState, GameState.local_player_id)
	var held := CoopWalkers.finders.has(GameState.local_player_id)
	if (nearest < 0 and at.distance_squared_to(SurveyNails.POST) > 2.8 * 2.8) or _blocked():
		return {}
	if at.distance_to(SurveyNails.POST) <= 2.8:
		return {"nails": -1, "verb": "Hang up the finder" if held else "Take the finder",
			"at": ForageView._ground(SurveyNails.POST) + Vector3.UP * 1.6, "action": &"interact"}
	if held and nearest >= 0 and day == GameClock.get_day_index():
		return {"nails": nearest, "verb": DIG, "at": ForageView._ground(sites[nearest]) + Vector3.UP * 2.2, "action": &"interact"}
	return {}


func use() -> void:
	var prompt := target()
	if prompt.is_empty():
		return
	var who := GameState.local_player_id
	if prompt.nails == -1:
		if CoopWalkers.finders.has(who):
			hang()
		else:
			CoopWalkers.finders[who] = true
			hook.hide()
			sample_in = 0
			message.emit(SurveyNails.DONE if ids.length() == 3 else "The first surveyors lost their paper. Five lamps mark a brass nail.")
		return
	if ClaimCase.foot_of(GameState, who).distance_to(sites[nearest]) > SurveyNails.REACH:
		return
	# A nail with a lost answer never holds up the others: if it was saved, the farm's rows show it.
	if pending.is_empty() or pending[0] != nearest:
		pending = [nearest, day, GameState.survey_rows.get(who, {}).get("total", 0), ids.length()]
	asking = true
	var answer: String = await FarmCommands.request(&"dig_survey_nail", [pending[0], pending[1]])
	asking = false
	if is_inside_tree() and not pending.is_empty():
		_finish(answer)


func _finish(answer: String) -> void:
	var slot: int = pending[0]
	var paid: bool = answer in ["", SurveyNails.ALREADY] or (day == pending[1] and str(slot) in ids)
	if pending[1] != GameClock.get_day_index():
		if paid:
			message.emit("Yesterday's nail counted. A new day!")
		elif answer in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
			message.emit(NEXT)
		else:
			message.emit("Yesterday's nail was not saved. A new day!")
	elif paid:
		var n := SurveyNails.number(GameState.world_seed, pending[2])
		message.emit("Nail %d. %s" % [n, SurveyNails.NOTES[n - 1]])
		if slot < sites.size() and not GameSettings.reduced_effects():
			var cloud := RoundKit.node(self, "Dust", "nail_dust", Art.dust, ForageView._ground(sites[slot]))
			var puff := cloud.create_tween()
			puff.tween_property(cloud, "position:y", 0.45, 0.42).as_relative()
			puff.parallel().tween_property(cloud, "scale", Vector3.ONE * 0.02, 0.32).set_delay(0.1)
			puff.tween_callback(cloud.queue_free)
		if pending[3] == 2:
			message.emit(SurveyNails.DONE)
	elif answer in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
		message.emit("Still waiting. Dig here again to check.")
		return
	else:
		message.emit("Nail not saved. " + answer)
	pending.clear()


func sample(at: Vector2) -> int:
	var best: float = INF
	nearest = -1
	for i: int in sites.size():
		if str(i) in ids:
			continue
		var away := at.distance_to(sites[i])
		if away < best:
			best = away
			if best <= SurveyNails.REACH:
				nearest = i
	return 0 if best == INF else (5 if nearest >= 0 else 4 if best < 7 else 3 if best < 18 else 2 if best < 40 else 1)


func _process(delta: float) -> void:
	if not CoopWalkers.finders.has(GameState.local_player_id):
		if not hook.visible:
			hang()
		return
	if not _walking():
		hang()
		return
	if _blocked():
		sound.stop()
		lamps.hide()
		sample_in = 0
		return
	var pose: Array = CoopWalkers.out[GameState.local_player_id]
	lamps.position = CoopWalkers.spot(pose) + Vector3.UP * 3.22
	sample_in -= delta
	tick_in -= delta
	if sample_in <= 0:
		sample_in = 0.2
		var now := sample(Vector2(pose[0], pose[2]))
		if now != level or (now > 0 and not lamps.visible):
			level = now
			tick_in = 0
			sound.stop()
			lamps.visible = level > 0
			if lamps.visible:
				lamps.mesh = RoundKit.made("lamps%d" % level, Art.lamps.bind(level))
	if level == 5 and not sound.playing:
		sound.stream = HUM
		sound.volume_db = -24
		sound.pitch_scale = 1.0
		sound.play()
	elif level in [1, 2, 3, 4] and tick_in <= 0:
		tick_in = [0, 1.45, 0.85, 0.48, 0.24][level]
		sound.stream = TICK
		sound.volume_db = -22
		sound.pitch_scale = 1.65
		sound.play()
