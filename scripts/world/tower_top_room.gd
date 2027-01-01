class_name TowerTopRoom
extends Node3D
## Builds the room at the top of the brick tower once and keeps it, then adds what can be used.

const Top := preload("res://scripts/world/tower_top.gd")
const Art := preload("res://scripts/world/tower_top_art.gd")
const Props := preload("res://scripts/world/maybe_yard_props.gd")
## The town far below. The camera shows distance only by size, so it is small and stands well behind the room.
const TOWN := Vector3(-24.0, -12.0, -11.5)
const TOWN_SIZE: float = 0.24
## Where the brick pieces stand, next to their cells, m.
const SAMPLES: Dictionary[String, Vector3] = {
	"bench": Vector3(-2, 0, 5.5), "planter": Vector3(2, 0, 5.5), "tower": Vector3(5.5, 0, 2), "lamp": Vector3(5.5, 0, -2)}
const PLAQUE := Vector3(-2.2, 0, -5.35)
const TELESCOPE := Vector3(-5.5, 0, 0.1)
## The pots on the table, in the order of the paints.
const POTS: Array[Vector3] = [Vector3(0, 0.7, -0.6), Vector3(-0.6, 0.7, 0), Vector3(0.6, 0.7, 0), Vector3(0, 0.7, 0.6)]
static var _scenery: PackedScene

var _scene: WalkAreaScene
var _busy: bool = false
var _looks: int = 0


static func build(scene: WalkAreaScene) -> void:
	var room := TowerTopRoom.new()
	room.name = "TowerTop"
	room._scene = scene
	scene._root.add_child(room)
	room.add_child(_fixed_scenery())
	for spot: String in Top.CELLS:
		var use: Callable = room._look
		if spot in Top.PAINTS:
			use = room._paint.bind(spot)
		elif spot in Top.PIECES:
			use = room._build.bind(spot)
			var sample: Node3D = DecorLook.build(Top.piece(spot))
			sample.name = spot.capitalize()
			sample.position = SAMPLES[spot] + Vector3.UP * 0.1
			room.add_child(sample)
		elif spot == "plaque":
			use = func() -> void: scene._toast(Top.plaque())
		var click: Clickable = scene._click(scene.area.cell_to_world(Top.CELLS[spot]), "", use, _key(spot), true)
		# Low, so that it isn't in front of what stands behind it.
		var flat := click.get_child(0) as CollisionShape3D
		(flat.shape as BoxShape3D).size.y = 1.0
		flat.position.y = -0.5
		# A click on the thing itself counts too.
		var over := CollisionShape3D.new()
		over.shape = BoxShape3D.new()
		over.shape.size = Vector3.ONE * 0.5 if spot in Top.PAINTS else Vector3(1.3, 1.2, 1.3)
		over.position = place(spot) + Vector3.UP * (0.2 if spot in Top.PAINTS else 0.6) - click.position
		click.add_child(over)
	room._say_hints()
	GameState.brick_tower_changed.connect(room._say_hints)
	GameState.cooking_changed.connect(room._say_hints)  # tells a guest that the stock of bricks changed
	GameState.loadouts_changed.connect(room._say_hints)


## Where the thing itself stands, next to the cell it's used from.
static func place(spot: String) -> Vector3:
	if spot in Top.PAINTS:
		return POTS[Top.PAINTS.find(spot)]
	return SAMPLES.get(spot, PLAQUE if spot == "plaque" else TELESCOPE)


static func _key(spot: String) -> String:
	return "tower_top:" + spot


func _say_hints() -> void:
	for spot: String in Top.CELLS:
		var text: String = "Look at the town" if spot == "view" else "Read the plaque"
		if spot in Top.PAINTS:
			text = Top.paint_hint(GameState, spot)
		elif spot in Top.PIECES:
			text = Top.piece_hint(GameState, spot)
		(_scene._interactions[_key(spot)][1] as Clickable).hint = "[%s] %s" % [Controls.prompt(&"interact"), text]
	_scene._hint_dirty = true


func _look() -> void:
	_scene._toast(Top.view(GameClock.get_day_index(), _looks))
	_looks += 1


func _paint(pot: String) -> void:
	var why: String = await _ask(&"paint_boots", pot)
	if is_inside_tree():
		_scene._toast(why if why != "" else Top.painted_line(GameState, pot))


func _build(spot: String) -> void:
	var why: String = Top.piece_problem(GameState, spot)
	if why == "":
		why = await _ask(&"build_brick_piece", spot)
	if is_inside_tree():
		_scene._toast(why if why != "" else Top.built_line(spot))


## Asks the host, one thing at a time.
func _ask(action: StringName, spot: String) -> String:
	if _busy:
		return "Wait a moment, the last one isn't finished yet."
	_busy = true
	var why: String = str(await FarmCommands.request(action, [Top.ID, spot]))
	_busy = false
	return why


static func _fixed_scenery() -> Node3D:
	if _scenery != null:
		return _scenery.instantiate() as Node3D
	var root := Node3D.new()
	root.name = "Scenery"
	var art := Art.new()
	art.still = true
	art.floor_rings()
	art.edge()
	art.arches()
	art.stairs()
	var tints: Array[Color] = []
	for pot: String in Top.PAINTS:
		tints.append(Top.paint(pot))
	art.paint_table(tints, POTS)
	art.telescope(TELESCOPE)
	art.plaque_stand(PLAQUE)
	art.plants()
	for spot: String in SAMPLES:
		art.can(0.62 if spot in ["tower", "lamp"] else 0.9, 0.6 if spot in ["tower", "lamp"] else 0.88, 0.1, Art.CREAM, SAMPLES[spot], Vector3.ZERO, 24)
	var solid := MeshInstance3D.new()
	solid.name = "Solid"
	solid.mesh = art.mesh()
	solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED  # Its far sides are left out.
	root.add_child(solid)
	Props.words(root, "THANK YOU", PLAQUE + Vector3(0.08, 0.84, 0.08), Props.INK, 0.0036, Vector3(0, 45, 0))
	root.add_child(_town())
	HairbreadthRoom._light(root, Vector3(2.5, 7.0, 4.5), Color("#ffe2b8"), 18.0, 2.4, true)
	HairbreadthRoom._light(root, Vector3(-3.0, 2.6, -3.0), Color("#ffb964"), 7.5, 1.5)
	HairbreadthRoom._light(root, TOWN + Vector3(2.0, 5.0, 2.5), Color("#ffdca8"), 14.0, 2.6)
	for part: Node in root.find_children("*", "", true, false):
		part.owner = root
	_scenery = PackedScene.new()
	_scenery.pack(root)
	return root


## The same town that visitors walk through, without its big tower: that is where they stand.
static func _town() -> Node3D:
	var area: WalkArea = WalkArea.get_area(Hairbreadth.ID)
	var built: Node3D = HairbreadthRoom._fixed_scenery(area)
	var town := Node3D.new()
	town.name = "Town"
	town.position = TOWN
	town.scale = Vector3.ONE * TOWN_SIZE
	var houses := MeshInstance3D.new()
	houses.name = "Houses"
	houses.mesh = (built.get_node("Solid") as MeshInstance3D).mesh
	built.free()
	houses.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	town.add_child(houses)
	for who: String in Hairbreadth.PEOPLE:
		var body: MeshInstance3D = RoundKit.node(town, who.capitalize(), who, HairbreadthArt.person.bind(who), area.cell_to_world(Hairbreadth.CELLS[who]), Vector3(0, 40, 0))
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return town
