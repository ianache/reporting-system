import json
import os
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
RUNNER = ROOT / "tests" / "evaluation" / "run-semantic-evaluation.ps1"


def write_fixture(path: Path):
    path.write_text(json.dumps({
        "version": 1,
        "cases": [{
            "name": "missing-member",
            "query": {"dataset": "activity", "dimensions": [], "metrics": [], "filters": [], "sorts": []},
            "expectedDataset": "activity",
            "expectedMembers": ["activity.required"],
            "expectedTenant": "TENANT-A",
        }],
    }), encoding="utf-8")


def invoke(fixture: Path, base_url: str):
    env = os.environ.copy()
    env.update({"REPORTING_TOKEN": "test-token", "REPORTING_BASE_URL": base_url})
    return subprocess.run(
        ["powershell", "-NoProfile", "-File", str(RUNNER), "-FixturePath", str(fixture)],
        cwd=ROOT,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )


def test_semantic_assertion_failure_is_fail_not_transport_unavailable(tmp_path):
    fixture = tmp_path / "fixture.json"
    write_fixture(fixture)

    class Handler(BaseHTTPRequestHandler):
        def do_POST(self):
            body = b'{"columns":[],"rows":[]}'
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *_):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        result = invoke(fixture, f"http://127.0.0.1:{server.server_port}")
    finally:
        server.shutdown()
        thread.join()

    assert result.returncode == 1
    assert "FAIL: missing-member:" in result.stderr
    assert "UNAVAILABLE:" not in result.stderr


def test_transport_failure_remains_explicitly_unavailable(tmp_path):
    fixture = tmp_path / "fixture.json"
    write_fixture(fixture)

    result = invoke(fixture, "http://127.0.0.1:1")

    assert result.returncode == 2
    assert "UNAVAILABLE: missing-member:" in result.stderr
    assert "FAIL:" not in result.stderr
