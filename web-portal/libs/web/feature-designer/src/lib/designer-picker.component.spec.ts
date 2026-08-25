import { ComponentFixture, TestBed } from '@angular/core/testing';
import { DesignerPickerComponent } from './designer-picker.component';
import { DesignerStateService } from './designer-state.service';

describe('DesignerPickerComponent', () => {
  let fixture: ComponentFixture<DesignerPickerComponent>;
  let state: DesignerStateService;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [DesignerPickerComponent],
    }).compileComponents();
    fixture = TestBed.createComponent(DesignerPickerComponent);
    state = TestBed.inject(DesignerStateService);
    fixture.detectChanges();
    await fixture.whenStable();
    fixture.detectChanges();
  });

  it('renders a chip for each dimension of the selected dataset', () => {
    const chips = fixture.nativeElement.querySelectorAll(
      '[data-testid="dimension-chip"]',
    );
    expect(chips.length).toBe(6);
  });

  it('clicking a dimension chip adds a query chip showing the dimension id', () => {
    const chip: HTMLElement = fixture.nativeElement.querySelector(
      '[data-testid="dimension-chip"] button',
    );
    chip.click();
    fixture.detectChanges();

    expect(state.query().dimensions[0].id).toBe('vehicle.plate');
    const queryChips = fixture.nativeElement.textContent;
    expect(queryChips).toContain('vehicle.plate');
  });
});
