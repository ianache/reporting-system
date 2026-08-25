import { ComponentFixture, TestBed } from '@angular/core/testing';
import { DesignerResultsComponent } from './designer-results.component';
import { DesignerStateService } from './designer-state.service';

describe('DesignerResultsComponent', () => {
  let fixture: ComponentFixture<DesignerResultsComponent>;
  let state: DesignerStateService;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [DesignerResultsComponent],
    }).compileComponents();
    fixture = TestBed.createComponent(DesignerResultsComponent);
    state = TestBed.inject(DesignerStateService);
    fixture.detectChanges();
  });

  it('shows the idle placeholder by default', () => {
    expect(fixture.nativeElement.textContent).toContain('SIN RESULTADOS');
  });

  it('shows the running indicator while running', () => {
    state.toggleDimension('vehicle.plate');
    state.execute();
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('Ejecutando consulta');
  });

  it('shows the async panel when simulated', () => {
    state.simulateAsync();
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('EJECUCIÓN ASÍNCRONA');
  });

  it('shows the typed error panel when simulated', () => {
    state.simulateError('forbidden');
    fixture.detectChanges();
    expect(fixture.nativeElement.textContent).toContain('DATASET_FORBIDDEN');
  });

  it('shows the table view once done', async () => {
    state.toggleDimension('vehicle.plate');
    state.toggleMetric('distance.total');
    state.execute(true);
    await new Promise((resolve) => setTimeout(resolve, 450));
    fixture.detectChanges();

    expect(
      fixture.nativeElement.querySelectorAll('[data-testid="result-row"]')
        .length,
    ).toBe(8);
  });

  it('formats raw metric values at render time via the columnValue pipe', async () => {
    state.toggleDimension('vehicle.plate');
    state.toggleMetric('distance.total');
    state.execute(true);
    await new Promise((resolve) => setTimeout(resolve, 450));
    fixture.detectChanges();

    const firstRow = fixture.nativeElement.querySelector(
      '[data-testid="result-row"]',
    );
    // The service hands over the raw number 412.4; the unit and precision are
    // applied here, in the template.
    expect(firstRow.textContent).toContain('ABC-1234');
    expect(firstRow.textContent).toContain('412.4 km');
  });
});
