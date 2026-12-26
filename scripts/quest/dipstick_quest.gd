class_name DipstickQuest
extends SideRules

const ID: String = "the_honest_dipstick"
const STAGES: Array[String] = ["asked", "looked", "caught", "marked", "known", "given"]

func stages() -> Array[String]:
	return STAGES
