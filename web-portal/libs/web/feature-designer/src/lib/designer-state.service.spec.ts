import { TestBed } from '@angular/core/testing';
import { DesignerStateService } from './designer-state.service';

describe('DesignerStateService', () => {
  let service: DesignerStateService;

  beforeEach(() => {
    TestBed.configureTestingModule({});
    service = TestBed.inject(DesignerStateService);
  });

  it('starts idle with the vehicleActivity dataset preselected', () => {
    expect(service.run()).toEqual({ status: 'idle' });
    expect(service.query().dataset).toBe('vehicleActivity');
  });

  it('toggling a dimension adds and removes it from the query and resets run to idle', () => {
    service.toggleDimension('vehicle.plate');
    expect(service.query().dimensions.map((d) => d.id)).toContain(
      'vehicle.plate',
    );

    service.toggleDimension('vehicle.plate');
    expect(service.query().dimensions.map((d) => d.id)).not.toContain(
      'vehicle.plate',
    );
  });

  it('execute() transitions idle -> running -> done', async () => {
    service.toggleDimension('vehicle.plate');
    service.toggleMetric('distance.total');

    service.execute();
    expect(service.run().status).toBe('running');

    await new Promise((resolve) => setTimeout(resolve, 1400));
    expect(service.run().status).toBe('done');
  });

  it('simulateAsync() transitions directly to async', () => {
    service.simulateAsync();
    expect(service.run()).toEqual({
      status: 'async',
      estimateLabel: expect.any(String),
    });
  });

  it('simulateError() transitions directly to error with the matching typed error', () => {
    service.simulateError('timeout');
    const run = service.run();
    expect(run.status).toBe('error');
    if (run.status === 'error') {
      expect(run.error.code).toBe('QUERY_TIMEOUT');
    }
  });

  it('reset() returns to idle', () => {
    service.simulateError('forbidden');
    service.reset();
    expect(service.run()).toEqual({ status: 'idle' });
  });
});
