// Finds every sentence in web/index.html and checks that each file in web/lang has it, with the same {0}, {1}…
// Usage: node tools/check-lang.mjs            check all languages
//        node tools/check-lang.mjs --list     print the English sentences
import { readFileSync, readdirSync, existsSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const html = readFileSync(join(root, 'web/index.html'), 'utf8');
const at = html.indexOf('<script>'), code = html.slice(at + 8, html.lastIndexOf('</script>'));
const keys = new Set();

// 1. Text written in the page: what speak() collects in the browser
const page = html.slice(html.indexOf('<div class="app">'), at);
for (const m of page.matchAll(/aria-label="([^"]+)"/g)) keys.add(m[1]);
for (const text of page.replace(/<svg[^]*?<\/svg>|<p class="brand">[^]*?<\/p>|<select[^]*?<\/select>/g, '').split(/<[^>]+>/)) if (/[a-z]{2}/i.test(text)) keys.add(text.trim());

// 2. L`…` in the script, where each ${…} becomes {0}, {1}…
for (let i = code.indexOf('L`'); i >= 0; i = code.indexOf('L`', i + 2)) {
  if (/[\w$]/.test(code[i - 1])) continue;
  let key = '', n = 0;
  for (let j = i + 2; code[j] !== '`'; j++) {
    if (code[j] === '$' && code[j + 1] === '{') { let depth = 1; for (j += 2; depth; j++) depth += code[j] === '{' ? 1 : code[j] === '}' ? -1 : 0; j--; key += `{${n++}}`; } else key += code[j];
  }
  if (!code.slice(0, i).split('\n').at(-1).startsWith('//')) keys.add(key);
}
// 3. Names of businesses, managers, upgrades, achievements and gifts
const data = new Function(code.slice(code.indexOf('const BIZ = ['), code.indexOf('// ---------- Economy')) + '\nreturn {BIZ,UPG,ACH,GIFTS};')();
const LANGS = new Function(code.match(/const LANGS=\{.*?\};/)[0] + 'return LANGS;')();
for (const b of data.BIZ) keys.add(b.name).add(b.boss);
for (const u of data.UPG) keys.add(u.name);
for (const a of data.ACH) keys.add(a.name).add(a.detail);
for (const g of data.GIFTS) keys.add(g.name);

if (process.argv[2] === '--list') { console.log([...keys].join('\n')); process.exit(); }
const holes = t => [...t.matchAll(/\{\d\}/g)].map(m => m[0]).sort().join('');
let bad = 0;
for (const lang of Object.keys(LANGS).filter(l => l !== 'en')) {
  const file = join(root, `web/lang/${lang}.json`), wrong = [];
  if (!existsSync(file)) { console.error(`${lang}: no file`); bad++; continue; }
  const words = JSON.parse(readFileSync(file, 'utf8'));
  for (const k of keys) {
    if (!words[k]) wrong.push(`missing: ${k}`);
    else if (new Set(holes(words[k]).match(/\{\d\}/g)).size !== new Set(holes(k).match(/\{\d\}/g)).size) wrong.push(`placeholders: ${k} -> ${words[k]}`);
    else if (/["<>&]/.test(words[k])) wrong.push(`would break the page: ${words[k]}`);
  }
  for (const k of Object.keys(words)) if (!keys.has(k)) wrong.push(`not in the game: ${k}`);
  (wrong.length ? console.error : console.log)(`${lang}: ${wrong.length ? wrong.length + ' problems\n  ' + wrong.slice(0, 12).join('\n  ') : keys.size + ' sentences'}`); bad += wrong.length;
}
for (const f of existsSync(join(root, 'web/lang')) ? readdirSync(join(root, 'web/lang')) : []) if (!LANGS[f.replace('.json', '')]) { console.error(`${f}: not offered in the game`); bad++; }
process.exit(bad ? 1 : 0);
