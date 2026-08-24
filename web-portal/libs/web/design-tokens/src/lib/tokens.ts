export const tokens = {
  color: {
    background: '#EDE9E0',
    surface: '#FFFDF9',
    surfaceMuted: '#F5F1E8',
    border: '#D6CFC1',
    borderMuted: '#E4DED2',
    inputBorder: '#C4BCAC',
    textPrimary: '#17140F',
    textSecondary: '#6B6459',
    textMuted: '#8A8177',
    accent: '#6E1F26',
    accentHover: '#8A2932',
    accentSoft: '#C6A08A',
    success: '#3A6B4A',
    warning: '#8A6B2A',
    darkSurface: '#17140F',
    darkBorder: '#3A342B',
    darkTextMuted: '#BDB4A6',
    darkTextAccent: '#C6A08A',
  },
  font: {
    sans: "'Archivo', sans-serif",
    mono: "'Roboto Mono', monospace",
  },
} as const;

export type Tokens = typeof tokens;
