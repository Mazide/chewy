// Clothing is drawn in the camp master's 506 × 1060 artboard. The same
// components are cropped in the mirror tiles and layered onto the hero.
const basalt = '#504653';
const lining = '#383342';
const ember = '#f07040';
const honey = '#ffcd68';
const leaf = '#7eae6c';
const reed = '#526f56';
const butter = '#efcf74';

function LavaSeam({ d }) {
  return <g fill="none" strokeLinejoin="round" strokeLinecap="round">
    <path d={d} stroke={lining} strokeWidth="12" />
    <path d={d} stroke={ember} strokeWidth="8" />
    <path d={d} stroke={honey} strokeWidth="2.5" />
  </g>;
}

// With arms of its own (CustomChewy's customArms), a coat leaves out the cuffs that the resting hands wear.
export function LavaJacket({ fitted, fabric, customArms }) {
  return <g>
    <path fill={basalt} d="M214 374Q225 407 247 438L249 580L202 587Q172 563 180 524Q194 490 188 460L170 421Q188 409 181 394Z M307 374Q295 409 267 438L265 580L312 587Q343 554 333 516Q322 481 331 456L351 419Q329 410 343 392Z" />
    <path fill={fabric} d="M210 378L228 388L249 439L224 424L209 430L194 402Z M306 378L290 388L266 439L292 423L305 429L319 399Z" />
    <path fill={lining} d={fitted
      ? 'M142 582Q261 604 378 582L382 605Q259 640 138 605Z'
      : 'M149 582Q261 603 373 582L374 612Q258 651 148 612Z'} />
    <path fill="none" stroke={honey} strokeWidth="3" d="M155 596Q258 617 367 596" />
    <LavaSeam d="M193 430L204 457L198 470L219 497L215 518L229 535M198 470L186 481 M322 449L309 467L315 482L292 510L300 530L282 554M315 482L327 490" />
    <path fill="none" stroke="#d1b7a1" strokeWidth="3" d="M243 451L241 574M274 451L273 574" />
    <path fill={honey} strokeWidth="2.6" d="M239 455L247 455L247 468L239 468Z" />
    {!customArms && <><path fill={basalt} d="M94 515Q112 528 129 535L113 569Q94 559 80 548Z M395 535Q413 527 428 515L442 545Q428 558 411 569Z" />
    <path fill="none" stroke={ember} strokeWidth="5" d="M93 544L103 535L111 540L120 535M405 541L414 536L421 542L431 533" /></>}
  </g>;
}

export function FrogRaincoat({ fitted, fabric, customArms }) {
  const sides = fitted
    ? 'M174 423Q177 447 184 464Q196 491 184 517Q163 570 135 636Q190 663 258 646Q330 664 386 637Q351 555 330 507Q320 478 340 449L350 423'
    : 'M174 423Q176 467 170 504Q160 563 140 637Q197 660 258 647Q326 663 381 637Q363 568 352 506Q346 464 350 423';
  return <g>
    <path fill={fabric} stroke="none" d={sides + 'Q357 393 309 373Q254 363 208 374Q166 384 174 423Z'} />
    <path fill="none" d={sides} />
    <path fill={leaf} d="M212 373Q185 376 162 397Q177 417 201 432L224 422L241 436L250 423Q224 398 212 373Z M307 373Q335 377 359 397Q347 416 318 432L294 422L275 436L264 424Q297 390 307 373Z" />
    <path fill="none" stroke={reed} strokeWidth="3.4" d="M177 398Q195 416 208 419M344 399Q330 414 317 420M258 448V642M149 629Q202 649 249 637M269 638Q317 648 372 629" />
    <g fill={butter} strokeWidth="2.7"><circle cx="258" cy="465" r="5.5" /><circle cx="258" cy="598" r="5.5" /></g>
    <path fill={leaf} d="M193 524Q193 500 209 495Q223 490 233 507Q256 499 280 507Q290 490 305 496Q322 500 321 525L318 555Q305 578 258 579Q211 578 197 556Z" />
    <g fill="#faf0cb" strokeWidth="2.6"><ellipse cx="214" cy="511" rx="10" ry="11" /><ellipse cx="301" cy="511" rx="10" ry="11" /></g>
    <g fill="#3d5246" stroke="none"><circle cx="216" cy="511" r="4.3" /><circle cx="299" cy="511" r="4.3" /></g>
    <path fill="none" stroke={reed} strokeWidth="4" d="M214 538Q258 562 301 537" />
    {!customArms && <><path fill={leaf} d="M97 518L129 535L112 569L82 550Z M395 535L426 518L439 548L411 569Z" />
    <g fill={butter} strokeWidth="2"><circle cx="105" cy="542" r="4" /><circle cx="418" cy="542" r="4" /></g></>}
  </g>;
}

