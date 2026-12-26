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
           "var c := Color(ScopeTheme.TEAL, 0.5)", '# Color("#ffffff")', "PlanBoardUI._style(self)")
    script(root, "ui/scope_theme.gd", 'const TEAL := Color("#38E1C6")')
    script(root, "world/rock.gd", 'var a := Color("#38E1C6")')
    assert kinds(check.check_scripts(root)) == {"raw color": 2, "PlanBoardUI/SkillsUI helper": 1}


def test_em_dash_in_script_text_but_not_the_no_value_mark(root):
    script(root, "world/hub.gd", f'var a := "Shut {DASH} back soon"', f'var b := "{DASH}"', f"# a {DASH} comment")
    assert check.check_scripts(root) == {"scripts/world/hub.gd | em-dash in a text": ["scripts/world/hub.gd:1"]}


@pytest.mark.parametrize("size, wrong", [(0, False), (1, True)])
def test_lengths(root, size, wrong):
    data(root, "quests.json", {"quests": [{"steps": [{"text": "s" * (check.STEP_MAX + size)}]}]})
    data(root, "lab_handbook.json", {"entries": [{"plain": "p" * (check.PLAIN_MAX + size)}]})
    data(root, "character_bram.json", {"choices": [{"text": "c" * (check.CHOICE_MAX + size)}],
                                       "lines": ["b" * (check.BEAT_MAX + size)]})
    assert len(check.check_data(root)) == (4 if wrong else 0)


def test_only_lin_has_to_skip_contractions(root):
    line = "It hasn\u2019t moved since noon."
    data(root, "character_bram.json", {"lines": [line]})
    assert check.check_data(root) == {}
    data(root, "character_lin.json", {"lines": [line + " Good."]})
    data(root, "case.json", {"lin_again": "I've checked.", "bram": "I've checked."})
    data(root, "dialogue_dispatches.json", {"npcs": {"lin": {"hello": "It's open."}, "chet": {"hello": "It's open."}}})
    assert len(check.check_data(root)) == 3


def test_possessives_are_not_contractions():
    assert not check.CONTRACTION.search("Bram's kettle. The spiders' web. Orin's map.")


def test_dash_filler_repeats_and_skipped_notes(root):
    data(root, "a.json", {"text": f"Wait{DASH}stop.", "_note": f"Fine{DASH}here.", "id": f"x{DASH}y"})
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
    script(root, "ui/old_ui.gd", "")
    assert check.main(root, []) == 0
    out = capsys.readouterr().out
    assert "1 known problem(s) are gone" in out and out.endswith("Copy and UI check: 0 problem(s).\n")


def test_a_reworded_long_line_has_to_fit(root):
    data(root, "character_bram.json", {"lines": ["a" * 200]})
    check.main(root, ["--write-baseline"])
    data(root, "character_bram.json", {"lines": ["b" * 200]})
    assert check.main(root, []) == 1


def test_the_repo_passes():
    assert check.main(args=[]) == 0
