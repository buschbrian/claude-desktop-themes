import type { ThemeSetArgs } from 'claude-code'

import { makeColors } from './make-colors.js'

export const PLUGIN = 'dust-and-starlight'
export const SCENE_NAME = 'town'

// Night values are the Dust & Starlight site's own colors.
// The site has no light theme; day starts from its on-light violet and a dawn sky.
export const { theme, problems } = makeColors({
  label: 'Dust & Starlight',
  light: {
    gray: {
      anchors: {
        'surface-0': '#f4efef',
        'surface-1': '#f8f5f4',
        'surface-2': '#fdfbfa',
        'text-primary': '#1d1a26',
        'text-secondary': '#453f50',
        'text-muted': '#5f586a',
      },
    },
    roles: { accent: '#6d4fd1', danger: '#b1483a', success: '#4a7a5c', warning: '#a8603a', pro: '#5a62b8' },
  },
  dark: {
    gray: {
      anchors: {
        'surface-0': '#12121a',
        'surface-1': '#1a1a24',
        'surface-2': '#20202b',
        'surface-3': '#272733',
        'text-primary': '#f4f1ea',
        'text-secondary': '#beb8cd',
        'text-muted': '#acaab8',
      },
    },
    roles: { accent: '#a487ff', danger: '#e08a7a', success: '#86b89a', warning: '#dc9a72', pro: '#aaaaff' },
  },
})

const colors: typeof theme = {
  ...theme,
  inputs: {
    light: { ...theme.inputs.light, 'bg-user-message': '#e2daf2', 'text-user-message': '#1d1a26' },
    dark: { ...theme.inputs.dark, 'bg-user-message': '#2b2540', 'text-user-message': '#f4f1ea' },
  },
}

export const LOOK: ThemeSetArgs = {
  colors,
  backdrop: { scene: SCENE_NAME, glass: { blur: 18, opacity: 0.76 } },
}
