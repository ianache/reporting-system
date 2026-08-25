import { ReportsService } from './reports.service';

describe('ReportsService', () => {
  it('lists 4 "mine" reports and 3 "shared" reports', async () => {
    const service = new ReportsService();

    expect(await service.list('mine')).toHaveLength(4);
    expect(await service.list('shared')).toHaveLength(3);
  });
});
