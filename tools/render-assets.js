// Renders the SVG art in web/index.html into PNGs for the Xcode asset catalog.
// Usage: node tools/render-assets.js   (needs Playwright with Chromium)
// Then run: python3 tools/flatten-icon.py   (App Store icons must not have transparency)
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const root = path.resolve(__dirname, '..');
const html = fs.readFileSync(path.join(root, 'web/index.html'), 'utf8');
const assets = path.join(root, 'TidalTycoon/Assets.xcassets');

// The hidden <svg> that holds every <symbol>.
const defsStart = html.indexOf('<svg width="0"');
const defs = html.slice(defsStart, html.indexOf('</svg>', defsStart) + 6);

// Scene background layers: everything before the first swimming fish.
const sceneStart = html.indexOf('<rect width="360" height="240"');
const backdrop = html.slice(sceneStart, html.indexOf('<g class="swim"', sceneStart));

const info = { author: 'xcode', version: 1 };
function writeImageSet(name, file) {
  const dir = path.join(assets, `${name}.imageset`);
  fs.mkdirSync(dir, { recursive: true });
  fs.renameSync(file, path.join(dir, `${name}.png`));
  fs.writeFileSync(path.join(dir, 'Contents.json'),
    JSON.stringify({ images: [{ filename: `${name}.png`, idiom: 'universal' }], info }, null, 2) + '\n');
}

const page = (body, w, h) => `<!DOCTYPE html><html><head><style>html,body{margin:0;background:transparent}svg{display:block}</style></head>
<body>${defs}<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${body}</svg></body></html>`;

(async () => {
  fs.mkdirSync(assets, { recursive: true });
  const browser = await chromium.launch();
  const tab = await browser.newPage({ deviceScaleFactor: 1 });
  const tmp = path.join(root, 'tools', '.render.png');

  async function shot(body, w, h, scale, transparent) {
    await tab.setViewportSize({ width: w * scale, height: h * scale });
    await tab.setContent(page(`<g transform="scale(${scale})">${body}</g>`, w * scale, h * scale));
    await tab.screenshot({ path: tmp, omitBackground: transparent, clip: { x: 0, y: 0, width: w * scale, height: h * scale } });
    return tmp;
  }

  const sprites = ['shell', 'kelp', 'pearl', 'reef', 'sub', 'lab', 'glow', 'city', 'moon'];
  for (const id of sprites) {
    writeImageSet(`Sprite-${id}`, await shot(`<use href="#s-${id}" width="64" height="64"/>`, 64, 64, 8, true));
  }
  writeImageSet('Coin', await shot('<use href="#s-coin" width="64" height="64"/>', 64, 64, 4, true));
  writeImageSet('SceneBackdrop', await shot(backdrop, 360, 240, 6, false));

  // App icon: the pearl oyster on the sea floor.
  const icon = `
    <defs>
      <linearGradient id="iw" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#22b5c4"/><stop offset=".6" stop-color="#0b6d85"/><stop offset="1" stop-color="#05384d"/></linearGradient>
    </defs>
    <rect width="1024" height="1024" fill="url(#iw)"/>
    <g fill="#fff" opacity=".09"><path d="M120 0h120L40 1024H-80z"/><path d="M470 0h70L380 1024H280z"/><path d="M760 0h130l-40 1024H660z"/></g>
    <path d="M0 640c120-70 260-80 380-30 130-60 300-70 440-10 80-30 150-30 204-10V1024H0z" fill="#0a5269"/>
    <path d="M0 800c180-70 420-80 600-40 160-40 300-30 424 10V1024H0z" fill="url(#sand)"/>
    <use href="#s-pearl" x="152" y="190" width="720" height="720"/>
    <g fill="none" stroke="#d8fbff" stroke-width="10" opacity=".6">
      <circle cx="790" cy="250" r="26"/><circle cx="850" cy="160" r="16"/><circle cx="210" cy="330" r="20"/>
    </g>`;
  fs.renameSync(await shot(icon, 1024, 1024, 1, false), path.join(root, 'tools', 'AppIcon-render.png'));

  await browser.close();
  console.log('Rendered', sprites.length + 3, 'images into', assets);
})();
