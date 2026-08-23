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
const modeMetadataPlanObserved = new Counter('mode_metadata_plan_observed');
const modeMetadataObservedRollup = new Counter('mode_metadata_observed_rollup');
let loggedObservedRollup = false;

export const options = {
  vus: Number(__ENV.VUS || 1),
  duration: __ENV.DURATION || '10s',
  thresholds: {
    checks: ['rate==1'],
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<10000'],
    mode_metadata_verified: ['count>0'],
    mode_metadata_unavailable: ['count==0'],
    mode_metadata_mismatch: ['count==0'],
    mode_metadata_plan_observed: ['count>0'],
    mode_metadata_observed_rollup: [queryMode === 'preaggregation' ? 'count>0' : 'count==0'],
  },
};

export function setup() {
  if (queryMode !== 'raw' && queryMode !== 'preaggregation') {
    throw new Error('Set QUERY_MODE to raw or preaggregation before running k6.');
  }
  if (queryMode === 'preaggregation' && !expectedRollup) {
    throw new Error('Set EXPECTED_ROLLUP to the rollup that the pre-aggregation run must observe.');
  }
  if (profile === 'P5') {
    console.log('P5 measures the supported daily event-density proxy; Cube does not expose location-event event_time.');
  }
}

function normalizeRollupIdentifier(value) {
  return String(value || '').toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '');
}

function getMeasuredResult(response) {
  try {
    const payload = response.json();
    if (payload && Array.isArray(payload.results) && payload.results.length === 1) return { payload, result: payload.results[0] };
    return { payload, result: payload };
  } catch (_) {
    return null;
  }
}

function getObservedPreAggregations(payload, result) {
  const used = result && result.usedPreAggregations !== undefined ? result.usedPreAggregations : payload && payload.usedPreAggregations;
  if (!used || typeof used !== 'object' || Array.isArray(used)) return null;
  return Object.entries(used).map(([name, details]) => ({
    name,
    targetTable: details && typeof details === 'object' ? details.targetTableName || details.targetTable : '',
  }));
}

function hasExpectedMembers(response, semanticQuery) {
  const measured = getMeasuredResult(response);
  if (!measured || !measured.result || !Array.isArray(measured.result.data) || measured.result.data.length === 0) return false;
  const expectedMembers = [...semanticQuery.measures, ...semanticQuery.dimensions];
  return measured.result.data.every((row) => row && expectedMembers.every((member) =>
    Object.prototype.hasOwnProperty.call(row, member)));
}

function recordModeMetadata(response) {
  const measured = getMeasuredResult(response);
  if (!measured) {
    modeMetadataUnavailable.add(1);
    return;
  }
  const { payload, result } = measured;
  const external = typeof result.external === 'boolean' ? result.external : payload.external;
  const observedPreAggregations = getObservedPreAggregations(payload, result);
  if (typeof external !== 'boolean' || !observedPreAggregations) {
    modeMetadataUnavailable.add(1);
    return;
  }
  if (external) modeMetadataExternalTrue.add(1);
  else modeMetadataExternalFalse.add(1);
  if ((queryMode === 'preaggregation') !== external) {
    modeMetadataMismatch.add(1);
    return;
  }
  const expectedToken = normalizeRollupIdentifier(expectedRollup);
  const observed = observedPreAggregations.find((entry) =>
    normalizeRollupIdentifier(entry.name).includes(expectedToken) ||
    normalizeRollupIdentifier(entry.targetTable).includes(expectedToken));
  if (queryMode === 'preaggregation' && !observed) {
    modeMetadataMismatch.add(1);
    return;
  }
  if (queryMode === 'raw' && observedPreAggregations.length !== 0) {
    modeMetadataMismatch.add(1);
    return;
  }
  modeMetadataPlanObserved.add(1);
  if (queryMode === 'preaggregation') {
    modeMetadataObservedRollup.add(1);
    if (!loggedObservedRollup) {
      const requestId = result.requestId || payload.requestId || response.headers['X-Request-Id'] || `vu-${__VU}-iteration-${__ITER}`;
      const observedRollup = normalizeRollupIdentifier(observed.name).includes(expectedToken) ? observed.name : observed.targetTable;
      console.log(`CUBE_ROLLUP_OBSERVED comparison_id=${comparisonId} request_id=${encodeURIComponent(requestId)} observed_rollup=${encodeURIComponent(observedRollup)}`);
      loggedObservedRollup = true;
    }
  }
  modeMetadataVerified.add(1);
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
  const planObserved = metricCount(data, 'mode_metadata_plan_observed');
  const observedRollup = metricCount(data, 'mode_metadata_observed_rollup');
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
    query_plan_signal: planObserved > 0 ? 'usedPreAggregations' : null,
    query_plan_observations: planObserved,
    observed_rollup_responses: observedRollup,
    metadata_verified: verified > 0 && unavailable === 0 && mismatch === 0 && planObserved > 0 && (queryMode !== 'preaggregation' || observedRollup > 0),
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
      'trip_summary.trip_count', 'alert_daily_summary.alert_count',
    ],
    dimensions: ['unit_daily_activity.unit_id', 'unit_daily_activity.customer_id', 'unit_daily_activity.activity_date'],
    filters: [{ member: 'unit_daily_activity.tenant_id', operator: 'equals', values: [tenant] }],
  },
  P4: {
    measures: ['unit_daily_activity.total_distance', 'trip_summary.trip_count', 'alert_daily_summary.alert_count'],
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
    'Cube returns valid semantic rows': (r) => r.status === 200 && hasExpectedMembers(r, selectedQuery),
  });
}
