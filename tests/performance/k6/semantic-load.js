import http from 'k6/http';
import { Counter, check } from 'k6';

const cubeUrl = __ENV.CUBE_URL || 'http://localhost:4000';
const token = __ENV.CUBE_TOKEN;
const profile = __ENV.PROFILE || 'P1';
const tenant = __ENV.TENANT_ID || 'TENANT-A';
const renewQuery = __ENV.RENEW_QUERY !== 'false';
const queryShape = profile === 'P5' ? 'event-density-proxy' : 'semantic-query';
const dataset = __ENV.DATASET || 'M';
const queryMode = __ENV.QUERY_MODE;
const comparisonId = __ENV.COMPARISON_ID;
const queryIdentity = __ENV.QUERY_IDENTITY;
const expectedRollup = __ENV.EXPECTED_ROLLUP || '';
const runLabel = __ENV.RUN_LABEL;
const modeMetadataPath = __ENV.MODE_METADATA_PATH;
const modeMetadataVerified = new Counter('mode_metadata_verified');
const modeMetadataUnavailable = new Counter('mode_metadata_unavailable');
const modeMetadataMismatch = new Counter('mode_metadata_mismatch');
const modeMetadataExternalTrue = new Counter('mode_metadata_external_true');
const modeMetadataExternalFalse = new Counter('mode_metadata_external_false');

export const options = {
  vus: Number(__ENV.VUS || 1),
  duration: __ENV.DURATION || '10s',
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<10000'],
    mode_metadata_verified: ['count>0'],
    mode_metadata_unavailable: ['count==0'],
    mode_metadata_mismatch: ['count==0'],
  },
};

export function setup() {
  if (queryMode !== 'raw' && queryMode !== 'preaggregation') {
    throw new Error('Set QUERY_MODE to raw or preaggregation before running k6.');
  }
  if (profile === 'P5') {
    console.log('P5 measures the supported daily event-density proxy; Cube does not expose location-event event_time.');
  }
}

function recordModeMetadata(response) {
  let external;
  try {
    external = response.json('external');
  } catch (_) {
    modeMetadataUnavailable.add(1);
    return;
  }
  if (typeof external !== 'boolean') {
    modeMetadataUnavailable.add(1);
  } else {
    if (external) modeMetadataExternalTrue.add(1);
    else modeMetadataExternalFalse.add(1);
    if ((queryMode === 'preaggregation') !== external) modeMetadataMismatch.add(1);
    else modeMetadataVerified.add(1);
  }
}

function metricCount(data, name) {
  return data.metrics[name] && data.metrics[name].values.count || 0;
}

export function handleSummary(data) {
  const unavailable = metricCount(data, 'mode_metadata_unavailable');
  const mismatch = metricCount(data, 'mode_metadata_mismatch');
  const verified = metricCount(data, 'mode_metadata_verified');
  const externalTrue = metricCount(data, 'mode_metadata_external_true');
  const externalFalse = metricCount(data, 'mode_metadata_external_false');
  const metadata = {
    comparison_id: comparisonId,
    dataset,
    profile,
    tenant_id: tenant,
    query_identity: queryIdentity,
    query_mode: queryMode,
    run_label: runLabel,
    expected_rollup: expectedRollup,
    metadata_signal: 'external',
    external: queryMode === 'preaggregation' ? externalTrue > 0 && externalFalse === 0 : externalFalse > 0 && externalTrue === 0 ? false : null,
    metadata_verified: verified > 0 && unavailable === 0 && mismatch === 0,
    verified_responses: verified,
    unavailable_responses: unavailable,
    mismatched_responses: mismatch,
    external_true_responses: externalTrue,
    external_false_responses: externalFalse,
  };
  const output = { stdout: `${JSON.stringify(metadata)}\n` };
  if (modeMetadataPath) output[modeMetadataPath] = JSON.stringify(metadata, null, 2);
  return output;
}

const queries = {
  P1: {
    measures: ['unit_daily_activity.total_distance'],
    dimensions: ['unit_daily_activity.unit_id'],
    filters: [{ member: 'unit_daily_activity.tenant_id', operator: 'equals', values: [tenant] }],
  },
  P2: {
    measures: [
      'unit_daily_activity.total_distance', 'unit_daily_activity.max_speed',
      'unit_daily_activity.avg_speed', 'unit_daily_activity.idle_seconds',
      'trip_summary.trip_count', 'alert_summary.alert_count',
    ],
    dimensions: ['unit_daily_activity.unit_id', 'unit_daily_activity.customer_id', 'unit_daily_activity.activity_date'],
    filters: [{ member: 'unit_daily_activity.tenant_id', operator: 'equals', values: [tenant] }],
  },
  P4: {
    measures: ['unit_daily_activity.total_distance', 'trip_summary.trip_count', 'alert_summary.alert_count'],
    dimensions: ['unit_daily_activity.unit_id', 'unit_daily_activity.customer_id'],
    filters: [{ member: 'unit_daily_activity.tenant_id', operator: 'equals', values: [tenant] }],
  },
  P3: {
    measures: ['unit_daily_activity.total_distance', 'unit_daily_activity.max_speed', 'unit_daily_activity.avg_speed', 'unit_daily_activity.idle_seconds', 'unit_daily_activity.event_count'],
    dimensions: ['unit_daily_activity.unit_id', 'unit_daily_activity.activity_date'],
    filters: [{ member: 'unit_daily_activity.tenant_id', operator: 'equals', values: [tenant] }],
  },
  P5: {
    measures: ['unit_daily_activity.event_count', 'unit_daily_activity.avg_speed'],
    dimensions: ['unit_daily_activity.unit_id', 'unit_daily_activity.activity_date'],
    filters: [{ member: 'unit_daily_activity.tenant_id', operator: 'equals', values: [tenant] }],
  },
};

export default function () {
  if (!token) throw new Error('Set CUBE_TOKEN to a Cube JWT before running k6.');
  const selectedQuery = JSON.parse(JSON.stringify(queries[profile] || queries.P1));
  if (renewQuery) selectedQuery.renewQuery = true;
  const query = encodeURIComponent(JSON.stringify(selectedQuery));
  const response = http.get(`${cubeUrl}/cubejs-api/v1/load?query=${query}`, {
    headers: { Authorization: token },
    tags: { profile, query_shape: queryShape, query_mode: queryMode, comparison_id: comparisonId },
  });
  recordModeMetadata(response);
  if (response.status !== 200) {
    const body = response.body || '';
    console.log(`Cube failure profile=${profile} status=${response.status} body=${body.substring(0, 300)}`);
  }
  check(response, {
    'Cube returns HTTP 200': (r) => r.status === 200,
    'Cube returns data': (r) => r.status === 200 && Array.isArray(r.json('data')),
  });
}
