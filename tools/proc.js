window.__runListing = async (app, nAr, nEn) => {
  const P = window.__prog = [];
  const sleep = ms => new Promise(r=>setTimeout(r,ms));
  const waitFor = async (fn, ms=20000) => { for (let i=0;i<ms/250;i++){ const v=fn(); if(v) return v; await sleep(250);} return null; };
  try {
    if (!/\/edit/.test(location.href)) {
      const b = await waitFor(()=>[...document.querySelectorAll('button,a,[role=button]')].find(e=>/إنشاء بطاقة بيانات متجر تلقائية/.test(e.innerText||'')));
      b.click(); P.push('created');
    }
    await waitFor(()=>document.querySelectorAll('textarea').length>0);
    await sleep(1500);
    P.push('ar text '+__fillText(app,'ar').join(','));
    const pad = i => (i<10?'0':'')+i;
    let r = await __slotUpload(0,[__B+'icons/'+app+'-512.png']); P.push(r.join(','));
    r = await __slotUpload(1,[__B+'store/'+app+'/ar_feature.png']); P.push(r.join(','));
    r = await __slotUpload(2,[...Array(nAr).keys()].map(i=>__B+'store/'+app+'/ar_'+pad(i+1)+'.png')); P.push(r.join(','));
    await sleep(1500);
    __btn('الحفظ كمسودة').click(); await sleep(5000); P.push('save1 '+JSON.stringify(__state().msgs));
    await __langMenu(); await __addEn(); P.push('lang '+__state().lang);
    await sleep(1500);
    P.push('en text '+__fillText(app,'en').join(','));
    r = await __slotUpload(1,[__B+'store/'+app+'/en_feature.png']); P.push(r.join(','));
    await sleep(1500);
    r = await __slotUpload(2,[...Array(nEn).keys()].map(i=>__B+'store/'+app+'/en_'+pad(i+1)+'.png')); P.push(r.join(','));
    await sleep(1500);
    __btn('الحفظ كمسودة').click(); await sleep(5000); P.push('save2 '+JSON.stringify(__state().msgs));
    P.push('DONE');
  } catch(e) { P.push('ERR '+e); }
};
