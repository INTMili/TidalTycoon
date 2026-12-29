// Store screenshots and preview videos, taken from the real game. Needs Playwright and ffmpeg.
// Usage: node tools/build-web.mjs && node tools/make-covers.cjs && node tools/make-media.cjs [shots|video-wide|video-tall]
// The clock and the animations are stepped by hand, so the video is smooth on any machine.
const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const http = require('http'), fs = require('fs'), path = require('path'), os = require('os');
const root = path.join(__dirname, '..'), dist = path.join(root, 'dist/plain'), out = path.join(root, 'launch');
const TYPES = { html: 'text/html', css: 'text/css', wav: 'audio/wav', woff2: 'font/woff2' };
const server = http.createServer((q, r) => {
  const f = path.join(dist, decodeURIComponent(q.url.split('?')[0]).replace(/\/$/, '/index.html'));
  if (!f.startsWith(dist) || !fs.existsSync(f)) { r.writeHead(404); return r.end(); }
  r.writeHead(200, { 'content-type': TYPES[f.split('.').pop()] || 'text/plain' }); fs.createReadStream(f).pipe(r);
});
const NOW = Date.UTC(2027, 0, 5, 12), off = n => Array(8).fill(false).fill(true, 0, n);
const save = over => ({ v: 1, cash: 0, run: 0, life: 0, stones: 0, owned: [1, 0, 0, 0, 0, 0, 0, 0], mgr: off(0), upg: [], prog: Array(8).fill(0), on: off(0),
  surge: 0, cool: 0, ach: [], surges: 0, tides: 0, chestAt: NOW, streak: 1, mute: true, met: 7, taps: 3, mode: '1', tab: 'biz', saved: NOW, ...over });
const ALL = ['shells-100', 'first-manager', 'earn-1m', 'earn-1b', 'open-all', 'full-crew', 'first-surge', 'first-tide'];
const UP1 = ['shell1', 'kelp1', 'pearl1', 'reef1', 'sub1'], UP2 = [...UP1, 'lab1', 'glow1', 'shell2', 'kelp2', 'pearl2', 'all1', 'reef2'];
const MID = { cash: 3.42e6, run: 2.1e7, life: 2.1e7, owned: [104, 58, 41, 27, 12, 0, 0, 0], mgr: off(4), prog: [.4, 1.7, 3.1, 9, 21, 0, 0, 0], on: [false, false, false, false, true, false, false, false],
  upg: UP1.slice(0, 3), ach: ALL.slice(0, 3) };
const LATE = { cash: 6.4e11, run: 7.7e12, life: 5.2e13, stones: 62, owned: [262, 184, 153, 126, 104, 71, 43, 14], mgr: off(8), prog: [.3, 1.2, 4, 8, 22, 61, 98, 300], on: off(0), upg: UP2,
  ach: ALL, tides: 2, surges: 5, surge: 412, cool: 14000, fish: 9, gifts: { crew: 1, fish: 1, love2: 1 } };

// ---- one page of the game, with time under our control ----
async function game(browser, state, w, h, scale, touch) {
  const ctx = await browser.newContext({ viewport: { width: w, height: h }, deviceScaleFactor: scale, hasTouch: !!touch, isMobile: !!touch });
  const page = await ctx.newPage(); page.on('pageerror', e => { console.error(e); process.exitCode = 1; });
  await page.addInitScript(([k, v]) => localStorage.setItem(k, v), ['tidal-tycoon-v1', JSON.stringify(save(state))]);
  await page.clock.install({ time: NOW });
  await page.goto(`http://127.0.0.1:${server.address().port}/`);
  await page.evaluate(() => {
    const seen = new WeakMap();
    window.__step = ms => { for (const a of document.getAnimations()) { const t = (seen.get(a) ?? 0) + ms; seen.set(a, t); a.pause(); a.currentTime = t; } };
    window.__press = sel => { const e = document.querySelector(sel); if (!e) throw new Error('nothing at ' + sel); e.click(); const n = document.querySelector(sel); if (n) { n.style.transform = 'scale(.93)'; setTimeout(() => { n.style.transform = ''; }, 130); } };
    document.body.style.transformOrigin = '0 0';
    const quiet = document.createElement('style'); quiet.textContent = '*{scrollbar-width:none!important}button:focus-visible{outline:none!important}'; document.head.append(quiet);
    return document.fonts.ready;
  });
  const step = async ms => { await page.clock.runFor(ms); await page.evaluate(m => __step(m), ms); };
  return { page, ctx, step };
}

