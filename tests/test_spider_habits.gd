extends RefCounted
## Tarantulas by their habits (SpiderHabits): in her retreat and still by day, out from dusk on, the same
## on every screen, inside the glass at every step, and behind a molt, a sulk and a roach.

const FitTest: GDScript = preload("res://tests/test_tarantula_fit.gd")
const ShowTest: GDScript = preload("res://tests/test_show_tanks.gd")
const DAY: int = 4
## Hours at which each part of the day holds for every species on any day.
const HOURS: Dictionary[SpiderHabits.Part, float] = {
	SpiderHabits.Part.DAY: 12.0, SpiderHabits.Part.DUSK: 20.5, SpiderHabits.Part.NIGHT: 0.0 }
const BURROWERS: Array[String] = ["cobalt_sentinel", "basalt_thermal_vent"]


## Runs `body` with the dome, every species in its tank and the climate true, the lens where the room has it.
func _dome(body: Callable, hour: float = 12.0) -> String:
	var held_day: float = GameClock.elapsed_days
	var out: String = FitTest.new()._with_dome(func(dome: Node) -> String:
		for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
			GameState.owned_standards[GameState.get_sensor(id).calibrated_by] = 0
			GameState.get_sensor(id).reference_offset = 0.0
			GameState.get_sensor(id).error = 0.0
		GameState.spider_care = {}
		for id: String in _all_ids():
			GameState.last_molts[id] = GameClock.elapsed_at_hour(DAY, 6.0) - 3.0
		_at(hour)
		_frames(dome, 1, 0.0)
		return body.call(dome))
	GameClock.elapsed_days = held_day
	return out


func _all_ids() -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in DataManager.get_records(GameState.SPECIES_TABLE):
		out.append(str(row["id"]))
	return out


func _at(hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, hour)


## Species id -> its tank, the two on show included.
func _tanks(dome: Node) -> Dictionary[String, Node3D]:
	var out: Dictionary[String, Node3D] = {}
	for node: Node in dome.find_children("*", "", true, false):
		if node is Terrarium:
			out[(node as Terrarium)._who()] = node
		elif node is DisplayTank:
			out[(node as DisplayTank).species_id] = node
	return out


## The part of her tank that moves about, and her habits.
func _her(tank: Node3D) -> Node3D:
	return (tank as Terrarium).tarantula if tank is Terrarium else (tank as DisplayTank)._her


func _habits(tank: Node3D) -> SpiderHabits:
	return (tank as Terrarium)._habits if tank is Terrarium else (tank as DisplayTank)._habits


func _frames(dome: Node, count: int, delta: float) -> void:
	var tanks: Dictionary[String, Node3D] = _tanks(dome)
	for i: int in count:
		for id: String in tanks:
			tanks[id]._process(delta)


# --- The rule ----------------------------------------------------------------------

func test_every_species_is_in_by_day_and_out_from_dusk_to_dawn() -> String:
	var outs: Dictionary[int, bool] = {}
	var first: Dictionary[Array, int] = {}
	for id: String in _all_ids():
		for day: int in range(1, 40):
			for row: Array in [[6.0, 0, 0], [12.0, 0, 0], [17.99, 0, 0], [19.6, 1, 1], [20.5, 1, 1], [23.6, 2, 2], [0.0, 2, 2], [4.9, 2, 2], [5.999, 0, 2]]:
				var part: int = SpiderHabits.part_at(id, day, row[0])
				if part != row[1] and part != row[2]:
					return "%s, day %d at %.2f h: %s." % [id, day, row[0], SpiderHabits.Part.keys()[part]]
			first[[id, day]] = SpiderHabits.part_at(id, day, 18.7)
		outs[first[[id, DAY]]] = true
	# Somebody else asks the other way round, at another time and with other dice.
	var held_day: float = GameClock.elapsed_days
	GameClock.elapsed_days += 7.3
	seed(838)
	var asked: Array = first.keys()
	asked.reverse()
	var other: Array = asked.filter(func(key: Array) -> bool: return SpiderHabits.part_at(key[0], key[1], 18.7) != first[key])
	GameClock.elapsed_days = held_day
	randomize()
	if not other.is_empty():
		return "The same hour gave two answers: %s." % [other[0]]
	return "" if outs.size() == 2 else "They should not all come out in the same minute."


