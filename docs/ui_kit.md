# UI kit

How player-facing screens look and behave. From the UI plan by Gemini Carbon and Ryan, 2026-12-26, after a play test where screens had too many choices and were hard to read.

Check before every push:

```
python tools/check_copy_and_ui.py
```

It counts raw colors and old style helpers per file in `scripts/ui/`. What was there before is listed in `tools/copy_ui_baseline.json`; an increase fails, and so does a list longer than what is left. After a cleanup, run it with `--lower-baseline`, which never lets a new problem in. `--write-baseline` allows everything there is: use it only after merging branches, and read what it prints.

The rest of this page is for the builder and the reviewer to check by eye.

## Two shells

Every screen uses one of two looks. Don't make a third.

| | Machines and instruments | People, story, quests and shops |
|---|---|---|
| Use for | Field phone, calibration bench, shuttle terminal, rover and robot setup, controls, co-op, settings | Conversations, quests, notebook, handbook, notice boards, letters, stalls, mystery cases |
| Look | Putty enamel, terracotta header, dark glass, VT323 numerals | Cream paper, cloth backing, ruled lines, handwriting, stickers, dark ink |
| Colors from | `ScopeTheme` | `NotebookPaper`, `NotebookSticker` |
| Build with | `FieldPanel.build(host, words, width, shade)` | Today: `NotebookPaper`, as in `notebook_ui.gd`. A shared `PaperPanel` is planned |

- Teal, amber and red (`ScopeTheme.TEAL`, `AMBER`, `RED`) mean in band, near the limit and out of band. Use them for that, on glass. On paper, use ink and stamps, never a glow.
- Many people and story screens still use the machine look. They move over one at a time; a slice that only fixes a bug doesn't have to restyle its screen.

## Rules for every screen

1. **At most 5 main actions at once.** CLOSE and tabs don't count. Put the rest behind DETAILS or on the next page.
2. **No raw colors.** No `Color("#...")`, `Color(0.1, ...)` or `Color8()` in `scripts/ui/`, except in the files that own a look. Add a named color there if one is missing.
3. **No new uses of `PlanBoardUI` or `SkillsUI` style helpers.** Use `FieldPanel` and `ScopeTheme`.
4. **A gray button says why.** Put the reason in its text ("Needs Lab 12") and call `FieldPanel.says_why(button)`, which keeps that text readable while the button is off.
5. **Think twice before adding a `*_ui.gd` file for a story episode.** Talking, choosing, giving and showing belong in `ConversationUI`, with the words in `data/`. Shared widgets for comparing two things, setting a dial and stamping a clue are planned. Until they exist, a story that needs one of those may have its own screen, built from `FieldPanel` parts.
6. **Color is never the only sign.** Pair it with a word or a shape.
7. **It fits at the largest text size** on a small window, and long lists scroll.

## Keyboard and gamepad

- A modal joins `QuestsUI.MODAL_GROUP`. It saves `RoverController.input_blocked` and the focus when it opens and puts both back when it closes.
- The first focus is a safe button: not accept, buy or anything that can't be undone. The same goes after a page turn or a refresh.
- After a list is rebuilt, `PadPlace` puts the focus back where it was.
- `FieldPanel.ring_room(scroll)` leaves room for the focus ring in a scrolling list.
- `shell.close_key("CLOSE", close)` makes the close button with its pad glyph.
- Esc and B close the screen, even while an answer from the host is pending.
- A screen with its own `_input` lets a playtest note take the keys first (`PlaytestNotes.is_typing()`).

## `FieldPanel` parts

| Call | Makes |
|---|---|
| `build(host, words, width, shade)` | The shell: header, glass and footer |
| `stack`, `card`, `side_by_side`, `heading` | Layout |
| `set_lines`, `set_chip`, `fill_needs` | Lines of text, a state chip, a list of needs |
| `row_key(words, height)` | A button in a row |
| `set_primary(button, on)` | Marks the main action |
| `says_why(button)` | A gray button that can still be focused and read |
| `dress_tabs(tabs)` | Tabs in the shell's look |
| `shell.key(words, pressed)`, `shell.close_key(words, pressed)` | Footer buttons |

Text on a screen follows [`voices.md`](voices.md) and [`sp811.md`](sp811.md).
