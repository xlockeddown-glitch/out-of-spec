class_name NearlyRoom
extends Node3D
## Slice 1265: builds the village of Nearly once and keeps it, then adds what can be used, the four people, and
## what their quests change: the light from the mirror, the trolley, the fan with its cups, and Tuppence.

const N := preload("res://scripts/world/nearly.gd")
const Props := preload("res://scripts/world/maybe_yard_props.gd")
const Art := preload("res://scripts/world/nearly_art.gd")
const QUESTS: Dictionary[String, GDScript] = {
	"mabs": preload("res://scripts/quest/sunshine_quest.gd"), "tobin": preload("res://scripts/quest/trolley_quest.gd"),
	"bettina": preload("res://scripts/quest/teacups_quest.gd"), "osric": preload("res://scripts/quest/night_visitor_quest.gd"),
}
const WINDOW := Vector3(-9.0, 5.2, -8.2)
const MIRROR := Vector3(3.0, 1.42, 4.0)
const PUDDING := Vector3(-2.1, 0.9, -4.9)
const TABLE := Vector3(-2.0, 0.0, 3.0)
const TABLE_TOP := Vector3(-2.0, 0.86, 3.0)
## A wrong try of the mirror sends the light in between, or past the table and over the cabbages.
const CABBAGES := Vector3(-3.9, 0.3, 9.6)
## The small mirror stands at the table's edge.
const SMALL := Vector3(-1.35, 1.02, 2.2)
const PICKED: Array[Vector3] = [Vector3(-12.6, 0.6, -2.3), Vector3(-3.4, 0.35, 9.6), Vector3(-3.1, 1.5, -5.5)]
const DRAWING := Vector3(-13.62, 1.45, 6.1)
const FAN := Vector3(-0.75, 2.5, -5.3)
const SHELF := Vector3(-0.35, 1.06, -4.95)
const HUT := Vector3(-9.0, 0.0, -6.0)
const HUT_DOOR := Vector3(-9.0, 0.02, -4.93)
const SPARE := Vector3(-8.1, 0.15, -4.8)
const TRAIL_FROM := Vector3(1.7, 0.03, 7.0)
const TROLLEY_LAP: Array[Vector3] = [Vector3(-5, 0, 6), Vector3(0.9, 0, 6), Vector3(0.9, 0, 0.1), Vector3(-5, 0, 0.1)]
const TUPPENCE_WAY: Array[Vector3] = [Vector3(-9, 0, -5.6), Vector3(-8.9, 0, -3.9), Vector3(-7.3, 0, -1.2), Vector3(-6.9, 0, 2.2), Vector3(-6.7, 0, 6.2), Vector3(-5.6, 0, 7.3), Vector3(1.0, 0, 7.4)]
const TROLLEY_MPS: float = 0.7
const TUPPENCE_MPS: float = 0.8
const REST_S: float = 20.0
## Whatever drives stops this far from a player, m.
const POLITE_M: float = 1.3
const LIGHT := Color("#ffe08a")
static var _scenery: PackedScene

var _scene: WalkAreaScene
var _people: Dictionary[String, NpcFigure] = {}
## How often this visitor has talked with each person since coming in, and who already said where the work is.
var _talked: Dictionary[String, int] = {}
var _reminded: Dictionary[String, bool] = {}
var _busy: bool = false
var _time: float = 0.0
## What the village shows now. It is only built again when this changes.
var _shown: Dictionary[String, Variant] = {}
var _parts: Dictionary[String, Node3D] = {}
var _trolley_run: float = 0.0
var _trolley_rest: float = REST_S
var _tuppence_run: float = 0.0
var _tuppence_way: float = 1.0
var _tuppence_rest: float = 2.0


