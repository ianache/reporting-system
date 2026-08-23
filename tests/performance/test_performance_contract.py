import json
import subprocess
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
COMMON = ROOT / "tests" / "performance" / "performance-common.ps1"
VERIFY = ROOT / "tests" / "performance" / "verify-performance-contract.ps1"


def invoke_powershell(script: str, expect_success: bool = True) -> subprocess.CompletedProcess[str]:
    result = subprocess.run(
        ["powershell", "-NoProfile", "-Command", script],
        cwd=ROOT,
        capture_output=True,
        text=True,
        check=False,
    )
    if expect_success:
        assert result.returncode == 0, result.stderr
    return result


def test_mode_environment_propagates_comparison_identity():
    assert COMMON.exists(), "performance mode contract helpers are missing"

    result = invoke_powershell(
        f". '{COMMON}'; Get-MeasurementEnvironment -ComparisonId comparison-42 "
        "-QueryMode preaggregation -ExpectedRollup "
        "unit_daily_activity.daily_activity_with_trip_alert_rollup | ConvertTo-Json -Compress"
    )

    environment = json.loads(result.stdout)
    assert environment["COMPARISON_ID"] == "comparison-42"
    assert environment["QUERY_MODE"] == "preaggregation"
    assert environment["EXPECTED_ROLLUP"] == "unit_daily_activity.daily_activity_with_trip_alert_rollup"


def test_network_delta_uses_first_and_last_rx_tx_samples():
    assert COMMON.exists(), "performance network accounting helpers are missing"

    result = invoke_powershell(
        f". '{COMMON}'; $samples = @("
        "[pscustomobject]@{ container = 'cube'; network = '1KiB / 2KiB' },"
        "[pscustomobject]@{ container = 'cube'; network = '4KiB / 7KiB' }); "
        "Get-ContainerNetworkDelta -Samples $samples | ConvertTo-Json -Compress"
    )

    network = json.loads(result.stdout)
    assert network["network_rx_first_bytes"] == 1024
    assert network["network_rx_last_bytes"] == 4096
    assert network["network_rx_delta_bytes"] == 3072
    assert network["network_tx_first_bytes"] == 2048
    assert network["network_tx_last_bytes"] == 7168
    assert network["network_tx_delta_bytes"] == 5120
    assert network["network_total_delta_bytes"] == 8192


def test_mode_metadata_requires_matching_identity_and_external_signal():
    assert COMMON.exists(), "performance metadata validation helpers are missing"

    valid = invoke_powershell(
        f". '{COMMON}'; $expected = [pscustomobject]@{{ comparison_id = 'comparison-42'; dataset = 'M'; "
        "profile = 'P4'; tenant_id = 'TENANT-001'; query_identity = 'P4:TENANT-001'; "
        "query_mode = 'preaggregation'; run_label = 'warm-serving'; "
        "expected_rollup = 'unit_daily_activity.daily_activity_with_trip_alert_rollup' }; "
        "$actual = [pscustomobject]@{ comparison_id = 'comparison-42'; dataset = 'M'; profile = 'P4'; "
        "tenant_id = 'TENANT-001'; query_identity = 'P4:TENANT-001'; query_mode = 'preaggregation'; "
        "run_label = 'warm-serving'; expected_rollup = 'unit_daily_activity.daily_activity_with_trip_alert_rollup'; "
        "metadata_signal = 'external'; external = $true; external_true_responses = 2; external_false_responses = 0; metadata_verified = $true }; "
        "$actual | Add-Member -NotePropertyName query_plan_signal -NotePropertyValue 'usedPreAggregations'; "
        "$actual | Add-Member -NotePropertyName observed_rollup -NotePropertyValue 'stb_pre_aggregations.unit_daily_activity_daily_activity_with_trip_alert_rollup'; "
        "$actual | Add-Member -NotePropertyName query_plan_request_id -NotePropertyValue 'request-42'; "
        "Assert-ModeMetadata -Expected $expected -Actual $actual; 'PASS'"
    )
    assert valid.stdout.strip() == "PASS"

    mismatch = invoke_powershell(
        f". '{COMMON}'; $expected = [pscustomobject]@{{ comparison_id = 'comparison-42'; dataset = 'M'; "
        "profile = 'P4'; tenant_id = 'TENANT-001'; query_identity = 'P4:TENANT-001'; "
        "query_mode = 'preaggregation'; run_label = 'warm-serving'; "
        "expected_rollup = 'unit_daily_activity.daily_activity_with_trip_alert_rollup' }; "
        "$actual = [pscustomobject]@{ comparison_id = 'comparison-42'; dataset = 'M'; profile = 'P4'; "
        "tenant_id = 'TENANT-001'; query_identity = 'P4:TENANT-001'; query_mode = 'preaggregation'; "
        "run_label = 'warm-serving'; expected_rollup = 'unit_daily_activity.daily_activity_with_trip_alert_rollup'; "
        "metadata_signal = 'external'; external = $false; external_true_responses = 0; external_false_responses = 2; metadata_verified = $true }; "
        "$actual | Add-Member -NotePropertyName query_plan_signal -NotePropertyValue 'usedPreAggregations'; "
        "$actual | Add-Member -NotePropertyName observed_rollup -NotePropertyValue 'stb_pre_aggregations.unit_daily_activity_daily_activity_with_trip_alert_rollup'; "
        "$actual | Add-Member -NotePropertyName query_plan_request_id -NotePropertyValue 'request-42'; "
        "Assert-ModeMetadata -Expected $expected -Actual $actual",
        expect_success=False,
    )
    assert mismatch.returncode != 0
    assert "UNAVAILABLE" in mismatch.stderr


