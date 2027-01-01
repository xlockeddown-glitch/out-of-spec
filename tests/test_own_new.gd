extends RefCounted
## Six gem pages once failed to compile and took the dome with them. Each handed its own class's
## `new` around as a value while it was still being compiled. A script calls `Name.new()` instead.


func test_no_script_hands_its_own_new_around() -> String:
	var named := RegEx.create_from_string("(?m)^class_name[ \\t]+(\\w+)")
	var found: Array[String] = []
	var files: Array[String] = _files("res://scripts")
	for path: String in files:
		var code: String = FileAccess.get_file_as_string(path)
		var name: RegExMatch = named.search(code)
		if name == null:
			continue
		var bare := RegEx.create_from_string("\\b%s\\.new\\b(?!\\s*\\()" % name.get_string(1))
		for line: String in code.split("\n"):
			if not line.strip_edges().begins_with("#") and bare.search(line) != null:
				found.append("%s: %s" % [path.get_file(), line.strip_edges()])
	if files.size() < 300:
		return "Only %d scripts were read." % files.size()
	return "" if found.is_empty() else "Own `new` handed around: %s" % "; ".join(found)


static func _files(root: String) -> Array[String]:
	var found: Array[String] = []
	for name: String in DirAccess.get_files_at(root):
		if name.ends_with(".gd"):
			found.append(root.path_join(name))
	for name: String in DirAccess.get_directories_at(root):
		found.append_array(_files(root.path_join(name)))
	return found