static func build(scene: WalkAreaScene) -> void:
	var room := NearlyRoom.new()
	room.name = "Nearly"
	room._scene = scene
	scene._root.add_child(room)
	room.add_child(_fixed_scenery(scene.area))
	for spot: String in N.CELLS:
		var use: Callable = room._talk.bind(spot) if spot in N.PEOPLE else room._use.bind(spot)
		scene._click(scene.area.cell_to_world(N.CELLS[spot]), "", use, "nearly:" + spot, true)
	for who: String in N.PEOPLE:
		var at: Vector3 = scene.area.cell_to_world(N.CELLS[who])
		Props.solid_drum(Props._group(room, who.capitalize() + "Stand", at), 0.4)
		var person := NpcFigure.make(who)
		person.name = who.capitalize()
		person.position = at
		person.rotation.y = PI + 0.6
		room.add_child(person)
		room._people[who] = person
	Props.solid_drum(Props._group(room, "MirrorStand", Vector3(MIRROR.x, 0, MIRROR.z)), 0.4)
	Props.solid_drum(Props._group(room, "BarrowStand", scene.area.cell_to_world(N.CELLS.barrow)), 0.55)
	room._say_work()
	GameState.side_changed.connect(room._say_work)
	GameState.quests_changed.connect(room._say_work)


# --- Using things -----------------------------------------------------------------

func _talk(who: String) -> void:
	var first: bool = GameSettings.meet(GameState.local_player_id, "nearly:" + who)
	var quest: GDScript = QUESTS[who]
	var says: String = quest.says(GameState)
	if says == "" and NearlyQuest.open_page(_scene, quest, who):
		return  # They ask for help right away, even on the first talk.
	if first:
		_scene._toast(NearlyQuest.tune("talks/%s/hello" % who))
		return
	if says != "" and not _reminded.has(who):
		_reminded[who] = true
		_scene._toast(says)
		return
	var lines: Array = NearlyQuest.tune("talks/%s/lines" % who)
	_scene._toast(lines[posmod(GameClock.get_day_index() + _talked.get(who, 0), lines.size())])
	_talked[who] = _talked.get(who, 0) + 1


## What using a thing does now: {"page": quest} opens its page, {"read": n} measures a wheel, {"line": words}.
static func work_at(farm: Node, spot: String) -> Dictionary:
	var visitor: String = NearlyQuest.row_of(farm, NightVisitorQuest.ID).stage
	if visitor == "find" and spot in NightVisitorQuest.SPOTS:
		return {"read": NightVisitorQuest.SPOTS.find(spot), "see": NightVisitorQuest.line("use_wheel")}
	match spot:
		"mirror":
			return _work(farm, SunshineQuest, ["ten", "turn", "why"], {"where": "way_where", "lit": "shining"})
		"trolley":
			return _work(farm, TrolleyQuest, ["plate", "load"], {"sign": "way_sign", "rolling": "walking"})
		"fan":
			return _work(farm, TeacupsQuest, ["sweep", "night", "why"], {"hang": "way_hang", "quiet": "running"})
		"track":
			return _work(farm, NightVisitorQuest, ["tape", "width", "find"], {"door": "door", "job": "rolled", "met": "swept"})
		"hut":
			if visitor in ["door", "job"]:
				return {"page": NightVisitorQuest, "see": N.SEE.hut}
			return {"line": NightVisitorQuest.line("tuppence" if visitor == "met" else "look_hut"), "see": N.SEE.hut}
	return {"line": NightVisitorQuest.line("look_barrow"), "see": N.SEE.barrow}


static func _work(farm: Node, quest: GDScript, pages: Array, lines: Dictionary) -> Dictionary:
	var row: Dictionary = NearlyQuest.row_of(farm, quest.ID)
	var see: String = N.SEE[{"sunshine_for_lunch": "mirror", "tea_trolley_falls_over": "trolley", "dancing_teacups": "fan"}.get(quest.ID, "track")]
	if row.stage in pages and NearlyQuest.offers(farm, quest.ID):
		return {"page": quest, "see": quest.line("use")}
	var key: String = lines.get(row.stage, "ask_first" if NearlyQuest.offers(farm, quest.ID) else "before")
	var speed: float = TeacupsQuest.speed_of(row) if quest == TeacupsQuest else 0.0
	return {"line": quest.line(key, {"speed": NearlyQuest.n(speed)}), "see": see}


