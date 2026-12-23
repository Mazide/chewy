// The icons of the app: Chewy with a toast he has just bitten, in every look an icon can show.
// iOS only switches between icons that came with the app, so all of them are drawn beforehand:
//   chewy/chewy/AppIcon.icon     the main icon, Chewy as he comes, for Icon Composer
//   chewy/chewy/HomeIcons/*.png  every look at 120 and 180 pixels
//   chewy/Config/Info.plist      the names of all but the main one, CFBundleAlternateIcons
// chewy/chewy/HomeIcon.swift picks one of them by the same names.
//
//   node tools/export_home_icons.mjs
//
// Run from the repo with prototype dependencies, Playwright Chromium, rsvg-convert and Python with Pillow.
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const require = createRequire(join(root, 'prototype/package.json'));

// The head, the shirt and the fist are the hero of Storybook, taken apart in a browser: CustomChewy reads the
// master drawing with DOMParser and keeps its pieces to itself.
async function takeHeroApart() {
  const pieces = {
    name: 'pieces',
    setup(build) {
      build.onLoad({ filter: /CustomChewy\.jsx$/ }, ({ path }) =>
        ({ loader: 'jsx', contents: readFileSync(path, 'utf8') + '\nexport { FaceDetails, Hair, MasterPath };' }));
      build.onResolve({ filter: /\.svg\?raw$/ }, ({ path, resolveDir }) =>
        ({ path: resolve(resolveDir, path.replace('?raw', '')), namespace: 'raw' }));
      build.onLoad({ filter: /.*/, namespace: 'raw' }, ({ path }) => ({ loader: 'text', contents: readFileSync(path) }));
    },
  };
  const { outputFiles: [bundle] } = await require('esbuild').build({
    stdin: { resolveDir: join(root, 'prototype/src/core'), contents: `
      import { createElement } from 'react';
      import { renderToStaticMarkup } from 'react-dom/server';
      import { FaceDetails, Hair, MasterPath } from './CustomChewy.jsx';
      import { HatArtwork } from './HatArtwork.jsx';
      import { DEFAULT_HERO_APPEARANCE, HERO_OPTIONS, heroHeadwearOptions } from './hero-appearance.js';
      import { MirrorEyewear } from './MirrorEyewear.jsx';
      globalThis.hero = { FaceDetails, Hair, HatArtwork, MasterPath, MirrorEyewear, DEFAULT_HERO_APPEARANCE, HERO_OPTIONS,
        heroHeadwearOptions, draw: (component, props) => renderToStaticMarkup(createElement(component, props)) };` },
    nodePaths: [join(root, 'prototype/node_modules')], bundle: true, write: false, jsx: 'automatic',
    loader: { '.css': 'empty' }, plugins: [pieces], define: { 'process.env.NODE_ENV': '"production"' },
  });
  const browser = await require('playwright').chromium.launch();
  try {
    const page = await browser.newPage();
    await page.addScriptTag({ content: bundle.text });
    return await page.evaluate(() => {
      const { draw, HERO_OPTIONS: options, ...A } = globalThis.hero;
      const master = (...layers) => layers.map(layer =>
        draw(A.MasterPath, { layer, ...(/^(face-and-neck|right-hand)$/.test(layer) && { fill: 'SKIN' }) })).join('');
      const each = (ids, art) => Object.fromEntries(ids.map(id => [id, art(id)]));
      const ids = field => options[field].map(([id]) => id);
      return {
        defaults: A.DEFAULT_HERO_APPEARANCE,
        skins: Object.fromEntries(options.skin.map(([id, , color]) => [id, color])),
        hair: each(ids('hair'), style => ({ back: draw(A.Hair, { style, back: true }), front: draw(A.Hair, { style }) })),
        hats: each(A.heroHeadwearOptions(['hat-bucket', 'hat-trail']).map(([id]) => id).filter(Boolean),
          id => draw(A.HatArtwork, { id })),
        glasses: each(ids('eyewear').filter(id => id !== 'none'), style => draw(A.MirrorEyewear, { style })),
        moustache: draw(A.FaceDetails, { moustache: true }),
        face: master('face-and-neck'),
        sleeve: master('left-sleeve'),
        shirt: master('linen-shirt', 'shirt-side-and-hem'),
        fist: master('right-hand', 'right-fingers', 'right-knuckles'),
      };
    });
  } finally {
    await browser.close();
  }
}

const ink = '#24241b', linen = '#efeacf';
// An icon is seen at 60 points: its lines are a third bolder than the hero's own. Widths below are written as in
// the app; a group that is scaled says by how much, so that its lines stay as bold as the others.
const bold = (svg, scale = 1) => svg.replace(/stroke-width="([\d.]+)"/g,
  (_, width) => `stroke-width="${+(width * 1.35 / scale).toFixed(2)}"`);

