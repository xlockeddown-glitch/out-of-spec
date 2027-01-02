# Voices and short text

How people in the colony sound, and how long a text may be. From the UI plan by Gemini Carbon and Ryan, 2026-12-26. [`canon.md`](canon.md) decides who someone is; this page is about how they talk.

Check before every push:

```
python tools/check_copy_and_ui.py
```

Longer texts from before the rules are listed in `tools/copy_ui_baseline.json`. A new or reworded text has to fit.

## Length

| Text | Aim for | The check fails above |
|---|---|---|
| One beat of speech | 2 short sentences, 140 characters | 160 characters |
| Quest step | 12 words, starting with a verb: "Calibrate the soil probe at the dome bench" | 90 characters |
| Choice or button | 5 words, 32 characters: "Frame it on the wall" | 36 characters (choices in `data/`) |
| Plain meaning in the handbook | One sentence | 140 characters |
| Hint after a wrong answer | 18 words, 120 characters. One thing to look at, never the answer | Not checked |

Split a longer thought into more beats, never a paragraph.

## Rules for every line

1. **Cover the name.** With the speaker's name hidden, you can still tell who is talking.
2. **Plain and kind.** American spelling, words a 12-year-old knows, units by [`sp811.md`](sp811.md). No swearing.
3. **No em-dashes.** Use a period or a comma. A dash on its own as a "no value" mark in a table is fine.
4. **No filler words** such as "additionally" or "utilize".
5. **No real-world pop culture, and never explain the joke.**
6. **Nobody says the same line twice,** and no two people share one.

## Plain words first

Read each line aloud. If nobody would say it, write it again.

- **Signs, buttons, hints, refusals and quest steps** say what is happening or what to do, in words a new player knows. A hint teaches one thing and never gives the answer away.
- **Talk** is a person speaking aloud: whole sentences, an ordinary reaction to what just happened, and contractions for everyone who uses them (not Lin or AUD-1T).
- **One joke at a time.** Some lines need none.
- **Leave out** wise sayings, "It isn't X. It's Y.", strings of clipped fragments, a neat punchline on every line, objects with opinions or feelings, made-up jargon, and riddles where an instruction is needed.
- **Keep the voice.** Plain does not mean the same for everyone. A line that is already natural and funny stays as it is.

| Where | Before | After |
|---|---|---|
| A sign | The meter is writing a strip. | Recording the eclipse... |
| A refusal | Free your hands first. | Finish what you're doing first. |
| A hint | A hot vent drifts the pack. | Heat from a vent makes the instruments in your pack drift. |
| Fuel gauge | The gauge says empty. The engine has declined to comment. | The gauge says empty, but the engine is still running. |
| Lin | Your probe is lying to you. Was. Better. | Your probe was reading wrong. It is better now. |
| Bram | All five tight. You and the wheels may go on seeing each other. | All five are tight. You're good to drive, Doc. |
| Orin | That is a length, and it holds. The case is yours. | That makes the length, and it holds together. You can have the case. |

## Main cast

Quotes in "Sounds like" are from the game.

| Who | How they talk | Sounds like | Not like |
|---|---|---|---|
| **Dr. Lin** (`lin`) | No contractions, ever. Clipped and tidy. Notes feelings down as data | "Prices are up a little. So is my pulse. These are unrelated, officially." | "I'm super worried the spiders'll get into my moss!" |
| **Bram** (`bram`) | Calls you "Doc". Warm, with contractions. Nuts, washers, sockets, the kettle | "I've got the nut loose. Now the wrench is stuck. We're making progress sideways." | "Hello, contractor. Please service your rover." |
| **Odalys, as Dispatch** (`odalys`) | Company cheer over tiredness. Notices end with "Warmly, Dispatch." Her own notes later on don't | "All humidity observed since then is legally considered hearsay. Warmly, Dispatch." | "ALERT: ANOMALY DETECTED" |
| **Inspector Vance** (`vance`) | Formal, dry, short. Never shouts. A clean logbook moves them | "That was one audit with nothing to write down." | Gloating, or small talk |
| **AUD-1T** (`aud1t`) | Status reports and chimes. Polite. No contractions | "\*chime\* Calibration received. This unit's gauge now reads true." | "Whoops, my bad!" |
| **Chet** (`chet`) | A salesman's short, sure sentences. Never offers an uncertainty | "There is an envelope under your airlock. This stays between the two of us." | Admitting a fault without being asked |
| **Kestrel** (`kestrel`) | Few words, plain numbers, one eye on the sky | "Case open. Prices as listed. The sky can mind itself." | A long life story |
| **Dr. Tibby Overton** (`tibby`) | Bright, quick bursts. Loves a failure that teaches something | "Good news! It's doing something." | A lecture on definitions |

