class_name HairbreadthRoom
extends Node3D
## Builds the brick town once and keeps it, then adds what can be used, the tower everyone builds, and the people, who turn to visitors.

const H := preload("res://scripts/world/hairbreadth.gd")
const Props := preload("res://scripts/world/maybe_yard_props.gd")
const Art := preload("res://scripts/world/hairbreadth_art.gd")
## Where the scenery stands, m. The floor plan in Hairbreadth keeps these places solid.
const BACK_Z: float = -9.0
const BACK_X: float = -16.0
const SUN := Vector3(2.0, 3.7, -6.85)
const KILN := Vector3(10.0, 0.0, -8.95)
const TOWER := Vector3(6.0, 0.0, -6.75)
const BED := Vector3(3.9, 0.0, 6.7)
## How long a laid brick takes to come down, s.
const DROP_S: float = 0.28
const SIGN := Vector3(-13.6, 3.45, 0.5)
const PLAZA := Vector2(4.0, -0.4)
## The people who need help, and the quest of each.
const QUESTS: Dictionary[String, GDScript] = {"lintel": preload("res://scripts/quest/brick_row_quest.gd"), "dado": preload("res://scripts/quest/picture_wall_quest.gd")}
## Cells with a building or the channel on them. Every other solid cell by the floor is a garden.
const BUILT: Array[Rect2i] = [Rect2i(0, 0, 16, 3), Rect2i(0, 3, 2, 6), Rect2i(4, 6, 2, 1), Rect2i(7, 6, 2, 1), PICTURES]
## Solid cells that have paving under what stands there.
const PAVED: Array[Rect2i] = [Rect2i(1, 3, 1, 3), Rect2i(4, 6, 2, 1), Rect2i(7, 6, 2, 1), Rect2i(12, 1, 3, 2), Rect2i(4, 2, 1, 1), Rect2i(10, 1, 2, 2), YARD, BENCH, PICTURES]
## Where the round bed stands.
const YARD := Rect2i(7, 8, 4, 2)
## Where the long bench stands (scripts/world/brick_row.gd). Only low plants grow in front of it.
const BENCH := Rect2i(3, 9, 4, 1)
## Where the picture wall and the second press stand (scripts/world/picture_wall.gd).
const PICTURES := Rect2i(11, 6, 4, 1)
const LOW := Rect2i(2, 10, 7, 1)
const LAMPS: Array[Vector2i] = [Vector2i(13, 7), Vector2i(12, 10), Vector2i(2, 9), Vector2i(10, 10)]
static var _scenery: PackedScene
## The name of the tower that was drawn last. Only that one is kept: it changes with every brick.
static var _tower_key: String = ""
var _people: Dictionary[String, Node3D] = {}
var _tower: MeshInstance3D
var _drawn: int = -1
var _falling: Tween
## How often this visitor has talked with each person since coming in.
var _talked: Dictionary[String, int] = {}
var _busy: bool = false
## Who already said once on this visit where the work is.
var _reminded: Dictionary[String, bool] = {}
var _scene: WalkAreaScene
var _time: float = 0.0


