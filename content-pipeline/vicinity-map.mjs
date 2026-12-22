// Keep these centrelines identical to the progress strokes in VicinityMap.
const brook = 'M167 218Q180 168 141 145T93 116';
const pines = 'M167 218Q180 168 220 145T259 119';
const sand = '#dbc28c';
const landings = 'M69 104C78 94 99 90 106 102Q108 109 118 122L106 129C85 127 61 119 69 104ZM226 133C242 122 236 102 262 101C286 101 285 119 271 125Q258 129 240 140ZM64 213C66 198 118 204 143 207Q158 209 162 204L176 206C177 218 196 216 196 224Q193 232 168 230C149 229 141 222 116 222Q60 225 64 213Z';
const trails = `
  <path d="${brook}${pines}" fill="none" stroke="#8b794b" stroke-width="17"/>
  <path d="${landings}" fill="${sand}" stroke="#8b794b"/>
  <path d="${brook}${pines}" fill="none" stroke="${sand}" stroke-width="15"/>
  <path d="${landings}" fill="${sand}" stroke="none"/>
  <path fill="none" stroke="#ac8859" stroke-width="1.2" d="M85 121L88 122M115 131L119 133M144 153L146 155M166 196L166 199M191 164L195 161M229 135L231 134M266 121L268 120M183 226L186 227"/>
  <path fill="none" stroke="#ead4a3" stroke-width="2" d="M109 122L118 128M168 182L169 187M206 151L213 147M250 121L254 118"/>
`;

// The stepped boughs and flared roots follow the forest stop in JourneyBackdrop.
const pine = (x,y,k,green) => `
  <g transform="translate(${x} ${y}) scale(${k})" fill="${green}">
    <ellipse cx="3" cy="0" rx="22" ry="3.5" fill="#36462c" opacity=".28" stroke="none"/>
    <path fill="#976b49" d="M-9 1Q-4 -2 -4 -19L-5 -53H3L4 -20Q4 -5 10 1L3 -1 1 2 -2 -1Z"/>
    <path fill="none" d="M-1 -6L-2 -17M2 -12L1 -15"/>
    <path d="M-6 -60Q-9 -48 -24 -35L-18 -37Q-24 -28 -32 -25Q-26 -23 -21 -26L-23 -22Q-12 -23 -3 -31L-4 -28 0 -30Q10 -22 19 -21L17 -24Q27 -21 32 -24Q26 -26 21 -34L26 -32Q12 -45 6 -59Z"/>
    <path fill="#324d3e" stroke="none" opacity=".48" d="M-9 -52L-21 -37 -13 -40 -16 -36Q-7 -38 0 -45Q6 -38 19 -35L15 -41 21 -38 7 -55Z"/>
    <path d="M0 -95Q-4 -79 -15 -68L-9 -70Q-12 -62 -20 -55L-15 -56Q-18 -48 -26 -41L-18 -43 -21 -39Q-13 -40 -8 -44L-10 -40Q-5 -42 0 -48Q6 -42 10 -42L8 -45Q15 -39 24 -39L21 -43 26 -41Q18 -49 15 -56L20 -54Q12 -62 9 -69L14 -67Q4 -80 0 -95Z"/>
    <path fill="none" stroke-width=".85" d="M-12 -56Q-7 -57 -4 -61L-5 -58 0 -63Q5 -56 12 -56M-8 -70L-4 -73M4 -34L10 -30"/>
  </g>`;

