import { ComponentFixture, TestBed } from '@angular/core/testing';
import { DesignerPageComponent } from './designer-page.component';

describe('DesignerPageComponent', () => {
  let fixture: ComponentFixture<DesignerPageComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [DesignerPageComponent],
    }).compileComponents();
    fixture = TestBed.createComponent(DesignerPageComponent);
    fixture.detectChanges();
  });

  it('renders both the picker and the results panel', () => {
    expect(
      fixture.nativeElement.querySelector('web-designer-picker'),
    ).toBeTruthy();
    expect(
      fixture.nativeElement.querySelector('web-designer-results'),
    ).toBeTruthy();
  });

  it('has a "Guardar" and an "Ejecutar" action', () => {
    expect(fixture.nativeElement.textContent).toContain('Guardar');
    expect(fixture.nativeElement.textContent).toContain('Ejecutar');
  });

  describe('save modal', () => {
    const openModal = (): HTMLElement => {
      const toolbarSave = fixture.nativeElement.querySelector(
        '.toolbar button',
      ) as HTMLButtonElement;
      toolbarSave.click();
      fixture.detectChanges();
      return fixture.nativeElement.querySelector('.modal') as HTMLElement;
    };

    it('is closed until "Guardar" is clicked', () => {
      expect(fixture.nativeElement.querySelector('.modal')).toBeNull();

      const modal = openModal();

      expect(modal).toBeTruthy();
      expect(modal.textContent).toContain('Guardar reporte');
    });

    it('updates the saveName signal as the user types', () => {
      openModal();
      const input = fixture.nativeElement.querySelector(
        '.modal input[type="text"]',
      ) as HTMLInputElement;

      input.value = 'Kilometraje semanal';
      input.dispatchEvent(new Event('input'));
      fixture.detectChanges();

      expect(fixture.componentInstance.saveName()).toBe('Kilometraje semanal');
    });

    it('toggles the share option', () => {
      openModal();
      const checkbox = fixture.nativeElement.querySelector(
        '.modal input[type="checkbox"]',
      ) as HTMLInputElement;

      expect(fixture.componentInstance.shareOn()).toBe(true);

      checkbox.click();
      fixture.detectChanges();

      expect(fixture.componentInstance.shareOn()).toBe(false);
    });

    it('closes the modal and shows a toast naming the report on confirm', () => {
      openModal();
      const input = fixture.nativeElement.querySelector(
        '.modal input[type="text"]',
      ) as HTMLInputElement;
      input.value = 'Kilometraje semanal';
      input.dispatchEvent(new Event('input'));
      fixture.detectChanges();

      const confirm = fixture.nativeElement.querySelector(
        '.modal .actions button.primary',
      ) as HTMLButtonElement;
      confirm.click();
      fixture.detectChanges();

      expect(fixture.nativeElement.querySelector('.modal')).toBeNull();
      const toast = fixture.nativeElement.querySelector(
        '.toast',
      ) as HTMLElement;
      expect(toast).toBeTruthy();
      expect(toast.textContent).toContain('Kilometraje semanal');
      expect(toast.textContent).toContain('guardado');
    });

    it('dismisses the toast after 2600ms', () => {
      jest.useFakeTimers();
      try {
        openModal();
        (
          fixture.nativeElement.querySelector(
            '.modal .actions button.primary',
          ) as HTMLButtonElement
        ).click();
        fixture.detectChanges();
        expect(fixture.nativeElement.querySelector('.toast')).toBeTruthy();

        jest.advanceTimersByTime(2599);
        fixture.detectChanges();
        expect(fixture.nativeElement.querySelector('.toast')).toBeTruthy();

        jest.advanceTimersByTime(1);
        fixture.detectChanges();
        expect(fixture.nativeElement.querySelector('.toast')).toBeNull();
      } finally {
        jest.useRealTimers();
      }
    });

    it('closes without a toast when cancelled', () => {
      openModal();
      const cancel = fixture.nativeElement.querySelector(
        '.modal .actions button:not(.primary)',
      ) as HTMLButtonElement;

      cancel.click();
      fixture.detectChanges();

      expect(fixture.nativeElement.querySelector('.modal')).toBeNull();
      expect(fixture.nativeElement.querySelector('.toast')).toBeNull();
    });
  });
});
