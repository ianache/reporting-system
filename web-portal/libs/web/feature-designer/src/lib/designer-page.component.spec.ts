import { ComponentFixture, TestBed } from '@angular/core/testing';
import { DesignerPageComponent } from './designer-page.component';

describe('DesignerPageComponent', () => {
  let fixture: ComponentFixture<DesignerPageComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({ imports: [DesignerPageComponent] }).compileComponents();
    fixture = TestBed.createComponent(DesignerPageComponent);
    fixture.detectChanges();
  });

  it('renders both the picker and the results panel', () => {
    expect(fixture.nativeElement.querySelector('web-designer-picker')).toBeTruthy();
    expect(fixture.nativeElement.querySelector('web-designer-results')).toBeTruthy();
  });

  it('has a "Guardar" and an "Ejecutar" action', () => {
    expect(fixture.nativeElement.textContent).toContain('Guardar');
    expect(fixture.nativeElement.textContent).toContain('Ejecutar');
  });
});
