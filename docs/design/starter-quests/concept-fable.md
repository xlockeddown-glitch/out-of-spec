*Concept by Claude Fable 5.2, 2026-12-05. It could read the repo (CLI).*

# Starter quest series: "Surface Desk"

One finding first, because it shapes the rewards. The existing rewards in `data/quests.json` already carry a player past the target: a clean first audit pays 250 lab XP, and `every_sticker_counts` adds another 250. So this series pays almost no lab XP; it pays credits, skill XP and keepsakes, and wraps the quests that already pay.

## 1. The sender

**Name options**
- **MSA, Mars Surface Administration** (my pick: reads as "Mars NASA" at a glance).
- **ARES, Agency for Regolith and Environmental Survey** (a backronym the agency is slightly embarrassed by).
- **TSO, Tharsis Surface Office** (smaller and more local).

**Who they are.** The public agency that owns the ground, the relay satellite and the weather service. It is underfunded, earnest and staffed by one duty officer per shift.

**How the three relate**
- **MSA** is the customer of your numbers. Your humidity, timing and soil readings feed its bulletins. It cannot fine you or release you from the contract; it can only ask politely and pay small stipends.
- **BNH** is MSA's habitat contractor and holds your contract.
- **OIRM** is independent of both and keeps the standards everyone traces to.

**Voice.** Every number has a unit, and usually an uncertainty. No exclamation marks. MSA apologises for its budget, never for the physics, and signs "MSA Surface Desk". BNH is warm and slippery; MSA is dry and on your side.

**Sample texts**
> Good morning. Sunrise was at 06:12 ± 1 min. We are required to tell you that. MSA Surface Desk

> Stipend sent: 30 CR. This is the largest amount we may send without a form. MSA Surface Desk

> BNH says you signed page 47(b). We have read page 47(b). We are sorry. MSA Surface Desk

## 2. The quests

Lab XP is a running total and includes wrapped rewards. Thresholds: L3 105, L4 166, L5 232, L6 305, L7 386, L8 474, L9 572, L10 679.

### 1. Signal Check (player scope)
- **Trigger:** day 1, 20 s after the first move.
- **Text:** "This is the Mars Surface Administration. You are our newest surface operator. Please confirm your link: open the controls guide, then your quest log, then read the farm board. MSA Surface Desk"
- **Steps:** open the controls guide, open the quest log, visit the farm board.
- **Teaches:** where help lives, before anything is needed.
- **Reward:** 20 CR. Lab XP 0, L1.
- **Surprise:** the reply reads "Link confirmed. Lag 450 ms. That is poor. It is also your job. Later."
- **Hook:** Lin's `first_water` and `read_the_probe` on the board, reused unchanged (+50, **L2**).

### 2. Headcount (farm)
- **Trigger:** quest 1 done.
- **Text:** "Census day. We need a count of tarantulas at your station. We believe the answer is 1. Please confirm with the catch cup in the dome."
- **Steps:** try the catch cup (it fails), calibrate the Terrarium Hygrometer at the bench, then use the cup again.
- **Teaches:** as-found and as-left, tolerance, and that an expired sticker means "unknown", not "wrong".
- **Reward:** 40 CR, Calibration XP 40, keepsake *Census Form, 1 spider*. It wraps `first_calibration` (+50) and the calibration itself (+25). Total 125, **L3**.
- **Surprise:** after the cup fails, MSA texts: "The cup trusts the hygrometer. The hygrometer's sticker expired before you landed. Nobody knows what it reads. Start at the bench." After the calibration it sends a receipt built from the real bench log (see section 7).
- **Hook:** "Count confirmed: 1 ± 0. Now your rover."

### 3. Pulls to the Left (player)
- **Trigger:** the steering encoder first goes amber, or day 2.
- **Text:** "Your rover's steering encoder drifts as you drive. After about 130 m it will lie to you. Zero it from your phone, then see Bram about the wheels."
- **Steps:** drive until amber, use ZERO STEERING, then do Bram's `to_the_click`.
- **Teaches:** drift from use against drift from time. A zero is a check you do yourself, not a calibration, so it does not renew the sticker.
- **Reward:** 30 CR, Robotics XP 40. Wrapped +100. Total 225, **L4**.
- **Surprise:** Bram says, "The agency told you to see me? They still owe me for a rover."
- **Hook:** "You have a plot. Is your soil probe telling the truth?"