func _use(spot: String) -> void:
	var work: Dictionary = work_at(GameState, spot)
	if work.has("page"):
		NearlyQuest.open_page(_scene, work.page, spot)
	elif work.has("line"):
		_scene._toast(work.line)
	elif not _busy:
		_busy = true
		var answer: Variant = await FarmCommands.request(&"side_read", [NightVisitorQuest.ID, work.read])
		if not is_instance_valid(_scene) or not is_inside_tree():
			return
		_busy = false
		_scene._toast(WellUI.said_by(answer))


## The buttons say what they do now, and the village shows how far each quest is.
func _say_work() -> void:
	for spot: String in N.CELLS:
		var click: Clickable = _scene._interactions["nearly:" + spot][1]
		click.hint = "[%s] %s" % [Controls.prompt(&"interact"), N.SEE[spot] if spot in N.PEOPLE else work_at(GameState, spot).see]
	_scene._hint_dirty = true
	_show_mirror()
	_show_trolley()
	_show_fan()
	_show_visitor()


# --- What the quests change -------------------------------------------------------

## True when part `key` has to be built again because it shows something else than `now`. Frees the old one.
func _renew(key: String, now: Variant) -> bool:
	if _shown.has(key) and _shown[key] == now:
		return false
	_shown[key] = now
	if _parts.has(key):
		_parts[key].free()
	_parts[key] = Props._group(self, key)
	return true


func _mesh(key: String, named: String, at: Vector3, turn: Vector3, draw: Callable) -> MeshInstance3D:
	return RoundKit.node(_parts[key], named.get_slice(":", 0), "nearly_" + named, func(kit: RoundKit) -> void:
		var art := Art.new()
		draw.call(art)
		art.give_to(kit), at, turn)


## Where the light lands on the square when it has moved `light` degrees from the pudding.
static func lands_at(light: float) -> Vector3:
	var from := Vector2(MIRROR.x, MIRROR.z)
	var ends: Array[Vector3] = [PUDDING + Vector3.UP * 0.35, TABLE_TOP, CABBAGES]
	var far: float = SunshineQuest.far()
	var leg: int = 0 if light <= far else 1
	var bit: float = clampf((light - leg * far) / far, 0, 1)
	var a := Vector2(ends[leg].x, ends[leg].z) - from
	var b := Vector2(ends[leg + 1].x, ends[leg + 1].z) - from
	var way: float = a.angle() + angle_difference(a.angle(), b.angle()) * bit
	var at: Vector2 = from + Vector2.from_angle(way) * lerpf(a.length(), b.length(), bit)
	var high: float = lerpf(ends[leg].y, ends[leg + 1].y, bit) if bit in [0.0, 1.0] else 0.08
	return Vector3(at.x, high, at.y)


func _show_mirror() -> void:
	var row: Dictionary = NearlyQuest.row_of(GameState, SunshineQuest.ID)
	var light: float = SunshineQuest.light(SunshineQuest.turned(row))
	var pick: int = SunshineQuest.pick_of(GameState)
	var solved: bool = SunshineQuest.shines(GameState)
	if not _renew("Mirror", [light, pick, solved]):
		return
	var to: Vector3 = lands_at(light)
	var head: MeshInstance3D = _mesh("Mirror", "mirror_head", MIRROR, Vector3.ZERO, func(art: Art) -> void: art.mirror_head())
	# The glass stands halfway between where the light comes from and where it goes.
	head.look_at_from_position(MIRROR, MIRROR - (MIRROR.direction_to(WINDOW) + MIRROR.direction_to(to)))
	_beam(WINDOW, MIRROR, 0.34, 0.2)
	_beam(MIRROR, to, 0.2, 0.3)
	_patch(to, 0.62)
	if solved:
		_mesh("Mirror", "old_drawing", DRAWING, Vector3(0, 12, 0), func(art: Art) -> void: art.old_drawing())
	if pick >= 0:
		var small: MeshInstance3D = _mesh("Mirror", "small_mirror", SMALL, Vector3.ZERO, func(art: Art) -> void: art.mirror_head(0.34))
		small.look_at_from_position(SMALL, SMALL - (SMALL.direction_to(MIRROR) + SMALL.direction_to(PICKED[pick])))
		_beam(SMALL, PICKED[pick], 0.1, 0.16)
		_patch(PICKED[pick], 0.45)


