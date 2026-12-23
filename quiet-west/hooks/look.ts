import type { ThemeSetArgs } from 'claude-code'

import { makeColors } from './make-colors.js'

// Day is mist over water, with messages on warm paper. Night is the same place by moonlight.
// The red is the seal's, and stays with what red already means.
export const { theme, problems } = makeColors({
  label: 'Quiet West',
  roles: { accent: '#2f628f', danger: '#b3392c', success: '#4c7a5a', warning: '#a56a1e', pro: '#6a5a98' },
  light: {
    gray: {
      anchors: {
        'surface-0': '#e4edf3',
        'surface-1': '#edf3f6',
        'surface-2': '#f6f9fa',
        'text-primary': '#1c2733',
        'text-secondary': '#3f4d5b',
        'text-muted': '#52606e',
      },
    },
  },
  dark: {
    gray: {
      anchors: {
        'surface-0': '#0f192c',
        'surface-1': '#152137',
        'surface-2': '#1a2840',
        'surface-3': '#1f2e48',
        'text-primary': '#eef1f0',
        'text-secondary': '#c3cddb',
        'text-muted': '#a3b0c3',
      },
    },
  },
})

const colors: typeof theme = {
  ...theme,
  inputs: {
    light: { ...theme.inputs.light, 'bg-user-message': '#fbf4e6', 'text-user-message': '#2a2620' },
    dark: { ...theme.inputs.dark, 'bg-user-message': '#2a3754', 'text-user-message': '#f4eee0' },
  },
}

export const lookOf = (scene: string): ThemeSetArgs => ({
  colors,
  backdrop: { scene, glass: { blur: 14, opacity: 0.62 } },
})