static func build(scene: WalkAreaScene) -> void:
	var room := HairbreadthRoom.new()
	room.name = "Hairbreadth"
	room._scene = scene
	scene._root.add_child(room)
	room.add_child(_fixed_scenery(scene.area))
	for spot: String in H.CELLS:
		var use: Callable = scene._toast.bind(H.SAID.get(spot, ""))
		if spot in H.PEOPLE:
			use = room._talk.bind(spot)
		elif spot == BrickTower.SPOT:
			use = room._lay
		elif spot == BrickRow.SPOT:
			use = room._use_bench
		elif spot == PictureWall.SPOT:
			use = room._use_wall
		scene._click(scene.area.cell_to_world(H.CELLS[spot]), "[%s] %s" % [Controls.prompt(&"interact"), H.SEE[spot]], use, "hairbreadth:" + spot, true)
	for who: String in H.PEOPLE:
		var body: Node3D = Props._group(room, who.capitalize(), scene.area.cell_to_world(H.CELLS[who]))
		Props.solid_drum(body, 0.4)
		RoundKit.node(body, "Body", who, Art.person.bind(who))
		room._people[who] = body
	room._tower = MeshInstance3D.new()
	room._tower.name = "Tower"
	room._tower.position = TOWER
	room._tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	room.add_child(room._tower)
	room._show_tower()
	BrickRow.build(room, scene)
	PictureWall.build(room, scene)
	# A click on the bench or the wall itself counts too.
	for box: Array in [[BrickRow.SPOT, Vector3(7.4, 1.0, 1.4), Vector3(-6.0, -0.4, 7.9)], [PictureWall.SPOT, Vector3(6.8, 1.9, 1.7), Vector3(10.6, 0.2, 2.1)]]:
		var over := CollisionShape3D.new()
		over.shape = BoxShape3D.new()
		over.shape.size = box[1]
		over.position = box[2] - scene.area.cell_to_world(H.CELLS[box[0]])
		scene._interactions["hairbreadth:" + box[0]][1].add_child(over)
	room._say_work()
	GameState.side_changed.connect(room._say_work)
	GameState.quests_changed.connect(room._say_work)
	GameState.brick_tower_changed.connect(room._on_tower_changed)
	GameState.walk_areas_changed.connect(room._on_tower_changed.unbind(1))
	GameState.cooking_changed.connect(room._on_tower_changed)  # tells a guest that the stock of bricks changed


func _talk(who: String) -> void:
	var first: bool = GameSettings.meet(GameState.local_player_id, "hairbreadth:" + who)
	var quest: GDScript = QUESTS.get(who)
	var says: String = quest.says(GameState) if quest != null else ""
	if quest != null and says == "" and quest.open(_scene, true):
		return  # They ask for help right away, even on the first talk.
	if first:
		_scene._toast(BrickTower.hello(who))
		return
	if says != "" and not _reminded.has(who):
		_reminded[who] = true
		_scene._toast(says)
		return
	_scene._toast(BrickTower.talk(who, BrickTower.of(GameState), GameClock.get_day_index(), _talked.get(who, 0)))
	_talked[who] = _talked.get(who, 0) + 1


## The bench has a page of its own, except while the first row is being laid: then every use lays five bricks.
func _use_bench() -> void:
	var row: Dictionary = GameState.side_state[BrickRowQuest.ID]
	if row.stage == "":
		_scene._toast(BrickRowQuest.line("ask_first" if BrickRowQuest.offered(GameState) else "bench"))
	elif row.stage == "kept":
		_scene._toast(BrickRowQuest.line("sorted"))
	elif row.stage != "predicted":
		BrickRowQuest.open(_scene, false)
	else:
		_play(BrickRowQuest.ID)


## The wall has a page too, except while bricks are being tried: then every use tries five.
func _use_wall() -> void:
	var row: Dictionary = GameState.side_state[PictureWallQuest.ID]
	if row.stage == "":
		_scene._toast(PictureWallQuest.line("ask_first" if PictureWallQuest.offered(GameState) else "wall"))
	elif row.stage == "kept":
		_scene._toast(PictureWallQuest.line("full"))
	elif row.stage in ["trying", "more"]:
		_play(PictureWallQuest.ID)
	else:
		PictureWallQuest.open(_scene, false)


## Asks the host for the next five bricks.
func _play(quest: String) -> void:
	if _busy:
		return
	_busy = true
	var answer: Variant = await FarmCommands.request(&"side_step", [quest, "play"])
	if not is_instance_valid(_scene) or not is_inside_tree():
		return
	_busy = false
	_scene._toast(WellUI.said_by(answer))


