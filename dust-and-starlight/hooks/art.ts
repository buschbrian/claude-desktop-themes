// The landmarks, each drawn on its own ground: x 0 is the middle of its plot (-100..100), y 0 the ground, up is negative.
// Classes: a rock or wall, b its lit face, m its half shade, d its shade, s snow or white paint, v shade on snow, e water,
// w a lit window, k a thin dark line. The large forms come from land.ts; buildings and trees are drawn here.
import { LAND } from './land'

export type Roof = 'gable' | 'flat' | 'hip' | 'tent' | 'thatch'
export type Plot = {
  /** The far skyline from x -100 to 100, y as in the scene; both ends sit at 800 so plots join in any order. */
  far: string
  /** The ground the landmark stands on, joined the same way at 838. */
  mid: string
  art: string
  /** Drawn over the art while there is snow on it. */
  snow?: string
  /** Drawn before its neighbours, which overlap it. */
  isBehind?: true
  /** What grows in the foreground, on the join with the next plot to the east. */
  fore: string
  /** Houses on the near ridge: x, scale and roof. */
  homes: readonly [readonly [number, number, Roof], readonly [number, number, Roof]]
}

const land = (name: keyof typeof LAND) => '<g transform="scale(.5)">' + LAND[name] + '</g>'
const put = (x: number, y: number, s: number, body: string) => '<g transform="translate(' + x + ' ' + y + ')scale(' + s + ')">' + body + '</g>'
/** A part from PARTS; `s` may flip it with a minus. */
const use = (name: string, x: number, y: number, s: number | string) => '<use href="#h-' + name + '" transform="translate(' + x + ' ' + y + ')scale(' + s + ')"/>'
const juniper = (x: number, y: number, s: number) => use('juniper', x, y, s)
const fir = (x: number, y: number, s: number) => use('fir', x, y, s)
const hut = (x: number, y: number, s: number) => use('hut', x, y, s)