## Light in the dusty air. It is added to what is behind it and has no lit side.
func _beam(from: Vector3, to: Vector3, thick: float, end_thick: float) -> void:
	var beam := MeshInstance3D.new()
	beam.name = "Beam"
	var form := CylinderMesh.new()
	form.top_radius = end_thick
	form.bottom_radius = thick
	form.height = from.distance_to(to)
	form.radial_segments = 14
	form.rings = 0
	form.cap_top = false
	form.cap_bottom = false
	beam.mesh = form
	beam.material_override = _light_mat(0.13)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts.Mirror.add_child(beam)
	var along: Vector3 = from.direction_to(to)
	var side: Vector3 = along.cross(Vector3.UP).normalized()
	beam.transform = Transform3D(Basis(side, along, side.cross(along)), (from + to) * 0.5)


func _patch(at: Vector3, wide: float) -> void:
	var patch := MeshInstance3D.new()
	patch.name = "Patch"
	var flat: SphereMesh = TunnelLook.sphere(0.5)
	flat.radial_segments = 32
	flat.rings = 6
	patch.mesh = flat
	patch.scale = Vector3(wide * 2, 0.24, wide * 2)
	patch.position = at
	patch.material_override = _light_mat(0.3)
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts.Mirror.add_child(patch)


