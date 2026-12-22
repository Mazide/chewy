const icon = body => '<svg xmlns="http://www.w3.org/2000/svg" width="36" height="36" viewBox="0 0 36 36" stroke="#24241b" stroke-width="1.05" stroke-linecap="round" stroke-linejoin="round">'+body+'</svg>';

// The same landscape on a single print and at the front of the stack.
const print = `
  <path d="M5 4L30 4Q31 4 31 6L31.5 30Q31.5 32 30 32L6 32Q5 32 5 30Z" fill="#fff7df"/>
  <path d="M8 7H28V25L8 24.5Z" fill="#bdd6cd" stroke-width=".8"/>
  <circle cx="22.5" cy="12" r="2.8" fill="#ffcf5c" stroke-width=".75"/>
  <path d="M8 18L13 12Q14 11 15 13L24 25L8 24.5Z" fill="#77864c" stroke-width=".85"/>
  <path d="M12 24.6Q17 19 23 17Q26 16 28 17V25Z" fill="#9baa70" stroke-width=".85"/>`;

// Keep the lip, foot and viewing angle fixed across the three portions.
const bowl = food => icon(`
  <path d="M11 27V31Q17 34 25 31V27Z" fill="#55574b"/>
  <path d="M2 15C3 25 10 31 18 31Q31 31 34 15Z" fill="#647655"/>
  <ellipse cx="18" cy="15" rx="16" ry="6.5" fill="#efeacf"/>
  <ellipse cx="18" cy="15" rx="13.5" ry="4.6" fill="#76523c" stroke-width=".8"/>
  ${food}
  <path d="M2 15C2 23.5 34 24 34 15L31.5 15C31.5 21.2 4.5 21.2 4.5 15Z" fill="#efeacf" stroke="none"/>
  <path d="M2 15C2 23.5 34 24 34 15M4.5 15C4.5 21.2 31.5 21.2 31.5 15" fill="none"/>
  <path d="M7 22Q9 25 12 26" fill="none" stroke="#9baa70" stroke-width="1.6"/>`);

// A narrow paper edge keeps the brush marks legible over the dark camera.
const ink = (d, reverse = false) => icon(`
  <g${reverse ? ' transform="translate(36 0) scale(-1 1)"' : ''}>
    <path d="${d}" fill="#24241b" stroke="#fff7df" stroke-width="3.2"/>
    <path d="${d}" fill="#24241b" stroke="none"/>
  </g>`);
const arrow = 'M5 16Q12 15 24 15.6L17 9Q15 7 17 5.5Q18.5 4.5 20.5 6L32 16Q34 18 31.5 20L20 30Q18 31.5 16.5 30Q15 28 17 26L24 20Q13 21 5 20.5C1.5 20 2 16.4 5 16Z';
const waves = 'M8 3Q-2 13 8 23M28 3Q38 13 28 23M12 7Q6 13 12 19M24 7Q30 13 24 19';
const antenna = `
    <path d="${waves}" fill="none" stroke="#efeacf" stroke-width="4.5"/>
    <path d="${waves}" fill="none" stroke-width="2.4"/>
    <path d="M10 33L17 14H19L26 33H22L21 30H15L14 33Z" fill="#d7a56e"/>
    <path d="M16 26L18 20 20 26Z" fill="#55574b" stroke-width=".75"/>
    <circle cx="18" cy="13" r="3.5" fill="#ffcf5c"/>`;
const sole = `
    <path d="M1 12C-2 6 0 0 5 0C11 0 12 7 9 12Z" fill="#55574b"/>
    <path d="M1 15H9V18C9 22 1 22 1 18Z" fill="#55574b"/>
    <path d="M2.5 5L5 6.5 8 5" fill="none" stroke="#efeacf" stroke-width="1.5"/>`;

