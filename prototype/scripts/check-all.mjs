// Every browser check at once, on a fresh build of the Storybook that belongs to this run alone.
// node scripts/check-all.mjs [--jobs=4] [name…], for example: node scripts/check-all.mjs --jobs=2 backpack finished
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { copyFile, mkdtemp, readdir, readFile, rm, stat } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const prototype = fileURLToPath(new URL('..', import.meta.url));
const jobs = Number(process.argv.find(value => value.startsWith('--jobs='))?.slice(7) ?? 4);
const wanted = process.argv.slice(2).filter(value => !value.startsWith('--'));
// The live frames come from a server that lets in the Storybook on port 6006 only: see the README of hero-locomotion.
const apart = ['check-rive-motion'];
const limit = 240_000;

const run = (command, args) => new Promise(resolve => {
  const child = spawn(command, args, { cwd: prototype });
  let output = '';
  for (const stream of [child.stdout, child.stderr]) stream.on('data', data => { output += data; });
  const timer = setTimeout(() => { output += `\nStopped after ${limit / 1000} s.`; child.kill(); }, limit);
  child.once('error', error => { output += error.message; });
  child.once('close', code => { clearTimeout(timer); resolve({ code: code ?? 1, output }); });
});

const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp', '.gif': 'image/gif', '.mp4': 'video/mp4', '.woff2': 'font/woff2', '.wasm': 'application/wasm',
  '.webmanifest': 'application/manifest+json' };
const serve = root => new Promise(resolve => {
  const server = createServer(async (request, response) => {
    try {
      const name = path.normalize(decodeURIComponent(new URL(request.url, 'http://localhost').pathname));
      let file = path.join(root, name);
      if ((await stat(file)).isDirectory()) file = path.join(file, 'index.html');
      const body = await readFile(file), type = types[path.extname(file)] ?? 'application/octet-stream';
      // A video is asked for in parts.
      const [, from, to] = /^bytes=(\d+)-(\d*)$/.exec(request.headers.range ?? '') ?? [];
      const start = Number(from ?? 0), end = to ? Math.min(Number(to), body.length - 1) : body.length - 1;
      response.writeHead(from === undefined ? 200 : 206, { 'Content-Type': type, 'Accept-Ranges': 'bytes', 'Content-Length': end - start + 1,
        ...(from === undefined ? {} : { 'Content-Range': `bytes ${start}-${end}/${body.length}` }) });
      response.end(body.subarray(start, end + 1));
    } catch { response.writeHead(404); response.end('Not found'); }
  }).listen(0, '127.0.0.1', () => resolve(server));
});

const names = (await readdir(path.join(prototype, 'scripts'))).filter(file => /^check-.*\.mjs$/.test(file)).map(file => file.slice(0, -4))
  .filter(name => name !== 'check-all' && (wanted.length ? wanted.some(part => name.includes(part)) : !apart.includes(name)));
const site = await mkdtemp(path.join(tmpdir(), 'chewy-storybook-'));
let server;
try {
  const build = await run('npx', ['storybook', 'build', '-o', site, '--quiet', '--disable-telemetry']);
  if (build.code) throw new Error(build.output.slice(-2000));
  // Storybook leaves the page of this folder out of a build.
  await copyFile(path.join(prototype, '../content-pipeline/rive/hero-actions/preview/index.html'), path.join(site, 'hero-actions/index.html'));
  server = await serve(site);
  const origin = `http://127.0.0.1:${server.address().port}`;
  const queue = [...names], failed = [];
  await Promise.all(Array.from({ length: jobs }, async () => {
    for (let name; (name = queue.shift());) {
      const started = Date.now();
      const { code, output } = await run(process.execPath, [`scripts/${name}.mjs`, name === 'check-mobile' ? origin + '/mobile.html' : origin]);
      console.log(`${code ? 'FAIL' : 'ok  '} ${name} ${Math.round((Date.now() - started) / 1000)} s`);
      if (code) { failed.push(name); console.log(output.trim().split('\n').slice(0, 14).map(line => '     ' + line).join('\n')); }
    }
  }));
  console.log(`${names.length - failed.length} of ${names.length} passed${wanted.length ? '' : `, not run: ${apart.join(', ')}`}`);
  process.exitCode = failed.length || !names.length ? 1 : 0;
} finally {
  server?.close(); server?.closeAllConnections();
  await rm(site, { recursive: true, force: true });
}
