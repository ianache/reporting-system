import { ComponentFixture, TestBed } from '@angular/core/testing';
import { ChipComponent } from './chip.component';

describe('ChipComponent', () => {
  let fixture: ComponentFixture<ChipComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [ChipComponent],
    }).compileComponents();
    fixture = TestBed.createComponent(ChipComponent);
    fixture.componentRef.setInput('label', 'Matrícula');
    fixture.componentRef.setInput('active', false);
    fixture.componentRef.setInput('variant', 'toggle');
    fixture.detectChanges();
  });

  it('renders the label', () => {
    const text = fixture.nativeElement.textContent;
    expect(text).toContain('Matrícula');
  });

  it('emits activate on click', () => {
    const spy = jest.fn();
    fixture.componentInstance.activate.subscribe(spy);
    fixture.nativeElement.querySelector('button').click();
    expect(spy).toHaveBeenCalled();
  });
});