func test_she_is_somewhere_else_at_dusk_than_at_noon() -> String:
	return _dome(func(dome: Node) -> String:
		var tanks: Dictionary[String, Node3D] = _tanks(dome)
		if tanks.size() != 14:
			return "%d of 14 tanks." % tanks.size()
		var seen: Dictionary[String, Array] = {}
		for part: SpiderHabits.Part in HOURS:
			_at(HOURS[part])
			_frames(dome, 30, 1.0)
			for id: String in tanks:
				(seen.get_or_add(id, []) as Array).append(_her(tanks[id]).position)
		for id: String in tanks:
			var span: float = _habits(tanks[id])._span
			var out: float = (seen[id][0] as Vector3).distance_to(seen[id][1]) / span
			var on: float = (seen[id][1] as Vector3).distance_to(seen[id][2]) / span
			if out < 0.3:
				return "%s: %.2f leg spans from noon to dusk." % [id, out]
			var stays: bool = id in SpiderHabits.CALM or id in BURROWERS
			if stays != (on < 0.01) or (not stays and on < 0.3):
				return "%s: %.2f leg spans from dusk to midnight." % [id, on]
			var up: Array = seen[id].map(func(at: Vector3) -> float: return at.y)
			if TankRoom.habit_of(id) == TankRoom.Habit.TREE and not (up[0] < up[1] and up[1] < up[2]):
				return "%s should sit higher as the night goes on: %s." % [id, up]
		return "")


## One who has had the dome open since noon and one who has just come in see her in the same place.
func test_everybody_sees_the_same_place() -> String:
	var places: Array[Dictionary] = []
	for hours: Array in [[12.0, 20.5, 0.0], [0.0]]:
		var problem: String = _dome(func(dome: Node) -> String:
			for hour: float in hours:
				_at(hour)
				_frames(dome, 30, 1.0)
			var all: Dictionary = {}
			var tanks: Dictionary[String, Node3D] = _tanks(dome)
			for id: String in tanks:
				all[id] = Transform3D(_her(tanks[id]).basis.orthonormalized(), _her(tanks[id]).position)
			places.append(all)
			return "", hours[0])
		if problem != "":
			return problem
	for id: String in places[0]:
		if not (places[0][id] as Transform3D).is_equal_approx(places[1][id]):
			return "%s: %s, and for one who has just come in %s." % [id, places[0][id], places[1][id]]
	return ""


## Every place, the way between them, and what she hides in.
func test_no_leg_goes_through_the_glass_at_any_hour() -> String:
	return _dome(func(dome: Node) -> String:
		var fit: RefCounted = FitTest.new()
		var bad: Array[String] = []
		var tanks: Dictionary[String, Node3D] = _tanks(dome)
		for id: String in tanks:
			var glass: ModelSlot = tanks[id].get_node("TankModel")
			var her: Node3D = _her(tanks[id])
			var measure: Callable = func(what: String, part: Node3D) -> void:
				var out: float = fit._outside_mm(part, glass)
				if out > fit.SLACK_MM:
					# As in test_spider_care.gd: a point whose line meets a corner of the outline exactly.
					part.position.x += 0.0003
					out = minf(out, fit._outside_mm(part, glass))
					part.position.x -= 0.0003
				if out > fit.SLACK_MM:
					bad.append("%s, %s: %.0f mm" % [id, what, out])
			var retreat: Node3D = tanks[id].get_node_or_null("Retreat")
			if retreat != null:
				measure.call("her retreat", retreat)
			if (retreat != null) == (TankRoom.habit_of(id) == TankRoom.Habit.GROUND):
				bad.append("%s has the wrong kind of hide" % id)
			for part: SpiderHabits.Part in [SpiderHabits.Part.DAY, SpiderHabits.Part.DUSK, SpiderHabits.Part.NIGHT, SpiderHabits.Part.DAY]:
				_at(HOURS[part])
				tanks[id]._process(0.0)
				for step: int in 40:
					tanks[id]._process(0.5)
					# In the middle of the walk, and once she is there.
					if step == 1 or step == 3 or step == 39:
						measure.call("%s, step %d" % [SpiderHabits.Part.keys()[part], step], her)
					if _habits(tanks[id])._way == 1.0 and step > 3 and step < 39:
						continue
				var rig: TarantulaRig = (tanks[id] as Terrarium)._model as TarantulaRig if tanks[id] is Terrarium else null
				for side: float in ([-1.0, 1.0] if rig != null else []):
					var faces: float = rig.rotation.y
					rig.rotation.y = rig._facing + deg_to_rad(TarantulaRig.TURN_DEG) * side
					measure.call("%s, looking round" % SpiderHabits.Part.keys()[part], her)
					rig.rotation.y = faces
		return "" if bad.is_empty() else "Outside the glass: " + ", ".join(bad.slice(0, 12)))


