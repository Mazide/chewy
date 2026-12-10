// Draft vector accessories share the original hero's thin outline and flat fills.
export function HatArtwork({ id }) {
  if (id === 'hat-beanie') return <g stroke="#565443" strokeWidth="2.2" strokeLinejoin="round" strokeLinecap="round">
    <path d="M24 55C22 38 29 22 44 14C58 6 77 7 92 12C108 18 118 33 116 55Z" fill="#ce8067" />
    <path d="M39 45Q36 26 51 15M58 40Q56 23 63 14M79 40Q83 23 77 14M97 44Q102 29 92 19" stroke="#a96353" strokeWidth="1.3" fill="none" />
    <path d="M24 43Q69 51 116 43Q122 43 121 50L118 63Q72 75 22 64L19 50Q18 44 24 43Z" fill="#e4a187" />
    <path d="M30 49L31 60M42 51L43 63M55 53L55 65M70 53V66M85 52L84 65M99 50L97 62M110 49L107 60" fill="none" stroke="#a96d58" strokeWidth="1.5" />
    <path d="M88 49L102 47L101 59L87 61Z" fill="#e9d7a4" strokeWidth="1.25" />
  </g>;
  if (id === 'hat-cap') return <g stroke="#565443" strokeWidth="2.2" strokeLinejoin="round" strokeLinecap="round">
    <path d="M21 55Q17 29 37 17Q52 7 73 10Q105 12 113 45L114 55Q69 68 21 55Z" fill="#819b84" />
    <path d="M39 17Q68 15 68 49M70 11Q93 20 96 45" fill="none" stroke="#5e7768" strokeWidth="1.5" />
    <path d="M24 47Q64 54 109 43L113 51Q74 65 23 56Z" fill="#657c69" />
    <path d="M66 53Q102 44 118 46Q133 47 138 55Q139 59 133 60Q110 57 83 67Q69 67 56 60Z" fill="#9db09a" />
    <path d="M77 62Q113 49 133 56" fill="none" stroke="#697f6f" strokeWidth="1.2" />
    <ellipse cx="62" cy="10" rx="6" ry="2.8" fill="#687e6d" />
  </g>;
  if (id === 'hat-bucket') return <g stroke="#565443" strokeWidth="2.2" strokeLinejoin="round" strokeLinecap="round">
    <path d="M28 49L37 17Q67 7 100 17L111 49Q72 63 28 49Z" fill="#9cb8af" />
    <path d="M34 37Q70 47 105 37L109 48Q70 59 30 48Z" fill="#c9d5bd" />
    <path d="M28 46Q67 59 111 46L131 62Q112 76 75 74Q38 75 9 64Z" fill="#b6cbbc" />
    <path d="M22 63Q72 80 119 62" fill="none" strokeWidth="1.2" />
    <path d="M42 23L39 34M95 22L99 34" fill="none" stroke="#748d80" strokeWidth="1.1" />
  </g>;
  if (id === 'hat-trail') return <g stroke="#565443" strokeWidth="2.2" strokeLinejoin="round" strokeLinecap="round">
    <path d="M30 49L37 16Q45 8 65 19Q83 4 101 15L111 49Z" fill="#c5ae78" />
    <path d="M35 36Q72 47 106 36L111 49Q70 61 30 49Z" fill="#6b8166" />
    <path d="M29 47Q67 61 110 47Q121 42 134 50L128 66Q102 79 72 73Q41 78 11 64L7 52Q19 44 29 47Z" fill="#d1bb88" />
    <path d="M16 60Q44 70 71 67Q103 73 124 61M48 21L45 32M89 20L95 32" fill="none" strokeWidth="1.2" />
    <path d="M103 36Q109 21 119 21Q119 31 107 41Z" fill="#92a57b" />
  </g>;
  return null;
}
