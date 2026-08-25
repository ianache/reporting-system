import { SemanticCatalogService } from './semantic-catalog.service';

describe('SemanticCatalogService', () => {
  it('lists the three mockup datasets with their dimensions and metrics', async () => {
    const service = new SemanticCatalogService();
    const datasets = await service.listDatasets();

    expect(datasets.map((d) => d.id)).toEqual([
      'vehicleActivity',
      'tripSummary',
      'alertSummary',
    ]);
    const vehicleActivity = datasets[0];
    expect(vehicleActivity.dimensions.map((d) => d.id)).toContain(
      'vehicle.plate',
    );
    expect(vehicleActivity.metrics.map((m) => m.id)).toContain(
      'distance.total',
    );
  });
});
