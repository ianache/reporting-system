import { tokens } from './tokens';

describe('tokens', () => {
  it('exposes the mockup accent color', () => {
    expect(tokens.color.accent).toBe('#6E1F26');
  });

  it('exposes the mockup base background color', () => {
    expect(tokens.color.background).toBe('#EDE9E0');
  });

  it('exposes the two mockup font families', () => {
    expect(tokens.font.sans).toContain('Archivo');
    expect(tokens.font.mono).toContain('Roboto Mono');
  });
});
