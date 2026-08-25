import { SemanticQuery } from './semantic-query';
import { SemanticResult } from './semantic-result';
import { SemanticDataset } from './semantic-dataset';

describe('semantic-types', () => {
  it('constructs a SemanticQuery matching the reporting-service SemanticQuery record shape', () => {
    const query: SemanticQuery = {
      dataset: 'vehicleActivity',
      dimensions: [{ id: 'vehicle.plate' }],
      metrics: [{ id: 'distance.total' }],
      filters: [
        { field: 'customer.id', operator: 'EQUALS', values: ['CUSTOMER-A1'] },
      ],
      sorts: [{ field: 'distance.total', direction: 'DESC' }],
    };

    expect(query.dataset).toBe('vehicleActivity');
    expect(query.filters[0].operator).toBe('EQUALS');
    expect(query.sorts[0].direction).toBe('DESC');
  });

  it('constructs a SemanticResult matching the reporting-service SemanticResult record shape', () => {
    const result: SemanticResult = {
      columns: ['vehicle.plate', 'distance.total'],
      rows: [{ 'vehicle.plate': 'ABC-1234', 'distance.total': 412.4 }],
    };

    expect(result.columns).toHaveLength(2);
    expect(result.rows[0]['vehicle.plate']).toBe('ABC-1234');
  });

  it('constructs a SemanticDataset matching the reporting-service SemanticDataset record shape', () => {
    const dataset: SemanticDataset = {
      id: 'vehicleActivity',
      dimensions: [{ id: 'unit.id' }],
      metrics: [{ id: 'distance.total' }],
    };
    expect(dataset.id).toBe('vehicleActivity');
  });
});
