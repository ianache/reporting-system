import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { AppComponent } from './app';
import { routes } from './app.routes';

describe('AppComponent', () => {
  let fixture: ComponentFixture<AppComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [AppComponent],
      providers: [provideRouter(routes)],
    }).compileComponents();
    fixture = TestBed.createComponent(AppComponent);
    fixture.detectChanges();
  });

  it('renders the four navigation tabs', () => {
    const text = fixture.nativeElement.textContent;
    expect(text).toContain('Reportes');
    expect(text).toContain('Designer');
    expect(text).toContain('Modelo semántico');
    expect(text).toContain('Evidencia PoC');
  });
});
