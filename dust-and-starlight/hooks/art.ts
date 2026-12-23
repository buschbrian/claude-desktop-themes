// The landmarks, each drawn on its own ground: x 0 is the middle of its plot (-100..100), y 0 the ground, up is negative.
// Classes: a rock or wall, b its lit face, d its shaded face, s snow or white paint, e water, w a lit window, k a thin dark line.
export type Roof = 'gable' | 'flat' | 'hip' | 'tent' | 'thatch'
export type Plot = {
  /** The far skyline from x -100 to 100, y as in the scene; both ends sit at 800 so plots join in any order. */
  far: string
  /** The ground the landmark stands on, joined the same way at 838. */
  mid: string
  art: string
  /** Houses on the near ridge: x, scale and roof. */
  homes: readonly [readonly [number, number, Roof], readonly [number, number, Roof]]
}

const juniper = (x: number, y: number, s: number) =>
  '<path class="d" transform="translate(' + x + ' ' + y + ')scale(' + s + ')" d="M-1.5 2L-1 -5C-9 -4 -11 -11 -6 -14C-7 -20 1 -23 4 -18C10 -18 12 -10 7 -7C5 -4 2 -5 1 -5L2 2Z"/>'
const palm = (x: number, y: number, s: number, lean: number) =>
  '<g transform="translate(' + x + ' ' + y + ')scale(' + s + ')"><path class="kk" d="M0 0Q' + lean * 0.2 + ' -50 ' + lean + ' -96"/><path class="kf" transform="translate(' + lean + ' -96)" d="M0 0Q-14 -16 -34 -6M0 0Q-18 -6 -32 12M0 0Q-10 2 -16 22M0 0Q-8 -22 -24 -26M0 0Q14 -16 34 -6M0 0Q18 -6 31 13M0 0Q10 2 15 22M0 0Q8 -22 24 -26M0 0Q1 -16 4 -30"/></g>'
const hut = (x: number, y: number, s: number) =>
  '<g transform="translate(' + x + ' ' + y + ')scale(' + s + ')"><path class="a" d="M-15 0C-15 -14 -11 -25 -1 -30C10 -26 15 -14 15 0Z"/><path class="b" d="M-15 0C-15 -14 -11 -25 -1 -30C-6 -20 -8 -10 -8 0Z"/><path class="k" d="M-14 -7H14M-13 -13H12M-10 -19H10M-7 -24H6"/><path class="w" d="M-4 0V-9H4V0Z"/></g>'

