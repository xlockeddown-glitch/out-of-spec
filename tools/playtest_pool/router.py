"""Minimal MCP (streamable HTTP) client for the local AI router, plus a canned FakeRouter.

Uses only start_job and job_result. Sends no credentials and reads no token file; if the
router asks for auth, the call fails and says so.
"""
from __future__ import annotations

import json
import re
import time
import urllib.error
import urllib.request
from urllib.parse import urlsplit

URL = "http://localhost:8765/mcp"
PROTOCOL = "2025-03-26"
DONE = {"done", "complete", "completed", "finished", "success", "succeeded"}
FAILED = {"failed", "error", "cancelled", "canceled", "timeout", "timed_out"}

_FENCE = re.compile(r"```json\s*\n(.*?)```", re.S | re.I)


class RouterError(RuntimeError):
    pass


def extract_json(text: str):
    """The last fenced ```json block in text, parsed; None when there is none or it is bad."""
    blocks = _FENCE.findall(text or "")
    for body in reversed(blocks):
        try:
            return json.loads(body)
        except json.JSONDecodeError:
            continue
    return None


def job_status(text: str) -> str:
    """Status of a job_result reply, lower case; "" when none is found.

    The router replies in plain text whose first line is
    `job <id> · <role> (<route>) · <status> · <secs>s`; a JSON reply with a
    status/state key is also understood.
    """
    text = (text or "").strip()
    first = text.splitlines()[0] if text else ""
    fields = [f.strip() for f in first.split("·")]
    if len(fields) >= 3 and fields[0].lower().startswith("job"):
        status = "_".join(fields[2].lower().split())
        if status:
            return status
    try:
        data = json.loads(text)
    except json.JSONDecodeError:
        return ""
    if isinstance(data, dict):
        return "_".join(str(data.get("status") or data.get("state") or "").lower().split())
    return ""


def _parse_body(raw: str) -> dict:
    raw = raw.strip()
    if raw.startswith("{"):
        return json.loads(raw)
    # Server-sent events: take the last data: payload that holds a JSON-RPC response.
    last = None
    for line in raw.splitlines():
        if line.startswith("data:"):
            payload = line[5:].strip()
            if payload.startswith("{"):
                try:
                    msg = json.loads(payload)
                except json.JSONDecodeError:
                    continue
                if "result" in msg or "error" in msg:
                    last = msg
    if last is None:
        raise RouterError("no JSON-RPC response in reply")
    return last


