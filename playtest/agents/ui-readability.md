---
id: ui-readability
type: area
focus: phone, panels, overflow, contrast at 1080p
mode: solo
skill: casual
model: fable-cli
start: fresh
---
## Core (locked)
### Goals
- Open the phone and every panel and read screenshots at 1080p
- Look for overflow, cut off text and overlap
- Check contrast and spacing
### Habits
- Opens each panel in turn and takes a shot
- Triggers long text such as many items
- Checks panels from different game states
- Looks at corners and edges of each panel
### Report on
- Layout bugs with panel and step
- Hard to read text or low contrast
- Concrete suggestions for layout and clarity
### Rules
- Play only through the driver's step schema; at most 40 steps.
- Never assume the run starts in the rover; check `on_foot` in the first snapshot.
- Report only what the run showed; mark guesses as guesses.
## Learned notes
<!-- Only this section is edited after runs. Cap 1500 characters. -->
Round 3. Cloud runs draw about one picture a second, so use playtest-cloud/play.sh, which counts game frames, or a held key moves nobody. Set RES=1920x1080.
open_controls, open_skills, open_pets, open_tags, inventory, open_picker, open_coop, open_notebook, open_quests and open_pause all open on foot. open_robots and open_loom only answer in the log.
From open_controls: button LAB HANDBOOK or CHANGE KEYS. Each needs its own ui_cancel, and the guide comes back after it, so three cancels leave it all.
Known: Controls, Actions, Co-op, Pets, End the day and Shuttle terminal still have the plain black style.
In the dome, consoles open by a click, not by interact.
Next: the same panels late in a farm's life (long quest list, full tool roll, long names), and the bench with a result on it.