## An owner must never think that she is gone: by day her front legs stand out before the burrow's mouth.
func test_a_burrower_shows_her_leg_tips_by_day_and_sits_half_out_by_night() -> String:
	return _dome(func(dome: Node) -> String:
		var tanks: Dictionary[String, Node3D] = _tanks(dome)
		for part: SpiderHabits.Part in [SpiderHabits.Part.DAY, SpiderHabits.Part.NIGHT]:
			_at(HOURS[part])
			_frames(dome, 30, 1.0)
			for id: String in BURROWERS:
				var retreat: Node3D = tanks[id].get_node("Retreat")
				var span: float = _habits(tanks[id])._span
				var mouth: float = (retreat.transform * (retreat.get_node("Roof") as MeshInstance3D).get_aabb()).end.z
				var front: float = -INF
				var behind: float = INF
				var to_tank: Transform3D = tanks[id].global_transform.affine_inverse()
				for mesh: Node in _her(tanks[id]).find_children("*", "MeshInstance3D", true, false):
					if (mesh as MeshInstance3D).is_visible_in_tree() and (mesh as MeshInstance3D).mesh != null:
						for corner: Vector3 in (mesh as MeshInstance3D).mesh.get_faces():
							var z: float = (to_tank * (mesh as MeshInstance3D).global_transform * corner).z
							front = maxf(front, z)
							behind = minf(behind, z)
				if absf(_her(tanks[id]).position.x + _habits(tanks[id])._feet.get_center().x - retreat.position.x) > 0.001 \
						or absf((tanks[id] as Terrarium)._model.global_basis.orthonormalized().z.dot(tanks[id].global_basis.orthonormalized().z)) < 0.999:
					return "%s stands askew in her burrow." % id
				var shows: float = (front - mouth) / span
				var middle: float = ((front + behind) / 2.0 - mouth) / span
				if part == SpiderHabits.Part.DAY and (shows < 0.04 or shows > 0.25 or middle > -0.2):
					return "%s by day: %.2f leg spans of leg out, her middle at %.2f." % [id, shows, middle]
				if part == SpiderHabits.Part.NIGHT and (shows < 0.3 or absf(middle) > 0.15):
					return "%s by night: %.2f leg spans of leg out, her middle at %.2f." % [id, shows, middle]
		return "")


# --- Still ---------------------------------------------------------------------------

func test_by_day_she_takes_no_step_and_hardly_looks_round() -> String:
	return _dome(func(dome: Node) -> String:
		var tanks: Dictionary[String, Node3D] = _tanks(dome)
		_frames(dome, 1, 0.1)
		var then: Dictionary[String, Transform3D] = {}
		for id: String in tanks:
			then[id] = _her(tanks[id]).transform
		var cobalt: Terrarium = tanks["cobalt_sentinel"]
		# Her own rig, or in a look that has none one that is told the same.
		var hers := cobalt._model as TarantulaRig
		var rig: TarantulaRig = hers if hers != null else TarantulaRig.new()
		if hers == null:
			cobalt.add_child(rig)
		var turns: Array[int] = []
		for hour: float in [12.0, 0.0]:
			_at(hour)
			_frames(dome, 30, 1.0)
			if hers == null:
				rig.rests = cobalt._habits.rests()
			var count: int = 0
			var to: float = rig._turn_to
			for second: int in 1800:
				rig._process(1.0)
				if rig._turn_to != to:
					to = rig._turn_to
					count += 1
			turns.append(count)
			if hour == 12.0:
				for id: String in tanks:
					if _her(tanks[id]).transform != then[id]:
						return "%s moved at noon." % id
		if turns[0] < 3 or turns[0] > 10 or turns[1] < 29 or turns[1] > 90:
			return "In half an hour she looked round %d times by day and %d by night." % turns
		var wild := TarantulaRig.new()
		var rests: Vector2 = wild.rests
		wild.free()
		return "" if rests == TarantulaRig.REST_S else "One that lives in no tank looks round as before.")


