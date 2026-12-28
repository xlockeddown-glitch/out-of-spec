extends StaticBody3D
## The Second Helping faces into Station Square. One cell, including Dot.

const CREAM := Color("#ffedbd")
const BERRY := Color("#ba4160")
const INK := Color("#383240")
const GOLD := Color("#ffb643")
const WOOD := Color("#935448")
const SKIN := Color("#ce805e")
const CHALK := Color("#29494a")

var _lamp := OmniLight3D.new()
var _fish := Sprite3D.new()
var _number := Label3D.new()
var _day: int = -1


func _ready() -> void:
	name = "SecondHelping"
	collision_layer = 5
	collision_mask = 0
	var solid := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 1.6, 1.4)
	solid.shape = box
	solid.position.y = 0.8
	add_child(solid)
	_block(0, 4, 4, 18, 8, 6, BERRY)
	_block(0, 8.5, 4, 20, 1, 8, CREAM)
	_block(0, 1, 7, 18, 1, 1, WOOD)
	for side: int in [-1, 1]:
		_block(side * 8, 11, -5, 1, 22, 1, WOOD)
		_block(side * 8, 21, 0, 1, 1, 14, WOOD)
		_block(side * 7, 4.5, 7, 1, 5, 1, CREAM)
	for i: int in 10:
		var stripe: Color = CREAM if i % 2 else BERRY
		for step: int in 3:
			_block(i * 2 - 9, 24 - step, step * 5 - 5, 2, 1, 5, stripe)
		_block(i * 2 - 9, 21, 7, 2, 2, 1, stripe)
	# Cast iron pan with a fried egg and a long handle.
	_block(-5, 10, 4, 6, 2, 5, WOOD)
	_block(-5, 11.5, 4, 5, 1, 4, INK)
	_block(-8, 12, 4, 4, 1, 1, INK)
	_block(-5, 12, 4, 3, 1, 2, CREAM)
	_block(-5, 12.5, 4, 1, 1, 1, GOLD)
	_dot()
	_block(0, 4.5, 7.5, 12, 6, 1, WOOD)
	_block(0, 4.5, 8, 11, 5, 1, CHALK)
	_fish.position = Vector3(-0.15, 0.45, 0.86)
	_number.position = Vector3(0.32, 0.45, 0.86)
	_number.pixel_size = 0.005
	for mark: GeometryInstance3D in [_fish, _number]:
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mark)
	_block(7, 19, 4, 1, 5, 1, WOOD)
	_block(7, 17, 4, 3, 1, 3, BERRY)
	_block(7, 15.5, 4, 2, 2, 2, GOLD)
	_lamp.position = Vector3(0.6, 1.5, 0.6)
	_lamp.light_color = CREAM
	_lamp.omni_range = 4.0
	add_child(_lamp)
	for changed: Signal in [GameState.stone_changed, GameState.structures_changed, GameState.terrain_changed, GameState.farm_loaded]:
		changed.connect(_place)
	GameState.skill_xp_changed.connect(_skill)
	GameState.fish_market_changed.connect(_board)
	_place()


func _dot() -> void:
	_block(0, 7, -2, 7, 10, 5, BERRY)
	_block(0, 9, 0, 5, 6, 1, CREAM)
	_block(0, 14, -2, 8, 6, 6, INK)
	_block(0, 14, -1, 7, 5, 6, SKIN)
	_block(0, 12, -1, 5, 2, 6, SKIN)
	for side: int in [-1, 1]:
		_block(side * 2, 1, -2, 3, 2, 5, INK)
		_block(side * 3, 16, 1, 2, 2, 2, INK)
		_block(side * 4, 11, -1, 2, 3, 3, BERRY)
		_block(side * 4, 10, 1, 2, 2, 2, SKIN)
		_block(side * 2, 14, 2, 1, 1, 1, INK)
		_block(side * 3, 13, 2, 1, 1, 1, BERRY)
		_block(side * 3, 18, -2, 3, 3, 5, CREAM)
	_block(0, 12.5, 2, 2, 1, 1, INK)
	_block(0, 17, -2, 7, 2, 6, CREAM)
	_block(0, 19, -2, 4, 3, 6, CREAM)


func _block(x: float, y: float, z: float, w: float, h: float, d: float, tint: Color) -> void:
	var part := MeshInstance3D.new()
	part.mesh = CuteLook.box_mesh(Vector3(w, h, d) * 0.1)
	part.position = Vector3(x, y, z) * 0.1
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = 1.0
	part.material_override = paint
	add_child(part)


func _place() -> void:
	var at := Fishing.counter(GameState)
	position = ClaimPatch.ground(at)
	rotation.y = -PI / 2 if at == Fishing.DINER else PI / 2
	_board()


func _skill(player: String, skill: String) -> void:
	if player == GameState.local_player_id and skill == Fishing.SKILL:
		_board()


func _board() -> void:
	_day = GameClock.get_day_index()
	var order: Dictionary = Fishing.plate(GameState, GameState.local_player_id)
	_fish.texture = FishPictures.picture(order.get("kind", ""))
	_fish.pixel_size = minf(0.62 / _fish.texture.get_width(), 0.42 / _fish.texture.get_height())
	_number.font_size = 34 if order.get("done", false) else 52
	_number.text = "Done" if order.get("done", false) else "×%d" % order.get("count", 0)


func _process(_delta: float) -> void:
	_lamp.visible = GameClock.get_hour() >= 18 or GameClock.get_hour() < 6
	if _day != GameClock.get_day_index():
		_board()


func target() -> Dictionary:
	var at := Vector2(position.x, position.z)
	if not CoopWalkers.on_foot() or ClaimCase.foot_of(GameState, GameState.local_player_id).distance_to(at) > Fishing.COUNTER_REACH:
		return {}
	return {"at": position + Vector3.UP, "verb": "Sell to Dot Pellow", "action": &"interact", "diner": true}