static func _light_mat(strong: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(LIGHT, strong)
	return mat


func _show_trolley() -> void:
	var row: Dictionary = NearlyQuest.row_of(GameState, TrolleyQuest.ID)
	var apart: bool = row.stage == "plate"
	var at: float = TrolleyQuest.kettles_at(row)
	var pick: int = TrolleyQuest.pick_of(GameState)
	var fell: int = TrolleyQuest.falls(at) if row.stage == "load" and row.found & NearlyQuest.HINT else 0
	if not _renew("Trolley", [apart, at, pick, fell, TrolleyQuest.rolls(GameState)]):
		return
	var group: Node3D = _parts.Trolley
	group.position = TROLLEY_LAP[0]
	_trolley_run = 0.0
	_trolley_rest = REST_S
	var body: Node3D = Props._group(group, "Body", Vector3.UP * Art.TROLLEY_WHEEL * 0.5)
	body.rotation.z = -fell * 0.3
	_parts.TrolleyBody = body
	var low := Vector3.DOWN * Art.TROLLEY_WHEEL * 0.5
	RoundKit.node(body, "Top", "nearly_trolley_%d_%d_%s" % [int(at), pick, apart], func(kit: RoundKit) -> void:
		var art := Art.new()
		art.trolley()
		art.kettles((at - 50.0) / 100.0)
		for z: float in ([-0.32] if apart else [-0.32, 0.3]):
			art.side_plate(TrolleyQuest.corners(), 1.06, Vector3(0, 0.18, z))
		if pick >= 0:
			art.trolley_sign(pick)
		art.give_to(kit), low)
	for z: float in [-0.37, 0.37]:
		var wheel: MeshInstance3D = _mesh("Trolley", "trolley_wheel", Vector3.ZERO, Vector3.ZERO, func(art: Art) -> void: art.wheel(Art.TROLLEY_WHEEL, Art.CORAL, Art.INK))
		wheel.reparent(body, false)
		wheel.position = Vector3(0, 0, z)
		wheel.add_to_group(&"nearly_trolley_wheels")
	if row.stage in ["", "plate"]:
		_mesh("Trolley", "trolley_stick", Vector3.ZERO, Vector3.ZERO, func(art: Art) -> void:
			for x: float in [-0.5, 0.5]:
				art.rod(Vector3(x, 0.36, 0), Vector3(x * 1.3, 0, 0), 0.03, Art.WOOD, 6))
	if apart:  # The plate that came off leans on the trolley.
		_mesh("Trolley", "trolley_plate", Vector3(0.1, 0.04, 0.62), Vector3(-16, 8, 0), func(art: Art) -> void: art.side_plate(TrolleyQuest.corners(), 1.06, Vector3.ZERO))


func _show_fan() -> void:
	var pick: int = TeacupsQuest.pick_of(GameState)
	if not _renew("Fan", pick):
		return
	_mesh("Fan", "fan_blades", FAN, Vector3.ZERO, func(art: Art) -> void: art.fan_blades())
	for nth: int in 3:
		_mesh("Fan", "shelf_cup_%d" % nth, SHELF + Vector3(-0.42 + nth * 0.42, 0.045, 0.02), Vector3(0, [20, -30, 60][nth], 0), func(art: Art) -> void: art.cup([Art.CORAL, Art.MUSTARD, Art.TEAL][nth]))
	if pick >= 0:
		_mesh("Fan", "in_the_wind_%d" % pick, FAN + Vector3(0, 0.95, 0.4), Vector3.ZERO, func(art: Art) -> void: art.in_the_wind(pick))


func _show_visitor() -> void:
	var trail: bool = NightVisitorQuest.trail(GameState)
	var met: bool = NightVisitorQuest.met(GameState)
	var pick: int = NightVisitorQuest.pick_of(GameState)
	if not _renew("Visitor", [trail, met, pick]):
		return
	if trail:
		var long: float = NightVisitorQuest.gaps() * NightVisitorQuest.turn() / 100.0
		var path: Array[Vector3] = [TRAIL_FROM, TRAIL_FROM + Vector3.LEFT * long, Vector3(-5.6, 0.03, 7.0), Vector3(-6.7, 0.03, 6.0), Vector3(-6.9, 0.03, 2.0), Vector3(-7.4, 0.03, -1.2), Vector3(-8.9, 0.03, -4.0), HUT_DOOR]
		_mesh("Visitor", "flour_track", Vector3.ZERO, Vector3.ZERO, func(art: Art) -> void: art.flour_track(path, NightVisitorQuest.turn() / 100.0))
	elif pick >= 0:
		_mesh("Visitor", "last_spot", TRAIL_FROM, Vector3.ZERO, func(art: Art) -> void: art.ball(Vector3(0.2, 0.06, 0.2), Art.FLOUR, Vector3.UP * 0.02, Vector3.ZERO, 8))
	var leaf: MeshInstance3D = _mesh("Visitor", "little_door", HUT_DOOR + Vector3(-0.36, 0, 0), Vector3(0, -105 if met else 0, 0), func(art: Art) -> void: art.door_leaf(0.72, 0.86, Art.TEAL, Vector3(0.36, 0, 0)))
	leaf.name = "LittleDoor"
	if met:
		_tuppence_rest = 2.0
		_parts.Tuppence = _mesh("Visitor", "tuppence_%d" % pick, TUPPENCE_WAY[1], Vector3.ZERO, func(art: Art) -> void: art.tuppence(pick))
		_tuppence_run = TUPPENCE_WAY[0].distance_to(TUPPENCE_WAY[1])
		_tuppence_way = 1.0


# --- Every frame ------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	for who: String in _people:
		BurrowEndKeeper.turn_to_nearest(_scene, _people[who], delta)
	_turn_fan(delta)
	if TrolleyQuest.rolls(GameState):
		_drive_trolley(delta)
	if NightVisitorQuest.pick_of(GameState) >= 0:
		_drive_tuppence(delta)


func _turn_fan(delta: float) -> void:
	var speed: float = TeacupsQuest.speed_of(NearlyQuest.row_of(GameState, TeacupsQuest.ID))
	if speed <= 0.0 or GameSettings.reduced_effects():
		return
	(_parts.Fan.get_node("fan_blades") as Node3D).rotate_z(-delta * speed / 60.0 * TAU * 0.3)
	# The cups shake ten times as far as the page says, or nobody would see it from here.
	var far: float = TeacupsQuest.shake(speed) * 0.01
	for nth: int in 3:
		var cup := _parts.Fan.get_child(nth + 1) as Node3D
		cup.position.x = SHELF.x - 0.42 + nth * 0.42 + sin(_time * speed / 60.0 * TAU * 0.6 + nth * 0.3) * far


## The point `run` m along `path`, and the way it goes there. `round_trip` joins the end to the start.
static func along(path: Array[Vector3], run: float, round_trip: bool) -> Array[Vector3]:
	var count: int = path.size() if round_trip else path.size() - 1
	for i: int in count:
		var to: Vector3 = path[(i + 1) % path.size()]
		var long: float = path[i].distance_to(to)
		if run <= long or i == count - 1:
			return [path[i].move_toward(to, run), path[i].direction_to(to)]
		run -= long
	return [path[0], Vector3.RIGHT]


static func length_of(path: Array[Vector3], round_trip: bool) -> float:
	var long: float = path[-1].distance_to(path[0]) if round_trip else 0.0
	for i: int in path.size() - 1:
		long += path[i].distance_to(path[i + 1])
	return long


func _somebody_near(at: Vector3) -> bool:
	if _scene.walker.position.distance_to(at) < POLITE_M:
		return true
	return _scene.friends.values().any(func(friend: Node3D) -> bool: return friend.position.distance_to(at) < POLITE_M)


func _drive_trolley(delta: float) -> void:
	var group: Node3D = _parts.Trolley
	if NearlyQuest.row_of(GameState, NightVisitorQuest.ID).stage == "find":
		_trolley_run = 0.0  # Its wheel is being measured at its own place.
		_trolley_rest = REST_S
		group.position = TROLLEY_LAP[0]
		group.rotation.y = 0.0
		return
	if _trolley_rest > 0.0:
		_trolley_rest -= delta
		return
	var ahead: Array[Vector3] = along(TROLLEY_LAP, _trolley_run + 0.5, true)
	if _somebody_near(ahead[0]) or _somebody_near(group.position):
		return
	_trolley_run += TROLLEY_MPS * delta
	if _trolley_run >= length_of(TROLLEY_LAP, true):
		_trolley_run = 0.0
		_trolley_rest = REST_S
	var now: Array[Vector3] = along(TROLLEY_LAP, _trolley_run, true)
	group.position = now[0]
	group.rotation.y = lerp_angle(group.rotation.y, atan2(-now[1].z, now[1].x) if _trolley_rest <= 0.0 else 0.0, minf(delta * 5.0, 1.0) if _trolley_rest <= 0.0 else 1.0)
	for wheel: Node3D in _parts.TrolleyBody.get_children().filter(func(part: Node) -> bool: return part.is_in_group(&"nearly_trolley_wheels")):
		wheel.rotate_z(-TROLLEY_MPS * delta / (Art.TROLLEY_WHEEL * 0.5))
	if not GameSettings.reduced_effects():
		_parts.TrolleyBody.rotation.z = sin(_time * 3.0) * 0.03


func _drive_tuppence(delta: float) -> void:
	var body: Node3D = _parts.Tuppence
	if _tuppence_rest > 0.0:
		_tuppence_rest -= delta
		if not GameSettings.reduced_effects():
			body.rotation.z = sin(_time * 5.0) * 0.04
		return
	if _somebody_near(along(TUPPENCE_WAY, _tuppence_run + 0.5 * _tuppence_way, false)[0]):
		return
	var long: float = length_of(TUPPENCE_WAY, false)
	_tuppence_run = clampf(_tuppence_run + TUPPENCE_MPS * delta * _tuppence_way, 0, long)
	var now: Array[Vector3] = along(TUPPENCE_WAY, _tuppence_run, false)
	body.position = now[0]
	var way: Vector3 = now[1] * _tuppence_way
	body.rotation = Vector3(0, lerp_angle(body.rotation.y, atan2(way.x, way.z), minf(delta * 5.0, 1.0)), 0)
	if _tuppence_run <= 0.0 or _tuppence_run >= long:
		_tuppence_way = -_tuppence_way
		_tuppence_rest = 6.0


# --- What stands still ------------------------------------------------------------

## The arch at the Valles end. One surface: the crawlspace is near its limit.
static func build_arch(scene: WalkAreaScene) -> void:
	RoundKit.node(scene._root, "NearlyArch", "nearly_arch", func(kit: RoundKit) -> void:
		var art := Art.new()
		art.gate(Vector3.ZERO, 1.3, 1.3, Art.MATTE)
		art.give_to(kit), scene.area.cell_to_world(N.ARCH) + Vector3.FORWARD * 0.95)


static func _fixed_scenery(area: WalkArea) -> Node3D:
	if _scenery != null:
		return _scenery.instantiate() as Node3D
	var root := Node3D.new()
	root.name = "Scenery"
	var art := Art.new()
	art.still = true
	art.cobbles(area, func(cell: Vector2i) -> bool: return cell.x in [6, 7] and cell.y in [6, 7])
	art.cliff(Vector3(17, -0.2, -9.3), Vector3(-17, -0.2, -9.3), 8.0, 1)
	art.cliff(Vector3(-16.4, -0.2, -9.5), Vector3(-16.4, -0.2, 9.5), 8.0, 4)
	art.grass(Vector3(-1.6, 0, -7.3), Vector2(30, 4.7), 11, 0.9)
	art.grass(Vector3(-14.4, 0, -2.1), Vector2(4.9, 6.4), 14, 0.9)
	art.grass(Vector3(-11.0, 0, -4.1), Vector2(2.3, 2.5), 15, 0.9)
	art.grass(Vector3(-14.3, 0, 4.9), Vector2(4.7, 8.2), 17, 0.9)
	_big_window(art)
	art.cottage(Vector3(-4.5, 0, -7.2), 2.0, 2.3, Art.PLASTER, Art.CORAL, Art.BERRY, Art.CORAL, 20, 3)
	art.chimney(Vector3(-5.4, 3.6, -7.8), Art.CLAY, 1.1)
	art.porthole(Vector3(-3.05, 1.5, -5.72), 44, 0.6, Art.CORAL)
	art.cottage(Vector3(2.2, 0, -7.3), 2.2, 2.9, Art.MINT, Art.TEAL, Art.TEAL, Art.SKY, 52, 6)
	art.cottage(Vector3(8.6, 0, -7.2), 2.3, 3.6, Art.BLUSH, Art.MUSTARD, Art.MUSTARD, Art.CORAL, 10, 5)
	for at: Array in [[38.0, 1.5], [-22.0, 2.9], [18.0, 2.9], [58.0, 2.9]]:
		var way: float = deg_to_rad(at[0])
		art.porthole(Vector3(8.6 + sin(way) * 2.36, at[1], -7.2 + cos(way) * 2.36), at[0], 0.62, Art.TEAL)
	art.cottage(Vector3(-14.1, 0, 4), 2.0, 2.3, Art.SKY, Art.BERRY, Art.CORAL, Art.MUSTARD, 90, 8)
	art.chimney(Vector3(-14.8, 3.6, 3.2), Art.COPPER, 1.2)
	art.porthole(Vector3(-12.7, 1.5, 5.45), 46, 0.6, Art.BERRY)
	art.cottage(HUT, 1.0, 1.15, Art.PLASTER, Art.TEAL, Art.TEAL, Art.MINT, 0, 7, false)
	art.plate(Art.round_top(0.94, 0.98, 11), 0.1, Art.WOOD_DARK, HUT_DOOR + Vector3(0, 0, -0.1), Vector3.ZERO, 0.03)
	art.plate(Art.round_top(0.72, 0.86, 11), 0.02, Art.INK, HUT_DOOR + Vector3(0, 0, -0.03), Vector3.ZERO, 0.005)
	art.wheel(NightVisitorQuest.wheel(2) / 100.0, Art.MUSTARD, Art.INK, SPARE)
	art.table(TABLE)
	art.pudding(PUDDING)
	art.shelf(SHELF)
	art.frame = RoundKit.pose(FAN, Vector3.ZERO)
	art.fan_mount()
	art.frame = Transform3D.IDENTITY
	art.lever(Vector3(0.66, 0, -4.9))
	art.frame = RoundKit.pose(Vector3(MIRROR.x, 0, MIRROR.z), Vector3.ZERO)
	art.mirror_stand()
	art.frame = RoundKit.pose(area.cell_to_world(N.CELLS.barrow), Vector3(0, -35, 0))
	art.barrow()
	art.frame = Transform3D.IDENTITY
	_bench(art, Vector3(-12.9, 0, -2.3))
	for i: int in 9:
		art.cabbage(Vector3(-5.6 + i * 1.15, 0.06, 9.7 + 0.25 * (i % 2)), 0.5 + 0.09 * (i % 3), [Art.MOSS, Color("#a9c27a"), Color("#8a5f8f")][i % 3])
	art.grass(Vector3(-1, 0, 9.9), Vector2(13, 1.7), 2)
	for lamp: Array in [[Vector3(-7.0, 0, -4.4), 60.0], [Vector3(5.4, 0, -4.9), -30.0], [Vector3(-11.3, 0, 6.6), 90.0], [Vector3(11.6, 0, -4.4), -60.0]]:
		art.jar_lamp(lamp[0], lamp[1])
	art.bunting(Vector3(-8.1, 1.7, -5.7), Vector3(-6.4, 2.6, -5.9), 0.35)
	art.bunting(Vector3(3.9, 3.7, -5.6), Vector3(6.9, 3.9, -5.7), 0.45)
	art.washing(Vector3(-12.4, 1.9, -5.6), Vector3(-10.4, 1.9, -6.6))
	var solid := MeshInstance3D.new()
	solid.name = "Solid"
	solid.mesh = art.mesh()
	solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED  # Its far sides are left out.
	root.add_child(solid)
	_light(root, Vector3(6, 8.5, 5), Color("#ffe2b8"), 26.0, 2.6, true)
	_light(root, WINDOW + Vector3(0, 0, 2.2), Color("#ffd27a"), 10.0, 1.8)
	_light(root, Vector3(-9.5, 3.0, 1.5), Color("#ffc890"), 10.0, 0.9)
	for part: Node in root.find_children("*", "", true, false):
		part.owner = root
	_scenery = PackedScene.new()
	_scenery.pack(root)
	return root


## The round window in the cliff, with the evening sun behind it.
static func _big_window(art: Art) -> void:
	art.frame = RoundKit.pose(WINDOW + Vector3(0, 0, -0.1), Vector3.ZERO)
	art.hoop(3.0, 0.36, Art.WOOD_DARK, Vector3.ZERO, Vector3(90, 0, 0), 30)
	art.hoop(2.66, 0.12, Art.BRASS, Vector3(0, 0, 0.1), Vector3(90, 0, 0), 30)
	art.plate(Art.disk(2.75, 30), 0.05, Color("#ffdf8a"), Vector3(0, 0, -0.05), Vector3.ZERO, 0.01, Art.GLOW)
	for turn: float in [0.0, 60.0, 120.0]:
		art.rod(Vector3(-1.33, 0, 0.06).rotated(Vector3.BACK, deg_to_rad(turn)), Vector3(1.33, 0, 0.06).rotated(Vector3.BACK, deg_to_rad(turn)), 0.05, Art.WOOD_DARK, 6)
	art.ball(Vector3(0.4, 0.4, 0.2), Art.BRASS, Vector3(0, 0, 0.08), Vector3.ZERO, 12)
	art.frame = Transform3D.IDENTITY


## A bench that looks along +X, for reading and for falling asleep.
static func _bench(art: Art, at: Vector3) -> void:
	for z: float in [-0.7, 0.7]:
		art.can(0.14, 0.11, 0.42, Art.WOOD_DARK, at + Vector3(0, 0, z), Vector3.ZERO, 10, 0.04)
	art.box(Vector3(0.6, 0.1, 1.9), Art.WOOD, at + Vector3.UP * 0.45, Vector3.ZERO, 0.08, 0.04)
	art.box(Vector3(0.1, 0.5, 1.9), Art.WOOD, at + Vector3(-0.3, 0.8, 0), Vector3(0, 0, 10), 0.08, 0.04)
	art.ball(Vector3(0.26, 0.4, 0.5), Art.MUSTARD, at + Vector3(-0.12, 0.66, -0.6), Vector3(0, 0, 14), 12)


static func _light(root: Node3D, at: Vector3, tint: Color, reach: float, bright: float, shadow: bool = false) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.omni_range = reach
	lamp.light_energy = bright
	lamp.shadow_enabled = shadow
	root.add_child(lamp)
