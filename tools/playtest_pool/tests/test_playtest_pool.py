import io
import json
import random
import shutil
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import cards as cardlib  # noqa: E402
import findings as findlib  # noqa: E402
import rotation  # noqa: E402
import router as routerlib  # noqa: E402
import run_round  # noqa: E402

SAMPLE = """---
id: sample
type: style
focus: testing
mode: solo
skill: new
model: grok
---
## Core (locked)
### Goals
- Goal one
### Habits
- Habit one
### Report on
- Things
### Rules
- Rule one
## Learned notes
<!-- Only this section is edited after runs. Cap 1500 characters. -->
(none yet)
"""


class CardFiles(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)
        self.path = self.dir / "sample.md"
        self.path.write_text(SAMPLE, encoding="utf-8", newline="\n")
        self.hist = self.dir / "history"

    def tearDown(self):
        self.tmp.cleanup()

    def test_real_cards_parse_and_validate(self):
        pool = cardlib.load_all()
        self.assertGreaterEqual(len(pool), 22)
        for c in pool:
            self.assertEqual(cardlib.validate(c), [], c["id"])

    def test_notes_edit_applied_and_logged(self):
        diff = cardlib.apply_notes_edit(self.path, "Check on_foot first.\nUse shot early.", "r1", self.hist)
        self.assertTrue(diff.exists())
        self.assertIn("+Check on_foot first.", diff.read_text(encoding="utf-8"))
        card = cardlib.load(self.path)
        self.assertEqual(card["notes"], "Check on_foot first.\nUse shot early.")
        self.assertEqual(cardlib.core_hash(card), cardlib.core_hash(cardlib.parse_text(SAMPLE, self.path)))

    def test_core_changes_rejected(self):
        # The model proposes only a notes body, so a core change can arrive only as notes
        # that smuggle in headings/fences; each is rejected and the card is untouched.
        for bad in ["x\n## Core (locked)\n### Habits\n- new habit", "x\n### Goals\n- other", "---\nid: other\n---", "x\n---\nmodel: sol-6.2"]:
            with self.assertRaises(cardlib.EditRejected):
                cardlib.apply_notes_edit(self.path, bad, "r1", self.hist)
        self.assertEqual(self.path.read_text(encoding="utf-8"), SAMPLE)

    def test_full_text_core_change_rejected(self):
        # Directly proposing a whole card text with a changed habit/id/model/rules is caught by the core hash.
        base = cardlib.load(self.path)
        for old, new in [("- Habit one", "- Habit two"), ("id: sample", "id: other"), ("model: grok", "model: sol-6.2"), ("- Rule one", "- No rules")]:
            changed = cardlib.parse_text(SAMPLE.replace(old, new), self.path)
            if old.startswith(("id:", "model:")):
                self.assertNotEqual(changed["meta"], base["meta"])
            else:
                self.assertNotEqual(cardlib.core_hash(changed), cardlib.core_hash(base))

    def test_over_cap_rejected(self):
        with self.assertRaises(cardlib.EditRejected):
            cardlib.apply_notes_edit(self.path, "x" * (cardlib.NOTES_CAP + 1), "r1", self.hist)
        cardlib.apply_notes_edit(self.path, "x" * cardlib.NOTES_CAP, "r2", self.hist)

    def test_revert_restores(self):
        cardlib.apply_notes_edit(self.path, "first", "r1", self.hist)
        d2 = cardlib.apply_notes_edit(self.path, "second\nlines", "r2", self.hist)
        cardlib.revert(d2)
        self.assertEqual(cardlib.load(self.path)["notes"], "first")
        cardlib.revert(self.hist / "r1_sample.diff")
        self.assertEqual(self.path.read_text(encoding="utf-8"), SAMPLE)

    def test_start_stays_in_the_locked_core(self):
        text = SAMPLE.replace("model: grok\n", "model: grok\nstart: fresh\n")
        self.path.write_text(text, encoding="utf-8", newline="\n")
        base = cardlib.load(self.path)
        self.assertEqual(cardlib.validate(base), [])
        cardlib.apply_notes_edit(self.path, "Remember the fresh start.", "r9", self.hist)
        edited = cardlib.load(self.path)
        self.assertEqual(edited["meta"]["start"], "fresh")
        self.assertEqual(cardlib.core_hash(edited), cardlib.core_hash(base))
        unlocked = cardlib.parse_text(text.replace("start: fresh", "start: unlocked"), self.path)
        self.assertNotEqual(cardlib.core_hash(unlocked), cardlib.core_hash(base))
        bad = cardlib.parse_text(text.replace("start: fresh", "start: sandbox"), self.path)
        self.assertTrue(any(p.startswith("start ") for p in cardlib.validate(bad)))


