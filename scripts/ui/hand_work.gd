class_name HandWork
extends VBoxContainer
## A small job on a side quest's page that the player does by hand. The page's card asks for it with
## bench: {art: Callable(canvas, value)} for a picture alone, and for a job also
##   kind: "press" (something sways, press when it is in place), "hold" (hold, then let go in place),
##         "keep" (hold and let go to stay in place for a while) or "run" (press to start and to stop)
##   key, run_key: the button's words, the second once a "run" is going
##   off_key: the button's words with the mini-games off, when "key" asks the player to hold it
##   from, to: where the job counts as done. top: the end of the scale. rate: how much of it a second moves.
##   low, high: what to say when the player stopped too early or went too far
##   seconds: how long "keep" lasts. read: the reading that is sent when the job is done.
##   id: tells two jobs on the same page apart.
## With the mini-games off, one press does the job.

const ART_PX := 128.0
## A "keep" value falls this much faster than it rises.
const DROP := 1.25
## Says on the page that the last job's key had the focus, so the next one gets it.
const NEXT := &"next_hand_work"

class Bench extends Control:
	var art: Callable
	var value := 0.0
	## The lowest and highest value that count.
	var place := Vector2.ZERO

	func _draw() -> void:
		art.call(self, value)

var job: Dictionary
var value := 0.0
var kept := 0.0
## A SideCardUI, or another page with the same few parts (BreakfastUI).
var page: Node
var key: Button
var bench := Bench.new()
var _spent := 0.0
var _going := false
var _down := false
var _was_down := true  # The press that opened the page must end first.
var _done := false
var _bar: ProgressBar


static func off() -> bool:
	return MinigameSettings.mode() == MinigameSettings.Mode.OFF


static func add_to(card_page: Node, parent: Control, bench_job: Dictionary) -> HandWork:
	var work := HandWork.new()
	work.page = card_page
	work.job = bench_job
	work.add_theme_constant_override(&"separation", 8)
	work.bench.art = bench_job.art
	work.bench.value = bench_job.get("still", 0.0)
	work.bench.custom_minimum_size.y = bench_job.get("tall", ART_PX)
	work.bench.clip_contents = true
	work.bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work.add_child(work.bench)
	parent.add_child(work)
	if bench_job.has("kind"):
		work.bench.place = work.band()
		if bench_job.kind == "keep":
			work._bar = ProgressBar.new()
			work._bar.show_percentage = false
			work._bar.max_value = 1.0
			work._bar.step = 0.0
			work._bar.custom_minimum_size.y = 12
			work._bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			work.add_child(work._bar)
		card_page._button(work, bench_job.get("off_key", bench_job.key) if off() else bench_job.key, work._pressed)
		work.key = card_page._stops.back()
		work.key.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS if bench_job.kind in ["press", "run"] else BaseButton.ACTION_MODE_BUTTON_RELEASE
	work.set_process(bench_job.has("kind"))
	return work


## The edges of the place where the job counts, wider or narrower with the player's own setting.
## A "run" waits for something the player sees happen, and that comes at the same time on every setting.
func band() -> Vector2:
	if job.kind == "run":
		return Vector2(job.from, job.to)
	var middle: float = (job.from + job.to) / 2.0
	var half: float = (job.to - job.from) / 2.0 * MinigameSettings.sweet_factor(MinigameSettings.mode())
	return Vector2(middle - half, middle + half)


func _pressed() -> void:
	if _done:
		return
	if off():
		value = (job.from + job.to) / 2.0
		_finish()
	elif job.kind == "press":
		_judge()
	elif job.kind == "run":
		if _going:
			_judge()
		else:
			_going = true
			value = 0.0
			key.text = PlayerText.glue(job.run_key)
			say("")


func say(words: String) -> void:
	page._shell.note.text = PlayerText.glue(words)


func _judge() -> void:
	var place := band()
	if value < place.x:
		say(job.low)
	elif value > place.y and job.kind != "run":
		say(job.high)
		if job.kind == "hold":
			value = 0.0
	else:
		_finish()


func _finish() -> void:
	_done = true
	say("")
	page.set_meta(NEXT, true)
	# The page takes no press in its first moments, so a quick hand waits for it here.
	while is_inside_tree() and (page._busy or Time.get_ticks_msec() < page._hold_until):
		await get_tree().process_frame
	if not is_inside_tree():
		return
	await page._send(&"side_read", job.read)
	if is_inside_tree() and key in page._stops:  # The farm said no, so the job can be tried again.
		_done = false
		_going = false
		value = 0.0
		kept = 0.0


func _holding() -> bool:
	return key.is_pressed() or (key.has_focus() and Pads.is_action_down(&"ui_accept"))


func _process(delta: float) -> void:
	if page.has_meta(NEXT) and not _done and not page._busy and Time.get_ticks_msec() >= page._hold_until:
		page.remove_meta(NEXT)
		key.grab_focus()
	_down = _holding()
	if _was_down and not _down:
		_was_down = false
	if not _done and not off():
		tick(delta, _down and not _was_down)
	bench.value = value
	bench.queue_redraw()
	if _bar:
		_bar.value = kept / float(job.seconds)


## One step of the job. Split from _process so a test can run it without waiting.
func tick(delta: float, down: bool) -> void:
	var step: float = job.rate * MinigameSettings.speed_factor(MinigameSettings.mode()) * delta
	match job.kind:
		"press":
			_spent += step
			value = (sin(_spent * TAU) * 0.5 + 0.5) * float(job.top)
		"run":
			if _going:
				value = minf(value + step * job.top, job.top)
				if value >= job.top:  # Nobody pressed, so the clock stands still at the end.
					_judge()
		"hold":
			if down:
				value = minf(value + step * job.top, job.top)
				_going = true
			elif _going:
				_going = false
				_judge()
		"keep":
			value = clampf(value + step * job.top * (1.0 if down else -DROP), 0.0, job.top)
			var place := band()
			if value > place.y:
				if kept > 0.0:
					say(job.high)
				kept = 0.0
			elif value >= place.x:
				kept += delta
				if kept >= job.seconds:
					_finish()
			else:
				kept = maxf(0.0, kept - delta * 0.5)
