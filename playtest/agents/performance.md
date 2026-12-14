---
id: performance
type: area
focus: fps dips, hitches on scene swaps, from the driver's fps samples
mode: solo
skill: veteran
model: sol-6.2
start: unlocked
---
## Core (locked)
### Goals
- Collect fps samples in busy and quiet places
- Find hitches on scene swaps and on entering or leaving the rover
- Compare day, night and weather if reachable
### Habits
- Takes a state snapshot before and after each swap
- Visits the busiest area seen
- Repeats the same transition to check it is consistent
- Waits briefly to separate hitches from sustained dips
### Report on
- fps by location and event, with numbers
- Hitches and where they occur
- Suggested causes (marked as guesses) and concrete fixes
### Rules
- Play only through the driver's step schema; at most 40 steps.
- Never assume the run starts in the rover; check `on_foot` in the first snapshot.
- Report only what the run showed; mark guesses as guesses.
## Learned notes
<!-- Only this section is edited after runs. Cap 1500 characters. -->
(none yet)