def fake_pool():
    pool = []
    for i in range(12):
        t = "style" if i < 7 else "area"
        pool.append({"id": f"c{i}", "meta": {"type": t, "focus": f"focus{i}", "model": "grok"}})
    return pool


class Rotation(unittest.TestCase):
    def test_size_never_whole_pool_and_mix(self):
        pool = fake_pool()
        for n in (4, 5, 9, 1):
            for seed in range(20):
                got = rotation.pick(pool, {"round": 0, "last_used": {}, "last_set": []}, n, random.Random(seed))
                self.assertIn(len(got), (4, 5))
                self.assertLess(len(got), len(pool))
                self.assertTrue({"style", "area"} <= {c["meta"]["type"] for c in got})
                self.assertEqual(len({c["meta"]["focus"] for c in got}), len(got))

    def test_pool_of_five_or_fewer_rejected(self):
        for size in range(6):
            for n in (4, 5):
                with self.subTest(size=size, n=n):
                    with self.assertRaisesRegex(ValueError, "at least 6 cards"):
                        rotation.pick(fake_pool()[:size], {}, n)

    def test_pool_without_enough_distinct_focuses_rejected(self):
        pool = fake_pool()
        for card in pool:
            card["meta"]["focus"] = "same"
        with self.assertRaisesRegex(ValueError, "pick 4 cards with distinct focuses"):
            rotation.pick(pool, {})

    def test_focus_deduplication_can_leave_five_card_pick_short(self):
        pool = fake_pool()
        for i, card in enumerate(pool):
            card["meta"]["focus"] = f"focus{i % 4}"
        self.assertEqual(len(rotation.pick(pool, {}, 4)), 4)
        with self.assertRaisesRegex(ValueError, "pick 5 cards with distinct focuses"):
            rotation.pick(pool, {}, 5)

    def test_pool_without_style_rejected(self):
        pool = fake_pool()
        for card in pool:
            card["meta"]["type"] = "area"
        with self.assertRaisesRegex(ValueError, "no style card"):
            rotation.pick(pool, {})

    def test_pool_without_area_rejected(self):
        with self.assertRaisesRegex(ValueError, "no area card"):
            rotation.pick(fake_pool()[:7], {})

    def test_area_can_replace_style_with_same_focus(self):
        pool = fake_pool()[:5] + fake_pool()[7:8]
        area = pool[-1]
        area["meta"]["focus"] = pool[0]["meta"]["focus"]
        state = {"last_used": {"c4": 1, "c7": 1}}
        picked = rotation.pick(pool, state, 4, random.Random(0))
        self.assertIn(area, picked)
        self.assertNotIn(pool[0], picked)
        self.assertEqual(len({card["meta"]["focus"] for card in picked}), 4)

    def test_favours_longest_unused(self):
        pool = fake_pool()
        last_used = {c["id"]: 5 for c in pool}
        last_used["c3"] = 1
        last_used["c9"] = 2
        got = {c["id"] for c in rotation.pick(pool, {"last_used": last_used, "last_set": []}, 4, random.Random(0))}
        self.assertIn("c3", got)
        self.assertIn("c9", got)
        fresh = {c["id"] for c in rotation.pick(pool, {"last_used": {"c0": 3}, "last_set": []}, 4, random.Random(0))}
        self.assertNotIn("c0", fresh)

    def test_no_repeat_of_last_set(self):
        pool = fake_pool()
        state = {"round": 0, "last_used": {}, "last_set": []}
        first = rotation.pick(pool, state, 4, random.Random(3))
        rotation.record(state, [c["id"] for c in first])
        second = rotation.pick(pool, state, 4, random.Random(3))
        self.assertNotEqual({c["id"] for c in first}, {c["id"] for c in second})
        # even when staleness alone would pick the same four again
        state2 = {"round": 5, "last_used": {c["id"]: 4 for c in pool}, "last_set": [c["id"] for c in first]}
        for c in first:
            state2["last_used"][c["id"]] = 0
        again = rotation.pick(pool, state2, 4, random.Random(3))
        self.assertNotEqual({c["id"] for c in first}, {c["id"] for c in again})


