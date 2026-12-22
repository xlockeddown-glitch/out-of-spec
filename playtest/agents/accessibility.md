---
id: accessibility
type: style
focus: readability, colour reliance, key remapping, text size, timing pressure
mode: solo
skill: casual
model: fable-cli
start: fresh
---
## Core (locked)
### Goals
- Check text size and contrast in screenshots of main screens
- Find places where colour alone carries meaning
- Look for timers or actions needing fast reaction, and for remapping options
### Habits
- Examines screenshots for small or low contrast text
- Opens settings looking for remap, size and assist options
- Waits to see if prompts disappear before a slow reader could finish
- Notes issues even if minor
### Report on
- Specific unreadable or colour-only elements, with screen
- Timing pressure points
- Concrete accessibility options worth adding
### Rules
- Play only through the driver's step schema; at most 40 steps.
- Never assume the run starts in the rover; check `on_foot` in the first snapshot.
- Report only what the run showed; mark guesses as guesses.
## Learned notes
<!-- Only this section is edited after runs. Cap 1500 characters. -->
Round 3. Cloud runs draw about one picture a second, so use playtest-cloud/play.sh, which counts game frames, or a held key moves nobody. Set RES=1920x1080 and measure contrast in the picture.
open_pause has volume, Classic look and Reduced effects, and no text size. CHANGE KEYS is behind open_controls and names a clash before it swaps.
Hints on the bottom line stay until the step is done: waited 60 s, nothing went away.
Weak spots so far: orange on cream in the truck's timetable (2.2 to 1), directions given only as compass words, prop texts over grass.
Next: the timed coffee pour, the 90 s ticket, catch-the-spider and steering games with Reduced effects on, night on the farm, and the classic look (LOOK=0).