function CargoPocket({ color }) {
  const bellows = 'M146 704L211 712L203 773L182 784L135 770Z';
  const flap = 'M144 700L212 709L207 731L176 740L140 725Z';
  return <g>
    <path fill={color} d={bellows} />
    <path fill="#423f36" fillOpacity=".24" stroke="none" d={bellows} />
    <path fill="none" strokeWidth="3" d="M152 729L147 764L180 773L183 738M164 731L161 759" />
    <path fill={color} d={flap} />
    <path fill="#fff1c6" fillOpacity=".35" stroke="none" d={flap} />
    <circle cx="176" cy="726" r="4.8" fill="#d9b771" strokeWidth="2.7" />
  </g>;
}

export function CargoTrousers({ color, lowShoe }) {
  const leftHem = lowShoe ? 'L176 958Q152 969 119 959' : 'L185 893Q157 903 128 896';
  const rightHem = lowShoe ? 'L399 959Q370 968 342 957' : 'L390 896Q359 903 333 893';
  return <g>
    <path fill={color} d={`M164 585Q259 596 354 585Q366 612 351 650Q362 684 370 725L367 751L389 816L384 830${rightHem}L311 833L298 814L278 693Q256 701 233 693L215 812L203 833${leftHem}L137 835L130 819L149 751L142 733L165 649Q153 620 164 585Z`} />
    <path fill="none" strokeWidth="3.3" d="M161 605Q260 615 356 605M192 612Q187 641 164 646M323 612Q330 642 351 646M254 611L254 654Q263 650 265 636M147 814L177 823M374 815L344 824" />
    <g fill="#eedeb3" fillOpacity=".4">
      <path d="M188 588L199 589L196 612L185 611Z M317 589L329 588L332 611L320 612Z" />
    </g>
    <CargoPocket color={color} /><g transform="translate(519 0) scale(-1 1)"><CargoPocket color={color} /></g>
    <path fill="none" strokeWidth="3.5" d={lowShoe
      ? 'M121 947Q144 956 177 945M341 945Q374 956 397 947'
      : 'M130 884Q157 893 186 881M333 881Q365 891 390 884'} />
  </g>;
}

export function LavaJoggers({ color, lowShoe }) {
  const leftHem = lowShoe ? 'L169 947L166 964Q143 969 124 963L124 947' : 'L181 881L178 900Q153 904 134 898L136 881';
  const rightHem = lowShoe ? 'L395 947L395 963Q376 969 353 964L350 947' : 'L383 881L385 898Q366 905 341 900L338 881';
  return <g>
    <path fill={color} d={`M166 584Q258 596 354 584Q366 614 352 657Q377 741 379 791${rightHem}L314 811Q298 764 289 701Q256 711 228 700Q220 759 201 812${leftHem}L141 790Q143 723 168 656Q155 621 166 584Z`} />
    <path fill={basalt} d="M163 587Q258 599 357 587L355 607Q257 617 163 607Z" />
    <path fill="none" stroke={honey} strokeWidth="4" d="M249 604Q236 621 238 640M254 605Q262 618 257 630" />
    <path fill={basalt} d="M172 654Q183 681 198 691L183 744L174 756L173 789L153 861L137 870Q139 746 172 654Z M343 657Q335 679 315 691L332 747L344 760L342 787L369 865L382 875Q380 747 343 657Z" />
    <LavaSeam d="M167 695L176 717L160 749L166 761L154 794M160 749L150 755 M346 697L338 714L354 748L348 764L364 795M354 748L365 753" />
    <path fill="none" stroke={lining} strokeWidth="4" d={lowShoe
      ? 'M126 944Q148 953 168 945M351 945Q373 953 394 945'
      : 'M136 880Q159 888 180 881M339 881Q360 888 383 881'} />
  </g>;
}

