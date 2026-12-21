// Loads the economy straight out of web/index.html, so the simulation always matches the demo.
// The Swift app has the same numbers in Packages/TycoonCore/Sources/TycoonCore/Balance.swift.
const fs = require('fs');
const path = require('path');

const html = fs.readFileSync(path.join(__dirname, '../web/index.html'), 'utf8');
const code = html.slice(html.indexOf('const BIZ = ['), html.indexOf('// ---------- State'));
const web = new Function(`${code}
  return {BIZ, MILESTONES, UPG, STONE_UNIT, STONE_BONUS, OFFLINE_CAP, costOf, msMult, nextMs, stonesFor, rate,
          use(s) { S = s; have = s.upg; }};`)();

const rate = (s, i) => { web.use(s); return web.rate(i); };
module.exports = {
  BIZ: web.BIZ, MILESTONES: web.MILESTONES, UPG: web.UPG,
  STONE_UNIT: web.STONE_UNIT, STONE_BONUS: web.STONE_BONUS, OFFLINE_CAP: web.OFFLINE_CAP,
  costOf: (b, n, k) => web.costOf(web.BIZ.indexOf(b), n, k),
  milestoneMult: web.msMult,
  nextMilestone: web.nextMs,
  stonesFor: web.stonesFor,
  rate,
  totalRate: s => web.BIZ.reduce((a, _, i) => a + rate(s, i), 0),
};