const horizon = `
  <rect width="340" height="240" fill="#b4d8e6" stroke="none"/>
  <circle cx="129" cy="22" r="12" fill="#fff3cc" stroke="none"/>
  <path fill="#e7eee0" stroke="none" d="M-4 20Q8 16 24 18Q38 9 49 15Q75 14 87 19ZM155 30Q168 26 181 27L202 30ZM237 14Q251 9 266 12Q278 9 293 14Z"/>
  <path fill="#809c83" stroke="none" d="M-2 29C60 19 86 60 163 39Q224 22 343 36V80H-2Z"/>
  <g fill="#54786b" stroke="none">
    ${[29,22,36,24,29,21,18,24,16,20,14,16,22,19,26,23,34,26,36,23,30,24,17,26,35,21,29,37,25,29,41,35].map((h,i)=>
      `<path transform="translate(${i*11} 57) scale(1 ${h/40})" d="M-10 2L-6 -12 -9 -10 -4 -24 -6 -22Q-1 -33 0 -40Q2 -30 6 -22L4 -24 9 -10 6 -12 11 2Z"/>`).join('\n    ')}
  </g>
  <path fill="#74935f" d="M-2 48Q45 49 98 55Q147 58 202 47T342 52V86H-2Z"/>
  <path fill="#b9c98b" d="M-2 67C86 57 135 79 202 64Q286 48 342 67V242H-2Z"/>
  <path fill="#a2af6b" stroke="none" d="M-2 119C73 93 117 157 214 134Q303 118 343 132V242H-2Z"/>
  <path fill="#96a45e" stroke="none" d="M-2 167Q49 159 80 184T208 198Q300 164 342 171V242H-2Z"/>
`;

const reeds = (x,y,k) => `
  <g transform="translate(${x} ${y}) scale(${k})">
    <path fill="none" d="M-2 0Q-6 -15 -7 -24M2 -1Q2 -16 7 -29"/>
    <path fill="#976b49" d="M-9 -20Q-12 -28 -8 -27Q-6 -27 -5 -20Q-6 -16 -9 -20ZM4 -25Q5 -34 8 -33Q11 -32 8 -24Q5 -21 4 -25Z"/>
    <path fill="#77864c" d="M-6 0Q-9 -9 -17 -14Q-10 -14 -5 -9L-9 -17Q-2 -12 -1 -6L0 -20Q5 -14 4 -7Q10 -16 15 -15Q9 -9 7 0Z"/>
  </g>`;

const pond = `
  <path fill="#dbc28c" stroke="none" d="M-2 68C39 51 98 58 137 70Q161 85 113 98Q72 104 69 121Q59 148 -2 147Z"/>
  <path fill="#9bc4c1" d="M-2 65C42 50 75 62 108 65C150 69 151 86 104 92C79 95 66 102 63 117Q59 139 -2 140Z"/>
  <path fill="#79abad" stroke="none" d="M-2 66Q29 56 57 61Q26 63 38 68L27 70Q49 72 68 69Q46 78 8 75L22 79 -2 81ZM-2 113Q26 110 47 98Q41 108 19 113L31 114Q16 120 -2 120Z"/>
  <path fill="none" stroke="#ecf1d9" stroke-width="2" d="M10 88Q31 85 50 87M74 78Q91 80 110 77M31 120L45 118"/>
  <path fill="#9baa70" stroke-width=".8" d="M29 100C26 94 10 96 10 101C11 105 27 105 29 102L21 101ZM45 96C42 92 33 93 33 96Q35 100 44 98L40 96Z"/>
  ${reeds(127,91,.67)}
  ${reeds(36,139,1)}
  <path fill="#b9b6a0" d="M39 141Q38 135 45 134L51 139 49 142ZM50 138L53 131Q58 126 64 129L70 137Q62 141 50 138ZM66 128Q71 122 76 129Z"/>
  <path fill="#918f80" stroke="none" d="M52 137L60 135 63 130 69 137Q62 139 52 137Z"/>
`;