## The buttons at the bench and the wall say what they do now.
func _say_work() -> void:
	for spot: Array in [[BrickRow.SPOT, BrickRowQuest.bench_hint(GameState)], [PictureWall.SPOT, PictureWallQuest.wall_hint(GameState)]]:
		var click: Clickable = _scene._interactions["hairbreadth:" + spot[0]][1]
		click.hint = "[%s] %s" % [Controls.prompt(&"interact"), spot[1]]
	_scene._hint_dirty = true


## Asks the host to lay one brick. The new brick comes down when the farm says that it was laid.
func _lay() -> void:
	if _busy:
		return
	var why: String = BrickTower.problem(GameState, GameClock.get_day_index())
	if why == "":
		_busy = true
		why = str(await FarmCommands.request(&"lay_brick", [H.ID, BrickTower.SPOT]))
		if not is_instance_valid(_scene) or not is_inside_tree():
			return
		_busy = false
	if why == BrickTower.NO_BRICKS:
		var up: int = BrickTower.standing(BrickTower.of(GameState)) / BrickTower.in_a_row()
		why = "%s The tower has %s of %s rows." % [why, SP811.integer(up), SP811.integer(BrickTower.number("rows"))]
	_scene._toast(why if why != "" else BrickTower.laid_line(BrickTower.of(GameState)))


