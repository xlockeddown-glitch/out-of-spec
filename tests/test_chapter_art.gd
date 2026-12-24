extends RefCounted
## The story chapter pictures: the right size, small enough, and the ones that were looked at.

const DIR: String = "res://assets/ui/chapters/"
const NAMES: Array[String] = ["arrival", "trusted", "approx", "silk", "bearer", "breeder", "wild", "export"]
const SIZE := Vector2i(1280, 720)
const MOST_BYTES: int = 400000


func test_every_chapter_picture_loads_at_its_size() -> String:
	for id: String in NAMES:
		var picture: Texture2D = load(DIR + id + ".webp") as Texture2D
		if picture == null:
			return "%s does not load as a picture" % id
		if Vector2i(picture.get_size()) != SIZE:
			return "%s is %s, not %s" % [id, picture.get_size(), SIZE]
	return ""


func test_every_chapter_picture_is_small_and_the_one_in_the_readme() -> String:
	var readme: String = FileAccess.get_file_as_string(DIR + "README.md")
	if readme.is_empty():
		return "no README beside the chapter pictures"
	for id: String in NAMES:
		var path: String = DIR + id + ".webp"
		var bytes: int = FileAccess.get_file_as_bytes(path).size()
		if bytes == 0 or bytes > MOST_BYTES:
			return "%s is %d bytes, want 1 to %d" % [id, bytes, MOST_BYTES]
		var row: String = ""
		for line: String in readme.split("\n"):
			if line.begins_with("| `%s.webp` |" % id):
				row = line
		if row.is_empty():
			return "%s has no row in the README" % id
		if not row.contains(FileAccess.get_sha256(path)):
			return "%s is not the picture the README names: look at it, then run tools/chapter_art.py" % id
	return ""


func test_no_picture_lies_there_without_a_name() -> String:
	for file: String in DirAccess.get_files_at(DIR):
		var name: String = file.trim_suffix(".import")
		if name != "README.md" and not (name.get_extension() == "webp" and NAMES.has(name.get_basename())):
			return "%s is not a chapter picture this test knows, and it would ship with the game" % file
	return ""


func test_every_chapter_has_its_picture_and_every_picture_its_chapter() -> String:
	var ids: Array[String] = []
	for chapter: Dictionary in StoryChapters.all():
		ids.append(str(chapter["id"]))
	if ids != NAMES:
		return "the chapters are %s, the pictures are %s" % [ids, NAMES]
	return ""