def finding(card, n, title, kind="bug", sev="low", evidence=(), detail=""):
    return {"id": f"F1-{card}-{n}", "card": card, "title": title, "kind": kind, "severity": sev, "evidence": list(evidence), "detail": detail}


class Findings(unittest.TestCase):
    def test_dedupe_merges_near_duplicates(self):
        rows = [
            finding("a", 1, "Phone text overflows the panel edge", sev="med"),
            finding("b", 1, "Phone text overflows panel edge", sev="high"),
            finding("c", 1, "Rover steering drifts left", kind="balance"),
        ]
        merged = findlib.dedupe(rows)
        self.assertEqual(len(merged), 2)
        top = merged[0]
        self.assertEqual(top["severity"], "high")
        self.assertEqual(sorted(top["seen_by"]), ["a", "b"])

    def test_dedupe_same_card_stays_separate(self):
        # Identical titles and the same screenshots still do not merge inside one card.
        rows = [
            finding("graphics", 1, "Badlands ground is one flat colour", kind="look", detail="ochre fill with no texture", evidence=["09_drive_c.png", "result.json", "00_start.png"]),
            finding("graphics", 2, "Badlands ground is one flat colour", kind="look", detail="ochre fill with no texture", evidence=["09_drive_c.png", "14_end.png"]),
        ]
        self.assertEqual(len(findlib.dedupe(rows)), 2)

    def test_dedupe_evidence_alone_does_not_merge(self):
        rows = [
            finding("a", 1, "Rock floats above ground", kind="look", evidence=["03_rock_view.png", "result.json", "00_start.png"]),
            finding("b", 1, "Boulder hovering", kind="look", evidence=["07_rock_view.png", "result.json", "14_end.png"]),
            finding("c", 1, "Completely unrelated words", kind="bug", evidence=["07_rock_view.png"]),
        ]
        self.assertEqual(len(findlib.dedupe(rows)), 3)

    def test_dedupe_cross_card_kind_title_and_detail(self):
        title_a, title_b = "phone panel text overflows badly", "phone panel text is clipped"
        detail_a = "the body text runs past the right edge of the panel"
        detail_b = "body text runs past the right edge"
        title_j = findlib.jaccard(findlib.tokens(title_a), findlib.tokens(title_b))
        self.assertGreaterEqual(title_j, 0.4)
        self.assertLess(title_j, findlib.JACCARD)
        self.assertGreaterEqual(findlib.jaccard(findlib.tokens(detail_a), findlib.tokens(detail_b)), 0.4)
        rows = [
            finding("a", 1, title_a, kind="bug", detail=detail_a),
            finding("b", 1, title_b, kind="bug", detail=detail_b),
            finding("a", 2, title_a, kind="bug", detail=detail_a),
        ]
        merged = findlib.dedupe(rows)
        # a1 merges with b. a2 matches b too, but must not join that group: one card, one finding.
        self.assertEqual(len(merged), 2)
        for group in merged:
            from_a = [i for i in group["ids"] if "-a-" in i]
            self.assertLessEqual(len(from_a), 1)

    def test_dedupe_keeps_distinct(self):
        rows = [finding("a", 1, "Menu cannot close with pad"), finding("b", 1, "Crops cost too much at start")]
        self.assertEqual(len(findlib.dedupe(rows)), 2)

    def test_round_file_and_ledger(self):
        with tempfile.TemporaryDirectory() as d:
            per = {"a": {"model": "grok", "findings": [{"kind": "bug", "title": "T one", "severity": "low", "evidence": []}]}}
            findlib.add_round(1, "r1_x", per, Path(d))
            self.assertTrue((Path(d) / "round_1.md").exists())
            row = json.loads((Path(d) / "ledger.jsonl").read_text(encoding="utf-8").splitlines()[0])
            self.assertEqual(row["id"], "F1-a-1")
            text = (Path(d) / "round_1.md").read_text(encoding="utf-8")
            self.assertIn("| a | grok | fresh | 1 |", text)

    def test_render_rewrites_round_without_touching_ledger(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            rows = [
                {"id": "F3-solo-1", "round": 3, "card": "solo", "model": "grok", "run_id": "r3_x", "kind": "look", "title": "Alpha issue one", "detail": "same words here", "evidence": ["result.json", "00_start.png"], "severity": "low"},
                {"id": "F3-solo-2", "round": 3, "card": "solo", "model": "grok", "run_id": "r3_x", "kind": "look", "title": "Alpha issue one", "detail": "same words here", "evidence": ["result.json", "14_end.png"], "severity": "low"},
                {"id": "F3-other-1", "round": 3, "card": "other", "model": "grok", "run_id": "r3_x", "kind": "bug", "title": "Different bug entirely", "detail": "no overlap with the other", "evidence": ["result.json"], "severity": "high"},
            ]
            ledger = d / "ledger.jsonl"
            ledger.write_text("".join(json.dumps(r) + "\n" for r in rows), encoding="utf-8")
            before = ledger.read_bytes()
            findlib.render(3, d)
            self.assertEqual(ledger.read_bytes(), before)
            self.assertFalse((d / "runs.jsonl").exists())
            text = (d / "round_3.md").read_text(encoding="utf-8")
            self.assertEqual(text.count("## ["), 3)
            self.assertIn("r3_x", text)
            self.assertIn("| solo | grok | fresh | 2 |", text)
            self.assertIn("| other | grok | fresh | 1 |", text)

    def test_hit_rate_flagging(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            for r in (1, 2, 3):
                per = {
                    "dud": {"model": "grok", "findings": [{"kind": "bug", "title": f"Unique dud issue {r} alpha{r}", "severity": "low", "evidence": []}]},
                    "good": {"model": "grok", "findings": [{"kind": "bug", "title": f"Real problem number{r} zeta{r}", "severity": "high", "evidence": []}]},
                }
                findlib.add_round(r, f"run{r}", per, d)
                findlib.link(f"F{r}-good-1", f"slice-{r}", d)
            stats = findlib.card_stats(d)
            self.assertEqual(stats["good"]["hits"], 3)
            self.assertEqual(stats["good"]["flag"], "")
            self.assertIn("hit rate", stats["dud"]["flag"])
            self.assertIn("FLAG", findlib.report(d))

    def test_duplicate_share_flag(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            for r in (1, 2, 3):
                same = {"kind": "bug", "title": f"Same issue everywhere {r}", "severity": "low", "evidence": []}
                findlib.add_round(r, f"run{r}", {"a": {"model": "grok", "findings": [same]}, "z": {"model": "grok", "findings": [dict(same)]}}, d)
                findlib.link(f"F{r}-a-1", "s", d)  # keep hit rate healthy
            stats = findlib.card_stats(d)
            self.assertIn("duplicates", stats["z"]["flag"])
            self.assertEqual(stats["a"]["flag"], "")


class Models(unittest.TestCase):
    def test_model_spread(self):
        pool = cardlib.load_all()
        models = {c["meta"]["model"] for c in pool}
        self.assertGreaterEqual(len(models), 3)
        self.assertTrue(models <= cardlib.ALLOWED_MODELS)
        per_company: dict[str, int] = {}
        for c in pool:
            co = cardlib.MODEL_COMPANY[c["meta"]["model"]]
            per_company[co] = per_company.get(co, 0) + 1
        self.assertLessEqual(max(per_company.values()), cardlib.MAX_PER_COMPANY, per_company)

    def test_graphics_uses_image_model(self):
        g = {c["id"]: c for c in cardlib.load_all()}["graphics"]
        self.assertIn(g["meta"]["model"], cardlib.IMAGE_MODELS)
        self.assertEqual(g["meta"]["model"], "fable-cli")

    def test_start_modes(self):
        unlocked = {"graphics", "world-layout", "explorer", "performance", "audio", "veteran-returner", "detail-hunter"}
        pool = cardlib.load_all()
        got = {c["id"] for c in pool if c["meta"].get("start") == "unlocked"}
        self.assertEqual(got, unlocked)
        for c in pool:
            self.assertIn(c["meta"].get("start"), cardlib.STARTS, c["id"])
            self.assertEqual(cardlib.start_mode(c), c["meta"]["start"])
        missing = cardlib.parse_text(SAMPLE, None)
        self.assertEqual(cardlib.start_mode(missing), "fresh")
        self.assertEqual(cardlib.validate(missing), [])

    def test_extract_json_takes_last_block(self):
        text = 'a\n```json\n{"x":1}\n```\nmore\n```json\n{"x":2}\n```\n'
        self.assertEqual(routerlib.extract_json(text), {"x": 2})
        self.assertIsNone(routerlib.extract_json("none"))


class RouterURL(unittest.TestCase):
    def test_local_http_and_https_urls_accepted(self):
        for scheme in ("http", "https"):
            for host in ("localhost", "127.0.0.1", "[::1]"):
                url = f"{scheme}://{host}:8765/mcp"
                with self.subTest(url=url):
                    self.assertEqual(routerlib.Router(url=url).url, url)

    def test_remote_and_non_http_urls_rejected(self):
        for url in (
            "http://example.com/mcp",
            "https://localhost.example.com/mcp",
            "http://localhost@example.com/mcp",
            "http://127.0.0.2/mcp",
            "http://[::2]/mcp",
            "ftp://localhost/mcp",
            "//localhost/mcp",
            "http:///mcp",
        ):
            with self.subTest(url=url):
                with self.assertRaises(ValueError):
                    routerlib.Router(url=url)


class _CannedRouter(routerlib.Router):
    """Router with no network: start_job gives a job id, job_result plays `replies` in order."""

    def __init__(self, replies, timeout_s=20 * 60):
        super().__init__(timeout_s=timeout_s, poll_wait_s=0)
        self.replies = list(replies)
        self.polls = 0

    def call_tool(self, name, arguments, timeout=120):
        if name == "start_job":
            return '{"job_id": "1213-000000-0001"}'
        self.polls += 1
        if len(self.replies) > 1:
            return self.replies.pop(0)
        return self.replies[0]


def _line(status):
    return f"job 1213-000000-0001 · Code_Reviewer (route_code_review) · {status} · 12s\n"


class JobResultStatus(unittest.TestCase):
    def test_status_from_first_line(self):
        self.assertEqual(routerlib.job_status(_line("done")), "done")
        self.assertEqual(routerlib.job_status("job x  ·  Role (r)  ·   FAILED   · 3s\nbody"), "failed")
        self.assertEqual(routerlib.job_status("no status here"), "")
        self.assertEqual(routerlib.job_status(""), "")

    def test_done_on_first_poll(self):
        r = _CannedRouter([_line("done") + 'Report:\n```json\n{"findings": []}\n```\n'])
        text = r.ask("grok", ".", "p")
        self.assertEqual(routerlib.extract_json(text), {"findings": []})
        self.assertEqual(r.polls, 1)

    def test_running_then_done(self):
        # A running reply is not an answer, even when its partial body holds a JSON block.
        running = _line("running") + '```json\n{"partial": true}\n```\n'
        r = _CannedRouter([_line("queued"), running, _line("done") + "all good"])
        self.assertTrue(r.ask("grok", ".", "p").endswith("all good"))
        self.assertEqual(r.polls, 3)

    def test_failed_raises_without_waiting(self):
        for status in ("failed", "FAILED", "cancelled", "error"):
            r = _CannedRouter([_line(status) + "boom " * 200])
            with self.assertRaises(routerlib.RouterError) as ctx:
                r.ask("grok", ".", "p")
            self.assertEqual(r.polls, 1, status)
            self.assertIn(status.lower(), str(ctx.exception))
            self.assertLess(len(str(ctx.exception)), 400)

    def test_json_status_still_works(self):
        r = _CannedRouter(['{"status": "running"}', '{"status": "done", "text": "ok"}'])
        self.assertIn("ok", r.ask("grok", ".", "p"))
        self.assertEqual(r.polls, 2)
        with self.assertRaises(routerlib.RouterError):
            _CannedRouter(['{"state": "failed"}']).ask("grok", ".", "p")

    def test_unknown_status_polls_until_deadline(self):
        r = _CannedRouter([_line("warming up")], timeout_s=0.05)
        with self.assertRaises(routerlib.RouterError) as ctx:
            r.ask("grok", ".", "p")
        self.assertIn("timed out", str(ctx.exception))

    def test_guide_mentions_hud_log_and_stopping(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "GUIDE.md"
            run_round.write_guide(path, ["get_out_in", "rover_forward"], ["till"])
            guide = path.read_text(encoding="utf-8")
            for needle in ("hud_log_new", "on_foot", "rover_reverse", "stopped", "Harness limits", "HOST THIS FARM", "GO TO BED", "gamepad", "audio capture", "One player only", "start state is **fresh**"):
                self.assertIn(needle, guide)
            run_round.write_guide(path, ["get_out_in"], ["till"], "unlocked")
            unlocked = path.read_text(encoding="utf-8")
        self.assertIn("start state is **unlocked**", unlocked)
        self.assertIn("playtest", unlocked)

    def test_early_end_and_phase2_prompt(self):
        self.assertEqual(run_round.early_end({"complete": False, "steps": [{"i": 0}, {"i": 4}]}), (True, 4))
        self.assertEqual(run_round.early_end({"complete": False, "steps": []}), (True, 0))
        self.assertEqual(run_round.early_end({"complete": True, "steps": [{"i": 3}]}), (False, 0))
        self.assertEqual(run_round.early_end({"ok": False, "dry_run": True, "steps": []}), (False, 0))
        self.assertEqual(run_round.early_end(None), (False, 0))
        prompt = run_round.phase2_prompt({"id": "x"}, True, 4, "game_quit")
        self.assertIn("ended early after step 4", prompt)
        self.assertIn("which key quit the game", prompt)
        self.assertIn("game_quit", prompt)
        self.assertIn("harness limits", prompt)
        plain = run_round.phase2_prompt({"id": "x"})
        self.assertNotIn("ended early", plain)
        self.assertIn("harness limits", plain)

    def test_driver_command_playtest_only_when_unlocked(self):
        fresh = run_round.driver_command("godot", Path("s.json"), Path("out"), None, False)
        unlocked = run_round.driver_command("godot", Path("s.json"), Path("out"), 7, True)
        self.assertNotIn("playtest", fresh)
        self.assertIn("playtest", unlocked)
        self.assertIn("seed=7", unlocked)
        self.assertEqual(fresh[-1], "out=out")


class Script(unittest.TestCase):
    def test_clean_script_caps_and_drops(self):
        cmds = ["till"]
        steps = [{"do": "state"}, {"do": "teleport"}, {"do": "cmd", "name": "nope"}, {"do": "cmd", "name": "till"}]
        out, notes = run_round.clean_script({"steps": steps}, cmds)
        self.assertEqual(len(out["steps"]), 2)
        self.assertEqual(len(notes), 2)
        many = {"steps": [{"do": "state"}] * 60}
        self.assertEqual(len(run_round.clean_script(many, cmds)[0]["steps"]), 40)
        waits = {"steps": [{"do": "wait", "secs": 30}] * 10}
        self.assertEqual(len(run_round.clean_script(waits, cmds)[0]["steps"]), 5)

    def test_fake_router_round_trip(self):
        fr = routerlib.FakeRouter()
        reply = fr.ask("grok", ".", "PHASE 1 plan")
        self.assertIn("steps", routerlib.extract_json(reply))
        found, notes = run_round.clean_findings(routerlib.extract_json(fr.ask("grok", ".", "PHASE 2 report")))
        self.assertEqual(len(found), 1)
        self.assertTrue(notes)


class RunRound(unittest.TestCase):
    def setUp(self):
        root = Path(self.enterContext(tempfile.TemporaryDirectory())) / "playtest"
        self.agents = root / "agents"
        self.agents.mkdir(parents=True)
        self.card = self.agents / "sample.md"
        self.card.write_bytes(SAMPLE.replace("\n", "\r\n").encode("utf-8"))
        self.state = self.agents / "rotation_state.json"
        self.findings = root / "findings"
        self.findings.mkdir()
        self.runs = root / "runs"
        self.enterContext(patch.object(run_round, "RUNS_DIR", self.runs))
        self.enterContext(patch.object(rotation, "STATE_PATH", self.state))
        self.enterContext(patch.object(findlib, "FINDINGS_DIR", self.findings))
        self.enterContext(patch.object(cardlib, "CARDS_DIR", self.agents))
        load_all = cardlib.load_all
        self.enterContext(patch.object(cardlib, "load_all", lambda: load_all(self.agents)))
        self.client = routerlib.FakeRouter(script={"steps": [{"do": "state"}]})
        self.enterContext(patch.object(routerlib, "Router", return_value=self.client))
        self.ask = self.enterContext(patch.object(self.client, "ask", wraps=self.client.ask))
        self.subprocess_run = self.enterContext(patch.object(subprocess, "run"))
        self.subprocess_run.side_effect = AssertionError("unexpected subprocess")
        # Never look at the player's real user folder from a test.
        self.fake_real = root / "real_user"
        self.fake_real.mkdir()
        self.enterContext(patch.object(run_round, "real_user_dir", return_value=self.fake_real))
        self.output = self.enterContext(redirect_stdout(io.StringIO()))

    def test_picked_round_prints_forced_repeats(self):
        sample = cardlib.load_all()[0]
        info = {
            "repeats": [{"model": "grok", "cards": ["sample", "other"], "forced": True, "reason": "only 1 models in the pool for 2 cards"}],
            "last_set_repeated": False,
        }
        with patch.object(rotation, "pick_with_info", return_value=([sample], info)), patch.object(run_round, "run_driver", return_value=True):
            self.assertEqual(run_round.main(["--no-edit"]), 0)
        self.assertIn("rotation: forced repeat: model grok on sample, other", self.output.getvalue())
        self.assertEqual(rotation.load_state(self.state)["log"][-1]["repeats"], info["repeats"])

    def test_cards_by_hand_log_is_not_forced(self):
        with patch.object(run_round, "run_driver", return_value=True):
            self.assertEqual(run_round.main(["--cards", "sample", "--no-edit"]), 0)
        entry = rotation.load_state(self.state)["log"][-1]
        self.assertEqual(entry["cards"], ["sample"])
        self.assertNotIn("forced repeat", self.output.getvalue())

    def test_rejected_phase2_notes_preserve_card_and_round_completes(self):
        before = self.card.read_bytes()
        self.client.findings = {"findings": [], "notes": "## Invalid heading"}
        with patch.object(run_round, "run_driver", return_value=True) as driver:
            self.assertEqual(run_round.main(["--cards", "sample"]), 0)
        driver.assert_called_once()
        self.assertIn("notes edit rejected", self.output.getvalue())
        self.assertEqual(self.card.read_bytes(), before)
        self.assertEqual(rotation.load_state(self.state)["last_set"], ["sample"])
        self.assertTrue((self.findings / "runs.jsonl").is_file())

    def test_dry_run_preserves_repo_state_and_findings(self):
        repo = run_round.REPO / "playtest"
        originals = {
            self.state: repo / "agents" / "rotation_state.json",
            self.findings / "ledger.jsonl": repo / "findings" / "ledger.jsonl",
            self.findings / "runs.jsonl": repo / "findings" / "runs.jsonl",
        }
        for copy, original in originals.items():
            shutil.copyfile(original, copy)
        before = {path: path.read_bytes() for path in [*originals, *originals.values(), self.card]}
        with patch.object(run_round, "run_driver") as driver:
            self.assertEqual(run_round.main(["--cards", "sample", "--dry-run"]), 0)
        driver.assert_not_called()
        self.assertEqual({path: path.read_bytes() for path in before}, before)
        sandbox, = self.runs.glob("*/_dry")
        self.assertTrue((sandbox / "rotation_state.json").is_file())
        self.assertTrue((sandbox / "findings" / "ledger.jsonl").is_file())
        self.assertTrue((sandbox / "findings" / "runs.jsonl").is_file())

    def test_driver_timeout_returns_false_and_logs(self):
        self.subprocess_run.side_effect = subprocess.TimeoutExpired("godot", run_round.DRIVER_TIMEOUT_S)
        logs = []
        self.assertIs(
            run_round.run_driver("godot", self.runs / "script.json", self.runs, None, False, logs.append),
            False,
        )
        self.assertIn("driver failed", logs[0])
        self.assertIn("timed out", logs[0])

    def test_timeout_still_reaches_phase2(self):
        self.subprocess_run.side_effect = subprocess.TimeoutExpired("godot", run_round.DRIVER_TIMEOUT_S)
        self.assertEqual(run_round.main(["--cards", "sample", "--no-edit"]), 0)
        self.subprocess_run.assert_called_once()
        self.assertIn("driver failed", self.output.getvalue())
        self.assertIn("timed out", self.output.getvalue())
        self.assertEqual(self.ask.call_count, 2)
        self.assertIn("PHASE 2", self.ask.call_args.args[2])

    def test_partial_result_reaches_phase2_with_early_end_note(self):
        def partial_driver(godot, script_path, out_dir, seed, playtest, log):
            result = {"complete": False, "ended_by": "game_quit", "steps": [{"i": 0}, {"i": 4}]}
            (out_dir / "result.json").write_text(json.dumps(result), encoding="utf-8")
            return False

        with patch.object(run_round, "run_driver", side_effect=partial_driver) as driver:
            self.assertEqual(run_round.main(["--cards", "sample", "--no-edit"]), 0)
        driver.assert_called_once()
        self.assertEqual(self.ask.call_count, 2)
        prompt = self.ask.call_args.args[2]
        self.assertIn("PHASE 2", prompt)
        self.assertIn("ended early after step 4", prompt)
        self.assertIn('"complete": false', prompt)
        self.assertIn('"ended_by": "game_quit"', prompt)


if __name__ == "__main__":
    unittest.main()
