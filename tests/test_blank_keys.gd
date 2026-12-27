extends RefCounted
## No key or label may be blank because of its size: the pixel font is drawn at whole
## multiples of its design size, and half of that or less rounds to nothing.

const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
## The scenes that hold most panels, and the phone in the field.
const SCENES: Array[String] = ["res://scenes/main_farm.tscn", "res://scenes/dome_interior.tscn",
	"res://scenes/basalt_tunnels.tscn", "res://scenes/title_menu.tscn"]


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## Every Label and Button under `node`, shown or not, whose font at its size draws nothing.
func _blank(node: Node) -> Array[String]:
	var out: Array[String] = []
	for text: Control in node.find_children("*", "Label", true, false) + node.find_children("*", "Button", true, false):
		var size: int = text.get_theme_font_size(&"font_size")
		if text.get_theme_font(&"font").get_string_size("LOOM", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= 0.0:
			out.append("%s \"%s\" at size %d" % [text.name, text.get(&"text"), size])
	return out


func test_the_theme_knows_when_the_pixel_font_is_blank() -> String:
	var font: Font = ScopeTheme.display_font()
	for size: int in range(6, 65):
		var drawn: bool = font.get_string_size("LOOM", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > 0.0
		if ScopeTheme.display_font_shows(size) != drawn:
			return "At size %d the font draws something: %s." % [size, drawn]
	if ScopeTheme.display_font_shows(12) or not ScopeTheme.display_font_shows(13):
		return "A 25 px font shows from size 13 up."
	return ""


func test_every_key_on_the_phone_shows_its_words() -> String:
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	preload("res://tests/test_phone_scope.gd").mount_open(_root(), hud)
	var stock: Array[Dictionary] = [{"id": "reference_gauge", "text": "BUY REFERENCE GAUGE: 450 CR", "disabled": false}]
	var jobs: Array[Dictionary] = [{"text": "Recal", "disabled": false}, {"text": "Dome seal", "disabled": true}]
	hud.show_bram("Treads for ore.", 6, 9, false)
	hud.show_standards(stock, "")
	hud.show_wheel_service("Wheel nuts due", true)
	hud.show_fuel_can()
	hud.show_jobs(PackedStringArray(["Dome seal check"]), jobs, "", "Next slot at lab level 5")
	hud.set_loom("needs lab level 40")
	var problem: String = "; ".join(_blank(hud))
	# The keys that were blank: each one is there, with words on it.
	var words: PackedStringArray = []
	for key: Button in hud.find_children("*", "Button", true, false):
		words.append(key.text)
	var all: String = "|".join(words)
	for wanted: String in ["LOOM (needs lab level 40)", "Wheel nuts due", "Talk to Bram", "Talk to Dr. Lin", "BUY REFERENCE GAUGE", "ACCEPT Recal", "ACCEPT Dome seal"]:
		if problem == "" and not all.contains(wanted):
			problem = "No key says \"%s\": %s" % [wanted, all]
	if problem == "" and hud._fuel_can_button.text == "":
		problem = "The fuel can key has no words."
	hud.show_standards([] as Array[Dictionary], "Tier 1 standards: pass one audit clean and Bram will sell them.")
	hud.show_jobs(PackedStringArray(), [] as Array[Dictionary], "No offers today")
	if problem == "":
		problem = "; ".join(_blank(hud))
	_root().remove_child(hud)
	hud.free()
	return problem


func test_no_key_or_label_in_the_main_scenes_is_blank() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var problem: String = ""
	for path: String in SCENES:
		var scene: Node = (load(path) as PackedScene).instantiate()
		_root().add_child(scene)
		await (Engine.get_main_loop() as SceneTree).process_frame
		var blank: Array[String] = _blank(scene)
		if problem == "" and not blank.is_empty():
			problem = "%s: %s" % [path.get_file(), "; ".join(blank)]
		_root().remove_child(scene)
		scene.free()
	SaveGame.restore(held)
	return problem
