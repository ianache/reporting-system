import { Injectable } from '@angular/core';
import { REPORT_FIXTURES, ReportSummary } from './fixtures';

@Injectable({ providedIn: 'root' })
export class ReportsService {
  list(scope: 'mine' | 'shared'): Promise<ReportSummary[]> {
    return Promise.resolve(REPORT_FIXTURES.filter((r) => r.scope === scope));
  }
}