func _on_tower_changed() -> void:
	var now: int = BrickTower.standing(BrickTower.of(GameState))
	if now == _drawn:
		_say_hint()
		return
	if now != _drawn + 1 or GameSettings.reduced_effects():
		_show_tower()
		return
	if _falling != null and _falling.is_running():
		_falling.kill()
		_tower.get_node("Brick").free()
		_draw_tower(_drawn)
	var in_a_row: int = BrickTower.in_a_row()
	var spot: Array = Art.tower_spot(_drawn, in_a_row)
	var art := Art.new()
	art.brick(Vector3.ZERO, Art.tower_tint(_drawn, in_a_row), 0.0, Vector3(snappedf(TAU * Art.TOWER_WIDE / in_a_row, 0.01), Art.HIGH, Art.DEEP))
	var brick := MeshInstance3D.new()
	brick.name = "Brick"
	brick.mesh = art.mesh()
	brick.position = spot[0] + Vector3.UP * 1.1
	brick.rotation_degrees.y = spot[1]
	_tower.add_child(brick)
	_drawn = now
	_say_hint()
	_falling = create_tween()
	_falling.tween_property(brick, "position", spot[0], DROP_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_falling.tween_callback(func() -> void:
		brick.free()
		_draw_tower(_drawn)
		(_scene.get_node(^"PlaceSounds") as PlaceSounds).ask(&"thump"))


func _show_tower() -> void:
	if _falling != null and _falling.is_running():
		_falling.kill()
		_tower.get_node("Brick").free()
	_drawn = BrickTower.standing(BrickTower.of(GameState))
	_draw_tower(_drawn)
	_say_hint()


func _draw_tower(standing: int) -> void:
	var in_a_row: int = BrickTower.in_a_row()
	var rows: int = BrickTower.number("rows")
	var key: String = "tower_%d_%d_%d" % [standing, in_a_row, rows]
	if key != _tower_key:
		RoundKit._made.erase("hairbreadth_" + _tower_key)
		_tower_key = key
	_tower.mesh = Art.kept(key, func(art: Art) -> void: art.town_tower(standing, in_a_row, rows), true)


## The tower's button says what it does now.
func _say_hint() -> void:
	var click: Clickable = _scene._interactions["hairbreadth:" + BrickTower.SPOT][1]
	var held: int = GameState.colony_item_count(H.BRICK)
	var text: String = H.SEE[BrickTower.SPOT]
	var done: bool = BrickTower.is_done(BrickTower.of(GameState))
	# The finished tower has a door there instead (TowerTop.doors).
	click.enabled = not done
	click.visible = not done
	click.collision_layer = 0 if done else 8
	if held > 0 and not done:
		text = "Lay a brick (you have %s)" % SP811.integer(held)
	click.hint = "[%s] %s" % [Controls.prompt(&"interact"), text]
	_scene._hint_dirty = true


## The arch at the pump house end.
static func build_arch(scene: WalkAreaScene) -> void:
	RoundKit.node(scene._root, "BrickArch", "brick_arch", func(kit: RoundKit) -> void:
		var art := Art.new()
		art.gate(Vector3.ZERO, 1.3, 1.3, Art.MATTE)  # One surface: the crawlspace is near its limit.
		art.give_to(kit), scene.area.cell_to_world(H.ARCH) + Vector3.FORWARD * 0.95)


func _process(delta: float) -> void:
	_time += delta
	var step: int = 0
	for who: String in _people:
		var body: Node3D = _people[who].get_node("Body")
		var to: Vector3 = _scene.walker.global_position - _people[who].global_position
		var turn: float = atan2(to.x, to.z) if to.length() < 5.0 else 0.6
		var beat: float = _time * [2.2, 1.5, 3.1][step] + step
		step += 1
		if GameSettings.reduced_effects():
			body.rotation = Vector3(0, turn, 0)
			body.position.y = 0.0
			continue
		body.rotation.y = lerp_angle(body.rotation.y, turn, minf(delta * 4.0, 1.0))
		body.position.y = absf(sin(beat)) * 0.035
		body.rotation.z = sin(beat) * 0.03


static func _fixed_scenery(area: WalkArea) -> Node3D:
	if _scenery != null:
		return _scenery.instantiate() as Node3D
	var root := Node3D.new()
	root.name = "Scenery"
	var art := Art.new()
	art.still = true
	_ground(art, area)
	_cliffs(art)
	_houses(art)
	_works(art)
	_gardens(art, area)
	BrickRow.scenery(art)
	PictureWall.scenery(art)
	var solid := MeshInstance3D.new()
	solid.name = "Solid"
	solid.mesh = art.mesh()
	solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED  # Its far sides are left out.
	root.add_child(solid)
	BrickRow.labels(root)
	PictureWall.labels(root)
	Props.words(root, "HAIRBREADTH", SIGN + Vector3(0.13, 0.24, 0), Props.INK, 0.0062, Vector3(0, 90, 0))
	_light(root, Vector3(6, 8.5, 5), Color("#ffe2b8"), 26.0, 2.6, true)
	_light(root, SUN + Vector3(0, 0, 2.4), Color("#ffc466"), 9.0, 1.5)
	_light(root, KILN + Vector3(0, 1.0, 3.0), Color("#ff9550"), 7.0, 1.6)
	_light(root, Vector3(-9.5, 3.0, 1.5), Color("#ffc890"), 10.0, 0.9)
	for part: Node in root.find_children("*", "", true, false):
		part.owner = root
	_scenery = PackedScene.new()
	_scenery.pack(root)
	return root


static func _light(root: Node3D, at: Vector3, tint: Color, reach: float, bright: float, shadow: bool = false) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.omni_range = reach
	lamp.light_energy = bright
	lamp.shadow_enabled = shadow
	root.add_child(lamp)


static func _ground(art: Art, area: WalkArea) -> void:
	for y: int in area.rows.size():
		var from: int = 0
		for x: int in area.width() + 1:
			if area.is_solid(Vector2i(x, y)):
				if x > from:
					art.bed(area.cell_to_world(Vector2i(from, y)) - Vector3(1, 0, 1), x - from)
				from = x + 1
		for x: int in area.rows[y].length():
			var cell := Vector2i(x, y)
			if area.is_solid(cell) and not PAVED.any(func(place: Rect2i) -> bool: return place.has_point(cell)):
				continue
			var at: Vector3 = area.cell_to_world(cell)
			var far: float = Vector2(at.x, at.z).distance_to(PLAZA)
			var tint := Color("#d9a184")
			if far < 2.2:
				tint = Color("#efc98a")
			elif far < 4.3:
				tint = Color("#e3b0a0")
			if area.is_solid(cell):
				art.brick(at + Vector3.DOWN * 0.3, Art.MORTAR, 0.0, Vector3(2.02, 0.3, 2.02), false, Vector3.ZERO, true)
			art.pavers(at - Vector3(1, 0, 1), cell, tint, Color("#c9836b") if far > 2.2 else Art.MUSTARD)


static func _cliffs(art: Art) -> void:
	art.wall(RoundKit.pose(Vector3(BACK_X, 0, BACK_Z)), 32.0, 7, Art.DUSK, [], Art.DUSK.lightened(0.12), 3, 2.0, 1.0)
	for n: int in 16:
		if n % 5 != 2:
			art.brick(Vector3(BACK_X + 1.0 + n * 2.0, 7.0, BACK_Z - 0.25), Art.shade(Art.DUSK, n, 9), 0.0, Vector3(2.0, 0.6, 0.5), true, Vector3.ZERO, true)
	art.wall(RoundKit.pose(Vector3(BACK_X, 0, 9), Vector3(0, 90, 0)), 18.0, 7, Art.DUSK.darkened(0.08), [], Art.DUSK.lightened(0.06), 3, 2.0, 1.0)
	for n: int in 9:
		if n % 4 != 1:
			art.brick(Vector3(BACK_X - 0.25, 7.0, 8.0 - n * 2.0), Art.shade(Art.DUSK, n, 7), 90.0, Vector3(2.0, 0.6, 0.5), true, Vector3.ZERO, true)
	# The sun has its own wall between two houses.
	art.wall(RoundKit.pose(Vector3(0, 0, -7)), 4.0, 15, Art.BLUE.darkened(0.12), [], Art.CREAM, 15)
	for n: int in 5:
		art.brick(Vector3(0.4 + n * 0.8, 6.0, -7.2), Art.shade(Art.CREAM, n, 0), 0.0)
	art.sun(SUN, 1.25)


static func _houses(art: Art) -> void:
	var door_a := Rect2(2.2, 0, 1.2, 2.2)
	art.house(Vector3(-12, 0, -5), 4.0, 4.0, 8, Art.CORAL, Art.BLUE, [door_a, Rect2(0.6, 1.0, 0.9, 1.0)] as Array[Rect2])
	art.door(Vector3(-12 + door_a.get_center().x, 0, -5), Art.SAGE)
	art.window(Vector3(-10.95, 1.05, -4.98))
	art.window(Vector3(-10.0, 3.35, -4.98), 0.6, 0.6)
	# The long house has a flat roof with a garden on it.
	art.wall(RoundKit.pose(Vector3(-6, 0, -5)), 6.0, 9, Art.MUSTARD, [Rect2(2.4, 0, 1.2, 2.2), Rect2(0.7, 1.0, 0.9, 1.0), Rect2(4.4, 1.0, 0.9, 1.0)] as Array[Rect2], Art.CREAM, 9)
	art.wall(RoundKit.pose(Vector3(0, 0, -5), Vector3(0, 90, 0)), 4.0, 9, Art.MUSTARD.darkened(0.06), [Rect2(0.6, 1.4, 0.9, 1.0)] as Array[Rect2], Art.CREAM, 9)
	art.door(Vector3(-3, 0, -5), Art.BLUE)
	for x: float in [-4.85, -1.15]:
		art.window(Vector3(x, 1.05, -4.98))
	art.box(Vector3(6.0, 0.1, 4.0), Art.SAGE, Vector3(-3, 3.6, -7), Vector3.ZERO, 0.05)
	for n: int in 8:
		art.brick(Vector3(-5.62 + n * 0.75, 3.6, -5.2), Art.shade(Art.CORAL, n, 1), 0.0, Vector3(0.75, 0.4, 0.4), true, Vector3.ZERO, true)
	for n: int in 5:
		art.brick(Vector3(-0.2, 3.6, -5.8 - n * 0.75), Art.shade(Art.CORAL, n, 2), 90.0, Vector3(0.75, 0.4, 0.4), true, Vector3.ZERO, true)
	art.frame = RoundKit.pose(Vector3(0.02, 1.45, -6.05), Vector3(0, 90, 0))
	art.window(Vector3.ZERO)
	art.frame = Transform3D.IDENTITY
	art.tree(Vector3(-4.6, 3.6, -6.8), 1.05, Art.LEAF)
	art.tree(Vector3(-1.5, 3.6, -7.4), 0.8, Color("#e7a2a0"))
	art.bench(Vector3(-2.9, 3.62, -6.4), 0.0, Art.CREAM)
	# Seen from the front, this one looks along +X.
	var was: Transform3D = art.frame
	art.frame = RoundKit.pose(Vector3(-12, 0, 7), Vector3(0, 90, 0))
	art.house(Vector3.ZERO, 4.0, 4.0, 7, Art.SAGE, Art.CORAL, [Rect2(1.4, 0, 1.2, 2.2)] as Array[Rect2], [], Art.CREAM, -1.0)
	art.door(Vector3(2.0, 0, 0), Art.MUSTARD)
	art.window(Vector3(2.0, 2.95, 0.02), 0.6, 0.6)
	art.frame = was
	art.wall(RoundKit.pose(Vector3(-16, 0, 7)), 4.0, 7, Art.SAGE.darkened(0.04), [Rect2(1.6, 1.0, 0.9, 1.0)] as Array[Rect2], Art.CREAM, 5)
	art.window(Vector3(-13.95, 1.05, 7.02))
	art.tower(Vector3(-14.1, 0, -3.0), 1.75, 10, Art.CREAM.darkened(0.03), Art.CORAL)
	for spot: Array in [[Vector3(-12.33, 1.2, -2.9), 88.0], [Vector3(-13.2, 2.5, -1.5), 30.0]]:
		art.frame = RoundKit.pose(spot[0], Vector3(0, spot[1], 0))
		art.window(Vector3.ZERO, 0.6, 0.7, Art.BLUE)
	art.frame = RoundKit.pose(Vector3(-13.95, 0, 0), Vector3(0, 90, 0))
	art.gate(Vector3.ZERO, 1.7, 2.0)
	art.wall(RoundKit.pose(Vector3(-3, 0, -0.1)), 6.0, 9, Art.BLUE.darkened(0.06), [Rect2(1.9, 0, 2.2, 2.6)] as Array[Rect2], Art.CREAM, 9)
	art.frame = was
	art.brick(SIGN, Art.CREAM, 90.0, Vector3(3.0, 0.5, 0.24))
	art.flags(Vector3(-8.2, 3.5, -4.8), Vector3(-5.8, 3.5, -4.8), 0.35)
	art.flags(Vector3(0.0, 3.4, -4.7), Vector3(4.1, 4.2, -4.7), 0.6)


static func _works(art: Art) -> void:
	art.kiln(KILN)
	# A tree in a pot closes the gap between two houses.
	art.brick(Vector3(-7.0, 0, -5.9), Art.CREAM, 0.0, Vector3(1.1, 0.5, 0.9), true)
	art.tree(Vector3(-7.0, 0.45, -5.9), 0.9, Art.LEAF)
	art.rack(Vector3(13.0, 0, -5.9), -90.0)
	art.stack(Vector3(12.9, 0, -3.7), Art.CORAL, -20.0)
	art.channel(Vector3(-8, 0, 2), 4.0)
	art.channel(Vector3(-2, 0, 2), 4.0)
	art.mouth(Vector3(-4.0, 0, 2), 1.0)
	art.mouth(Vector3(-2.0, 0, 2), -1.0)
	art.mouth(Vector3(-8.0, 0, 2), -1.0)
	art.mouth(Vector3(2.0, 0, 2), 1.0)
	art.round_bed(BED)
	art.stack(Vector3(4.35, 0, -5.55), Art.CREAM, 20.0)
	art.stack(Vector3(8.15, 0, -5.75), Art.CORAL, -70.0)
	# Dado paints the side of the long house.
	art.frame = RoundKit.pose(Vector3(0.06, 0.0, -5.4), Vector3(0, 90, 0))
	art.flowers()
	art.frame = Transform3D.IDENTITY


## Beds with a low wall on the two sides toward the camera, so nobody walks out of sight.
static func _gardens(art: Art, area: WalkArea) -> void:
	for y: int in area.rows.size():
		for x: int in area.rows[y].length():
			var cell := Vector2i(x, y)
			if not area.is_solid(cell) or _built(cell) or BENCH.has_point(cell):
				continue
			var by_floor: bool = false
			for side: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT, Vector2i(-1, -1)]:
				var next: Vector2i = cell + side
				var inside: bool = Rect2i(0, 0, 16, 11).has_point(next)
				if inside and (not area.is_solid(next) or BENCH.has_point(next)):
					by_floor = true
					if (side.x == 0 or side.y == 0) and not YARD.has_point(cell):
						_edge(art, area.cell_to_world(cell), side, cell)
			var at: Vector3 = area.cell_to_world(cell)
			if YARD.has_point(cell):
				if cell.y == 9:
					_edge(art, at, Vector2i.DOWN, cell)
				if cell.x == 7:
					_edge(art, at, Vector2i.LEFT, cell)
				continue
			if not by_floor and cell.y < 9:
				continue
			_plinth(art, area, cell, at)
			art.brick(at, Art.shade(Art.SAGE.darkened(0.08), cell.x, cell.y, 0.03), 0.0, Vector3(2.02, 0.29, 2.02), false, Vector3.ZERO, true)
			var pick: int = posmod(hash(cell * 3), 5)
			if cell in LAMPS:
				art.lamp(at + Vector3.UP * 0.28)
			elif pick < 3 and not LOW.has_point(cell):
				art.tree(at + Vector3(0.1, 0.25, 0.1), 0.62, [Art.LEAF, Art.SAGE, Color("#e7a2a0")][posmod(x + y, 3)])
			else:
				for n: int in 3:
					var spot := at + Vector3(cos(n * 2.2 + x) * 0.55, 0.36, sin(n * 2.2 + x) * 0.5)
					art.lump(spot, Vector3(0.52, 0.44, 0.48), Art.shade(Art.LEAF, n, x))
					for bud: Vector3 in ([Vector3(0.1, 0.2, 0.1), Vector3(-0.13, 0.16, 0.12)] if n % 2 else [Vector3(0.03, 0.22, 0.08)]):
						art.lump(spot + bud, Vector3.ONE * 0.16, [Art.CORAL, Art.MUSTARD, Art.CREAM][(n + x) % 3])