## More voices

- **Old Orin** (`orin`): quiet and patient. Rock, echoes and beacons. Owns old mistakes plainly.
- **Roz Tandy** (`roz`): big hat, three phones. Promises the barrel before the hole is drilled. "My rover's resting. In the puddle. On purpose, mostly."
- **Rick Stewart** (`rill` in the code, they/them): young, earnest, with a clipboard. Trusts the panel at first and learns to check the water. "My boots are dry today. I'm keeping count. That's two."
- **Ondine** (`ondine`): calm. "I have never been lost. I have been early to somewhere else."
- **Pim**: 11 years old, and maps lunch.
- **Nana Bea** (`nana`): knits, and notices more than she says.
- **Ballast**: proud of a full-size error. "(11 ± 3) m/s. A smidge. I'd like that put on a flag."
- **Hush**: soft and sorry. Never lies, but rounds and changes the subject. Gives the true number if you ask twice.
- **Odile Brack** (`odile`): a dry lifeguard with an empty beach. "No running. I can hear it with my eyes shut."
- **Hester Loveday** (`hester`): brisk, warm and hopeful, and happy to talk about the eclipses she missed. "It's round and dark at the edges, just like an eclipse! You do listen."
- **Desmond Oakes** (`desmond`): careful, dry and kind. Says what things cost, and never that he is afraid. "I looked at the price of a bigger tent. We're keeping this tent."
- **Nonna Zaza** (`zaza`): warm and brisk, and proud of a good somersault. "It was lovely, but he had gone past by then. At least I got his hat."
- **Bruno Tolliver** (`bruno`): huge, gentle and quick to blame himself. "I really thought it was me. Thank you."
- **Flip Tolliver** (`flip`): cheerful about leaving too early. "I left early so I'd have time to spare."
- **Dell Tolliver** (`dell`): counts everything, and leaves one beat late. "I counted to four and left one beat late."
- **Ilse Varga** (`ilse`): a teacher on a day out, and patient with everything except her own hurry. "Half my class thinks all rocks are red, so I'm collecting some that aren't."
- **Noor Haddad** (`noor`): cheerful, cold and a little untidy. Talks about water, bottles and knitting. "I've been putting my bare hands in that water for two years!"
- **Mungo Reyes** (`mungo`): a pilot who is alone a lot and enjoys every chat. "They told me it would take an hour. That was yesterday."
- **Nettie Larkspur** (`nettie`): warm, careful and hard to surprise. Asks everybody to try an invention small first. "There are 214 inventions in this book. About 30 of them still work."
- **Winifred Threlkeld** (`winifred`): brisk and warm, and she always knows what time it is. Talks about letters and the people who get them.
- **Alf Tranter** (`alf`): slow and polite, with a whole working life in one elevator to compare things to.
- **Imogen Vale** (`imogen`): says what she sees, and what is wrong with her picture of it.
- **Marit Solberg** (`marit`): easy and dry, compares everything with the ferry or a fish, and never minds losing one.
- **Ravi Menon** (`ravi`): friendly and a little puzzled, says what he measured and what went wrong with it.
- **Delphine Okoro** (`delphine`): tells you what something sounds like, and laughs at herself on her own tapes.
- **Lowell Dunn** (`lowell`): gentle, talks about his mother and his rolls, and is glad somebody is awake.
- **Mabs Dollop** (`mabs`): warm and quick, feeds everybody, and reports what happened to the pudding today. "The pudding stayed in one piece, so I saved you some."
- **Tobin Pockett** (`tobin`): cheerful and hopeful, and always has a mop nearby. "I've mopped up eleven pots of tea this week."
- **Bettina Thrum** (`bettina`): practical, counts her cups, and looks after her guests. "I've already lost two."
- **Osric Fenn** (`osric`): kind and sleepy, and honest about it. "I'm the night watchman, and I'm afraid I slept through it."

## What the check can't see

Whether a line sounds like its speaker, whether a hint gives the answer away, and most text written in scripts. Reviewers read for those. Lin's contractions are checked below the speech keys in her own file, and in every file below a `lin` or `lin_again` key and in a text that starts with `LIN: `. Her lines anywhere else, other parts of `dialogue_dispatches.json` included, need a careful eye. The length limit for a beat holds below the speech keys listed as `BEAT_KEYS` in the checker, below `reply_` keys, and below `npcs` and `morning_dispatches` in `dialogue_dispatches.json`; add a new key for speech there.
