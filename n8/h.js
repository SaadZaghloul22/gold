(() => {
const SHA_BASE = window.__B8;
const w = ms => new Promise(r => setTimeout(r, ms));
const vis = e => e && e.getBoundingClientRect().width > 0;
const until = async (f, ms = 20000, what = '') => { const s = Date.now(); while (Date.now() - s < ms) { const v = f(); if (v) return v; await w(250); } throw new Error('timeout ' + what); };
const txt = e => (e.innerText || '').trim();
const btns = t => [...document.querySelectorAll('button,a,[role=button]')].filter(b => txt(b) === t && vis(b));
const setVal = (el, v) => { const P = el.tagName === 'TEXTAREA' ? HTMLTextAreaElement : HTMLInputElement; el.focus(); Object.getOwnPropertyDescriptor(P.prototype, 'value').set.call(el, v); el.dispatchEvent(new Event('input', { bubbles: true })); el.dispatchEvent(new Event('change', { bubbles: true })); el.blur(); };
// File inputs opened by the page get the next queued URL instead of a file dialog.
window.__queue = window.__queue || []; window.__flog = window.__flog || [];
if (!window.__origClick) {
  window.__origClick = HTMLInputElement.prototype.click;
  HTMLInputElement.prototype.click = function () {
    if (this.type === 'file' && window.__queue.length) {
      const urls = window.__queue.splice(0, this.multiple ? window.__queue.length : 1), inp = this;
      Promise.all(urls.map(u => fetch(u).then(r => { if (!r.ok) throw new Error(r.status + ' ' + u); return r.blob(); }).then(b => new File([b], u.split('/').slice(-2).join('_'), { type: u.endsWith('.aab') ? 'application/octet-stream' : 'image/png' })))).then(files => {
        const dt = new DataTransfer(); files.forEach(f => dt.items.add(f)); inp.files = dt.files;
        inp.dispatchEvent(new Event('input', { bubbles: true })); inp.dispatchEvent(new Event('change', { bubbles: true }));
        window.__flog.push('set ' + files.map(f => f.name + ':' + f.size).join(','));
      }).catch(e => window.__flog.push('ERR ' + e));
      return;
    }
    return window.__origClick.call(this);
  };
}
const H = window.H = { w, vis, until, txt, btns, setVal };
H.settings = async cat => {
  const edits = () => btns('تعديل');
  await until(() => edits().length >= 2, 20000, 'edit buttons');
  edits()[0].click(); await w(2000);
  const grp = [...document.querySelectorAll('[role=group]')].filter(g => /^الفئة/.test(txt(g))).pop();
  (grp.querySelector('[role=button],button') || grp.querySelector('[aria-haspopup]')).click(); await w(1200);
  const all = [...document.querySelectorAll('[role=option]')];
  const opt = all.find(e => txt(e) === cat);
  if (!opt) return { options: all.map(txt) };
  opt.click(); await w(800);
  let s = btns('حفظ'); s[s.length - 1].click(); await w(3000);
  edits()[1].click(); await w(2000);
  const el = [...document.querySelectorAll('input[type=text]')].filter(i => i.offsetParent)[0];
  setVal(el, 'zmezo460@gmail.com'); await w(500);
  s = btns('حفظ'); s[s.length - 1].click(); await w(3000);
  return txt(document.querySelector('main') || document.body).replace(/\n+/g, '\n').match(/(الفئة|عنوان بريد إلكتروني)\n[^\n]+/g);
};
const fieldMax = e => { let p = e; for (let k = 0; k < 8 && p; k++) { p = p.parentElement; const m = p && (p.innerText || '').match(/\d+\/(\d+)/); if (m) return +m[1]; } return null; };
H.slot = async (i, urls) => {
  const open = [...document.querySelectorAll('button,a,[role=button]')].filter(e => /فتح "مكتبة مواد العرض"/.test(e.innerText || ''));
  open[i].click(); await w(1200);
  const res = [];
  for (const u of urls) {
    const name = u.split('/').slice(-2).join('_');
    const count = () => [...document.querySelectorAll('button')].filter(b => (b.getAttribute('aria-label') || '') === 'إزالة ' + name).length;
    const c0 = count(); window.__queue.push(u);
    [...document.querySelectorAll('button')].find(b => b.getAttribute('aria-label') === 'تحميل').click();
    let ok = false; for (let k = 0; k < 160; k++) { await w(250); if (count() > c0) { ok = true; break; } }
    await w(800); res.push(name + ':' + ok); if (!ok) break;
  }
  return res.join(',');
};
H.listing = async (app, n) => {
  const P = window.__prog = [];
  try {
    const L = await fetch(SHA_BASE + 'listings.json').then(r => r.json()); const d = L[app].ar;
    if (!/\/edit/.test(location.href)) { (await until(() => [...document.querySelectorAll('button,a,[role=button]')].find(e => /إنشاء بطاقة بيانات متجر تلقائية/.test(e.innerText || '')), 25000, 'create listing')).click(); P.push('created'); }
    await until(() => document.querySelectorAll('textarea').length > 0, 25000, 'textarea'); await w(1500);
    for (const [m, v] of [[30, d.title], [80, d.short], [4000, d.full]]) { const el = [...document.querySelectorAll('textarea, input[type=text]')].find(e => fieldMax(e) === m); setVal(el, v); P.push(m + ':' + el.value.length); }
    P.push(await H.slot(0, [SHA_BASE + app + '/icon.png']));
    P.push(await H.slot(1, [SHA_BASE + app + '/ar_feature.png']));
    P.push(await H.slot(2, [...Array(n).keys()].map(i => SHA_BASE + app + '/ar_' + String(i + 1).padStart(2, '0') + '.png')));
    await w(1500);
    (btns('الحفظ كمسودة')[0] || btns('حفظ')[0]).click(); await w(5000);
    P.push('counts ' + JSON.stringify(document.body.innerText.match(/\d+ من إجمالي \d+ ماد[^\n]*/g)));
    P.push('msgs ' + JSON.stringify((document.body.innerText.match(/[^\n]*(تم حفظ|تعذّر|خطأ|أخطاء|يجب تحميل)[^\n]*/g) || []).slice(0, 4)));
    P.push('DONE');
  } catch (e) { P.push('ERR ' + e.message); }
};
return 'H ready';
})()
