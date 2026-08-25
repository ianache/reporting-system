import { ColumnValuePipe } from './column-value.pipe';

describe('ColumnValuePipe', () => {
  const pipe = new ColumnValuePipe();

  it('formats a raw distance number with one decimal and a km unit', () => {
    expect(pipe.transform(412.4, 'distance.total')).toBe('412.4 km');
    expect(pipe.transform(98, 'distance.total')).toBe('98.0 km');
  });

  it('formats raw speed numbers with a km/h unit', () => {
    expect(pipe.transform(118, 'speed.maximum')).toBe('118 km/h');
    expect(pipe.transform(62, 'speed.average')).toBe('62 km/h');
  });

  it('passes plain string columns through untouched', () => {
    expect(pipe.transform('ABC-1234', 'vehicle.plate')).toBe('ABC-1234');
    expect(pipe.transform('1h 12m', 'idle.totalTime')).toBe('1h 12m');
  });

  it('stringifies unformatted numeric columns', () => {
    expect(pipe.transform(9, 'trip.count')).toBe('9');
    expect(pipe.transform(4, 'alert.count')).toBe('4');
  });

  it('renders null and undefined as an empty string', () => {
    expect(pipe.transform(null, 'distance.total')).toBe('');
    expect(pipe.transform(undefined, 'vehicle.plate')).toBe('');
  });
});
