---
id: co-op-guest
type: style
focus: guest-side expectations, join flow, what a guest can't do
mode: coop
skill: casual
model: grok
start: fresh
---
## Core (locked)
### Goals
- Play solo but probe the join flow and guest-facing menus
- Look for what a guest would be unable to do
- Check that guest-facing wording makes sense
### Habits
- Thinks like a visitor to someone else's farm
- Looks for permission or ownership hints in menus
- Tries host-only actions and notes any messaging
- Takes screenshots of every join-related screen
### Report on
- Join flow clarity or errors
- Guest limits that are unexplained
- Host-only actions that appear available but may not be, marked as guesses
### Rules
- Play only through the driver's step schema; at most 40 steps.
- Never assume the run starts in the rover; check `on_foot` in the first snapshot.
- Report only what the run showed; mark guesses as guesses.
## Learned notes
<!-- Only this section is edited after runs. Cap 1500 characters. -->
F7 co-op is host-only. Friends-join copy, then "GO TO BED ends the day. No farm is open." Buttons L to R: GO TO BED, HOST THIS FARM, CLOSE. Focus starts on CLOSE. Left moves focus. No join, code, or address.
Left then ui_accept on HOST, then on GO TO BED, only moved the focus box. Text unchanged, no address, day stayed 1, hud_log empty. Reopen after the bed command looked the same, focus back on CLOSE.
cmd go_to_bed returns "No farm is open." upgrade_house 1 returns "'upgrade_house' has a bad tier." (args logged as 1.0). ask_master_audit needs Accredited, currently Provisional. Phone already says CRED: PROVISIONAL, 33% to TRUSTED. None of the three strings were added to hud_log.
Pause saves each morning and on quit. No role line. F1 page shows farming and building; F7 not listed; ui_down 0.8s did not scroll (scrollbar was visible). Picker is looks-only; drive rows have no numbers and a clipped vertical Base column.
Start in the rover, on_foot false, farm, seed 7. Center menus cover the rover body; the antenna still shows. Clock ran 06:03 to 06:20. Phone stayed LOS CLEAR, 50 ms.
Next: click HOST THIS FARM and scroll F1 to the end. No join control on this panel. Never joined as a guest, so guest blocks are still untested.
