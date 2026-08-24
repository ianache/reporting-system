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

  it('reports cache hit when requested', async () => {
    const service = new SemanticQueryService();
    const { cache, latencyLabel } = await service.execute(query, { cacheHit: true });

    expect(cache).toBe('hit');
    expect(latencyLabel).toBe('0,31 s');
  });
});
