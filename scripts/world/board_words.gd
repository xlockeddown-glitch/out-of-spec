class_name BoardWords
extends ZoomLabel
## The words of a painted board in letters large enough to read, in place of the painted ones, for
## whoever stands at it on a phone-sized screen (PhoneZoom). A larger window never shows it.

## [PLACEHOLDER] How near the player has to be, over the ground.
const NEAR_M: float = 5.0

## The painted words, from the top one down.
var boards: Array[Label3D] = []
var _instead: bool = false


static func over(painted: Array[Label3D]) -> BoardWords:
	var words := BoardWords.new()
	words.name = "BoardWords"
	words.boards = painted
	words.font_size = painted[0].font_size
	words.visible = false
	dress(words, painted[0].modulate)
	words.add_to_group(GROUP)
	painted[0].get_parent().add_child(words)
	return words


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	visible = PhoneZoom.is_small() and camera != null and _said() and _away_m(camera, boards[0].global_position) <= NEAR_M
	if visible:
		super._process(delta)
	# A photo leaves this sign out by its layers, and the board keeps its own words there.
	var instead: bool = visible and shows() and layers != 0
	if instead != _instead:
		_instead = instead
		for board: Label3D in boards:
			board.transparency = 1.0 if instead else 0.0


## Takes over what is painted now. False when nothing is.
func _said() -> bool:
	var shown: Array[Label3D] = boards.filter(func(board: Label3D) -> bool: return board.is_visible_in_tree() and board.text != "")
	text = "\n".join(shown.map(func(board: Label3D) -> String: return board.text))
	if not shown.is_empty():
		pixel_size = shown[0].pixel_size
	return not shown.is_empty()


## As large as the painted words, or as a small screen needs them, and up from where those end.
func _fit(camera: Camera3D) -> void:
	super._fit(camera)
	var foot: float = INF
	for board: Label3D in boards:
		if board.is_visible_in_tree():
			foot = minf(foot, (_foot_of(board) - boards[0].global_position).dot(camera.global_basis.y))
	var own: float = _words_px().y * pixel_size * global_basis.get_scale().y
	global_position = boards[0].global_position + camera.global_basis.y * (foot + own * 0.5)


## Where the painted words end, in the world.
func _foot_of(board: Label3D) -> Vector3:
	var face: Font = board.font if board.font != null else ThemeDB.fallback_font
	var high: float = face.get_multiline_string_size(board.text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, board.font_size).y
	var under: float = 0.0
	match board.vertical_alignment:
		VERTICAL_ALIGNMENT_CENTER:
			under = high * 0.5
		VERTICAL_ALIGNMENT_TOP, VERTICAL_ALIGNMENT_FILL:
			under = high
	return board.to_global(Vector3.DOWN * (under - LOOSE_PART * 0.5 * board.font_size) * board.pixel_size)
