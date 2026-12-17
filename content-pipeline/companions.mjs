// Profiles face right in the catalogue. The camp mirrors the pet towards Chewy.
const ink='#24241b';
const eye=(x,y)=>'<ellipse class="eye" cx="'+x+'" cy="'+y+'" rx="1.35" ry="1.9" fill="'+ink+'" stroke="none"/>';
const svg=(w,h,art)=>`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" stroke="${ink}" stroke-width=".82" stroke-linecap="round" stroke-linejoin="round">
${art}
</svg>`;
export const companions = {
capybara:svg(93,69,`<g fill="#805338">
  <path d="M17 43Q27 47 31 55Q43 56 41 60Q39 63 25 61Q20 59 17 43ZM60 39L73 56Q83 63 69 62Q62 59 55 47"/>
  <path fill="#b67b4e" d="M8 51C-3 32 13 6 44 15L52 16Q60 12 62 9Q59 1 67 4L70 8Q76 2 77 10Q92 14 90 25Q90 35 76 32L70 32Q70 42 60 48L59 60Q67 65 59 66Q49 67 48 62L46 53Q26 55 16 48L14 56Q22 63 8 62Q4 62 8 51Z"/>
  <path fill="#976143" stroke="none" d="M6 36Q15 47 44 47L46 52Q29 55 16 47L13 56 8 57Q10 51 6 36"/>
  <path id="snout" d="M83 16Q93 18 89 30Q87 34 79 32Q77 19 83 16Z"/>
  <path d="M17 48Q15 45 16 41M53 17Q49 21 52 27M36 58L37 61M69 57L71 61M31 47Q34 49 39 48M43 42Q41 48 46 55M60 48L61 43M71 32Q61 31 60 26M65 10Q61 4 67 7M83 21L84 22M88 22L89 23M54 62L56 66M58 63L60 66M12 59L13 62" fill="none"/>
  ${eye(73,15)}
</g>`),
frog:svg(74,60,`<g fill="#9baa70">
  <path d="M48 31Q68 28 61 46L69 46Q77 48 66 49Q74 57 63 51Q61 58 59 51L41 50"/>
  <path d="M12 39Q15 23 33 14C34 4 44 1 48 8Q58 -2 62 12Q75 17 67 24L56 31Q53 43 49 50L18 51Z"/>
  <path fill="#f4dfbd" stroke="none" d="M34 48Q32 20 46 22Q60 26 68 20Q67 25 55 31Q52 43 48 49Z"/>
  <path id="leg" d="M21 49C-5 45 2 21 18 33Q28 39 25 48Q36 50 30 52Q34 59 26 54Q26 58 21 54L12 50Q3 48 4 40"/>
  <path d="M35 31Q28 38 38 55Q42 60 41 54Q50 60 45 54Q55 53 43 51Q39 38 40 36"/>
  <g fill="#f4dfbd"><ellipse cx="56" cy="11" rx="5" ry="6"/><ellipse cx="44" cy="14" rx="6" ry="7"/></g>
  ${eye(46,14)}${eye(58,11)}
  <path d="M54 19Q59 23 64 19M52 47Q53 50 56 51L61 48M52 47L52 53Q53 56 55 52M8 47Q9 51 14 53M41 54L40 52M12 44Q22 48 24 51" fill="none"/>
  <path d="M23 35Q25 32 27 34Q26 37 23 35M36 21Q39 18 41 20Q40 23 36 21M20 29Q24 20 28 24Q27 29 20 29M29 21Q31 15 34 18Q33 21 29 21M29 29Q30 25 33 26Q34 29 29 29" stroke="none" fill="#647655"/>
</g>`),
duckling:svg(56,75,`<g fill="#df8c42">
  <path d="M30 51L34 49L34 60Q51 61 40 65Q39 68 29 67L31 62ZM19 54L23 55L22 65Q39 66 29 70Q28 73 16 73Q13 72 18 66Z"/>
  <path fill="#edb951" d="M5 44Q16 35 24 34Q30 33 27 27Q17 21 24 11L28 6Q29 1 30 6Q38 -2 35 6Q45 6 45 18Q45 22 35 26Q45 39 35 53Q31 63 18 60Q6 58 4 49Q-1 37 5 44Z"/>
  <path fill="#f3dfb7" stroke="none" d="M31 24Q31 17 41 19L44 21 34 26Q44 42 34 53Q27 60 20 60Q33 45 31 37Z"/>
  <path id="wing" fill="#efbf60" d="M22 40Q15 42 6 49Q8 52 12 51Q10 55 16 54Q23 58 26 45"/>
  <path id="snout" d="M41 15Q45 18 53 18Q54 21 45 23Q35 24 41 15Z"/>
  <path d="M18 69L24 69M34 64L38 64M41 19Q45 21 51 19M27 28L30 29" fill="none"/>${eye(36,14)}
</g>`),
piglet:svg(83,67,`<g fill="#eaa092">
  <path d="M20 43Q20 62 28 58L30 42M50 43Q51 62 60 59L57 40"/>
  <path d="M10 27C1 29 1 19 6 19C13 19 9 26 6 24Q4 22 7 22" fill="none" stroke-width="2"/>
  <path fill="#efb7a5" d="M10 45Q1 14 38 17Q50 5 64 11Q74 15 75 27Q78 39 61 43L52 50 54 61Q45 67 42 60L39 51Q28 54 19 49L18 59Q9 62 10 45Z"/>
  <path fill="#df8b7c" stroke="none" d="M9 36Q8 26 18 23Q30 22 21 32Q17 40 9 36"/>
  <g id="ear"><path d="M44 20Q33 20 34 5Q47 5 49 13M61 10Q69 3 76 4Q77 17 70 17"/><path fill="#d57870" stroke="none" d="M38 9Q45 10 45 18Q39 17 38 9M66 10L74 6 71 15Z"/></g>
  <path id="snout" d="M68 26C78 19 84 33 75 36Q62 39 62 31Q62 27 68 26Z" fill="#dc8179"/>
  <path fill="none" d="M22 55L28 54M54 55L59 55M53 49Q56 47 57 44M70 29V32M76 28V31M58 36Q60 39 65 38M39 51L37 45M19 49L17 46M11 55L17 54M43 59L53 57M48 59L49 63"/>
  ${eye(57,25)}${eye(70,21)}
</g>`),
};
