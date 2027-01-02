class_name LongListPage
extends VBoxContainer
## A further page of Kestrel's Long List, after the yard's. LongListUI makes one of each in
## more_pages(), shows its tab, and asks it the things below. A page draws its own words and
## buttons and sends its own command. LongListStand shows a model.
## A button that spends takes two presses, and is tagged careful (PadPlace.tag).


## The word on its tab.
func tab() -> String:
	return ""


## The picture on its tab (PaperSticker).
func picture() -> StringName:
	return &"star"


## Whether it is in the list at all today.
func is_there() -> bool:
	return true


## It is turned to: show the first thing, and nothing half pressed.
func open_page() -> void:
	refresh()


## The list closes, or another page is turned to.
func close_page() -> void:
	pass


## Something it may show has changed (the wallet, the farm).
func refresh() -> void:
	pass


## What the pad and the keys start on.
func first_focus() -> Control:
	return null


## Esc and BACK: true when that took back a half pressed button, false to close the list.
func step_back() -> bool:
	return false


## The things to pick from are flat paper, and the one on the stand is mint with a dark edge.
static func mark_rows(rows: Dictionary[String, Button], picked: String) -> void:
	for id: String in rows:
		PaperTheme.mark(rows[id], PaperTheme.MINT if id == picked else NotebookPaper.PAPER, id == picked, 14.0, 14.0)