# --- What comes first ----------------------------------------------------------------

func test_a_molt_a_sulk_and_a_roach_come_first() -> String:
	return _dome(func(dome: Node) -> String:
		var tanks: Dictionary[String, Node3D] = _tanks(dome)
		var main: Terrarium = dome.get_node("Terrarium")
		var cobalt: Terrarium = tanks["cobalt_sentinel"]
		var knee: DisplayTank = tanks["mexican_redknee"]
		var glass: ModelSlot = cobalt.get_node("TankModel")
		var home: Vector3 = SpiderHabits.place(glass, "cobalt_sentinel", cobalt._habits._span, cobalt._habits._feet, SpiderHabits.Part.NIGHT)
		var burrow: Vector3 = cobalt.tarantula.position
		if burrow.distance_to(home) < 0.05 or cobalt.habit_text() != SpiderHabits.LOOKS[TankRoom.Habit.BURROW]:
			return "At noon she is in her burrow, and a look says so: '%s'." % cobalt.habit_text()
		# A roach brings her to her door.
		GameState.spider_care["eats"] = { "cobalt_sentinel": GameClock.elapsed_days + 0.2, "mexican_redknee": GameClock.elapsed_days + 0.2 }
		_frames(dome, 30, 1.0)
		if not cobalt.tarantula.position.is_equal_approx(home) or cobalt.habit_text() != "" \
				or not knee._her.position.is_equal_approx(TankRoom.home(knee.get_node("TankModel"), "mexican_redknee")):
			return "With a roach in with her she comes to her door for it."
		GameState.spider_care["eats"] = {}
		_frames(dome, 30, 1.0)
		if not cobalt.tarantula.position.is_equal_approx(burrow):
			return "Without it she goes back in."
		# A sulk.
		GameState.get_sensor(GameState.HYGROMETER_ID).error = 9.0
		_frames(dome, 30, 1.0)
		if not cobalt.is_sulking() or cobalt.tarantula.position.distance_to(cobalt._corner) > 0.001 or cobalt.habit_text() != "":
			return "A sulk takes her to the corner."
		GameState.get_sensor(GameState.HYGROMETER_ID).error = 0.0
		_frames(dome, 30, 1.0)
		# A molt.
		for stage: Array in [[Molts.length("cobalt_sentinel") - 1.0, Molts.Stage.PRE_MOLT], [Molts.length("cobalt_sentinel") - 0.01, Molts.Stage.MOLTING], [0.2, Molts.Stage.SOFT]]:
			GameState.last_molts["cobalt_sentinel"] = GameClock.elapsed_days - float(stage[0])
			_frames(dome, 1, 0.1)
			if stage[1] == Molts.Stage.MOLTING and cobalt._model.get("pace") != 0.0:
				return "On her back she walks nowhere."
			_frames(dome, 30, 1.0)
			if cobalt._molt != stage[1] or cobalt._habits.shown != -1 or cobalt.habit_text() != "":
				return "%s: her molt comes before her habits." % Molts.Stage.keys()[stage[1]]
			if stage[1] == Molts.Stage.MOLTING and cobalt.tarantula.position.distance_to(cobalt._lies_at) > 0.5:
				return "To molt she lies on her mat."
		return "" if main._habits.shown == SpiderHabits.Part.DAY else "The others keep their hours.")