### 4. Ground Truth (farm)
- **Trigger:** quest 3 done. It wraps Lin's `thirsty_probe`.
- **Text:** "Dr. Lin pays 15 % to 40 % less for crops grown out of spec. The probe decides what 'in spec' means. Please check the probe before the turnips do."
- **Steps:** calibrate the soil probe against the gravimetric kit, open the traceability chain at the bench, and sell one in-spec crate when it ripens.
- **Teaches:** a wrong instrument costs you quietly. The chain runs probe, kit, Bram's Tier 1, OIRM, and the TUR says whether the standard is good enough to judge.
- **Reward:** 50 CR, Agronomy XP 40, Uncertainty XP 30. Calibration +25. Total 250, **L5**.
- **Surprise:** the chain view shows MSA nowhere on it. The text reads: "Correct. We are not on the chain. We just believe it."
- **Hook:** "About that 450 ms."

### 5. Your Lag Is Our Lag (farm)
- **Trigger:** the first spool is ready, or day 3. It wraps Odalys's `a_clean_line`.
- **Text:** "The relay runs on spider silk. We did not design this. Collect a spool from the terrarium and seat it in the relay. If she is molting, leave her alone. She will finish."
- **Steps:** collect a spool, seat it in the relay, then read the uplink lag.
- **Teaches:** the spiders-to-silk-to-uplink loop, how to collect, and that a molt means waiting.
- **Reward:** 40 CR, Husbandry XP 50. Wrapped +100. Total 350, **L6**.
- **Surprise:** MSA's next message arrives visibly faster and says so: "This message reached you in 210 ms. Thank you."
- **Hook:** "With a clean line we can send survey marks."

### 6. Survey Marks (player)
- **Trigger:** quest 5 done.
- **Text:** "Old survey teams buried reference blocks near your farm. Run an ore survey, mine one fissure, and dig up one block. The controls guide lists the tools."
- **Steps:** each step shows its own "[E] verb" style prompt on screen: run an ore survey, mine a fissure, dig up a block, then check any instrument against it.
- **Teaches:** the hidden tools. A block check between calibrations is a real intermediate check: it tells you whether to trust the instrument, but not how to correct it.
- **Reward:** 40 CR, Earthworks XP 40, Field Ops XP 40. Lab XP stays 350, **L6**.
- **Surprise:** the block is stamped "PROPERTY OF MSA. IF FOUND, KEEP. WE CANNOT AFFORD POSTAGE."
- **Hook:** it counts toward Orin's `missing_blocks` gate. "Orin will want to hear about this."

### 7. Lights Off, Walk Slow (player)
- **Trigger:** the first evening after quest 6.
- **Text:** "Two notices for the tunnel mouth. One: the Sentinel bolts from lights and from hurry. Lights off, approach slowly. Two: recall is at 00:00. Rescue at 02:00 carries a fee. We do not set the fee."
- **Steps:** approach the Sentinel without it bolting, and be home before 00:00.
- **Teaches:** the Sentinel's rules and the tunnel clock, before either one bites.
- **Reward:** 30 CR, Field Ops XP 50, keepsake *Sentinel Sighting Form*.
- **Surprise:** if it bolts anyway: "It does that. Try tomorrow. Nothing is lost." The step stays open.
- **Hook:** "Inspector Vance audits every fifth morning. That is soon."

### 8. Sticker Survey (farm)
- **Trigger:** the morning before the first audit.
- **Text:** "Audit tomorrow. Each overdue instrument costs 50 CR. Walk your stickers today. Anything past half its interval is fair to calibrate now."
- **Steps:** calibrate three instruments on time.
- **Teaches:** intervals. A pass lengthens the interval and an out-of-tolerance as-found shortens it. Calibrating everything every day only wastes bench minutes.
- **Reward:** 50 CR, Calibration XP 60. Calibrations +75. Total 425, **L7**.
- **Surprise:** MSA forwards BNH's audit prep memo with one line highlighted: "Every Sticker Counts (stickers billed separately)".
- **Hook:** the audit itself.

### 9. Other Duties as Assigned (player)
- **Trigger:** any time from quest 5; it runs in parallel.
- **Text:** "Your contract lists 'other duties'. We found three. Do any two: weigh an animal, give a robot a card, or finish a daily ask from the board."
- **Steps:** any two of the three.
- **Teaches:** animals, robots and dailies exist, with no pressure to buy anything.
- **Reward:** 40 CR, plus 30 XP in each skill used.
- **Surprise:** weighing a hen gets the reply "1.9 kg. Thank you. That hen is now the best-measured hen on Mars."
- **Hook:** none. It is a side door.

