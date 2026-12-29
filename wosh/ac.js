window.__runAC = async (cfg) => {
  const L = window.__acLog = [];
  const sleep = ms => new Promise(r=>setTimeout(r,ms));
  const vis = e => e && e.getBoundingClientRect().width>0;
  const btn = t => [...document.querySelectorAll('button')].filter(b=>(b.innerText||'').trim()===t && vis(b));
  const radio = (label) => { const r=[...document.querySelectorAll('material-radio')].find(e=>(e.innerText||'').trim().split('\n')[0]===label && vis(e)); if(!r) throw new Error('radio '+label); r.click(); };
  const check = (label) => { const c=[...document.querySelectorAll('material-checkbox')].find(e=>(e.innerText||'').trim()===label && vis(e)); if(!c) throw new Error('check '+label); if(!c.querySelector('input')?.checked) c.click(); };
  const save = async () => { const b=btn('حفظ'); b[b.length-1].click(); await sleep(3500); return /تم حفظ/.test(document.body.innerText); };
  const next = async () => { btn('التالي')[0].click(); await sleep(3000); };
  const setVal = (el, v) => { const set=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set; el.focus(); set.call(el,v); el.dispatchEvent(new Event('input',{bubbles:true})); el.dispatchEvent(new Event('change',{bubbles:true})); el.blur(); };
  const toOverview = async () => {
    if (!/app-content\/overview/.test(location.href)) { const a=[...document.querySelectorAll('a[href]')].find(a=>/app-content\/overview$/.test(a.getAttribute('href'))); if(a) a.click(); else history.back(); for (let i=0;i<40 && !/app-content\/overview/.test(location.href);i++) await sleep(250); }
    for (let i=0;i<60 && !document.querySelector('[debug-id=manage-declaration-cta]') && !/ما مِن نماذج بيان جديدة/.test(document.body.innerText);i++) await sleep(250);
    await sleep(1200);
  };
  let skipped = 0;
  for (let step=0; step<14; step++) {
    await toOverview();
    const ctas=[...document.querySelectorAll('[debug-id=manage-declaration-cta]')];
    if (ctas.length<=skipped) { L.push('DONE remaining='+ctas.length); break; }
    ctas[skipped].click(); await sleep(3500);
    const u=location.href.replace(/.*app-content\//,'').replace(/\?.*/,'');
    try {
      if (u==='privacy-policy') { const el=[...document.querySelectorAll('input')].filter(i=>(i.type==='text'||i.type==='url') && vis(i)).pop(); setVal(el, cfg.privacy); await sleep(600); L.push(u+' '+await save()); }
      else if (u==='ads-declaration') { radio('لا، التطبيق لا يحتوي على إعلانات'); await sleep(600); L.push(u+' '+await save()); }
      else if (u==='testing-credentials') { radio('لا'); await sleep(600); L.push(u+' '+await save()); }
      else if (u==='ad-id-declaration' || u==='government-apps') { radio('لا'); await sleep(600); L.push(u+' '+await save()); }
      else if (u==='finance') { check('لا يوفّر تطبيقي أي ميزات مالية'); await sleep(600); await next(); L.push(u+' '+await save()); }
      else if (u==='health') { check('لا يحتوي تطبيقي على أي ميزات متعلّقة بالصحة'); await sleep(600); await next(); L.push(u+' '+await save()); }
      else if (u==='data-privacy-security' && cfg.dataNo) { await next(); radio('لا'); await sleep(800); await next(); L.push(u+' '+await save()); }
      else if (u==='target-audience-content' && cfg.ages) {
        const boxes=[...document.querySelectorAll('material-checkbox')].filter(vis);
        for (const a of cfg.ages) { const c=boxes.find(e=>(e.innerText||'').trim()===a); if(!c.querySelector('input')?.checked) c.click(); await sleep(300); }
        await sleep(600); await next();
        const t=(document.querySelector('main')||document.body).innerText;
        if (/حفظ/.test(t) && btn('حفظ').length && !btn('التالي').length) { L.push(u+' '+await save()); }
        else { L.push(u+' NEEDS MANUAL (more steps)'); skipped++; }
      }
      else if (u==='content-rating-overview' && cfg.ratingAllNo) {
        [...document.querySelectorAll('button,a')].find(e=>(e.innerText||'').trim()==='بدء الاستبيان').click(); await sleep(3500);
        const em=[...document.querySelectorAll('input[type=email]')].find(vis); setVal(em,'zmezo460@gmail.com');
        [...document.querySelectorAll('material-radio')].find(e=>(e.innerText||'').trim().startsWith('كل أنواع التطبيق الأخرى')).click(); await sleep(500);
        const cb=[...document.querySelectorAll('material-checkbox')].find(vis); if(cb && !cb.querySelector('input')?.checked) cb.click(); await sleep(500);
        await next();
        for (let round=0; round<30; round++) {
          const g=[...document.querySelectorAll('material-radio-group')].filter(g=>vis(g) && ![...g.querySelectorAll('input')].some(i=>i.checked))[0];
          if(!g) break;
          const no=[...g.querySelectorAll('material-radio')].find(r=>(r.innerText||'').trim().split('\n')[0]==='لا'); no.click(); await sleep(700);
        }
        await save(); await sleep(1000); await next(); await sleep(1000);
        L.push(u+' '+await save());
      }
      else { L.push(u+' SKIP (manual)'); skipped++; }
    } catch(e) { L.push(u+' ERR '+e.message); skipped++; }
  }
  L.push('END');
};

window.__runAC({privacy:'https://stoneface.acc-zaghloulsaad.workers.dev/privacy',dataNo:true,ages:null,ratingAllNo:false});'started'