def test_comparison_requires_one_compatible_post_refresh_and_warm_set():
    expected = "[pscustomobject]@{ comparison_id = 'comparison-42'; dataset = 'M'; profile = 'P4'; tenant_id = 'TENANT-001'; query_identity = 'P4:TENANT-001'; expected_rollup = 'unit_daily_activity.daily_activity_with_trip_alert_rollup' }"
    raw = "[pscustomobject]@{ comparison_id = 'comparison-42'; dataset = 'M'; profile = 'P4'; tenant_id = 'TENANT-001'; query_identity = 'P4:TENANT-001'; query_mode = 'raw'; run_label = 'warm-serving'; expected_rollup = ''; metadata_signal = 'external'; external = $false; external_true_responses = 0; external_false_responses = 2; metadata_verified = $true; query_plan_signal = 'usedPreAggregations'; observed_rollup = ''; query_plan_request_id = 'request-raw' }"
    post_refresh = "[pscustomobject]@{ comparison_id = 'comparison-42'; dataset = 'M'; profile = 'P4'; tenant_id = 'TENANT-001'; query_identity = 'P4:TENANT-001'; query_mode = 'preaggregation'; run_label = 'post-refresh-serving'; expected_rollup = 'unit_daily_activity.daily_activity_with_trip_alert_rollup'; metadata_signal = 'external'; external = $true; external_true_responses = 2; external_false_responses = 0; metadata_verified = $true; query_plan_signal = 'usedPreAggregations'; observed_rollup = 'stb_pre_aggregations.unit_daily_activity_daily_activity_with_trip_alert_rollup'; query_plan_request_id = 'request-post-refresh' }"
    warm = post_refresh.replace("post-refresh-serving", "warm-serving")
    result = invoke_powershell(
        f". '{COMMON}'; $expected = {expected}; $summaries = @({raw}, {post_refresh}, {warm}); "
        "Assert-ComparisonSummaries -Expected $expected -Summaries $summaries; 'PASS'"
    )
    assert result.stdout.strip() == "PASS"


def test_mode_metadata_rejects_unobserved_external_signal():
    result = invoke_powershell(
        f". '{COMMON}'; $expected = [pscustomobject]@{{ comparison_id = 'comparison-42'; dataset = 'M'; "
        "profile = 'P1'; tenant_id = 'TENANT-001'; query_identity = 'P1:TENANT-001'; "
        "query_mode = 'raw'; run_label = 'warm-serving'; expected_rollup = '' }; "
        "$actual = [pscustomobject]@{ comparison_id = 'comparison-42'; dataset = 'M'; profile = 'P1'; "
        "tenant_id = 'TENANT-001'; query_identity = 'P1:TENANT-001'; query_mode = 'raw'; "
        "run_label = 'warm-serving'; expected_rollup = ''; metadata_signal = 'external'; external = $false; "
        "metadata_verified = $true }; Assert-ModeMetadata -Expected $expected -Actual $actual",
        expect_success=False,
    )
    assert result.returncode != 0
    assert "UNAVAILABLE" in result.stderr