export const PLOTS: Record<string, Plot> = {
  // The stone church at Tekapo, the lake, and Aoraki behind.
  aoraki: {
    far: '-100 800 100 800',
    mid: '-100 838 100 838',
    art:
      '<path class="s" d="M-100 -50L-90 -64L-80 -84L-70 -92L-62 -86L-52 -108L-44 -122L-36 -116L-28 -140L-18 -166L-10 -176L-2 -163L6 -169L16 -144L26 -122L36 -112L46 -118L56 -96L66 -80L76 -84L88 -64L100 -50V-12H-100Z"/>' +
      '<path class="sh" d="M-10 -176L-2 -163L6 -169L16 -144L26 -122L36 -112L30 -94L22 -104L14 -82L6 -110L0 -94L-6 -122L-13 -142ZM-44 -122L-36 -116L-28 -140L-22 -112L-30 -84L-36 -100L-42 -90ZM46 -118L56 -96L66 -80L58 -60L50 -84L44 -96ZM-70 -92L-62 -86L-54 -68L-62 -58ZM76 -84L88 -64L100 -50H84Z"/>' +
      '<path class="a" d="M-100 -30L-86 -44L-68 -40L-50 -56L-32 -44L-12 -60L8 -46L28 -56L48 -42L72 -50L100 -30V26H-100Z"/>' +
      '<path class="e" d="M-84 -28H86V10H-84Z"/><path class="g1" d="M-60 -20H-28M-6 -14H30M44 -22H70M-66 -9H-46M50 -6H76"/><path class="a" d="M-101 6L-90 -22L-80 -30L-70 -22L-54 -4L-30 6L-10 12V28H-101ZM101 6L92 -20L82 -30L74 -20L60 -2L44 8L30 14V28H101Z"/>' +
      '<path class="s" d="M-36 22V-10H18V22Z"/><path class="sh" d="M-36 22V-10H18V22Z"/><path class="d" d="M-41 -8L-29 -30H14L22 -8Z"/><path class="s" d="M12 22V-10L25 -34L38 -10V22Z"/><path class="d" d="M9 -8L25 -38L41 -8L37 -7L25 -30L13 -7Z"/>' +
      '<path class="kc" d="M25 -37V-51M20.5 -46H29.5"/><path class="w" d="M21 18V2A4 4 0 0 1 29 2V18ZM-29 8V-2H-24V8ZM-15 8V-2H-10V8ZM-1 8V-2H4V8Z"/><path class="k" d="M-34 -3H-31M-20 3H-17M-8 -5H-5M7 4H10M15 -4H18M31 0H35M16 8H19"/>',
    homes: [[-66, 0.95, 'gable'], [72, 1, 'gable']],
  },
  // Owachomo, the thinnest of the three bridges.
  bridges: {
    far: '-100 800 -95 786 -89 768 -68 766 -61 788 20 794 60 791 67 768 90 765 96 786 100 800',
    mid: '-100 838 -60 844 -20 852 40 852 70 844 100 838',
    art:
      '<path class="a" fill-rule="evenodd" d="M-101 28V20L-97 0L-95 -30L-93 -56L-87 -82L-75 -96L-58 -103L-34 -107L-8 -109L18 -107L42 -101L60 -91L72 -76L80 -56L88 -34L94 -6L101 20V28ZM-54 28L-58 -4L-63 -28L-62 -52L-54 -73L-38 -87L-16 -95.5L6 -97.5L26 -94L43 -85L54 -70L57 -48L53 -26L57 0L61 28Z"/>' +
      '<path class="b" d="M-95 -30L-93 -56L-87 -82L-75 -96L-58 -103L-34 -107L-8 -109L18 -107L42 -101L54 -95L40 -97L16 -103L-8 -104.5L-34 -102L-58 -96L-72 -86L-80 -66L-84 -40L-88 -8L-97 0Z"/>' +
      '<path class="d" d="M-54 -73L-38 -87L-16 -95.5L6 -97.5L26 -94L43 -85L54 -70L57 -48L53 -26L57 0L61 28H70L64 -2L61 -28L65 -50L60 -74L46 -90L28 -98L6 -101L-16 -99L-40 -91Z"/>' +
      '<path class="k" d="M-93 -44L-66 -46M-94 -24L-64 -22M-90 -74L-60 -70M68 -64L78 -60M66 -40L86 -42M62 -16L90 -18M-70 -92L-30 -99M-84 0L-60 2M66 8L94 6"/>' +
      juniper(-80, 12, 1.1) + juniper(82, 14, 0.9) + juniper(8, 12, 0.7),
    homes: [[-58, 1, 'flat'], [58, 0.9, 'flat']],
  },
  // Gemini South, SOAR and Rubin along the summit of Cerro Pachon.
  elqui: {
    far: '-100 800 -86 772 -70 756 -58 738 -44 744 -28 718 -14 728 4 706 22 730 40 722 56 750 74 760 88 784 100 800',
    mid: '-100 838 -70 836 -30 844 30 846 70 838 100 838',
    art:
      '<path class="sh" d="M4 -144L22 -120L14 -118L8 -126L0 -116L-6 -130ZM-28 -132L-14 -122L-20 -116L-28 -122L-38 -112L-38 -122Z"/>' +
      '<path class="a" d="M-101 28V2L-88 -20L-74 -38L-62 -58L-48 -72L-34 -82L-20 -88L46 -90L60 -78L72 -56L86 -36L101 2V28Z"/><path class="b" d="M-62 -58L-48 -72L-34 -82L-20 -88L-26 -66L-40 -44L-52 -22L-60 6L-64 28H-101V2L-88 -20L-74 -38Z"/>' +
      '<path class="d" d="M20 -89L46 -90L60 -78L72 -56L86 -36L101 2V28H48L58 -26L44 -50L34 -70Z"/><path class="k" d="M-86 -14C-50 -26 -64 -40 -34 -46S20 -58 -6 -68S26 -80 18 -88"/>' +
      '<path class="s" d="M-14 -88V-103H20V-88ZM-16 -104A19 20 0 0 1 22 -104Z"/><path class="sh" d="M8 -88V-103H20V-88ZM9 -122.5A19 20 0 0 1 22 -104H11Z"/><path class="sl" d="M0 -124.5L6 -124.5L7 -104H-1ZM-11 -101H-3V-94H-11ZM0 -101H6V-94H0Z"/>' +
      '<path class="s" d="M-46 -73V-85H-31V-81ZM-47.5 -85A9 10 0 0 1 -29.5 -85Z"/><path class="sl" d="M-40 -95H-37V-85H-40Z"/>' +
      '<path class="s" d="M33 -89L34 -108L43 -115L54 -111L56 -86Z"/><path class="sl" d="M39 -108L48 -111L49 -98L40 -96Z"/><path class="w" d="M-26 -84H-22V-81H-26ZM24 -91H28V-88H24Z"/>',
    homes: [[-70, 0.95, 'flat'], [62, 1, 'gable']],
  },
  // Skellig Michael and Little Skellig from the Iveragh shore, with stone beehive huts.
  kerry: {
    far: '-100 800 -92 794 -84 800 -60 801 60 801 84 798 92 792 100 800',
    mid: '-100 838 -88 828 -78 836 -66 852 60 854 76 842 88 832 100 838',
    art:
      '<path class="e" d="M-88 -49H88V28H-88Z"/><path class="g1" d="M-76 -40H-58M-30 -36H4M34 -41H60M-52 -24H-16M10 -20H52M-36 -12H-8M4 -6H30"/>' +
      '<path class="a" d="M-66 -47L-60 -62L-54 -72L-49 -90L-44 -98L-40 -116L-35 -128L-31 -137L-27 -128L-23 -116L-17 -106L-11 -102L-5 -110L-1 -124L4 -136L8 -148L12 -138L17 -126L21 -112L27 -98L33 -80L39 -66L47 -47Z"/>' +
      '<path class="b" d="M-66 -47L-60 -62L-54 -72L-49 -90L-44 -98L-40 -116L-35 -128L-31 -137L-31 -116L-37 -98L-39 -80L-47 -64L-51 -47ZM-1 -124L4 -136L8 -148L8 -128L3 -110L-1 -92L-6 -76L-13 -100L-11 -102L-5 -110Z"/>' +
      '<path class="a" d="M60 -47L64 -61L69 -68L73 -80L77 -72L81 -76L86 -62L92 -47Z"/><path class="sh" d="M69 -68L73 -80L77 -72L74 -66ZM4 -47L-2 -49H-60L-64 -47Z"/>' +
      '<path class="a" d="M-101 28V10L-97 -24L-92 -50L-84 -55L-79 -44L-75 -26L-66 -12L-48 0L-20 10V28ZM101 28V10L97 -20L92 -48L86 -53L81 -40L76 -22L64 -6L44 6L20 12V28Z"/><path class="b" d="M-99 -8L-97 -24L-92 -50L-84 -55L-79 -44L-82 -30L-88 -14L-92 6H-100ZM86 -53L81 -40L76 -22L64 -6L44 6L20 12L52 6L72 -4L84 -22Z"/>' +
      hut(-62, 16, 1) + hut(-34, 20, 0.72) + hut(62, 18, 0.84),
    homes: [[-4, 1, 'thatch'], [88, 0.8, 'thatch']],
  },
  // The observatory strung along the summit, with its mast.
  pic: {
    far: '-100 800 -88 778 -78 782 -66 758 -56 764 -44 742 42 748 56 734 66 752 78 746 90 776 100 800',
    mid: '-100 838 -64 834 -20 842 30 842 70 834 100 838',
    art:
      '<path class="a" d="M-101 28V2L-90 -14L-80 -34L-68 -52L-58 -78L-48 -94L-40 -116L-30 -128H36L44 -112L54 -98L62 -74L74 -54L84 -30L101 2V28Z"/>' +
      '<path class="s" d="M-40 -116L-30 -128H36L44 -112L36 -104L30 -84L22 -100L14 -78L6 -98L0 -64L-8 -92L-16 -70L-22 -96L-32 -74L-36 -94L-46 -80L-48 -94ZM-60 -60L-52 -66L-48 -44L-56 -30L-58 -46ZM46 -76L54 -70L60 -44L52 -36L48 -56ZM-6 -46L2 -50L6 -24L-2 -12Z"/>' +
      '<path class="sh" d="M10 -128H36L44 -112L36 -104L30 -84L22 -100L14 -78L12 -100Z"/><path class="d" d="M44 -112L54 -98L62 -74L74 -54L84 -30L101 2V28H58L66 -22L56 -48L60 -44L54 -70L46 -76L38 -96Z"/>' +
      '<path class="b" d="M-32 -127V-138H-14V-134H20V-140H34V-127Z"/><path class="s" d="M-31 -138A7.5 8 0 0 1 -16 -138ZM-11 -134A5.5 6 0 0 1 0 -134ZM4 -134V-144H18V-134ZM2.5 -144A8.5 9.5 0 0 1 19.5 -144Z"/><path class="sl" d="M9.5 -153H12.5V-144H9.5ZM-25 -146H-22V-138H-25Z"/>' +
      '<path class="km" d="M28 -140V-204M25 -140L28 -176L31 -140M24.5 -176H31.5M25.5 -190H30.5"/><path class="w" d="M-28 -134H-25V-131H-28ZM-21 -134H-18V-131H-21ZM-8 -131H-5V-129H-8ZM22 -136H25V-133H22ZM28 -136H31V-133H28Z"/><circle class="r" cx="28" cy="-205" r="1.7"/>',
    homes: [[-74, 0.95, 'gable'], [72, 1, 'gable']],
  },
  // A red dune with a wind-cut crest, and a camelthorn.
  namib: {
    far: '-100 800 -90 794 -76 780 -64 776 -54 784 -40 790 40 788 56 770 70 762 82 774 92 792 100 800',
    mid: '-100 838 -60 842 -20 850 30 850 70 844 100 838',
    art:
      '<path class="a" d="M-101 28V4C-72 -8 -42 -44 -14 -86C-4 -101 6 -112 18 -118C30 -100 44 -66 66 -36C78 -20 90 -8 101 2V28Z"/>' +
      '<path class="d" d="M18 -118C6 -96 22 -82 14 -62C8 -46 26 -34 20 -18C18 -8 28 6 36 28H101V2C90 -8 78 -20 66 -36C44 -66 30 -100 18 -118Z"/><path class="b" d="M18 -118C6 -112 -4 -101 -14 -86C-24 -71 -34 -57 -44 -45C-28 -56 -12 -76 0 -92C6 -100 12 -108 18 -118Z"/>' +
      '<path class="k" d="M-70 -8C-40 -20 -20 -34 -2 -56M-52 -4C-28 -12 -10 -24 6 -42M-30 0C-14 -4 0 -12 12 -22"/>' +
      '<g transform="translate(-60 14)"><path class="kk" d="M0 2C1 -12 -2 -20 0 -30M0 -22C-6 -30 -14 -34 -20 -40M0 -28C6 -36 14 -40 22 -44M0 -30C-1 -38 2 -44 2 -50"/><path class="d" d="M-36 -38C-34 -46 -26 -48 -20 -47C-18 -54 -8 -58 0 -56C8 -61 18 -57 20 -52C30 -54 38 -48 37 -42C30 -38 24 -42 16 -41C8 -38 2 -44 -6 -42C-14 -38 -24 -40 -28 -37C-32 -36 -35 -36 -36 -38Z"/></g>',
    homes: [[34, 1, 'tent'], [66, 0.9, 'tent']],
  },
  // Yaeyama palms over a warm, shallow sea.
  iriomote: {
    far: '-100 800 -90 788 -76 776 -60 766 -44 770 -26 756 -8 762 12 772 30 768 48 782 70 790 100 800',
    mid: '-100 838 -86 834 -74 844 -62 853 58 854 74 844 88 834 100 838',
    art:
      '<path class="e" d="M-88 -46H88V28H-88Z"/><path class="g1" d="M-70 -34H-44M-14 -30H18M40 -36H70M-48 -18H-24M0 -14H36"/>' +
      '<path class="a" d="M8 -43C12 -54 20 -60 28 -58C34 -66 46 -66 52 -58C62 -60 72 -52 78 -43Z"/><path class="b" d="M8 -43C12 -54 20 -60 28 -58C24 -52 20 -48 18 -43Z"/>' +
      '<path class="a" d="M-101 28V12C-100 -24 -94 -52 -84 -54C-76 -52 -72 -40 -70 -28C-60 -24 -52 -8 -34 2C-24 8 -10 12 0 14V28ZM101 28V12C100 -22 96 -48 88 -51C80 -48 78 -34 74 -24C64 -18 58 -4 42 4C30 9 16 12 0 14V28Z"/>' +
      palm(-62, 18, 1.32, -14) + palm(-40, 20, 1.08, 16) + palm(66, 18, 1.16, 12),
    homes: [[-6, 1.05, 'hip'], [36, 0.95, 'hip']],
  },
  // The Breadknife, Crater Bluff and the Anglo-Australian Telescope.
  warrumbungle: {
    far: '-100 800 -86 782 -72 772 -58 776 -40 766 -20 774 0 762 22 772 44 764 64 776 82 780 100 800',
    mid: '-100 838 -70 836 -30 842 20 844 64 836 100 838',
    art:
      '<path class="a" d="M-10 28C-8 -34 0 -66 12 -78C20 -85 32 -83 38 -72C46 -56 50 -26 60 28Z"/><path class="b" d="M-10 28C-8 -34 0 -66 12 -78C16 -81 20 -82 24 -82C12 -66 6 -34 6 28Z"/>' +
      '<path class="a" d="M-92 28L-84 2L-78 -22L-74 -34L-71 -74L-68 -92L-66 -112L-62 -128L-58 -122L-55 -132L-50 -126L-47 -114L-43 -118L-39 -98L-34 -94L-30 -70L-25 -62L-20 -32L-12 -14L0 28Z"/>' +
      '<path class="b" d="M-78 -22L-74 -34L-71 -74L-68 -92L-66 -112L-62 -128L-60 -104L-62 -76L-64 -44L-68 -14Z"/><path class="k" d="M-54 -118L-56 -70L-52 -30M-46 -104L-46 -60L-40 -22M-34 -84L-34 -40M20 -70L18 -30M32 -68L38 -26"/>' +
      '<path class="a" d="M26 28C44 -16 58 -40 74 -42C86 -40 94 -18 101 2V28Z"/><g transform="translate(-8)"><path class="s" d="M71 -40V-64H91V-40ZM69 -65A12 12.5 0 0 1 93 -65Z"/><path class="sh" d="M84 -40V-64H91V-40ZM85 -76.5A12 12.5 0 0 1 93 -65H86Z"/><path class="sl" d="M78.5 -77.5H82.5V-65H78.5Z"/><path class="w" d="M75 -48H78V-44H75Z"/></g>' +
      juniper(-88, 10, 1.3) + juniper(20, 12, 1),
    homes: [[-40, 1, 'gable'], [48, 0.95, 'gable']],
  },
}

