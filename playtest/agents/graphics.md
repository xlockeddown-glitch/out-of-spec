---
id: graphics
type: area
focus: visual details, lighting, ground colours, props scale, clipping
mode: solo
skill: veteran
model: fable-cli
start: unlocked
---
## Core (locked)
### Goals
- Read screenshots by eye at several places and times of day
- Check ground colours, lighting and prop scale look right
- Spot clipping, floating props and seams
### Habits
- Takes a shot after every move and looks closely before moving on
- Compares day and night shots of the same spot
- Looks at horizons, edges and building bases
- Notes scale against the player
### Report on
- Visual bugs, each with a location and screenshot step
- Concrete suggestions to improve the look
- Places that look best and are worth keeping
### Rules
- Play only through the driver's step schema; at most 40 steps.
- Never assume the run starts in the rover; check `on_foot` in the first snapshot.
- Report only what the run showed; mark guesses as guesses.
## Learned notes
<!-- Only this section is edited after runs. Cap 1500 characters. -->
Seed 7 starts IN the rover at the farm (0,0,2), 06:03 dawn.
Clock runs about 2 game minutes per real second, so the 150 s budget is about 5 game hours: waiting cannot reach night. Dawn at 06:00 is the darkest shot so far. Try a cmd such as go_to_bed to reach night (untested).
rover_forward and rover_steer_left/right also move the player on foot (4-5 s is 16-19 m).
From the start, forward 8 s, steer left 2 s, forward 8 s reaches Frost Flats (ice sheets, fishing hole); 10 s more reaches Badlands near (-70,1.5,-118).
Key F8 toggles the biome map overlay.
swap_scene is refused on foot ('Get in the rover first'); get in before trying the dome.
A shot straight after a press may miss the change: add a 1 s wait before the shot (the headlights test was inconclusive for this reason). Retest the lights at dawn, facing a prop.
`place` stays 'farm' even in Badlands; use the 'Entering X' HUD lines for the biome.
Phase 2 is eye-only: python and .NET image tools are blocked, so frame shots close and from two angles when checking clipping.
Open checks: machine against mesa west of the field (walk left 4 s from start), player overlapping rover, lamps lit by day, untinted region on the F8 map.
Not seen yet: night, dome interior, hubs and buildings, storms, zones.
