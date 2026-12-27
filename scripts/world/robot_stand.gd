class_name RobotStand
extends Node3D
## Displays the farm's utility robots on the grass beside Bram's bay with their paint color
## (Cosmetics.robot_paint_color, ScopeTheme constants only) and nameplate (Label3D): modelled
## bodies (RobotArt), or primitive meshes for a robot whose model is missing or lacks a part.
## Read-only view of GameState.robots.

## [PLACEHOLDER] Primitive dimensions and spacing (meters).
const BODY_SIZE: Vector3 = Vector3(0.65, 0.55, 0.80)
const MAST_SIZE: Vector3 = Vector3(0.18, 0.45, 0.18)
const LED_SIZE: Vector3 = Vector3(0.10, 0.08, 0.10)
const STEP_X: float = 1.25
## The group's middle: the grass on the bay's right as the farm camera sees it, so that neither
## the bay nor the dome hides them (slice 494).
const AT := Vector3(18.3, 0.0, -6.6)
## The first five, from AT: far, left, right, far right, then between far and left. The fuel stand
## (19.7, -5.1) is in front of the right of the row as the farm camera sees it, so the right ones keep to
## the far side of it. From the farm camera no robot covers another's face. They face it, each turned a little.
const PLACES: Array[Vector2] = [
	Vector2(-0.50, -0.92), Vector2(-0.81, 0.74), Vector2(0.35, -0.3),
	Vector2(1.04, -0.95), Vector2(-0.64, -0.07)]
const FACING_DEG: float = 45.0
const TURN_DEG: Array[float] = [6.0, 12.0, -10.0, -4.0, 0.0]
## Any further ones line up behind the bay: the kept ground has no room where a sixth would be seen.
const MORE_AT := Vector2(-2.5, 1.4)
## Where the whole row stood until slice 494. It stands there still on a farm where a player had
## already built on the kept ground.
const OLD_ROW := Vector2(-4.7, 1.4)
## The ground PLACES take: kept clear of posts, scatter and new buildings, though nothing here is solid.
## Of the four building cells it touches only (9, -4) was free before: the bay and a road lamp had the others.
const FOOTPRINT := Rect2(17.1, -7.9, 2.6, 2.4)
const KEPT_TEXT: String = "That ground is kept for the garden robots."
const GROUP_ROBOT: StringName = &"robot_stand_unit"

## Optional injected farm state for tests; defaults to GameState.
var _farm: Node = null
## True while something a player built is on the kept ground.
var _crowded: bool = false


func _ready() -> void:
	var farm: Node = _state()
	farm.robots_changed.connect(refresh)
	farm.farm_loaded.connect(refresh)
	farm.structures_changed.connect(_look_at_ground)
	farm.stone_changed.connect(_look_at_ground)
	refresh()


func set_farm(farm: Node) -> void:
	_farm = farm


func _state() -> Node:
	return _farm if _farm != null else GameState


## The building cells the kept ground touches.
static func ground_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var low: Vector2i = Terrain.cell_at(FOOTPRINT.position)
	var high: Vector2i = Terrain.cell_at(FOOTPRINT.end)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			out.append(Vector2i(x, z))
	return out


## Whether a building or stone from an older save is on the kept ground.
static func is_crowded(farm: Node) -> bool:
	return ground_cells().any(func(cell: Vector2i) -> bool:
		return Structures.covers_cell(cell, farm.structures) or farm.stone_pieces.has(cell))


func _look_at_ground() -> void:
	if is_crowded(_state()) != _crowded:
		refresh()


## Where the farm's robot of this number (from 0) stands, from AT (x, z).
static func place_of(index: int, crowded: bool = false) -> Vector2:
	if crowded:
		return OLD_ROW + Vector2.RIGHT * STEP_X * float(index)
	if index < PLACES.size():
		return PLACES[index]
	return MORE_AT + Vector2.LEFT * STEP_X * float(index - PLACES.size())