## Whatever she is at, nothing of a burrower goes through the walls of her burrow, and her old skin lies
## clear of them and of her.
func test_a_burrower_and_her_old_skin_keep_clear_of_the_burrows_walls() -> String:
	return _dome(func(dome: Node) -> String:
		var tanks: Dictionary[String, Node3D] = _tanks(dome)
		var burrowers: Array = tanks.keys().filter(func(id: String) -> bool:
			return tanks[id] is Terrarium and TankRoom.habit_of(id) == TankRoom.Habit.BURROW)
		if burrowers.size() != BURROWERS.size():
			return "Burrowers: %s." % [burrowers]
		for id: String in burrowers:
			var tank: Terrarium = tanks[id]
			var walls: Array[AABB] = _side_walls(tank)
			# What she is at, days since her molt, the hour, whether the air is wrong, whether a roach is in.
			for row: Array in [
				["noon", 3.0, 12.0, false, false], ["night", 3.0, 0.0, false, false],
				["before a molt", Molts.length(id) - 1.0, 12.0, false, false], ["molting", Molts.length(id) - 0.01, 12.0, false, false],
				["skin day", 0.2, 12.0, false, false], ["skin day, later", 0.8, 12.0, false, false],
				["sulk", 3.0, 12.0, true, false], ["sulk on a skin day", 0.8, 12.0, true, false], ["roach", 3.0, 12.0, false, true]]:
				_at(row[2])
				GameState.last_molts[id] = GameClock.elapsed_days - float(row[1])
				GameState.get_sensor(GameState.HYGROMETER_ID).error = 9.0 if row[3] else 0.0
				GameState.spider_care["eats"] = { id: GameClock.elapsed_days + 0.2 } if row[4] else {}
				_frames(dome, 30, 1.0)
				if str(row[0]).begins_with("skin day") != (tank.exuvia.visible and not row[3]):
					return "%s, %s: is her old skin there?" % [id, row[0]]
				if row[0] == "sulk" and not tank.is_sulking():
					return "%s does not sulk." % id
				for wall: AABB in walls:
					if _reaches(tank, tank.tarantula, wall):
						return "%s, %s: she goes through a wall of her burrow." % [id, row[0]]
					if tank.exuvia.visible and _reaches(tank, tank.exuvia, wall):
						return "%s, %s: her old skin goes through a wall of her burrow." % [id, row[0]]
				if tank.exuvia.visible and _reaches(tank, tank.tarantula, _bounds(tank, tank.exuvia)):
					return "%s, %s: she stands in her old skin." % [id, row[0]]
		return "")


## The two side walls of a tank's burrow, each a box in the tank's own space.
func _side_walls(tank: Node3D) -> Array[AABB]:
	var walls: MeshInstance3D = tank.get_node("Retreat/Walls")
	var to_tank: Transform3D = tank.global_transform.affine_inverse() * walls.global_transform
	var out: Array[AABB] = []
	for side: float in [-1.0, 1.0]:
		var corners: Array = Array(walls.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]).filter(func(at: Vector3) -> bool: return at.x * side > 0.0)
		var box := AABB(to_tank * (corners[0] as Vector3), Vector3.ZERO)
		for corner: Vector3 in corners:
			box = box.expand(to_tank * corner)
		out.append(box)
	return out


