extends RefCounted
## The painted boards of the world on a phone-sized screen (slice 1062): whoever stands at one reads
## its words in letters of 12 pixels or more. A larger window shows the board alone.

const PhoneTest := preload("res://tests/test_phone_readable.gd")
## A screen with the phone's shape and a large window's pixels.
const LARGE := Vector2i(1688, 780)
const WORDS: Array[String] = ["FIND THE\nFALSE WEIGHT", "SHOUT HERE"]


func _words(of: Node) -> Array[BoardWords]:
	var out: Array[BoardWords] = []
	out.assign(of.find_children("*", "BoardWords", true, false))
	return out


func _shown(of: Node) -> Array[BoardWords]:
	return _words(of).filter(func(words: BoardWords) -> bool: return words.visible and words.shows())


func _letters_px(words: BoardWords, camera: Camera3D) -> float:
	var per_m: float = camera.get_viewport().get_visible_rect().size.y / ZoomLabel.view_height_m(camera, words.global_position)
	return words.font_size * words.pixel_size * words.global_basis.get_scale().y * per_m * PhoneZoom.pixels()


func test_whoever_stands_at_a_board_can_read_it_on_a_phone() -> String:
	var phone: RefCounted = PhoneTest.new()
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		var errors: PackedStringArray = []
		var place := Node3D.new()
		var player := Node3D.new()
		var camera := IsoCamera.new()
		camera.target = player
		camera.follow_smoothing = 0.0
		place.add_child(player)
		place.add_child(camera)
		var props: Array[Node3D] = [WeightTable.new(), EchoWall.new()]
		for prop: Node3D in props:
			place.add_child(prop)
		phone._tree().root.add_child(place)
		camera.make_current()
		for i: int in props.size():
			for prop: Node3D in props:
				prop.visible = prop == props[i]
			player.global_position = props[i].global_position + Vector3(1, 0, 1)
			await phone._frames(4)
			var shown: Array[BoardWords] = _shown(props[i])
			if shown.size() != 1 or shown[0].text != WORDS[i]:
				errors.append("%s is not said at its board." % WORDS[i].c_escape())
				continue
			if _letters_px(shown[0], camera) < PhoneTest.LEAST_WORDS - 0.05:
				errors.append("%s is %.1f pixels high." % [WORDS[i].c_escape(), _letters_px(shown[0], camera)])
			var painted: Label3D = shown[0].boards[0]
			if painted.transparency < 1.0 or not shown[0].box_on(camera).has_point(camera.unproject_position(painted.global_position)):
				errors.append("%s is not in place of the painted words." % WORDS[i].c_escape())
			shown[0].layers = 0
			await phone._frames(2)
			if painted.transparency > 0.0:
				errors.append("%s is gone from a photo." % WORDS[i].c_escape())
			shown[0].layers = 1
			player.global_position += Vector3(8, 0, 0)
			await phone._frames(4)
			if not _shown(props[i]).is_empty() or painted.transparency > 0.0:
				errors.append("%s is still said far from its board." % WORDS[i].c_escape())
			player.global_position -= Vector3(8, 0, 0)
			phone._resize(LARGE)
			await phone._frames(4)
			if not _shown(props[i]).is_empty() or painted.transparency > 0.0:
				errors.append("%s is said twice on a larger window." % WORDS[i].c_escape())
			phone._resize(PhoneTest.PHONE)
			await phone._frames(2)
		place.free()
		return " ".join(errors))


## The names on a full board stand over it together, under their heading.
func test_a_boards_heading_and_names_are_said_as_one() -> String:
	var phone: RefCounted = PhoneTest.new()
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		var place := Node3D.new()
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 22.0
		camera.position = Vector3(0, 0, 3)
		var painted: Array[Label3D] = []
		for said: String in ["TOP CLIMBERS", "Ana\nBo", "nobody"]:
			var label := Label3D.new()
			label.text = said
			label.position.y = -painted.size()
			place.add_child(label)
			painted.append(label)
		painted[2].hide()
		place.add_child(camera)
		phone._tree().root.add_child(place)
		camera.make_current()
		var words: BoardWords = BoardWords.over(painted)
		await phone._frames(3)
		var text: String = words.text if words.visible else "nothing"
		painted[0].hide()
		painted[1].hide()
		await phone._frames(2)
		var left: bool = words.visible
		place.free()
		return "" if text == "TOP CLIMBERS\nAna\nBo" and not left else "It says %s, and with nothing painted it %s." % [text.c_escape(), "stays" if left else "goes"])