// «Довольство» of ChewyFace.jsx in the middle of a meal: he licks his lips. As there, a moustache moves the mouth down.
const contentFace = (color, moustache) => `<g fill="none" stroke="${color}">
  ${[171, 334].map(x => `<ellipse cx="${x}" cy="246" rx="18" ry="8" fill="#dd785a" stroke="none" opacity=".62"/>`).join('')}
  ${[196, 310].map(x => bold(`<path stroke-width="5.5" transform="translate(${x} 219)" d="M-17 0C-5.67 -14.67 5.67 -14.67 17 0"/>`)).join('')}
  <g transform="translate(253 ${moustache ? 257 : 247})">${bold(`
    <path fill="#ef8a72" stroke-width="3" d="M6 12C7 29 33 27 28 1Q18 11 6 12Z"/>
    <path stroke-width="3.6" d="M-31 -1C-10.23 17.33 10.23 17.33 31 -1"/>`)}
  </g>
</g>`;

// A toast of whole grain with its corner bitten off, three slices of an avocado and a fried egg. 0 0 is the middle.
const crust = 'M19 -72C31 -73 36 -77 48 -74C70 -68 74 -48 62 -31C58 -22 62 10 64 44C66 62 58 69 44 69L-44 69C-58 69 -66 62 -64 44C-63 30 -62 14 -61 -2A14 14 0 0 0 -40 -18A15 15 0 0 0 -22 -38A15 15 0 0 0 -1 -55A14.5 14.5 0 0 0 19 -72Z';
const seeds = [[51, -56, 30], [57, -42, 80], [-51, 18, 80], [-49, 42, 60], [29, 53, -15]];
// A slice lies like a smile: the hollow of the stone above, the skin of the avocado below.
const slice = (x, y, turn, size) => {
  const to = depth => `M-46 -7C-43 -14 -36 -14 -31 -8C-20 2 20 2 31 -8C36 -14 43 -14 46 -7C42 ${depth} -42 ${depth} -46 -7Z`;
  return `<g transform="translate(${x} ${y}) rotate(${turn}) scale(${size})">
    <path fill="#4f8437" stroke="none" d="${to(43.8)}"/>
    <path fill="#a5cc4e" stroke="none" transform="translate(0 -1)" d="${to(35.8)}"/>
    <path fill="#eff1aa" stroke="none" transform="translate(0 -1.4)" d="${to(22.8)}"/>
    <path fill="none" stroke-width="${+(2.9 / size).toFixed(2)}" d="${to(43.8)}"/>
  </g>`;
};
const toast = bold(`<g stroke-width="3.8">
  <clipPath id="crust"><path d="${crust}"/></clipPath>
  <path fill="#b06f34" d="${crust}"/>
  <g clip-path="url(#crust)">
    <path fill="#e8c083" stroke="none" d="M2 -60C26 -60 36 -67 46 -64C62 -60 63 -46 53 -32C48 -22 52 8 54 40C55 55 50 59 40 59L-40 59C-50 59 -55 55 -54 42C-53 24 -52 0 -70 -10L-40 -80Z"/>
    ${seeds.map(([x, y, turn]) => `<ellipse cx="${x}" cy="${y}" rx="3.4" ry="1.9" transform="rotate(${turn} ${x} ${y})" fill="#a8713a" stroke="none"/>`).join('')}
    ${slice(20, 7, -46, .91)}${slice(7, -11, -43, 1.06)}${slice(-9, -28, -41, 1.12)}
  </g>
  <g transform="translate(-12 33) scale(.92)">
    <path fill="#fffaf0" stroke-width="3.48" d="M-36 3C-37 -16 -22 -28 -3 -27C10 -27 21 -31 31 -20C40 -9 35 5 34 12C32 25 19 31 6 29C-3 27 -12 32 -23 27C-32 23 -36 14 -36 3Z"/>
    <circle fill="#f5ac2f" stroke-width="3.26" cx="-2" cy="-1" r="16"/>
    <path fill="none" stroke="#fde3a0" stroke-width="3.26" d="M-9 -6Q-6 -11 0 -10"/>
  </g>
  <path fill="none" d="${crust}"/>
</g>`, 1.28);

/// The drawing for one look, without the ground behind it.
function draw(hero, { skin, hair, hat, glasses, moustache }) {
  // On a small icon the lines would sink in the deepest skin of the app.
  const color = skin === 'deep' ? '#664435' : hero.skins[skin];
  const [x, y, size] = hat ? [48, -8, 424] : [64, 17, 398];
  const down = moustache ? 6 : 0;
  // As in CustomChewy: the hat presses the hair, and the cap sits a little differently.
  const pressed = hat ? ' clip-path="url(#hat)"' : '';
  const worn = hat ? `<g transform="${hat === 'hat-cap' ? 'translate(7 4) scale(3.29 2.42)' : 'translate(25 -2) scale(3.24 2.42)'}">${hero.hats[hat]}</g>` : '';
  const body = `<g stroke="${ink}" ${bold('stroke-width="3.8"')} stroke-linecap="round" stroke-linejoin="round">
    ${bold(hero.sleeve + hero.shirt)}
    <g transform="translate(0 1) rotate(3 256 355)">
      <clipPath id="hat"><path d="M12 155Q76 164 118 132Q255 74 392 132Q437 160 500 159V394H12Z"/></clipPath>
      <g${pressed}>${bold(hero.hair[hair].back)}</g>${bold(hero.face)}<g${pressed}>${bold(hero.hair[hair].front)}</g>
      ${contentFace(skin === 'deep' ? '#16110c' : ink, moustache)}
      ${bold((moustache ? hero.moustache : '') + (glasses ? hero.glasses[glasses] : '') + worn)}
    </g>
    <g transform="translate(349 ${333 + down}) rotate(9) scale(1.28)">${toast}</g>
    <g transform="translate(422 ${389 + down}) rotate(32)">
      <g transform="scale(1.16 -1.16) translate(-384 -562)">${bold(hero.fist, 1.16)}</g>
      <path fill="${linen}" d="M30.6 -13.2Q90.7 4.4 146.1 27.4L116.3 93Q62.5 66.2 9.8 32.3Q24.7 11.6 30.6 -13.2Z"/>
    </g>
  </g>`;
  return { body: body.replaceAll('SKIN', color), box: [x, y, size, size].join(' ') };
}
const svg = ({ body, box }, ground = '') =>
  `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="${box}">${ground}${body}</svg>`;

