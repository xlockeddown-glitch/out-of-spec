"""Slice 342: per-run user folders, the router opener, the rotation log and finding states.

Every test uses temporary folders; none reads or writes the real ledger, rotation state
or the player's real Out of Spec user folder.
"""
import io
import json
import os
import random
import shutil
import subprocess
import sys
import tempfile
import threading
import unittest
import urllib.request
from contextlib import redirect_stdout
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import findings as findlib  # noqa: E402
import rotation  # noqa: E402
import router as routerlib  # noqa: E402
import run_round  # noqa: E402


def tmpdir(case: unittest.TestCase) -> Path:
    return Path(case.enterContext(tempfile.TemporaryDirectory())).resolve()


# --- 1. Own user folder per run -------------------------------------------------------


class IsolatedEnv(unittest.TestCase):
    def setUp(self):
        self.tmp = tmpdir(self)

    def test_windows_env_points_inside_user_root_and_keeps_the_rest(self):
        base = {"APPDATA": "C:/real/Roaming", "LOCALAPPDATA": "C:/real/Local", "PATH": "p", "GODOT": "g"}
        frozen = dict(base)
        root = self.tmp / "card_a" / "u"
        env = run_round.isolated_env(root, base, windows=True)
        self.assertEqual(base, frozen, "the base env must not change")
        for key in ("APPDATA", "LOCALAPPDATA"):
            self.assertTrue(Path(env[key]).is_relative_to(root), key)
            self.assertTrue(Path(env[key]).is_dir(), key)
        self.assertEqual(env["PATH"], "p")
        self.assertEqual(env["GODOT"], "g")

    def test_other_systems_also_move_home_and_xdg(self):
        root = self.tmp / "u"
        env = run_round.isolated_env(root, {"HOME": "/home/me", "XDG_DATA_HOME": "/home/me/.local/share"}, windows=False)
        for key in ("APPDATA", "LOCALAPPDATA", "HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
            self.assertTrue(Path(env[key]).is_relative_to(root), key)

    def test_env_differs_per_card(self):
        a = run_round.isolated_env(self.tmp / "a" / "u", {}, windows=True)
        b = run_round.isolated_env(self.tmp / "b" / "u", {}, windows=True)
        self.assertNotEqual(a["APPDATA"], b["APPDATA"])
        self.assertNotEqual(a["LOCALAPPDATA"], b["LOCALAPPDATA"])

    def test_parent_process_env_is_unchanged(self):
        before = dict(os.environ)
        env = run_round.isolated_env(self.tmp / "u")
        self.assertEqual(dict(os.environ), before)
        self.assertNotEqual(env.get("APPDATA"), os.environ.get("APPDATA"))

    def test_real_user_dir_per_platform(self):
        self.assertEqual(
            run_round.real_user_dir({"APPDATA": "C:/x"}, "win32"), Path("C:/x") / "Godot" / "app_userdata" / "Out of Spec"
        )
        self.assertEqual(
            run_round.real_user_dir({"HOME": "/h"}, "linux"), Path("/h/.local/share/godot/app_userdata/Out of Spec")
        )
        self.assertEqual(
            run_round.real_user_dir({"XDG_DATA_HOME": "/d", "HOME": "/h"}, "linux"), Path("/d/godot/app_userdata/Out of Spec")
        )
        self.assertIsNone(run_round.real_user_dir({}, "win32"))

    def test_driver_command_passes_user_root(self):
        root = self.tmp / "u"
        cmd = run_round.driver_command("godot", Path("s.json"), Path("out"), 7, True, root)
        self.assertIn(f"user_root={root}", cmd)
        self.assertLess(cmd.index(f"user_root={root}"), cmd.index("out=out"))
        self.assertEqual(cmd[-2:], ["playtest", "seed=7"])


class RealFolderWatch(unittest.TestCase):
    def setUp(self):
        self.tmp = tmpdir(self)
        self.real = self.tmp / "real" / "Out of Spec"
        (self.real / "logs").mkdir(parents=True)
        (self.real / "farm.save").write_bytes(b"save-1")
        (self.real / "settings.cfg").write_text("a", encoding="utf-8")
        (self.real / "logs" / "old.log").write_text("x", encoding="utf-8")

    def test_listing_catches_changed_added_and_removed(self):
        before = run_round.folder_listing(self.real)
        self.assertEqual(set(before), {"farm.save", "settings.cfg", "logs/old.log"})
        (self.real / "farm.save").write_bytes(b"save-1 and more")
        (self.real / "new.save").write_bytes(b"n")
        (self.real / "logs" / "old.log").unlink()
        changes = run_round.listing_changes(before, run_round.folder_listing(self.real))
        self.assertEqual(changes, {"changed": ["farm.save"], "added": ["new.save"], "removed": ["logs/old.log"]})

    def test_mtime_alone_counts_as_changed(self):
        before = run_round.folder_listing(self.real)
        st = (self.real / "settings.cfg").stat()
        os.utime(self.real / "settings.cfg", ns=(st.st_atime_ns, st.st_mtime_ns + 5_000_000_000))
        changes = run_round.listing_changes(before, run_round.folder_listing(self.real))
        self.assertEqual(changes["changed"], ["settings.cfg"])

    def test_missing_folder_lists_empty(self):
        self.assertEqual(run_round.folder_listing(self.tmp / "nope"), {})
        self.assertEqual(run_round.folder_listing(None), {})

    def test_check_writes_record_and_warns_by_name(self):
        out = self.tmp / "out"
        out.mkdir()
        before = run_round.folder_listing(self.real)
        logs = []
        rec = run_round.check_real_user_dir(before, self.real, out, logs.append)
        self.assertTrue(rec["checked"])
        self.assertTrue(rec["unchanged"])
        self.assertIn("real user folder unchanged", "\n".join(logs))
        (self.real / "farm.save").write_bytes(b"overwritten!")
        logs.clear()
        rec = run_round.check_real_user_dir(before, self.real, out, logs.append)
        self.assertFalse(rec["unchanged"])
        self.assertEqual(rec["changed"], ["farm.save"])
        text = "\n".join(logs)
        self.assertIn("WARNING", text)
        self.assertIn("farm.save", text)
        self.assertFalse(json.loads((out / "isolation.json").read_text(encoding="utf-8"))["unchanged"])


class ShaderCache(unittest.TestCase):
    def long_cache_file(self, root):
        relative = (
            Path("r/Godot/app_userdata/Out of Spec/shader_cache")
            / ("shader_" + "a" * 180) / ("b" * 64) / ("c" * 40 + ".vulkan.cache")
        )
        self.assertGreater(len(str(root / relative)), 300)
        io_root = root
        if os.name == "nt":
            path = str(root)
            prefix = "\\\\?\\"
            if not path.startswith(prefix):
                io_root = Path(prefix + ("UNC\\" + path[2:] if path.startswith("\\\\") else path))
        path = io_root / relative
        cache = path.parents[2]
        self.addCleanup(lambda: shutil.rmtree(cache) if cache.exists() else None)
        path.parent.mkdir(parents=True)
        path.write_bytes(b"cache")
        return relative, cache

    def test_deletes_cache_with_long_file_path(self):
        root = tmpdir(self) / "u"
        _, cache = self.long_cache_file(root)
        save = cache.with_name("farm.save")
        save.write_bytes(b"save")
        logs = []

        run_round.remove_shader_cache(root, logs.append)

        self.assertFalse(cache.exists())
        self.assertEqual(save.read_bytes(), b"save")
        self.assertEqual(logs, [])

    def test_listing_keeps_plain_relative_name_for_long_file_path(self):
        root = tmpdir(self) / "u"
        relative, _ = self.long_cache_file(root)

        listing = run_round.folder_listing(root)

        self.assertEqual(set(listing), {relative.as_posix()})
        self.assertEqual(listing[relative.as_posix()][0], len(b"cache"))

    def test_deletes_only_inside_the_run_folder(self):
        tmp = tmpdir(self)
        root = tmp / "run" / "u"
        cache = root / "l" / "Godot" / "app_userdata" / "Out of Spec" / "shader_cache"
        (cache / "x").mkdir(parents=True)
        (cache / "x" / "blob").write_bytes(b"1")
        save = root / "r" / "Godot" / "app_userdata" / "Out of Spec" / "farm.save"
        save.parent.mkdir(parents=True)
        save.write_bytes(b"s")
        outside = tmp / "shader_cache"
        outside.mkdir()
        logs = []
        run_round.remove_shader_cache(root, logs.append)
        self.assertFalse(cache.exists())
        self.assertTrue(save.exists(), "the save stays for inspection")
        self.assertTrue(outside.exists(), "nothing outside the run folder is deleted")

    def link_folder(self, link, target):
        try:
            if os.name == "nt":
                proc = subprocess.run(
                    ["cmd", "/c", "mklink", "/J", str(link), str(target)], capture_output=True, text=True
                )
                if proc.returncode != 0:
                    self.skipTest(f"could not create junction: {proc.stdout}{proc.stderr}")
                self.addCleanup(link.rmdir)
            else:
                link.symlink_to(target, target_is_directory=True)
                self.addCleanup(link.unlink)
        except OSError as e:
            self.skipTest(f"could not link folder: {e}")

    def test_link_named_shader_cache_is_preserved(self):
        tmp = tmpdir(self)
        root = tmp / "u"
        root.mkdir()
        target = tmp / "outside"
        target.mkdir()
        blob = target / "blob"
        blob.write_bytes(b"cache")
        link = root / "shader_cache"
        self.link_folder(link, target)

        run_round.remove_shader_cache(root, self.fail)

        self.assertEqual(link.resolve(), target)
        self.assertEqual(blob.read_bytes(), b"cache")

    def test_walk_prunes_linked_folders(self):
        tmp = tmpdir(self)
        root = tmp / "u"
        root.mkdir()
        cache = tmp / "outside" / "shader_cache"
        cache.mkdir(parents=True)
        blob = cache / "blob"
        blob.write_bytes(b"cache")
        link = root / "linked"
        self.link_folder(link, cache.parent)
        walk = os.walk
        visited = []

        def track_walk(*args, **kwargs):
            for entry in walk(*args, **kwargs):
                visited.append(Path(entry[0]))
                yield entry

        with patch.object(run_round.os, "walk", side_effect=track_walk):
            run_round.remove_shader_cache(root, self.fail)
        self.assertEqual(visited, [run_round.filesystem_path(root.resolve())])
        self.assertEqual(blob.read_bytes(), b"cache")

    def test_only_game_vulkan_pipeline_cache_is_removed(self):
        root = tmpdir(self) / "u"
        game = root / "r" / "Godot" / "app_userdata" / run_round.GAME_NAME
        cache = game / "vulkan"
        nested = game / "other" / "vulkan"
        unrelated = game.with_name("Other Game") / "vulkan"
        for folder in (cache, nested, unrelated):
            folder.mkdir(parents=True)
            (folder / "pipeline").write_bytes(b"cache")

        run_round.remove_shader_cache(root, self.fail)

        self.assertFalse(cache.exists())
        self.assertTrue((nested / "pipeline").is_file())
        self.assertTrue((unrelated / "pipeline").is_file())

    def test_failed_delete_is_only_logged(self):
        root = tmpdir(self) / "u"
        (root / "l" / "shader_cache").mkdir(parents=True)
        logs = []
        with patch.object(run_round.shutil, "rmtree", side_effect=OSError("busy")):
            run_round.remove_shader_cache(root, logs.append)
        self.assertIn("could not delete shader cache", "\n".join(logs))


class RunDriverIsolation(unittest.TestCase):
    def setUp(self):
        self.tmp = tmpdir(self)
        self.real = self.tmp / "real"
        self.real.mkdir()
        (self.real / "farm.save").write_bytes(b"mine")
        self.enterContext(patch.object(run_round, "real_user_dir", return_value=self.real))
        self.out = self.tmp / "runs" / "card_a"
        self.out.mkdir(parents=True)
        self.calls = []

    def fake_godot(self, touch_real=False):
        def run(cmd, **kw):
            self.calls.append((cmd, kw))
            root = Path(kw["env"]["LOCALAPPDATA"])
            (root / "Godot" / "shader_cache").mkdir(parents=True)
            (self.out / "result.json").write_text("{}", encoding="utf-8")
            if touch_real:
                (self.real / "farm.save").write_bytes(b"clobbered by the run")
            return subprocess.CompletedProcess(cmd, 0, "", "")

        return run

    def test_child_gets_own_env_and_user_root(self):
        logs = []
        with patch.object(run_round.subprocess, "run", side_effect=self.fake_godot()):
            self.assertTrue(run_round.run_driver("godot", self.out / "s.json", self.out, None, False, logs.append))
        cmd, kw = self.calls[0]
        user_root = (self.out / "u").resolve()
        self.assertIn(f"user_root={user_root}", cmd)
        self.assertTrue(Path(kw["env"]["APPDATA"]).is_relative_to(user_root))
        self.assertTrue(Path(kw["env"]["LOCALAPPDATA"]).is_relative_to(user_root))
        self.assertNotEqual(kw["env"].get("APPDATA"), os.environ.get("APPDATA"))
        self.assertTrue(json.loads((self.out / "isolation.json").read_text(encoding="utf-8"))["unchanged"])
        self.assertFalse(any(p.name == "shader_cache" for p in user_root.rglob("*")), "shader cache left behind")

    def test_two_cards_get_different_folders(self):
        other = self.tmp / "runs" / "card_b"
        other.mkdir()
        with patch.object(run_round.subprocess, "run", side_effect=self.fake_godot()):
            run_round.run_driver("godot", self.out / "s.json", self.out, None, False, lambda s: None)
            run_round.run_driver("godot", other / "s.json", other, None, False, lambda s: None)
        self.assertNotEqual(self.calls[0][1]["env"]["APPDATA"], self.calls[1][1]["env"]["APPDATA"])

    def test_real_folder_change_warns_without_crashing(self):
        logs = []
        with patch.object(run_round.subprocess, "run", side_effect=self.fake_godot(touch_real=True)):
            self.assertTrue(run_round.run_driver("godot", self.out / "s.json", self.out, None, False, logs.append))
        self.assertIn("WARNING", "\n".join(logs))
        rec = json.loads((self.out / "isolation.json").read_text(encoding="utf-8"))
        self.assertEqual(rec["changed"], ["farm.save"])

    def test_unknown_or_redirected_real_dir_is_unchecked(self):
        for label, real_dir in (
            ("unknown", None),
            ("redirected", self.out / "redirected" / "u" / "r" / "Godot" / "app_userdata" / run_round.GAME_NAME),
        ):
            with self.subTest(label=label):
                out = self.out / label
                out.mkdir()
                logs = []
                with (
                    patch.object(run_round, "real_user_dir", return_value=real_dir),
                    patch.object(run_round, "folder_listing") as listing,
                    patch.object(run_round.subprocess, "run", return_value=subprocess.CompletedProcess([], 1, "", "")),
                ):
                    self.assertFalse(run_round.run_driver("godot", out / "s.json", out, None, False, logs.append))
                listing.assert_not_called()
                rec = json.loads((out / "isolation.json").read_text(encoding="utf-8"))
                self.assertIs(rec["checked"], False)
                self.assertIsNone(rec["unchanged"])
                self.assertTrue(rec["reason"])
                self.assertIn("WARNING: real user folder isolation was not checked", "\n".join(logs))
                self.assertNotIn("unchanged", "\n".join(logs))

    def test_nonempty_user_root_is_refused_without_touching_files(self):
        root = self.out / "u"
        root.mkdir()
        existing = root / "farm.save"
        existing.write_bytes(b"keep me")
        logs = []
        with patch.object(run_round.subprocess, "run") as run:
            self.assertFalse(run_round.run_driver("godot", self.out / "s.json", self.out, None, False, logs.append))
        run.assert_not_called()
        self.assertIn("user root is not empty", "\n".join(logs))
        self.assertEqual(list(root.iterdir()), [existing])
        self.assertEqual(existing.read_bytes(), b"keep me")

    def test_mkdir_error_is_a_driver_failure(self):
        logs = []
        with (
            patch.object(Path, "mkdir", side_effect=OSError("permission denied")),
            patch.object(run_round.subprocess, "run") as run,
        ):
            self.assertFalse(run_round.run_driver("godot", self.out / "s.json", self.out, None, False, logs.append))
        run.assert_not_called()
        self.assertIn("driver refused: could not prepare user root", "\n".join(logs))
        self.assertIn("permission denied", "\n".join(logs))

    def test_timeout_still_checks_the_real_folder(self):
        with patch.object(run_round.subprocess, "run", side_effect=subprocess.TimeoutExpired("godot", 1)):
            self.assertFalse(run_round.run_driver("godot", self.out / "s.json", self.out, None, False, lambda s: None))
        self.assertTrue((self.out / "isolation.json").is_file())


class GodotIsolationRefusal(unittest.TestCase):
    @unittest.skipUnless(os.environ.get("OOS_GODOT"), "OOS_GODOT is unset")
    def test_headless_with_mismatched_user_root_refuses_before_saving(self):
        tmp = tmpdir(self)
        child_root = tmp / "child" / "u"
        env = run_round.isolated_env(child_root, windows=False)
        script = tmp / "steps.json"
        script.write_text('{"steps": [{"do": "state"}]}', encoding="utf-8")
        out = tmp / "out"
        cmd = run_round.driver_command(
            os.environ["OOS_GODOT"], script, out, None, False, tmp / "wrong" / "u"
        )
        cmd.insert(1, "--headless")

        proc = subprocess.run(cmd, env=env, cwd=run_round.REPO, capture_output=True, text=True, timeout=60)

        message = proc.stdout + proc.stderr
        self.assertEqual(proc.returncode, 1, message)
        self.assertIn("playtest_agent: refusing to play: the user data folder", message)
        self.assertIn("is not inside user_root", message)
        self.assertFalse(out.exists())
        self.assertEqual(list(tmp.rglob("*.save")), [])


# --- 4. Router opener -----------------------------------------------------------------


class _Handler(BaseHTTPRequestHandler):
    def do_POST(self):  # noqa: N802
        self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if self.path.startswith("/redirect"):
            self.send_response(307)
            self.send_header("Location", "http://example.com/mcp")
            self.end_headers()
            return
        body = json.dumps({"jsonrpc": "2.0", "id": 1, "result": {"ok": True}}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


class RouterOpener(unittest.TestCase):
    def setUp(self):
        self.server = ThreadingHTTPServer(("127.0.0.1", 0), _Handler)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        self.port = self.server.server_address[1]
        dead = "http://127.0.0.1:9"  # a proxy that is not there
        self.enterContext(
            patch.dict(os.environ, {"HTTP_PROXY": dead, "HTTPS_PROXY": dead, "http_proxy": dead, "https_proxy": dead, "ALL_PROXY": dead, "NO_PROXY": "", "no_proxy": ""})
        )

    def test_opener_has_no_proxies_even_with_proxy_env(self):
        self.assertTrue(urllib.request.ProxyHandler().proxies, "sanity: the env does set proxies")
        handlers = [h for h in routerlib.make_opener().handlers if isinstance(h, urllib.request.ProxyHandler)]
        # An empty ProxyHandler serves no protocol, so the opener leaves it out altogether;
        # the default one (which reads the environment) must not be there either.
        self.assertEqual([h.proxies for h in handlers if h.proxies], [])

    def test_router_reaches_localhost_past_a_proxy_env(self):
        r = routerlib.Router(f"http://127.0.0.1:{self.port}/mcp")
        result, _ = r._post({"jsonrpc": "2.0", "id": 1, "method": "x"}, timeout=10)
        self.assertEqual(result, {"ok": True})

    def test_redirect_is_refused(self):
        r = routerlib.Router(f"http://127.0.0.1:{self.port}/redirect")
        with self.assertRaisesRegex(routerlib.RouterError, "HTTP 307"):
            r._post({"jsonrpc": "2.0", "id": 1, "method": "x"}, timeout=10)


# --- 5. Rotation log ------------------------------------------------------------------


def card(cid, kind, focus, model):
    return {"id": cid, "meta": {"type": kind, "focus": focus, "model": model}}


def models_of(cards):
    return [c["meta"]["model"] for c in cards]


class RotationModels(unittest.TestCase):
    def test_prefers_no_repeated_model_among_equally_stale(self):
        pool = [card(f"c{i}", "style" if i < 7 else "area", f"f{i}", "abcde"[i % 5]) for i in range(12)]
        for seed in range(40):
            got, info = rotation.pick_with_info(pool, {}, 4, random.Random(seed))
            self.assertEqual(len(set(models_of(got))), 4, f"seed {seed}: {models_of(got)}")
            self.assertEqual(info["repeats"], [])

    def test_five_cards_four_models_is_a_forced_repeat(self):
        pool = [card(f"c{i}", "style" if i < 7 else "area", f"f{i}", "abcd"[i % 4]) for i in range(12)]
        got, info = rotation.pick_with_info(pool, {}, 5, random.Random(1))
        self.assertEqual(len(set(models_of(got))), 4)
        rep, = info["repeats"]
        self.assertTrue(rep["forced"])
        self.assertIn("only 4 models", rep["reason"])
        self.assertEqual(len(rep["cards"]), 2)

    def test_staleness_beats_model_variety(self):
        pool = [card("c0", "style", "f0", "x"), card("c1", "style", "f1", "x")]
        pool += [card(f"c{i}", "style" if i < 5 else "area", f"f{i}", f"m{i}") for i in range(2, 9)]
        state = {"last_used": {f"c{i}": 3 for i in range(2, 9)}}
        got, info = rotation.pick_with_info(pool, state, 4, random.Random(0))
        ids = {c["id"] for c in got}
        self.assertTrue({"c0", "c1"} <= ids, "the never-used cards come first even with one model")
        self.assertTrue(info["repeats"][0]["forced"])

    def test_mix_and_variety_together(self):
        # The only area cards share c0's model: the pick keeps the mix and drops c0.
        pool = [card(f"c{i}", "style", f"f{i}", f"m{i}") for i in range(5)]
        pool += [card("c5", "area", "f5", "m0"), card("c6", "area", "f6", "m0")]
        for seed in range(20):
            got = rotation.pick(pool, {}, 4, random.Random(seed))
            self.assertIn("area", {c["meta"]["type"] for c in got})
            self.assertEqual(len(set(models_of(got))), 4, models_of(got))

    def test_distinct_focus_beats_model_variety(self):
        pool = [
            card("c0", "style", "f0", "m1"),
            card("c1", "style", "f0", "m2"),
            card("c2", "style", "f0", "m3"),
            card("c3", "style", "f3", "m1"),
            card("c4", "area", "f4", "m1"),
            card("c5", "area", "f5", "m1"),
        ]
        got, info = rotation.pick_with_info(pool, {}, 4, random.Random(0))
        self.assertEqual(len({c["meta"]["focus"] for c in got}), 4)
        self.assertTrue(info["repeats"] and all(r["forced"] for r in info["repeats"]))

    def test_last_set_rule_beats_model_variety(self):
        pool = [
            card("c0", "area", "f0", "a"),
            card("c1", "style", "f1", "b"),
            card("c2", "style", "f2", "c"),
            card("c3", "style", "f3", "d"),
            card("c4", "style", "f4", "a"),
            card("c5", "style", "f5", "a"),
        ]
        state = {"last_used": {c["id"]: 1 for c in pool}, "last_set": ["c0", "c1", "c2", "c3"]}
        for seed in range(10):
            got, info = rotation.pick_with_info(pool, state, 4, random.Random(seed))
            self.assertNotEqual(sorted(c["id"] for c in got), state["last_set"])
            self.assertIs(info["last_set_repeated"], False)
            self.assertTrue(info["repeats"][0]["forced"])
            self.assertIn("last-set", info["repeats"][0]["reason"])

    def test_two_card_change_avoids_last_set_even_with_more_model_repeats(self):
        pool = [
            card("a", "area", "f0", "m0"),
            card("b", "style", "f1", "m1"),
            card("c", "other", "f2", "m2"),
            card("d", "other", "f3", "m3"),
            card("e", "style", "f0", "m2"),
            card("f", "area", "f1", "m3"),
        ]
        state = {"last_set": ["a", "b", "c", "d"]}
        rng = random.Random(0)
        with patch.object(rng, "shuffle"):
            got, info = rotation.pick_with_info(pool, state, 4, rng)
        self.assertEqual(sorted(c["id"] for c in got), ["c", "d", "e", "f"])
        self.assertIs(info["last_set_repeated"], False)

        with patch.object(rng, "shuffle"), patch.object(rotation, "SEARCH_CAP", 0):
            got, info = rotation.pick_with_info(pool, state, 4, rng)
        self.assertEqual(sorted(c["id"] for c in got), state["last_set"])
        self.assertIs(info["last_set_repeated"], True)
        self.assertIn("exceeded its cap", info["last_set_reason"])

    def test_empty_and_missing_models_are_not_repeats(self):
        pool = [
            card("a", "area", "f0", ""),
            card("b", "style", "f1", ""),
            card("c", "style", "f2", ""),
            card("d", "area", "f3", "m"),
            card("e", "area", "f4", "m"),
            card("f", "style", "f5", "m"),
        ]
        del pool[2]["meta"]["model"]
        got, info = rotation.pick_with_info(pool, {}, 4, random.Random(0))
        self.assertEqual({c["id"] for c in got} & {"a", "b", "c"}, {"a", "b", "c"})
        self.assertEqual(info["repeats"], [])
        self.assertEqual([r["model"] for r in rotation.repeat_entries(pool, by_hand=True)], ["m"])

    def test_not_forced_when_the_search_is_skipped(self):
        pool = [card(f"c{i}", "style" if i < 7 else "area", f"f{i}", "same") for i in range(12)]
        with patch.object(rotation, "SEARCH_CAP", 0):
            _got, info = rotation.pick_with_info(pool, {}, 4, random.Random(0))
        self.assertFalse(info["repeats"][0]["forced"])
        self.assertIn("did not establish", info["repeats"][0]["reason"])

    def test_exact_last_set_repeated_when_no_swap_exists(self):
        # c5 shares the only area card's focus: dropping c0 loses the mix, dropping any
        # other card leaves two f0s. So the last set must play again.
        pool = [card("c0", "area", "f0", "a")] + [card(f"c{i}", "style", f"f{i}", f"m{i}") for i in range(1, 5)]
        pool.append(card("c5", "style", "f0", "z"))
        state = {"last_used": {"c5": 5}, "last_set": ["c0", "c1", "c2", "c3", "c4"]}
        got, info = rotation.pick_with_info(pool, state, 5, random.Random(0))
        self.assertEqual(sorted(c["id"] for c in got), state["last_set"])
        self.assertTrue(info["last_set_repeated"])
        rotation.record(state, [c["id"] for c in got], {c["id"]: c["meta"]["model"] for c in got}, info)
        entry = state["log"][-1]
        self.assertTrue(entry["last_set_repeated"])
        self.assertTrue(any("exact set played again" in line for line in rotation.forced_lines(entry)))


class RotationLog(unittest.TestCase):
    def test_old_state_without_log_loads(self):
        path = tmpdir(self) / "rotation_state.json"
        path.write_text(json.dumps({"round": 2, "last_used": {"a": 2}, "last_set": ["a"]}), encoding="utf-8")
        state = rotation.load_state(path)
        self.assertEqual(state["log"], [])
        rotation.record(state, ["b"], {"b": "m"})
        rotation.save_state(state, path)
        self.assertEqual(rotation.load_state(path)["log"][0]["round"], 3)

    def test_record_appends_round_cards_models_and_repeats(self):
        pool = [card(f"c{i}", "style" if i < 7 else "area", f"f{i}", "abcd"[i % 4]) for i in range(12)]
        state = {"round": 4, "last_used": {}, "last_set": []}
        got, info = rotation.pick_with_info(pool, state, 5, random.Random(2))
        ids = [c["id"] for c in got]
        rotation.record(state, ids, {c["id"]: c["meta"]["model"] for c in got}, info)
        entry = state["log"][-1]
        self.assertEqual(entry["round"], 5)
        self.assertEqual(entry["cards"], ids)
        self.assertEqual(entry["models"], models_of(got))
        rep, = entry["repeats"]
        self.assertEqual(set(rep), {"model", "cards", "forced", "reason"})
        self.assertTrue(rep["forced"])
        self.assertNotIn("last_set_repeated", entry)
        self.assertTrue(rotation.forced_lines(entry)[0].startswith("forced repeat: model"))

    def test_by_hand_is_never_forced(self):
        state = {"round": 1, "last_used": {}, "last_set": ["a", "b"]}
        rotation.record(state, ["b", "a"], {"a": "grok", "b": "grok"}, by_hand=True)
        entry = state["log"][-1]
        self.assertEqual(entry["repeats"], [{"model": "grok", "cards": ["b", "a"], "forced": False, "reason": "picked by hand"}])
        self.assertTrue(entry["last_set_repeated"])
        self.assertEqual(entry["last_set_reason"], "picked by hand")
        self.assertEqual(rotation.forced_lines(entry), ["last round's exact set played again (picked by hand)"])


# --- 6. Finding states ----------------------------------------------------------------


def raw(title, kind="bug"):
    return {"title": title, "kind": kind, "severity": "low"}


class FindingStates(unittest.TestCase):
    def setUp(self):
        self.dir = tmpdir(self)
        # Round 1: a and b report the same issue (merged); c reports another.
        findlib.add_round(
            1,
            "run1",
            {
                "a": {"model": "m1", "findings": [raw("Phone text overflows the panel edge"), raw("Rover steering drifts left hard")]},
                "b": {"model": "m2", "findings": [raw("Phone text overflows panel edge")]},
                "c": {"model": "m3", "findings": [raw("Dust storm badge never clears")]},
            },
            self.dir,
        )

    def fixes(self):
        return json.loads((self.dir / "fixes.json").read_text(encoding="utf-8"))

    def test_each_state_is_stored(self):
        findlib.mark("F1-a-1", "fixed", "PR 570", self.dir)
        findlib.mark("F1-a-2", "queued", "slice 345", self.dir)
        findlib.mark("F1-c-1", "noise", "storms are meant to linger", self.dir)
        marks = findlib.load_marks(self.dir)
        self.assertEqual(marks["F1-a-1"], {"state": "fixed", "ref": "PR 570"})
        self.assertEqual(marks["F1-a-2"], {"state": "queued", "ref": "slice 345"})
        self.assertEqual(marks["F1-c-1"]["state"], "noise")

    def test_refusals(self):
        with self.assertRaises(KeyError):
            findlib.mark("F9-zz-1", "fixed", "PR 1", self.dir)
        with self.assertRaises(ValueError):
            findlib.mark("F1-a-1", "done", "PR 1", self.dir)
        for empty in ("", "   ", None):
            with self.assertRaises(ValueError):
                findlib.mark("F1-a-1", "fixed", empty, self.dir)
        self.assertFalse((self.dir / "fixes.json").exists(), "a refused mark writes nothing")

    def test_remark_replaces_and_link_is_fixed(self):
        findlib.mark("F1-a-2", "queued", "slice 345", self.dir)
        findlib.mark("F1-a-2", "noise", "by design", self.dir)
        self.assertEqual(self.fixes()["F1-a-2"], {"state": "noise", "ref": "by design"})
        findlib.link("F1-a-2", "PR 9", self.dir)
        self.assertEqual(self.fixes()["F1-a-2"], {"state": "fixed", "ref": "PR 9"})

    def test_old_plain_entries_read_as_fixed(self):
        (self.dir / "fixes.json").write_text(json.dumps({"F1-a-1": "PR 12", "F1-c-1": ["PR 1", "PR 2"]}), encoding="utf-8")
        marks = findlib.load_marks(self.dir)
        self.assertEqual(marks["F1-a-1"], {"state": "fixed", "ref": "PR 12"})
        self.assertEqual(marks["F1-c-1"], {"state": "fixed", "ref": "PR 1, PR 2"})
        self.assertEqual(findlib.card_stats(self.dir)["c"]["hits"], 1)

    def test_link_replaces_a_mark_on_an_old_list_entry(self):
        path = self.dir / "fixes.json"
        path.write_text(json.dumps({"F1-c-1": ["PR 1", "PR 2"]}), encoding="utf-8")
        findlib.mark("F1-c-1", "queued", "slice 345", self.dir)
        self.assertEqual(self.fixes()["F1-c-1"], {"state": "queued", "ref": "slice 345"})
        findlib.link("F1-c-1", "PR 9", self.dir)
        self.assertEqual(self.fixes()["F1-c-1"], {"state": "fixed", "ref": "PR 9"})

    def test_mixed_group_fixed_beats_queued_beats_noise(self):
        marks = {"x": {"state": "noise", "ref": "n"}, "y": {"state": "queued", "ref": "q"}, "z": {"state": "fixed", "ref": "f"}}
        self.assertEqual(findlib.group_mark(["x", "y", "z"], marks), {"state": "fixed", "ref": "f"})
        self.assertEqual(findlib.group_mark(["x", "y"], marks)["state"], "queued")
        self.assertEqual(findlib.group_mark(["x"], marks)["state"], "noise")
        self.assertIsNone(findlib.group_mark(["w"], marks))
        # In the ledger: b's noise loses to a's fix on the merged group, so both cards hit.
        findlib.mark("F1-a-1", "fixed", "PR 570", self.dir)
        findlib.mark("F1-b-1", "noise", "dup", self.dir)
        stats = findlib.card_stats(self.dir)
        self.assertEqual(stats["a"]["hits"], 1)
        self.assertEqual(stats["b"]["hits"], 1)
        self.assertEqual(stats["b"]["noise"], 0)

    def test_queued_is_left_out_of_the_rate_noise_is_a_miss(self):
        findlib.mark("F1-a-1", "fixed", "PR 570", self.dir)
        findlib.mark("F1-a-2", "queued", "slice 345", self.dir)
        a = findlib.card_stats(self.dir)["a"]
        self.assertEqual((a["hits"], a["queued"], a["settled"]), (1, 1, 1))
        self.assertEqual(a["hit_rate"], 1.0)
        findlib.mark("F1-a-2", "noise", "not a bug", self.dir)
        a = findlib.card_stats(self.dir)["a"]
        self.assertEqual((a["hits"], a["noise"], a["settled"]), (1, 1, 2))
        self.assertEqual(a["hit_rate"], 0.5)

    def add_rounds(self, card_id, n):
        for r in range(2, 2 + n):
            findlib.add_round(r, f"run{r}", {card_id: {"model": "m3", "findings": [raw(f"Unique thing number {r} broke")]}}, self.dir)

    def test_no_hit_rate_flag_without_settled_findings(self):
        self.add_rounds("c", 2)  # c now has 3 rounds
        for fid in ("F1-c-1", "F2-c-1", "F3-c-1"):
            findlib.mark(fid, "queued", "slice 400", self.dir)
        c = findlib.card_stats(self.dir)["c"]
        self.assertEqual(c["settled"], 0)
        self.assertNotIn("hit rate", c["flag"])
        row = next(line.split() for line in findlib.report(self.dir).splitlines() if line.startswith("c "))
        self.assertEqual(row[8], "-", "hit% shows '-' when nothing is settled")

    def test_unmarked_and_noise_flag_after_three_rounds(self):
        self.add_rounds("c", 2)
        findlib.mark("F1-c-1", "noise", "by design", self.dir)
        c = findlib.card_stats(self.dir)["c"]
        self.assertEqual((c["noise"], c["unmarked"], c["hits"]), (1, 2, 0))
        self.assertIn("hit rate 0% < 10%", c["flag"])

    def test_report_shows_counts_per_card(self):
        findlib.mark("F1-a-1", "fixed", "PR 570", self.dir)
        findlib.mark("F1-a-2", "queued", "slice 345", self.dir)
        findlib.mark("F1-c-1", "noise", "x", self.dir)
        lines = findlib.report(self.dir).splitlines()
        self.assertEqual(lines[0].split()[3:8], ["found", "fixed", "queued", "noise", "unmkd"])
        row = {l.split()[0]: l.split() for l in lines[1:] if l and l.split()[0] in {"a", "b", "c"}}
        self.assertEqual(row["a"][3:8], ["2", "1", "1", "0", "0"])
        self.assertEqual(row["c"][3:8], ["1", "0", "0", "1", "0"])

    def test_render_shows_state_and_ref(self):
        findlib.mark("F1-b-1", "fixed", "PR 570", self.dir)
        findlib.mark("F1-c-1", "noise", "storms linger by design", self.dir)
        text = findlib.render(1, self.dir).read_text(encoding="utf-8")
        self.assertIn("- state: fixed (PR 570)", text)
        self.assertIn("- state: noise (storms linger by design)", text)
        self.assertIn("- state: unmarked", text)

    def test_cli_mark_uses_the_patched_folder_and_refuses(self):
        with patch.object(findlib, "FINDINGS_DIR", self.dir), redirect_stdout(io.StringIO()) as out:
            self.assertEqual(findlib.main(["findings.py", "mark", "F1-a-2", "queued", "slice", "345"]), 0)
            self.assertEqual(findlib.main(["findings.py", "mark", "F1-a-2", "maybe", "x"]), 1)
            self.assertEqual(findlib.main(["findings.py", "mark", "F1-zz-9", "fixed", "PR 1"]), 1)
            self.assertEqual(findlib.main(["findings.py", "link", "F1-a-1", "PR", "570"]), 0)
        self.assertEqual(self.fixes()["F1-a-2"], {"state": "queued", "ref": "slice 345"})
        self.assertEqual(self.fixes()["F1-a-1"], {"state": "fixed", "ref": "PR 570"})
        self.assertIn("unknown state", out.getvalue())


if __name__ == "__main__":
    unittest.main()
