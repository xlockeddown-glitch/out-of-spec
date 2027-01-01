class_name SurveyNailsView
extends Node3D

signal message(line: String)

const Art: GDScript = preload("res://scripts/world/survey_nails_art.gd")
const DIG: String = "Dig up the nail"
const NEXT: String = "A new day! Yesterday's nails have closed."
const COUNTED: String = "Dug up! Its note is on the way."  # [PLACEHOLDER]
const TICK := preload("res://assets/sounds/place_thump.wav")
const HUM := preload("res://assets/sounds/place_hum.wav")
var sound := AudioStreamPlayer.new()
var lamps := MeshInstance3D.new()
var thread := MeshInstance3D.new()
var names := ZoomLabel.new()
var hook: MeshInstance3D
var nails: Array[MeshInstance3D] = []
var gone: ClearedSpots
var sites: Array[Vector2] = []
var day: int = -1
var ids: String = ""
var nearest: int = -1
var placed: Array[Vector2] = [Vector2.INF, Vector2.INF, Vector2.INF]  # where each found nail first stood today
var _placed_day: int = -1
var level: int = 0
var sample_in: float = 0.0
var tick_in: float = 0.0
var pending: Dictionary[int, Array] = {}  # slot -> [day, the host said yes]: a nail whose save the rows have not shown
var asking: bool = false
var asked: int = -1
var loads: int = 0  # farms opened: an answer to a press on an earlier one says nothing about this one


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
			GameState.terrain_changed, GameState.stone_changed, GameState.world_seed_changed, GameState.well_changed]:
		changed.connect(refresh)
	GameState.farm_loaded.connect(_loaded)
	GameClock.day_started.connect(refresh.unbind(1))
	CoopSession.lost.connect(hang)
	FarmCommands.answered.connect(_answered)
	# Found nails are each player's own, so they leave when this player has the day's set.
	gone = ClearedSpots.of(self, SurveyNails.COUNT, func() -> Dictionary:
		var done: Dictionary = {}
		for who: String in GameState.players_present():
			done[who] = range(SurveyNails.COUNT) if ids.length() == SurveyNails.COUNT else []
		return {"done": done},
		func(slot: int) -> Node3D: return nails[slot])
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
	loads += 1
	asking = false
	asked = -1
	_placed_day = -1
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
	var before := ids
	ids = row.get("days", {}).get(day, "")
	sites = SurveyNails.spots(GameState, day)
	sample_in = 0
	nearest = -1
	if ids.length() == SurveyNails.COUNT or ids != before:
		level = 0
		lamps.hide()
		sound.stop()
	var step := SurveyNails.stage(GameState.survey_total)
	thread.mesh = RoundKit.made("thread%d" % step, Art.thread.bind(step)) if step > 0 else null
	var leaders: Array = GameState.survey_rows.keys()
	leaders.sort_custom(func(a: String, b: String) -> bool:
		var x: int = GameState.survey_rows[a].total
		var y: int = GameState.survey_rows[b].total
		return x > y or (x == y and a < b))
	names.text = "\n".join(leaders.slice(0, 3).map(func(who: String) -> String: return CoopUI.player_name(who).left(Cosmetics.MAX_NAMEPLATE))) if step == 5 else ""
	if day != _placed_day:
		_placed_day = day
		placed.fill(Vector2.INF)
	var dug: Dictionary = row.get("sites", {}).get(day, {})
	for i: int in nails.size():
		var nail := nails[i]
		var found: bool = str(i) in ids
		# A found nail stays where it was dug: covering its spot later hides it rather than moving it.
		if not found:
			placed[i] = Vector2.INF
		elif dug.has(i):
			placed[i] = dug[i]
		elif not placed[i].is_finite():
			placed[i] = sites[i]
		nail.visible = found and sites[i].is_finite() and sites[i] == placed[i]
		if found and dug.has(i):
			nail.visible = not GameState.forage_covered(placed[i]) and Terrain.cell_at(placed[i]) not in GameState.dug
		if nail.visible:
			nail.position = ForageView._ground(placed[i])
			var index: int = row.total - ids.length() + ids.find(str(i))
			nail.get_child(0).text = str(SurveyNails.number(GameState.world_seed, index))
	if gone != null:
		# The nail that ends the set has only just come up. It stands a moment like the others.
		if before != "" and ids.begins_with(before):
			for slot: int in nails.size():
				if str(slot) in ids and str(slot) not in before:
					gone.stood(slot)
		gone.tidy()
	# While a farm is being put in, its clock and seed can signal before its rows are here.
	if GameState._putting_farm:
		return
	for slot: int in pending.keys():
		if slot != asked and (_saved(slot, pending[slot][0]) or pending[slot][0] != day):
			_settle(slot, pending[slot][0], ZonePresence.NO_ANSWER)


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
	if held and nearest >= 0 and day == GameClock.get_day_index() and at.distance_to(sites[nearest]) <= SurveyNails.REACH:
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
			CoopWalkers.take_finder(who)
			hook.hide()
			sample_in = 0
			message.emit(SurveyNails.DONE if ids.length() == 3 else "The first surveyors lost their paper. Five lamps mark a brass nail.")
		return
	var slot: int = nearest
	var dug: int = day
	asking = true
	asked = slot
	var farm: int = loads
	var answer: String = await FarmCommands.request(&"dig_survey_nail", [slot, dug])
	if farm != loads:
		return
	asking = false
	asked = -1
	if is_inside_tree():
		_settle(slot, dug, answer)