## The brick side of the ground the town stands on, where a bed is the last thing before the dark.
static func _plinth(art: Art, area: WalkArea, cell: Vector2i, at: Vector3) -> void:
	if cell.y == area.rows.size() - 1:
		art.wall(RoundKit.pose(at + Vector3(-1, -0.6, 1)), 2.0, 2, Art.CLAY, [], Color.TRANSPARENT, 0, 1.0)
	if cell.x == area.rows[0].length() - 1:
		art.wall(RoundKit.pose(at + Vector3(1, -0.6, 1), Vector3(0, 90, 0)), 2.0, 2, Art.CLAY.darkened(0.06), [], Color.TRANSPARENT, 0, 1.0)


static func _edge(art: Art, at: Vector3, side: Vector2i, cell: Vector2i) -> void:
	var out := Vector3(side.x, 0, side.y)
	var along := Vector3(absi(side.y), 0, absi(side.x))
	for n: int in 2:
		art.brick(at + out * 0.8 + along * (n - 0.5), Art.shade(Art.CORAL if n else Art.CLAY, cell.x + n, cell.y, 0.08), 0.0 if side.x == 0 else 90.0, Vector3(1.0, 0.42, 0.4), true, Vector3.ZERO, true)


static func _built(cell: Vector2i) -> bool:
	return BUILT.any(func(place: Rect2i) -> bool: return place.has_point(cell))
