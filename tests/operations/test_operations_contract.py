import base64
import hashlib
import hmac
import json
import os
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
REFRESH = ROOT / "tests" / "operations" / "refresh-preaggregations.ps1"
VIEW_VERIFY = ROOT / "tests" / "foundation" / "verify-vehicle-activity-view.ps1"


def run_powershell(script: Path, *arguments: str, env: dict[str, str] | None = None):
    command_env = os.environ.copy()
    if env:
        command_env.update(env)
    return subprocess.run(
        ["powershell", "-NoProfile", "-File", str(script), *arguments],
        cwd=ROOT,
        env=command_env,
        capture_output=True,
        text=True,
        check=False,
    )


def decode_segment(value: str) -> bytes:
    return base64.urlsafe_b64decode(value + "=" * (-len(value) % 4))


def valid_tenant(token: str, secret: str) -> str | None:
    try:
        encoded_header, encoded_payload, encoded_signature = token.split(".")
        unsigned = f"{encoded_header}.{encoded_payload}".encode()
        expected = hmac.new(secret.encode(), unsigned, hashlib.sha256).digest()
        if not hmac.compare_digest(expected, decode_segment(encoded_signature)):
            return None
        return json.loads(decode_segment(encoded_payload))["tenant_id"]
    except (ValueError, KeyError, json.JSONDecodeError):
        return None


def test_refresh_uses_external_secret_and_reports_every_tenant_before_failure():
    attempted_tenants: list[str] = []
    secret = "operator-owned-test-secret"

    class Handler(BaseHTTPRequestHandler):
        def do_POST(self):
            tenant = valid_tenant(self.headers.get("Authorization", "").removeprefix("Bearer "), secret)
            if tenant:
                attempted_tenants.append(tenant)
                self.send_response(503)
            else:
                self.send_response(401)
            self.end_headers()

        def do_PUT(self):
            self.send_response(200)
            self.end_headers()

        def log_message(self, *_):
            pass

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    base_url = f"http://127.0.0.1:{server.server_port}"
    try:
        result = run_powershell(
            REFRESH,
            "-TenantIds", "TENANT-A,TENANT-B",
            "-CubeBaseUrl", base_url,
            "-PushgatewayUrl", base_url,
            env={"CUBE_API_SECRET": secret},
        )
    finally:
        server.shutdown()
        thread.join()

    assert result.returncode == 1
    assert attempted_tenants == ["TENANT-A", "TENANT-B"]
    output = result.stdout + result.stderr
    assert "TENANT-A" in output and "TENANT-B" in output
    assert "2 tenant refresh failure(s)" in output


def test_refresh_refuses_to_forge_tokens_without_external_secret():
    env = os.environ.copy()
    env.pop("CUBE_API_SECRET", None)
    result = subprocess.run(
        [
            "powershell", "-NoProfile", "-File", str(REFRESH),
            "-TenantIds", "TENANT-A",
            "-CubeBaseUrl", "http://127.0.0.1:1",
            "-PushgatewayUrl", "http://127.0.0.1:1",
            "-TimeoutSeconds", "1",
        ],
        cwd=ROOT,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )

    assert result.returncode != 0
    assert "CUBE_API_SECRET" in result.stdout + result.stderr


def test_vehicle_activity_unavailable_is_not_a_successful_verification():
    result = run_powershell(
        VIEW_VERIFY,
        "-CubeUrl", "http://127.0.0.1:1",
        "-ApiSecret", "test-only-secret",
    )

    assert result.returncode == 2
    assert "UNAVAILABLE:" in result.stdout + result.stderr
