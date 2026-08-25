import { Injectable } from '@angular/core';
import {
  SemanticQuery,
  SemanticResult,
} from '@web-portal/shared/semantic-types';
import { BASE_ROWS, BaseRow } from './fixtures';

export interface SemanticQueryExecution {
  result: SemanticResult;
  latencyLabel: string;
  cache: 'hit' | 'miss';
}

/**
 * Raw field accessors — deliberately unformatted.
 *
 * A `SemanticResult` from `reporting-service` carries raw values (`412.4`, not
 * `"412.4 km"`), so the mock implementation must too: that is what makes the
 * `SemanticQueryDataSource` seam swappable without touching feature
 * components. Display formatting lives at render time in `@web-portal/ui`'s
 * `columnValue` pipe.
 */
const FIELD_ACCESSORS: Record<string, (row: BaseRow) => string | number> = {
  'vehicle.plate': (r) => r.plate,
  'calendar.day': (r) => r.day,
  'customer.name': (r) => r.customer,
  'distributor.name': (r) => r.distributor,
  'alert.type': (r) => r.alertType,
  'alert.severity': (r) => r.severity,
  'distance.total': (r) => r.distance,
  'speed.maximum': (r) => r.max,
  'speed.average': (r) => r.avg,
  'idle.totalTime': (r) => r.idle,
  'trip.count': (r) => r.trips,
  'alert.count': (r) => r.alerts,
};

@Injectable({ providedIn: 'root' })
export class SemanticQueryService {
  execute(
    query: SemanticQuery,
    options: { cacheHit?: boolean } = {},
  ): Promise<SemanticQueryExecution> {
    const cache: 'hit' | 'miss' = options.cacheHit ? 'hit' : 'miss';
    const delayMs = cache === 'hit' ? 350 : 1300;

    const columns = [
      ...query.dimensions.map((d) => d.id),
      ...query.metrics.map((m) => m.id),
    ];
    const rows = BASE_ROWS.map((row) => {
      const record: Record<string, unknown> = {};
      for (const column of columns) {
        record[column] = FIELD_ACCESSORS[column]?.(row) ?? null;
      }
      return record;
    });

    const execution: SemanticQueryExecution = {
      result: { columns, rows },
      cache,
      latencyLabel: cache === 'hit' ? '0,31 s' : '1,42 s',
    };

    return new Promise((resolve) =>
      setTimeout(() => resolve(execution), delayMs),
    );
  }
}