## The corners of every triangle to be seen of `what`, in the tank's own space, three by three.
func _triangles(tank: Node3D, what: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var to_tank: Transform3D = tank.global_transform.affine_inverse()
	for mesh: MeshInstance3D in what.find_children("*", "MeshInstance3D", true, false) + ([what] if what is MeshInstance3D else []):
		if mesh.mesh != null and mesh.is_visible_in_tree():
			out.append_array((to_tank * mesh.global_transform) * mesh.mesh.get_faces())
	return out


func _bounds(tank: Node3D, what: Node3D) -> AABB:
	var corners: PackedVector3Array = _triangles(tank, what)
	var out := AABB(corners[0], Vector3.ZERO)
	for corner: Vector3 in corners:
		out = out.expand(corner)
	return out


## Whether an edge of any triangle of `what` runs into the box.
func _reaches(tank: Node3D, what: Node3D, box: AABB) -> bool:
	var corners: PackedVector3Array = _triangles(tank, what)
	for i: int in range(0, corners.size(), 3):
		for side: int in 3:
			if box.intersects_segment(corners[i + side], corners[i + (side + 1) % 3]) != null:
				return true
	return corners.is_empty()


func test_only_what_is_out_of_plain_sight_is_said() -> String:
	return _dome(func(dome: Node) -> String:
		var tanks: Dictionary[String, Node3D] = _tanks(dome)
		for hour: float in [12.0, 0.0]:
			_at(hour)
			_frames(dome, 30, 1.0)
			for id: String in tanks:
				if tanks[id] is Terrarium:
					var says: String = (tanks[id] as Terrarium).habit_text()
					var want: String = SpiderHabits.LOOKS.get(TankRoom.habit_of(id), "") if hour == 12.0 else ""
					if says != want:
						return "%s at %.0f h: '%s'." % [id, hour, says]
		_at(12.0)
		_frames(dome, 30, 1.0)
		dome._toast_left = 0.0
		dome._sentinel_click.activate()
		return "" if (dome._toast_text as String).contains(SpiderHabits.LOOKS[TankRoom.Habit.BURROW]) else "A click says '%s'." % dome._toast_text)


# --- The walk --------------------------------------------------------------------------

func test_she_walks_slowly_once_and_not_under_the_lens() -> String:
	return _dome(func(dome: Node) -> String:
		var tanks: Dictionary[String, Node3D] = _tanks(dome)
		var cobalt: Terrarium = tanks["cobalt_sentinel"]
		var camera: Camera3D = dome.get_node("Camera3D")
		for id: String in tanks:
			if SpiderHabits.lens_near(tanks[id]):
				return "From the room the lens is close to %s." % id
		var noon: Vector3 = cobalt.tarantula.position
		var room: Transform3D = camera.global_transform
		camera.global_position = cobalt.global_position + Vector3(0.0, 0.4, 1.0)
		camera.make_current()
		_at(20.5)
		_frames(dome, 30, 1.0)
		if cobalt.tarantula.position != noon:
			return "She walked off under the lens."
		camera.global_transform = room
		cobalt._process(0.1)
		var rig := cobalt._model as TarantulaRig
		var plush := cobalt._model as PlushSpider
		if plush != null and plush.pace != cobalt._habits.pace:
			return "A plush one walks on her own legs too."
		if cobalt._habits.pace <= 0.0 or (rig != null and rig.pace != cobalt._habits.pace) or cobalt.tarantula.position.distance_to(noon) > cobalt._habits._span * 0.1:
			return "She sets off slowly, on her own legs."
		_frames(dome, 30, 1.0)
		if cobalt._habits.pace != 0.0 or (rig != null and rig.pace != 0.0) or cobalt.tarantula.position.distance_to(noon) < cobalt._habits._span * 0.3:
			return "She gets there and stands."
		# Tonight she is done.
		var there: Vector3 = cobalt.tarantula.position
		_at(0.0)
		cobalt._process(0.5)
		return "" if cobalt.tarantula.position == there else "A burrower stays at her door all night.")


func test_with_reduced_effects_she_is_simply_there_and_the_light_does_not_blink() -> String:
	var held: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(true)
	var problem: String = _dome(func(dome: Node) -> String:
		var tanks: Dictionary[String, Node3D] = _tanks(dome)
		_at(0.0)
		_frames(dome, 1, 0.01)
		for id: String in tanks:
			if _habits(tanks[id]).shown != SpiderHabits.Part.NIGHT or _habits(tanks[id])._way != 1.0 or _habits(tanks[id]).pace != 0.0:
				return "%s is on her way." % id
		var hygro: DriftingSensor = GameState.get_sensor(GameState.HYGROMETER_ID)
		hygro.error = 9.0
		var main: Terrarium = dome.get_node("Terrarium")
		for reduced: bool in [true, false]:
			GameSettings.set_reduced_effects(reduced)
			var dark: int = 0
			for i: int in 40:
				main._process(0.05)
				dark += int(main._led_mat.emission == Color.BLACK)
			if (dark == 0) != reduced:
				return "Reduced effects %s: the red light was dark in %d of 40 frames." % [reduced, dark]
		return "")
	GameSettings.set_reduced_effects(held)
	return problem


## The closer look takes the roof off her burrow by day and never the rest, day or night.
func test_the_closer_look_sees_into_a_burrow() -> String:
	return _dome(func(dome: Node) -> String:
		var tanks: Dictionary[String, Node3D] = _tanks(dome)
		var lens: TankCloseup = dome.closeup
		for hour: float in [12.0, 0.0]:
			_at(hour)
			_frames(dome, 30, 1.0)
			for id: String in BURROWERS:
				lens._look(dome._moody_tanks[tanks[id]])
				var gone: Array[GeometryInstance3D] = lens.in_the_way()
				if tanks[id].get_node("Retreat/Walls") in gone or (hour == 12.0 and not tanks[id].get_node("Retreat/Roof") in gone):
					return "%s at %.0f h: taken away: %s." % [id, hour, gone]
				lens.leave()
				lens.advance(10.0)
		return "")


## The burrow stands on the back half of the tank: the roach stays on the front half.
func test_a_roach_does_not_walk_through_a_burrow() -> String:
	return _dome(func(dome: Node) -> String:
		var tanks: Dictionary[String, Node3D] = _tanks(dome)
		for id: String in BURROWERS:
			var dish: SpiderDish = tanks[id].get_node("SpiderDish")
			var roof: MeshInstance3D = tanks[id].get_node("Retreat/Roof")
			# Down to the floor, where the walls under it stand.
			var bark: AABB = roof.global_transform * roof.get_aabb()
			bark = bark.expand(Vector3(bark.position.x, (roof.get_parent() as Node3D).global_position.y, bark.position.z))
			for step: int in 21:
				GameState.spider_care["eats"] = { id: GameClock.elapsed_days + SpiderDish.WALK_DAYS * maxf(step / 20.0, 0.001) }
				dish._follow_meal()
				dish._move_roach()
				for part: Node in dish._roach.get_children():
					var box: AABB = (part as MeshInstance3D).global_transform * (part as MeshInstance3D).get_aabb()
					if bark.intersects(box):
						return "%s: the roach walks through her burrow at %d/20." % [id, step]
		return "")


# --- Kestrel's three -------------------------------------------------------------------

func test_the_show_spiders_keep_their_hours_too() -> String:
	var held: float = GameClock.elapsed_days
	var problem: String = await ShowTest.new()._shown(func(_dome_node: Node, row: ShowTanks) -> String:
		var test: RefCounted = ShowTest.new()
		var seen: Dictionary[String, Array] = {}
		for hour: float in [12.0, 0.0]:
			_at(hour)
			for id: String in ShowTest.IDS:
				var tank: ShowTank = row.tanks[id].get_node("ShowTank")
				for i: int in 30:
					tank._process(1.0)
					if i % 3 == 0 and not (test._glass(tank) as AABB).encloses(test._box_of(tank, tank.spider)):
						return "%s goes through the glass at %.0f h, step %d." % [id, hour, i]
				var lifts: int = 0
				for i: int in 60:
					tank._process(0.5)
					lifts += int(tank._lifts.any(func(hip: Node3D) -> bool: return hip.rotation.x < -0.05))
				# (A look whose spiders move by themselves has no legs to lift here.)
				if not tank._lifts.is_empty() and (lifts > 0) != (hour == 0.0 or id == "greenbottle_blue"):
					return "%s at %.0f h lifted a leg in %d of 60 frames." % [id, hour, lifts]
				(seen.get_or_add(id, []) as Array).append(tank.spider.position)
		for id: String in ShowTest.IDS:
			var far: float = (seen[id][0] as Vector3).distance_to(seen[id][1])
			if (far < 0.001) != (id == "greenbottle_blue"):
				return "%s: %.3f m between noon and midnight." % [id, far]
		return "")
	GameClock.elapsed_days = held
	return problem
