// The town, west to east and across the date line, so Natural Bridges stands clear of the sidebar.
// Every place is certified by DarkSky International.
export type Place = {
  id: string
  name: string
  kind: string
  lat: number
  lon: number
  /** Which way the scene looks, degrees from north. */
  look: number
  /** Rock, sand or grass that colors the landmark. */
  tint: string
  /** Kp from which a camera may catch aurora low toward the pole. Approximate. */
  auroraKp?: number
}

export const PLACES: readonly Place[] = [
  { id: 'warrumbungle', name: 'Warrumbungle', kind: 'Dark Sky Park, Australia', lat: -31.2754, lon: 149.0672, look: 110, tint: '#7c5a48', auroraKp: 8 },
  { id: 'aoraki', name: 'Aoraki Mackenzie', kind: 'Dark Sky Reserve, New Zealand', lat: -44.0034, lon: 170.4826, look: 330, tint: '#94805a', auroraKp: 5 },
  { id: 'bridges', name: 'Natural Bridges', kind: 'first Dark Sky Park, Utah', lat: 37.6111, lon: -110.1348, look: 160, tint: '#a85f45', auroraKp: 7 },
  { id: 'elqui', name: 'Gabriela Mistral', kind: 'first Dark Sky Sanctuary, Chile', lat: -30.2407, lon: -70.7367, look: 250, tint: '#8f6f5c' },
  { id: 'kerry', name: 'Kerry', kind: 'Dark Sky Reserve, Ireland', lat: 51.82, lon: -10.27, look: 250, tint: '#5d6b5a', auroraKp: 5 },
  { id: 'pic', name: 'Pic du Midi', kind: 'Dark Sky Reserve, France', lat: 42.9369, lon: 0.1411, look: 180, tint: '#6f7480', auroraKp: 7 },
  { id: 'namib', name: 'NamibRand', kind: 'Dark Sky Reserve, Namibia', lat: -25.0, lon: 16.0, look: 230, tint: '#b8643c' },
  { id: 'iriomote', name: 'Iriomote-Ishigaki', kind: 'Dark Sky Park, Japan', lat: 24.34, lon: 123.81, look: 190, tint: '#48695a' },
]
