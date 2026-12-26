"""Tests for check_copy_and_ui.py. Run from the repo root:  python -m pytest -q tools/test_check_copy_and_ui.py"""
import json

import pytest

import check_copy_and_ui as check

DASH = "\u2014"


@pytest.fixture
def root(tmp_path):
    for folder in ("scripts/ui", "scripts/world", "data", "tools"):
        (tmp_path / folder).mkdir(parents=True)
    return tmp_path


def script(root, name, *lines):
    (root / "scripts" / name).write_text("\n".join(lines) + "\n", encoding="utf-8")


def data(root, name, content):
    (root / "data" / name).write_text(json.dumps(content, ensure_ascii=False), encoding="utf-8")


def kinds(found):
    return {key.split(" | ")[1]: len(places) for key, places in found.items()}


def test_raw_colors_and_old_helpers_in_screens(root):
    script(root, "ui/new_ui.gd", 'var a := Color("#38E1C6")', "var b := Color(0.1, 0.2, 0.3)",
           "var c := Color(ScopeTheme.TEAL, 0.5)", '# Color("#ffffff")', "PlanBoardUI._style(self) # Color(0, 0, 0)",
           "modulate = Color.WHITE")
    script(root, "ui/scope_theme.gd", 'const TEAL := Color("#38E1C6")')
    script(root, "ui/skills_ui.gd", "SkillsUI.style(self)")
    script(root, "world/rock.gd", 'var a := Color("#38E1C6")')
    assert kinds(check.check_scripts(root)) == {"raw color": 2, "PlanBoardUI/SkillsUI helper": 1}


@pytest.mark.parametrize("color", ["Color('#38E1C6')", "Color8(1, 2, 3)", 'Color.html("fff")', "Color.hex(0xffffffff)",
                                   "Color.from_rgba8(1, 2, 3)", "Color.from_hsv(0.1, 1, 1)", "Color.CORAL"])
def test_every_way_to_write_a_raw_color(root, color):
    script(root, "ui/new_ui.gd", f"var a := {color}")
    assert kinds(check.check_scripts(root)) == {"raw color": 1}


def test_em_dash_in_every_kind_of_string(root):
    script(root, "world/hub.gd", f"var a := 'Shut {DASH} back soon'", f'var b := ["a {DASH} b", "c {DASH} d"]',
           'var c := """One', f'two {DASH} three"""', f'print("log {DASH} only")', f'var d := "#1" # it\'s "x {DASH} y"')
    assert check.check_scripts(root) == {
        "scripts/world/hub.gd | em-dash in a text": [f"scripts/world/hub.gd:{line}" for line in (1, 2, 2, 3)]}


def test_em_dash_in_script_text_but_not_the_no_value_mark(root):
    script(root, "world/hub.gd", f'var a := "Shut {DASH} back soon"', f'var b := "{DASH}"', f"# a {DASH} comment",
           f'var c := name + " {DASH} " + value')
    assert check.check_scripts(root) == {
        "scripts/world/hub.gd | em-dash in a text": ["scripts/world/hub.gd:1", "scripts/world/hub.gd:4"]}


@pytest.mark.parametrize("size, wrong", [(0, False), (1, True)])
def test_lengths(root, size, wrong):
    data(root, "quests.json", {"quests": [{"steps": [{"text": "s" * (check.STEP_MAX + size)}]}]})
    data(root, "lab_handbook.json", {"entries": [{"plain": "p" * (check.PLAIN_MAX + size)}]})
    data(root, "character_bram.json", {"choices": [{"text": "c" * (check.CHOICE_MAX + size)}],
                                       "steps": [{"text": "t" * (check.STEP_MAX + size)}]})
    data(root, "dialogue_dispatches.json", {"npcs": {"chet": {"hello": "d" * (check.BEAT_MAX + size)}},
                                            "morning_dispatches": [{"text": "m" * (check.BEAT_MAX + size)}]})
    assert len(check.check_data(root)) == (6 if wrong else 0)


# Written out here, so that a key lost from the checker fails.
SPOKEN = ["lines", "friend_lines", "memory_lines", "opening", "closing", "offer_line", "line", "say", "says", "said",
          "speech", "reply", "replies", "thanks", "shrug", "wrong", "dishes", "leaving_line", "phone", "errand_lines",
          "reply_clean", "reply_gauge", "reply_anything"]


@pytest.mark.parametrize("key", SPOKEN)
@pytest.mark.parametrize("shape", [lambda text: text, lambda text: [text], lambda text: {"steady": text},
                                   lambda text: {"liked": {"nominal_salad": [text]}}])
def test_every_spoken_key_has_a_limit_and_lins_words(root, key, shape):
    data(root, "character_lin.json", {key: shape("I'm " + "b" * check.BEAT_MAX)})
    assert len(check.check_data(root)) == 2


def test_a_key_beside_the_speech_is_not_speech(root):
    data(root, "character_lin.json", {"choices": [{"replies": {"steady": "Good."}, "reason": "I'm " + "b" * 200}]})
    assert check.check_data(root) == {}