const camp = `
  <g transform="translate(66 172)">
    <ellipse cx="41" cy="43" rx="45" ry="6" fill="#404629" opacity=".29" stroke="none"/>
    <path fill="none" d="M1 42L15 25M77 42L64 28"/>
    <path fill="#976b49" d="M18 12L15 6 17 5 20 10 21 5 23 6 21 13ZM52 7L49 1 51 0 54 5 55 0 57 1 55 8Z"/>
    <path fill="#534030" d="M53 6L43 44 70 41Z"/>
    <path fill="#df8c42" d="M20 10Q35 14 54 6L45 44 6 40Q12 33 20 10Z"/>
    <path fill="#df8c42" d="M54 6Q63 22 75 39L67 41Q58 31 54 6Z"/>
    <path fill="#f0c58a" d="M54 6Q57 25 67 41L62 41Q55 31 54 6Z"/>
    <path fill="#df8c42" d="M20 10Q33 14 54 6Q48 24 36 36Q23 37 8 33Q15 22 20 10Z"/>
    <path fill="#f0c58a" d="M54 6Q51 31 44 44L32 45Q47 26 54 6Z"/>
    <path fill="none" stroke-width=".75" d="M18 19L20 15M20 30Q31 29 40 19M11 37L23 39M43 36L48 26M58 29L60 33"/>
    <path fill="#976b49" d="M1 39L3 45H1L-1 39ZM31 41L33 47H31L29 41ZM76 45L78 39 80 40 78 45Z"/>
  </g>`;

const tuft = (x,y,k) => `
  <path transform="translate(${x} ${y}) scale(${k})" fill="#77864c" stroke-width=".9" d="M-6 0L-10 -6 -3 -3Q-5 -8 -3 -11L2 -4Q6 -9 10 -8L5 0"/>`;
const flowers = (x,y,k) => `
  <g transform="translate(${x} ${y}) scale(${k})" stroke-width=".9">
    <path fill="none" d="M0 0Q-2 -14 -9 -17M1 0Q3 -12 10 -11M0 -3Q-1 -18 4 -22"/>
    <path fill="#ffcf5c" d="M-8 -15C-13 -13 -17 -22 -11 -21Q-6 -21 -8 -15ZM3 -20C-2 -25 7 -30 7 -24Q7 -21 3 -20ZM8 -10C8 -15 16 -16 14 -11Q12 -8 8 -10Z"/>
    ${tuft(0,0,1)}
  </g>`;
const shrub = (x,y,k) => `
  <g transform="translate(${x} ${y}) scale(${k})">
    <path fill="#647655" d="M-40 4Q-48 -14 -34 -12Q-33 -24 -23 -22Q-20 -34 -8 -31C-4 -42 16 -39 15 -29Q27 -33 28 -19Q39 -21 38 -9Q49 -6 41 4Z"/>
    <path fill="#77864c" stroke="none" d="M-33 -11Q-32 -23 -22 -21Q-19 -33 -7 -30C-3 -41 15 -38 14 -28Q24 -31 27 -19Q18 -24 12 -16Q3 -21 -1 -13Q-12 -21 -17 -13Q-23 -17 -33 -11Z"/>
    <path fill="none" stroke-width=".85" d="M-27 -17Q-22 -19 -20 -16M4 -26Q10 -28 10 -23M21 -12Q25 -16 29 -13"/>
  </g>`;

export const vicinity = `<svg xmlns="http://www.w3.org/2000/svg" width="340" height="240" viewBox="0 0 340 240" stroke="#24241b" stroke-width="1" stroke-linecap="round" stroke-linejoin="round">
  ${horizon}
  ${pond}
  ${pine(228,82,.56,'#647655')}
  ${pine(203,106,1,'#526a4c')}
  ${pine(337,96,.81,'#627d54')}
  ${pine(306,123,1.16,'#526a4c')}
  ${pine(342,155,1.26,'#647655')}
  ${trails}
  ${camp}
  ${tuft(17,162,1)}${tuft(117,157,.7)}${tuft(162,111,.65)}${tuft(258,163,.86)}
  ${flowers(236,218,1)}${tuft(286,200,.67)}${flowers(48,199,.8)}
  <path fill="#b9b6a0" d="M274 168L277 163 285 162 289 167Q286 170 274 168ZM268 169Q270 164 274 170Z"/>
  ${shrub(2,245,1.32)}${shrub(341,242,1.55)}${shrub(296,252,1)}
</svg>\n`;
