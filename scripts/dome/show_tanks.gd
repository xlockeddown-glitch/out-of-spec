class_name ShowTanks
extends Node3D
## Kestrel's show tarantulas (SpecialPets) in the dome: each in a ShowTank that hangs from the ceiling
## at the right, over the house door, and is there only once she is bought. A click says who she is.
## Drawn from GameState.show_tarantulas alone. They are no enclosures, so nothing here has a climate,
## a light, silk or a molt. Places and cards are [PLACEHOLDER].

## What the dome should say.
signal said(text: String)

const VERB: String = "Look"
## Where each tank's foot is, m in the dome, and how large it hangs there: beside the last lamp, the
## long one over the other two, and clear of the house's sign.
const PLACES: Dictionary[String, Vector3] = {
	"goliath_birdeater": Vector3(3.45, 4.00, 1.51),
	"gooty_sapphire": Vector3(3.56, 3.25, 1.23),
	"greenbottle_blue": Vector3(4.25, 3.42, 1.23),
}
const SCALES: Dictionary[String, float] = { "goliath_birdeater": 0.69, "gooty_sapphire": 0.64, "greenbottle_blue": 0.56 }
## They hang turned toward the middle of the room, where the picture is taken from.
const TURN_DEG: float = -34.0
const CARD_M: float = 0.2
const ROD_M: float = 0.02
const CEILING_Y: float = 6.2

var tanks: Dictionary[String, Node3D] = {}


## Hangs them in `dome`. A look says its words through `say`.
static func hang(dome: Node3D, say: Callable) -> void:
	var made := ShowTanks.new()
	made.name = "ShowTanks"
	dome.add_child(made)
	made.said.connect(say)
	# The closer look at a tank (TankCloseup), once the dome has one.
	var closeup: Variant = dome.get(&"closeup")
	if closeup is Object and (closeup as Object).has_method(&"watch"):
		for id: String in made.tanks:
			var tank: ShowTank = made.tanks[id].get_node("ShowTank")
			closeup.call(&"watch", inspect_of(made.tanks[id]), tank, [tank.spider] as Array[Node3D])


static func inspect_of(holder: Node3D) -> Clickable:
	return holder.get_node("Inspect")


func _ready() -> void:
	for id: String in PLACES:
		tanks[id] = _hang(id)
	GameState.show_tarantulas_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	for id: String in tanks:
		var here: bool = GameState.show_tarantulas.has(id)
		tanks[id].visible = here
		if inspect_of(tanks[id]).enabled != here:
			inspect_of(tanks[id]).enabled = here


func _hang(id: String) -> Node3D:
	var row: Dictionary = SpecialPets.row(id)
	var holder := Node3D.new()
	holder.name = id.to_pascal_case()
	holder.position = PLACES[id]
	holder.rotation_degrees.y = TURN_DEG
	holder.scale = Vector3.ONE * SCALES[id]
	add_child(holder)
	var tank: ShowTank = ShowTank.make(id)
	holder.add_child(tank)
	var out: Vector3 = tank.outside()
	var front: float = out.z / 2.0 + 0.03
	PetModel._box(Vector3(0.0, -0.02, 0.03), Vector3(out.x + 0.06, 0.04, out.z + 0.06), ShowTank.FRAME, holder)
	PetModel._box(Vector3(0.0, -CARD_M / 2.0, front + 0.02), Vector3(out.x + 0.06, CARD_M, 0.03), ShowTank.FRAME, holder)
	_card_line(holder, str(row["card"]), 28, Vector3(0.0, -0.058, front + 0.04), Color(1.0, 0.86, 0.62), out.x)
	_card_line(holder, str(row["from"]), 21, Vector3(0.0, -0.155, front + 0.04), Color(0.85, 0.8, 0.72), out.x)
	var rod: float = (CEILING_Y - PLACES[id].y) / SCALES[id]
	for side: float in [-1.0, 1.0]:
		PetModel._box(Vector3(side * (out.x + 0.04) / 2.0, rod / 2.0, -out.z / 2.0), Vector3(ROD_M, rod, ROD_M), ShowTank.RIM, holder)
	var lamp := OmniLight3D.new()
	lamp.name = "TankLamp"
	lamp.light_color = Terrarium.LAMP_WARM.lerp(Color.WHITE, 0.6)
	lamp.light_energy = 0.4
	lamp.omni_range = 1.3
	lamp.shadow_enabled = false
	lamp.position = Vector3(0.0, out.y * 0.8, out.z * 0.55)
	holder.add_child(lamp)
	var click := Clickable.new()
	click.name = "Inspect"
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = "Look at the %s" % SpecialPets.title(id)
	click.verb = VERB
	click.enabled = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(out.x, out.y, out.z)
	shape.shape = box
	shape.position.y = out.y / 2.0
	click.add_child(shape)
	click.clicked.connect(func() -> void: said.emit(SpecialPets.look_text(GameState, id)))
	holder.add_child(click)
	return holder


func _card_line(parent: Node3D, text: String, font_size: int, at: Vector3, color: Color, wide: float) -> void:
	var line := Label3D.new()
	line.text = text
	line.pixel_size = 0.004
	line.font_size = font_size
	line.outline_size = 6
	line.modulate = color
	line.position = at
	parent.add_child(line)
	var needs: float = line.font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x * line.pixel_size if line.font != null \
		else ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x * line.pixel_size
	line.pixel_size *= minf(1.0, wide / needs)