// ---- screenshots ----
const SHOTS = [
  ['1-build', MID, async g => { await g.page.evaluate(() => __press('#surge')); await g.step(400); }],
  ['2-sunken-city', LATE],
  ['3-managers', { ...MID, mgr: off(2), tab: 'mgr' }],
  ['4-upgrades', { ...MID, cash: 9.1e7, tab: 'upg' }],
  ['5-high-tide', { ...LATE, tab: 'tide' }],
  ['6-gift', { ...LATE, stones: 101, offer: ['crew', 'waves', 'love2'] }],
];
async function shots(browser) {
  const dir = path.join(out, 'screenshots'); fs.mkdirSync(dir, { recursive: true });
  const jobs = SHOTS.flatMap(s => [[...s, 'wide', 1280, 720, 1.5, false], [...s, 'phone', 405, 720, 1080 / 405, true]]);
  await Promise.all(jobs.map(async job => {
    const [name, state, act, kind, w, h, scale, touch] = job.length === 8 ? job : [job[0], job[1], null, ...job.slice(2)];
    const g = await game(browser, state, w, h, scale, touch);
    await g.step(700); if (act) await act(g); await g.step(500);
    await g.page.evaluate(() => { for (const t of document.querySelectorAll('.toast')) t.remove(); });
    await g.page.screenshot({ path: path.join(dir, `${name}-${kind}.png`) }); await g.ctx.close();
  }));
  console.log(`${jobs.length} screenshots in launch/screenshots`);
}