## Rebuilds the robot meshes and nameplates from the farm's current robots.
func refresh() -> void:
	for child: Node in get_children():
		if child.is_in_group(GROUP_ROBOT):
			remove_child(child)
			child.queue_free()
	var farm: Node = _state()
	_crowded = is_crowded(farm)
	var ids: Array = farm.robots.keys()
	ids.sort()
	for i: int in ids.size():
		var robot_id: String = str(ids[i])
		var robot: Dictionary = farm.robots[robot_id]
		var unit := Node3D.new()
		unit.name = "Robot_" + robot_id
		var place: Vector2 = place_of(i, _crowded)
		unit.position = Vector3(place.x, 0.0, place.y)
		if not _crowded:
			unit.rotation_degrees.y = FACING_DEG + (TURN_DEG[i] if i < TURN_DEG.size() else 0.0)
		unit.add_to_group(GROUP_ROBOT)

		var signs: bool = FormC1.robot_of(farm) == robot_id
		var paint: Color = Cosmetics.robot_paint_color(farm.robot_paint(robot_id))
		var lamp: Color = ScopeTheme.TEAL if str(robot.get("state", "")) == "released" else ScopeTheme.AMBER
		var kind: String = RobotArt.kind_of(robot_id, signs)
		if RobotArt.complete(kind):
			RobotArt.build(unit, kind, paint, lamp, signs)
		else:
			_add_boxes(unit, paint, lamp)
			if signs:
				unit.add_child(_badge())

		_grade_badge(unit, kind, robot.get("first_grade", MinigameScore.UNGRADED))
		var plate := Label3D.new()
		plate.name = "Nameplate"
		plate.text = farm.robot_display_name(robot_id)
		plate.pixel_size = 0.004
		plate.font_size = 28
		plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		plate.modulate = ScopeTheme.INK
		plate.position = Vector3(0.0, BODY_SIZE.y + MAST_SIZE.y + 0.30, 0.0)
		unit.add_child(plate)

		add_child(unit)


## The modelled robots blink, each in its own time.
func _process(_delta: float) -> void:
	var still: bool = GameSettings.reduced_effects()
	var now: float = Time.get_ticks_msec() / 1000.0
	for child: Node in get_children():
		if child.is_in_group(GROUP_ROBOT):
			RobotArt.blink(child as Node3D, 0.0 if still else now + child.get_index() * 1.7)


## Without a whole model: a painted box, a mast and its lamp.
static func _add_boxes(unit: Node3D, paint: Color, lamp: Color) -> void:
	var body := MeshInstance3D.new()
	body.name = "Body"
	var body_box := BoxMesh.new()
	body_box.size = BODY_SIZE
	body.mesh = body_box
	body.position = Vector3(0.0, BODY_SIZE.y / 2.0, 0.0)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = paint
	body_mat.roughness = 0.65
	body.material_override = body_mat
	unit.add_child(body)

	var mast := MeshInstance3D.new()
	mast.name = "Mast"
	var mast_box := BoxMesh.new()
	mast_box.size = MAST_SIZE
	mast.mesh = mast_box
	mast.position = Vector3(0.0, BODY_SIZE.y + MAST_SIZE.y / 2.0, 0.0)
	var mast_mat := StandardMaterial3D.new()
	mast_mat.albedo_color = ScopeTheme.SHADOW
	mast_mat.roughness = 0.8
	mast.material_override = mast_mat
	unit.add_child(mast)

	var led := MeshInstance3D.new()
	led.name = "Led"
	var led_box := BoxMesh.new()
	led_box.size = LED_SIZE
	led.mesh = led_box
	led.position = Vector3(0.0, BODY_SIZE.y + MAST_SIZE.y + LED_SIZE.y / 2.0, 0.0)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = lamp
	led_mat.roughness = 0.4
	led.material_override = led_mat
	unit.add_child(led)


## Sora-7's name badge, pinned straight on its front.
static func _badge() -> MeshInstance3D:
	var badge := MeshInstance3D.new()
	badge.name = "Badge"
	var card := BoxMesh.new()
	card.size = Vector3(0.22, 0.14, 0.02)
	badge.mesh = card
	var paper := StandardMaterial3D.new()
	paper.albedo_color = ScopeTheme.ENAMEL_TOP
	badge.material_override = paper
	badge.position = Vector3(-0.15, BODY_SIZE.y * 0.68, BODY_SIZE.z / 2.0 + 0.01)
	var stripe := MeshInstance3D.new()
	var band := BoxMesh.new()
	band.size = Vector3(0.22, 0.045, 0.024)
	stripe.mesh = band
	var teal := StandardMaterial3D.new()
	teal.albedo_color = ScopeTheme.TEAL
	stripe.material_override = teal
	stripe.position.y = 0.048
	badge.add_child(stripe)
	return badge


## The can wears it on its lid. The clerk keeps the other lapel for its name.
static func _grade_badge(unit: Node3D, kind: String, grade: String) -> void:
	var at := Vector3(0.13, 0.38, 0.41)
	var tilt: float = 1.28
	if unit.has_node("Eyes"):
		match kind:
			"water":
				at = Vector3(0.0, 0.752, 0.14)
				tilt = 0.38
			"spool":
				at = Vector3(0.0, 0.614, 0.273)
			"gauge":
				at = Vector3(0.148, 0.577, 0.119)
			"clerk":
				at = Vector3(0.059, 0.48, 0.164)
				tilt = 1.4
	CuteLook.add_grade_badge(unit, grade, at, Vector3(tilt, 0, 0), 0.43)
