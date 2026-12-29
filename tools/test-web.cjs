// Plays both web builds in a real browser. Usage: node tools/build-web.mjs && node tools/test-web.cjs [part]
// Parts: plain, crazy_games, playgama, trouble, layout, words. Without one, all run side by side.
// The ad build runs the real Playgama Bridge. Only the game site's own script is a stand-in here,
// because the real ones answer only on their own sites.
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path');
const PARTS = ['plain', 'crazy_games', 'playgama', 'trouble', 'layout', 'words'], part = process.argv[2];
if (!part) {
  const { execFile } = require('child_process');
  Promise.all(PARTS.map(p => new Promise(done => execFile(process.execPath, [__filename, p], (error, out, err) => { console.log(out + err); done(!error); }))))
    .then(good => { console.log(good.every(Boolean) ? 'All parts passed' : 'FAILED: ' + PARTS.filter((_, i) => !good[i]).join(', ')); process.exit(good.every(Boolean) ? 0 : 1); });
  return;
}
if (!PARTS.includes(part)) { console.error('Unknown part: ' + part); process.exit(1); }
const dist = path.join(__dirname, '../dist');
const TYPES = { html:'text/html', js:'text/javascript', css:'text/css', json:'application/json', wav:'audio/wav', woff2:'font/woff2', txt:'text/plain' };
const server = http.createServer((q, r) => {
  const f = path.join(dist, decodeURIComponent(q.url.split('?')[0]).replace(/\/$/, '/index.html'));
  if (!f.startsWith(dist) || !fs.existsSync(f)) { r.writeHead(404); return r.end(); }
  r.writeHead(200, { 'content-type': TYPES[f.split('.').pop()] || 'application/octet-stream' }); fs.createReadStream(f).pipe(r);
});
const KEY = 'tidal-tycoon-v1';
let failed = 0, passed = 0;
const ok = (name, cond, extra = '') => { cond ? passed++ : failed++; console.log(`${cond ? '  ok  ' : ' FAIL '} ${name}${cond ? '' : '  ' + JSON.stringify(extra)}`); };

// ---- stand-ins for the sites' own scripts; window.__ad.mode picks how the next ad ends ----
const CRAZY = `window.__log=[];window.__ad={mode:'watched',ms:300};
window.CrazyGames={SDK:{init:async()=>{},environment:'crazygames',
 user:{isUserAccountAvailable:!!window.__country,systemInfo:{countryCode:window.__country||'US',device:{type:'desktop'}},getUser:async()=>null},
 data:{getItem:k=>{if(window.__failLoad)throw new Error('down');return localStorage.getItem('cg:'+k)},setItem:(k,v)=>localStorage.setItem('cg:'+k,v),removeItem:k=>localStorage.removeItem('cg:'+k)},
 banner:{requestResponsiveBanner:async()=>{},clearAllBanners(){}},
 ad:{requestAd(type,cb){__log.push('ad:'+type);const m=__ad.mode;if(m==='none')return setTimeout(()=>cb.adError({code:'unfilled'}),20);
   setTimeout(()=>{cb.adStarted();__log.push('open');setTimeout(()=>{__log.push('done');cb.adFinished()},__ad.ms)},20)},hasAdblock:async()=>false},
 game:{loadingStart(){},loadingStop(){},gameplayStart(){__log.push('start')},gameplayStop(){__log.push('stop')},happytime(){__log.push('happy')},settings:{muteAudio:false},addSettingsChangeListener(f){window.__settings=f}},
 analytics:{trackOrder(){}}}};`;
const PLAYGAMA = `window.__log=[];window.__ad={mode:'watched',ms:300};{let cb=()=>{};const cloud=()=>JSON.parse(localStorage.getItem('pg')||'{}');
const run=type=>{__log.push('ad:'+type);const m=__ad.mode;if(m==='none')return setTimeout(()=>cb(type,'empty'),20);
 setTimeout(()=>{cb(type,'open');__log.push('open');setTimeout(()=>{if(type==='rewarded'&&m==='watched')cb(type,'rewarded');cb(type,'close');__log.push('done')},__ad.ms)},20)};
window.PLAYGAMA_SDK={platformService:{getLanguage:()=>window.__lang||'en',isReady:Promise.resolve(),getIsPaymentsSupported:()=>false,getIsPlayerAuthorizationSupported:()=>false,getIsCloudSaveSupported:()=>true},
 advService:{subscribeToAdStateChanges(f){cb=f},showInterstitial(){run('interstitial')},showRewarded(){run('rewarded')},showAdvancedBanners:async()=>{},hideAdvancedBanners(){},checkAdBlock:async()=>false},
 userService:{getUser:async()=>({isAuthorized:false,id:'',name:'',photos:[]}),authorizeUser:async()=>{}},
 cloudSaveApi:{getState:async()=>cloud(),setItems:async d=>{localStorage.setItem('pg',JSON.stringify({...cloud(),...d}))}},
 inGamePaymentsApi:{purchase:async()=>({})},gameService:{gameReady(){__log.push('ready')},sendMessage(m){__log.push(m)}}}}`;