// ---- preview video: [name, state, seconds, taps at second -> selector, camera from -> to as [x, y, zoom] in 0..1] ----
const biz = (i, what = 'buy') => `#bizList [data-act=${what}][data-i="${i}"]`;
const SCENES = [
  ['tap', { cash: 24, run: 300, life: 300, owned: [9, 0, 0, 0, 0, 0, 0, 0], prog: [.55, 0, 0, 0, 0, 0, 0, 0], on: off(1), met: 0 }, 2.7,
    [[.55, biz(0, 'tap')], [1.65, biz(0, 'tap')], [2.0, biz(0)]], { wide: [[1, .12, 1.5], [1, .12, 1.36]], tall: [[0, .5, 1.22], [0, .42, 1.1]] }],
  ['grow', { cash: 2.61e5, run: 9e5, life: 9e5, owned: [26, 0, 0, 0, 0, 0, 0, 0], mgr: off(1), prog: [.2, 0, 0, 0, 0, 0, 0, 0] }, 3,
    [[.3, biz(1)], [.85, biz(2)], [1.4, biz(3)], [1.95, biz(4)]], { wide: [[.5, .1, 1.08], [.5, .1, 1]], tall: [[.5, 0, 1.06], [.5, 0, 1]] }],
  ['hire', { cash: 5.1e6, run: 9e6, life: 9e6, owned: [60, 34, 25, 14, 6, 0, 0, 0], mgr: off(1), tab: 'mgr' }, 2.7,
    [[.35, '[data-act=hire][data-i="1"]'], [.8, '[data-act=hire][data-i="2"]'], [1.25, '[data-act=hire][data-i="3"]'], [1.9, '[data-tab=biz]']], { wide: [[1, 0, 1.3], [1, 0, 1.12]], tall: [[.5, .5, 1.06], [.5, .5, 1]] }],
  ['surge', { ...MID, cool: 0 }, 2.7,
    [[.5, '#surge'], [1.5, biz(0)], [1.8, biz(1)], [2.1, biz(2)]], { wide: [[0, 0, 1.5], [.4, 0, 1.03]], tall: [[1, 0, 1.3], [.5, 0, 1]] }],
  ['city', { ...LATE, surge: 0, cool: 9000, mode: 'max', cash: 9.4e12, owned: [262, 184, 153, 126, 104, 71, 43, 0] }, 3,
    [[.5, biz(7)], [1.2, biz(2)], [1.55, biz(4)], [1.9, biz(5)]], { wide: [[.5, .3, 1], [.5, .3, 1.07]], tall: [[.5, 0, 1], [.5, 0, 1.06]], scroll: 340 }],
  ['tide', { ...LATE, surge: 0, cool: 9000, tab: 'tide', stones: 40, life: 9.1e13 }, 3.6,
    [[.55, '#tideBtn'], [1.35, '[data-act=tideGo]']], { wide: [[.6, .2, 1.08], [.5, .3, 1]], tall: [[.5, .6, 1.05], [.5, .5, 1]] }],
];
const FPS = 30, FADE = .3;
const ease = t => t < .5 ? 2 * t * t : 1 - (2 - 2 * t) ** 2 / 2;
async function scene(browser, [name, state, seconds, taps, cam], shape, [w, h, scale], tmp) {
  const g = await game(browser, state, w, h, scale, shape === 'tall'), cdp = await g.ctx.newCDPSession(g.page);
  await g.step(300);
  if (cam.scroll) await g.page.evaluate(y => { document.querySelector('.panel>section:not([hidden])').scrollTop = y; }, cam.scroll);
  const [a, b] = cam[shape], frames = Math.round(seconds * FPS), left = [...taps];
  for (let f = 0; f < frames; f++) {
    const t = f / FPS; await g.step(1000 / FPS);
    while (left.length && left[0][0] <= t) await g.page.evaluate(sel => __press(sel), left.shift()[1]);
    const k = ease(f / (frames - 1)), [x, y, z] = a.map((v, i) => v + (b[i] - v) * k);
    await g.page.evaluate(([X, Y, Z]) => { document.body.style.transform = `translate(${-(Z - 1) * X * innerWidth}px,${-(Z - 1) * Y * innerHeight}px) scale(${Z})`; }, [x, y, z]);
    const { data } = await cdp.send('Page.captureScreenshot', { format: 'jpeg', quality: 93 });
    fs.writeFileSync(path.join(tmp, `${name}-${String(f).padStart(3, '0')}.jpg`), Buffer.from(data, 'base64'));
  }
  await g.ctx.close();
}
async function video(shape, size, cover, file) {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'tidal-')), W = Math.round(size[0] * size[2]), H = Math.round(size[1] * size[2]);
  // One browser per scene: they run side by side
  const queue = [...SCENES];
  await Promise.all([0, 1, 2].map(async () => { const b = await chromium.launch(); while (queue.length) await scene(b, queue.shift(), shape, size, tmp); await b.close(); }));
  const art = path.join(out, 'art', cover), clips = [['-loop', '1', '-t', '1.2', '-i', art], ...SCENES.map(([n]) => ['-framerate', String(FPS), '-i', path.join(tmp, `${n}-%03d.jpg`)]), ['-loop', '1', '-t', '1.3', '-i', art]];
  const len = [1.2, ...SCENES.map(s => s[2]), 1.3];
  let graph = clips.map((_, i) => `[${i}:v]scale=${W}:${H},fps=${FPS},format=yuv420p,setsar=1,settb=1/${FPS}[c${i}]`).join(';'), at = 0, prev = 'c0';
  for (let i = 1; i < clips.length; i++) { at += len[i - 1] - FADE; graph += `;[${prev}][c${i}]xfade=transition=fade:duration=${FADE}:offset=${at.toFixed(3)}[x${i}]`; prev = 'x' + i; }
  fs.mkdirSync(path.dirname(file), { recursive: true });
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', ...clips.flat(), '-filter_complex', graph, '-map', `[${prev}]`, '-an', '-c:v', 'libx264', '-preset', 'medium', '-crf', '18', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', file], { stdio: 'inherit' });
  fs.rmSync(tmp, { recursive: true });
  console.log(`${path.relative(root, file)}  ${W}x${H}  ${(at + len.at(-1)).toFixed(1)} s  ${(fs.statSync(file).size / 1048576).toFixed(1)} MB`);
}

(async () => {
  const what = process.argv[2];
  await new Promise(r => server.listen(0, r));
  if (!what || what === 'shots') { const b = await chromium.launch(); await shots(b); await b.close(); }
  if (what !== 'shots') {
    const wide = () => video('wide', [1280, 720, 1.5], 'cover-landscape-1920x1080.png', path.join(out, 'video/preview-1920x1080.mp4'));
    const tall = () => video('tall', [400, 600, 2.7], 'cover-tall-800x1200.png', path.join(out, 'video/preview-1080x1620.mp4'));
    if (what !== 'video-tall') await wide(); if (what !== 'video-wide') await tall();
  }
  server.close();
})().catch(e => { console.error(e); process.exit(1); });