export function LavaHighTop() {
  return <g>
    <path fill={basalt} d="M126 893Q150 901 177 886Q190 882 189 899L182 961L187 988Q151 1010 87 1018Q69 1017 64 1004Q63 990 85 979L111 957L116 907Q116 897 126 893Z" />
    <path fill="#786270" d="M120 894Q144 900 177 885Q191 881 190 896L187 910Q157 926 114 916L116 903Z" />
    <path fill={lining} d="M141 921L167 918L162 966L134 981L120 968Z" />
    <path fill="none" stroke={honey} strokeWidth="5" d="M135 927L161 933L131 942L157 947L127 955" />
    <path fill={ember} stroke={lining} strokeWidth="2.8" d="M71 996Q76 981 94 978Q87 985 92 985Q106 974 112 960Q117 972 111 982Q127 978 133 965Q141 980 127 988Q103 1000 71 996Z" />
    <path fill="none" stroke={honey} strokeWidth="3.6" d="M88 993Q105 989 109 980M171 955L175 946L173 938L181 926" />
    <path fill={ember} d="M64 997Q96 1004 176 973L187 974L187 993Q141 1015 87 1021Q66 1021 64 1012Z" />
    <path fill="none" stroke={honey} strokeWidth="3.8" d="M74 1008Q118 1010 179 984" />
  </g>;
}

export function FrogWellie() {
  return <g>
    <path fill={leaf} d="M120 871Q145 862 190 870Q188 907 179 948L183 985Q158 1004 105 1015Q65 1024 57 1010Q52 998 62 984Q67 973 84 965L109 954Q114 909 120 871Z" />
    <path fill={butter} d="M117 865Q150 859 194 867L191 882Q152 876 116 883Z" />
    <path fill="none" stroke="#c7df8e" strokeWidth="5" d="M131 897L126 939" />
    <path fill={leaf} d="M66 982Q58 968 65 957Q74 944 84 954L93 966Q99 963 106 963Q103 946 115 941Q130 937 134 952Q136 958 131 972" />
    <g fill="#f6ecc9" strokeWidth="2.5"><ellipse cx="75" cy="962" rx="7" ry="8" /><ellipse cx="120" cy="952" rx="7" ry="8" /></g>
    <g fill="#3d5246" stroke="none"><circle cx="73" cy="961" r="3.5" /><circle cx="118" cy="952" r="3.5" /></g>
    <path fill="none" stroke={reed} strokeWidth="3.7" d="M68 982Q89 998 122 973" />
    <path fill={reed} d="M55 1000Q57 1011 83 1010Q136 1007 182 979L184 991Q150 1014 86 1020Q54 1022 55 1008Z" />
  </g>;
}

export function BunnySlipper() {
  return <g>
    <path fill="#e6b5ab" d="M124 955Q131 941 145 950Q159 959 176 948Q185 951 183 970L184 988Q145 1013 85 1019Q61 1020 56 1005Q52 986 76 975Q99 965 124 955Z" />
    <path fill="#f6e2ca" d="M122 957Q126 946 135 949Q142 944 149 951Q161 949 166 954Q175 944 181 949Q189 953 185 964Q179 972 173 969Q161 979 151 973Q141 978 133 970Q120 971 122 957Z" />
    <path fill="#edd5bf" d="M97 981Q78 975 68 945Q64 930 72 927Q87 922 102 958Q99 935 110 922Q120 910 126 920Q132 938 119 971L113 983Z" />
    <path fill="none" stroke="#d9938d" strokeWidth="5" d="M75 937Q85 947 93 966M118 927Q119 940 111 959" />
    <path fill="#f6e2ca" d="M57 998Q53 985 70 972Q93 957 111 970Q127 979 124 995Q108 1008 78 1010Q61 1011 57 998Z" />
    <g stroke="none" fill="#4b403c"><ellipse cx="72" cy="986" rx="3.5" ry="4.3"/><ellipse cx="99" cy="980" rx="3.5" ry="4.3"/></g>
    <path fill="#c47d7c" stroke="#865b58" strokeWidth="2" d="M81 989Q85 986 90 986L86 993Z" />
    <path fill="none" strokeWidth="2.4" d="M86 993Q85 998 80 998M86 993Q90 998 94 994" />
    <path fill="#b1887b" d="M56 1001Q70 1012 100 1005Q149 997 183 978L185 990Q154 1010 89 1020Q61 1024 54 1009Z" />
    <path fill="#f6e2ca" d="M175 968Q170 961 175 956Q174 948 182 946Q188 940 195 945Q203 947 202 953Q209 960 202 965Q198 974 191 971Q180 978 175 968Z" />
  </g>;
}
