import http from 'k6/http';
import { check } from 'k6';

const cubeUrl = __ENV.CUBE_URL || 'http://localhost:4000';
const token = __ENV.CUBE_TOKEN;
const profile = __ENV.PROFILE || 'P1';
const tenant = __ENV.TENANT_ID || 'TENANT-A';
const renewQuery = __ENV.RENEW_QUERY !== 'false';
const queryShape = profile === 'P5' ? 'event-density-proxy' : 'semantic-query';

export const options = {
  vus: Number(__ENV.VUS || 1),
  duration: __ENV.DURATION || '10s',
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<10000'],
  },
};

export function setup() {
  if (profile === 'P5') {
    console.log('P5 measures the supported daily event-density proxy; Cube does not expose location-event event_time.');
  }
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
    tags: { profile, query_shape: queryShape },
  });
  if (response.status !== 200) {
    const body = response.body || '';
    console.log(`Cube failure profile=${profile} status=${response.status} body=${body.substring(0, 300)}`);
  }
  check(response, {
    'Cube returns HTTP 200': (r) => r.status === 200,
    'Cube returns data': (r) => r.status === 200 && Array.isArray(r.json('data')),
  });
}
