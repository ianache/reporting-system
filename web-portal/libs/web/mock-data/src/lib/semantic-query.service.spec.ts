import { SemanticQueryService } from './semantic-query.service';
import { SemanticQuery } from '@web-portal/shared/semantic-types';

describe('SemanticQueryService', () => {
  const query: SemanticQuery = {
    dataset: 'vehicleActivity',
    dimensions: [{ id: 'vehicle.plate' }],
    metrics: [{ id: 'distance.total' }],
    filters: [],
    sorts: [],
  };

  it('resolves a SemanticResult with one column per selected dimension/metric', async () => {
    const service = new SemanticQueryService();
    const { result, cache } = await service.execute(query, { cacheHit: false });

    expect(result.columns).toEqual(['vehicle.plate', 'distance.total']);
    expect(result.rows.length).toBeGreaterThan(0);
    expect(cache).toBe('miss');
  });

  it('returns raw, unformatted values so a real backend implementation can drop in unchanged', async () => {
    const service = new SemanticQueryService();
    const { result } = await service.execute(
      {
        ...query,
        metrics: [
          { id: 'distance.total' },
          { id: 'speed.maximum' },
          { id: 'speed.average' },
          { id: 'trip.count' },
          { id: 'alert.count' },
          { id: 'idle.totalTime' },
        ],
      },
      { cacheHit: true },
    );

    const [first] = result.rows;
    expect(first['vehicle.plate']).toBe('ABC-1234');
    expect(first['distance.total']).toBe(412.4);
    expect(first['speed.maximum']).toBe(118);
    expect(first['speed.average']).toBe(62);
    expect(first['trip.count']).toBe(9);
    expect(first['alert.count']).toBe(4);
    expect(first['idle.totalTime']).toBe('1h 12m');
  });

  it('reports cache hit when requested', async () => {
    const service = new SemanticQueryService();
    const { cache, latencyLabel } = await service.execute(query, {
      cacheHit: true,
    });

    expect(cache).toBe('hit');
    expect(latencyLabel).toBe('0,31 s');
  });
});