def test_preaggregation_rejects_self_reported_expected_rollup_without_observed_plan():
    result = invoke_powershell(
        f". '{COMMON}'; $expected = [pscustomobject]@{{ comparison_id = 'comparison-42'; dataset = 'M'; "
        "profile = 'P2'; tenant_id = 'TENANT-001'; query_identity = 'P2:TENANT-001'; "
        "query_mode = 'preaggregation'; run_label = 'warm-serving'; "
        "expected_rollup = 'unit_daily_activity.daily_activity_with_trip_alert_rollup' }; "
        "$actual = [pscustomobject]@{ comparison_id = 'comparison-42'; dataset = 'M'; profile = 'P2'; "
        "tenant_id = 'TENANT-001'; query_identity = 'P2:TENANT-001'; query_mode = 'preaggregation'; "
        "run_label = 'warm-serving'; expected_rollup = 'unit_daily_activity.daily_activity_with_trip_alert_rollup'; "
        "metadata_signal = 'external'; external = $true; external_true_responses = 2; external_false_responses = 0; "
        "metadata_verified = $true }; Assert-ModeMetadata -Expected $expected -Actual $actual",
        expect_success=False,
    )
    assert result.returncode != 0
    assert "UNAVAILABLE" in result.stderr


def test_preaggregation_accepts_named_observed_rollup_signal():
    result = invoke_powershell(
        f". '{COMMON}'; $expected = [pscustomobject]@{{ comparison_id = 'comparison-42'; dataset = 'M'; "
        "profile = 'P2'; tenant_id = 'TENANT-001'; query_identity = 'P2:TENANT-001'; "
        "query_mode = 'preaggregation'; run_label = 'warm-serving'; "
        "expected_rollup = 'unit_daily_activity.daily_activity_with_trip_alert_rollup' }; "
        "$actual = [pscustomobject]@{ comparison_id = 'comparison-42'; dataset = 'M'; profile = 'P2'; "
        "tenant_id = 'TENANT-001'; query_identity = 'P2:TENANT-001'; query_mode = 'preaggregation'; "
        "run_label = 'warm-serving'; expected_rollup = 'unit_daily_activity.daily_activity_with_trip_alert_rollup'; "
        "metadata_signal = 'external'; external = $true; external_true_responses = 2; external_false_responses = 0; "
        "metadata_verified = $true; query_plan_signal = 'usedPreAggregations'; "
        "observed_rollup = 'stb_pre_aggregations.unit_daily_activity_daily_activity_with_trip_alert_rollup'; "
        "query_plan_request_id = 'request-42' }; Assert-ModeMetadata -Expected $expected -Actual $actual; 'PASS'"
    )
    assert result.stdout.strip() == "PASS"


def test_every_allowed_profile_has_an_expected_supported_rollup():
    result = invoke_powershell(
        f". '{COMMON}'; @('P1', 'P2', 'P3', 'P4', 'P5') | ForEach-Object {{ "
        "[pscustomobject]@{ profile = $_; rollup = Get-ExpectedRollupForProfile $_ } } | ConvertTo-Json -Compress"
    )
    profiles = json.loads(result.stdout)
    assert {entry["profile"]: entry["rollup"] for entry in profiles} == {
        "P1": "unit_daily_activity.daily_activity_rollup",
        "P2": "unit_daily_activity.daily_activity_with_trip_alert_rollup",
        "P3": "unit_daily_activity.daily_activity_rollup",
        "P4": "unit_daily_activity.daily_activity_with_trip_alert_rollup",
        "P5": "unit_daily_activity.daily_activity_rollup",
    }


def test_static_contract_verifies_compose_mode_propagation():
    result = subprocess.run(
        ["powershell", "-NoProfile", "-File", str(VERIFY)],
        cwd=ROOT,
        capture_output=True,
        text=True,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    assert "PASS: performance mode configuration contract" in result.stdout
