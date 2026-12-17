const icon = body => '<svg xmlns="http://www.w3.org/2000/svg" width="36" height="36" viewBox="0 0 36 36" stroke="#24241b" stroke-width="1.05" stroke-linecap="round" stroke-linejoin="round">'+body+'</svg>';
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
};
