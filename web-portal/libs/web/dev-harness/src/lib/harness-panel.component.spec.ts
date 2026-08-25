import { ComponentFixture, TestBed } from '@angular/core/testing';
import { HarnessPanelComponent } from './harness-panel.component';
import { DesignerStateService } from '@web-portal/feature-designer';

describe('HarnessPanelComponent', () => {
  let fixture: ComponentFixture<HarnessPanelComponent>;
  let state: DesignerStateService;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [HarnessPanelComponent],
    }).compileComponents();
    fixture = TestBed.createComponent(HarnessPanelComponent);
    state = TestBed.inject(DesignerStateService);
    fixture.detectChanges();
  });

  it('the "large historical → async" button simulates async', () => {
    const button: HTMLButtonElement = fixture.nativeElement.querySelector(
      '[data-testid="sim-async"]',
    );
    button.click();
    expect(state.run().status).toBe('async');
  });

  it('the "query timeout" button simulates the timeout error', () => {
    const button: HTMLButtonElement = fixture.nativeElement.querySelector(
      '[data-testid="sim-timeout"]',
    );
    button.click();
    const run = state.run();
    expect(run.status).toBe('error');
    if (run.status === 'error') expect(run.error.code).toBe('QUERY_TIMEOUT');
  });
});
