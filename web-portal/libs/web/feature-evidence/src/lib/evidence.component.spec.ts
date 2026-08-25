import { ComponentFixture, TestBed } from '@angular/core/testing';
import { EvidenceComponent } from './evidence.component';

describe('EvidenceComponent', () => {
  let fixture: ComponentFixture<EvidenceComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [EvidenceComponent],
    }).compileComponents();
    fixture = TestBed.createComponent(EvidenceComponent);
    fixture.detectChanges();
  });

  it('lists all 8 hypotheses', () => {
    expect(
      fixture.nativeElement.querySelectorAll('[data-testid="hypothesis-row"]')
        .length,
    ).toBe(8);
  });

  it('lists all 5 benchmark scenarios with cold/warm labels', () => {
    const rows = fixture.nativeElement.querySelectorAll(
      '[data-testid="scenario-row"]',
    );
    expect(rows.length).toBe(5);
    expect(fixture.nativeElement.textContent).toContain('cold 38.0 s');
    expect(fixture.nativeElement.textContent).toContain('warm 9.4 s');
  });
});