func _saved(slot: int, dug: int) -> bool:
	return str(slot) in GameState.survey_rows.get(GameState.local_player_id, {}).get("days", {}).get(dug, "")


# What a press came to. Each nail whose answer was lost, or not yet shown by the rows, keeps its own
# record until the farm's rows say what happened: the host decides, so a later refusal proves nothing.
func _settle(slot: int, dug: int, answer: String) -> void:
	var held: bool = pending.has(slot)
	var counted: bool = answer in ["", SurveyNails.ALREADY] or (held and pending[slot][1])
	if _saved(slot, dug):
		# The nail was still in the ground at the press, so a saved row means the press counted,
		# even when its answer was lost.
		pending.erase(slot)
		_told(slot, dug)
	elif dug != GameClock.get_day_index():
		pending.erase(slot)
		message.emit("Yesterday's nail counted. A new day!" if counted else NEXT if held or answer in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT] else "Yesterday's nail was not saved. A new day!")
	elif counted:
		pending[slot] = [dug, true]
		message.emit(COUNTED)
	elif answer in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		pending[slot] = [dug, false]
		message.emit("Still waiting. Dig here again to check.")
	elif answer == FarmCommands.WAITING_TEXT or held:
		message.emit(answer)
	else:
		message.emit("Nail not saved. " + answer)


func _told(slot: int, dug: int) -> void:
	if dug != GameClock.get_day_index():
		message.emit("Yesterday's nail counted. A new day!")
		return
	var row: Dictionary = GameState.survey_rows[GameState.local_player_id]
	var got: String = row.days[dug]
	var place: int = got.find(str(slot))
	var n := SurveyNails.number(GameState.world_seed, row.total - got.length() + place)
	message.emit("Nail %d. %s" % [n, SurveyNails.NOTES[n - 1]])
	if slot < sites.size() and sites[slot].is_finite() and not GameSettings.reduced_effects():
		var cloud := RoundKit.node(self, "Dust", "nail_dust", Art.dust, ForageView._ground(sites[slot]))
		var puff := cloud.create_tween()
		puff.tween_property(cloud, "position:y", 0.45, 0.42).as_relative()
		puff.parallel().tween_property(cloud, "scale", Vector3.ONE * 0.02, 0.32).set_delay(0.1)
		puff.tween_callback(cloud.queue_free)
	if got.length() == SurveyNails.COUNT and pending.is_empty() and asked < 0:
		message.emit(SurveyNails.DONE)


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