export const PLOTS: Record<string, Plot> = {
  // The stone church at Tekapo, the lake, and Aoraki behind.
  aoraki: {
    isBehind: true,
    far: '-100 800 -80 764 -62 772 -40 742 40 744 64 758 82 750 100 800',
    mid: '-100 838 100 838',
    art:
      land('aoraki') +
      '<path class="a" d="M-152 26L-134 -14L-118 -10L-100 -34L-84 -46L-68 -40L-50 -57L-32 -46L-12 -60L8 -47L28 -57L48 -43L72 -52L96 -34L116 -12L136 -14L152 26Z"/><path class="b" d="M-134 -14L-118 -10L-128 2L-140 10ZM-100 -34L-84 -46L-68 -40L-50 -57L-32 -46L-12 -60L-20 -44L-36 -34L-52 -44L-66 -28L-84 -32ZM8 -47L28 -57L22 -42L10 -36ZM48 -43L72 -52L64 -38L50 -33Z"/><path class="m" d="M-12 -60L8 -47L10 -34L-8 -34ZM28 -57L48 -43L50 -31L30 -34ZM72 -52L96 -30L106 -8L84 -26ZM-50 -57L-32 -46L-34 -34L-46 -42Z"/>' +
      '<path class="e" d="M-104 6C-96 -14 -88 -26 -70 -28H76C90 -26 98 -12 104 6V20H-104Z"/><path class="g1" d="M-60 -20H-28M-6 -23H30M44 -22H70M-84 -9H-58M50 -8H80M56 -15H72M-78 -15H-64"/>' +
      '<path class="a" d="M-122 28C-108 6 -92 -4 -76 -3C-52 -2 -44 9 -10 10C28 11 44 0 70 -4C92 -6 108 6 122 28Z"/><path class="b" d="M-116 18C-104 4 -90 -4 -76 -3C-60 -2 -52 2 -42 6C-66 4 -92 6 -116 18ZM40 6C54 0 66 -4 78 -3C70 0 58 4 40 6Z"/>' +
      put(-2, 0, 1.22, '<path class="s" d="M-36 20V-10H18V20Z"/><path class="m" d="M-36 -2V-10H18V-4ZM12 20V-9L18 -20V20Z"/><path class="d" d="M-41 -8L-29 -30H14L22 -8Z"/><path class="m" d="M-29 -30H14L15.5 -26H-31Z"/><path class="s" d="M12 20V-10L25 -34L38 -10V20Z"/><path class="v" d="M25 -34L38 -10V20H25Z"/><path class="d" d="M9 -8L25 -38L41 -8L37 -7L25 -30L13 -7Z"/><path class="kc" d="M25 -37V-51M20.5 -46H29.5"/><path class="d" d="M20 20V2A5 5 0 0 1 30 2V20ZM-30 9V-3H-23V9ZM-16 9V-3H-9V9ZM-2 9V-3H5V9Z"/><path class="w" d="M21 18V2A4 4 0 0 1 29 2V18ZM-29 8V-2H-24V8ZM-15 8V-2H-10V8ZM-1 8V-2H4V8Z"/><path class="k" d="M-34 -3H-31M-20 3H-17M-8 1H-5M7 4H10M14 -4H18M31 0H35M15 8H18M-35 12H-31M-21 14H-17M-7 13H-3M7 13H10M32 11H36M22 -13H27M16 14H19"/>'),
    fore: // lupins
      '<path class="fs" d="M-40 6V-26M-28 6V-38M-15 6V-30M-3 6V-20M22 6V-32M34 6V-23M-52 6V-16"/><path class="fl" d="M-40 -8V-30M-28 -12V-44M-15 -8V-36M-3 -4V-24M22 -8V-38M34 -4V-27M-52 -2V-19"/><path class="ft" d="M-40 2q-7-3-10-8M-40 2q7-3 9-9M-28 2q-6-5-7-11M-28 2q7-3 8-9M-15 2q6-5 9-9M22 2q-8-3-11-9M22 2q7-4 9-10M34 2q6-2 9-7"/>',
    homes: [[-74, 1.05, 'gable'], [84, 1.05, 'gable']],
  },
  // Owachomo, the thinnest of the three bridges.
  bridges: {
    far: '-100 800 -95 780 -89 762 -68 760 -61 784 20 790 60 787 67 764 90 761 96 782 100 800',
    mid: '-100 838 -60 844 -20 852 40 852 70 844 100 838',
    art: '<path class="m" d="M-84 10V-20L-62 -24L-50 -38L-20 -40L-12 -26L16 -24L30 -36L62 -34L84 -14V10Z"/>' + land('bridges') + juniper(-84, 10, 1.1) + juniper(90, 11, 1) + juniper(14, 10, 0.8) + juniper(-28, 11, 0.62),
    fore: // yucca and prickly pear
      '<path class="ft" d="M-34 8L-62 -12M-34 8L-56 -24M-34 8L-46 -32M-34 8L-34 -36M-34 8L-22 -32M-34 8L-12 -24M-34 8L-6 -12M-34 8L-66 0M-34 8L-2 0"/><path class="fd" d="M22 8C14 -2 16 -14 23 -15S33 -4 28 8ZM29 -10C26 -20 31 -29 37 -27S42 -14 33 -8ZM17 -11C8 -14 5 -24 10 -27S22 -20 21 -13ZM36 8C35 -4 41 -13 47 -10S49 4 42 8Z"/>',
    homes: [[-50, 1.1, 'flat'], [56, 1, 'flat']],
  },
  // Gemini South, SOAR and Rubin along the summit of Cerro Pachon.
  elqui: {
    far: '-100 800 -86 764 -70 742 -58 728 -44 734 28 742 40 722 56 740 74 746 88 776 100 800',
    mid: '-100 838 -70 836 -30 844 30 846 70 838 100 838',
    art:
      land('elqui') + '<path class="kr" d="M-108 12C-60 2 -84 -20 -44 -28S42 -40 6 -58S-52 -74 -20 -92S40 -112 26 -141"/>' +
      put(-3, -33, 1.24, '<path class="s" d="M-14 -88V-103H20V-88ZM-16 -104A19 20 0 0 1 22 -104Z"/><path class="v" d="M8 -88V-103H20V-88ZM9 -122.5A19 20 0 0 1 22 -104H11Z"/><path class="d" d="M0 -124.5L6 -124.5L7 -104H-1ZM-11 -101H-3V-94H-11ZM0 -101H6V-94H0ZM-16 -104.5H22V-102.5H-16Z"/><path class="s" d="M-46 -73V-85H-31V-81ZM-47.5 -85A9 10 0 0 1 -29.5 -85Z"/><path class="v" d="M-36 -78V-94A9 10 0 0 1 -29.5 -85H-31V-81Z"/><path class="d" d="M-41 -95H-38V-85H-41Z"/><path class="s" d="M33 -88L34 -108L43 -115L54 -111L56 -88Z"/><path class="v" d="M47 -88L46 -113L54 -111L56 -88Z"/><path class="d" d="M38 -108L46 -111L47 -98L39 -96ZM22 -88V-93H33V-88Z"/><path class="w" d="M-26 -88H-22V-85H-26ZM24 -92H28V-89H24ZM-9 -99H-5V-96H-9Z"/>'),
    fore: // candelabra cactus
      '<path class="fc" d="M-22 8V-44M-22 -8C-34 -8 -35 -16 -35 -34M-22 -14C-9 -14 -9 -22 -9 -38M20 8V-22M20 -2C29 -2 30 -8 30 -17M-50 8V-12"/><path class="ft" d="M44 8q-6-6-14-9M44 8q-2-8-7-13M44 8q2-9 6-13M44 8q7-6 13-8"/>',
    homes: [[-70, 1.05, 'flat'], [62, 1.1, 'gable']],
  },
  // Skellig Michael and Little Skellig from the Iveragh shore, with stone beehive huts.
  kerry: {
    isBehind: true,
    far: '-100 800 -92 796 -84 801 -60 802 60 802 84 799 92 795 100 800',
    mid: '-100 838 -88 828 -78 836 -66 852 60 854 76 842 88 832 100 838',
    art:
      '<path class="e" d="M-108 -46H108L122 20H-122Z"/>' + land('kerry') + '<path class="e" d="M-114 -26C-80 -28 -40 -25 0 -26S90 -28 114 -26L122 20H-122Z"/><path class="g1" d="M-94 -25H-72M-58 -24H-34M-12 -23H26M40 -25H78M84 -20H104M-76 -16H-46M-24 -15H4M20 -17H52M-50 -8H-22M4 -7H34"/>' +
      '<path class="a" d="M-122 28V4C-116 -18 -110 -34 -100 -36C-92 -34 -90 -20 -78 -8C-60 2 -30 6 0 9C30 6 58 2 74 -6C86 -16 92 -30 102 -34C112 -30 116 -14 122 4V28Z"/><path class="b" d="M-122 4C-116 -18 -110 -34 -100 -36C-92 -34 -90 -20 -78 -8C-60 2 -30 6 0 9C-40 12 -80 8 -98 -12ZM58 2C82 -4 90 -28 102 -34C98 -18 88 2 58 2Z"/><path class="m" d="M102 -34C112 -30 116 -14 122 4V28H92C104 8 106 -14 102 -34Z"/>' +
      hut(-36, 14, 1.12) + hut(-8, 16, 0.82) + hut(60, 13, 0.95),
    fore: // a dry stone wall and two sheep
      '<path class="fd" d="M-66 8V-8L-58 -11L-49 -9L-41 -12L-31 -9L-22 -12L-14 -9V8Z"/><path class="fk" d="M-65 -3H-15M-57 -10V-3M-46 -9V-3M-36 -10V-3M-25 -10V-3M-61 -3V7M-51 -3V7M-41 -3V7M-30 -3V7M-20 -3V7"/><g class="fw"><path d="M8 -2C5 -9 11 -14 17 -13S32 -14 32 -7S27 1 20 0S10 2 8 -2ZM46 2C44 -4 49 -8 54 -7S66 -7 66 -2S61 5 56 4S48 5 46 2Z"/></g><path class="fd" d="M9 -5L2 -8L1 -4L6 -1ZM13 -1V7H15V-1ZM26 -1V7H28V-1ZM65 -1L71 1L70 5L65 3ZM50 3V9H52V3ZM60 3V9H62V3Z"/>',
    homes: [[26, 1.1, 'thatch'], [88, 0.95, 'thatch']],
  },
  // The observatory strung along the summit, with its mast.
  pic: {
    far: '-100 800 -88 768 -78 772 -66 744 -56 750 -44 728 42 734 56 720 66 738 78 732 90 768 100 800',
    mid: '-100 838 -64 834 -20 842 30 842 70 834 100 838',
    art:
      land('pic') +
      put(-1, -4, 1.26, '<path class="b" d="M-32 -126V-138H-14V-134H20V-140H34V-126Z"/><path class="m" d="M-32 -130H34V-126H-32ZM26 -140H34V-130H26Z"/><path class="s" d="M-31 -138A7.5 8 0 0 1 -16 -138ZM-11 -134A5.5 6 0 0 1 0 -134ZM4 -134V-144H18V-134ZM2.5 -144A8.5 9.5 0 0 1 19.5 -144Z"/><path class="v" d="M12 -134V-153A8.5 9.5 0 0 1 19.5 -144H18V-134ZM-23 -146A7.5 8 0 0 1 -16 -138H-22Z"/><path class="d" d="M8 -153H11V-144H8ZM-26 -146H-23V-138H-26Z"/><path class="km" d="M28 -140V-204M25 -140L28 -176L31 -140M24.5 -176H31.5M25.5 -190H30.5"/><path class="w" d="M-28 -134H-25V-131H-28ZM-21 -134H-18V-131H-21ZM-8 -131H-5V-129H-8ZM22 -136H25V-133H22ZM28 -136H31V-133H28ZM8 -131H11V-129H8Z"/><circle class="r" cx="28" cy="-205" r="1.7"/>') +
      fir(-92, 6, 0.8) + fir(-80, 10, 1) + fir(-58, 12, 0.72) + fir(48, 11, 0.76) + fir(90, 9, 0.95) + fir(104, 6, 0.75),
    snow: land('picSnow'),
    fore: // firs and gentians
      '<path class="fd" d="M-34 -52L-28 -38L-31 -38L-23 -24L-28 -24L-18 -8L-26 -8L-14 8H-54L-42 -8L-50 -8L-40 -24L-45 -24L-37 -38L-40 -38ZM-2 -34L3 -23L1 -23L7 -12L3 -12L12 8H-16L-7 -12L-11 -12L-5 -23L-7 -23Z"/><path class="ft" d="M24 8q-3-8-8-12M24 8q1-9 4-14M40 8q-2-9-7-14M40 8q2-8 7-12M54 8q-1-8-4-12M54 8q3-6 8-9"/>',
    homes: [[-26, 1.05, 'gable'], [70, 1.1, 'gable']],
  },
  // A red dune with a wind-cut crest, and a camelthorn.
  namib: {
    far: '-100 800 -90 790 -76 772 -64 768 -54 776 -40 784 40 782 56 762 70 752 82 766 92 788 100 800',
    mid: '-100 838 -60 842 -20 850 30 850 70 844 100 838',
    art:
      land('namib') +
      put(-66, 12, 1.25, '<path class="kk" d="M0 2C1 -12 -2 -20 0 -30M0 -22C-6 -30 -14 -34 -20 -40M0 -28C6 -36 14 -40 22 -44M0 -30C-1 -38 2 -44 2 -50"/><path class="d" d="M-36 -38C-34 -46 -26 -48 -20 -47C-18 -54 -8 -58 0 -56C8 -61 18 -57 20 -52C30 -54 38 -48 37 -42C30 -38 24 -42 16 -41C8 -38 2 -44 -6 -42C-14 -38 -24 -40 -28 -37C-32 -36 -35 -36 -36 -38Z"/><path class="m" d="M-34 -41C-32 -46 -26 -48 -20 -46C-18 -53 -8 -57 0 -55C6 -59 13 -57 16 -54C6 -55 0 -50 -6 -50C-14 -50 -16 -46 -20 -44C-26 -46 -31 -44 -34 -41Z"/>'),
    fore: // an oryx in the grass
      '<path class="fd" d="M-24 -20C-18 -25 -4 -24 4 -24L14 -33L16 -38L23 -34L26 -28L23 -27L17 -28L12 -15L9 -10L10 8H7L5 -8L1 -9L2 8H-1L-3 -9L-15 -9L-17 -2L-16 8H-19L-21 -2L-24 8H-27L-24 -8C-27 -12 -27 -17 -24 -20Z"/><path class="ft" d="M17 -38L6 -66M20 -38L11 -67M-25 -18C-31 -14 -30 -6 -32 -1"/><path class="ft" d="M-52 8q-3-11-9-17M-52 8q0-13 2-21M-52 8q5-9 9-14M34 8q-3-12-9-18M34 8q1-13 4-21M34 8q5-8 11-13M54 8q-2-9-6-14M54 8q3-9 7-14"/>',
    homes: [[22, 1.15, 'tent'], [58, 1, 'tent']],
  },
  // Yaeyama palms over a warm, shallow sea.
  iriomote: {
    isBehind: true,
    far: '-100 800 -90 786 -76 772 -60 762 -44 766 -26 750 -8 756 12 768 30 764 48 778 70 786 100 800',
    mid: '-100 838 -86 834 -74 844 -62 853 58 854 74 844 88 834 100 838',
    art:
      land('iriomote') + '<path class="e" d="M-112 -42C-60 -46 60 -46 112 -42L124 20H-124Z"/><path class="g2" d="M-112 -20C-60 -34 -10 -12 30 -22S96 -26 114 -14L120 6H-120Z"/><path class="g1" d="M-84 -36H-60M-14 -37H12M70 -36H90M-72 -20H-40M-10 -17H20M44 -20H76M-60 -8H-34M6 -6H40"/>' +
      '<g transform="translate(-2 -12)">' + land('isles') + '<path class="d" d="M-70 -1H-28V2H-68ZM14 -1H42V1.5H16ZM30 0H76V3H33Z"/></g>' +
      '<path class="s" d="M4 -7L22 -7L18 -2H7ZM13 -8V-13H15V-8Z"/><path class="s" d="M-122 24V4C-90 -6 -62 -2 -34 6C-6 12 30 11 58 4C84 -4 106 -4 122 6V24Z"/><path class="a" d="M-122 24V10C-90 0 -66 3 -40 10C-8 17 30 16 62 9C86 2 106 2 122 12V24Z"/>' +
      use('palm', -78, 12, '-1.55 1.55') + use('palm', -54, 14, 1.2) + use('palm', 76, 11, 1.4),
    fore: // pandanus and fern
      '<path class="ft" d="M-30 10Q-44 -30 -72 -22M-30 10Q-38 -40 -58 -44M-30 10Q-30 -40 -36 -58M-30 10Q-22 -40 -8 -50M-30 10Q-16 -30 6 -32M-30 10Q-12 -14 14 -10M-30 10Q-48 -14 -76 -4"/><path class="ft" d="M44 10Q34 -14 18 -14M44 10Q40 -20 30 -28M44 10Q46 -20 54 -30M44 10Q54 -14 72 -16M44 10Q58 -4 76 -2"/>',
    homes: [[-10, 1.15, 'hip'], [34, 1.05, 'hip']],
  },
  // The Breadknife, Crater Bluff and the Anglo-Australian Telescope.
  warrumbungle: {
    far: '-100 800 -86 776 -72 764 -58 768 -40 756 -20 764 0 752 22 762 44 754 64 766 82 774 100 800',
    mid: '-100 838 -70 836 -30 842 20 844 64 836 100 838',
    art:
      land('warrumbungle') +
      '<g transform="translate(24 6)"><path class="s" d="M71 -34V-64H91V-34ZM69 -65A12 12.5 0 0 1 93 -65Z"/><path class="v" d="M82 -34V-77.5A12 12.5 0 0 1 93 -65H91V-34Z"/><path class="d" d="M77 -77.5H81V-65H77ZM69 -65.5H93V-63.5H69Z"/><path class="w" d="M75 -48H78V-44H75Z"/></g>' +
      juniper(-98, 8, 1.3) + juniper(-78, 12, 0.9) + juniper(-14, 11, 1) + juniper(8, 12, 1.25) + juniper(84, 11, 0.9),
    fore: // a grass tree and a kangaroo
      '<path class="fd" d="M-40 8L-38 -14H-31L-29 8Z"/><path class="ft" d="M-35 -14Q-48 -30 -64 -10M-35 -14Q-46 -38 -58 -26M-35 -14Q-42 -42 -48 -38M-35 -14Q-35 -40 -35 -46M-35 -14Q-28 -42 -22 -38M-35 -14Q-24 -38 -12 -26M-35 -14Q-22 -30 -6 -10M-35 -14Q-46 -20 -56 2M-35 -14Q-24 -20 -14 2"/><path class="fs" d="M-33 -30L-28 -72"/><path class="fd" d="M20 8L30 7C24 0 24 -10 30 -18C34 -25 38 -28 40 -34L38 -43L41 -40L43 -44L45 -39L52 -35L50 -32L45 -31L44 -22L49 -18L47 -16L42 -18C42 -8 38 -2 34 2L42 6V8H28L10 9C2 9 -2 6 -6 2C4 7 12 6 20 8Z"/>',
    homes: [[-44, 1.1, 'gable'], [46, 1.05, 'gable']],
  },
}

