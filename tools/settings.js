const sleep=ms=>new Promise(r=>setTimeout(r,ms));
for (let i=0;i<80 && [...document.querySelectorAll('button,a,[role=button]')].filter(b=>(b.innerText||'').trim()==='تعديل').length<2;i++) await sleep(250);
const edits=()=>[...document.querySelectorAll('button,a,[role=button]')].filter(b=>(b.innerText||'').trim()==='تعديل');
edits()[0].click(); await sleep(2000);
const grp=[...document.querySelectorAll('[role=group]')].filter(g=>/^الفئة/.test((g.innerText||'').trim())).pop();
const btn=grp.querySelector('[role=button],button')||grp.querySelector('[aria-haspopup]');
btn.click(); await sleep(1200);
const opt=[...document.querySelectorAll('[role=option]')].find(e=>(e.innerText||'').trim()===CAT);
opt.click(); await sleep(800);
let saves=[...document.querySelectorAll('button')].filter(b=>(b.innerText||'').trim()==='حفظ'); saves[saves.length-1].click(); await sleep(3000);
edits()[1].click(); await sleep(2000);
const ins=[...document.querySelectorAll('input[type=text]')].filter(i=>i.offsetParent);
const set=Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set;
const el=ins[0]; el.focus(); set.call(el,'zmezo460@gmail.com'); el.dispatchEvent(new Event('input',{bubbles:true})); el.dispatchEvent(new Event('change',{bubbles:true})); el.blur();
await sleep(500);
saves=[...document.querySelectorAll('button')].filter(b=>(b.innerText||'').trim()==='حفظ'); saves[saves.length-1].click(); await sleep(3000);
(document.querySelector('main')||document.body).innerText.replace(/\n+/g,'\n').match(/(الفئة|عنوان بريد إلكتروني)\n[^\n]+/g)
