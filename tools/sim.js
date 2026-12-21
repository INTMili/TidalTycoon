// Simulates a greedy player against the economy to check pacing. Usage: node tools/sim.js
const E = require('./economy.js');
const {BIZ,UPG} = E;
function newState(stones=0){return {cash:0, earned:0, owned:BIZ.map((_,i)=>i?0:1), mgr:BIZ.map(()=>false), upg:new Set(), stones};}
function run(label, stones, hours, activeTap){
  const s = newState(stones); const log=[]; const seen=new Set();
  const mark=(k,t)=>{if(!seen.has(k)){seen.add(k);log.push(`${(t/60).toFixed(1).padStart(6)}m  ${k}`);}};
  for (let t=0; t<hours*3600; t+=1){
    // income: managed businesses run; unmanaged only if active player tapping (efficiency 0.7)
    let inc=0; BIZ.forEach((b,i)=>{ if(!s.owned[i])return; const r=E.rate(s,i)*(s.mgr[i]?1:(activeTap?0.7:0)); inc+=r;});
    s.cash+=inc; s.earned+=inc;
    // greedy purchases by payback
    for(let guard=0;guard<50;guard++){
      const cur = Math.max(1e-9, inc);
      let best=null;
      const eff=i=> s.mgr[i]?1:(activeTap?0.7:0);
      BIZ.forEach((b,i)=>{
        if(i>0 && s.owned[i-1]===0) return;
        // buy up to next milestone or 1
        const nm=E.nextMilestone(s.owned[i]); const ks=[1]; if(nm) ks.push(nm-s.owned[i]);
        for(const k of ks){const c=E.costOf(b,s.owned[i],k); const before=E.rate(s,i)*eff(i); s.owned[i]+=k; const after=E.rate(s,i)*eff(i); s.owned[i]-=k;
          const gain=after-before; if(gain<=0) continue; const pb=c/gain + Math.max(0,c-s.cash)/cur; if(!best||pb<best.pb) best={pb,c,act:()=>{s.owned[i]+=k; mark(`own ${b.name} (first)`,t);}};}
        if(!s.mgr[i] && s.owned[i]){const gain=E.rate(s,i)*(1-eff(i)); const c=b.mgr; const pb=c/Math.max(gain,1e-9)+Math.max(0,c-s.cash)/cur; if(gain>0&&(!best||pb<best.pb)) best={pb,c,act:()=>{s.mgr[i]=true; mark(`manager ${b.name}`,t);}};}
      });
      for(const u of UPG){ if(s.upg.has(u.id))continue; const before=inc; s.upg.add(u.id); let after=0; BIZ.forEach((b,i)=>after+=E.rate(s,i)*eff(i)); s.upg.delete(u.id);
        const gain=after-before; if(gain<=0)continue; const pb=u.cost/gain+Math.max(0,u.cost-s.cash)/cur; if(!best||pb<best.pb) best={pb,c:u.cost,act:()=>{s.upg.add(u.id); mark(`upgrade ${u.id}`,t);}};}
      if(!best||best.c>s.cash) break;
      s.cash-=best.c; best.act();
      inc=0; BIZ.forEach((b,i)=>{ if(s.owned[i]) inc+=E.rate(s,i)*eff(i);});
    }
    for (const e of [1e3,1e6,1e9,1e10,1e12,1e14,1e16]) if(s.earned>=e) mark(`earned ${e.toExponential(0)}`,t);
    if (t%3600===0 && t) log.push(`   ${t/3600}h: rate ${E.totalRate(s).toExponential(2)}/s earned ${s.earned.toExponential(2)} stones-claimable ${E.stonesFor(s.earned)} owned ${s.owned.join(',')}`);
  }
  console.log(`\n== ${label} ==\n`+log.filter(l=>!l.includes('upgrade')).join('\n'));
  console.log('upgrades bought:', s.upg.size, 'of', UPG.length);
  return s;
}
const r1 = run('run 1, active', 0, 6, true);
const st = E.stonesFor(r1.earned);
run(`run 2 with ${st} stones`, st, 3, true);
