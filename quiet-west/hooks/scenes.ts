import * as bristlecone from './scenes/bristlecone'
import * as delicateArch from './scenes/delicate-arch'
import * as goldenGate from './scenes/golden-gate'
import * as monumentValley from './scenes/monument-valley'
import * as rainier from './scenes/rainier'
import * as tetons from './scenes/tetons'
import * as zion from './scenes/zion'

export type Air = {
  /** Where still water starts and stops, down the 900-high picture; 0 for none. */
  water: number
  shore: number
  /** The near bank covers the water left of this. */
  bank: number
  /** The middle of a boat or figure in the water, kept still; 0 for none. */
  boat: number
  /** The middle of the mist, and how strong it is, 0 to 1. */
  mist: number
  haze: number
  /** Seeds on the wind, 0 to 1. */
  drift: number
}

export type Scene = { title: string; alt: string; svg: string; air: Air }

export const SCENES: Record<string, Scene> = {
  tetons: { ...tetons, air: { water: 733, shore: 830, bank: 400, boat: 640, mist: 640, haze: 0.8, drift: 1 } },
  'monument-valley': { ...monumentValley, air: { water: 0, shore: 0, bank: 0, boat: 0, mist: 725, haze: 1, drift: 0 } },
  'golden-gate': { ...goldenGate, air: { water: 794, shore: 900, bank: 410, boat: 1011, mist: 735, haze: 1, drift: 0 } },
  'delicate-arch': { ...delicateArch, air: { water: 0, shore: 0, bank: 0, boat: 0, mist: 690, haze: 0.7, drift: 0 } },
  rainier: { ...rainier, air: { water: 717, shore: 815, bank: 0, boat: 0, mist: 610, haze: 0.8, drift: 0.7 } },
  bristlecone: { ...bristlecone, air: { water: 0, shore: 0, bank: 0, boat: 0, mist: 650, haze: 0.8, drift: 0.5 } },
  zion: { ...zion, air: { water: 731, shore: 850, bank: 350, boat: 1014, mist: 600, haze: 0.8, drift: 1 } },
}

export const NAMES = Object.keys(SCENES)