/** The houses, drawn once each and placed with `use`. */
export const HOUSES: Record<Roof, string> = {
  gable: '<path class="a" d="M-15 4V-11L0 -23L15 -11V4Z"/><path class="rf" d="M-18 -9L0 -25L18 -9L15 -7L0 -20L-15 -7ZM7 -20V-28H11V-16Z"/><path class="w" d="M-9 -9H-3V-3H-9ZM3 -9H9V-3H3Z"/>',
  flat: '<path class="a" d="M-18 4V-12H-4V-17H16V4Z"/><path class="rf" d="M-19 -12H-3V-10H-19ZM-5 -18H17V-15.5H-5Z"/><path class="w" d="M-13 -7H-8V-1H-13ZM1 -11H7V-5H1Z"/>',
  hip: '<path class="a" d="M-16 4V-8H16V4Z"/><path class="rf" d="M-22 -7L-9 -18H9L22 -7Z"/><path class="w" d="M-11 -5H-3V2H-11ZM3 -5H11V2H3Z"/>',
  tent: '<path class="s" d="M-19 4L-14 -10L0 -20L14 -10L19 4Z"/><path class="sh" d="M0 -20L14 -10L19 4H4Z"/><path class="w" d="M-4 3L0 -9L4 3Z"/>',
  thatch: '<path class="s" d="M-17 4V-9H17V4Z"/><path class="rf" d="M-20 -8C-17 -17 -10 -20 0 -20S17 -17 20 -8C10 -10 -10 -10 -20 -8ZM11 -17V-24H15V-14Z"/><path class="w" d="M-12 -6H-7V-1H-12ZM6 -6H11V-1H6Z"/>',
}