export const icons = {
  map: icon(`
    <path d="M4 6Q9 7 14 10Q18 8 24 10L32 6L35 28L24 32Q19 30 13 32L1 29Z" fill="#f0d59e"/>
    <path d="M14 10L13 32M24 10V32" fill="none" stroke="#ad8054" stroke-width=".72"/>
    <path d="M5 24Q3 20 6 19Q5 14 9 17Q12 17 11 20Q14 25 9 25Q8 27 5 24ZM26 14Q26 11 29 12Q32 10 32 15Q34 19 30 19Q24 20 26 14Z" fill="#77864c"/>
    <path d="M6 11Q12 12 12 16C12 20 20 16 20 23Q22 31 29 21" stroke-dasharray="2 2" fill="none"/> `),
  backpack:icon(`
    <path d="M17 7Q17 -2 22 2L23 8M26 6C34 4 33 21 35 25L30 31L27 27L30 24L25 11Z" fill="#647655"/>
    <path d="M5 29Q4 17 8 6Q17 3 27 6Q32 24 29 31Q21 36 7 32Z" fill="#647655"/>
    <path d="M4 13Q3 5 11 5L27 6Q23 6 24 15Q12 17 4 13Z" fill="#976b49"/>
    <path d="M9 5H11L9 20H7ZM21 6H23L22 20H20Z" fill="#805336"/>
    <path d="M7 15H10V17H7ZM19 15H23V17H19Z" fill="#ddb84f" stroke-width=".75"/>
    <path d="M7 29Q6 21 9 21L22 22Q24 23 22 31Q14 32 7 29Z" fill="#77864c"/>
    <path d="M7 24Q14 27 23 24M26 9L27 31" fill="none" stroke-width=".7"/>
    <circle cx="15" cy="25" r=".9" fill="#ddb84f" stroke-width=".5"/>`),
  mirror:icon(`
    <path d="M16 21H20L22 32Q18 36 14 32Z" fill="#976b49"/>
    <ellipse cx="18" cy="14" rx="11" ry="12" fill="#d7a56e"/>
    <ellipse cx="18" cy="14" rx="8" ry="9" fill="#bdd6cd"/>
    <path d="M16 30L20 30M13 15L19 9M15 19L23 11" stroke="#fff7df" stroke-width="1.8"/>`),
  notes:icon(`
    <path d="M6 6Q5 4 10 4L29 3 30 31 9 33Q5 33 5 29Z" fill="#976b49"/>
    <path d="M9 5L27 4 28 29 9 30Q5 31 6 28L6 8Z" fill="#efeacf"/>
    <path d="M8 31Q17 33 28 30M10 5L9 30M14 12L22 11M14 16L20 15M14 20H18" fill="none"/>
    <path d="M16 27L18 22 30 9 33 12 21 25Z" fill="#ddb84f"/>`),
  camera:icon(`
    <path d="M3 13Q3 10 7 10L11 10 14 6H22L25 10H31Q34 10 34 14V27Q34 30 30 30L5 29Q2 29 2 26Z" fill="#647655"/>
    <path d="M4 25L9 25M27 25L32 25M3 15H33M7 10V8H10V10" fill="none"/>
    <circle cx="18" cy="20" r="8" fill="#efeacf"/><circle cx="18" cy="20" r="5.5" fill="#50665c"/>
    <path d="M15 20Q15 17 18 17" fill="none" stroke="#fff7df" stroke-width="1.6"/>
    <circle cx="29" cy="13" r="1.5" fill="#ffcf5c"/>`),
  lens:icon(`
    <path d="M19 22L22 19 32.5 28Q35 31 32 33Q30 34.5 28 32Z" fill="#976b49"/>
    <path d="M20 23L23 20 26 22.5 22.5 26Z" fill="#ddb84f"/>
    <path d="M26 26L30 30" stroke="#d7a56e" stroke-width="1.4"/>
    <circle cx="14" cy="14" r="11.5" fill="#ddb84f"/>
    <circle cx="14" cy="14" r="8.8" fill="#bdd6cd"/>
    <path d="M8.5 14Q9 9 14 8.5M16.5 19L19 16.5" fill="none" stroke="#fff7df" stroke-width="2"/>`),
  photos:icon(`
    <path d="M1.5 7L23 2 28 25 7 30Z" fill="#efeacf"/>
    <path d="M5 9L21 5 24 19 8 23Z" fill="#647655" stroke-width=".8"/>
    <g transform="translate(6 5) rotate(9 15 15) scale(.84)">${print}</g>`),
  gallery:icon(`<g transform="rotate(-9 18 18)">${print}</g>`),
  pencil:icon(`
    <path d="M3 33L6 24 25 4Q26 3 27 3.5L32.5 9Q33 10 32 11L12.5 30Z" fill="#ddb84f"/>
    <path d="M6 24L9 24 10 27 12 27 12.5 30 3 33Z" fill="#f0c58a"/>
    <path d="M3 33L4.5 28.5 7.5 31.5Z" fill="#24241b"/>
    <path d="M10 24L24 9" stroke="#fff7df" stroke-width="1.4"/>
    <path d="M12 27L27 12M22.5 7L29.5 13.5" fill="none" stroke-width=".8"/>`),
  'bowl-small':bowl(`
    <path d="M10 18.5Q11 15 15 15.5Q17 13 20 15.5Q24 15 26 18.5Q18 21 10 18.5Z" fill="#ffcf5c"/>`),
  'bowl-regular':bowl(`
    <path d="M6 17Q7 13 11 13.5Q14 10.5 18 12Q22 10.5 25 13Q29 13 30 17Q28 20 18 20Q7 20 6 17Z" fill="#ffcf5c"/>
    <path d="M13 16L15 15M22 15L23 16" stroke-width=".9"/>`),
  'bowl-large':bowl(`
    <path d="M4.5 15Q5 10 9 9Q10 5 14 5Q17 1 22 5Q27 5 28 10Q31 10 31.5 15C31 22 5 22 4.5 15Z" fill="#ffcf5c"/>
    <path d="M10 14L12 13M16 9L18 8M23 12L25 13M18 15L19 16" stroke-width=".9"/>`),
  antenna:icon(antenna),
  offline:icon(`${antenna}
    <path d="M4 29L30 3Q31.5 1.5 33 3Q34.5 4.5 33 6L7 32Q5.5 33.5 4 32Q2.5 30.5 4 29Z" fill="#df8c42"/>`),
  retry:icon(`
    <path d="M26 10C18 1 3 11 9 23C13 31 25 30 28 21Q29 19 31.5 20Q34 21 32 25C26 38 6 36 3 22C-1 5 19 -4 30 7L33 3Q34 2 34 5L33 16Q33 17 31 16.5L21 14Q19 13 21 12Z" fill="#ddb84f"/>
    <path d="M5.5 15Q6.5 9 13 6" fill="none" stroke="#fff7df" stroke-width="1.5"/>`),
  question:icon(`
    <g transform="rotate(-11 18 19)">
      <path d="M6 13L13 6H23L30 13V31Q30 33 28 33H8Q6 33 6 31Z" fill="#f0d59e"/>
      <circle cx="18" cy="9.5" r="1.8" fill="#976b49" stroke-width=".8"/>
      <path d="M18 9.5C14 4 20 1 23 4Q26 7 30 4" fill="none" stroke-width="2.6"/>
      <path d="M18 9.5C14 4 20 1 23 4Q26 7 30 4" fill="none" stroke="#d7a56e" stroke-width="1.2"/>
      <path d="M13.5 18C13 12 23 12 22.5 17.5C22 21 17.5 20 17.5 23.5" fill="none" stroke-width="3"/>
      <path d="M17.5 28V28.3" stroke-width="3.5"/>
    </g>`),
  star:icon(`
    <path d="M16 4Q18 0 20 4L24 12 32 13Q36 13 33 16L26 22 27.5 30Q28 34 24 32L17.5 28 10 32Q6 34 7 30L9 21.5 3 15Q0 12 4 12L12 11Z" fill="#ffcf5c"/>
    <path d="M9 29L18 24 25 29 24 22 31 15 26 22 27 31.5 17.5 27.5Z" fill="#df8c42" stroke="none"/>
    <path d="M7 15L14 14 17 8" fill="none" stroke="#fff7df" stroke-width="2"/>`),
  check:ink('M4 17Q6 15 8 17L14 23Q22 12 29 6Q31 4 32.5 6Q34 7.5 32 10Q24 19 17 29Q14.5 32 12 29L4 21Q2 19 4 17Z'),
  arrow:ink(arrow),
  trash:icon(`
    <path d="M6 11L30 10 27 31Q18 35 9 31Z" fill="#647655"/>
    <path d="M11 16L12.5 27M18 16V29M25 15L23.5 27" fill="none" stroke="#9baa70" stroke-width="2"/>
    <g transform="rotate(-6 18 10)">
      <path d="M13 8V5Q13 3 16 3H21Q23 3 23 5V8H20V6H16V8Z" fill="#976b49"/>
      <path d="M4 12Q3 8 7 8Q17 6 29 8Q33 8 32 12Z" fill="#9baa70"/>
    </g>`),
  info:icon(`
    <path d="M2 7Q10 4 18 9Q26 5 34 7L35 30Q26 28 20 32H16Q10 28 1 30Z" fill="#976b49"/>
    <path d="M4 5Q11 3 18 8Q25 3 32 5L33 27Q26 26 18 30Q12 26 3 27Z" fill="#efeacf"/>
    <path d="M18 8V30M7 12L14 13M7 16L13 17M7 20L11 20.5" fill="none" stroke-width=".9"/>
    <path d="M25.5 11V11.3M23.5 16H25.5L25 22H27" fill="none" stroke-width="2.8"/>`),
  coin:icon(`
    <circle cx="18" cy="19" r="14.5" fill="#976b49"/>
    <circle cx="18" cy="17" r="14.5" fill="#ffcf5c"/>
    <circle cx="18" cy="17" r="10.5" fill="#ddb84f" stroke="#976b49" stroke-width="1.5"/>
    <path d="M7 12Q9 7 15 5M26 26L28 24" fill="none" stroke="#fff7df" stroke-width="1.7"/>`),
  plus:ink('M15.5 15Q15 10 15.5 6C16 2 20.5 2.5 21 6L20.7 15 30 15.5C34 16 33 20.5 30 21L20.5 20.5 20 30C19.5 34 15 33 15 30L15.3 20.5 6 21C2 21 2 16 6 15.5Z'),
  back:ink(arrow, true),
  compass:icon(`
    <circle cx="18" cy="4.5" r="3.5" fill="#ddb84f"/>
    <circle cx="18" cy="4.5" r="1.6" fill="#fff7df" stroke-width=".7"/>
    <circle cx="18" cy="20" r="14.5" fill="#ddb84f"/>
    <circle cx="18" cy="20" r="11.5" fill="#fff7df"/>
    <path d="M18 9V11M7 20H9M27 20H29M18 29V31" fill="none" stroke-width="1.4"/>
    <path d="M11 28L15 17 25 12 21 23Z" fill="#50665c"/>
    <path d="M15 17L25 12 21 23Z" fill="#cc6042"/>
    <circle cx="18" cy="20" r="1.7" fill="#ffcf5c" stroke-width=".8"/>`),
  footprints:icon(`
    <g transform="translate(3 14) rotate(-15 5 10)">${sole}</g>
    <g transform="translate(21 2) rotate(13 5 10)">${sole}</g>`),
  signpost:icon(`
    <path d="M15 33L16 2Q18 1 21 2L20 33Z" fill="#976b49"/>
    <path d="M6 6L28 5 34 10 28 15 6 16 7 12 5 11Z" fill="#d7a56e"/>
    <path d="M2 21L8 16 29 18 28 23 30 27 8 26Z" fill="#f0c58a"/>
    <path d="M10 9L14 8.5M22 12H27M9 23H14M22 21L26 21.5" fill="none" stroke="#976b49"/>
    <path d="M18 10V10.2M18 21.5V21.7" stroke-width="2.4"/>`),
  'campfire-out':icon(`
    <path d="M4 22Q3 16 9 14Q17 9 28 14Q34 17 32 24Q26 31 11 28Z" fill="#55574b"/>
    <path d="M4 20Q2 14 7 12L12 12 16 18ZM12 15Q11 8 18 9Q23 9 23 15ZM23 16Q23 10 29 12Q33 13 32 19Z" fill="#a5a18c"/>
    <path d="M6 22Q8 16 14 17Q18 13 23 16Q29 16 30 23Q18 28 6 22Z" fill="#dad6c5" stroke="none"/>
    <path d="M9 21L19 11 18 4 21 3 22.5 8 28 3 31 7 14 24Z" fill="#332f28"/>
    <path d="M14 20L20 14M26 9L28 7" stroke="#918f80" stroke-width="1.3"/>
    <path d="M3 18Q9 16 10 23L7 27Q-1 26 3 18ZM27 22Q27 16 33 18Q37 25 30 26Z" fill="#b9b6a0"/>
    <path d="M6 26Q7 21 13 22Q17 23 16 29Q8 31 6 26ZM23 28Q21 21 28 21Q33 24 30 28Z" fill="#918f80"/>
    <path d="M14 29Q14 23 19 24Q25 23 25 29Q22 33 14 29Z" fill="#c3bfad"/>`),
  close:ink('M7 7Q9 5 11 7L18 14Q22 9 25 6.5C28 4 31 7.5 29 10L22 18 29 25Q31 27.5 29 29Q27 31 25 29L18 22 10.5 29.5C8 32 4 28 7 25L14.5 18 7 11Q5 9 7 7Z'),
  'look-body':icon(`
    <path d="M16 24H20V31L26 32V34H10V32L16 31Z" fill="#976b49"/>
    <path d="M14 7V2Q18 1 22 2V7Z" fill="#d7a56e"/>
    <path d="M14 6H22Q28 7 30 11C23 16 28 21 29 25Q18 29 7 25C8 21 13 16 6 11Q8 7 14 6Z" fill="#f3cba5"/>
    <path d="M10 18Q18 20 26 18" fill="none" stroke="#976b49"/>
    <path d="M18 7V26" stroke="#976b49" stroke-dasharray="2 2"/>`),
  'look-face':icon(`
    <path d="M4 17C4 8 10 4 18 4Q32 4 32 17C36 16 36 23 31 23Q28 32 18 32Q8 32 5 23C0 23 0 16 4 17Z" fill="#f3cba5"/>
    <path d="M11 16V17M25 16V17" stroke-width="3"/>
    <path d="M13 22Q18 25.5 23 22" fill="none" stroke-width="1.8"/>`),
  'look-hair':icon(`
    <path d="M15 7Q9 3 13 3Q16 3 20 6Q18 0 22 3L23 7Q30 2 26 8Q29 9 34 16Q35 19 31 17Q35 29 30 26Q30 31 25 32Q27 27 26 20Q23 19 20 14Q17 19 13 19L14 16Q11 20 9 20Q8 27 11 32Q6 31 6 26Q1 30 4 18Q-1 19 3 15Q9 7 15 7Z" fill="#ddb84f"/>
    <path d="M6 18L8 15M29 20L30 23" stroke="#976b49" fill="none"/>`),
  'look-eyewear':icon(`
    <path d="M2 17L1 13M34 17L35 13M15 18Q18 14 21 18" fill="none" stroke-width="2.4"/>
    <g fill="#bdd6cd" stroke-width="2">
      <circle cx="9" cy="19" r="7"/><circle cx="27" cy="19" r="7"/>
    </g>
    <path d="M6 19L9 16M24 19L27 16" stroke="#fff7df" stroke-width="2"/>`),
  'look-hats':icon(`
    <path d="M2 22Q4 18 17 17Q32 16 34 22C38 31 -1 32 2 22Z" fill="#d7a56e"/>
    <path d="M8 20L10 10Q11 6 17 8Q19 9 23 7Q26 7 27 11L29 20Q19 25 8 20Z" fill="#f0d59e"/>
    <path d="M8 20L9 16Q19 19 28 16L29 20Q19 25 8 20Z" fill="#647655"/>`),
  'look-top':icon(`
    <path d="M12 4Q18 6 24 4L29 7 35 14 29 20 26 17 27 31Q19 33 9 31L10 17 7 20 1 14 7 7Z" fill="#a7b899"/>
    <path d="M12 4Q18 6 24 4L18 11Z" fill="#50665c"/>
    <path d="M12 4L18 11 12 13 9 6ZM24 4L18 11 24 13 27 6Z" fill="#efeacf"/>
    <path d="M18 11V31M10 17L10 14M26 17V14" fill="none" stroke-width=".8"/>`),
  'look-bottom':icon(`
    <path d="M8 3Q18 4 28 3L31 32 21 33 18 15 15 33 5 32Z" fill="#477b98"/>
    <path d="M8 3Q18 4 28 3L28.5 7Q18 8 7.5 7Z" fill="#826651"/>
    <path d="M15 3H21V8H15Z" fill="#ddb84f"/>
    <path d="M8 13Q12 13 13 8M23 8Q24 13 28 13M6 28L15 29M21 29L30 28" fill="none"/>`),
  'look-shoes':icon(`
    <path d="M5 9L20 8Q20 19 28 20Q33 21 33 28Q19 31 4 28Z" fill="#976b49"/>
    <path d="M4 6Q11 7 20 5Q22 7 21 11Q14 13 4 12Q2 9 4 6Z" fill="#d7a56e"/>
    <path d="M4 26Q16 28 33 26L34 30Q28 32 17 31L13 29 12 31H4Q2 31 4 26Z" fill="#55574b"/>
    <path d="M15 16L20 14M17 20L21.5 17M21 23L24.5 19.5" stroke="#f0d59e" stroke-width="1.8"/>
    <path d="M5 20Q10 19 12 26" fill="none"/>`),
};
