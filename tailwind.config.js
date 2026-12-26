/** @type {import('tailwindcss').Config} */
module.exports = {
  darkMode: 'class',
  content: ['./*.html', './blog/**/*.html', './assets/**/*.js'],
  theme: {
    extend: {
      fontFamily: {
        mono: [
          '"JetBrains Mono"',
          'ui-monospace',
          'SFMono-Regular',
          'Menlo',
          'monospace',
        ],
      },
      colors: {
        bg: '#121316',
        surface: '#181a1f',
        ink: '#e6e8ec',
        muted: '#7d8590',
        subtle: '#555b66',
        hairline: '#262932',
        'hairline-active': '#4b5263',
        cyan: '#7dcfff',
        lavender: '#b4a7f5',
      },
    },
  },
  plugins: [],
};
