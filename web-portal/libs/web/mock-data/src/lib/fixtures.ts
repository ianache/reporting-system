import {
  SemanticDimension,
  SemanticMetric,
} from '@web-portal/shared/semantic-types';

export interface CatalogDimension extends SemanticDimension {
  label: string;
}

export interface CatalogMetric extends SemanticMetric {
  label: string;
}

export interface CatalogDataset {
  id: string;
  label: string;
  dimensions: CatalogDimension[];
  metrics: CatalogMetric[];
}

export const DIMENSION_FIXTURES: CatalogDimension[] = [
  { id: 'vehicle.plate', label: 'Matrícula' },
  { id: 'calendar.day', label: 'Día' },
  { id: 'customer.name', label: 'Cliente' },
  { id: 'distributor.name', label: 'Distribuidor' },
  { id: 'alert.type', label: 'Tipo de alerta' },
  { id: 'alert.severity', label: 'Severidad' },
];

export const METRIC_FIXTURES: CatalogMetric[] = [
  { id: 'distance.total', label: 'Distancia total' },
  { id: 'speed.maximum', label: 'Velocidad máxima' },
  { id: 'speed.average', label: 'Velocidad media' },
  { id: 'idle.totalTime', label: 'Tiempo detenido' },
  { id: 'trip.count', label: 'Viajes' },
  { id: 'alert.count', label: 'Alertas' },
];

export const DATASET_FIXTURES: CatalogDataset[] = [
  {
    id: 'vehicleActivity',
    label: 'Actividad de vehículos',
    dimensions: DIMENSION_FIXTURES,
    metrics: METRIC_FIXTURES,
  },
  {
    id: 'tripSummary',
    label: 'Viajes',
    dimensions: DIMENSION_FIXTURES,
    metrics: METRIC_FIXTURES,
  },
  {
    id: 'alertSummary',
    label: 'Alertas',
    dimensions: DIMENSION_FIXTURES,
    metrics: METRIC_FIXTURES,
  },
];

export interface BaseRow {
  plate: string;
  day: string;
  customer: string;
  distributor: string;
  alertType: string;
  severity: string;
  distance: number;
  max: number;
  avg: number;
  idle: string;
  trips: number;
  alerts: number;
}

export const BASE_ROWS: BaseRow[] = [
  {
    plate: 'ABC-1234',
    day: '2026-08-03',
    customer: 'Cliente A1',
    distributor: 'Dist. 01',
    alertType: 'Exceso de velocidad',
    severity: 'Alta',
    distance: 412.4,
    max: 118,
    avg: 62,
    idle: '1h 12m',
    trips: 9,
    alerts: 4,
  },
  {
    plate: 'DEF-5678',
    day: '2026-08-03',
    customer: 'Cliente A1',
    distributor: 'Dist. 01',
    alertType: 'Frenada brusca',
    severity: 'Media',
    distance: 338.1,
    max: 96,
    avg: 55,
    idle: '2h 04m',
    trips: 7,
    alerts: 2,
  },
  {
    plate: 'GHI-9012',
    day: '2026-08-04',
    customer: 'Cliente A1',
    distributor: 'Dist. 01',
    alertType: 'Exceso de velocidad',
    severity: 'Alta',
    distance: 276.9,
    max: 131,
    avg: 71,
    idle: '0h 48m',
    trips: 6,
    alerts: 6,
  },
  {
    plate: 'JKL-3456',
    day: '2026-08-04',
    customer: 'Cliente A1',
    distributor: 'Dist. 02',
    alertType: 'Ralentí prolongado',
    severity: 'Baja',
    distance: 210.5,
    max: 88,
    avg: 49,
    idle: '3h 27m',
    trips: 5,
    alerts: 1,
  },
  {
    plate: 'MNO-7890',
    day: '2026-08-05',
    customer: 'Cliente A1',
    distributor: 'Dist. 02',
    alertType: 'Salida de zona',
    severity: 'Media',
    distance: 156.4,
    max: 104,
    avg: 58,
    idle: '1h 33m',
    trips: 4,
    alerts: 3,
  },
  {
    plate: 'PQR-2345',
    day: '2026-08-05',
    customer: 'Cliente A1',
    distributor: 'Dist. 02',
    alertType: 'Frenada brusca',
    severity: 'Media',
    distance: 132.8,
    max: 79,
    avg: 44,
    idle: '0h 51m',
    trips: 3,
    alerts: 2,
  },
  {
    plate: 'STU-6789',
    day: '2026-08-06',
    customer: 'Cliente A1',
    distributor: 'Dist. 01',
    alertType: 'Exceso de velocidad',
    severity: 'Alta',
    distance: 98.2,
    max: 126,
    avg: 67,
    idle: '0h 22m',
    trips: 2,
    alerts: 5,
  },
  {
    plate: 'VWX-0123',
    day: '2026-08-06',
    customer: 'Cliente A1',
    distributor: 'Dist. 01',
    alertType: 'Ralentí prolongado',
    severity: 'Baja',
    distance: 74.6,
    max: 71,
    avg: 41,
    idle: '4h 08m',
    trips: 2,
    alerts: 1,
  },
];

export interface TypedError {
  code: string;
  httpStatus: string;
  title: string;
  body: string;
  trace: string;
}

export const ERROR_FIXTURES: Record<
  'timeout' | 'provider-unavailable' | 'forbidden',
  TypedError
