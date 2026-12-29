window.__B='https://raw.githubusercontent.com/SaadZaghloul22/gold/6c825e6e1ecd1590391099a5693fe33c818da7c9/';
window.__L = window.__L || await fetch(__B+'listings.json').then(r=>r.json());
window.__queue=[]; window.__log=window.__log||[];
if(!window.__origClick){ window.__origClick=HTMLInputElement.prototype.click;
HTMLInputElement.prototype.click=function(){
  if(this.type==='file' && window.__queue.length){
    const urls=window.__queue.splice(0, this.multiple?window.__queue.length:1); const inp=this;
    Promise.all(urls.map(u=>fetch(u).then(r=>{if(!r.ok) throw new Error(r.status+' '+u); return r.blob();}).then(b=>new File([b], u.split('/').slice(-2).join('_'), {type: u.endsWith('.aab')?'application/octet-stream':'image/png'})))).then(files=>{
      const dt=new DataTransfer(); files.forEach(f=>dt.items.add(f)); inp.files=dt.files;
      inp.dispatchEvent(new Event('input',{bubbles:true})); inp.dispatchEvent(new Event('change',{bubbles:true}));
      window.__log.push('set '+files.map(f=>f.name+':'+f.size).join(','));
    }).catch(e=>window.__log.push('ERR '+e));
    return;
  }
  return window.__origClick.call(this);
};}
window.__btn=(txt)=>[...document.querySelectorAll('button,[role=button]')].find(b=>(b.innerText||'').trim()===txt);
window.__fieldMax = (e) => { let p=e; for(let k=0;k<8&&p;k++){p=p.parentElement; const m=p && (p.innerText||'').match(/\d+\/(\d+)/); if(m) return +m[1];} return null; };
window.__fillText = (app, lang) => {
  const d=__L[app][lang];
  const els=[...document.querySelectorAll('textarea, input[type=text]')];
  const find=(max)=>els.find(e=>__fieldMax(e)===max);
  const setI=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set;
  const setT=Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype,'value').set;
  const out=[];
  [[30,d.title],[80,d.short],[4000,d.full]].forEach(([m,v])=>{const el=find(m); el.focus(); (el.tagName==='TEXTAREA'?setT:setI).call(el,v); el.dispatchEvent(new Event('input',{bubbles:true})); el.dispatchEvent(new Event('change',{bubbles:true})); el.blur(); out.push(el.tagName+':'+el.value.slice(0,12)+':'+el.value.length);});
  return out;
};
window.__slotUpload = async (slotIdx, urls) => {
  const openBtns=[...document.querySelectorAll('button,a,[role=button]')].filter(e=>/فتح "مكتبة مواد العرض"/.test(e.innerText||''));
  openBtns[slotIdx].click();
  await new Promise(r=>setTimeout(r,1200));
  const res=[];
  for (const u of urls) {
    const name=u.split('/').slice(-2).join('_');
    const count=()=>[...document.querySelectorAll('button')].filter(b=>(b.getAttribute('aria-label')||'')==='إزالة '+name).length;
    const c0=count();
    __queue.push(u);
    [...document.querySelectorAll('button')].find(b=>b.getAttribute('aria-label')==='تحميل').click();
    let ok=false;
    for (let i=0;i<120;i++){ await new Promise(r=>setTimeout(r,250)); if(count()>c0){ok=true;break;} }
    await new Promise(r=>setTimeout(r,800));
    res.push(name+':'+ok);
    if(!ok) break;
  }
  return res;
};
window.__state=()=>({lang:[...document.querySelectorAll('button,[role=button]')].map(e=>(e.innerText||'').trim()).filter(t=>/– [a-z]{2}(-[A-Z]{2})?\n/.test(t)).slice(0,1), counts: document.body.innerText.match(/\d+ من إجمالي \d+ ماد[^\n]*/g), removes:[...document.querySelectorAll('button')].map(b=>b.getAttribute('aria-label')||'').filter(a=>/^إزالة/.test(a)).map(a=>a.slice(6)), msgs:(document.body.innerText.match(/[^\n]*(تم حفظ|تعذّر|خطأ|أخطاء|يجب تحميل)[^\n]*/g)||[]).slice(0,4)});
window.__langMenu = async () => { const b=[...document.querySelectorAll('button,[role=button]')].find(e=>/– (ar|en-US)\n?arrow_drop_down/.test(e.innerText||'')); b.click(); await new Promise(r=>setTimeout(r,1000)); return [...document.querySelectorAll('[role=option],[role=menuitem]')].map(e=>(e.innerText||'').trim()); };
window.__pick = async (txt) => { const o=[...document.querySelectorAll('[role=option],[role=menuitem]')].find(e=>(e.innerText||'').trim().startsWith(txt)); o.click(); await new Promise(r=>setTimeout(r,2000)); return __state(); };
'helpers ok'
