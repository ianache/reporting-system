import { ComponentFixture, TestBed } from '@angular/core/testing';
import { CatalogComponent } from './catalog.component';

describe('CatalogComponent', () => {
  let fixture: ComponentFixture<CatalogComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [CatalogComponent],
    }).compileComponents();
    fixture = TestBed.createComponent(CatalogComponent);
    fixture.detectChanges();
    await fixture.whenStable();
    fixture.detectChanges();
  });

  it('shows "Mis reportes" tab active by default, listing 4 reports', () => {
    const rows = fixture.nativeElement.querySelectorAll(
      '[data-testid="report-row"]',
    );
    expect(rows.length).toBe(4);
  });

  it('switches to shared reports on tab click, listing 3 reports', async () => {
    const sharedTab: HTMLButtonElement = fixture.nativeElement.querySelector(
      '[data-testid="tab-shared"]',
    );
    sharedTab.click();
    fixture.detectChanges();
    await fixture.whenStable();
    fixture.detectChanges();

    const rows = fixture.nativeElement.querySelectorAll(
      '[data-testid="report-row"]',
    );
    expect(rows.length).toBe(3);
  });
});
