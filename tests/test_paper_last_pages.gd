extends RefCounted
## The last pages in the old dark look stand on paper (slice 1263), and the map's signs keep
## clear of each other on a phone.

const Readable := preload("res://tests/test_phone_readable.gd")
const Seldom := preload("res://tests/test_paper_seldom_pages.gd")
const Paper := preload("res://tests/test_paper_pages.gd")
## Each opens without its story, and its close() does nothing here.
const PAGES: Array[String] = [
	"barrel_ui", "breakfast_ui", "bridge_ui", "burrow_bed_ui", "burrow_book_ui",
	"catch_cup_ui", "certainty_ui", "chet_radio_ui", "claim_ui", "clock_ui", "door_grease_ui",
	"elevator_choice_ui", "elevator_desk_ui", "elevator_missing_ui", "elevator_rack_ui",
	"elevator_sheet_ui", "form_c1_ui", "hut_ui", "hygrometer_case_ui", "liar_ui",
	"old_standards_ui", "picker_ui", "ping_ui", "pucker_bench_ui", "quiet_ui", "ring_ui", "river_pump_ui",
	"short_ui", "somewhere_ui", "star_ui", "sticks_ui", "survey_ui", "title_menu",
	"umbra_card_ui", "umbra_globe_ui", "umbra_meter_ui", "umbra_now_ui", "umbra_strip_ui", "umbra_talk_ui",
	"vote_ui", "well_ui",
]


func _opened(name: String) -> void:
	var page: Node = Readable.new()._kept_open(load("res://scripts/ui/%s.gd" % name), name).new()
	(Engine.get_main_loop() as SceneTree).root.add_child(page)
	for method: Dictionary in page.get_method_list():
		if method.name in ["open", "open_page"] and method.args.size() == method.default_args.size():
			page.call(method.name)
			break
	if page is CanvasItem or page is CanvasLayer:
		page.set("visible", true)


func _wrong(pages: Array[Node]) -> String:
	var words: int = 0
	var sheets: int = 0
	var seldom := Seldom.new()
	for page: Node in pages:
		for node: Node in [page] + page.find_children("*", "Control", true, false):
			var it := node as Control
			if it == null or not Readable._shown(it):
				continue
			if it is PanelContainer:
				var box := it.get_theme_stylebox(&"panel") as StyleBoxFlat
				sheets += int(box != null and box.bg_color == NotebookPaper.PAPER)
			if not (it is Label or it is Button) or str(it.get("text")).strip_edges() == "":
				continue
			words += 1
			var off: bool = it is Button and (it as Button).disabled
			var reads: float = Paper._contrast(it.get_theme_color(&"font_disabled_color" if off else &"font_color"), seldom._behind(it, off))
			if reads < Paper.READS:
				return "'%s' reads at %.1f to 1" % [it.get("text"), reads]
	return "no words are on it" if words == 0 else "it is not on paper" if sheets == 0 else ""


func test_the_last_pages_stand_on_paper_and_read_well() -> String:
	var readable := Readable.new()
	return await readable._on_a_phone(func(_zoom: PhoneZoom) -> String:
		var bad: PackedStringArray = []
		for name: String in PAGES:
			var said: String = await readable._with_page(_opened.bind(name), _wrong)
			if said != "":
				bad.append("%s: %s" % [name, said])
		return "\n".join(bad))


func test_no_two_signs_of_the_phones_map_lie_on_each_other() -> String:
	var map := FarmMapUI.new()
	var rows: Array[Dictionary] = []
	for row: Array in [["a", "work", 0.0], ["b", "people", 1.0], ["c", "work", 2.0], ["d", "travel", 300.0]]:
		rows.append({"id": row[0], "kind": row[1], "at": Vector2(row[2], 0.0), "present": true})
	map._rows = rows
	map.selected_id = ""
	var rect := Rect2(0, 0, 400, 400)
	var ids: Callable = func() -> Array: return map.signed_rows(rect).map(func(row: Dictionary) -> String: return row.id)
	map._grown = 1.0
	var large: Array = ids.call()
	map._grown = 2.0
	var small: Array = ids.call()
	map.selected_id = "c"
	var picked: Array = ids.call()
	map.free()
	if large != ["a", "b", "c", "d"]:
		return "A large window leaves out a place: %s." % [large]
	if small != ["d", "b"]:
		return "On a phone the signs are %s, not the road and the person." % [small]
	return "" if picked == ["c", "d"] else "The picked place has no sign of its own: %s." % [picked]
