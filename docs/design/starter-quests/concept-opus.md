*Concept by Claude Opus 5.5, 2026-12-05. It saw only the brief, not the repo.*

# Starter Quest Series: "Ground Truth"

A design for Out-of-Spec's first one to two hours of play (lab level 1 to about 9–10), delivered as phone texts from a new Mars agency.

---

## 1. The sender

### Name options (Ryan's call)

1. **MARSA**, the Mars Areological Research & Survey Administration. This is the closest echo of NASA, and it says "Mars agency" at a glance.
2. **Tharsis Survey Office (TSO)**, "the Office". It is drier and more civil-service. It pairs well with BNH's corporate gloss.
3. **Planetary Ground Truth Directorate (PGTD)**, "Ground Truth". The name is the thesis of the game. It is a little on the nose.

I use **MARSA** below. The voice on the thread is one person, **CAPCOM (Priya Haldane, Desk 3)**. In real mission control, CAPCOM is the only voice that talks to the crew. Here, she is the only voice that talks to you.

### Who they are and how they fit

- **BNH holds your contract.** It employs you, bills you, stickers you and audits you.
- **MARSA is BNH's customer.** It runs the relay constellation and the planetary survey. Pavonis Shelf Station is listed in its network as reference station **PSS-01**. Your humidity, soil, timebase and azimuth readings are its ground truth.
- **OIRM sits above both of them.** It keeps the primary standards. MARSA's own data is only as good as its chain up to OIRM, and that chain runs through your bench.

MARSA **cannot fine you, certify you or audit you.** It can only:
- read your numbers,
- flag them,
- thank you,
- pay a small data honorarium.

That keeps it a friend and leaves room for no villain. In one line: BNH cares that your sticker is current, while MARSA cares whether your number is true. The series lives in the gap between those two.

### Voice

