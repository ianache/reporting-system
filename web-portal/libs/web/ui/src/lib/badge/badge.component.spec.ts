import { ComponentFixture, TestBed } from '@angular/core/testing';
import { BadgeComponent } from './badge.component';

describe('BadgeComponent', () => {
  let fixture: ComponentFixture<BadgeComponent>;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [BadgeComponent],
    }).compileComponents();
    fixture = TestBed.createComponent(BadgeComponent);
    fixture.componentRef.setInput('state', 'PASS');
    fixture.componentRef.setInput('tone', 'positive');
    fixture.detectChanges();
  });

  it('renders the state text', () => {
    expect(fixture.nativeElement.textContent).toContain('PASS');
  });
});