/** Houses and trees, drawn once each and placed with `use`. */
export const PARTS: Record<Roof | 'juniper' | 'fir' | 'hut' | 'palm', string> = {
  gable: '<path class="a" d="M-15 4V-11L0 -23L15 -11V4Z"/><path class="m" d="M4 4V-20L15 -11V4Z"/><path class="rf" d="M-18 -9L0 -25L18 -9L15 -7L0 -20L-15 -7ZM7 -20V-28H11V-16Z"/><path class="w" d="M-9 -9H-3V-3H-9ZM5 -9H11V-3H5ZM-2 -16H2V-13H-2Z"/><path class="kw" d="M-6 -9V-3M-9 -6H-3M8 -9V-3M5 -6H11"/>',
  flat: '<path class="a" d="M-18 4V-12H-4V-17H16V4Z"/><path class="m" d="M-4 4V-17H-1V4ZM11 4V-17H16V4Z"/><path class="rf" d="M-19 -12H-3V-10H-19ZM-5 -18H17V-15.5H-5Z"/><path class="w" d="M-13 -7H-8V-1H-13ZM2 -11H8V-5H2Z"/><path class="kw" d="M5 -11V-5M-10.5 -7V-1"/>',
  hip: '<path class="a" d="M-16 4V-8H16V4Z"/><path class="m" d="M-16 -4V-8H16V4H12V-4Z"/><path class="rf" d="M-22 -7L-9 -18H9L22 -7Z"/><path class="w" d="M-11 -5H-3V2H-11ZM3 -5H11V2H3Z"/><path class="kw" d="M-7 -5V2M7 -5V2M-15 -9L-7 -17M0 -8V-18M7 -17L15 -9"/>',
  tent: '<path class="s" d="M-19 4L-14 -10L0 -20L14 -10L19 4Z"/><path class="v" d="M0 -20L14 -10L19 4H4Z"/><path class="w" d="M-4 3L0 -9L4 3Z"/><path class="kw" d="M-14 -10L-22 4M14 -10L22 4"/>',
  thatch: '<path class="s" d="M-17 4V-9H17V4Z"/><path class="v" d="M-17 -5V-9H17V4H12V-5Z"/><path class="rf" d="M-20 -8C-17 -17 -10 -20 0 -20S17 -17 20 -8C10 -10 -10 -10 -20 -8ZM11 -17V-24H15V-14Z"/><path class="w" d="M-12 -6H-7V-1H-12ZM6 -6H11V-1H6Z"/><path class="d" d="M-3 4V-6H3V4Z"/>',
  juniper: '<path class="d" d="M-1.5 2L-1 -4C-10 -2 -15 -8 -10 -12C-15 -19 -7 -24 -3 -22C-1 -29 8 -28 8 -22C15 -21 16 -13 11 -11C14 -6 7 -2 2 -4L2.5 2Z"/><path class="m" d="M-9 -13C-13 -19 -7 -23 -3 -21C-1 -27 6 -26 6 -22C0 -23 -2 -18 -4 -17C-7 -18 -9 -16 -9 -13Z"/>',
  fir: '<path class="d" d="M0 -44L5 -33L3 -33L9 -22L5 -22L12 -10L6 -10L13 1H-13L-6 -10L-12 -10L-5 -22L-9 -22L-3 -33L-5 -33Z"/>',
  hut: '<path class="a" d="M-15 0C-15 -14 -11 -25 -1 -30C10 -26 15 -14 15 0Z"/><path class="b" d="M-15 0C-15 -14 -11 -25 -1 -30C-6 -20 -8 -10 -8 0Z"/><path class="m" d="M-1 -30C10 -26 15 -14 15 0H7C8 -12 6 -22 -1 -30Z"/><path class="k" d="M-14 -7H14M-13 -13H12M-10 -19H10M-7 -24H6M-9 -7V-1M-3 -13V-8M4 -19V-14M9 -13V-8M-6 -19V-14M8 -7V-1"/><path class="d" d="M-4 0V-9H4V0Z"/><path class="w" d="M-3 0V-8H3V0Z"/>',
  palm: '<path class="kk" d="M0 0Q3 -50 14 -96"/><path class="d" transform="translate(14 -96)" d="M0 -1Q-15 -20 -36 -5Q-18 -11 0 1Q-20 -8 -33 14Q-16 0 1 1Q-13 4 -17 24Q-4 10 1 1Q-7 -23 -25 -27Q-8 -14 1 0Q15 -20 36 -5Q18 -11 1 1Q20 -8 32 15Q16 0 1 1Q12 4 16 24Q5 10 0 0Q8 -23 25 -27Q10 -14 0 0Q-2 -19 5 -32Q6 -14 0 -1Z"/>',
}
