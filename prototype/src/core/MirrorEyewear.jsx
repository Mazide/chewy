// The frames and their thumbnails share the camp drawing's eye anchors.
function WireFrame({ color }) {
  return <path fill="none" stroke={color} strokeWidth="4"
    d="M143 201L171 212M224 212Q253 201 283 212M336 212L363 201" />;
}

function RoundLens({ x }) {
  return <g transform={`translate(${x} 214)`}>
    <ellipse rx="34" ry="23" fill="#cce9e2" fillOpacity=".24" stroke="#344640" strokeWidth="4.6" />
    <path fill="none" stroke="#f4e5be" strokeWidth="2" d="M-30 -5Q-25 -16 -13 -18" />
  </g>;
}

function BrowLens({ x, reverse }) {
  return <g transform={`translate(${x} 214) scale(${reverse ? -1 : 1} 1)`}>
    <path d="M-37 -11Q-7 -17 36 -8L32 8Q27 21 -2 21Q-25 21 -32 9Z"
      fill="#d2e0d5" fillOpacity=".23" stroke="#79634d" strokeWidth="3.4" />
    <path d="M-39 -14Q-9 -23 36 -12L35 -4Q5 -12 -31 -5L-31 2L-36 1Z"
      fill="#553f36" stroke="#362e28" strokeWidth="2" />
    <circle cx="-31" cy="-10" r="2" stroke="none" fill="#edcd8b" />
  </g>;
}

function Monocle() {
  return <g>
    <path d="M338 220C354 228 342 244 358 254S371 270 364 279"
      fill="none" stroke="#5f4530" strokeWidth="5" />
    <path d="M338 220C354 228 342 244 358 254S371 270 364 279"
      fill="none" stroke="#e6bb66" strokeWidth="2.8" strokeDasharray="4 2" />
    <ellipse cx="310" cy="213" rx="31" ry="26" fill="#dbe9dd" fillOpacity=".24"
      stroke="#60482b" strokeWidth="7" />
    <ellipse cx="310" cy="213" rx="31" ry="26" fill="none" stroke="#e2bb65" strokeWidth="3.8" />
    <path d="M288 209Q290 201 299 198" fill="none" stroke="#fff5ce" strokeWidth="2.6" />
    <circle cx="340" cy="220" r="3" fill="#f6d787" stroke="#60482b" strokeWidth="1.7" />
  </g>;
}

function Loupe() {
  return <g>
    <path d="M145 204Q154 202 170 211" fill="none" stroke="#544b3d" strokeWidth="7" />
    <ellipse cx="199" cy="214" rx="31" ry="22" fill="#afc8c3" fillOpacity=".58"
      stroke="#514539" strokeWidth="8" />
    <ellipse cx="199" cy="214" rx="31" ry="22" fill="none" stroke="#c8a466" strokeWidth="4" />
    <path d="M174 206L160 191L154 184" fill="none" stroke="#604c38" strokeWidth="7" />
    <ellipse cx="161" cy="188" rx="15" ry="12" transform="rotate(-26 161 188)"
      fill="#cbd8bf" fillOpacity=".78" stroke="#6e5c41" strokeWidth="4.5" />
    <path d="M153 189L161 183M181 212Q184 205 192 202" fill="none" stroke="#fff0c1" strokeWidth="2.8" />
    <circle cx="176" cy="201" r="4.5" fill="#e5c07c" stroke="#5f4a32" strokeWidth="1.8" />
  </g>;
}

function StarLens({ x }) {
  return <g transform={`translate(${x} 211)`}>
    <path fill="#f5ba50" stroke="#77483c" strokeWidth="3" fillRule="evenodd"
      d="M0 -28L11 -12L36 -12L24 6L27 25L3 16L-18 27L-21 8L-36 -6L-13 -13Z
        M0 -16L7 -5L22 -5L14 5L16 14L3 8L-11 16L-13 5L-22 -3L-7 -7Z" />
    <path d="M-26 -7L-13 -10L-2 -21" fill="none" stroke="#fff0ac" strokeWidth="2" />
  </g>;
}

function SpiralLens({ x }) {
  return <g transform={`translate(${x} 214)`}>
    <ellipse rx="34" ry="23" fill="#d0eada" fillOpacity=".85" stroke="#476b65" strokeWidth="5" />
    <path d="M-28 9C-38 -8 -16 -26 8 -17C31 -12 30 8 13 14C-4 22 -23 11 -17 -1C-12 -12 10 -13 14 -3C19 6 5 11 -2 6C-7 2 -3 -2 2 -1"
      fill="none" stroke="#668b7c" strokeWidth="4.5" />
  </g>;
}

function EmberLens({ x, reverse }) {
  return <g transform={`translate(${x} 214) scale(${reverse ? -1 : 1} 1)`}>
    <path d="M-40 -16Q-6 -17 36 -9L29 9Q23 21 -7 21Q-28 20 -33 8Z"
      fill="#5b3645" stroke="#442e31" strokeWidth="4.5" />
    <path d="M-31 3L-22 4L-15 -3L-7 2L2 -8L6 -6L-6 9L-15 4L-20 10L-27 11Z"
      fill="#e37b43" stroke="none" />
    <path d="M-23 7L-16 1L-9 4M-7 3L-2 -3" fill="none" stroke="#ffd274" strokeWidth="2" />
    <path d="M-33 -11Q-9 -13 29 -6" fill="none" stroke="#f3a35b" strokeWidth="2.4" />
  </g>;
}

export function MirrorEyewear({ style }) {
  switch (style) {
    case 'round':
      return <g><WireFrame color="#526052" /><RoundLens x={199} /><RoundLens x={309} /></g>;
    case 'browline':
      return <g><WireFrame color="#83694c" /><BrowLens x={199} /><BrowLens x={309} reverse /></g>;
    case 'monocle':
      return <Monocle />;
    case 'loupe':
      return <Loupe />;
    case 'star':
      return <g><WireFrame color="#aa6655" /><StarLens x={199} /><StarLens x={309} /></g>;
    case 'spiral':
      return <g><WireFrame color="#476b65" /><SpiralLens x={199} /><SpiralLens x={309} /></g>;
    case 'ember':
      return <g><WireFrame color="#824438" /><EmberLens x={199} /><EmberLens x={309} reverse /></g>;
    default:
      return null;
  }
}
