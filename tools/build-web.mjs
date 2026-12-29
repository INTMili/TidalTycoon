// Packages the web game for game sites. Usage: node tools/build-web.mjs   (needs the "zip" command)
//   dist/ads    -> dist/tidal-tycoon-ads.zip     Playgama, CrazyGames and the sites Playgama Bridge supports
//   dist/plain  -> dist/tidal-tycoon-plain.zip   itch.io or any web host: no ads, nothing loaded from outside
import { cpSync, mkdirSync, readFileSync, rmSync, writeFileSync, existsSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const web = join(root, 'web'), dist = join(root, 'dist');
const source = readFileSync(join(web, 'index.html'), 'utf8');

function swap(html, pattern, to) {
  if (!pattern.test(html)) throw new Error(`web/index.html changed: ${pattern} not found`);
  return html.replace(pattern, to);
}
// Shared by both: fonts and sounds travel with the game instead of coming from Google or the app folder.
let page = swap(source, /<link rel="preconnect"[^]*?rel="stylesheet">/, '<link href="fonts/fonts.css" rel="stylesheet">');
page = swap(page, /<html lang="en">/, '<html lang="en" data-sounds="sounds/">');
page = swap(page, /<meta name="claude:search" content="[^"]*">/,
  '$&\n<meta name="description" content="An idle tycoon game under the sea. Start with one shell and grow it into a sunken city.">');

function build(name, html, extra) {
  const dir = join(dist, name);
  mkdirSync(dir, { recursive: true });
  writeFileSync(join(dir, 'index.html'), html);
  for (const folder of ['fonts', 'lang']) cpSync(join(web, folder), join(dir, folder), { recursive: true });
  cpSync(join(root, 'TidalTycoon/Sounds'), join(dir, 'sounds'), { recursive: true });
  for (const [from, to] of extra) cpSync(join(web, from), join(dir, to));
  const zip = join(dist, `tidal-tycoon-${name}.zip`);
  execFileSync('zip', ['-qrX', zip, '.'], { cwd: dir });
  console.log(`dist/tidal-tycoon-${name}.zip  ${(readFileSync(zip).length / 1024).toFixed(0)} KB`);
}

// A language that misses a sentence stops the build instead of reaching players
execFileSync(process.execPath, [join(root, 'tools/check-lang.mjs')], { stdio: ['ignore', 'ignore', 'inherit'] });
if (existsSync(dist)) rmSync(dist, { recursive: true });
build('plain', page, []);
build('ads', swap(page, /<\/title>/, '</title>\n<script src="playgama-bridge.js"></script>\n<script src="platform.js"></script>'), [
  ['vendor/playgama-bridge.js', 'playgama-bridge.js'],
  ['vendor/playgama-bridge-LICENSE.txt', 'playgama-bridge-LICENSE.txt'],
  ['platform-playgama.js', 'platform.js'],
  ['playgama-bridge-config.json', 'playgama-bridge-config.json'],
]);