@pytest.mark.parametrize("key", ["lin", "lin_again"])
@pytest.mark.parametrize("shape", [lambda text: text, lambda text: {"fish": text}, lambda text: {"things": {"kite": [text]}}])
@pytest.mark.parametrize("name", ["show_and_tell.json", "character_lin.json"])
def test_lins_words_under_her_key_in_any_file(root, key, shape, name):
    data(root, name, {key: shape("I'm here."), "bram": shape("I'm here.")})
    assert [places for places in check.check_data(root).values()][0][0].startswith(f"data/{name}:/{key}")
    assert kinds(check.check_data(root)) == {"contraction in Dr. Lin's line": 1}


def test_a_line_that_names_lin_is_hers(root):
    data(root, "dialogue_dispatches.json", {"export_launch": {"seal": "LIN: It's up.", "bay": "BRAM: It's up.", "door": "DR. LIN: It's up."}})
    found = check.check_data(root)
    assert set(kinds(found)) == {"contraction in Dr. Lin's line"} and len(found) == 2


def test_a_repeated_id_is_not_a_repeated_line(root):
    source = "trade_barter_crystal_ore_for_ice"
    assert len(source) >= check.SAID_TWICE_MIN
    data(root, "trade_rates.json", {"lines": [{"id": "ice", "source": source}, {"id": "salt", "source": source}]})
    assert check.check_data(root) == {}


def test_a_line_said_twice_is_found_by_mood_too(root):
    line = "The moss moved again last night."
    data(root, "character_bram.json", {"lines": {"steady": [line]}})
    data(root, "character_chet.json", {"friend_lines": {"pleased": line}})
    assert kinds(check.check_data(root)) == {"line said twice": 1}


def test_only_lin_has_to_skip_contractions(root):
    line = "It hasn\u2019t moved since noon."
    data(root, "character_bram.json", {"lines": [line]})
    assert check.check_data(root) == {}
    data(root, "character_lin.json", {"lines": [line + " Good."]})
    data(root, "case.json", {"lin_again": "I've checked.", "lin": "I've looked.", "bram": "I've checked."})
    data(root, "dialogue_dispatches.json", {"npcs": {"lin": {"hello": "It's open."}, "chet": {"hello": "It's open."}}})
    assert len(check.check_data(root)) == 4


def test_possessives_are_not_contractions():
    assert not check.CONTRACTION.search("Bram's kettle. The spiders' web. Orin's map.")


def test_dash_filler_repeats_and_skipped_notes(root):
    data(root, "a.json", {"text": f"Wait{DASH}stop.", "_note": f"Fine{DASH}here.", "id": f"x{DASH}y", "none": DASH})
    data(root, "b.json", {"text": "Additionally, it rains."})
    data(root, "character_roz.json", {"lines": ["My rover is resting in the puddle.", "Hello."]})
    data(root, "character_otto.json", {"lines": ["My rover is resting in the puddle.", "Hello."]})
    assert kinds(check.check_data(root)) == {"em-dash": 1, "filler word": 1, "line said twice": 1}


def test_baseline_allows_the_old_and_nothing_more(root, capsys):
    script(root, "ui/old_ui.gd", 'var a := Color("#111111")')
    assert check.main(root, []) == 1
    assert check.main(root, ["--write-baseline"]) == 0
    assert check.main(root, []) == 0
    script(root, "ui/old_ui.gd", "", 'var a := Color("#222222")')
    assert check.main(root, []) == 0, "an old line may move or change"
    script(root, "ui/old_ui.gd", 'var a := Color("#111111")', 'var b := Color("#222222")')
    capsys.readouterr()
    assert check.main(root, []) == 1
    assert "(now 2, was 1)" in capsys.readouterr().out


def test_a_cleanup_has_to_lower_the_baseline(root, capsys):
    old = 'var a := Color("#111111")'
    script(root, "ui/old_ui.gd", old, old)
    check.main(root, ["--write-baseline"])
    script(root, "ui/old_ui.gd", old)
    assert check.main(root, []) == 1
    assert "1 known problem(s) are gone" in capsys.readouterr().out
    script(root, "ui/new_ui.gd", old)
    assert check.main(root, ["--lower-baseline"]) == 1, "lowering must not let a new problem in"
    script(root, "ui/new_ui.gd", "")
    assert check.main(root, []) == 0
    script(root, "ui/old_ui.gd", old, old)
    assert check.main(root, []) == 1


def test_a_reworded_long_line_has_to_fit(root, capsys):
    data(root, "character_bram.json", {"lines": ["a" * 200]})
    check.main(root, ["--write-baseline"])
    capsys.readouterr()
    for reworded in ("b" * 200, "a" * 201):
        data(root, "character_bram.json", {"lines": [reworded]})
        assert check.main(root, []) == 1
        assert "beat over" in capsys.readouterr().out


def test_the_repo_passes():
    assert check.main(args=[]) == 0