const day = ['#FFB9A3', '#EE7A72'], night = ['#6B3140', '#321A2A'];
const dayGround = box => {
  const [x, y, size] = box.split(' ');
  return `<linearGradient id="day" x2="0" y2="1"><stop stop-color="${day[0]}"/><stop offset="1" stop-color="${day[1]}"/></linearGradient>
    <rect x="${x}" y="${y}" width="${size}" height="${size}" fill="url(#day)"/>`;
};

const hero = await takeHeroApart();
const looks = Object.keys(hero.skins).flatMap(skin => Object.keys(hero.hair).flatMap(hair =>
  [null, ...Object.keys(hero.hats)].flatMap(hat => [null, ...Object.keys(hero.glasses)].flatMap(glasses =>
    [false, true].map(moustache => ({ skin, hair, hat, glasses, moustache }))))));
const nameOf = ({ skin, hair, hat, glasses, moustache }) =>
  ['chewy', skin, hair, hat?.replace('hat-', ''), glasses, moustache && 'moustache'].filter(Boolean).join('-');
const isMain = look => nameOf(look) === ['chewy', hero.defaults.skin, hero.defaults.hair].join('-');

const work = mkdtempSync(join(tmpdir(), 'home-icons-'));
try {
  const drawings = join(work, 'svg'), folder = join(root, 'chewy/chewy/HomeIcons');
  mkdirSync(drawings);
  for (const look of looks) {
    const art = draw(hero, look);
    writeFileSync(join(drawings, nameOf(look) + '.svg'), svg(art, dayGround(art.box)));
  }
  rmSync(folder, { recursive: true, force: true });
  mkdirSync(folder);
  execFileSync('python3', [join(root, 'tools/export_home_icons.py'), drawings, folder], { stdio: 'inherit' });

  // The main icon has a darker ground for the dark Home Screen; the clear and the tinted ones are made by iOS.
  const icon = join(root, 'chewy/chewy/AppIcon.icon');
  rmSync(icon, { recursive: true, force: true });
  mkdirSync(join(icon, 'Assets'), { recursive: true });
  writeFileSync(join(work, 'main.svg'), svg(draw(hero, looks.find(isMain))));
  execFileSync('rsvg-convert', [join(work, 'main.svg'), '-o', join(icon, 'Assets/chewy.png')]);
  const gradient = colors => ({ 'linear-gradient': colors.map(color => 'extended-srgb:'
    + [1, 3, 5].map(i => (parseInt(color.slice(i, i + 2), 16) / 255).toFixed(5)).join(',') + ',1.00000') });
  writeFileSync(join(icon, 'icon.json'), JSON.stringify({
    'fill-specializations': [{ value: gradient(day) }, { appearance: 'dark', value: gradient(night) }],
    groups: [{
      layers: [{ glass: false, hidden: false, 'image-name': 'chewy.png', name: 'chewy' }],
      shadow: { kind: 'neutral', opacity: 0.3 }, translucency: { enabled: false, value: 0.5 },
    }],
    'supported-platforms': { squares: ['iOS'] },
  }, null, 2) + '\n');

  const plist = join(root, 'chewy/Config/Info.plist');
  const entries = looks.filter(look => !isMain(look)).map(nameOf).sort().map(name =>
    `\t\t\t<key>${name}</key><dict><key>CFBundleIconFiles</key><array><string>${name}</string></array></dict>`);
  writeFileSync(plist, readFileSync(plist, 'utf8')
    .replace(/\t<key>CFBundleIcons<\/key>\n\t<dict>[\s\S]*?\n\t<\/dict>\n/, '')
    .replace(/<\/dict>\n<\/plist>\n$/, `\t<key>CFBundleIcons</key>\n\t<dict>\n\t\t<key>CFBundleAlternateIcons</key>
\t\t<dict>\n${entries.join('\n')}\n\t\t</dict>\n\t</dict>\n</dict>\n</plist>\n`));
  console.log(`The main icon and ${entries.length} other looks.`);
} finally {
  rmSync(work, { recursive: true, force: true });
}
