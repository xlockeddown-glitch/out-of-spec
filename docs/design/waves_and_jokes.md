# Waves and a joke a day

Choose Wave from the actions menu, even when playing alone. The host looks up to 8 m ahead of the walker or vehicle and picks the nearest person on their rounds. Bram and Dr. Lin rest from their 21:00 stop until 06:00. Kestrel works nights. A conversation or the lake opening takes priority. Someone who waved back rests for 20 seconds; until then the next nearest person ahead answers. A wave that nobody answers earns nothing and does not use up the day's hello. Every player who sees a wave come back to them earns their own first hello. An answered hand sign stands beside the player, clear of the face that answers. Alone, Wave is under "The day" in the actions menu.

Choose “Know any jokes?” in person. Some days you get three possible endings. Pick any one and hear the teller's own ending too. Other days, pick a punch line from somebody else. A groan counts as a win. With an empty list, listen first. Both a first wave and a joke add one friendship point within the daily limit.

The notebook keeps the words and the original teller. Earn a star for every ten different jokes and one more for getting all eight friends to groan.

## Who sits this out

Tibby would rather show what went wrong on the bench. Bunting makes announcements, Fizz makes sales pitches, Otto sets puzzles and Pru plays with pictures. Merritt keeps the ride quiet. Aurelia and Leopold already have a double act. Their regular choices stay as written.

## Editing the book

In `data/jokes.json`, keep the keys under each teller stable. Each row holds a subject, a question, the teller's ending and two more endings. The order on screen changes. The teller's three groan subjects are listed under `groans`. The other five get a laugh.

The host checks the date, distance and daily selection again on receipt. Opening or leaving the page spends nothing. The oldest joke goes first once all five have been heard. The optional `waved`, `joked`, `heard` and `groan` entries live inside each player's existing `npc_bonds`. Old books start empty. The command and extended wave reply need a shared protocol bump before release.
