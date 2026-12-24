class_name BurrowEndKeeper
extends Node3D
## Slice 515a: Taddy Marrow, awake in her own glass house. She stands in the free corner past the end
## of the potting bench and turns, slowly, to whoever is nearest. Nothing here can be clicked or
## walked into: the stations keep the talking. Numbers are [PLACEHOLDER].

const WHO: String = "taddy"
const CELL := Vector2i(13, 2)
## Toward the bench and whoever comes up the walk.
const REST_TURN: float = PI
## Thirty years of nights: she does nothing quickly.
const TURN_RATE: float = 1.5
const TAG_PIXEL: float = 0.01
const TAG_M: float = 1.94

var figure: NpcFigure
var _scene: WalkAreaScene


static func place(scene: WalkAreaScene, root: Node3D) -> void:
	var keeper := BurrowEndKeeper.new()
	root.add_child(keeper)
	keeper.build(scene)


func build(scene: WalkAreaScene) -> void:
	_scene = scene
	name = "BurrowEndKeeper"
	figure = NpcFigure.make(WHO)
	figure.position = scene.area.cell_to_world(CELL)
	figure.rotation.y = REST_TURN
	add_child(figure)
	var tag := figure.get_node(^"NameTag") as Label3D
	tag.pixel_size = TAG_PIXEL
	tag.position.y = TAG_M
	(figure.get_node(^"MoodIcon") as Node3D).visible = false


func _process(delta: float) -> void:
	var nearest: Vector3 = _scene.walker.position - figure.position
	for friend: Node3D in _scene.friends.values():
		var offset: Vector3 = friend.position - figure.position
		if offset.length_squared() < nearest.length_squared():
			nearest = offset
	if nearest.length_squared() > 0.01:
		figure.rotation.y = lerp_angle(figure.rotation.y, atan2(-nearest.x, -nearest.z), 1.0 - exp(-TURN_RATE * delta))