const save = over => ({ v:1, cash:0, run:0, life:0, stones:0, owned:[1,0,0,0,0,0,0,0], mgr:Array(8).fill(false), upg:[], prog:Array(8).fill(0), on:Array(8).fill(false),
  surge:0, cool:0, ach:[], surges:0, tides:0, chestAt:Date.now(), streak:1, mute:false, met:0, taps:3, mode:'1', tab:'biz', saved:Date.now(), ...over });
const MID = { cash:5e5, run:2e6, life:2e6, owned:[60,30,20,2,0,0,0,0], mgr:[true,true,true,false,false,false,false,false], met:3 };

(async () => {
  await new Promise(r => server.listen(0, r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const browser = await chromium.launch();

  async function open(build, { site, w = 1280, h = 720, touch = false, store, block, silent, clock = false, init, locale = 'en-US' } = {}) {
    const ctx = await browser.newContext({ viewport: { width: w, height: h }, hasTouch: touch, isMobile: touch, locale });
    const page = await ctx.newPage(); const errors = [], outside = [];
    page.on('pageerror', e => errors.push(e.message));
    await ctx.route(u => !u.href.startsWith(base), route => {
      const url = route.request().url();
      if (url.startsWith('data:') || url.startsWith('blob:')) return route.continue();
      outside.push(url);
      if (silent) return route.fulfill({ contentType: 'text/javascript', body: '' }); // loads, then never answers
      if (!block && url.includes('sdk.crazygames.com')) return route.fulfill({ contentType: 'text/javascript', body: CRAZY });
      if (!block && url.includes('playgama.com/platform-sdk/v1.js')) return route.fulfill({ contentType: 'text/javascript', body: PLAYGAMA });
      return route.abort();
    });
    if (init) await page.addInitScript(init);
    if (store) await page.addInitScript(([k, v]) => { if (!sessionStorage.seeded) { sessionStorage.seeded = 1; localStorage.setItem(k, v); } }, store);
    if (clock) { await page.clock.install(); // 5 frames a second are enough when minutes of play are fast-forwarded
      await page.addInitScript(() => { window.requestAnimationFrame = f => setTimeout(() => f(performance.now()), 200); }); }
    await page.goto(`${base}/${build}/${site ? '?platform_id=' + site : ''}`);
    return { page, errors, outside, ctx };
  }
  const text = (p, sel) => p.locator(sel).first().innerText();
  const vis = (p, sel) => p.locator(sel).first().isVisible();
  const toast = async (p, part) => { try { await p.locator('.toast', { hasText: part }).first().waitFor({ timeout: 3000 }); return true; } catch { return false; } };
  const stored = p => p.evaluate(k => JSON.parse(localStorage.getItem(k)), KEY);
  const closeModal = async p => { if (await vis(p, '#modal')) await p.locator('#sheet [data-act=close], #sheet [data-act=next]').first().click(); };

  // On CrazyGames, Bridge itself rejects a promise with nothing in it for every guest and never catches it. Harmless,
  // and not ours. The same code of ours runs on Playgama, where nothing is ignored.
  const ours = (errors, site) => site === 'crazy_games' ? errors.filter(e => e !== 'undefined') : errors;

  // A site with ads that always play, for the plain build
  const ADS = `window.Platform={ready:Promise.resolve(),load:async()=>JSON.parse(localStorage.getItem('${KEY}')),save(s){localStorage.setItem('${KEY}',JSON.stringify(s))},
    canReward:()=>true,reward:async(s,open)=>{open();return 'watched'},breakAd:async()=>{},send(){},onPause(){},onSound(){},language:()=>''}`;

  // Runs in the page: what doesn't fit on the tab that is open now
  const misfits = t => {
    const out = [], W = innerWidth, H = innerHeight, d = document.documentElement;
    if (d.scrollHeight > H + 1 || d.scrollWidth > W + 1) out.push(`${t}: page scrolls ${d.scrollWidth}x${d.scrollHeight}`);
    for (const e of document.querySelectorAll('.top b, .buy, .tabs button, .surge, .stat p, .hud .rate, .desc, .big')) {
      const b = e.getBoundingClientRect(); if (!b.width) continue;
      if (b.right > W + 1 || b.left < -1) out.push(`${t}: off screen: ${e.textContent.trim().slice(0, 30)}`);
      // Measure the words, not the tab badge that hangs over the corner on purpose.
      const words = document.createRange(); words.selectNodeContents(e.matches('.tabs button') ? e.firstChild : e); const r = words.getBoundingClientRect();
      if (getComputedStyle(e).display !== 'inline' && (r.width > b.width + 1 || r.left < b.left - 1 || r.right > b.right + 1)) out.push(`${t}: cut off: ${e.textContent.trim().slice(0, 30)}`);
    }
    const list = document.querySelector('.panel>section:not([hidden])').getBoundingClientRect();
    if (list.height < 150) out.push(`${t}: list only ${Math.round(list.height)}px high`);
    const hud = document.querySelector('.hud').getBoundingClientRect(), st = document.querySelector('.stage').getBoundingClientRect();
    if (hud.bottom > st.bottom + 1) out.push(`${t}: numbers spill out of the scene by ${Math.round(hud.bottom - st.bottom)}px`);
    return out;
  };

  if (part === 'plain') {
  console.log('\nPlain build');
  {
    const { page: p, errors, outside } = await open('plain');
    await p.waitForSelector('#bizList .card');
    ok('first shell shows the "Tap!" hint', await p.locator('.tile.coach').count() === 1);
    await p.click('[data-act=chest]'); ok('first chest is a plain message', await toast(p, 'Tide chest: +50') && !(await vis(p, '#modal')));
    for (let n = 0; n < 3; n++) { await p.click('#bizList [data-act=tap][data-i="0"]', { force: true }); await p.waitForTimeout(1150); }
    ok('tapping earns coins', parseFloat(await text(p, '#cash')) >= 53, await text(p, '#cash'));
    ok('hint goes away after 3 taps', await p.locator('.tile.coach').count() === 0);
    await p.click('#mute'); await p.waitForTimeout(100);
    ok('sound button saves', (await stored(p)).mute === true);
    await p.reload(); await p.waitForSelector('#bizList .card');
    ok('progress and sound choice survive a reload', (await stored(p)).taps === 3 && (await p.locator('#mute').getAttribute('aria-label')) === 'Turn sound on');
    ok('no ad offers anywhere', !(await vis(p, '#crate')) && await p.evaluate(() => !window.bridge && !window.Platform));
    ok('nothing loaded from outside', outside.length === 0, outside);
    ok('no script errors', errors.length === 0, errors);
  }
  {
    const { page: p, errors } = await open('plain', { store: [KEY, JSON.stringify(save({ ...MID, saved: Date.now() - 3600e3, cool: 9999 }))] });
    ok('welcome back card after an hour away', /Welcome back/.test(await text(p, '#sheet')) && !/Watch ad/.test(await text(p, '#sheet')));
    await closeModal(p); await p.waitForTimeout(400);
    ok('surge waits for its timer without ads', await p.locator('#surge').isDisabled() && /Next surge/.test(await text(p, '#surge')));
    await p.click('#bizList [data-act=buy][data-i="4"]');
    ok('opening a new place shows its card', /New: Sub dock/.test(await text(p, '#sheet')), await text(p, '#sheet'));
    await p.click('[data-act=next]'); ok('and the game goes on', !(await vis(p, '#modal')) && !(await vis(p, '#wait')));
    ok('no script errors', errors.length === 0, errors);
  }
  {
    const { page: p, errors } = await open('plain', { store: [KEY, JSON.stringify(save({ ...MID, life: 1e12, run: 1e12, tab: 'tide', mute: true }))] });
    await p.waitForTimeout(400); await p.click('#tideBtn'); await p.click('[data-act=tideGo]');
    ok('high tide pays moonstones and restarts', await toast(p, 'The tide brought 31 moonstones'));
    const s = await stored(p); ok('keeps moonstones, sound choice and known places', s.stones === 31 && s.mute && s.met === 3 && s.owned[1] === 0, s);
    ok('no script errors', errors.length === 0, errors);
  }
  }

  if (part === 'plain') {
    console.log('\nGifts from the tide');
    const tideSave = o => [KEY, JSON.stringify(save({ ...MID, cool: 0, ...o }))], GIFT = '.pick button';
    await Promise.all([async () => {
      const { page: p, errors } = await open('plain', { store: tideSave({ life: 2.6e11, run: 2.6e11, tab: 'tide' }) }); // 16 moonstones: past 5 and 15
      await p.waitForTimeout(400); ok('the tab says a gift is waiting', /pick a gift/.test(await text(p, '#giftCard')), await text(p, '#giftCard'));
      await p.click('#tideBtn'); await p.click('[data-act=tideGo]'); await p.waitForSelector(GIFT);
      const three = await p.locator(GIFT).evaluateAll(l => l.map(b => b.dataset.id)); ok('three different gifts to pick from', new Set(three).size === 3, three);
      await p.keyboard.press('Escape'); await p.mouse.click(5, 5); ok('it waits until one is picked', await p.locator(GIFT).count() === 3 && await vis(p, '#modal'));
      await p.reload(); await p.waitForSelector(GIFT); const again = await p.locator(GIFT).evaluateAll(l => l.map(b => b.dataset.id)); ok('a reload shows the same three', String(again) === String(three), [three, again]);
      await p.waitForTimeout(450); // in the page: pick one, then tap the next card the moment it appears
      const early = await p.evaluate(() => new Promise(done => { const old = document.querySelector('.pick'); old.querySelector('button').click();
        const t = setInterval(() => { const now = document.querySelector('#modal:not([hidden]) .pick'); if (!now || now === old) return;
          clearInterval(t); now.querySelector('button').click(); setTimeout(() => done(document.querySelectorAll('#modal:not([hidden]) .pick button').length), 50); }, 5); }));
      ok('picking keeps it', JSON.stringify((await stored(p)).gifts) === `{"${three[0]}":1}`, (await stored(p)).gifts); ok('a tap in the first moment does not pick', early === 3, early);
      await p.waitForTimeout(450); await p.locator(GIFT).nth(1).click(); await p.waitForTimeout(700);
      ok('two gifts for passing two marks, then no more', !(await vis(p, '#modal')) && Object.values((await stored(p)).gifts).reduce((a, n) => a + n, 0) === 2, (await stored(p)).gifts);
      await p.click('[data-tab=tide]'); ok('the tab lists them and the next mark', /Your gifts \(2\)/.test(await text(p, '#giftSum')) && /Next gift at 40/.test(await text(p, '#giftCard')), await text(p, '#giftCard'));
      ok('no script errors', !errors.length, errors); await p.context().close();
    }, async () => { // what each gift does
      const gifts = { crew: 3, start: 2, watch: 4, waves: 2, calm: 4, chest: 1, love1: 2 }; // 18 levels don't matter: nothing is due below 5 moonstones
      const { page: p, errors } = await open('plain', { store: tideSave({ gifts, stones: 0, life: 4e9, run: 4e9, chestAt: Date.now() - 24 * 3600e3, streak: 1, saved: Date.now() - 20 * 3600e3 }) });
      await p.waitForSelector('#modal:not([hidden])'); ok('Long watch: 16 hours away', /16h \(the most/.test(await text(p, '#sheet')), await text(p, '#sheet')); await closeModal(p);
      ok('Big waves: 20 minutes', /×2 for 20 min/.test(await text(p, '#surge')), await text(p, '#surge')); await p.click('#surge'); await p.waitForTimeout(400);
      const s = await p.evaluate(() => { dispatchEvent(new Event('pagehide')); return JSON.parse(localStorage.getItem('tidal-tycoon-v1')); }); ok('Restless sea: ready after 2 hours', s.surge > 1190 && s.cool > 7100 && s.cool <= 7200, [s.surge, s.cool]);
      await p.click('[data-tab=tide]'); await p.click('#tideBtn'); await p.click('[data-act=tideGo]'); await p.waitForTimeout(500); const t = await stored(p);
      ok('Loyal crew and Head start: managers and stalls after a tide', String(t.mgr) === 'true,true,true,false,false,false,false,false' && t.owned[0] === 50 && t.owned[1] === 0, [t.mgr, t.owned]);
      ok('no script errors', !errors.length, errors); await p.context().close();
    }, async () => { // Favorite place and Deep chest against the same save without gifts
      const see = async gifts => { const { page: p } = await open('plain', { store: tideSave({ gifts, chestAt: Date.now() - 24 * 3600e3, streak: 1 }) }); await p.waitForSelector('#bizList .card'); await p.waitForTimeout(300);
        const r = [await text(p, '#bizList [data-i="1"] .top span'), await text(p, '#chestR')].map(x => parseFloat(x.slice(1))); await p.context().close(); return r; };
      const [a, b, c] = [await see({}), await see({ love1: 2 }), await see({ chest: 1 })];
      ok('Favorite place: ×4 at level 2', Math.abs(b[0] / a[0] - 4) < .02, [a, b]); ok('Deep chest: ×2 at level 1', Math.abs(c[1] / a[1] - 2) < .02, [a, c]);
    }, async () => { // nonsense in the save
      const { page: p, errors } = await open('plain', { store: tideSave({ stones: 3, gifts: { crew: 99, nope: 5, fish: 'x', chest: -1, watch: null }, offer: ['nope', 7] }) });
      await p.waitForSelector('#bizList .card'); await p.waitForTimeout(500); await p.evaluate(() => dispatchEvent(new Event('pagehide'))); const s = await stored(p);
      ok('a broken save is cleaned up', JSON.stringify(s.gifts) === '{"crew":8}' && !s.offer.length && !errors.length, [s.gifts, s.offer, errors]); await p.context().close();
    }].map(run => run()));

    console.log('\nThe golden fish');
    await Promise.all([[320, 568, true], [390, 844, true], [844, 390, true], [800, 450], [1280, 720], [1920, 1080]].map(async ([w, h, touch]) => {
      const { page: p, errors } = await open('plain', { w, h, touch, clock: true, init: ADS, store: [KEY, JSON.stringify(save({ ...MID, cool: 9999 }))] });
      for (let n = 0; n < 20 && !(await p.locator('#bizList .card').count()); n++) await p.clock.runFor(300);
      for (let n = 0; n < 60 && !(await vis(p, '#fish')); n++) await p.clock.runFor(1000);
      // follow its whole way across, the ad button must never be under it
      const way = await p.evaluate(() => { const f = document.getElementById('fish'), a = f.getAnimations()[0], sea = document.querySelector('.stage').getBoundingClientRect(), out = []; a.pause();
        for (let t = 0; t < 10000; t += 250) { a.currentTime = t; const b = f.getBoundingClientRect(), s = document.getElementById('surge').getBoundingClientRect();
          if (b.top < s.bottom && b.bottom > s.top && b.left < s.right && b.right > s.left) out.push('over the ad button at ' + t); if (b.bottom > sea.bottom || b.top < sea.top) out.push('outside the scene at ' + t); }
        a.currentTime = 5000; return out; });
      const box = await p.locator('#fish').boundingBox(), hint = await p.locator('#fish.coach').count(), had = (await stored(p)).fish, x = box.x + box.width / 2, y = box.y + box.height / 2;
      await (touch ? p.touchscreen.tap(x, y) : p.mouse.click(x, y)); await p.clock.runFor(300);
      const pop = await p.locator('.fishpop').allInnerTexts(); await p.clock.runFor(6000); const s = await stored(p);
      ok(`${w}x${h}: swims clear of the ad button and pays when caught`, !way.length && hint === 1 && !had && s.fish === 1 && pop.length === 1 && !(await vis(p, '#fish')) && !(await vis(p, '#wait')) && !errors.length, [way, hint, had, s.fish, pop, errors]);
      await p.context().close();
    }));
  }

  if (part === 'crazy_games' || part === 'playgama') {
    const site = part;
    console.log(`\nAd build on ${site}`);
    const seed = site === 'playgama' ? ['pg', JSON.stringify({ [KEY]: JSON.stringify(save({ ...MID, saved: Date.now() - 3600e3, cool: 9999 })) })]
      : ['cg:' + KEY, JSON.stringify(save({ ...MID, saved: Date.now() - 3600e3, cool: 9999 }))];
    await Promise.all([async () => { // watching ads
      const { page: p, errors, outside } = await open('ads', { site, store: seed });
      const log = () => p.evaluate(() => __log), mode = m => p.evaluate(x => { __ad.mode = x; }, m);
      const cash = () => p.evaluate(() => document.getElementById('cash').textContent);
      await p.waitForSelector('#modal:not([hidden])', { timeout: 15000 });
      ok('save comes back from the site', /Welcome back/.test(await text(p, '#sheet')));
      ok('doubling is offered next to a plain Collect', /Collect/.test(await text(p, '#sheet')) && /Watch ad: ×2/.test(await text(p, '#sheet')));
      const got = await text(p, '#sheet .num');
      await p.waitForTimeout(1500);
      await p.evaluate(() => { __ad.ms = 2000; }); // long enough to look around while it plays
      await p.click('[data-act=double]'); await p.waitForFunction(() => __log.includes('open'));
      const c1 = await cash(); await p.waitForTimeout(200); const c2 = await cash();
      ok('game stands still during the ad', c1 === c2 && await vis(p, '#wait'), [c1, c2]);
      ok('watching doubles the coins', await toast(p, 'Doubled: ' + got), got);
      ok('the wait layer is gone', !(await vis(p, '#wait')));
      await p.evaluate(() => { __ad.ms = 300; });
      await p.waitForTimeout(400);
      ok('surge offers an ad while recharging', /Surge again/.test(await text(p, '#surge')) && /Watch ad/.test(await text(p, '#surge')));
      if (site === 'playgama') {
        await mode('skipped'); await p.click('#surge');
        ok('closing the ad early gives nothing', await toast(p, 'Watch the ad to the end') && !/left/.test(await text(p, '#surge')), await text(p, '#surge'));
      }
      await mode('watched'); await p.click('#surge'); ok('a watched ad starts the surge', await toast(p, 'Tide surge!'));
      await p.waitForTimeout(300); ok('surge is running', /left/.test(await text(p, '#surge')));
      const l = await log();
      ok('site is told when play starts and stops', site === 'crazy_games' ? l.includes('start') && l.includes('stop') : l.includes('ready'), l);
      const twice = l.filter(x => x === 'start' || x === 'stop').some((x, i, a) => a[i - 1] === x); ok('never the same signal twice in a row', !twice, l);
      ok('saved through the site, not directly', await p.evaluate(k => localStorage.getItem(k) === null, KEY));
      ok('only the site script came from outside', outside.every(u => /sdk\.crazygames\.com|playgama\.com|googlesyndication/.test(u)), outside);
      ok('no script errors', ours(errors, site).length === 0, errors);
      await p.context().close();
    }, async () => { // the offer disappears when the site has no ads
      const b = await open('ads', { site, store: [seed[0], seed[1]] }); const q = b.page;
      await q.waitForSelector('#modal:not([hidden])', { timeout: 15000 }); await q.waitForTimeout(1500);
      await q.evaluate(() => { __ad.mode = 'none'; }); const before = await text(q, '#sheet .num');
      await q.click('[data-act=double]'); ok('no ad available: says so', await toast(q, 'No ad right now'));
      await q.waitForTimeout(500); ok('and stops offering for a while', /Next surge/.test(await text(q, '#surge')), await text(q, '#surge'));
      ok('no script errors', ours(b.errors, site).length === 0, b.errors); await q.context().close();
    }, async () => { // the tide's ad break is over before a gift appears, so nobody taps an ad by accident
      const g = JSON.stringify(save({ ...MID, life: 2.6e11, run: 2.6e11, cool: 9999, tab: 'tide' })); // 16 moonstones: two gifts
      const d = await open('ads', { site, store: [seed[0], site === 'playgama' ? JSON.stringify({ [KEY]: g }) : g], clock: true }), t = d.page;
      for (let n = 0; n < 40 && !(await t.locator('#bizList .card').count()); n++) await t.clock.runFor(500);
      await t.clock.runFor(130e3); await t.evaluate(() => { __log.length = 0; __ad.ms = 2000; });
      const log = () => t.evaluate(() => __log.filter(x => /^ad:|^open$|^done$/.test(x)).join()), gift = () => vis(t, '#sheet .pick');
      await t.locator('#tideBtn').click(); await t.locator('[data-act=tideGo]').click(); await t.clock.runFor(1000);
      const [during, waiting, early, stones] = [await log(), await vis(t, '#wait'), await gift(), await text(t, '#stones')];
      ok('no gift while the ad plays', /open$/.test(during) && waiting && !early, [during, waiting, early, stones]);
      await t.clock.runFor(2500); ok('the gift comes after the ad', /done$/.test(await log()) && await gift() && !(await vis(t, '#wait')), await log());
      await t.clock.runFor(60e3); ok('and no ad comes while choosing', (await log()).match(/ad:/g).length === 1 && await gift(), await log());
      for (let n = 0; n < 2; n++) { await t.clock.runFor(1000); await t.locator('#sheet .pick button').first().click(); await t.clock.runFor(500); }
      ok('both gifts picked, still one ad', !(await vis(t, '#modal')) && (await log()).match(/ad:/g).length === 1, await log());
      ok('no script errors', ours(d.errors, site).length === 0, d.errors); await t.context().close();
    }, async () => { // breaks: only when moving on from a new place, and never in the first two minutes on Playgama
      const c = await open('ads', { site, store: [seed[0], site === 'playgama'
        ? JSON.stringify({ [KEY]: JSON.stringify(save({ ...MID, cash: 4e6, cool: 9999 })) }) : JSON.stringify(save({ ...MID, cash: 4e6, cool: 9999 }))], clock: true });
      const r = c.page; for (let n = 0; n < 40 && !(await r.locator('#bizList .card').count()); n++) await r.clock.runFor(500);
      await r.clock.runFor(130e3);
      await r.evaluate(() => { __log.length = 0; });
      await r.locator('#bizList [data-act=buy][data-i="4"]').click(); await r.clock.runFor(200);
      ok('new place card first, no ad yet', /New: Sub dock/.test(await text(r, '#sheet')) && !(await r.evaluate(() => __log.some(x => x.startsWith('ad:')))));
      await r.locator('[data-act=next]').click(); await r.clock.runFor(1500);
      ok('one ad break when moving on', (await r.evaluate(() => __log.filter(x => x.startsWith('ad:')))).length === 1, await r.evaluate(() => __log));
      ok('game continues after the break', !(await vis(r, '#wait')));
      await r.clock.runFor(90e3); let both = false; // the crate comes after 4 minutes, or up to 10 seconds later if a fish is swimming
      for (let n = 0; n < 12 && !(await vis(r, '#crate')); n++) await r.clock.runFor(5e3);
      ok('the crate drifts in after 4 minutes', await vis(r, '#crate'));
      for (let n = 0; n < 6; n++) { both ||= await vis(r, '#crate') && await vis(r, '#fish'); await r.clock.runFor(5e3); }
      ok('and no fish swims past it', !both && await vis(r, '#crate'));
      const label = await text(r, '#crateR'); await r.evaluate(() => { __ad.mode = 'watched'; });
      await r.locator('#crate').click({ force: true }); await r.clock.runFor(1500);
      ok('crate pays what it promised', (await r.locator('.toast').allInnerTexts()).some(t => t.includes(label.replace('Watch ad: +', ''))), [label, await r.locator('.toast').allInnerTexts()]);
      ok('and leaves', !(await vis(r, '#crate')));
      ok('no script errors', ours(c.errors, site).length === 0, c.errors);
      await r.context().close();
    }, async () => { // the site's language wins, except on CrazyGames, where Bridge reports the player's country
      const f = await open('ads', { site, locale: 'fr-FR', init: "window.__country='DE';window.__lang='tr'" });
      await f.page.waitForSelector('#bizList .card', { timeout: 15000 }); const got = await f.page.evaluate(() => document.documentElement.lang);
      ok("speaks the player's language", got === (site === 'crazy_games' ? 'fr' : 'tr'), got); await f.page.context().close();
    }].map(run => run()));
  }

  if (part === 'trouble') {
  console.log('\nWhen things go wrong');
  {
    const seeded = JSON.stringify(save({ ...MID, stones: 77 }));
    const { page: p, errors } = await open('ads', { site: 'crazy_games', store: ['cg:' + KEY, seeded], init: 'window.__failLoad=true' });
    await p.waitForSelector('#modal:not([hidden])', { timeout: 20000 });
    ok("unreadable save: asks to try again instead of starting over", /save didn't load/.test(await text(p, '#sheet')));
    await p.keyboard.press('Escape'); await p.waitForTimeout(300);
    ok('and the old save is untouched', await vis(p, '#modal') && (await p.evaluate(k => localStorage.getItem('cg:' + k), KEY)) === seeded);
    ok('no script errors', ours(errors, 'crazy_games').length === 0, errors);
  }
  {
    for (const [name, how] of [['blocked', { block: true }], ['silent', { silent: true }]]) {
      const { page: p, errors } = await open('ads', { site: 'crazy_games', ...how });
      await p.waitForFunction(() => document.querySelectorAll('#bizList .card').length > 0, null, { timeout: 20000 });
      const covered = await p.evaluate(() => { const b = document.querySelector('#bizList [data-act=tap]'), r = b.getBoundingClientRect(); return !b.contains(document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2)); });
      ok(`site script ${name}: nothing covers the game`, !covered);
      await p.click('#bizList [data-act=tap][data-i="0"]', { force: true }); await p.waitForTimeout(1600);
      ok(`site script ${name}: still playable, no ad offers`, parseFloat(await text(p, '#cash')) >= 1 && !(await vis(p, '#crate')), await text(p, '#cash'));
      ok('no script errors', errors.length === 0, errors); await p.context().close();
    }
  }
  }

  if (part === 'layout') {
  console.log('\nLayout');
  const full = JSON.stringify(save({ ...MID, cash: 9e9, owned: [120, 60, 50, 40, 30, 20, 10, 1], mgr: Array(8).fill(true), met: 7, chestAt: 0, ach: ['first-manager'] }));
  for (const [w, h, touch] of [[1920, 1080], [1280, 720], [907, 510], [800, 450], [1024, 768], [844, 390, true], [667, 375, true], [390, 844, true], [360, 640, true], [320, 568, true], [768, 1024, true]]) {
    const { page: p, errors } = await open('plain', { w, h, touch, store: [KEY, full] });
    await p.waitForSelector('#bizList .card'); await p.waitForTimeout(300);
    const bad = [];
    for (const tab of ['biz', 'mgr', 'upg', 'tide']) {
      await p.click(`[data-tab=${tab}]`); await p.waitForTimeout(120);
      bad.push(...await p.evaluate(misfits, tab));
    }
    ok(`${w}x${h}`, bad.length === 0 && errors.length === 0, [...bad, ...errors].slice(0, 6));
    await p.context().close();
  }
  }

  // Every language: found by itself, complete, and nothing cut off on small and large screens
  if (part === 'words') {
    const ALL = { es: 'es-MX', pt: 'pt-BR', fr: 'fr-FR', de: 'de-DE', it: 'it-IT', pl: 'pl-PL', tr: 'tr-TR', ru: 'ru-RU', id: 'id-ID', ja: 'ja-JP', ko: 'ko-KR' };
    console.log('\nLanguages');
    const SIZES = [[320, 568], [360, 640], [390, 844], [844, 390], [1280, 720]];
    // Runs in the page: English that should have been translated, and words outside their box
    const leftovers = async lang => {
      const words = await (await fetch(`lang/${lang}.json`)).json(), out = [];
      const whole = Object.keys(words).filter(k => words[k] !== k), parts = whole.filter(k => /\{/.test(k) && k.replace(/\{\d\}/g, '').replace(/[^a-z]/gi, '').length >= 8)
        .map(k => new RegExp('^' + k.split(/\{\d\}/).map(x => x.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('.+') + '$'));
      const english = t => whole.includes(t) || parts.some(r => r.test(t));
      const walk = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
      for (let n; n = walk.nextNode();) if (!n.parentElement.closest('script,select') && english(n.data.trim())) out.push('English: ' + n.data.trim());
      for (const e of document.querySelectorAll('[aria-label],[data-tip]')) for (const a of ['aria-label', 'data-tip']) if (english(e.getAttribute(a) ?? '')) out.push('English: ' + e.getAttribute(a));
      return out;
    };
    const spills = where => {
      const out = [];
      for (const e of document.querySelectorAll('.sheet, .sheet h3, .sheet .desc, .sheet button, .ach b, .toast, .crate, .crate b, .ms, .prog span, .modes button, .foot label, .foot button, .more, summary')) {
        const b = e.getBoundingClientRect(); if (!b.width || !b.height) continue;
        const r = document.createRange(); r.selectNodeContents(e); const w = r.getBoundingClientRect(), what = e.textContent.trim().slice(0, 40);
        if (b.left < -1 || b.right > innerWidth + 1) out.push(`${where}: off screen: ${what}`);
        if (w.left < b.left - 1 || w.right > b.right + 1) out.push(`${where}: cut off: ${what}`);
        if (e.matches('.prog span') && w.height > b.height + 1) out.push(`${where}: two lines: ${what}`);
      }
      for (const e of document.querySelectorAll('.tabs button, .surge b, .modes button, .stat .num')) { // these must stay on one line
        const b = e.getBoundingClientRect(); if (!b.width) continue; const r = document.createRange(); r.selectNodeContents(e.matches('.tabs button') ? e.firstChild : e);
        if (r.getBoundingClientRect().height > parseFloat(getComputedStyle(e).fontSize) * 1.9) out.push(`${where}: two lines: ${e.textContent.trim()}`);
      }
      for (const e of document.querySelectorAll('.card')) if (e.getBoundingClientRect().height > 150) out.push(`${where}: card ${Math.round(e.getBoundingClientRect().height)}px high: ${e.textContent.trim().slice(0, 40)}`);
      return out;
    };
    const check = async lang => {
      // away for hours, a chest and an ad surge waiting, one place left to open, moonstones to claim
      const rich = save({ ...MID, cash: 9e9, life: 9e11, run: 9e11, owned: [120, 60, 50, 40, 30, 20, 10, 0], mgr: [true, true, true, true, true, false, false, false], met: 6, chestAt: Date.now() - 24 * 3600e3, streak: 3, cool: 9999, upg: ['shell1', 'kelp1'], saved: Date.now() - 5 * 3600e3 });
      const { page: p, errors } = await open('plain', { w: 320, h: 568, touch: true, locale: ALL[lang], init: ADS, store: [KEY, JSON.stringify(rich)] });
      await p.waitForSelector('#modal:not([hidden])');
      const bad = [], look = async where => { bad.push(...await p.evaluate(leftovers, lang), ...await p.evaluate(spills, where)); };
      if (await p.evaluate(() => document.documentElement.lang) !== lang) bad.push('picked ' + await p.evaluate(() => document.documentElement.lang));
      await look('welcome back'); await p.click('[data-act=close]');
      await p.click('[data-act=chest]'); await look('chest'); await p.click('[data-act=double]'); await p.waitForTimeout(60); await look('doubled');
      await p.click('[data-act=buy][data-i="7"]'); await look('new place'); await p.click('[data-act=next]');
      await p.click('[data-act=ach]'); await look('achievements'); await p.click('[data-act=close]');
      await p.click('[data-tab=mgr]'); await p.click('[data-act=hire]:not([disabled])'); await look('hired');
      await p.click('[data-tab=upg]'); await p.click('[data-act=upg]:not([disabled])'); await look('upgrade bought'); await p.click('summary'); await look('owned upgrades');
      await p.click('[data-tab=tide]'); await p.click('[data-act=wipe]'); await look('erase'); await p.click('[data-act=close]');
      await p.click('#tideBtn'); await look('high tide'); await p.click('[data-act=close]');
      for (const [w, h] of SIZES) {
        await p.setViewportSize({ width: w, height: h });
        for (const tab of ['biz', 'mgr', 'upg', 'tide']) { await p.click(`[data-tab=${tab}]`); await p.waitForTimeout(80); await look(`${w}x${h} ${tab}`); bad.push(...(await p.evaluate(misfits, tab)).map(x => `${w}x${h} ${x}`)); }
      }
      await p.click('#surge'); await look('surge');
      await p.click('#tideBtn'); await p.click('[data-act=tideGo]'); await p.waitForSelector('.pick', { timeout: 5000 }); await look('gift'); await p.waitForTimeout(450);
      for (let n = 0; n < 2; n++) { await p.locator('.pick button').first().click(); await p.waitForTimeout(700); } await look('after the tide');
      await p.click('[data-tab=tide]'); await p.click('#giftSum'); await look('my gifts');
      const list = [...new Set(bad)]; ok(lang, !list.length && !errors.length, [...list, ...errors].slice(0, 12));
      await p.context().close();
    };
    const queue = Object.keys(ALL); // four at a time
    await Promise.all([1, 2, 3, 4].map(async () => { while (queue.length) await check(queue.shift()); }));
    {
      const { page: p, errors, ctx } = await open('plain', { locale: 'nl-NL', store: [KEY, JSON.stringify(save(MID))] });
      await p.waitForSelector('#bizList .card'); const say = () => text(p, '#t-tide');
      ok('a language the game lacks: English', await say() === 'High tide', await say());
      await p.click('#t-tide'); await p.selectOption('#lang', 'de'); await p.waitForFunction(() => document.documentElement.lang === 'de');
      ok('the menu switches everything', await say() === 'Flut' && /Algenfarm/.test(await p.locator('#bizList').textContent()), await say());
      await p.reload(); await p.waitForSelector('#bizList .card', { state: 'attached' }); await p.waitForFunction(() => document.documentElement.lang === 'de');
      ok('and the choice is remembered', await say() === 'Flut' && await p.locator('#lang').inputValue() === 'de');
      await p.selectOption('#lang', 'en'); await p.waitForFunction(() => document.documentElement.lang === 'en'); ok('and back to English', await say() === 'High tide', await say());
      await ctx.route('**/lang/*.json', r => r.abort()); await p.selectOption('#lang', 'fr'); await p.waitForTimeout(300);
      ok('a language that does not load: stays playable in English', await say() === 'High tide' && await p.locator('#lang').inputValue() === 'en', await say());
      ok('no script errors', errors.length === 0, errors);
    }
  }

  await browser.close(); server.close();
  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