class _NoRedirect(urllib.request.HTTPRedirectHandler):
    """Refuses every redirect: the router is on localhost and has no reason to send us elsewhere."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise urllib.error.HTTPError(req.full_url, code, f"redirect to {newurl} refused", headers, fp)


def make_opener() -> urllib.request.OpenerDirector:
    """An opener that ignores proxy settings (HTTP_PROXY and the rest) and follows no redirects."""
    return urllib.request.build_opener(urllib.request.ProxyHandler({}), _NoRedirect())


class Router:
    def __init__(self, url: str = URL, timeout_s: float = 20 * 60, poll_wait_s: int = 25):
        parsed = urlsplit(url)
        if parsed.scheme not in {"http", "https"} or parsed.hostname not in {"localhost", "127.0.0.1", "::1"}:
            raise ValueError("router URL must use HTTP or HTTPS with a localhost, 127.0.0.1, or ::1 host")
        self.url = url
        self.timeout_s = timeout_s
        self.poll_wait_s = poll_wait_s
        self.session_id: str | None = None
        self._id = 0
        self._opener = make_opener()

    def _post(self, payload: dict, timeout: float = 120) -> tuple[dict | None, dict]:
        headers = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
        if self.session_id:
            headers["Mcp-Session-Id"] = self.session_id
        req = urllib.request.Request(self.url, json.dumps(payload).encode(), headers, method="POST")
        try:
            with self._opener.open(req, timeout=timeout) as resp:
                body = resp.read().decode("utf-8", "replace")
                hdrs = {k.lower(): v for k, v in resp.headers.items()}
        except urllib.error.HTTPError as e:
            raise RouterError(f"router HTTP {e.code}") from e
        except (urllib.error.URLError, OSError) as e:
            raise RouterError(f"router unreachable: {e}") from e
        if "id" not in payload:  # notification
            return None, hdrs
        msg = _parse_body(body)
        if "error" in msg:
            raise RouterError(f"router error: {msg['error']}")
        return msg["result"], hdrs

    def connect(self) -> None:
        if self.session_id is not None:
            return
        self._id += 1
        _, hdrs = self._post(
            {
                "jsonrpc": "2.0",
                "id": self._id,
                "method": "initialize",
                "params": {
                    "protocolVersion": PROTOCOL,
                    "capabilities": {},
                    "clientInfo": {"name": "playtest-pool", "version": "1"},
                },
            }
        )
        self.session_id = hdrs.get("mcp-session-id", "")
        self._post({"jsonrpc": "2.0", "method": "notifications/initialized"})

    def call_tool(self, name: str, arguments: dict, timeout: float = 120) -> str:
        self.connect()
        self._id += 1
        result, _ = self._post(
            {"jsonrpc": "2.0", "id": self._id, "method": "tools/call", "params": {"name": name, "arguments": arguments}},
            timeout=timeout,
        )
        parts = [c.get("text", "") for c in (result or {}).get("content", []) if isinstance(c, dict)]
        text = "\n".join(p for p in parts if p)
        if (result or {}).get("isError"):
            raise RouterError(f"{name} failed: {text[:300]}")
        return text

    @staticmethod
    def _job_id(text: str) -> str:
        try:
            data = json.loads(text)
            if isinstance(data, dict):
                for key in ("job_id", "id", "jobId"):
                    if data.get(key):
                        return str(data[key])
        except json.JSONDecodeError:
            pass
        m = re.search(r"\b(?:job[_ ]?id)\W+([A-Za-z0-9_-]+)", text, re.I)
        if m:
            return m.group(1)
        raise RouterError("start_job returned no job id")

    def ask(self, reviewer: str, work_dir, prompt: str, timeout_s: float | None = None) -> str:
        """Run one code_review job pinned to `reviewer` in `work_dir`; returns its text."""
        timeout_s = self.timeout_s if timeout_s is None else timeout_s
        started = self.call_tool(
            "start_job",
            {
                "route": "code_review",
                "reviewer": reviewer,
                "repo_dir": str(work_dir),
                "focus": "general",
                "orchestrator": "Claude Code",
                "auto_score": False,
                "prompt": prompt,
            },
        )
        job_id = self._job_id(started)
        deadline = time.monotonic() + timeout_s
        while True:
            text = self.call_tool(
                "job_result", {"job_id": job_id, "wait_seconds": self.poll_wait_s}, timeout=self.poll_wait_s + 60
            )
            status = job_status(text)
            if status in DONE:
                return text
            if status in FAILED or status.startswith("fail"):
                raise RouterError(f"job {job_id} {status}: {text[:300]}")
            if not status and extract_json(text) is not None:
                return text  # plain-text reply that already holds the answer
            if time.monotonic() > deadline:
                raise RouterError(f"job {job_id} timed out after {timeout_s:.0f}s")


class FakeRouter:
    """Canned replies for tests and --dry-run. Phase 1 gets a script, phase 2 findings."""

    def __init__(self, script: dict | None = None, findings: dict | None = None):
        self.script = script or {
            "steps": [
                {"do": "state"},
                {"do": "press", "action": "interact"},
                {"do": "wait", "secs": 1},
                {"do": "shot", "name": "after_interact"},
                {"do": "cmd", "name": "read_farm_board", "args": []},
                {"do": "state"},
            ]
        }
        self.findings = findings
        self.calls: list[tuple[str, str]] = []

    def ask(self, reviewer: str, work_dir, prompt: str, timeout_s: float | None = None) -> str:
        self.calls.append((reviewer, str(work_dir)))
        if "PHASE 1" in prompt:
            return "Plan:\n```json\n" + json.dumps(self.script) + "\n```\n"
        findings = self.findings or {
            "findings": [
                {
                    "kind": "suggestion",
                    "title": f"Dry run note from {reviewer}",
                    "detail": "Canned finding from FakeRouter.",
                    "evidence": ["00_start.png"],
                    "severity": "low",
                }
            ],
            "notes": "Dry run: remember to check on_foot first.",
        }
        return "Report:\n```json\n" + json.dumps(findings) + "\n```\n"