### 10. Audit Morning (farm, the finale)
- **Trigger:** the first audit. It sits beside Vance's `every_sticker_counts` and Odalys's `warmly_dispatch`.
- **Text:** "Inspector Vance and AUD-1T are at your door. Whatever they find was already true yesterday. Good luck is not a metrological term, but good luck."
- **Steps:** have the audit on file.
- **Teaches:** an audit only reads what you already did. Credibility is the long game.
- **Reward:** 100 CR, 25 lab XP, keepsake *Surface Operator Card*.
- **Surprise:** on a clean audit, MSA texts before BNH does. On the forgiven audit: "Someone recalibrated your bench overnight and left a mug ring. We did not see who. We have a guess."

**Where it lands** (needs the tuning in section 6)

| Path | Sum | Lab level |
|---|---|---|
| Before the audit | 425 | L7 |
| Clean audit: +250 audit, +25 finale | 700 | **L10** |
| Forgiven audit: +100 `warmly_dispatch`, +25 finale | 550 | **L8** |

## 3. The finale and hand-off

The *Surface Operator Card* sits in the quest log and lists five standing notices in MSA's voice:
1. Audits come every fifth morning.
2. Everything drifts.
3. Flare nights start on day 10: "a trader appears. We have no comment".
4. Recall is at 00:00.
5. Credibility: Trusted at 30 opens paid jobs.

The last text reads: "You are now a certified surface operator. We have nothing more to teach you that we can afford. The Lava Tubes are open. Bram has better standards. OIRM will write to you when you matter to them. We will send the forecast."

The MSA thread then becomes a short morning forecast: days to the audit, instruments due, and flare odds. The quest-givers are now Lin, Bram, Orin, Vance, Kestrel and Chet.

## 4. The help and "look out for" layer

- **Do it once, early.** Quest 1 makes the player open the controls guide and the quest log. Later texts say "the controls guide lists it" and never name a key.
- **Prompts ride on the step.** `first_water` already carries a `prompt` field for the tilling hint that playtesters loved. Quests 3, 6 and 7 use the same field for ZERO STEERING, ore survey, dig and lights.
- **Warn one quest ahead.** Each hazard gets one text the evening before it can first happen.
- **The card and the forecast** replace a tutorial recap.

## 5. Playtest fixes

| Pain point | Fix |
|---|---|
| Hidden keys | Quest 6 step prompts, and quest 1's visit to the controls guide |
| Sentinel explained too late | Quest 7 explains it first; a bolt costs nothing |
| Catch cup doesn't point at the hygrometer | Quest 2 is built on that failure and names the cause |
| Steering red is noise | Quest 3 triggers at amber and teaches the zero |
| Molt and spools unclear | Quest 5 walks the whole loop |
| Fines barely matter | The series puts the stakes on crop price and credibility, which are real costs |
| Days feel short | No quest has a timer; quests 4, 5 and 9 overlap across days |

## 6. [NEW] list, smallest first

1. **Tuning, not a system:** set `every_sticker_counts` to 0 lab XP, since the audit already pays 250. Without this a clean first audit reaches 950 lab XP, past the L12 gate (about 927), in the first hour. This is Ryan's call.
2. Sender `msa` with its phone text files and ten quest entries.
3. Counters: open controls guide, open quest log, catch cup failed, zero steering, view traceability chain, run ore survey, Sentinel approached. Some may already exist; I did not check each one.
4. Prompt ids for the new step prompts.
5. An "any 2 of 3" step group for quest 9.
6. Text templates filled from the bench log (`{as_found}`, `{as_left}`, `{verdict}`), with a branch on the verdict.
7. A sender label on dispatch log lines. Threads and unread state can wait.
8. The morning forecast line after the finale.

To confirm against the code: exactly how the catch cup depends on the hygrometer, so quest 2's text states the true cause.

## 7. My single best idea

**The reading goes somewhere.** In quest 2, MSA has been using your hygrometer's number in its bulletins. When you calibrate, it sends a receipt built from the real bench log, never scripted. If the as-found was out of tolerance: "As-found: 6 % RH high. We have corrected 4 days of bulletins. This is why the bench freezes the as-found reading." If it passed: "As-found: within tolerance. Your old numbers stand. You could not have known that without checking." Both are true metrology, since an out-of-tolerance as-found means reviewing what the instrument measured since its last good calibration. It turns calibration from a chore that makes a light green into a number someone was relying on.

