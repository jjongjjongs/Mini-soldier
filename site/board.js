// 공유 게시판: Supabase (PostgREST rpc + storage) with the public key only. Every write goes through the
// board_* functions of tools/board/schema.sql (lengths, rate limit, passwords are checked there).
(function(){
const CFG = window.BOARD || {};
const KIND = { map:'맵', skin:'스킨', gun:'총', effect:'효과' };
const ERR = { nick:'닉네임은 2~12자로 적어 주세요.', title:'제목은 2~30자로, 링크 없이 적어 주세요.', code:'공유코드가 올바르지 않아요. 전부 복사됐는지 확인해 주세요.',
  img:'사진을 올리지 못했어요.', pw:'삭제용 비밀번호는 4자 이상으로 적어 주세요.', slow:'잠시 뒤에 다시 올려 주세요 (한 시간에 5개까지).', full:'오늘은 글이 너무 많이 올라왔어요. 내일 다시 올려 주세요.', admin:'운영자 비밀번호가 달라요.' };
const $ = id => document.getElementById(id);
const el = (tag, cls, text) => { const e = document.createElement(tag); if(cls) e.className = cls; if(text != null) e.textContent = text; return e; };
let kind = '', q = '', last = 0, busy = false, again = false;

function toast(t){ const o = $('toast'); o.textContent = t; o.hidden = false; clearTimeout(toast.t); toast.t = setTimeout(() => o.hidden = true, 2200); }
async function rpc(fn, args){
  const r = await fetch(CFG.url + '/rest/v1/rpc/' + fn, { method:'POST', headers:{ apikey:CFG.key, Authorization:'Bearer ' + CFG.key, 'Content-Type':'application/json' }, body:JSON.stringify(args || {}) });
  const t = await r.text(); const j = t ? JSON.parse(t) : null;
  if(!r.ok) throw new Error((j && j.message) || 'net');
  return j;
}
const imgUrl = n => n ? CFG.url + '/storage/v1/object/public/board/' + n : '';
function ago(s){
  const m = Math.floor((Date.now() - new Date(s).getTime()) / 60000);
  if(m < 1) return '방금'; if(m < 60) return m + '분 전'; if(m < 1440) return Math.floor(m / 60) + '시간 전';
  if(m < 43200) return Math.floor(m / 1440) + '일 전'; return new Date(s).toLocaleDateString('ko-KR');
}
const tagText = p => KIND[p.kind] + (p.sub ? ' · ' + p.sub : '');
async function copy(text){
  try { await navigator.clipboard.writeText(text); }
  catch(e){ const ta = el('textarea'); ta.value = text; document.body.appendChild(ta); ta.select(); document.execCommand('copy'); ta.remove(); }
}
async function copyPost(id, code){
  try { if(!code){ const r = await rpc('board_get', { p_id:id }); if(!r.length) throw 0; code = r[0].code; }
    await copy(code); toast('✓ 코드를 복사했습니다'); rpc('board_copied', { p_id:id }).catch(() => {}); }
  catch(e){ toast('복사하지 못했어요'); }
}

// ---- share code -> { kind, sub } (same format as the game: "MS1-" + base64(gzip(json)) + "~size")
async function readCode(code){
  code = code.replace(/\s+/g, '');
  const m = /^MS1-([A-Za-z0-9+/=]+)~(\d+)$/.exec(code);
  if(!m) return null;
  try {
    const bin = Uint8Array.from(atob(m[1]), c => c.charCodeAt(0));
    const txt = await new Response(new Blob([bin]).stream().pipeThrough(new DecompressionStream('gzip'))).text();
    const d = JSON.parse(txt);
    if(!d || typeof d.d !== 'object') return null;
    if(d.k === 'model') return { kind:'model' };
    if(!KIND[d.k === 'effect' ? 'effect' : d.k]) return null;
    let sub = '';
    if(d.k === 'map'){
      const c = {}; for(const o of (d.d.objs || [])) c[o[0]] = (c[o[0]] || 0) + 1;
      const n = k => c[k] || 0, s = [];
      if(n('sp_ffa') + n('sp_red') + n('sp_blue') >= 2) s.push('데스매치');
      if(n('sp_red') && n('sp_blue')) s.push('팀전');
      if(n('sp_red') && n('sp_blue') && n('site_a') && n('site_b')) s.push('폭파');
      if(n('jp_start') && n('jp_goal')) s.push('점프');
      if(n('sp_zombie') && n('sp_survivor')) s.push('좀비');
      sub = s.slice(-2).join('·');
    }
    return { kind:d.k, sub, name:String(d.n || '').slice(0, 24), code };
  } catch(e){ return null; }
}

// ---- list
function card(p){
  const c = el('div', 'bd-card');
  const im = el('div', 'bd-im', p.img ? '' : '사진 없음'); if(p.img) im.style.backgroundImage = 'url("' + imgUrl(p.img) + '")';
  im.appendChild(el('span', 'bd-tag ' + p.kind, tagText(p)));
  const t = el('div', 'bd-t'), tx = el('div');
  tx.appendChild(el('b', '', p.title)); tx.appendChild(el('span', '', p.nick + ' · ' + ago(p.created_at)));
  const b = el('button', 'bd-btn', '코드 복사');
  b.onclick = e => { e.stopPropagation(); copyPost(p.id); };
  t.appendChild(tx); t.appendChild(b); c.appendChild(im); c.appendChild(t);
  c.onclick = () => openPost(p.id);
  return c;
}
async function load(reset){
  if(busy){ again = again || reset; return; }       // (asked while a page is loading: do it right after, not never)
  busy = true;
  if(reset){ last = 0; $('grid').textContent = ''; $('state').textContent = '불러오는 중…'; $('more').hidden = true; }
  try {
    const rows = await rpc('board_list', { p_kind:kind, p_q:q, p_before:last, p_limit:24 });
    for(const p of rows){ $('grid').appendChild(card(p)); last = p.id; }
    $('state').textContent = $('grid').children.length ? '' : (q || kind ? '찾는 글이 없어요.' : '아직 올라온 글이 없어요. 첫 글을 올려 보세요!');
    $('more').hidden = rows.length < 24;
  } catch(e){ $('state').textContent = '게시판을 불러오지 못했어요. 잠시 뒤에 다시 열어 주세요.'; }
  busy = false;
  if(again){ again = false; load(true); }
}

// ---- modal
function modal(one){ const b = $('box'); b.textContent = ''; b.className = 'bd-modal' + (one ? ' one' : ''); const x = el('button', 'bd-x', '✕'); x.onclick = closeModal; b.appendChild(x); $('modal').hidden = false; document.body.style.overflow = 'hidden'; return b; }
function closeModal(){ $('modal').hidden = true; document.body.style.overflow = ''; }
$('modal').addEventListener('click', e => { if(e.target === $('modal')) closeModal(); });
document.addEventListener('keydown', e => { if(e.key === 'Escape') closeModal(); });

async function openPost(id){
  const b = modal(false);
  let p; try { p = (await rpc('board_get', { p_id:id }))[0]; } catch(e){}
  if(!p){ b.appendChild(el('p', 'bd-state', '글을 찾을 수 없어요 (삭제되었거나 숨겨졌어요).')); return; }
  const big = el('div', 'bd-big', p.img ? '' : '사진 없음'); if(p.img) big.style.backgroundImage = 'url("' + imgUrl(p.img) + '")';
  big.appendChild(el('span', 'bd-tag ' + p.kind, tagText(p)));
  const r = el('div');
  r.appendChild(el('h2', '', p.title));
  r.appendChild(el('div', 'bd-meta', p.nick + ' · ' + ago(p.created_at) + ' · 복사 ' + p.copies + '회'));
  r.appendChild(el('div', 'bd-code', p.code.length > 400 ? p.code.slice(0, 400) + '…' : p.code));
  const cp = el('button', 'bd-btn big', '코드 복사'); cp.onclick = () => copyPost(p.id, p.code); r.appendChild(cp);
  const how = el('div', 'bd-how'); how.appendChild(el('b', '', '게임에서 쓰는 법')); how.appendChild(document.createTextNode('제작 › 코드로 불러오기 › 붙여넣기')); r.appendChild(how);
  const row = el('div', 'bd-row');
  const rp = el('button', 'bd-btn ghost', '🚩 신고'), dl = el('button', 'bd-btn ghost', '내 글 삭제');
  rp.onclick = async () => { if(!confirm('이 글을 신고할까요?')) return; try { await rpc('board_report', { p_id:p.id }); toast('신고했습니다'); rp.disabled = true; } catch(e){ toast('신고하지 못했어요'); } };
  dl.onclick = async () => { const pw = prompt('글을 올릴 때 적은 삭제용 비밀번호'); if(!pw) return;
    try { if(await rpc('board_delete', { p_id:p.id, p_pw:pw })){ toast('삭제했습니다'); closeModal(); load(true); } else toast('비밀번호가 달라요'); } catch(e){ toast('삭제하지 못했어요'); } };
  row.appendChild(rp); row.appendChild(dl); r.appendChild(row);
  r.appendChild(el('p', 'bd-note', '신고가 여러 번 쌓인 글은 자동으로 숨겨지고, 운영자가 확인합니다.'));
  b.appendChild(big); b.appendChild(r);
}

// ---- write
async function shrink(file){        // -> a small webp / jpeg blob (longest side 960)
  const bmp = await createImageBitmap(file);
  const k = Math.min(1, 960 / Math.max(bmp.width, bmp.height));
  const cv = el('canvas'); cv.width = Math.round(bmp.width * k); cv.height = Math.round(bmp.height * k);
  cv.getContext('2d').drawImage(bmp, 0, 0, cv.width, cv.height);
  for(const [type, ext] of [['image/webp', 'webp'], ['image/jpeg', 'jpg']]) for(const ql of [0.8, 0.6, 0.4]){
    const blob = await new Promise(res => cv.toBlob(res, type, ql));
    if(blob && blob.type === type && blob.size <= 380000) return { blob, ext };
  }
  return null;
}
function field(parent, label, hint, node){ const l = el('label', 'bd-lab', label + ' '); if(hint) l.appendChild(el('span', '', hint)); parent.appendChild(l); parent.appendChild(node); return node; }
function openWrite(){
  const b = modal(false); let pic = null, info = null;
  const left = el('div'), right = el('div');
  const drop = el('div', 'bd-drop'); drop.appendChild(el('b', '', '＋')); drop.appendChild(el('span', '', '사진 고르기 (게임 화면 캡처 1장)'));
  const file = el('input'); file.type = 'file'; file.accept = 'image/*'; file.hidden = true;
  const setPic = async f => { if(!f || !f.type.startsWith('image/')) return;
    try { pic = await shrink(f); } catch(e){ pic = null; }
    if(!pic){ toast('이 사진은 쓸 수 없어요'); return; }
    drop.style.backgroundImage = 'url("' + URL.createObjectURL(pic.blob) + '")'; drop.classList.add('has'); };
  drop.onclick = () => file.click(); file.onchange = () => setPic(file.files[0]);
  drop.ondragover = e => e.preventDefault(); drop.ondrop = e => { e.preventDefault(); setPic(e.dataTransfer.files[0]); };
  const lp = el('label', 'bd-lab', '사진 1장 '); lp.style.marginTop = '0'; lp.appendChild(el('span', '', '(없어도 올릴 수 있어요)'));
  left.appendChild(lp); left.appendChild(drop); left.appendChild(file);
  left.appendChild(el('p', 'bd-note', '사진은 올릴 때 작게 줄여 저장합니다. 게임과 관계없는 사진·욕설이 담긴 글은 삭제됩니다.'));
  right.appendChild(el('h2', '', '올리기'));
  const mk = (ph, max, type) => { const i = el('input', 'bd-in'); i.placeholder = ph; i.maxLength = max; if(type) i.type = type; i.autocomplete = 'off'; return i; };
  const nick = field(right, '닉네임', '', mk('2~12자', 12)); try { nick.value = localStorage.getItem('bd_nick') || ''; } catch(e){}
  const title = field(right, '제목', '', mk('2~30자', 30));
  const code = el('textarea', 'bd-in'); code.placeholder = 'MS1-… 코드를 붙여넣으세요'; code.spellcheck = false;
  field(right, '공유코드', '(게임 › 제작 › 공유 코드 만들기)', code);
  const cn = el('p', 'bd-note'); cn.style.margin = '4px 0 0'; right.appendChild(cn);
  code.oninput = async () => { const v = code.value; if(!v.trim()){ info = null; cn.textContent = ''; return; }
    const r = await readCode(v); if(code.value !== v) return; info = r;
    cn.className = 'bd-note ' + (r && r.kind !== 'model' ? 'ok' : 'err');
    cn.textContent = !r ? '✕ 미니 솔저 공유코드가 아니에요 (전부 복사됐는지 확인해 주세요)' : r.kind === 'model' ? '✕ 모델은 코드로 공유할 수 없어요' : '✓ ' + tagText(r) + ' 코드로 확인됨';
    if(r && r.name && !title.value) title.value = r.name; };
  const pw = field(right, '삭제용 비밀번호', '(내 글을 지울 때 · 4자 이상)', mk('', 40, 'password'));
  const msg = el('p', 'bd-note err'); right.appendChild(msg);
  const go = el('button', 'bd-btn big', '올리기'); go.style.marginTop = '12px'; right.appendChild(go);
  go.onclick = async () => {
    msg.textContent = '';
    if(nick.value.trim().length < 2){ msg.textContent = ERR.nick; return; }
    if(title.value.trim().length < 2){ msg.textContent = ERR.title; return; }
    if(!info || info.kind === 'model'){ msg.textContent = ERR.code; return; }
    if(pw.value.length < 4){ msg.textContent = ERR.pw; return; }
    go.disabled = true; go.textContent = '올리는 중…';
    try {
      let name = null;
      if(pic){
        name = Array.from(crypto.getRandomValues(new Uint8Array(12)), x => x.toString(16).padStart(2, '0')).join('') + '.' + pic.ext;
        const up = await fetch(CFG.url + '/storage/v1/object/board/' + name, { method:'POST', headers:{ apikey:CFG.key, Authorization:'Bearer ' + CFG.key, 'Content-Type':pic.blob.type, 'Cache-Control':'max-age=31536000' }, body:pic.blob });
        if(!up.ok) throw new Error('img');
      }
      await rpc('board_post', { p_kind:info.kind, p_sub:info.sub, p_title:title.value, p_nick:nick.value, p_code:info.code, p_img:name, p_pw:pw.value });
      try { localStorage.setItem('bd_nick', nick.value.trim()); } catch(e){}
      closeModal(); toast('✓ 올렸습니다'); kind = ''; q = ''; $('q').value = ''; chips(); load(true);
    } catch(e){ msg.textContent = ERR[e.message] || '올리지 못했어요. 잠시 뒤에 다시 해 주세요.'; }
    go.disabled = false; go.textContent = '올리기';
  };
  b.appendChild(left); b.appendChild(right);
}

// ---- admin (password is asked each time the page is opened; kept only in memory)
let apw = '';
async function openAdmin(){
  if(!apw){ apw = prompt('운영자 비밀번호') || ''; if(!apw) return; }
  const b = modal(true); b.appendChild(el('h2', '', '운영자 메뉴'));
  b.appendChild(el('p', 'bd-meta', '숨겨진 글과 신고가 많은 글이 위에 나옵니다. 지운 글은 되돌릴 수 없어요.'));
  let rows; try { rows = await rpc('board_admin_list', { p_pw:apw }); } catch(e){ apw = ''; b.appendChild(el('p', 'bd-note err', ERR[e.message] || '불러오지 못했어요.')); return; }
  if(!rows.length) b.appendChild(el('p', 'bd-state', '글이 없어요.'));
  for(const p of rows){
    const r = el('div', 'bd-adm'), th = el('i'); if(p.img) th.style.backgroundImage = 'url("' + imgUrl(p.img) + '")';
    const tx = el('div'); tx.appendChild(el('b', '', p.title));
    const s = el('span', p.hidden ? 'hid' : '', (p.hidden ? '숨김 · ' : '') + tagText(p) + ' · ' + p.nick + ' · 신고 ' + p.reports); tx.appendChild(s);
    const see = el('button', 'bd-btn ghost', p.hidden ? '다시 보이기' : '숨기기'), del = el('button', 'bd-btn ghost', '삭제');
    see.onclick = async () => { try { await rpc('board_admin_hide', { p_id:p.id, p_pw:apw, p_hidden:!p.hidden }); openAdmin(); load(true); } catch(e){ toast('실패했어요'); } };
    del.onclick = async () => { if(!confirm('"' + p.title + '" 글을 지울까요?')) return; try { await rpc('board_delete', { p_id:p.id, p_pw:apw }); openAdmin(); load(true); } catch(e){ toast('실패했어요'); } };
    if(p.img){ th.style.cursor = 'pointer'; th.onclick = () => window.open(imgUrl(p.img), '_blank', 'noopener'); }
    r.appendChild(th); r.appendChild(tx); r.appendChild(see); r.appendChild(del); b.appendChild(r);
  }
}

// ---- start
function chips(){ const c = $('chips'); c.textContent = '';
  for(const [k, n] of [['', '전체'], ['map', '맵'], ['skin', '스킨'], ['gun', '총'], ['effect', '효과']]){
    const x = el('button', 'bd-chip' + (k === kind ? ' on' : ''), n); x.onclick = () => { kind = k; chips(); load(true); }; c.appendChild(x); } }
chips();
if(!CFG.url || !CFG.key){ $('state').textContent = '게시판을 준비하고 있어요. 곧 열립니다.'; $('write').disabled = true; return; }
let qt; $('q').addEventListener('input', () => { clearTimeout(qt); qt = setTimeout(() => { q = $('q').value.trim(); load(true); }, 350); });
$('write').onclick = openWrite; $('more').onclick = () => load(false);
$('adm').onclick = e => { e.preventDefault(); openAdmin(); };
load(true);
})();
