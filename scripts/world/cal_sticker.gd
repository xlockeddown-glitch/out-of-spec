class_name CalSticker
extends Node3D
## A calibration sticker floating over an instrument that needs attention (Glitch Pack A).
## It faces the camera and the disc turns slowly; with reduced effects it sits level.
## It follows its instrument's place, not its turn or scale.

const PIXEL: float = 0.0145

var instrument_id: String = ""
var offset: Vector3 = Vector3.ZERO
var disc: Node3D

var _phase: float = 0.0


## The sticker itself: a disc drawn once saying CAL DUE, the instrument's name under it.
func setup(id: String, instrument: String, phase: float) -> void:
	instrument_id = id
	_phase = phase
	top_level = true
	disc = Node3D.new()
	add_child(disc)
	var face := Sprite3D.new()
	face.texture = _disc_texture()
	face.pixel_size = PIXEL
	face.shaded = false
	disc.add_child(face)
	var due: Label3D = _words("CAL\nDUE", 64, Vector3(0.0, 0.0, 0.01))
	due.modulate = Color(0.24, 0.12, 0.1)
	due.outline_size = 0
	due.reparent(disc, false)
	var named: Label3D = _words(instrument, 44, Vector3(0.0, -PIXEL * 46.0, 0.01))
	named.outline_size = 12
	named.outline_modulate = Color(0.24, 0.12, 0.1)


func _words(text: String, font_size: int, at: Vector3) -> Label3D:
	var words := Label3D.new()
	words.text = text
	words.font_size = font_size
	words.pixel_size = 0.0048
	words.position = at
	words.render_priority = 2
	words.outline_render_priority = 1
	add_child(words)
	return words


func _process(_delta: float) -> void:
	var under := get_parent() as Node3D
	if under != null:
		global_position = under.global_position + offset
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var turn: float = 0.0
	if not GameSettings.reduced_effects():
		var seconds: float = GameClock.elapsed_days * GameClock.seconds_per_day
		turn = fmod(seconds * Glitches.number("stickers/turn_deg_per_s", 24.0) + _phase, 360.0)
	global_basis = camera.global_basis.orthonormalized()
	disc.basis = Basis(Vector3.BACK, -deg_to_rad(turn))


static func _disc_texture() -> ImageTexture:
	var size: int = 64
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var middle := Vector2(size, size) * 0.5
	for x: int in size:
		for y: int in size:
			var out: float = Vector2(x + 0.5, y + 0.5).distance_to(middle)
			if out <= size * 0.5:
				image.set_pixel(x, y, Color(0.86, 0.3, 0.26) if out > size * 0.39 else Color(0.99, 0.86, 0.42))
	return ImageTexture.create_from_image(image)
