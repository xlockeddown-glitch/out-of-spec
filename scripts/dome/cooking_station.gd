class_name CookingStation
extends Node3D
## Slice 330: the dome's kitchen counter. Click it to cook, experiment and read the recipe book.

signal clicked

const HINT: String = "Kitchen"
## [PLACEHOLDER] What the interact key does here, for the "[E] verb" prompt.
const VERB: String = "Cook"

const STOVE_LAYER: int = 1 << 19

var click: Clickable
var _stage: Node3D
var _chef: WalkerModel
var _steam: Node3D
var _spoon: Node3D
var _pot: Node3D
var _task: String
var _age: float


func _ready() -> void:
	set_process(false)
	var counter := CSGBox3D.new()
	counter.size = Vector3(1.4, 0.9, 0.6)
	counter.position = Vector3(0, 0.45, 0)
	add_child(counter)
	var hob := CSGBox3D.new()
	hob.size = Vector3(0.5, 0.04, 0.4)
	hob.position = Vector3(-0.3, 0.92, 0)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.5, 0.2, 0.08)
	glow.emission_enabled = true
	glow.emission = Color(0.95, 0.5, 0.2)
	glow.emission_energy_multiplier = 0.5
	hob.material = glow
	add_child(hob)
	DomePropArt.hang(self, "kitchen", [counter, hob])
	add_child(LabFloor.station_sign("KITCHEN", Vector3(0, 1.12, 0), Color(0.95, 0.6, 0.3)))
	click = Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = HINT
	click.verb = VERB
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 1.6, 0.7)
	shape.shape = box
	shape.position = Vector3(0, 0.8, 0)
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)


## The dome is a point-and-click room. Show the actual counter under the game.
func follow(page: CookingUI) -> void:
	page.stove.connect(pose)
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size.x = 400
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.show_stove(frame)
	var view := SubViewport.new()
	frame.add_child(view)
	view.gui_disable_input = true
	view.transparent_bg = true
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = ScopeTheme.INK
	camera.environment.ambient_light_energy = 0.75
	camera.cull_mask = STOVE_LAYER
	camera.far = 3.8
	camera.fov = 38
	camera.position = global_position + Vector3(1.04, 1.86, -1.1)
	camera.look_at(global_position + Vector3(-0.27, 1.24, 0.33))


func _build() -> void:
	_stage = Node3D.new()
	add_child(_stage)
	_chef = WalkerModel.new()
	_stage.add_child(_chef)
	_chef.set_process(false)
	_chef.position = Vector3(-0.48, 0, 0.68)
	_chef.dress_suit(GameState.local_player_id)
	_pot = RoundKit.node(_stage, "Pot", "kitchen_pot", func(k: RoundKit) -> void:
		k.can(0.10, 0.12, 0.14, ScopeTheme.TERRA, Vector3.DOWN * 0.07)
		k.ring(0.12, 0.012, ScopeTheme.ENAMEL, Vector3.UP * 0.07)
		k.can(0.11, 0.11, 0.01, ScopeTheme.GOLD, Vector3.UP * 0.065)
		for side: int in [-1, 1]:
			k.box(Vector3(0.08, 0.035, 0.06), ScopeTheme.TERRA_DARK, Vector3(0.14 * side, 0.04, 0)),
		Vector3(-0.17, 1.01, -0.06))
	_spoon = RoundKit.node(_pot, "Spoon", "kitchen_spoon", func(k: RoundKit) -> void:
		k.ball(Vector3(0.04, 0.06, 0.02), ScopeTheme.ENAMEL)
		k.rod(Vector3.ZERO, Vector3(0, 0.16, 0.29), 0.016, ScopeTheme.ENAMEL))
	_steam = RoundKit.node(_pot, "Steam", "kitchen_steam", func(k: RoundKit) -> void:
		for i: int in 3:
			k.ball(Vector3.ONE * (0.06 + i * 0.025), ScopeTheme.INK, Vector3(0.05 * cos(i * 3), i * 0.08, 0)))
	_show_to_stove()
	# After the chef's own: another character has other parts.
	GameState.loadouts_changed.connect(_show_to_stove)


## Keep signs and the rest of the room out of the stove camera.
func _show_to_stove() -> void:
	for part: Node in find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).layers |= STOVE_LAYER


func pose(task: String) -> void:
	if _stage == null:
		if task == "":
			return
		_build()
	_task = task
	_stage.visible = task != ""
	set_process(_stage.visible and not GameSettings.reduced_effects())
	_age = 0
	if _stage.visible:
		_process(0)


func _process(delta: float) -> void:
	if not GameSettings.reduced_effects():
		_age += delta
	var swing: float = sin(5 * _age)
	var flip: float = maxf(0, swing) if _task == "flip" else 0
	_chef.pose_arm(1, 1.18 + 0.46 * flip + 0.12 * swing, 0.14 * cos(_age * 5), 0.3)
	_chef.pose_head(Vector3(-0.25, 0.08 * swing, 0))
	_pot.rotation.x = flip * 0.48
	_pot.position.y = 1.01 + flip * 0.12
	_spoon.position = Vector3(0.055 * swing, 0.08, 0.055 * cos(5 * _age))
	_steam.position = Vector3(-0.065 + 0.035 * swing, 0.15 + fmod(_age * 0.18, 0.12), -0.06)