> = {
  timeout: {
    code: 'QUERY_TIMEOUT',
    httpStatus: '504',
    title: 'La consulta superó el tiempo máximo de ejecución',
    body: 'Trino canceló la consulta a los 60 s. Reduce el rango de fechas o el número de unidades, o ejecútala en segundo plano.',
    trace:
      'trace_id      8c31-77ba\ntrino_query   20260822_141233_00042\nrows_scanned  1.284.902.117\nstatus        CANCELLED',
  },
  'provider-unavailable': {
    code: 'PROVIDER_UNAVAILABLE',
    httpStatus: '503',
    title: 'La capa semántica no está disponible',
    body: 'CubeSemanticProvider no responde. Los reportes guardados no se han perdido: la definición es canónica y no depende del proveedor.',
    trace:
      'trace_id      2fa9-04d1\nprovider      CubeSemanticProvider\nupstream      connect ECONNREFUSED\nstatus        UNAVAILABLE',
  },
  forbidden: {
    code: 'DATASET_FORBIDDEN',
    httpStatus: '403',
    title: 'No tienes acceso a este dataset',
    body: 'Tu SecurityContext no incluye permiso sobre silver_location_events. La consulta se rechazó antes de llegar a Trino.',
    trace:
      'trace_id      b704-1e59\ntenant_id     TENANT-A\ndataset       silver_location_events\npolicy        deny (scope)\nstatus        FORBIDDEN',
  },
};

export interface ReportSummary {
  id: string;
  name: string;
  dataset: string;
  updatedLabel: string;
  author: string;
  version: string;
  scope: 'mine' | 'shared';
}

export const REPORT_FIXTURES: ReportSummary[] = [
  {
    id: 'r1',
    name: 'Actividad diaria por vehículo',
    dataset: 'vehicleActivity',
    updatedLabel: 'hace 2 h',
    author: 'Yo',
    version: 'v3',
    scope: 'mine',
  },
  {
    id: 'r2',
    name: 'Alertas por tipo y severidad',
    dataset: 'alertSummary',
    updatedLabel: 'ayer',
    author: 'Yo',
    version: 'v1',
    scope: 'mine',
  },
  {
    id: 'r3',
    name: 'Resumen de viajes · agosto',
    dataset: 'tripSummary',
    updatedLabel: 'hace 3 días',
    author: 'Yo',
    version: 'v2',
    scope: 'mine',
  },
  {
    id: 'r4',
    name: 'Tiempo detenido por cliente',
    dataset: 'vehicleActivity',
    updatedLabel: 'hace 1 semana',
    author: 'Yo',
    version: 'v1',
    scope: 'mine',
  },
  {
    id: 'r5',
    name: 'Conducción · flota completa',
    dataset: 'vehicleActivity',
    updatedLabel: 'hace 5 h',
    author: 'M. Rojas',
    version: 'v4',
    scope: 'shared',
  },
  {
    id: 'r6',
    name: 'Excesos de velocidad',
    dataset: 'alertSummary',
    updatedLabel: 'hace 2 días',
    author: 'J. Peña',
    version: 'v2',
    scope: 'shared',
  },
  {
    id: 'r7',
    name: 'Kilometraje por distribuidor',
    dataset: 'vehicleActivity',
    updatedLabel: 'hace 4 días',
    author: 'L. Cárdenas',
    version: 'v1',
    scope: 'shared',
  },
];

export const HYPOTHESIS_FIXTURES = [
  { id: 'H1', label: 'Semantic Modeling', state: 'PASS' },
  { id: 'H2', label: 'Query Abstraction', state: 'PASS' },
  { id: 'H3', label: 'Trino', state: 'PASS' },
  { id: 'H4', label: 'Multitenancy', state: 'PASS' },
  { id: 'H5', label: 'Performance', state: 'PARCIAL' },
  { id: 'H6', label: 'Scale', state: 'EN CURSO' },
  { id: 'H7', label: 'Maintainability', state: 'PASS' },
  { id: 'H8', label: 'OSS', state: 'PARCIAL' },
] as const;

export const SCENARIO_FIXTURES = [
  { id: 'P1 · Simple aggregate', coldSeconds: 0.9, warmSeconds: 0.3 },
  { id: 'P2 · Typical interactive', coldSeconds: 4.1, warmSeconds: 1.2 },
  { id: 'P3 · Large historical', coldSeconds: 38.0, warmSeconds: 9.4 },
  { id: 'P4 · Complex joins', coldSeconds: 11.8, warmSeconds: 3.6 },
  { id: 'P5 · High cardinality', coldSeconds: 24.5, warmSeconds: 14.1 },
] as const;

export const ADMIN_DIMENSION_FIXTURES = [
  {
    name: 'Matrícula',
    mapping: 'unit_daily_activity.plate',
    state: 'activo' as const,
  },
  {
    name: 'Día',
    mapping: 'unit_daily_activity.date',
    state: 'activo' as const,
  },
  {
    name: 'Cliente',
    mapping: 'unit_daily_activity.customer_id',
    state: 'activo' as const,
  },
  {
    name: 'Distribuidor',
    mapping: 'unit_daily_activity.distributor_id',
    state: 'activo' as const,
  },
  {
    name: 'Tipo de alerta',
    mapping: 'alert_summary.alert_type',
    state: 'borrador' as const,
  },
];

export const ADMIN_METRIC_FIXTURES = [
  {
    name: 'Distancia total',
    mapping: 'SUM(distance_km)',
    state: 'activo' as const,
  },
  {
    name: 'Velocidad máxima',
    mapping: 'MAX(max_speed)',
    state: 'activo' as const,
  },
  {
    name: 'Velocidad media',
    mapping: 'AVG(avg_speed)',
    state: 'activo' as const,
  },
  {
    name: 'Tiempo detenido',
    mapping: 'SUM(idle_seconds)',
    state: 'borrador' as const,
  },
  { name: 'Alertas', mapping: 'SUM(alert_count)', state: 'activo' as const },
];
