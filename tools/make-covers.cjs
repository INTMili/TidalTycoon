// Renders the store covers into launch/art. Usage: node tools/make-covers.cjs [out folder]   (needs Playwright)
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const root = path.join(__dirname, '..'), out = path.resolve(process.argv[2] || path.join(root, 'launch/art'));
const html = fs.readFileSync(path.join(root, 'web/index.html'), 'utf8');
const at = html.indexOf('<svg width="0"');
// Swimmers and floaters lose the ground shadow they have in the game's little scene.
const sprites = html.slice(at, html.indexOf('</svg>', at) + 6)
  .replace(/(<symbol id="s-(?:sub|reef|glow)"[^>]*>)<ellipse[^>]*\/>/g, '$1');
const SIZES = { landscape: [1920, 1080], portrait: [1080, 1920], tall: [800, 1200], square: [800, 800], itch: [1260, 1000] };
(async () => {
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  for (const [name, [w, h]] of Object.entries(SIZES)) {
    const page = await browser.newPage({ viewport: { width: w, height: h } });
    page.on('pageerror', e => { console.error(name, e.message); process.exitCode = 1; });
    await page.goto('file://' + path.join(__dirname, 'store/cover.html'));
    await page.evaluate(([s, n, W, H]) => { document.getElementById('defs').innerHTML = s; draw(n, W, H); return document.fonts.ready; }, [sprites, name, w, h]);
    const file = path.join(out, `cover-${name}-${w}x${h}.png`);
    await page.screenshot({ path: file });
    console.log(path.basename(file), (fs.statSync(file).size / 1024).toFixed(0) + ' KB');
    await page.close();
  }
  await browser.close();
})();
