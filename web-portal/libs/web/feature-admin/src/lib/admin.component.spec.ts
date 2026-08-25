import { ComponentFixture, TestBed } from '@angular/core/testing';
import { AdminComponent } from './admin.component';

describe('AdminComponent', () => {
  let fixture: ComponentFixture<AdminComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [AdminComponent],
    }).compileComponents();
    fixture = TestBed.createComponent(AdminComponent);
    fixture.detectChanges();
  });

  it('lists 5 dimensions and 5 metrics with their physical mapping', () => {
    expect(
      fixture.nativeElement.querySelectorAll(
        '[data-testid="admin-dimension-row"]',
      ).length,
    ).toBe(5);
    expect(
      fixture.nativeElement.querySelectorAll('[data-testid="admin-metric-row"]')
        .length,
    ).toBe(5);
    expect(fixture.nativeElement.textContent).toContain(
      'unit_daily_activity.plate',
    );
    expect(fixture.nativeElement.textContent).toContain('SUM(distance_km)');
  });
});