MARSA's voice is earnest mission-control gravity applied to very small things. It uses:
- GO/HOLD calls,
- T-minus countdowns,
- numbered **Flight Rules** (its own fine print, kinder than BNH's).

It never says "NO-GO". A problem is a **HOLD**, and "a hold is not a scrub". That is the game's "nothing is a wall" rule in agency language.

Each text is three short lines or fewer and signs off "CAPCOM out." It never names a key. It says "the controls guide", "the quest log" and "the bench".

### Sample texts

> PSS-01, CAPCOM. We have your carrier. Your hygrometer is transmitting with an expired sticker. Not urgent. Interesting. CAPCOM out.

> Flight Rule 4-12: a reading without a sticker is a rumor. We do not file rumors. We file them under "Rumors". CAPCOM out.

> We don't employ you; BNH does. We're the ones who read your numbers at 03:00 and get excited. Hi. CAPCOM out.

---

## 2. Quest-by-quest outline

**How the XP tally works.** The tally below counts only the series' own rewards plus mechanical lab XP:
- calibrating: 25,
- buying a standard: 75,
- a clean audit: 250.

The wrapped quests keep their existing rewards. Those are extra margin, not counted here.

Thresholds: L2 50 · L3 105 · L4 166 · L5 232 · L6 305 · L7 386 · L8 474 · L9 572 · L10 679.

---

### Q1 · Acquisition of Signal

- **Trigger:** morning 1, after the "Notices are up on the farm board" line.
- **Text:**
  > PSS-01, CAPCOM, MARSA. We have your carrier. Before anything: the controls guide exists, and we recommend it. Then visit the farm board. CAPCOM out.
- **Do:**
  - Open the controls guide [NEW check].
  - Take Lin's `first_water` from the farm board and finish it (wrapped).
- **Teach:** what the game is. You are a station, and somebody reads your numbers. Help lives in the controls guide.
- **Reward:** 50 CR, 15 lab XP. **Tally: 15 (L1).**
- **Fun:** after the water step lands:
  > Soil moisture rising. We have it on a chart. The chart is going up. We love the chart.
- **Hook:** "Your probe says something. Could you read it to us?"

### Q2 · Read Back

- **Trigger:** Q1 done.
- **Text:**
  > Your soil probe sent us a number. Numbers come from instruments. Please read the instrument. Lin has a notice about this. CAPCOM out.
- **Do:**
  - Finish Lin's `read_the_probe` (wrapped).
  - Open the quest log once [NEW check].
- **Teach:**
  - A reading is a number plus the instrument behind it.
  - Crops grown on an untrue probe sell for 15–40 % less, and nothing warns you.
  - The quest log holds your steps.
- **Reward:** 60 CR, 35 lab XP, 20 Agronomy XP. **Tally: 50, so L2.**
- **Fun:**
  > Flight Rule 2-01: the probe is not lying. It is merely confident.
- **Hook:** next morning, the dome's catch cup comes up empty.

### Q3 · The Empty Cup

- **Trigger:** the catch cup fails while the hygrometer is out of calibration. That is near-certain on day 1–2, because its sticker starts expired.
- **Variant:** if the player has already calibrated the hygrometer, Q3 auto-completes with this line:
  > You fixed it before we asked. Noted in the log, in pen.
- **Text:**
  > Dome catch cup: empty. The cup trusts the hygrometer. The hygrometer's sticker expired. Not proof. A strong lead. CAPCOM out.
- **Do:**
  - Walk into the dome.
  - Inspect the catch cup [NEW check: `catch_cup_inspected`].
  - Look at the hygrometer's sticker.
- **Teach:** this fixes the playtest's "best lesson". A wrong instrument quietly breaks other things. The text names the cause and calls it a lead, because MARSA is a science agency.
- **Reward:** 15 lab XP. **Tally: 65.**
- **Fun:** CAPCOM declares a formal "Dew Point Anomaly Review Board". It has one member, and she is also the minutes.
- **Hook:** "Lin has a notice called first calibration. Coincidence is not a measurement."

### Q4 · As Found

- **Trigger:** Q3 done.
- **Text:**
  > When you open it at the bench, it freezes what it reads right now. That's the as-found. It tells us whether last week was true. CAPCOM out.
- **Do:**
  - Finish Lin's `first_calibration` on the hygrometer (wrapped): open it at the bench, CALIBRATE it against the MD-2P, and see pass/indeterminate/fail.
  - Optionally play **Hold the Reading**.
  - Glance at the traceability chain on the bench [NEW check: `chain_viewed`].
- **Teach (all true metrology):**
  - The as-found is judged against the maximum permitted error.
  - The as-left is what you hand back.
  - Green means error ≤ 0.8 of the maximum permitted error, amber ≤ 1.0, red means out of tolerance.
  - The chain runs MD-2P → … → OIRM.
- **Reward:** 120 CR, 25 lab XP, 30 Calibration XP, 15 Uncertainty XP. **Tally: 65 + 25 (calibration) + 25 = 115, so L3.** Daily asks open.
- **Fun:** CAPCOM's reply branches on the as-found result [NEW: text variant by result].
  - If out of tolerance:
    > Your as-found was out. So our last 9 days of Pavonis humidity are now 'vibes'. Reissuing with a footnote. Not your fault. Thank you for finding it.
  - If in tolerance:
    > Your as-found was in. Our 9 days stand. You just saved a footnote. Footnotes are expensive.
- **Hook:** next morning the catch cup works.
  > Cup: wet. Board: dissolved. Now, your rover pulls left.

### Q5 · Pull to the Left

- **Trigger:** Q4 done, day 2 or later.
- **Text:**
  > Survey pings at Crop fields, Relay dish and Tunnel mouth, please. Your steering encoder drifts when you drive. Watch it. CAPCOM out.
- **Do:**
  - Drive to the three stops, about 130 m in total, so the encoder goes red on schedule.
  - Use ZERO STEERING on the phone.
  - Then CALIBRATE the encoder at the bench against the PX-1.
- **Teach:**
  - Some drift comes with time and some comes with use.
  - **Zeroing is an adjustment, not a calibration.** It trims the offset in the field. Only the bench comparison against a standard earns a sticker and a chain.
  - A first-time red line is sent once [NEW]:
    > Steering just went red. Red is a message, not weather.
- **Reward:** 100 CR, 30 lab XP, 20 Field Ops XP. **Tally: 115 + 25 + 30 = 170, so L4.**
- **Fun:**
  > Flight Rule 7-3: if the rover pulls left, do not follow it.
- **Hook:**
  > Old Orin says there are reference blocks buried out here. Gauge blocks. Underground. We have questions.

### Q6 · Ground Truth, Literally

- **Trigger:** Q5 done.
- **Text:**
  > Orin has a notice about missing blocks. Also: crystal fissure near the Tunnel mouth. Survey it before you swing at it. CAPCOM out.
- **Do:**
  - Run an ore survey on a fissure. A contextual hint shows the key on-screen [NEW hint].
  - Mine some ore.
  - Then take Orin's `missing_blocks` (wrapped), digging and filling to find a buried gauge block. A dig hint appears the first time [NEW hint].
- **Teach:**
  - Mining and earthworks exist.
  - **An unearthed gauge block is just steel until its value is known and traced.** A standard is a number plus a chain, not an object.
- **Reward:** 80 CR, 30 lab XP, 20 Earthworks XP. **Tally: 200 (L4).**
- **Fun:**
  > You found a length standard in a hole. We're updating Flight Rule 1-1 from 'trust nothing' to 'trust nothing you haven't measured'.
- **Hook (evening of day 4):**
  > T-minus one morning to the audit.

### Q7 · Launch Readiness Review

- **Trigger:** evening before the first audit (day 4). It wraps Vance's `every_sticker_counts` and Odalys's `warmly_dispatch`.
- **Text:**
  > T-minus one morning. Inspector Vance and AUD-1T come at audit time. Check the bench for anything due. We call this launch readiness. CAPCOM out.
- **Do:**
  - Calibrate whatever is due. The design aims for two: the Hanging Field Scale against the Gravimetric kit, plus one other.
  - Weigh a hen on the freshly calibrated scale. This introduces animals.
  - Get through the audit on day 5.
- **Teach:**
  - Intervals start at 5 days. A pass lengthens the interval, and an out-of-tolerance as-found shortens it.
  - An overdue instrument costs 50 CR.
  - A clean audit earns 250 lab XP.
  - **Calibrate the scale before you weigh with it.** The order matters.
- **Reward:** 150 CR, 25 lab XP, 20 Husbandry XP.
  - **Clean path: 200 + 50 (two calibrations) + 250 (clean audit) + 25 = 525, so L8.**
  - **Forgiven path** (mug ring, no clean audit): **275, so L5.** The quest still completes. "A hold is not a scrub."
- **Fun:** after a forgiven audit:
  > Someone recalibrated overnight. There's a ring on your bench. We're not asking. We are, however, writing it down.
- **Hook:**
  > Our texts ride your relay. It's slow. Your spider can help.

### Q8 · Link Budget

- **Trigger:** Q7 done. It wraps `a_clean_line`.
- **Text:**
  > Before you approach the Sentinel: lights off, slow feet, or it bolts. Now: your relay lag is high. Silk fixes that. CAPCOM out.
- **Do:**
  - Check the Curlyhair in the terrarium. Husbandry 3 shows the molt on the phone, and the reward is tuned to land it.
  - Collect a spool. A "spool ready" hint appears [NEW hint].
  - Seat the spool in the relay (`a_clean_line`).
  - Set a robot's COLLECT SPOOL card.
- **Teach:**
  - The Sentinel's rules come **before** the encounter (a pain-point fix).
  - The molt and the spool cycle.
  - Uplink lag runs from 50 ms to 450 ms.
  - Robots can take over chores.
- **Reward:** 120 CR, 30 lab XP, 55 Husbandry XP, 30 Robotics XP. **Tally: 555 clean (L8), 305 forgiven (L6).**
- **Fun:** the text before the spool goes in carries a fake postmark:
  > [sent 450 ms ago] This message feels older than it is.

  The text after:
  > [sent 50 ms ago] We can hear you breathing. Metaphorically.
- **Hook:**
  > Bram has better standards. Better is a measurable word.

### Q9 · Better Than the Thing

- **Trigger:** lab level 5 plus a clean audit, which are Tier 1's real gates. On the forgiven path the text waits for the day-10 audit:
  > Holding for weather. Next audit is your window.
- **Text:**
  > Bram sells Tier 1 standards. A standard should be much better than what it checks. The bench shows that ratio as TUR. CAPCOM out.
- **Do:**
  - Buy a Tier 1 standard from Bram (75).
  - Recalibrate any instrument with it and compare the TUR and the chain against the Tier 0 run.
  - Optional nod to Chet's `certified_in_three_fonts`, running as-is:
    > Chet sent us a certificate. It has three fonts and zero links to OIRM.
- **Teach:**
  - TUR.
  - A certificate is only as good as its chain.
  - Credibility matters: Trusted at 30 opens the job board at L10.
- **Reward:** 25 lab XP, 30 Uncertainty XP. **Tally: 555 + 75 + 25 = 655, so L9.** On the forgiven path, the day-10 clean audit (+250) brings it to the same 655.
- **Fun:** Bram unboxes it like a christening. CAPCOM:
  > Your chain is now one link shorter and two links more honest.
- **Hook:**
  > The Lava Tubes are open. We will lose you in there. Briefly. Legally.

### Q10 · Loss of Signal

- **Trigger:** Q8 done and lab level 5 or higher.
- **Text:**
  > Lava Tubes: you're cleared. Midnight is recall; after 02:00 a rescue fee applies. Inside, we can't hear you. That's normal. CAPCOM out.
- **Do:**
  - Make a short expedition into the Lava Tubes.
  - Return before midnight.
- **Teach:**
  - Zones exist.
  - The midnight recall and the 02:00 rescue fee are a visible, avoidable cost.
- **Reward:** 100 CR, 20 lab XP, 30 Field Ops XP. **Tally: 675 (L9, 4 XP short of L10, by design).**
- **Fun:** the phone stays silent in the tube. On exit:
  > AOS. Welcome back, PSS-01. We were extremely calm the entire time.
- **Hook:**
  > One last thing. Please open the quest log.

### Q11 · Nominal (finale)

See section 3.

---

## 3. The finale: "Nominal"

**Trigger:** Q10 done. Q9 may still be on hold; the finale doesn't wait for it.

**Text:**
> PSS-01, you are nominal. Listing you as a reference station. Your quest log now has a 'What's next' page. CAPCOM out.

**Do:**
- Open the quest log's "What's next" summary [NEW: a static page].
- At L8, the certificate wall opens. The player hangs their first certificate and CAPCOM signs it with a **MARSA mission-patch keepsake**.

**Reward:** 200 CR, the keepsake, no lab XP.

**The 4-XP handoff:** the series deliberately leaves you 4 XP short of L10. The final text:

> You're 4 XP from lab level 10. The next one is yours. CAPCOM out.

Any daily ask, wrapped-quest reward or calibration tips it over. That opens the job board's level gate, with Trusted credibility as its other requirement. **The first act of the open game is the player's own choice.**

**What the player now knows:**
- **Why** to calibrate: the dome catch cup, crop price and the rover's pull.
- **What** calibration is:
  - as-found vs as-left,
  - the maximum permitted error and the green/amber/red bands,
  - pass vs indeterminate,
  - zeroing vs calibrating,
  - intervals,
  - TUR,
  - the traceability chain to OIRM.
- **Every other activity:** farm, mine, dig, rover, spools, animals, robots, zones, and jobs as the next step.
- **Where help lives:** the controls guide, the quest log, the hints and the phone.

**The ongoing thread:** MARSA becomes occasional, never a quest-giver again. It sends one line per notable event:
- an out-of-tolerance as-found ("footnote issued"),
- a clean audit,
- a new tier.

Its last scripted line points at OIRM:
> The Institute keeps the real ones. Lab level 12. We'll wave.

---

## 4. Help and "look out for" layer

**Rule:** every hazard is mentioned once, in the text right *before* the player meets it. It is never a lecture and never repeated.

| Thing | Where it's pointed at |
|---|---|
| Controls guide | Q1's opening text, plus a completion check |
| Quest log | Q2's check and the finale's "What's next" page |
| Hints | Hidden keys are shown on-screen at the moment of need (Q6, Q8). Phone text never names keys; on-screen hints may. |
| Audits | Q7 countdown. After that, a one-line "T-minus one morning" the evening before each audit. |
| Drift | Q4 (time drift), Q5 (use drift), the first-red line |
| Sentinel | Q8 opener, *before* the spider |
| Tunnel recall | Q10 opener |
| Flare nights | The finale's PS, so Kestrel isn't stepped on: "From day 10, flares close our eyes. Someone named Kestrel opens a market. We can't vouch for her stickers." |
| Credibility | Q9 (Chet) and the finale's L10 note |

---

## 5. Playtest pain points addressed

- **Hidden keys:** contextual on-screen hints reuse the tilling-hint system for ore survey, dig and spool.
- **The Sentinel explained only after it bolts:** its rules arrive in Q8's opening text.
- **The catch cup doesn't point at the hygrometer:** Q3 names the lead explicitly, and Q4's fix visibly makes the cup work.
- **Steering red becomes noise:** Q5 gives red a meaning and a fix path (zero, then calibrate), plus a one-time red line.
- **Molt and spool collection unclear:** Q8 walks through the cycle, and the reward lands Husbandry 3 so the molt shows on the phone.
- **Fines barely matter:** the series does not raise fines, because that would mean misery. Audits matter through the 250 XP, the Tier 1 gate and MARSA's data footnotes. You care because your numbers have readers.
- **Days feel short:** no series text says "today". There is at most one time-sensitive ask per day, and the audit is announced a full day ahead.

---

## 6. [NEW] list, smallest first

1. A **sender prefix on dispatch lines** (`MARSA ›`) plus a `giver: "capcom"` value in `quests.json`.
2. A **MARSA / CAPCOM contact** entry: name, sign-off and Flight Rule strings.
3. A **quest-chain gate** `after_quest:<id>` and a check `quest_done:<id>` for wrapping Lin's, Vance's, Orin's and `a_clean_line` quests. These may already exist.
4. **Offer-line variants** keyed on as-found result (in/out) and on audit outcome (clean/forgiven).
5. **New checks:**
   - `controls_guide_opened`
   - `quest_log_opened`
   - `catch_cup_inspected`
   - `chain_viewed`
6. **One-time event lines:** first steering red, audit eve, post-tunnel signal reacquired.
7. **Three contextual hints** (ore survey, dig, spool ready) using the tilling-hint system.
8. A **mission-patch keepsake** data entry.
9. A static **"What's next" page** in the quest log.
10. *Optional, later:* a phone thread view filtered by sender. The 8-line card works without it.

---

## 7. Single best idea

**MARSA reads your as-found.** When the hygrometer's frozen as-found reading comes back out of tolerance, CAPCOM cheerfully announces that the last nine days of Pavonis humidity are now "vibes" and will be reissued with a footnote. When it comes back in tolerance, she thanks you for saving the footnote.

That one text teaches the deepest true thing in metrology: **the as-found doesn't judge your instrument's future, it judges your past data.** That is why intervals and audits exist at all. The comedy lands on the agency's paperwork, never on the player. A dry concept becomes a reason to care, because somebody out there was reading your numbers and believing them.

